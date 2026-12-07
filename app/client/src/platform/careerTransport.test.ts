import { describe, expect, it, vi } from "vitest";
import {
  ApiFailure,
  createCareerTransport,
  type CareerCommand,
} from "./careerTransport";

const command: CareerCommand = {
  careerId: 1,
  resource: "economy/commands",
  body: {
    operation: "bid",
    operation_id: "00000000-0000-4000-8000-000000000001",
    player_key: 1,
    expected_version: 3,
    amount_minor_units: 1000,
  },
};
const success = (data: unknown, status = 200) =>
  new Response(JSON.stringify({ data, meta: { request_id: "request-1" } }), {
    status,
  });
const rejected = (status: number) =>
  new Response(
    JSON.stringify({
      error: {
        code: status === 409 ? "economy_command_rejected" : "validation_failed",
        message: "Cannot apply this instruction.",
        details: { fields: { amount_minor_units: ["The amount is invalid."] } },
      },
      meta: { request_id: "request-rejected" },
    }),
    { status },
  );
const snapshot = (version = 3, id = 1) => ({
  career: { id, version },
  state: { ledger: [], fixtures: [] },
});
const decode = (data: unknown) => data;
const harness = () => {
  const fetch = vi.fn<(url: string, init: RequestInit) => Promise<Response>>();
  const csrfToken = vi.fn((): string | Promise<string> => "csrf-cookie-token");
  const api = createCareerTransport({
    baseUrl: "https://example.test/game/api/v1/",
    credentials: "same-origin",
    fetch,
    csrfToken,
  });
  return { api, fetch, csrfToken };
};

it("accepts the actual integer career ID returned by the backend saved-state response", async () => {
  const { api, fetch } = harness();
  fetch.mockResolvedValueOnce(
    success({ career: { id: 1, version: 4 }, state: { ledger: [] } }),
  );
  const saved = await api.refreshSavedCareer(1);
  expect(saved.data.career.id).toBe(1);
  expect(saved.data.career.version).toBe(4);
});

it("uses the actual career command route, explicit session/CSRF transport and caller command identity", async () => {
  const { api, fetch, csrfToken } = harness();
  fetch.mockResolvedValueOnce(success({ version: 4 }));
  expect(await api.mutate(command, decode)).toEqual({
    data: { version: 4 },
    requestId: "request-1",
  });
  expect(fetch).toHaveBeenCalledExactlyOnceWith(
    "https://example.test/game/api/v1/careers/1/economy/commands",
    {
      method: "POST",
      body: JSON.stringify(command.body),
      signal: undefined,
      credentials: "same-origin",
      headers: {
        Accept: "application/json",
        "Content-Type": "application/json",
        "X-XSRF-TOKEN": "csrf-cookie-token",
      },
    },
  );
  expect(csrfToken).toHaveBeenCalledTimes(1);
  expect(api.state).toEqual({
    pending: null,
    recovery: null,
    refreshing: false,
  });
});

it("holds one mutation slot before asynchronous platform preparation and never queues a second instruction", async () => {
  const { api, fetch, csrfToken } = harness();
  let tokenReady!: (token: string) => void;
  csrfToken.mockImplementation(
    () =>
      new Promise((resolve) => {
        tokenReady = resolve;
      }),
  );
  fetch.mockResolvedValueOnce(success({ version: 4 }));
  const first = api.mutate(command, decode);
  expect(api.state.pending).toMatchObject({
    expectedVersion: 3,
    operationId: "00000000-0000-4000-8000-000000000001",
  });
  await expect(api.mutate(command, decode)).rejects.toMatchObject({
    code: "operation_pending",
    outcome: "not-sent",
  });
  await expect(api.refreshSavedCareer(1)).rejects.toMatchObject({
    code: "operation_pending",
  });
  expect(fetch).not.toHaveBeenCalled();
  tokenReady("csrf-cookie-token");
  await first;
  expect(fetch).toHaveBeenCalledTimes(1);
});

