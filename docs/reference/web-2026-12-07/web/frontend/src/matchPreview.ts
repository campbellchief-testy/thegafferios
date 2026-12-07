import type { MatchResult } from "./newspaper";
import {
  applyEditorialVoice,
  publicationForSeed,
  publicationStrapline,
  type NewspaperTone,
} from "./newspaperBrand";

export type MatchPreviewStory = {
  masthead: string;
  publicationTone: NewspaperTone;
  strapline: string;
  headline: string;
  deck: string;
  formLine: string;
  boardLine: string;
  supporterLine: string;
};

const fractionalPrices = [
  [1, 5],
  [2, 9],
  [1, 4],
  [2, 7],
  [1, 3],
  [4, 9],
  [1, 2],
  [4, 7],
  [4, 6],
  [8, 11],
  [4, 5],
  [5, 6],
  [10, 11],
  [1, 1],
  [11, 10],
  [6, 5],
  [5, 4],
  [11, 8],
  [6, 4],
  [13, 8],
  [7, 4],
  [15, 8],
  [2, 1],
  [9, 4],
  [5, 2],
  [11, 4],
  [3, 1],
  [7, 2],
  [4, 1],
  [9, 2],
  [5, 1],
  [6, 1],
  [7, 1],
  [8, 1],
  [10, 1],
] as const;

function hash(value: string): number {
  let result = 2166136261;
  for (const character of value) {
    result ^= character.charCodeAt(0);
    result = Math.imul(result, 16777619);
  }
  return result >>> 0;
}

function pick<T>(items: readonly T[], seed: number, offset: number): T {
  return items[(seed + offset) % items.length];
}

export function fractionalOdds(probability: number): string {
  const boundedProbability = Math.max(1, Math.min(99, probability)) / 100;
  const [numerator, denominator] = fractionalPrices.reduce((best, price) => {
    const bestProbability = best[1] / (best[0] + best[1]);
    const priceProbability = price[1] / (price[0] + price[1]);
    return Math.abs(priceProbability - boundedProbability) <
      Math.abs(bestProbability - boundedProbability)
      ? price
      : best;
  });
  return numerator === denominator ? "EVENS" : `${numerator}/${denominator}`;
}

export function matchPreviewPerspective(
  homeClub: string,
  awayClub: string,
  managedClub: string,
): { clubName: string; opponent: string; neutral: boolean } {
  if (homeClub === managedClub) {
    return { clubName: managedClub, opponent: awayClub, neutral: false };
  }
  if (awayClub === managedClub) {
    return { clubName: managedClub, opponent: homeClub, neutral: false };
  }

  return { clubName: homeClub, opponent: awayClub, neutral: true };
}

