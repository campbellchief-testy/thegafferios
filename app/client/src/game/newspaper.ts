import {
  applyEditorialVoice,
  publicationForSeed,
  publicationStrapline,
  type NewspaperTone,
} from "./newspaperBrand";

export type MatchResult = "W" | "D" | "L";

export type MatchCoveragePerspective = {
  clubName: string;
  opponent: string;
  isHome: boolean;
  managedClubInFixture: boolean;
};

export function matchCoveragePerspective(
  homeClub: string,
  awayClub: string,
  managedClub: string,
  cupWinner?: string | null,
): MatchCoveragePerspective {
  const managedClubInFixture = [homeClub, awayClub].includes(managedClub);
  const validCupWinner = [homeClub, awayClub].includes(cupWinner ?? "")
    ? cupWinner
    : null;
  const clubName = managedClubInFixture
    ? managedClub
    : (validCupWinner ?? homeClub);

  return {
    clubName,
    opponent: clubName === homeClub ? awayClub : homeClub,
    isHome: clubName === homeClub,
    managedClubInFixture,
  };
}

type CompletedFixture = {
  date: string;
  home_club: string;
  away_club: string;
  home_goals: number | null;
  away_goals: number | null;
};

export type NewspaperStory = {
  masthead: string;
  publicationTone: NewspaperTone;
  strapline: string;
  headline: string;
  deck: string;
  formLine: string;
  boardMood: string;
  chairmanQuote: string | null;
  dressingRoomQuote: string | null;
  fanQuote: string | null;
  tableLine: string | null;
  raceLine: string | null;
  contextLabel: "SEASON" | "CUP" | "EUROPE" | null;
  leaderPhrase: string | null;
};

export type SeasonNarrativeContext = {
  kind:
    | "champions"
    | "title-race"
    | "european-race"
    | "promotion-race"
    | "relegation-battle"
    | "top-half"
    | "mid-table"
    | "none";
  label: string;
  detail: string;
  points_gap: number;
  matches_remaining: number;
  is_inside_target?: boolean;
  championship_clinched_now?: boolean;
};

type LiveLeaguePosition = {
  division?: string;
  position: number;
  points: number;
  leaderPoints: number;
  runnerUpPoints: number;
  played: number;
  divisionSize: number;
  championshipClinched: boolean;
  europeanQualificationPoints?: number | null;
  europeanFirstOutsidePoints?: number | null;
};

/**
 * A restored match report can contain the narrative snapshot saved before the
 * final league table refresh. Reconcile league-race coverage with the live
 * table so the newspaper never repeats the pre-match points gap.
 */
export function reconcileTitleRaceContext(
  context: SeasonNarrativeContext | null | undefined,
  table: LiveLeaguePosition | null | undefined,
): SeasonNarrativeContext | null | undefined {
  if (!context || !table) {
    return context;
  }

  const matchesRemaining = Math.max(
    0,
    (table.divisionSize - 1) * 2 - table.played,
  );

  if (context.kind === "european-race") {
    const qualificationPoints = table.europeanQualificationPoints;
    if (table.division !== "Premier League" || qualificationPoints == null) {
      return context;
    }

    const inside = table.position <= 2;
    const pointsGap = inside
      ? Math.max(
          0,
          table.points - (table.europeanFirstOutsidePoints ?? table.points),
        )
      : Math.max(0, qualificationPoints - table.points);
    const gapLabel = `${pointsGap} point${pointsGap === 1 ? "" : "s"}`;
    const qualificationLabel = "European qualification places";

    return {
      ...context,
      label: inside
        ? `In the ${qualificationLabel}`
        : "Chasing European qualification",
      detail: inside
        ? pointsGap === 0
          ? `Holding a ${qualificationLabel} place on goal difference with ${matchesRemaining} league matches remaining.`
          : `${gapLabel} clear of the ${qualificationLabel} line with ${matchesRemaining} league matches remaining.`
        : pointsGap === 0
          ? `Level on points with the ${qualificationLabel} line with ${matchesRemaining} league matches remaining.`
          : `${gapLabel} short of the ${qualificationLabel} line with ${matchesRemaining} league matches remaining.`,
      points_gap: pointsGap,
      matches_remaining: matchesRemaining,
      is_inside_target: inside,
    };
  }

  if (!["title-race", "champions"].includes(context.kind)) {
    return context;
  }

  const leading = table.position === 1;
  const pointsGap = Math.max(
    0,
    leading
      ? table.points - table.runnerUpPoints
      : table.leaderPoints - table.points,
  );
  const gapLabel = `${pointsGap} point${pointsGap === 1 ? "" : "s"}`;

  if (leading && table.championshipClinched) {
    const clinchedNow =
      context.kind === "title-race"
        ? true
        : (context.championship_clinched_now ?? false);
    return {
      ...context,
      kind: "champions",
      label: "League champions",
      detail: `Champions with ${matchesRemaining} league matches remaining after building an unassailable ${gapLabel} lead.`,
      points_gap: pointsGap,
      matches_remaining: matchesRemaining,
      championship_clinched_now: clinchedNow,
    };
  }

  return {
    ...context,
    label: leading ? "Leading the title race" : "In the title race",
    detail: leading
      ? pointsGap === 0
        ? `Level on points at the top with ${matchesRemaining} league matches remaining.`
        : `${gapLabel} clear with ${matchesRemaining} league matches remaining.`
      : `${gapLabel} off the lead with ${matchesRemaining} league matches remaining.`,
    points_gap: pointsGap,
    matches_remaining: matchesRemaining,
  };
}

const straplines = [
  "LATE FINAL · MATCH EDITION",
  "THE VOICE OF THE TERRACES",
  "SPORTS FINAL · ALL THE ACTION",
  "FIRST WITH THE FINAL WHISTLE",
  "SPECIAL FOOTBALL EDITION",
];

function hash(value: string): number {
  let result = 2166136261;
  for (let index = 0; index < value.length; index += 1) {
    result ^= value.charCodeAt(index);
    result = Math.imul(result, 16777619);
  }
  return result >>> 0;
}

function pick<T>(items: T[], seed: number, offset: number): T {
  return items[(seed + offset) % items.length];
}

function ordinal(value: number): string {
  const remainder = value % 100;
  if (remainder >= 11 && remainder <= 13) return `${value}th`;
  return `${value}${value % 10 === 1 ? "st" : value % 10 === 2 ? "nd" : value % 10 === 3 ? "rd" : "th"}`;
}

function competitionStageLabel(competition: string, round: number): string {
  if (["FA Cup", "League Cup"].includes(competition)) {
    if (round === 7) return "the final";
    if (round === 6) return "the semi-finals";
    if (round === 5) return "the quarter-finals";
    return `round ${round}`;
  }
  if (competition === "European Cup") {
    if (round === 4) return "the final";
    if (round === 3) return "the group stage";
    return `round ${round}`;
  }
  if (["Cup Winners' Cup", "UEFA Cup"].includes(competition)) {
    if (round === 5) return "the final";
    if (round === 4) return "the semi-finals";
    if (round === 3) return "the quarter-finals";
    return `round ${round}`;
  }
  return `round ${round}`;
}

function domesticDivisionTier(
  division: string | null | undefined,
): number | null {
  const tiers: Record<string, number> = {
    "Premier League": 1,
    Championship: 2,
    "League One": 3,
    "League Two": 4,
    "English non-league": 5,
    "England non-league": 5,
  };

  return division ? (tiers[division] ?? null) : null;
}

function competitionExpectationAssessment(
  competition: string,
  round: number,
  expectation: string | null | undefined,
): { outcome: "below" | "met" | "exceeded"; verdict: string } | null {
  if (!expectation) return null;
  const european = ["European Cup", "Cup Winners' Cup", "UEFA Cup"].includes(
    competition,
  );
  const targetRound = /major cup honours/i.test(expectation)
    ? competition === "European Cup"
      ? 4
      : european
        ? 5
        : 6
    : /latter stages/i.test(expectation)
      ? european
        ? 3
        : 5
      : /serious cup run/i.test(expectation)
        ? european
          ? 2
          : 4
        : european
          ? 2
          : 3;
  const outcome =
    round < targetRound ? "below" : round > targetRound ? "exceeded" : "met";
  const stage = competitionStageLabel(competition, round);
  const verdict =
    outcome === "below"
      ? `The board asked the club to ${expectation.toLowerCase()}, and an exit at ${stage} falls short of that expectation.`
      : outcome === "exceeded"
        ? `The run to ${stage} went beyond the board's expectation to ${expectation.toLowerCase()}.`
        : `Reaching ${stage} met the board's expectation to ${expectation.toLowerCase()}.`;

  return { outcome, verdict };
}