it.each([401, 402, 403, 404, 422, 429])(
  "reports normalized HTTP %i without success, automatic retries or an invented credential refresh",
  async (status) => {
    const { api, fetch } = harness();
    fetch.mockResolvedValueOnce(rejected(status));
    await expect(api.mutate(command, decode)).rejects.toMatchObject({
      status,
      outcome: "rejected",
      code: "validation_failed",
      requestId: "request-rejected",
      fields: { amount_minor_units: ["The amount is invalid."] },
    });
    expect(fetch).toHaveBeenCalledTimes(1);
    expect(api.state.recovery).toBeNull();
  },
);

it("locks a normalized conflict until the caller reconciles the exact free-refresh response", async () => {
  const { api, fetch } = harness();
  fetch
    .mockResolvedValueOnce(rejected(409))
    .mockResolvedValueOnce(success(snapshot(4)))
    .mockResolvedValueOnce(success({ version: 5 }));
  await expect(api.mutate(command, decode)).rejects.toMatchObject({
    status: 409,
  });
  expect(api.state.recovery).toMatchObject({
    reason: "stale",
    command: { expectedVersion: 3 },
  });
  await expect(api.mutate(command, decode)).rejects.toMatchObject({
    code: "recovery_required",
  });
  await expect(api.refreshSavedCareer(2)).rejects.toMatchObject({
    code: "wrong_recovery_career",
  });
  const refreshed = await api.refreshSavedCareer(1);
  expect(fetch.mock.calls[1]).toEqual([
    "https://example.test/game/api/v1/careers/1",
    {
      method: "GET",
      headers: { Accept: "application/json" },
      signal: undefined,
      credentials: "same-origin",
    },
  ]);
  expect(api.state.recovery).not.toBeNull();
  expect(() => api.acknowledgeSavedState({ ...refreshed.data })).toThrow(
    ApiFailure,
  );
  api.acknowledgeSavedState(refreshed.data);
  expect(api.state.recovery).toBeNull();
  await api.mutate(
    { ...command, body: { ...command.body, expected_version: 4 } },
    decode,
  );
  expect(
    JSON.parse(fetch.mock.calls[2][1].body as string).expected_version,
  ).toBe(4);
  expect(fetch.mock.calls.every(([url]) => !url.endsWith("/loads"))).toBe(true);
});

it.each([false, true])(
  "lost response with committed=%s remains uncertain and is never resubmitted during recovery",
  async (committed) => {
    const { api, fetch } = harness();
    let serverChanges = 0;
    fetch.mockImplementationOnce(async () => {
      if (committed) serverChanges += 1;
      throw new TypeError("Connection lost");
    });
    await expect(api.mutate(command, decode)).rejects.toMatchObject({
      outcome: "unknown",
    });
    expect(serverChanges).toBe(committed ? 1 : 0);
    expect(api.state.recovery).toMatchObject({
      reason: "unknown",
      command: { operationId: "00000000-0000-4000-8000-000000000001" },
    });
    await expect(
      api.mutate(
        {
          ...command,
          body: {
            ...command.body,
            operation_id: "00000000-0000-4000-8000-000000000002",
          },
        },
        decode,
      ),
    ).rejects.toMatchObject({ code: "recovery_required" });
    fetch.mockResolvedValueOnce(
      success({ ...snapshot(committed ? 4 : 3), state: { serverChanges } }),
    );
    const saved = await api.refreshSavedCareer(1);
    expect(saved.data.state.serverChanges).toBe(committed ? 1 : 0);
    expect(api.state.recovery).not.toBeNull();
    api.acknowledgeSavedState(saved.data);
    expect(fetch).toHaveBeenCalledTimes(2);
    expect(serverChanges).toBe(committed ? 1 : 0);
  },
);

