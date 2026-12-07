export function managerChangedClub(
  loadedClub: string | undefined,
  manager: { status: string; club_name: string | null },
): manager is { status: string; club_name: string } {
  return (
    manager.status === "employed" &&
    typeof manager.club_name === "string" &&
    manager.club_name.length > 0 &&
    manager.club_name !== loadedClub
  );
}