export function buildMatchPreview(input: {
  clubName: string;
  opponent: string;
  competition: string;
  clubChance: number;
  opponentChance: number;
  recentResults: readonly MatchResult[];
  boardConfidence: number;
  editionKey: string;
  overconfidentFavourite?: boolean;
  competitionRound?: number;
  competitionLeg?: number | null;
  neutralFinal?: boolean;
}): MatchPreviewStory {
  const seed = hash(
    `${input.editionKey}|${input.clubName}|${input.opponent}|${input.clubChance}|${input.recentResults.join("")}`,
  );
  const formScore = input.recentResults.reduce(
    (total, result) => total + (result === "W" ? 2 : result === "L" ? -2 : 0),
    0,
  );
  const closeMatch = Math.abs(input.clubChance - input.opponentChance) <= 8;
  const club = input.clubName.toUpperCase();
  const opponent = input.opponent.toUpperCase();
  const cupCompetition = [
    "FA Cup",
    "League Cup",
    "European Cup",
    "Cup Winners' Cup",
    "UEFA Cup",
  ].includes(input.competition);
  const final =
    (input.competition === "European Cup" && input.competitionRound === 4) ||
    (["Cup Winners' Cup", "UEFA Cup"].includes(input.competition) &&
      input.competitionRound === 5) ||
    (["FA Cup", "League Cup"].includes(input.competition) &&
      input.competitionRound === 7);
  const underdog = input.clubChance + 10 < input.opponentChance;
  const favourite = input.clubChance > input.opponentChance + 10;

  const headlines = final
    ? underdog
      ? [
          `${club} DREAM OF A CUP FINAL SHOCK`,
          `90 MINUTES FROM IMMORTALITY FOR ${club}`,
          `${club} READY TO ROCK FAVOURITES ${opponent}`,
        ]
      : favourite
        ? [
            `${club} TIPPED FOR CUP GLORY`,
            `ONE MORE WIN! ${club} EYE THE PRIZE`,
            `${opponent} STAND IN WAY OF ${club} GLORY`,
          ]
        : [
            `GLORY OR AGONY! CUP FINAL TOO CLOSE TO CALL`,
            `${club} AND ${opponent} IN DATE WITH DESTINY`,
            `WINNER TAKES ALL IN CUP SHOWDOWN`,
          ]
    : cupCompetition
      ? input.competitionLeg === 1
        ? [
            `EURO MISSION STARTS HERE FOR ${club}`,
            `${club} FACE FIRST-LEG ACID TEST`,
            `${club} OUT TO DRAW FIRST BLOOD`,
          ]
        : underdog
          ? [
              `${club} DREAM OF CUP GIANT-KILLING`,
              `${club} READY TO ROCK FAVOURITES`,
              `${opponent} WARNED: ${club} BELIEVE`,
            ]
          : [
              `${club} EYE NEXT-ROUND PRIZE`,
              `CUP DREAM ON THE LINE FOR ${club}`,
              `${opponent} STAND IN ${club}'S WAY`,
            ]
      : input.overconfidentFavourite
        ? [
            `COCKY ${club} EXPECT TO CASH IN`,
            `${club} ODDS-ON TO DELIVER`,
            `${opponent} FACE MISSION IMPOSSIBLE`,
          ]
        : closeMatch
          ? [
              `TOO CLOSE TO CALL`,
              `${club} AND ${opponent} SET FOR A BELTER`,
              `NOTHING TO SPLIT BIG-MATCH RIVALS`,
            ]
          : input.clubChance > input.opponentChance
            ? [
                `${club} HOT TIPS TO TAKE THE SPOILS`,
                `GAFFER'S MEN ODDS-ON TO DELIVER`,
                `${opponent} FACE AFTERNOON OF PAIN`,
              ]
            : [
                `${club} READY TO ROCK THE ODDS`,
                `GAFFER PLOTS GIANT-KILLING`,
                `${opponent} WARNED: ${club} BELIEVE`,
              ];
  const decks = final
    ? [
        `${input.clubName} are ninety minutes from lifting the ${input.competition}, with ${input.opponent} carrying the same dream into the showpiece.`,
        `The form book ${favourite ? `favours ${input.clubName}` : underdog ? `favours ${input.opponent}` : "can barely separate the finalists"}, but a season's cup work now rests on one decisive contest.`,
      ]
    : cupCompetition
      ? underdog
        ? [
            `${input.clubName}'s ${input.competition} campaign reaches a defining night, with the underdogs chasing a memorable upset and progress to the next round.`,
            `${input.opponent} start as favourites, leaving ${input.clubName} with the chance to produce a memorable upset.`,
          ]
        : [
            `${input.clubName}'s ${input.competition} campaign reaches another defining night, with progress to the next round the prize.`,
            `${favourite ? `${input.clubName} are expected to advance, although cup football rarely respects a script.` : `Little separates the sides before a tie carrying the promise of another cup round.`}`,
          ]
      : input.overconfidentFavourite
        ? [
            `${input.clubName} are stronger and shorter-priced, but still have to justify that confidence against ${input.opponent}.`,
            `Expectation rests firmly on ${input.clubName}; the danger is treating a favourable forecast as a finished result.`,
          ]
        : closeMatch
          ? [
              `The form book offers few clues as two evenly matched sides prepare for a contest that could turn on one moment.`,
              `Bookmakers can barely split the teams, leaving both sets of supporters dreaming of a decisive afternoon.`,
            ]
          : input.clubChance > input.opponentChance
            ? [
                `${input.clubName} carry the shorter price, but the manager has warned that expectation must still be earned on the pitch.`,
                `The numbers favour the Gaffer, with ${input.opponent} arriving in search of a result that would upset the forecasts.`,
              ]
            : [
                `${input.opponent} have the bookmakers' confidence, though the Gaffer believes organisation and courage can overturn the forecast.`,
                `Few outside the home dressing room expect an easy afternoon for ${input.clubName} — exactly how the manager may prefer it.`,
              ];

  const formLine = input.neutralFinal
    ? `Neutral ground awaits ${input.clubName} and ${input.opponent}, with neither finalist carrying home advantage.`
    : input.recentResults.length === 0
      ? "With no recent results to judge, the opening exchanges may reveal everything."
      : formScore >= 4
        ? `Form is firmly behind ${input.clubName}: ${input.recentResults.join(" · ")} has optimism rising.`
        : formScore <= -4
          ? `${input.recentResults.join(" · ")} makes uncomfortable reading; a response is expected today.`
          : `Recent form is mixed (${input.recentResults.join(" · ")}), with consistency still proving elusive.`;
  const boardLine = input.neutralFinal
    ? `NEUTRAL FINAL · Both boards know the ${input.competition} will be decided here.`
    : input.boardConfidence >= 70
      ? `CHAIRMAN'S VIEW · Approval stands at ${input.boardConfidence}% and the manager has strong boardroom backing.`
      : input.boardConfidence < 35
        ? `CHAIRMAN'S VIEW · Approval is only ${input.boardConfidence}%; the directors need convincing.`
        : `CHAIRMAN'S VIEW · Approval sits at ${input.boardConfidence}%, steady but still dependent on results.`;
  const supporterLines = input.overconfidentFavourite
    ? [
        `THE TERRACES SAY · Expectations are high, but supporters know favourites still have to perform.`,
        `THE TERRACES SAY · The faithful anticipate a win without taking the opposition for granted.`,
      ]
    : formScore >= 4
      ? [
          `THE TERRACES SAY · Confidence is high and supporters expect the side to play on the front foot.`,
          `THE TERRACES SAY · Scarves are aloft and belief is spreading well beyond the turnstiles.`,
        ]
      : formScore <= -4
        ? [
            `THE TERRACES SAY · The faithful will back the shirt, but patience is beginning to wear thin.`,
            `THE TERRACES SAY · Supporters want urgency, bravery and something worth cheering today.`,
          ]
        : input.clubChance >= input.opponentChance
          ? [
              `THE TERRACES SAY · The crowd sense an opportunity and will expect the Gaffer to seize it.`,
              `THE TERRACES SAY · Cautious optimism is the mood around the ground before kick-off.`,
            ]
          : [
              `THE TERRACES SAY · The underdog tag has brought a defiant mood to the turnstiles.`,
              `THE TERRACES SAY · Nobody expects a procession; the crowd are ready to make this difficult.`,
            ];

  const publication = publicationForSeed(seed);
  const editorialCopy = applyEditorialVoice(
    publication,
    pick(headlines, seed, 7),
    pick(decks, seed, 13),
  );

  return {
    masthead: publication.masthead,
    publicationTone: publication.tone,
    strapline: publicationStrapline(
      publication,
      `${input.competition.toUpperCase()} · BIG MATCH PREVIEW`,
    ),
    headline: editorialCopy.headline,
    deck: editorialCopy.deck,
    formLine,
    boardLine,
    supporterLine: pick(supporterLines, seed, 19),
  };
}