it.each([500, 502, 503])(
  "keeps a normalized HTTP %i mutation outcome uncertain",
  async (status) => {
    const { api, fetch } = harness();
    fetch.mockResolvedValueOnce(rejected(status));
    await expect(api.mutate(command, decode)).rejects.toMatchObject({
      outcome: "unknown",
      status,
    });
    expect(api.state.recovery?.reason).toBe("unknown");
    expect(fetch).toHaveBeenCalledTimes(1);
  },
);

it.each([200, 401, 409, 419, 422])(
  "treats an HTML HTTP %i response defensively without displaying its contents",
  async (status) => {
    const { api, fetch } = harness();
    fetch.mockResolvedValueOnce(
      new Response("<html>upstream page</html>", {
        status,
        headers: { "X-Request-ID": "upstream-id" },
      }),
    );
    await expect(api.mutate(command, decode)).rejects.toMatchObject({
      outcome: "unknown",
      status,
      requestId: "upstream-id",
    });
    expect(api.state.recovery?.reason).toBe("unknown");
  },
);

it.each([{}, { error: { code: "wrong_shape" } }])(
  "locks when success has no data envelope: %j",
  async (payload) => {
    const { api, fetch } = harness();
    fetch.mockResolvedValueOnce(
      new Response(JSON.stringify(payload), { status: 200 }),
    );
    await expect(api.mutate(command, decode)).rejects.toMatchObject({
      outcome: "unknown",
      status: 200,
    });
    expect(api.state.recovery).not.toBeNull();
  },
);

it("locks if a successful mutation result fails its endpoint-specific decoder", async () => {
  const { api, fetch } = harness();
  fetch.mockResolvedValueOnce(success({ unexpected: true }));
  await expect(
    api.mutate(command, () => {
      throw new Error("Invalid match report");
    }),
  ).rejects.toMatchObject({ outcome: "unknown" });
  expect(api.state.recovery).not.toBeNull();
});

it.each([
  snapshot(0),
  snapshot(3, 2),
  { career: { id: 1, version: 3 }, state: null },
])(
  "a malformed saved-state refresh cannot release recovery: %j",
  async (saved) => {
    const { api, fetch } = harness();
    fetch
      .mockRejectedValueOnce(new TypeError("lost response"))
      .mockResolvedValueOnce(success(saved));
    await expect(api.mutate(command, decode)).rejects.toBeInstanceOf(
      ApiFailure,
    );
    await expect(api.refreshSavedCareer(1)).rejects.toMatchObject({
      outcome: "unknown",
    });
    expect(api.state.recovery).not.toBeNull();
    expect(api.state.refreshing).toBe(false);
  },
);

it("a failed refresh invalidates an earlier receipt and preserves the recovery lock", async () => {
  const { api, fetch } = harness();
  fetch
    .mockRejectedValueOnce(new TypeError("lost response"))
    .mockResolvedValueOnce(success(snapshot(4)))
    .mockResolvedValueOnce(rejected(401));
  await expect(api.mutate(command, decode)).rejects.toBeInstanceOf(ApiFailure);
  const prior = await api.refreshSavedCareer(1);
  await expect(api.refreshSavedCareer(1)).rejects.toMatchObject({
    status: 401,
  });
  expect(() => api.acknowledgeSavedState(prior.data)).toThrow(ApiFailure);
  expect(api.state.recovery).not.toBeNull();
});

it("aborting before dispatch sends nothing; aborting after dispatch retains an unknown outcome", async () => {
  const { api, fetch } = harness();
  const controller = new AbortController();
  controller.abort();
  await expect(
    api.mutate({ ...command, signal: controller.signal }, decode),
  ).rejects.toMatchObject({
    code: "cancelled_before_send",
    outcome: "not-sent",
  });
  expect(fetch).not.toHaveBeenCalled();
  expect(api.state.recovery).toBeNull();
  fetch.mockRejectedValueOnce(new DOMException("Aborted", "AbortError"));
  await expect(api.mutate(command, decode)).rejects.toMatchObject({
    outcome: "unknown",
  });
  expect(api.state.recovery).not.toBeNull();
});

