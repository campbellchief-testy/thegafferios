export type NewspaperTone =
  "red-top" | "popular" | "middle-market" | "broadsheet";

export type NewspaperPublication = {
  masthead: string;
  slogan: string;
  tone: NewspaperTone;
};

export const newspaperPublications: readonly NewspaperPublication[] = [
  {
    masthead: "THE DAILY ROAR",
    slogan: "LOUD, PROUD AND FIRST WITH THE FOOTBALL",
    tone: "red-top",
  },
  {
    masthead: "THE MATCH EXPRESS",
    slogan: "THE FASTEST READ IN FOOTBALL",
    tone: "popular",
  },
  {
    masthead: "THE MORNING SENTINEL",
    slogan: "THE PAPER THAT SPEAKS FOR THE SUPPORTERS",
    tone: "middle-market",
  },
  {
    masthead: "THE NATIONAL CHRONICLE",
    slogan: "RECORD, ANALYSIS AND INFORMED OPINION",
    tone: "broadsheet",
  },
  {
    masthead: "THE SPORTING REVIEW",
    slogan: "FOOTBALL OBSERVED WITH A COOL HEAD",
    tone: "broadsheet",
  },
] as const;

function hash(value: string): number {
  let result = 2166136261;
  for (const character of value) {
    result ^= character.charCodeAt(0);
    result = Math.imul(result, 16777619);
  }
  return result >>> 0;
}

export function publicationForSeed(seed: number): NewspaperPublication {
  return newspaperPublications[seed % newspaperPublications.length];
}

export function publicationForKey(key: string): NewspaperPublication {
  return publicationForSeed(hash(key));
}

export function publicationClass(tone: NewspaperTone): string {
  return `newspaper-${tone}`;
}

export function publicationStrapline(
  publication: NewspaperPublication,
  edition: string,
): string {
  return `${publication.slogan} · ${edition}`;
}

export function applyEditorialVoice(
  publication: NewspaperPublication,
  headline: string,
  deck: string,
): { headline: string; deck: string } {
  switch (publication.tone) {
    case "red-top":
      return {
        headline: /[!?]$/.test(headline) ? headline : `${headline}!`,
        deck: `THE ROAR VERDICT: ${deck}`,
      };
    case "popular":
      return {
        headline,
        deck: `THE BIG-MATCH STORY: ${deck}`,
      };
    case "middle-market":
      return {
        headline: `FOOTBALL DESK: ${headline}`,
        deck: `The Sentinel verdict: ${deck}`,
      };
    case "broadsheet":
      return {
        headline: `MATCH ANALYSIS — ${headline}`,
        deck: `The considered view: ${deck}`,
      };
  }
}
