export type AuthenticatedSession = Readonly<{ user_id: number }>;

export async function fetchAuthenticatedSession(
  fetcher: typeof fetch = fetch,
): Promise<AuthenticatedSession> {
  const response = await fetcher("/game/phase0/authenticated", {
    credentials: "same-origin",
    headers: { Accept: "application/json" },
  });

  if (!response.ok) {
    throw new Error(`Session request failed with status ${response.status}`);
  }

  return (await response.json()) as AuthenticatedSession;
}
