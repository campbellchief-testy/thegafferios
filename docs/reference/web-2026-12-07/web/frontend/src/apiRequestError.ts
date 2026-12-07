export class ApiRequestError extends Error {
  readonly status: number;
  readonly requestId?: string;
  constructor(status: number, message: string, requestId?: string) {
    super(message);
    this.status = status;
    this.requestId = requestId;
  }
}

export function writeOutcomeIsUncertain(error: unknown): boolean {
  return !(error instanceof ApiRequestError) || error.status >= 500;
}
