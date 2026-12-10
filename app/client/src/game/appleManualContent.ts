import { manualSections, type ManualSection, type ManualTopic } from "./manualContent";

const topicAdaptations: Record<
  string,
  Partial<Pick<ManualTopic, "paragraphs" | "bullets">>
> = {
  "starting-and-saving/Saved games": {
    paragraphs: [
      "Moving the app to the background or an interruption pauses its presentation. If the outcome of an action is uncertain when you return, use Refresh Saved Career before trying it again. The local Swift engine reloads the durable career without charging another credit or repeating the previous action. Check fixtures and contracts afterwards because the action may already have completed.",
    ],
    bullets: [
      "Apple identity keeps this device's careers associated with the signed-in player.",
      "A new player begins with 500 durable load credits. Deliberately loading a saved career uses one credit; manual named saves and autosaves do not.",
      "The first ordinary deliberate load changes the balance from 500 to 499. Returning with the same Apple identity preserves the exact remaining balance and never tops it up.",
      "Autosaves protect normal career progress, and named slots let you keep deliberate checkpoints.",
      "Retiring or deleting an individual career is archive-safe: retained original archives prevent removal of data they still require.",
      "Full account deletion is unavailable while retained original archives block it.",
    ],
  },
  "starting-and-saving/Access": {
    paragraphs: [
      "The Apple build uses device-native Apple identity. There is no separate game credential form or approval queue, and gameplay remains available through the offline Swift engine after identity has been established. Signing out or Apple credential revocation closes access; it does not silently delete careers, retained archives, credits, or the local ledger and account claim.",
    ],
  },
  "the-manager's-office/Main menu": {
    bullets: [
      "Office summarises the club and the next required action.",
      "Squad shows every player, availability and season information.",
      "Pick Team controls the starting eleven, substitutes, formation and mentality.",
      "Tables and Fixtures cover competitions and the playing calendar.",
      "Report holds the current match report.",
      "Market covers transfers, contracts and offers.",
      "Finance covers the club's money and weekly movement.",
      "Career covers the board, manager, youth and stadium.",
      "Store shows the local load-credit balance and chairman options supported by this Apple build.",
    ],
  },
  "matchday/The match viewer": {
    paragraphs: [
      "On narrow screens, the score, match minute and playback controls remain in a bar at the bottom while you scroll. When a tactical or substitution panel is open, the bar offers Return to Match.",
      "The Swift engine resolves and saves the authoritative match before replay. Formation and substitution changes are admitted in batches against the latest live state; they update the saved managed-team state but never rerun generated replay actions.",
    ],
    bullets: [
      "Players move through a full match timeline with detailed action commentary.",
      "Use Play for normal speed, or choose 2×, 3× or Max Speed.",
      "Goals pause the action briefly and display a retro GOAL announcement.",
      "Team colours identify each side beside the score. Clubs use traditional home colours and simplified documented away and third strips where available. The visiting side changes strip when colours clash; a contrasting fallback is used if the club’s alternatives still clash or are not documented.",
      "Tactics and substitutions pause play while changes are made.",
      "The live tactics panel can change formation, all seven team instructions and each player's position in the selected shape before play resumes.",
      "A managed-player injury pauses the match and opens substitutions with the injury identified. Each team may make no more than three substitutions. If all three have been used, the manager is notified and can open tactics to reorganise the available players.",
      "A match can contain no more than three injury events in total.",
    ],
  },
  "career-development/Season completion": {
    paragraphs: [
      ...manualSections.find((section) => section.id === "career-development")!.topics.find((topic) => topic.title === "Season completion")!.paragraphs,
      "Continue follows the next available capability through required decisions, preseason weeks and the next exact fixture. A neutral final keeps Full Text when watched and uses Instant Result when simulated. The season presentation and review finish with one acknowledgement; there is no bulk season-skip action in this interface.",
    ],
  },
  "store-and-account/Save-credit packages": {
    paragraphs: [
      "The Apple build starts a new player with 500 durable load credits and shows the remaining balance before a deliberate load. Named saves and autosaves are free. Additional credit commerce is outside this build.",
    ],
  },
  "store-and-account/Payments": {
    paragraphs: [
      "Apple identity associates the local career library with the player. This build makes no entitlement-commerce promise; the displayed credit ledger and offline Swift saves are the available account features.",
    ],
  },
  "accessibility-and-help/Reading the interface": {
    paragraphs: [
      "The interface uses text labels as well as colour. Tables use semantic headings, player ratings retain their word descriptions and interactive controls provide accessible names.",
      "Presentation settings are available before a career loads and persist on the device. They cover playback speed, camera, commentary filter, text-only play, player style, effects, crowd, music, large text and reduced motion. Effects, crowd and music start off; reduced motion follows the device preference until you choose explicitly.",
      "Use portrait or landscape orientation as space allows. Touch controls and keyboard navigation reach the same labelled actions.",
    ],
  },
  "accessibility-and-help/If something goes wrong": {
    bullets: [
      "Backgrounding or another interruption pauses presentation; refresh the saved career before repeating an action whose outcome is uncertain.",
      "Retry loading when the save room is temporarily unavailable.",
      "The minimum valid XI is eleven available players. A natural goalkeeper can only be assigned to the GK slot; other positional mismatches and an empty bench produce assistant advice rather than blocking kick-off.",
      "Complete required pre-season or decision steps before attempting to skip ahead.",
    ],
  },
};

export const appleManualSections: ManualSection[] = manualSections.map(
  (section) => ({
    ...section,
    topics: section.topics.map((topic) => ({
      ...topic,
      ...topicAdaptations[`${section.id}/${topic.title}`],
    })),
  }),
);