function titleRaceCoverage(input: {
  clubName: string;
  opponent: string;
  club: string;
  opponentUppercase: string;
  result: MatchResult;
  leaguePosition?: number | null;
  context: SeasonNarrativeContext;
}): { headlines: string[]; decks: string[] } {
  const leading =
    input.leaguePosition === 1 ||
    input.context.label.toLowerCase().includes("leading");
  const gap = Math.max(0, input.context.points_gap);
  const matches = input.context.matches_remaining;
  const chasingGap =
    gap === 0
      ? "level on points with the leaders"
      : `${gap} point${gap === 1 ? "" : "s"} off the lead`;

  if (leading && gap >= 10) {
    if (input.result === "W") {
      return {
        headlines: [
          `TITLE IN SIGHT AS ${input.club} ROMP ON`,
          `${input.club} LEAVE RIVALS IN THEIR WAKE`,
          `CATCH US IF YOU CAN! ${input.club} STORM CLEAR`,
        ],
        decks: [
          `${input.clubName} beat ${input.opponent} and remain ${gap} points clear with ${matches} league matches remaining, tightening their grip on the title race.`,
          `The leaders answer every challenge and preserve a commanding ${gap}-point advantage at the top of the table.`,
        ],
      };
    }
    if (input.result === "L") {
      return {
        headlines: [
          `${input.club} SLIP — BUT CROWN STAYS IN SIGHT`,
          `${input.opponentUppercase} LAND A BLOW, ${input.club} STILL CLEAR`,
          `LEADERS ROCKED BUT NOT RATTLED`,
        ],
        decks: [
          `${input.clubName} are beaten by ${input.opponent}, but a ${gap}-point lead means the setback dents rather than derails their title charge.`,
          `The leaders finally falter, yet their commanding advantage leaves rivals with a mountain still to climb.`,
        ],
      };
    }
    return {
      headlines: [
        `${input.club} HELD — BUT STILL MILES CLEAR`,
        `DROPPED POINTS, NO TITLE PANIC`,
        `${input.club} KEEP IRON GRIP ON TOP SPOT`,
      ],
      decks: [
        `${input.clubName} are held by ${input.opponent}, but remain ${gap} points clear and firmly in control of the title race.`,
        `Two points are dropped, yet a substantial ${gap}-point cushion means the destination of the title remains in the leaders' hands.`,
      ],
    };
  }

  if (leading && gap >= 6) {
    if (input.result === "W") {
      return {
        headlines: [
          `${input.club} TIGHTEN TITLE GRIP`,
          `${input.club} OPEN UP TITLE DAYLIGHT`,
          `CATCH US IF YOU CAN! ${input.club} MARCH ON`,
        ],
        decks: [
          `${input.clubName} retain a healthy ${gap}-point lead after victory over ${input.opponent}, with ${matches} matches left to negotiate.`,
          `Another win preserves a ${gap}-point advantage and forces every chasing club to wait for a collapse that is not coming yet.`,
        ],
      };
    }
    if (input.result === "L") {
      return {
        headlines: [
          `${input.opponentUppercase} BLOW TITLE RACE OPEN`,
          `${input.club} SLIP — BUT STAY IN CHARGE`,
          `RIVALS SNIFF CHANCE AFTER ${input.club} DEFEAT`,
        ],
        decks: [
          `${input.clubName}'s lead still stands at ${gap} points despite defeat, though their rivals finally have encouragement.`,
          `The leaders lose, but their hard-earned cushion absorbs the blow and keeps the title firmly within reach.`,
        ],
      };
    }
    return {
      headlines: [
        `${input.club} HELD BUT STILL CALL THE SHOTS`,
        `LEADERS DROP TWO — AND SHRUG IT OFF`,
        `${input.club} STAY CLEAR DESPITE STALEMATE`,
      ],
      decks: [
        `${input.clubName} settle for a point against ${input.opponent}, but their ${gap}-point advantage still offers valuable protection.`,
        `The leaders miss the chance to pull further clear without surrendering control of the title race.`,
      ],
    };
  }

  if (leading && gap >= 3) {
    if (input.result === "W") {
      return {
        headlines: [
          `${input.club} KEEP TITLE RIVALS AT BAY`,
          `LEADERS HOLD NERVE IN TITLE SCRAP`,
          `${input.club} MAKE THEIR POINT AT THE TOP`,
        ],
        decks: [
          `${input.clubName} preserve a useful ${gap}-point lead with victory over ${input.opponent}.`,
          `A ${gap}-point advantage keeps the pursuers at a distance, although the title race remains far from settled.`,
        ],
      };
    }
    if (input.result === "L") {
      return {
        headlines: [
          `${input.club} FEEL THE HEAT AT THE TOP`,
          `${input.opponentUppercase} KICK TITLE DOOR OPEN`,
          `RIVALS POUNCE AS LEADERS STUMBLE`,
        ],
        decks: [
          `${input.clubName}'s ${gap}-point advantage now feels less comfortable after defeat to ${input.opponent}.`,
          `A useful cushion is reduced to a source of tension as the leaders invite their rivals back into contention.`,
        ],
      };
    }
    return {
      headlines: [
        `${input.club} HELD — NOW IT'S GAME ON`,
        `TITLE RIVALS CHEER ${input.club} STALEMATE`,
        `LEADERS LEAVE THE DOOR WIDE OPEN`,
      ],
      decks: [
        `${input.clubName} remain ${gap} points clear, but a draw with ${input.opponent} ensures the title race stays alive.`,
        `The leaders retain an advantage while giving the chasing pack reason to believe the gap can still be closed.`,
      ],
    };
  }

  if (leading) {
    const advantage =
      gap === 0 ? "goal difference" : `${gap} point${gap === 1 ? "" : "s"}`;
    if (input.result === "W") {
      return {
        headlines: [
          `${input.club} HOLD NERVE IN TITLE THRILLER`,
          `LEADERS WIN AS HEAT TURNS UP`,
          `${input.club} STAND TALL AT THE SUMMIT`,
        ],
        decks: [
          `${input.clubName} remain top by ${advantage} after a vital victory over ${input.opponent}.`,
          `Every point matters with the leaders separated from their pursuers by the finest of margins.`,
        ],
      };
    }
    if (input.result === "L") {
      return {
        headlines: [
          `${input.club} TITLE GRIP SLIPS`,
          `${input.opponentUppercase} ROCK THE LEADERS`,
          `GAME ON! TITLE RACE BLOWN WIDE OPEN`,
        ],
        decks: [
          `${input.clubName}'s slender advantage is under severe pressure after defeat to ${input.opponent}.`,
          `The leaders stumble with almost no cushion to protect them from the chasing pack.`,
        ],
      };
    }
    return {
      headlines: [
        `NO ROOM TO BREATHE FOR ${input.club}`,
        `${input.club} DRAW TURNS UP TITLE HEAT`,
        `RIVALS SNAP AT ${input.club}'S HEELS`,
      ],
      decks: [
        `${input.clubName} stay top by ${advantage}, but two dropped points against ${input.opponent} keep the race on a knife edge.`,
        `The leaders remain in front without creating any breathing space between themselves and their pursuers.`,
      ],
    };
  }

  if (gap <= 2) {
    return input.result === "W"
      ? {
          headlines: [
            `${input.club} TURN THE SCREW ON TITLE LEADERS`,
            `${input.club} MOVE WITHIN TITLE STRIKING DISTANCE`,
            `WATCH OUT! ${input.club} CLOSE IN`,
          ],
          decks: [
            `${input.clubName} are ${chasingGap} after beating ${input.opponent}.`,
            `Victory leaves the title contenders breathing down the leaders' necks with ${matches} matches remaining.`,
          ],
        }
      : input.result === "L"
        ? {
            headlines: [
              `${input.club} BLOW CHANCE TO HIT THE TOP`,
              `TITLE NERVES JANGLE AFTER ${input.club} FLOP`,
              `${input.opponentUppercase} HALT ${input.club}'S TITLE CHARGE`,
            ],
            decks: [
              `${input.clubName} lose ground at the worst possible moment after defeat to ${input.opponent}.`,
              `A title race separated by fine margins swings away from ${input.clubName}, at least for now.`,
            ],
          }
        : {
            headlines: [
              `NO ROOM TO BREATHE IN TITLE RACE`,
              `${input.club} STAY GLUED TO LEADERS`,
              `GAME ON AFTER TITLE STALEMATE`,
            ],
            decks: [
              `${input.clubName} remain ${chasingGap} after sharing the spoils with ${input.opponent}.`,
              `The title remains within immediate reach, ensuring every remaining fixture carries enormous weight.`,
            ],
          };
  }

  return input.result === "W"
    ? {
        headlines: [
          `${input.club} KEEP TITLE DREAM ALIVE`,
          `${input.club} CRANK UP TITLE CHARGE`,
          `LEADERS CAN'T SHAKE OFF ${input.club}`,
        ],
        decks: [
          `${input.clubName} remain ${gap} points off the summit after a victory that sustains their title challenge.`,
          `The gap is significant but manageable, and ${input.clubName} continue to apply pressure with ${matches} matches remaining.`,
        ],
      }
    : input.result === "L"
      ? {
          headlines: [
            `${input.club} LOSE GROUND IN TITLE HUNT`,
            `${input.club} SLIP LEAVES TITLE DREAM FADING`,
            `${input.opponentUppercase} HAMMER ${input.club}'S TITLE HOPES`,
          ],
          decks: [
            `${input.clubName} are now ${gap} points off the pace after a costly defeat to ${input.opponent}.`,
            `The title is still possible, but the margin for further mistakes is rapidly disappearing.`,
          ],
        }
      : {
          headlines: [
            `${input.club} HELD AS LEADERS GET AWAY`,
            `${input.club} STALEMATE STALLS TITLE CHARGE`,
            `TITLE LEADERS HANDED A GIFT`,
          ],
          decks: [
            `${input.clubName} remain ${gap} points behind after a draw that favours the league leaders.`,
            `Two dropped points make the path to the summit steeper with ${matches} matches still to play.`,
          ],
        };
}

