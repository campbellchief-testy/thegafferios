import { describe, expect, it, vi } from "vitest";
import { createCareerTransport, type SavedCareer } from "./careerTransport";
import {
  createReadOnlyPlayerGame,
  disconnectedPlayerGame,
} from "./playerGamePlatform";

it("fails closed when no verified game connection is configured", async () => {
  expect(disconnectedPlayerGame.connection).toBe("unconfigured");
  await expect(
    disconnectedPlayerGame.request("/careers"),
  ).rejects.toMatchObject({ status: 503 });
});

it("delegates actual read models to an explicitly injected provider without inventing a session", async () => {
  const provider = vi
    .fn()
    .mockResolvedValue({ data: { careers: [{ id: 1, version: 3 }] } });
  const platform = createReadOnlyPlayerGame(provider);
  expect(await platform.request("/careers", { method: "get" })).toEqual({
    data: { careers: [{ id: 1, version: 3 }] },
  });
  expect(provider).toHaveBeenCalledExactlyOnceWith("/careers", {
    method: "get",
  });
});

it.each(["POST", "post", "DELETE", "delete", "PUT", "PATCH", "HEAD"])(
  "rejects %s before any provider invocation",
  async (method) => {
    const provider = vi.fn();
    const platform = createReadOnlyPlayerGame(provider);
    await expect(
      platform.request("/careers/1/matches", { method }),
    ).rejects.toMatchObject({ status: 403 });
    expect(provider).not.toHaveBeenCalled();
  },
);

it("rejects a GET body rather than forwarding an ambiguous command", async () => {
  const provider = vi.fn();
  await expect(
    createReadOnlyPlayerGame(provider).request("/careers", {
      body: "unexpected",
    }),
  ).rejects.toMatchObject({ status: 403 });
  expect(provider).not.toHaveBeenCalled();
});

it.each([
  "/commerce/orders",
  "/commerce/orders/1",
  "/careers/1/loads",
  "/auth/login",
  "https://other.test/careers",
  "//other.test/careers",
  "/careers/../auth/me",
  "/careers/0",
  "/careers/1?unverified=1",
])("rejects unsupported read %s before provider invocation", async (path) => {
  const provider = vi.fn();
  await expect(
    createReadOnlyPlayerGame(provider).request(path),
  ).rejects.toMatchObject({ status: 403 });
  expect(provider).not.toHaveBeenCalled();
});

it.each([
  "matches",
  "matches/live-management",
  "economy/commands",
  "living-career/commands",
  "manual-saves",
  "season-completions",
])(
  "leaves the %s command family disabled until reconciliation integration is verified",
  async (resource) => {
    const provider = vi.fn();
    await expect(
      createReadOnlyPlayerGame(provider).request(`/careers/1/${resource}`, {
        method: "POST",
        body: JSON.stringify({ expected_version: 3 }),
      }),
    ).rejects.toMatchObject({ status: 403 });
    expect(provider).not.toHaveBeenCalled();
  },
);

it("returns a free saved-career read without an implicit transport recovery acknowledgement", async () => {
  const provider = vi
    .fn()
    .mockResolvedValue({ data: { career: { id: 1, version: 4 }, state: {} } });
  const response =
    await createReadOnlyPlayerGame(provider).request("/careers/1");
  expect(response).toMatchObject({ data: { career: { id: 1, version: 4 } } });
  expect(provider).toHaveBeenCalledTimes(1);
  expect(provider.mock.calls[0][0]).toBe("/careers/1");
});

describe("unreadable provider results", () => {
  it.each([null, [], "not-an-envelope", { error: { message: "Unavailable" } }])(
    "rejects %j instead of fabricating successful data",
    async (payload) => {
      const provider = vi.fn().mockResolvedValue(payload);
      await expect(
        createReadOnlyPlayerGame(provider).request("/careers"),
      ).rejects.toMatchObject({ status: 502 });
    },
  );
});

it("an allowlisted GET can refresh an uncertain command without releasing the separate recovery lock", async () => {
  const fetch = vi.fn().mockRejectedValueOnce(new TypeError("Response lost"));
  const transport = createCareerTransport({
    baseUrl: "https://example.test/api/v1/",
    credentials: "same-origin",
    fetch,
    csrfToken: () => "csrf",
  });
  const command = {
    careerId: 1,
    resource: "season-completions" as const,
    body: { expected_version: 3 },
  };
  await expect(transport.mutate(command, (data) => data)).rejects.toMatchObject(
    { outcome: "unknown" },
  );
  fetch.mockResolvedValueOnce(
    new Response(
      JSON.stringify({
        data: { career: { id: 1, version: 4 }, state: { settled: true } },
      }),
      { status: 200 },
    ),
  );
  const platform = createReadOnlyPlayerGame(async (path) => {
    expect(path).toBe("/careers/1");
    return transport.refreshSavedCareer(1);
  });
  const refreshed = await platform.request<SavedCareer>("/careers/1");
  expect(refreshed.data.career.version).toBe(4);
  expect(transport.state.recovery?.reason).toBe("unknown");
  await expect(transport.mutate(command, (data) => data)).rejects.toMatchObject(
    { code: "recovery_required" },
  );
  expect(fetch).toHaveBeenCalledTimes(2);
});
