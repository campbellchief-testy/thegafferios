export type JsonValue =
  | null
  | boolean
  | number
  | string
  | readonly JsonValue[]
  | { readonly [key: string]: JsonValue | undefined };
export type CareerResource =
  | "matches"
  | "matches/live-management"
  | "economy/commands"
  | "living-career/commands"
  | "manual-saves"
  | "season-completions";
export type CareerCommand = {
  readonly careerId: number;
  readonly resource: CareerResource;
  readonly body: {
    readonly expected_version: number;
    readonly [key: string]: JsonValue | undefined;
  };
  readonly signal?: AbortSignal;
};
export type CommandIdentity = Readonly<{
  careerId: number;
  resource: CareerResource;
  expectedVersion: number;
  operationId?: string;
  fixtureIndex?: number;
}>;
export type Recovery = Readonly<{
  reason: "unknown" | "stale";
  command: CommandIdentity;
  requestId?: string;
}>;
export type SavedCareer = Readonly<{
  career: Readonly<{ id: number; version: number; [key: string]: unknown }>;
  state: Record<string, unknown>;
}>;
export type ApiResult<T> = Readonly<{ data: T; requestId?: string }>;
export type TransportState = Readonly<{
  pending: CommandIdentity | null;
  recovery: Recovery | null;
  refreshing: boolean;
}>;

export class ApiFailure extends Error {
  readonly status?: number;
  readonly code?: string;
  readonly requestId?: string;
  readonly fields?: Record<string, string[]>;
  readonly outcome: "not-sent" | "rejected" | "unknown";

  constructor(
    message: string,
    details: {
      outcome: ApiFailure["outcome"];
      status?: number;
      code?: string;
      requestId?: string;
      fields?: Record<string, string[]>;
      cause?: unknown;
    },
  ) {
    super(message, { cause: details.cause });
    this.name = "ApiFailure";
    this.outcome = details.outcome;
    this.status = details.status;
    this.code = details.code;
    this.requestId = details.requestId;
    this.fields = details.fields;
  }
}

export type PlatformHttp = {
  readonly baseUrl: string;
  readonly credentials: RequestCredentials;
  readonly fetch: (url: string, init: RequestInit) => Promise<Response>;
  readonly csrfToken: () => string | Promise<string>;
};
const resources: readonly CareerResource[] = [
  "matches",
  "matches/live-management",
  "economy/commands",
  "living-career/commands",
  "manual-saves",
  "season-completions",
];
const rejectedStatuses = [401, 402, 403, 404, 409, 422, 429];
const isObject = (value: unknown): value is Record<string, unknown> =>
  typeof value === "object" && value !== null && !Array.isArray(value);
const localFailure = (message: string, code: string) =>
  new ApiFailure(message, { code, outcome: "not-sent" });