it("preparation failure is known not sent and does not leave a pending slot or recovery lock", async () => {
  const { api, fetch, csrfToken } = harness();
  csrfToken.mockRejectedValueOnce(new Error("Cookie provider unavailable"));
  await expect(api.mutate(command, decode)).rejects.toMatchObject({
    outcome: "not-sent",
  });
  expect(fetch).not.toHaveBeenCalled();
  expect(api.state).toEqual({
    pending: null,
    recovery: null,
    refreshing: false,
  });
});

it("an adapter error during token preparation is not mistaken for a dispatched career mutation", async () => {
  const { api, fetch, csrfToken } = harness();
  csrfToken.mockRejectedValueOnce(
    new ApiFailure("Token provider response lost", { outcome: "unknown" }),
  );
  await expect(api.mutate(command, decode)).rejects.toMatchObject({
    outcome: "not-sent",
  });
  expect(fetch).not.toHaveBeenCalled();
  expect(api.state.recovery).toBeNull();
});

it("unserializable input releases its slot without sending or retrying", async () => {
  const { api, fetch } = harness();
  const body = { expected_version: 3 };
  Object.defineProperty(body, "self", { value: body, enumerable: true });
  await expect(api.mutate({ ...command, body }, decode)).rejects.toMatchObject({
    outcome: "not-sent",
  });
  expect(fetch).not.toHaveBeenCalled();
  expect(api.state.pending).toBeNull();
  expect(api.state.recovery).toBeNull();
});

it("pre-dispatch cancellation while token preparation is pending sends nothing", async () => {
  const { api, fetch, csrfToken } = harness();
  const controller = new AbortController();
  let tokenReady!: (token: string) => void;
  csrfToken.mockImplementation(
    () =>
      new Promise((resolve) => {
        tokenReady = resolve;
      }),
  );
  const request = api.mutate({ ...command, signal: controller.signal }, decode);
  controller.abort();
  tokenReady("csrf-cookie-token");
  await expect(request).rejects.toMatchObject({
    outcome: "not-sent",
    code: "cancelled_before_send",
  });
  expect(fetch).not.toHaveBeenCalled();
  expect(api.state.recovery).toBeNull();
});

it("blocks changes and overlapping refreshes until a saved-state read finishes", async () => {
  const { api, fetch } = harness();
  let finish!: (response: Response) => void;
  fetch.mockImplementationOnce(
    () =>
      new Promise((resolve) => {
        finish = resolve;
      }),
  );
  const read = api.refreshSavedCareer(1);
  expect(api.state.refreshing).toBe(true);
  await expect(api.mutate(command, decode)).rejects.toMatchObject({
    code: "operation_pending",
  });
  await expect(api.refreshSavedCareer(1)).rejects.toMatchObject({
    code: "operation_pending",
  });
  finish(success(snapshot()));
  await read;
  expect(api.state.refreshing).toBe(false);
  expect(fetch).toHaveBeenCalledTimes(1);
});

it.each([0, -1, 1.5, Number.MAX_SAFE_INTEGER + 1, Number.NaN])(
  "rejects invalid numeric career ID %s before dispatch",
  async (careerId) => {
    const { api, fetch } = harness();
    await expect(
      api.mutate({ ...command, careerId }, decode),
    ).rejects.toMatchObject({ code: "invalid_career" });
    expect(fetch).not.toHaveBeenCalled();
  },
);

describe("base URL setup", () => {
  it.each([
    "not-a-url",
    "file:///api/v1/",
    "https://user:password@example.test/api/v1/",
    "https://example.test/api/v1/?token=secret",
    "https://example.test/other/",
  ])("rejects unsupported or credential-bearing base %s", (baseUrl) => {
    const { fetch, csrfToken } = harness();
    expect(() =>
      createCareerTransport({
        baseUrl,
        credentials: "same-origin",
        fetch,
        csrfToken,
      }),
    ).toThrow(ApiFailure);
  });
});