function europeanRaceCoverage(input: {
  clubName: string;
  opponent: string;
  club: string;
  opponentUppercase: string;
  result: MatchResult;
  context: SeasonNarrativeContext;
}): { headlines: string[]; decks: string[] } {
  const inside =
    input.context.is_inside_target ??
    input.context.label.toLowerCase().startsWith("in the");
  const gap = Math.max(0, input.context.points_gap);
  const matches = input.context.matches_remaining;
  const gapLabel = `${gap} point${gap === 1 ? "" : "s"}`;
  const distanceFromEurope =
    gap === 0
      ? "level on points with the European qualification line"
      : `${gapLabel} short of the European qualification line`;

  if (inside && gap >= 7) {
    if (input.result === "W") {
      return {
        headlines: [
          `${input.club} PUT ONE FOOT IN EUROPE`,
          `EURO DREAM GETS REAL FOR ${input.club}`,
          `${input.club} LEAVE EURO RIVALS TRAILING`,
        ],
        decks: [
          `${input.clubName} remain ${gap} points clear of the European qualification line after beating ${input.opponent}.`,
          `A healthy cushion and another victory leave ${input.clubName} firmly on course for Europe with ${matches} matches remaining.`,
        ],
      };
    }
    if (input.result === "L") {
      return {
        headlines: [
          `${input.club} SLIP — BUT EURO DREAM LIVES`,
          `${input.club} STUMBLE BUT STAY IN EURO DRIVING SEAT`,
          `${input.opponentUppercase} WIN, ${input.club} STILL CLEAR`,
        ],
        decks: [
          `${input.clubName} lose to ${input.opponent}, but their ${gap}-point cushion keeps European qualification in their hands.`,
          `The defeat is unwelcome rather than disastrous, with daylight still separating ${input.clubName} from the chasing pack.`,
        ],
      };
    }
    return {
      headlines: [
        `${input.club} HELD BUT EUROPE STILL BECKONS`,
        `POINT KEEPS ${input.club} IN EURO DRIVING SEAT`,
        `${input.club} STAY CLEAR IN EURO RACE`,
      ],
      decks: [
        `${input.clubName} remain ${gap} points clear of the European qualification line despite being held by ${input.opponent}.`,
        `Two points are dropped, but a healthy ${gap}-point advantage means there is no need for panic in the race for Europe.`,
      ],
    };
  }

  if (inside) {
    if (input.result === "W") {
      return {
        headlines: [
          `${input.club} HOLD TIGHT TO EURO SPOT`,
          `HUGE WIN KEEPS ${input.club} IN EURO PLACES`,
          `${input.club} BAT AWAY EURO CHASERS`,
        ],
        decks: [
          gap === 0
            ? `${input.clubName} preserve their European place on goal difference with victory over ${input.opponent}.`
            : `${input.clubName} preserve a ${gap}-point advantage over the European qualification line with victory over ${input.opponent}.`,
          `The European place remains theirs, but the chasing pack are still close enough to punish any slip.`,
        ],
      };
    }
    if (input.result === "L") {
      return {
        headlines: [
          `${input.club}'S EURO SPOT UNDER FIRE`,
          `${input.opponentUppercase} KICK EURO DOOR OPEN`,
          `EURO RIVALS POUNCE ON ${input.club} SLIP`,
        ],
        decks: [
          `${input.clubName}'s place above the European line looks vulnerable after defeat, with the margin standing at ${gap} points.`,
          `The race for Europe tightens as ${input.clubName} give the clubs below them fresh encouragement.`,
        ],
      };
    }
    return {
      headlines: [
        `${input.club} HELD AS EURO RACE HEATS UP`,
        `EURO SPOT HANGS IN THE BALANCE`,
        `RIVALS SNAP AT ${input.club}'S HEELS`,
      ],
      decks: [
        gap === 0
          ? `${input.clubName} stay inside the European qualification places on goal difference after sharing the points with ${input.opponent}.`
          : `${input.clubName} stay ${gapLabel} inside the European qualification places after sharing the points with ${input.opponent}.`,
        `The place remains theirs, although there is little room for error with ${matches} league matches remaining.`,
      ],
    };
  }

  if (gap <= 2) {
    if (input.result === "W") {
      return {
        headlines: [
          `${input.club} CLOSE IN ON EURO DREAM`,
          `EUROPE IS WITHIN TOUCHING DISTANCE`,
          `${input.club} TURN THE SCREW IN EURO RACE`,
        ],
        decks: [
          `${input.clubName} are ${distanceFromEurope} after beating ${input.opponent}.`,
          `Victory leaves Europe within touching distance and gives the clubs above ${input.clubName} cause for concern.`,
        ],
      };
    }
    if (input.result === "L") {
      return {
        headlines: [
          `${input.club} BLOW CHANCE TO CRASH EURO PARTY`,
          `${input.opponentUppercase} HALT ${input.club}'S EURO CHARGE`,
          `${input.club} LET EURO CHANCE SLIP`,
        ],
        decks: [
          `${input.clubName} were within touching distance of Europe, but defeat to ${input.opponent} costs them valuable ground.`,
          `Fine margins define the race for Europe, and this setback could prove expensive.`,
        ],
      };
    }
    return {
      headlines: [
        `${input.club} STAY ON HEELS OF EURO PACK`,
        `EURO RACE STAYS RED-HOT`,
        `${input.club} STILL KNOCKING ON EURO DOOR`,
      ],
      decks: [
        `${input.clubName} remain ${distanceFromEurope} after drawing with ${input.opponent}.`,
        `Europe remains close enough to reach, but two dropped points leave the opportunity unclaimed.`,
      ],
    };
  }

  if (input.result === "W") {
    return {
      headlines: [
        `${input.club} KEEP EUROPEAN HOPES ALIVE`,
        `${input.club} FIRE UP EURO CHARGE`,
        `EURO PACK CAN'T SHAKE OFF ${input.club}`,
      ],
      decks: [
        `${input.clubName} remain ${gap} points short of European qualification, but victory keeps the target realistic.`,
        `The gap is still substantial, yet ${input.clubName} have given themselves a platform with ${matches} matches remaining.`,
      ],
    };
  }
  if (input.result === "L") {
    return {
      headlines: [
        `${input.club} LOSE GROUND IN EURO HUNT`,
        `${input.club} SLIP LEAVES EURO DREAM FADING`,
        `${input.opponentUppercase} HAMMER ${input.club}'S EURO HOPES`,
      ],
      decks: [
        `${input.clubName} are ${gap} points from the European qualification line after a defeat that leaves work to do.`,
        `The route into Europe is getting steeper and the margin for further mistakes is shrinking.`,
      ],
    };
  }
  return {
    headlines: [
      `${input.club} HELD AS EUROPE DRIFTS AWAY`,
      `${input.club} STALEMATE STALLS EURO CHARGE`,
      `EURO DREAMERS LEFT WANTING MORE`,
    ],
    decks: [
      `${input.clubName} remain ${gap} points short of European qualification after being held by ${input.opponent}.`,
      `A point keeps the European ambition alive without making the path appreciably easier.`,
    ],
  };
}

function relegationCoverage(input: {
  clubName: string;
  opponent: string;
  club: string;
  opponentUppercase: string;
  result: MatchResult;
  divisionName?: string | null;
  context: SeasonNarrativeContext;
}): { headlines: string[]; decks: string[] } {
  const inDropZone =
    input.context.is_inside_target ??
    input.context.label.toLowerCase().includes("in the relegation");
  const gap = Math.max(0, input.context.points_gap);
  const matches = input.context.matches_remaining;
  const gapLabel = `${gap} point${gap === 1 ? "" : "s"}`;
  const distanceFromSafety =
    gap === 0 ? "level on points with safety" : `${gapLabel} from safety`;

  if (!inDropZone && gap >= 7) {
    if (input.result === "W") {
      return {
        headlines: [
          `${input.club} LEAVE DROP FEARS BEHIND`,
          `${input.club} PULL CLEAR OF DROP DANGER`,
          `HUGE WIN PUTS DAYLIGHT ON THE DROP`,
        ],
        decks: [
          `${input.clubName} move ${gap} points clear of the relegation zone after a victory that brings welcome security.`,
          `The battle is not mathematically over, but ${input.clubName} have created meaningful distance from danger.`,
        ],
      };
    }
    if (input.result === "L") {
      return {
        headlines: [
          `${input.club} LOSE — BUT NO DROP PANIC`,
          `${input.club} BEATEN BUT STILL OUT OF TROUBLE`,
          `${input.opponentUppercase} WIN, ${input.club} STAY CLEAR`,
        ],
        decks: [
          `${input.clubName} are beaten, but remain ${gap} points above the relegation zone with ${matches} matches remaining.`,
          `The setback is frustrating rather than catastrophic because the hard-earned ${gap}-point survival cushion remains intact.`,
        ],
      };
    }
    return {
      headlines: [
        `${input.club} HELD BUT KEEP DROP AT BAY`,
        `POINT KEEPS ${input.club} OUT OF TROUBLE`,
        `NO PANIC AS ${input.club} STAY CLEAR`,
      ],
      decks: [
        `${input.clubName} remain ${gap} points clear of the relegation zone after sharing the spoils with ${input.opponent}.`,
        `Two points are dropped without dragging ${input.clubName} back into immediate danger.`,
      ],
    };
  }

  if (!inDropZone) {
    if (input.result === "W") {
      return {
        headlines: [
          `${input.club} GRAB PRECIOUS BREATHING SPACE`,
          `${input.club} WIN BIG IN SURVIVAL SCRAP`,
          `${input.club} KICK DROP FEARS AWAY`,
        ],
        decks: [
          gap === 0
            ? `${input.clubName} remain above the drop zone on goal difference after a vital victory over ${input.opponent}.`
            : `${input.clubName} preserve a ${gap}-point margin above the drop zone with a vital victory over ${input.opponent}.`,
          `There is breathing space but no room for complacency with ${matches} matches remaining.`,
        ],
      };
    }
    if (input.result === "L") {
      return {
        headlines: [
          `${input.club} DRAGGED BACK INTO DROP DOGFIGHT`,
          `${input.opponentUppercase} LEAVE ${input.club} SWEATING`,
          `DROP FEARS RETURN FOR ${input.club}`,
        ],
        decks: [
          `${input.clubName}'s margin above the relegation zone stands at only ${gap} points after defeat to ${input.opponent}.`,
          `The clubs below have fresh hope as ${input.clubName} surrender valuable breathing space.`,
        ],
      };
    }
    return {
      headlines: [
        `${input.club} HANG ON ABOVE THE DROP`,
        `STALEMATE LEAVES ${input.club} SWEATING`,
        `A POINT WON — BUT DANGER REMAINS`,
      ],
      decks: [
        gap === 0
          ? `${input.clubName} remain clear of relegation only on goal difference after a draw that settles little.`
          : `${input.clubName} remain ${gapLabel} clear of relegation after a draw that settles little.`,
        `The club stays on the right side of the line, but the survival fight remains uncomfortably close.`,
      ],
    };
  }

  if (gap >= 7) {
    if (input.result === "W") {
      return {
        headlines: [
          `${input.club} WIN — BUT MOUNTAIN REMAINS`,
          `SURVIVAL SPARK FOR STRICKEN ${input.club}`,
          `${input.club} START LONG CLIMB TO SAFETY`,
        ],
        decks: [
          `${input.clubName} claim a vital victory, but remain ${gap} points from safety with ${matches} matches left.`,
          `The win offers hope without disguising the ${gap}-point survival gap still to be closed.`,
        ],
      };
    }
    if (input.result === "L") {
      return {
        headlines: [
          `${input.club} SINK DEEPER INTO DROP CRISIS`,
          `SAFETY SLIPS FURTHER AWAY FOR ${input.club}`,
          `TRAPDOOR LOOMS FOR ${input.club}`,
        ],
        decks: [
          `${input.clubName} are ${gap} points from safety after another defeat leaves their position increasingly desperate.`,
          `Time and opportunities are running out as the gap to survival remains daunting.`,
        ],
      };
    }
    return {
      headlines: [
        `ONE POINT WON'T SAVE STRICKEN ${input.club}`,
        `${input.club} HELD AS SAFETY STAYS DISTANT`,
        `DRAW DEEPENS ${input.club} DROP CRISIS`,
      ],
      decks: [
        `${input.clubName} remain ${gap} points adrift of safety after a draw that does too little to transform their position.`,
        `The survival gap remains severe and victories are becoming essential.`,
      ],
    };
  }

  if (input.result === "W") {
    return {
      headlines: [
        `${input.club} FIGHT THEIR WAY TOWARDS SAFETY`,
        `HOPE RETURNS AS ${input.club} GRAB HUGE WIN`,
        `${input.club} SURVIVAL PULSE BEATS AGAIN`,
      ],
      decks: [
        `${input.clubName} are ${distanceFromSafety} after a victory that transforms the mood.`,
        `The escape is within reach and belief is returning with ${matches} matches left to play.`,
      ],
    };
  }
  if (input.result === "L") {
    return {
      headlines: [
        `${input.club} SINK DEEPER INTO DROP TROUBLE`,
        `${input.opponentUppercase} TURN UP ${input.club}'S DROP HEAT`,
        `THE TRAPDOOR LOOMS FOR ${input.club}`,
      ],
      decks: [
        `${input.clubName} remain ${gap} points from safety after a painful defeat to ${input.opponent}.`,
        `Survival is still close enough to reach, but every missed opportunity increases the pressure.`,
      ],
    };
  }
  return {
    headlines: [
      `A POINT WON — BUT DROP FIGHT RAGES ON`,
      `${input.club} HELD IN SURVIVAL SCRAP`,
      `NO WAY OUT YET FOR ${input.club}`,
    ],
    decks: [
      `${input.clubName} remain ${distanceFromSafety} after sharing the points with ${input.opponent}.`,
      `The gap is narrow, but draws alone may not preserve ${input.clubName}'s place in ${input.divisionName ?? "the division"}.`,
    ],
  };
}