// Native session/cookie/CSRF approval belongs to the platform adapter; this client never creates credentials or retries commands.
export function createCareerTransport(platform: PlatformHttp) {
  let base: URL;
  try {
    base = new URL(
      platform.baseUrl.endsWith("/")
        ? platform.baseUrl
        : `${platform.baseUrl}/`,
    );
  } catch {
    throw localFailure(
      "An explicit HTTP API v1 base URL is required.",
      "invalid_api_base",
    );
  }
  if (
    !["https:", "http:"].includes(base.protocol) ||
    base.username ||
    base.password ||
    base.search ||
    base.hash ||
    !base.pathname.endsWith("/api/v1/")
  ) {
    throw localFailure(
      "An explicit HTTP API v1 base URL is required.",
      "invalid_api_base",
    );
  }
  let pending: CommandIdentity | null = null;
  let recovery: Recovery | null = null;
  let refreshing = false;
  let lastRefresh: SavedCareer | null = null;

  const careerPath = (careerId: number) => {
    if (!Number.isSafeInteger(careerId) || careerId < 1)
      throw localFailure(
        "A valid saved career ID is required.",
        "invalid_career",
      );
    return `careers/${careerId}`;
  };

  async function request<T>(
    path: string,
    init: RequestInit,
    decode: (data: unknown) => T,
  ): Promise<ApiResult<T>> {
    let response: Response;
    try {
      response = await platform.fetch(new URL(path, base).href, {
        ...init,
        credentials: platform.credentials,
      });
    } catch (cause) {
      throw new ApiFailure("The server response could not be confirmed.", {
        outcome: "unknown",
        cause,
      });
    }
    let payload: unknown;
    let requestId = response.headers.get("X-Request-ID") ?? undefined;
    try {
      payload = await response.json();
    } catch (cause) {
      throw new ApiFailure(
        `The server response could not be read (${response.status}).`,
        { outcome: "unknown", status: response.status, requestId, cause },
      );
    }
    if (
      isObject(payload) &&
      isObject(payload.meta) &&
      typeof payload.meta.request_id === "string"
    )
      requestId ??= payload.meta.request_id;
    const error =
      isObject(payload) && isObject(payload.error) ? payload.error : null;
    if (!response.ok) {
      const normalized =
        error &&
        typeof error.code === "string" &&
        typeof error.message === "string";
      const details = error && isObject(error.details) ? error.details : null;
      const fields =
        details &&
        isObject(details.fields) &&
        Object.values(details.fields).every(
          (value) =>
            Array.isArray(value) &&
            value.every((message) => typeof message === "string"),
        )
          ? (details.fields as Record<string, string[]>)
          : undefined;
      throw new ApiFailure(
        normalized
          ? (error.message as string)
          : `Request failed (${response.status}).`,
        {
          outcome:
            normalized && rejectedStatuses.includes(response.status)
              ? "rejected"
              : "unknown",
          status: response.status,
          code: normalized ? (error.code as string) : undefined,
          requestId,
          fields,
        },
      );
    }
    try {
      if (!isObject(payload) || !("data" in payload))
        throw new Error("Missing API data envelope.");
      return Object.freeze({ data: decode(payload.data), requestId });
    } catch (cause) {
      throw new ApiFailure("The server returned an unexpected saved result.", {
        outcome: "unknown",
        status: response.status,
        requestId,
        cause,
      });
    }
  }

  return {
    get state(): TransportState {
      return Object.freeze({ pending, recovery, refreshing });
    },

    async mutate<T>(
      command: CareerCommand,
      decode: (data: unknown) => T,
    ): Promise<ApiResult<T>> {
      if (pending || refreshing)
        throw localFailure(
          "Wait for the current saved-career operation to finish.",
          "operation_pending",
        );
      if (recovery)
        throw localFailure(
          "Refresh and reconcile the saved career before another instruction.",
          "recovery_required",
        );
      const path = careerPath(command.careerId);
      const { resource, signal } = command;
      if (
        !resources.includes(resource) ||
        !Number.isSafeInteger(command.body.expected_version) ||
        command.body.expected_version < 1
      ) {
        throw localFailure(
          "A current career version and supported command are required.",
          "invalid_command",
        );
      }
      if (signal?.aborted)
        throw localFailure(
          "The instruction was cancelled before sending.",
          "cancelled_before_send",
        );
      pending = Object.freeze({
        careerId: command.careerId,
        resource: command.resource,
        expectedVersion: command.body.expected_version,
        operationId:
          typeof command.body.operation_id === "string"
            ? command.body.operation_id
            : typeof command.body.idempotency_key === "string"
              ? command.body.idempotency_key
              : undefined,
        fixtureIndex:
          typeof command.body.fixture_index === "number"
            ? command.body.fixture_index
            : undefined,
      });
      const identity = pending;
      lastRefresh = null;
      let dispatched = false;
      try {
        const body = JSON.stringify(command.body);
        const token = await platform.csrfToken();
        if (signal?.aborted)
          throw localFailure(
            "The instruction was cancelled before sending.",
            "cancelled_before_send",
          );
        dispatched = true;
        return await request(
          `${path}/${resource}`,
          {
            method: "POST",
            body,
            signal,
            headers: {
              Accept: "application/json",
              "Content-Type": "application/json",
              "X-XSRF-TOKEN": token,
            },
          },
          decode,
        );
      } catch (cause) {
        const error =
          cause instanceof ApiFailure &&
          (dispatched || cause.outcome === "not-sent")
            ? cause
            : new ApiFailure("The instruction could not be prepared.", {
                outcome: dispatched ? "unknown" : "not-sent",
                cause,
              });
        if (error.outcome === "unknown" || error.status === 409)
          recovery = Object.freeze({
            reason:
              error.outcome === "rejected" && error.status === 409
                ? "stale"
                : "unknown",
            command: identity,
            requestId: error.requestId,
          });
        throw error;
      } finally {
        pending = null;
      }
    },

    async refreshSavedCareer(
      careerId: number,
      signal?: AbortSignal,
    ): Promise<ApiResult<SavedCareer>> {
      if (pending || refreshing)
        throw localFailure(
          "Wait for the current saved-career operation to finish.",
          "operation_pending",
        );
      if (recovery && recovery.command.careerId !== careerId)
        throw localFailure(
          "Refresh the career whose instruction could not be confirmed.",
          "wrong_recovery_career",
        );
      const path = careerPath(careerId);
      refreshing = true;
      lastRefresh = null;
      try {
        const result = await request(
          path,
          { method: "GET", headers: { Accept: "application/json" }, signal },
          (data) => {
            if (
              !isObject(data) ||
              !isObject(data.career) ||
              data.career.id !== careerId ||
              !Number.isSafeInteger(data.career.version) ||
              (data.career.version as number) < 1 ||
              !isObject(data.state)
            ) {
              throw new Error(
                "Invalid saved career identity, version or state.",
              );
            }
            return Object.freeze({
              career: Object.freeze({
                ...data.career,
                id: careerId,
                version: data.career.version as number,
              }),
              state: data.state,
            });
          },
        );
        lastRefresh = result.data;
        return result;
      } finally {
        refreshing = false;
      }
    },

    // Call only after the caller reconciles the specific fixture/contract/ledger outcome with this exact saved response.
    acknowledgeSavedState(snapshot: SavedCareer): void {
      if (
        pending ||
        refreshing ||
        !recovery ||
        snapshot !== lastRefresh ||
        snapshot.career.id !== recovery.command.careerId
      ) {
        throw localFailure(
          "Reconcile the latest refreshed saved state before continuing.",
          "reconciliation_required",
        );
      }
      recovery = null;
      lastRefresh = null;
    },
  };
}
