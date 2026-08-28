export type KeywordRow = {
  keyword: string;
  volume: number;
  difficulty: number;
  cpc: number;
  competition: number;
  trend: number[];
};

export const COUNTRIES = [
  { code: "us", label: "United States" },
  { code: "uk", label: "United Kingdom" },
  { code: "de", label: "Germany" },
  { code: "fr", label: "France" },
  { code: "es", label: "Spain" },
  { code: "br", label: "Brazil" },
  { code: "in", label: "India" },
  { code: "au", label: "Australia" },
];

export const LANGUAGES = [
  { code: "en", label: "English" },
  { code: "de", label: "German" },
  { code: "fr", label: "French" },
  { code: "es", label: "Spanish" },
  { code: "pt", label: "Portuguese" },
];

const MODIFIERS = [
  "",
  "best ",
  "free ",
  "cheap ",
  "top ",
  "how to ",
  "what is ",
  "why ",
  "is ",
  "compare ",
];
const SUFFIXES = [
  "",
  " tool",
  " tools",
  " software",
  " pricing",
  " alternatives",
  " for small business",
  " checklist",
  " examples",
  " vs ahrefs",
  " agency",
  " tutorial",
  " 2026",
  " template",
  " reddit",
  " api",
  " course",
  " guide",
  " services",
  " benchmarks",
];

// Deterministic pseudo-random so SSR and client agree.
function hash(str: string) {
  let h = 2166136261;
  for (let i = 0; i < str.length; i++) {
    h ^= str.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return (h >>> 0) / 4294967295;
}

export function generateKeywords(seed: string, country: string, language: string): KeywordRow[] {
  const base = seed.trim().toLowerCase();
  if (!base) return [];
  const rows: KeywordRow[] = [];
  const seen = new Set<string>();

  for (const suffix of SUFFIXES) {
    for (const modifier of MODIFIERS) {
      const keyword = `${modifier}${base}${suffix}`.trim();
      if (seen.has(keyword) || rows.length >= 60) continue;
      seen.add(keyword);

      const r1 = hash(`${keyword}|${country}|${language}|v`);
      const r2 = hash(`${keyword}|d`);
      const r3 = hash(`${keyword}|c`);
      const lengthPenalty = Math.max(0.06, 1 - keyword.split(" ").length * 0.16);

      const volume = Math.round(((60 + r1 * 140000) * lengthPenalty) / 10) * 10;
      const difficulty = Math.min(
        98,
        Math.max(2, Math.round(r2 * 70 + Math.log10(volume + 10) * 6 - 6)),
      );
      const cpc = Math.round((0.2 + r3 * 14 * (difficulty / 100 + 0.4)) * 100) / 100;
      const competition = Math.round((r3 * 0.55 + difficulty / 220) * 100) / 100;

      const trend = Array.from({ length: 12 }, (_, i) => {
        const t = hash(`${keyword}|t${i}`);
        const drift = 1 + (r2 - 0.5) * 0.5 * (i / 11);
        return Math.max(0.05, Math.round(volume * drift * (0.7 + t * 0.6)));
      });

      rows.push({ keyword, volume, difficulty, cpc, competition, trend });
    }
  }

  return rows.sort((a, b) => b.volume - a.volume);
}

export function toCsv(rows: KeywordRow[]) {
  const header = ["keyword", "volume", "difficulty", "cpc", "competition", "trend"];
  const lines = rows.map((r) =>
    [
      `"${r.keyword.replace(/"/g, '""')}"`,
      r.volume,
      r.difficulty,
      r.cpc.toFixed(2),
      r.competition.toFixed(2),
      `"${r.trend.join(" ")}"`,
    ].join(","),
  );
  return [header.join(","), ...lines].join("\n");
}