export function recentClubResults(
  fixtures: CompletedFixture[],
  clubName: string,
): MatchResult[] {
  return fixtures
    .filter(
      (fixture) =>
        (fixture.home_club === clubName || fixture.away_club === clubName) &&
        fixture.home_goals !== null &&
        fixture.away_goals !== null,
    )
    .sort((left, right) => left.date.localeCompare(right.date))
    .slice(-5)
    .map((fixture) => {
      const isHome = fixture.home_club === clubName;
      const goalsFor = isHome ? fixture.home_goals! : fixture.away_goals!;
      const goalsAgainst = isHome ? fixture.away_goals! : fixture.home_goals!;
      return goalsFor > goalsAgainst
        ? "W"
        : goalsFor < goalsAgainst
          ? "L"
          : "D";
    });
}

export function buildNewspaperStory(input: {
  clubName: string;
  opponent: string;
  competition?: string;
  competitionRound?: number;
  competitionExpectation?: string | null;
  goalsFor: number;
  goalsAgainst: number;
  recentResults: readonly MatchResult[];
  boardConfidence: number;
  manOfTheMatch: string;
  editionKey: string;
  leaguePosition?: number | null;
  divisionName?: string | null;
  opponentDivision?: string | null;
  cupFinal?: boolean;
  cupWinner?: string | null;
  cupProgression?: "advanced" | "eliminated" | null;
  competitionLeg?: number | null;
  aggregateFor?: number | null;
  aggregateAgainst?: number | null;
  tieResolvedBy?: "aggregate" | "away-goals" | "penalties" | null;
  decidedByPenalties?: boolean;
  penaltyWinner?: string | null;
  finalLeagueGame?: boolean;
  expectedLeaguePosition?: number | null;
  divisionSize?: number | null;
  relegationPlaces?: number | null;
  strengthDifference?: number;
  seasonContext?: SeasonNarrativeContext | null;
  chairmanStatement?: string | null;
  dressingRoomReaction?: string | null;
}): NewspaperStory {
  const seed = hash(
    `${input.editionKey}|${input.competition ?? "match"}|${input.clubName}|${input.opponent}|${input.goalsFor}-${input.goalsAgainst}|${input.recentResults.join("")}`,
  );
  const result: MatchResult =
    input.goalsFor > input.goalsAgainst
      ? "W"
      : input.goalsFor < input.goalsAgainst
        ? "L"
        : "D";
  const formScore = input.recentResults.reduce(
    (score, item) => score + (item === "W" ? 2 : item === "L" ? -2 : 0),
    0,
  );
  const form = formScore >= 4 ? "flying" : formScore <= -4 ? "poor" : "mixed";
  const boardMood =
    input.boardConfidence >= 70
      ? "SUPPORTIVE"
      : input.boardConfidence < 35
        ? "RESTLESS"
        : "STEADY";
  const friendly = (input.competition ?? "").toLowerCase().includes("friendly");
  const european = ["European Cup", "Cup Winners' Cup", "UEFA Cup"].includes(
    input.competition ?? "",
  );
  const cupCompetition = [
    "FA Cup",
    "League Cup",
    "European Cup",
    "Cup Winners' Cup",
    "UEFA Cup",
  ].includes(input.competition ?? "");
  const competitionRound = input.competitionRound ?? 1;
  const competitionStage = competitionStageLabel(
    input.competition ?? "the cup",
    competitionRound,
  );
  const europeanGroupStage =
    input.competition === "European Cup" &&
    competitionRound === 3 &&
    input.competitionLeg == null;
  const europeanFirstLeg = european && input.competitionLeg === 1;
  const aggregateLine =
    input.aggregateFor != null && input.aggregateAgainst != null
      ? ` The tie finishes ${input.aggregateFor}–${input.aggregateAgainst} on aggregate${input.tieResolvedBy === "away-goals" ? ", with the old away-goals rule delivering the verdict" : ""}.`
      : "";
  const strengthDifference = input.strengthDifference ?? 0;
  const expectedToWin = strengthDifference >= 12;
  const underdog = strengthDifference <= -12;
  const clubDivisionTier = domesticDivisionTier(input.divisionName);
  const opponentDivisionTier = domesticDivisionTier(input.opponentDivision);
  const opponentIsHigherDivision =
    clubDivisionTier !== null &&
    opponentDivisionTier !== null &&
    opponentDivisionTier < clubDivisionTier;
  const clubIsHigherDivision =
    clubDivisionTier !== null &&
    opponentDivisionTier !== null &&
    clubDivisionTier < opponentDivisionTier;
  const cupFavourite = expectedToWin || (clubIsHigherDivision && !underdog);
  const cupUnderdog = underdog || (opponentIsHigherDivision && !expectedToWin);
  const margin = Math.abs(input.goalsFor - input.goalsAgainst);
  const club = input.clubName.toUpperCase();
  const opponent = input.opponent.toUpperCase();
  const positionDelta =
    input.leaguePosition != null && input.expectedLeaguePosition != null
      ? input.expectedLeaguePosition - input.leaguePosition
      : 0;
  const relegated =
    input.finalLeagueGame === true &&
    input.leaguePosition != null &&
    input.divisionSize != null &&
    input.relegationPlaces != null &&
    input.leaguePosition > input.divisionSize - input.relegationPlaces;
  const competitionExpectation = competitionExpectationAssessment(
    input.competition ?? "",
    competitionRound,
    input.competitionExpectation,
  );
  const belowCompetitionExpectation = competitionExpectation
    ? competitionExpectation.outcome === "below"
    : expectedToWin;
  const creditedCompetitionRun = competitionExpectation
    ? competitionExpectation.outcome === "exceeded"
    : underdog;
  const expectationVerdict =
    competitionExpectation?.verdict ??
    (expectedToWin
      ? "The outcome is below the standard the board expected."
      : underdog
        ? "Competing with stronger opposition means the campaign can be judged with credit."
        : "The run broadly matches the club's expectations, although elimination still hurts.");
  const eliminationVerdict = `The campaign ends at ${competitionStage}. ${expectationVerdict}`;

  let headlines: string[];
  let decks: string[];
  if (friendly) {
    const margin = Math.abs(input.goalsFor - input.goalsAgainst);
    if (result === "L" && margin >= 3) {
      headlines = [
        `FRIENDLY? THIS WAS A HUMILIATION`,
        `PRE-SEASON PANIC AS ${opponent} RUN RIOT`,
        `${club} TORN APART IN FRIENDLY SHOCKER`,
      ];
      decks = [
        `No points were lost, but ${input.clubName}'s alarming collapse against ${input.opponent} leaves the gaffer with nowhere to hide before the serious business begins.`,
        `It may only be a friendly, yet a ${input.goalsAgainst}-goal concession has sent a shudder through the terraces and exposed problems that demand attention.`,
        `${input.opponent} turn a warm-up into a rout as ${input.clubName} suffer the kind of pre-season result supporters struggle to dismiss.`,
      ];
    } else if (result === "L") {
      headlines = [
        `ALARM BELLS RING AFTER FRIENDLY DEFEAT`,
        `WARM-UP LOSS, SERIOUS QUESTIONS`,
        `${opponent} EXPOSE ${club} FLAWS`,
      ];
      decks = [
        `The table is untouched, but ${input.clubName}'s preparations take an uncomfortable turn after defeat to ${input.opponent}.`,
        `A warm-up in name only leaves the gaffer with urgent work to do before competitive football begins.`,
      ];
    } else if (result === "W") {
      headlines = [
        `${club} FIRE PRE-SEASON WARNING SHOT`,
        `${club} TURN UP THE HEAT`,
        `WARM-UP WIN WHETS ${club} APPETITE`,
      ];
      decks = [
        `${input.manOfTheMatch} catches the eye as ${input.clubName} sharpen their preparations with an encouraging victory.`,
        `There are no points on offer yet, but ${input.clubName} give supporters reason to look forward to the new campaign.`,
      ];
    } else {
      headlines = [
        `ALL SQUARE IN FRIENDLY FIRE-FIGHT`,
        `WARM-UP STALEMATE GIVES GAFFER FOOD FOR THOUGHT`,
        `NO WINNER — BUT PLENTY FOR GAFFER TO CHEW ON`,
      ];
      decks = [
        `${input.clubName} and ${input.opponent} share the goals in a useful workout that raises as many questions as answers.`,
        `The result will not trouble any league table, though both managers leave with plenty to consider.`,
      ];
    }
  } else if (input.cupFinal && input.cupWinner) {
    const winner = input.cupWinner.toUpperCase();
    const finalDrama = input.decidedByPenalties
      ? " after the drama of a nerve-shredding penalty shootout"
      : " after an unforgettable showpiece";
    headlines = input.decidedByPenalties
      ? [
          `${winner} ARE ${input.competition?.toUpperCase() ?? "CUP"} KINGS ON PENS`,
          `SPOT ON! SHOOTOUT GLORY FOR ${winner}`,
          `PENALTY KINGS ${winner} LIFT THE CUP`,
        ]
      : [
          `${winner} ARE ${input.competition?.toUpperCase() ?? "CUP"} KINGS`,
          `CUP GLORY FOR ${winner}`,
          `GLORY, GLORY ${winner}`,
        ];
    decks = [
      `${input.cupWinner} celebrate a famous final triumph${finalDrama}.`,
      `The trophy belongs to ${input.cupWinner}${finalDrama}, and their supporters can celebrate long into the night.`,
    ];
  } else if (
    input.decidedByPenalties &&
    input.penaltyWinner &&
    (input.competition ?? "").toLowerCase().includes("cup") &&
    input.cupProgression == null
  ) {
    const winner = input.penaltyWinner.toUpperCase();
    const loser =
      input.penaltyWinner === input.clubName ? input.opponent : input.clubName;
    headlines = [
      `SPOT ON! ${winner} WIN SHOOTOUT`,
      `PENALTY GLORY FOR ${winner}`,
      `${winner} KEEP COOL FROM THE SPOT`,
    ];
    decks = [
      `${input.penaltyWinner} survive a nerve-shredding shootout to send ${loser} crashing out of the ${input.competition}.`,
      `The ninety minutes and extra time cannot separate them, but ${input.penaltyWinner} finally prevail from the spot.`,
    ];
  } else if (cupCompetition && input.cupProgression === "advanced") {
    if (input.decidedByPenalties && input.penaltyWinner === input.clubName) {
      headlines = [
        `SPOT ON! ${club} WIN SHOOTOUT`,
        `${club} KEEP COOL TO MARCH ON`,
        `PENALTY DRAMA KEEPS ${club} DREAM ALIVE`,
      ];
      decks = [
        `${input.clubName} survive a nerve-shredding penalty shootout against ${input.opponent} to progress from ${competitionStage} and keep the ${input.competition} trophy within reach.${aggregateLine}`,
        `The tie is decided from the spot as ${input.clubName} advance, turning penalty drama into another step towards cup glory.${aggregateLine}`,
      ];
    } else if (european && cupUnderdog) {
      headlines = [
        `EURO GIANT-KILLERS ${club} MARCH ON`,
        `${club} DEFY THE ODDS IN EUROPE`,
        `${opponent} STUNNED BY ${club} EURO HEROES`,
      ];
      decks = [
        `${input.clubName} eliminate ${input.opponent} and advance from ${competitionStage}, a famous result that turns belief in progression into belief they can challenge for the ${input.competition}.${aggregateLine}`,
        `A memorable European triumph carries ${input.clubName} into the next stage and keeps the prospect of lifting the trophy alive.${aggregateLine}`,
      ];
    } else if (european) {
      headlines = [
        `${club} MARCH ON IN EUROPE`,
        `${club} KEEP EURO GLORY DREAM ALIVE`,
        `${club} DUMP ${opponent} OUT OF EUROPE`,
      ];
      decks = [
        `${input.clubName} complete the job against ${input.opponent}, progress from ${competitionStage} and move another step closer to the ${input.competition} trophy.${aggregateLine}`,
        `${input.manOfTheMatch} helps send ${input.clubName} through in Europe, with every surviving round making the prospect of glory feel more real.${aggregateLine}`,
      ];
    } else if (cupUnderdog) {
      headlines = [
        `CUP GIANT-KILLERS ${club} MARCH ON`,
        `${club} STUN ${opponent} TO REACH NEXT ROUND`,
        `${opponent} DUMPED OUT BY ${club} HEROES`,
      ];
      decks = [
        `${input.clubName} upset the pre-match order to eliminate ${input.opponent} and seize a place in the next round of the ${input.competition}.`,
        `A memorable cup performance keeps ${input.clubName}'s dream alive as the favourites are sent crashing out.`,
      ];
    } else if (result === "W" && margin >= 3) {
      headlines = [
        `${club} ROMP INTO NEXT ROUND`,
        `${club} RUN RIOT IN CUP ROUT`,
        `${opponent} SWEPT ASIDE BY ${club}`,
      ];
      decks = [
        `${input.clubName} progress in emphatic fashion, overpowering ${input.opponent} to keep their ${input.competition} ambitions burning brightly.`,
        `There is no doubt about the verdict as ${input.clubName} book their next-round place with a commanding cup display.`,
      ];
    } else {
      headlines = [
        `${club} MARCH INTO NEXT ROUND`,
        `${club} KEEP CUP DREAM ALIVE`,
        `${club} SEE OFF ${opponent}`,
      ];
      decks = [
        `${input.clubName} complete the job against ${input.opponent} and advance to the next round of the ${input.competition}.`,
        `${input.manOfTheMatch} helps steer ${input.clubName} through a demanding cup tie and one step closer to glory.`,
      ];
    }
  } else if (cupCompetition && input.cupProgression === "eliminated") {
    if (input.decidedByPenalties && input.penaltyWinner === input.opponent) {
      headlines = [
        `SPOT OF BOTHER! ${club} CRASH OUT`,
        `SHOOTOUT AGONY FOR ${club}`,
        `${opponent} BREAK ${club} HEARTS FROM THE SPOT`,
      ];
      decks = [
        `${input.clubName}'s ${input.competition} campaign ends in a penalty shootout against ${input.opponent}. ${eliminationVerdict}${aggregateLine}`,
        `A tie balanced on the finest margin is finally lost from the spot. ${eliminationVerdict}${aggregateLine}`,
      ];
    } else if (belowCompetitionExpectation && cupFavourite) {
      headlines = [
        `CUP HORROR AS ${club} CRASH OUT`,
        `${opponent} DUMP BIG GUNS ${club} OUT`,
        `SHOCK EXIT ENDS ${club} CUP DREAM`,
      ];
      decks = [
        `${input.clubName} were expected to progress but instead suffer a damaging ${input.competition} exit at the hands of ${input.opponent}. ${eliminationVerdict}`,
        `The form book is torn up as ${input.opponent} eliminate ${input.clubName}. ${eliminationVerdict}`,
      ];
    } else if (belowCompetitionExpectation && cupUnderdog) {
      headlines = opponentIsHigherDivision
        ? [
            `${club}'S CUP RUN ENDS AT ${opponent}`,
            `${opponent} END ${club} CUP ADVENTURE`,
            `${club} BOW OUT TO HIGHER-DIVISION FOES`,
          ]
        : [
            `${club}'S CUP RUN ENDS AT ${opponent}`,
            `${opponent} END ${club} CUP ADVENTURE`,
            `${club} BOW OUT TO CUP BIG GUNS`,
          ];
      decks = [
        `${opponentIsHigherDivision && input.opponentDivision ? `${input.opponentDivision} side ` : ""}${input.opponent}'s greater pedigree tells as ${input.clubName}'s ${input.competition} campaign ends at ${competitionStage}. ${expectationVerdict}`,
        `${input.clubName} are unable to bridge the gap to ${input.opponent}, with the result following the pre-match order. ${expectationVerdict}`,
      ];
    } else if (belowCompetitionExpectation) {
      headlines = [
        `${club} SENT PACKING EARLY`,
        `${opponent} END ${club} CUP DREAM`,
        `${club} FALL SHORT OF CUP TARGET`,
      ];
      decks = [
        `${input.clubName}'s ${input.competition} campaign ends against evenly matched ${input.opponent}, leaving the club short of its target. ${eliminationVerdict}`,
        `${input.opponent} advance from a tie that could have gone either way, while ${input.clubName} are left to reflect on an early exit. ${eliminationVerdict}`,
      ];
    } else if (creditedCompetitionRun && cupUnderdog && margin <= 1) {
      headlines = [
        `BRAVE ${club} GO DOWN FIGHTING`,
        `${club} BOW OUT WITH HEADS HELD HIGH`,
        `BIG GUNS ${opponent} JUST EDGE ${club}`,
      ];
      decks = [
        `${input.clubName} push the stronger side hard before their ${input.competition} campaign ends narrowly against ${input.opponent}. ${eliminationVerdict}`,
        `There is disappointment but no disgrace as underdogs ${input.clubName} fall just short of the next round. ${eliminationVerdict}`,
      ];
    } else if (creditedCompetitionRun) {
      headlines = [
        `${club} HEROES BOW OUT AT LAST`,
        `${club} CUP ADVENTURE ENDS`,
        `${opponent} END ${club} GIANT-KILLING RUN`,
      ];
      decks = [
        `${input.clubName}'s ${input.competition} journey ends against ${input.opponent}, but the campaign has already gone beyond the board's expectations. ${eliminationVerdict}`,
        `${input.opponent} advance, yet ${input.clubName} leave the competition with credit after a run that exceeded the club's target. ${eliminationVerdict}`,
      ];
    } else {
      headlines = [
        `${club} DUMPED OUT OF THE CUP`,
        `${opponent} END ${club} CUP DREAM`,
        `CUP DOOR SLAMS SHUT ON ${club}`,
      ];
      decks = [
        `${input.clubName}'s ${input.competition} journey is over after ${input.opponent} claim the place in the next round. ${eliminationVerdict}`,
        `The road to cup glory ends here for ${input.clubName}. ${eliminationVerdict}`,
      ];
    }
  } else if (european) {
    const leg = input.competitionLeg === 1 ? "FIRST LEG" : "EUROPEAN NIGHT";
    if (europeanGroupStage) {
      if (result === "W") {
        headlines = [
          `${club} TAKE GIANT LEAP TOWARDS EURO GLORY`,
          `${club} ROCK EURO GROUP`,
          `${club} PUT ONE FOOT IN FINAL`,
        ];
        decks = [
          `${input.clubName} beat ${input.opponent} to strengthen their prospects of escaping the European Cup group and reaching the final, with the trophy dream gathering momentum.`,
          `${input.manOfTheMatch} drives ${input.clubName} to a group-stage victory that makes European Cup progression feel within reach.`,
        ];
      } else if (result === "L") {
        headlines = [
          `${club} EURO DREAM TAKES A BATTERING`,
          `${opponent} ROCK ${club} EURO HOPES`,
          `EURO HEAT IS ON ${club}`,
        ];
        decks = [
          `${input.opponent} damage ${input.clubName}'s prospects of winning the group, leaving the route to the European Cup final narrower but still open.`,
          `${input.clubName} must respond in the remaining group fixtures after a defeat that puts European progression under pressure.`,
        ];
      } else {
        headlines = [
          `ALL SQUARE IN EURO GROUP THRILLER`,
          `${club} STAY IN EURO HUNT`,
          `ONE POINT KEEPS EURO DREAM ALIVE`,
        ];
        decks = [
          `${input.clubName} remain in the fight to win their European Cup group after sharing the points with ${input.opponent}.`,
          `The path to the European Cup final remains open, though ${input.clubName} may yet look back on this as an opportunity missed.`,
        ];
      }
    } else if (result === "W") {
      headlines = underdog
        ? [
            `EUROPEAN SHOCK AS ${club} UPSET ${opponent}`,
            `${club} ROCK ${opponent} IN EUROPE`,
            `FAMOUS EUROPEAN NIGHT FOR ${club}`,
          ]
        : margin >= 3
          ? [
              `${club} RUN RIOT IN EUROPE`,
              `${opponent} SWEPT ASIDE BY ${club}`,
              `${club} DISH OUT EURO THUMPING`,
            ]
          : [
              `${club} BAG BIG EURO WIN`,
              `${club} EDGE ${opponent} IN EUROPE`,
              `JOB DONE FOR ${club} ON EUROPEAN NIGHT`,
            ];
      decks = underdog
        ? [
            `${input.clubName} overturn the odds with a memorable ${input.competition} victory over ${input.opponent}.${aggregateLine}${europeanFirstLeg ? " The first-leg advantage gives them a genuine platform for progression." : ""}`,
            `${input.manOfTheMatch} inspires a European upset that will live long in the memory.${aggregateLine}${europeanFirstLeg ? " The tie is not over, but the next round is now firmly within reach." : ""}`,
          ]
        : [
            `${input.clubName} claim a deserved ${input.competition} victory under the floodlights.${aggregateLine}${europeanFirstLeg ? " They take an advantage into the deciding leg and keep their trophy ambitions on course." : ""}`,
            `${input.manOfTheMatch} helps ${input.clubName} justify expectations in the ${input.competition} against ${input.opponent}.${aggregateLine}${europeanFirstLeg ? " Progression is now theirs to secure in the return match." : ""}`,
          ];
    } else if (result === "L") {
      headlines = expectedToWin
        ? [
            `EUROPEAN SHOCK FOR ${club}`,
            `${opponent} STUN BIG GUNS ${club}`,
            `${club} FLOP ON EUROPEAN NIGHT`,
          ]
        : underdog && margin <= 1
          ? [
              `${club} EDGED OUT IN EUROPE`,
              `EURO HEARTACHE FOR ${club}`,
              `${opponent} JUST TOO STRONG FOR ${club}`,
            ]
          : margin >= 3
            ? [
                `EUROPEAN NIGHTMARE FOR ${club}`,
                `${club} HUMBLED IN EURO HORROR SHOW`,
                `${opponent} THRASH ${club} IN EUROPE`,
              ]
            : [
                `${opponent} ROCK ${club} IN EUROPE`,
                `${club} FACE EURO UPHILL BATTLE`,
                `EURO BLOW FOR ${club}`,
              ];
      decks =
        underdog && margin <= 1
          ? [
              `${input.clubName} fall narrowly to the stronger side after a competitive ${input.competition} display.${aggregateLine}${europeanFirstLeg ? " The deficit leaves the tie recoverable in the deciding leg." : ""}`,
              `${input.opponent} justify favouritism, but ${input.clubName} make them work for the victory.${aggregateLine}${europeanFirstLeg ? " Progression remains possible if the return match produces a response." : ""}`,
            ]
          : [
              `${input.clubName} are left wounded after a bruising ${input.competition} defeat.${aggregateLine}${europeanFirstLeg ? " They must overturn the deficit to keep their trophy hopes alive." : ""}`,
              `${input.opponent} deliver a damaging European blow that leaves the gaffer seeking a response.${aggregateLine}${europeanFirstLeg ? " The return leg now carries the weight of their European campaign." : ""}`,
            ];
    } else {
      headlines = [
        `${club} SURVIVE EURO THRILLER`,
        `EURO DEADLOCK — IT'S ALL TO PLAY FOR`,
        `${leg} FIRE-FIGHT ENDS ALL SQUARE`,
      ];
      decks = [
        `${input.clubName} and ${input.opponent} trade blows in a tense ${input.competition} showdown.${aggregateLine}${europeanFirstLeg ? " The tie remains open and progression will be decided in the return leg." : ""}`,
        `Neither side lands the decisive blow on a European night thick with tension.${aggregateLine}${europeanFirstLeg ? " Both can still see a route to the next round." : ""}`,
      ];
    }
  } else if (input.seasonContext?.kind === "champions") {
    if (input.seasonContext.championship_clinched_now) {
      headlines = [
        `CHAMPIONS! ${club} RULE THE LEAGUE`,
        `${club} CROWNED LEAGUE KINGS`,
        `WE ARE THE CHAMPIONS! ${club} SEAL TITLE`,
      ];
      decks = [
        `${input.clubName} are mathematically confirmed as champions with ${input.seasonContext.matches_remaining} league matches still to play, completing a magnificent title campaign.`,
        `The title belongs to ${input.clubName}: an unassailable ${input.seasonContext.points_gap}-point lead sparks scenes of unrestrained celebration.`,
      ];
    } else {
      headlines =
        result === "W"
          ? [
              `CHAMPIONS ${club} MARCH ON`,
              `TITLE KINGS ${club} SHOW THEIR CLASS`,
              `CHAMPIONS ${club} PARTY WITH ANOTHER WIN`,
            ]
          : result === "L"
            ? [
                `CHAMPIONS ${club} BROUGHT DOWN TO EARTH`,
                `TITLE KINGS BEATEN — CROWN STAYS SAFE`,
                `${opponent} TOPPLE THE CHAMPIONS`,
              ]
            : [
                `CHAMPIONS ${club} FORCED TO SHARE SPOILS`,
                `TITLE KINGS HELD TO A POINT`,
                `${opponent} HOLD THE LEAGUE CHAMPIONS`,
              ];
      decks = [
        `${input.clubName} continue their run-in as confirmed league champions after the title was secured with matches to spare.`,
        `With the league crown already won, the champions turn their attention to finishing a memorable campaign in style.`,
      ];
    }
  } else if (input.finalLeagueGame && input.leaguePosition === 1) {
    headlines = [
      `CHAMPIONS! ${club} RULE THE LEAGUE`,
      `${club} CROWNED TITLE KINGS`,
      `WE ARE THE CHAMPIONS! ${club} TAKE THE CROWN`,
    ];
    decks = [
      `${input.clubName} finish top of ${input.divisionName ?? "the league"}, sparking scenes of unrestrained celebration at the final whistle.`,
      `A season of nerve, quality and belief ends with ${input.clubName} crowned champions.`,
    ];
  } else if (relegated) {
    headlines = [
      `${club} RELEGATED`,
      `DROP HEARTBREAK FOR ${club}`,
      `DOOMED! ${club} GO DOWN`,
    ];
    decks = [
      `${input.clubName}'s season ends in disappointment as relegation from ${input.divisionName ?? "the division"} is confirmed.`,
      `The final whistle brings a painful verdict: ${input.clubName} must rebuild after losing their place in the division.`,
    ];
  } else if (input.finalLeagueGame && positionDelta >= 4) {
    headlines = [
      `${club} ODDS-BUSTERS SIGN OFF IN STYLE`,
      `${club} DREAM SEASON ENDS ON A HIGH`,
      `MIRACLE MANAGER DELIVERS AGAIN`,
    ];
    decks = [
      `${input.clubName} finish ${ordinal(input.leaguePosition!)} after outperforming the pre-season expectation of ${ordinal(input.expectedLeaguePosition!)}.`,
      `Supporters salute a campaign that carried ${input.clubName} well beyond the position many predicted.`,
    ];
  } else if (input.finalLeagueGame && positionDelta <= -4) {
    headlines = [
      `${club} END SEASON OF MISERY`,
      `TABLE OF SHAME FOR ${club}`,
      `GAFFER FACES QUESTIONS AFTER FLOP`,
    ];
    decks = [
      `${input.clubName} end in ${ordinal(input.leaguePosition!)} place, well below the expected finish of ${ordinal(input.expectedLeaguePosition!)}.`,
      `A difficult campaign closes with the board and terraces demanding better next season.`,
    ];
  } else if (input.finalLeagueGame) {
    headlines = [
      `${club} SIGN OFF IN ${ordinal(input.leaguePosition!)} PLACE`,
      `THAT'S ALL, FOLKS! ${club} SEASON ENDS`,
      `${club} BRING DOWN CURTAIN ON CAMPAIGN`,
    ];
    decks = [
      `${input.clubName} finish ${ordinal(input.leaguePosition!)} in ${input.divisionName ?? "the league"}, broadly matching the campaign expected of them.`,
      `The league season is complete and attention now turns to building on a ${ordinal(input.leaguePosition!)}-place finish.`,
    ];
  } else if (input.seasonContext?.kind === "title-race") {
    ({ headlines, decks } = titleRaceCoverage({
      clubName: input.clubName,
      opponent: input.opponent,
      club,
      opponentUppercase: opponent,
      result,
      leaguePosition: input.leaguePosition,
      context: input.seasonContext,
    }));
  } else if (input.seasonContext?.kind === "promotion-race") {
    headlines =
      result === "W"
        ? [
            `${club} TAKE GIANT LEAP TOWARDS PROMOTION`,
            `${club} TURN UP HEAT IN PROMOTION RACE`,
            `${club} SURGE TOWARDS THE PROMISED LAND`,
          ]
        : result === "L"
          ? [
              `${club} PROMOTION CHARGE HITS THE BUFFERS`,
              `${opponent} ROCK ${club} PROMOTION DREAM`,
              `${club} SLIP IN RACE FOR THE TOP`,
            ]
          : [
              `PROMOTION RACE ON A KNIFE EDGE`,
              `${club} HELD AS PROMOTION HEAT RISES`,
              `ONE POINT — BUT PROMOTION FIGHT RAGES ON`,
            ];
    decks = [
      `${input.clubName}'s result against ${input.opponent} adds another twist to a promotion race with ${input.seasonContext.matches_remaining} league matches still to play.`,
      `${input.seasonContext.detail} The pressure now follows ${input.clubName} into their next fixture.`,
    ];
  } else if (input.seasonContext?.kind === "european-race") {
    ({ headlines, decks } = europeanRaceCoverage({
      clubName: input.clubName,
      opponent: input.opponent,
      club,
      opponentUppercase: opponent,
      result,
      context: input.seasonContext,
    }));
  } else if (input.seasonContext?.kind === "relegation-battle") {
    ({ headlines, decks } = relegationCoverage({
      clubName: input.clubName,
      opponent: input.opponent,
      club,
      opponentUppercase: opponent,
      result,
      divisionName: input.divisionName,
      context: input.seasonContext,
    }));
  } else if (result === "W" && underdog) {
    headlines = [
      `${club} GIANT-KILLERS STUN ${opponent}`,
      `ODDS-BUSTERS ${club} ROCK BIG GUNS`,
      `${opponent} FLOORED BY ${club} HEROES`,
    ];
    decks = [
      `${input.clubName} overturn the pre-match expectations with a superb victory over stronger opposition.`,
      `${input.manOfTheMatch} inspires a result few predicted as ${input.clubName} humble the favourites.`,
    ];
  } else if (result === "L" && expectedToWin && margin >= 3) {
    headlines = [
      `${club} HUMILIATED IN HORROR COLLAPSE`,
      `${opponent} ROUT BIG GUNS ${club}`,
      `GAFFER FACES FURY AFTER SHOCKER`,
    ];
    decks = [
      `${input.clubName} were expected to win but instead suffer a heavy defeat that will alarm both board and supporters.`,
      `${input.opponent} expose a gulf between expectation and performance on a chastening day for ${input.clubName}.`,
    ];
  } else if (result === "W" && form === "flying") {
    headlines = [
      `${club} KEEP THE GOOD TIMES ROLLING`,
      `GAFFER'S GOLDEN RUN GOES ON`,
      `${club} EXPRESS STEAMROLL ${opponent}`,
    ];
    decks = [
      `Another polished victory has supporters dreaming after a run that grows more impressive by the week.`,
      `${input.manOfTheMatch} leads a side playing with confidence, purpose and a taste for winning.`,
    ];
  } else if (result === "W" && boardMood === "RESTLESS") {
    headlines = [
      `GAFFER WINS STAY OF EXECUTION`,
      `${club} BITE BACK AT THE CRITICS`,
      `BIG WIN TAKES HEAT OFF GAFFER`,
    ];
    decks = [
      `A timely win over ${input.opponent} quietens the doubters, but one result may not settle every question.`,
      `${input.manOfTheMatch} inspires the response the board and supporters demanded.`,
    ];
  } else if (result === "W") {
    headlines = [
      `GAFFER'S HEROES SINK ${opponent}`,
      `${club} ROAR TO VICTORY`,
      `MASTERPLAN! GAFFER OUTFOXES ${opponent}`,
    ];
    decks = [
      `${input.manOfTheMatch} takes the plaudits after a victory built on nerve and smart management.`,
      `${input.opponent} are beaten as ${input.clubName} deliver when it matters.`,
    ];
  } else if (result === "L" && form === "poor" && boardMood === "RESTLESS") {
    headlines = [
      `CRISIS DEEPENS AS ${opponent} PILE ON PAIN`,
      `GAFFER ON THE BRINK`,
      `NO HIDING PLACE FOR ${club} FLOPS`,
    ];
    decks = [
      `A bruising run continues and the boardroom silence will do little to calm anxious supporters.`,
      `${input.clubName} need answers quickly after another afternoon to forget.`,
    ];
  } else if (result === "L" && boardMood === "SUPPORTIVE") {
    headlines = [
      `BOARD BACK GAFFER AFTER ${opponent} BLOW`,
      `${club} BEATEN — BUT NO PANIC`,
      `GAFFER GETS BOARDROOM VOTE OF CONFIDENCE`,
    ];
    decks = [
      `The result stings, yet the hierarchy believe this side has the character to recover.`,
      `Missed chances prove costly, although the manager retains credit in the boardroom.`,
    ];
  } else if (result === "L") {
    headlines = [
      `${club} PAY PRICE FOR MISSED CHANCES`,
      `${opponent} SPOIL THE PARTY`,
      `BACK TO THE DRAWING BOARD FOR GAFFER`,
    ];
    decks = [
      `${input.manOfTheMatch}'s efforts cannot prevent a frustrating reverse for ${input.clubName}.`,
      `A difficult afternoon leaves the manager searching for a response next time out.`,
    ];
  } else if (form === "poor" || boardMood === "RESTLESS") {
    headlines = [
      `ONE POINT — BUT QUESTIONS WON'T GO AWAY`,
      `STALEMATE FAILS TO LIFT THE GLOOM`,
      `GAFFER STILL WAITING FOR LIFT-OFF`,
    ];
    decks = [
      `The spoils are shared, though an anxious board will want to see sharper progress soon.`,
      `${input.clubName} stop short of defeat without delivering the victory their season needs.`,
    ];
  } else {
    headlines = [
      `ALL SQUARE AFTER A CRACKER`,
      `NOTHING TO SPLIT ${club} AND ${opponent}`,
      `GAFFER LEFT WANTING MORE AFTER STALEMATE`,
    ];
    decks = [
      `${input.manOfTheMatch} shines as two evenly matched sides share the afternoon's rewards.`,
      `${input.clubName} and ${input.opponent} trade blows, but neither finds the decisive finish.`,
    ];
  }

  const quotePools =
    boardMood === "RESTLESS"
      ? [
          `“We expect a response. Everyone at this club knows the standards.” — The Chairman`,
          `“One result cannot define us, but improvement must come quickly.” — The Chairman`,
        ]
      : boardMood === "SUPPORTIVE"
        ? [
            `“The manager has our full backing and the club is moving in the right direction.” — The Chairman`,
            `“There is real belief in this squad and in the person leading it.” — The Chairman`,
          ]
        : [
            `“There is plenty to build on, but nobody here is standing still.” — The Chairman`,
            `“We remain ambitious and expect the team to keep pushing.” — The Chairman`,
          ];
  const leaderPhrases = [
    "Look at the table. Look at it.",
    "The view is great from here.",
    "Top of the pile — and nobody at the club is looking down yet.",
  ];
  const finalChairmanQuotes = input.finalLeagueGame
    ? input.leaguePosition === 1
      ? [
          `“This club has earned every cheer tonight. The manager, players and supporters are champions together.” — The Chairman`,
          `“We asked for ambition and received something historic. What a magnificent season.” — The Chairman`,
        ]
      : relegated
        ? [
            `“This hurts everyone connected with the club. We must accept responsibility and rebuild properly.” — The Chairman`,
            `“The final position is unacceptable, but our work to bring this club back starts now.” — The Chairman`,
          ]
        : positionDelta >= 4
          ? [
              `“The manager and players have exceeded our expectations and given the whole club reason to believe.” — The Chairman`,
              `“This finish is a tremendous achievement and a credit to everyone at the club.” — The Chairman`,
            ]
          : positionDelta <= -4
            ? [
                `“We expected more from this season. There will be an honest review before we move forward.” — The Chairman`,
                `“The table does not lie, and this club must respond with determination.” — The Chairman`,
              ]
            : [
                `“The final position is a fair reflection of our season. Now we must build on it.” — The Chairman`,
                `“We have met some targets, but our ambition is to keep moving this club forward.” — The Chairman`,
              ]
    : null;
  const fanQuotes = input.finalLeagueGame
    ? input.leaguePosition === 1
      ? [
          `“Champions! We will remember this team for the rest of our lives.” — Supporters' Club`,
          `“Nobody wants to go home. This is our night and our title.” — A fan outside the ground`,
        ]
      : relegated
        ? [
            `“We are devastated, but we will still be here when the rebuilding begins.” — Supporters' Club`,
            `“It has been a painful season. The fans deserved better than this.” — A lifelong supporter`,
          ]
        : positionDelta >= 4
          ? [
              `“They gave us a season far better than anyone dared predict.” — Supporters' Club`,
              `“The pride is back. We cannot wait to see what this side does next.” — A delighted supporter`,
            ]
          : positionDelta <= -4
            ? [
                `“We expected a challenge, not a season spent looking down the table.” — Supporters' Club`,
                `“Changes are needed because that finish simply is not good enough.” — A frustrated supporter`,
              ]
            : [
                `“It was a season of ups and downs, but there is something here to build on.” — Supporters' Club`,
                `“We finished about where we expected. Next year we want more.” — A supporter on the terrace`,
              ]
    : null;
  const trophyWon = input.cupFinal && input.cupWinner === input.clubName;
  const trophyChairmanQuotes = trophyWon
    ? [
        `“This is a glorious night for our club. The manager and players have written their names into history.” — The Chairman`,
        `“We dreamed of lifting this trophy, and this magnificent team made it real.” — The Chairman`,
      ]
    : null;
  const trophyFanQuotes = trophyWon
    ? [
        `“We are champions! Nobody is sleeping tonight after a night like this.” — Supporters' Club`,
        `“We have followed them everywhere, and now they have brought the trophy home.” — A jubilant supporter`,
      ]
    : null;
  const competitionOutlook = !cupCompetition
    ? null
    : input.cupFinal && input.cupWinner === input.clubName
      ? `${input.competition} won — ${input.clubName} have lifted the trophy.`
      : input.cupFinal && input.cupWinner
        ? `${input.clubName} finish as ${input.competition} runners-up after reaching ${competitionStage}.`
        : input.cupProgression === "advanced"
          ? `Through from ${competitionStage}; progression secured and the ${input.competition} trophy remains within reach.`
          : input.cupProgression === "eliminated"
            ? `Eliminated at ${competitionStage}. ${expectationVerdict}`
            : europeanGroupStage
              ? result === "W"
                ? "Qualification prospects strengthened; the route from the group to the European Cup final is open."
                : result === "D"
                  ? "Still in the qualification race; the group and a place in the European Cup final remain within reach."
                  : "Qualification prospects damaged; a response is needed to keep the European Cup dream alive."
              : europeanFirstLeg
                ? result === "W"
                  ? "First-leg advantage secured; progression is now there to be finished."
                  : result === "D"
                    ? "Tie level after the first leg; progression remains there for either side."
                    : "Behind after the first leg; the deficit must be overturned to progress."
                : `The ${input.competition} campaign remains alive after ${competitionStage}.`;
  const competitionChairmanQuotes = !cupCompetition
    ? null
    : input.cupFinal && input.cupWinner !== input.clubName
      ? [
          `“Losing a final is painful, but reaching this stage was an achievement. We will judge the campaign in the round.” — The Chairman`,
          `“We wanted the trophy and fell one match short. The disappointment must not erase the work required to reach the final.” — The Chairman`,
        ]
      : input.cupProgression === "advanced"
        ? [
            `“Progression is welcome, but this club should now believe it can challenge for the trophy.” — The Chairman`,
            `“The job was to get through and the team delivered. Our ambitions in this competition are growing.” — The Chairman`,
          ]
        : input.cupProgression === "eliminated"
          ? belowCompetitionExpectation
            ? [
                `“This cup exit falls below our expectations. We expected to progress further and the performance will be reviewed.” — The Chairman`,
                `“The competition has ended earlier than it should have. That is a disappointment for the whole club.” — The Chairman`,
              ]
            : creditedCompetitionRun
              ? [
                  `“Elimination hurts, but the team represented the club with credit against stronger opposition.” — The Chairman`,
                  `“The run is over, yet the players met the challenge with courage and gave the supporters reason for pride.” — The Chairman`,
                ]
              : [
                  `“The cup run broadly matched our expectations, although we are disappointed not to have taken the next step.” — The Chairman`,
                  `“There was an opportunity to go further, but the competition as a whole will be judged fairly.” — The Chairman`,
                ]
          : europeanGroupStage
            ? result === "W"
              ? [
                  `“That victory strengthens our route to the European Cup final. The team must keep pushing.” — The Chairman`,
                  `“European progress is in our hands and nights like this should make the club believe.” — The Chairman`,
                ]
              : result === "D"
                ? [
                    `“Qualification remains possible, but every remaining group match now matters.” — The Chairman`,
                    `“The point keeps us in the European Cup race. We must turn that position into progress.” — The Chairman`,
                  ]
                : [
                    `“Our European Cup prospects have taken a blow, but the opportunity to respond remains.” — The Chairman`,
                    `“The path out of the group is harder now. The next European performance must be better.” — The Chairman`,
                  ]
            : europeanFirstLeg
              ? [
                  `“This tie will be judged after both legs. The team know exactly what is required to progress.” — The Chairman`,
                  `“The first leg has set the contest; the return match must finish the job.” — The Chairman`,
                ]
              : null;
  const competitionDressingRoomQuotes = !cupCompetition
    ? null
    : trophyWon
      ? [
          `“The dressing room erupted at the final whistle as the players celebrated becoming cup winners together.” — Dressing-room sources`,
        ]
      : input.cupFinal && input.cupWinner !== input.clubName
        ? [
            `“The room was devastated after coming so close, though senior players insisted the run should still carry pride.” — Dressing-room sources`,
          ]
        : input.cupProgression === "advanced"
          ? [
              `“The players celebrated progression, then quickly turned the conversation towards how far this cup run can go.” — Dressing-room sources`,
              `“Belief is building inside the room and the squad now speak openly about challenging for the trophy.” — Dressing-room sources`,
            ]
          : input.cupProgression === "eliminated"
            ? [
                `“The dressing room was quiet after elimination, with the players reflecting on the competition as a whole and what might have been.” — Dressing-room sources`,
                `“Disappointment dominated the room, but the senior players demanded an honest assessment of the entire cup campaign.” — Dressing-room sources`,
              ]
            : europeanGroupStage
              ? result === "W"
                ? [
                    `“The players believe qualification is there to be seized, but nobody inside the room is treating the job as complete.” — Dressing-room sources`,
                  ]
                : result === "D"
                  ? [
                      `“The squad remain convinced they can progress from the group, despite frustration at points left on the pitch.” — Dressing-room sources`,
                    ]
                  : [
                      `“The players know their route through the group has narrowed and spoke immediately about producing a European response.” — Dressing-room sources`,
                    ]
              : europeanFirstLeg
                ? [
                    `“The players left the first leg focused on the return match, aware that the tie and their European future remain undecided.” — Dressing-room sources`,
                  ]
                : null;
  const competitionFanQuotes = !cupCompetition
    ? null
    : input.cupProgression === "advanced"
      ? [
          `“We are through and now we can dream about the trophy. This cup run feels alive.” — Supporters' Club`,
          `“Every round makes you believe a little more. Bring on whoever comes next.” — A supporter outside the ground`,
        ]
      : input.cupProgression === "eliminated"
        ? [
            belowCompetitionExpectation
              ? `“We expected a much longer cup run, so going out here is bitterly disappointing.” — Supporters' Club`
              : `“The run is over, but the supporters will judge it on the whole journey, not only the final result.” — Supporters' Club`,
          ]
        : europeanGroupStage
          ? [
              result === "W"
                ? `“The final feels closer tonight. Europe is giving us something special to dream about.” — A delighted supporter`
                : `“We are still in the group fight and will keep believing until the last European whistle.” — Supporters' Club`,
            ]
          : null;

  const selectedHeadline = pick(headlines, seed, 13);
  const headline =
    european && input.aggregateFor != null && input.aggregateAgainst != null
      ? `${selectedHeadline} — ${input.aggregateFor}–${input.aggregateAgainst} ON AGGREGATE`
      : selectedHeadline;
  const publication = publicationForSeed(seed);
  const editorialCopy = applyEditorialVoice(
    publication,
    headline,
    pick(decks, seed, 19),
  );

  return {
    masthead: publication.masthead,
    publicationTone: publication.tone,
    strapline: publicationStrapline(publication, pick(straplines, seed, 7)),
    headline: editorialCopy.headline,
    deck: editorialCopy.deck,
    formLine: friendly
      ? "PRE-SEASON FRIENDLY"
      : input.recentResults.length
        ? input.recentResults.join(" · ")
        : "SEASON OPENER",
    boardMood: friendly ? "PRE-SEASON" : boardMood,
    chairmanQuote: friendly
      ? null
      : trophyChairmanQuotes
        ? pick(trophyChairmanQuotes, seed, 29)
        : competitionChairmanQuotes
          ? pick(competitionChairmanQuotes, seed, 29)
          : input.chairmanStatement
            ? `“${input.chairmanStatement}” — The Chairman`
            : finalChairmanQuotes
              ? pick(finalChairmanQuotes, seed, 29)
              : seed % 3 === 0
                ? pick(quotePools, seed, 29)
                : null,
    dressingRoomQuote: friendly
      ? null
      : competitionDressingRoomQuotes
        ? pick(competitionDressingRoomQuotes, seed, 33)
        : input.dressingRoomReaction
          ? `“${input.dressingRoomReaction}” — Dressing-room sources`
          : null,
    fanQuote: friendly
      ? null
      : trophyFanQuotes
        ? pick(trophyFanQuotes, seed, 31)
        : competitionFanQuotes
          ? pick(competitionFanQuotes, seed, 31)
          : fanQuotes
            ? pick(fanQuotes, seed, 31)
            : null,
    tableLine:
      friendly || cupCompetition || input.leaguePosition == null
        ? null
        : `${ordinal(input.leaguePosition)} in ${input.divisionName ?? "the league"}`,
    raceLine: friendly
      ? null
      : (competitionOutlook ??
        (!input.seasonContext || input.seasonContext.kind === "none"
          ? null
          : `${input.seasonContext.label}: ${input.seasonContext.detail}`)),
    contextLabel: friendly
      ? null
      : cupCompetition
        ? european
          ? "EUROPE"
          : "CUP"
        : input.seasonContext && input.seasonContext.kind !== "none"
          ? "SEASON"
          : null,
    leaderPhrase:
      !friendly &&
      !cupCompetition &&
      input.leaguePosition === 1 &&
      seed % 2 === 0
        ? pick(leaderPhrases, seed, 37)
        : null,
  };
}
