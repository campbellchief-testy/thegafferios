import {
  applyEditorialVoice,
  publicationForSeed,
  publicationStrapline,
  type NewspaperTone,
} from "./newspaperBrand";

export type SeasonLaunchStory = {
  masthead: string;
  publicationTone: NewspaperTone;
  strapline: string;
  headline: string;
  deck: string;
  chairmanQuote: string;
  managerQuote: string;
  supporterQuote: string;
};

function hash(value: string) {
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

export function buildSeasonLaunchStory(input: {
  clubName: string;
  division: string;
  season: number;
  objective: string;
  boardConfidence: number;
  previousSeason?: {
    club_name: string;
    division: string;
    position: number;
    champion?: boolean;
    promoted?: boolean;
    relegated?: boolean;
  };
}): SeasonLaunchStory {
  const seed = hash(`${input.clubName}|${input.division}|${input.season}`);
  const mood =
    input.boardConfidence >= 70
      ? "optimism is running through the boardroom"
      : input.boardConfidence >= 45
        ? "the board expects measurable progress"
        : "the chairman has demanded a convincing response";
  const previous = input.previousSeason;
  const champion = previous
    ? (previous.champion ?? previous.position === 1)
    : false;
  const promoted = previous
    ? (previous.promoted ??
      (previous.division !== "Premier League" && previous.position <= 2))
    : false;
  const headline =
    previous && champion
      ? `CHAMPIONS! ${previous.club_name.toUpperCase()} RULE THE LEAGUE`
      : previous && promoted
        ? `UP THEY GO! ${previous.club_name.toUpperCase()} WIN PROMOTION`
        : previous?.relegated
          ? `${previous.club_name.toUpperCase()} PLOT RETURN AFTER DROP AGONY`
          : pick(
              [
                `${input.clubName.toUpperCase()} READY TO ROAR`,
                `GAME ON! A NEW DAWN FOR ${input.clubName.toUpperCase()}`,
                `FANS DARE TO DREAM BEFORE BIG KICK-OFF`,
                `${input.clubName.toUpperCase()} LAY DOWN SEASON MARKER`,
              ],
              seed,
              1,
            );
  const retrospective =
    previous && champion
      ? `Last season ended with ${previous.club_name} lifting the ${previous.division} title.`
      : previous && promoted
        ? `Last season ended in promotion after a ${previous.position}${ordinalSuffix(previous.position)}-place finish in the ${previous.division}.`
        : previous?.relegated
          ? `Relegation last season has made an immediate response the priority.`
          : "";

  const publication = publicationForSeed(seed);
  const editorialCopy = applyEditorialVoice(
    publication,
    headline,
    `${retrospective}${retrospective ? " " : ""}With the first friendly almost upon us, ${mood}. The target is clear: ${input.objective.toLowerCase()}.`,
  );

  return {
    masthead: publication.masthead,
    publicationTone: publication.tone,
    strapline: publicationStrapline(
      publication,
      `SEASON ${input.season} CURTAIN-RAISER · ${input.division.toUpperCase()}`,
    ),
    headline: editorialCopy.headline,
    deck: editorialCopy.deck,
    chairmanQuote: pick(
      [
        `“We have backed the manager and now we want a season the supporters can be proud of. ${input.objective}.”`,
        `“The foundations are in place. We expect the manager and players to meet the challenge: ${input.objective}.”`,
        `“There is real anticipation around the club. Our expectation is simple — ${input.objective.toLowerCase()}.”`,
      ],
      seed,
      2,
    ),
    managerQuote: pick(
      [
        "“The work starts now. We know what is expected and we are ready to build momentum.”",
        "“Budgets matter, but standards matter more. We want a team the crowd recognises as its own.”",
        "“Pre-season gives every player a chance to make a case. We intend to be ready when the league begins.”",
      ],
      seed,
      3,
    ),
    supporterQuote: pick(
      [
        "“A new season always brings belief. Give us energy, ambition and something to sing about.”",
        "“We have studied the fixtures already. Now we want to see a side that plays without fear.”",
        "“The talk is over soon. The terraces are ready and expectations are rising.”",
      ],
      seed,
      4,
    ),
  };
}

function ordinalSuffix(position: number): string {
  if (position % 100 >= 11 && position % 100 <= 13) return "th";
  return position % 10 === 1
    ? "st"
    : position % 10 === 2
      ? "nd"
      : position % 10 === 3
        ? "rd"
        : "th";
}
