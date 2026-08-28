export type KeywordRow = {
  keyword: string;
  volume: number | null;
  difficulty: number | null;
  cpc: number | null;
  competition: number | null;
  competitionLevel: string | null;
  lowTopOfPageBid: number | null;
  highTopOfPageBid: number | null;
  intent: string | null;
  intentProbability: number | null;
  serpFeatures: string[];
  serpItemsCount: number | null;
  backlinks: number | null;
  referringDomains: number | null;
  rank: number | null;
  lastUpdated: string | null;
  trend: number[];
};

type AnyRec = Record<string, unknown>;

function num(v: unknown): number | null {
  return typeof v === "number" && Number.isFinite(v) ? v : null;
}
function str(v: unknown): string | null {
  return typeof v === "string" && v.length ? v : null;
}

export function normalizeKeywordItems(items: unknown[]): KeywordRow[] {
  return items.map((raw) => {
    const item = (raw ?? {}) as AnyRec;
    const info = (item["keyword_info"] ?? {}) as AnyRec;
    const props = (item["keyword_properties"] ?? {}) as AnyRec;
    const intentInfo = (item["search_intent_info"] ?? {}) as AnyRec;
    const serpInfo = (item["serp_info"] ?? {}) as AnyRec;
    const avgBacklinks = (item["avg_backlinks_info"] ?? {}) as AnyRec;

    const monthly = Array.isArray(info["monthly_searches"])
      ? (info["monthly_searches"] as AnyRec[])
      : [];
    const trend = monthly
      .slice()
      .reverse()
      .map((m) => num(m["search_volume"]) ?? 0)
      .slice(-12);

    return {
      keyword: str(item["keyword"]) ?? "",
      volume: num(info["search_volume"]),
      difficulty: num(props["keyword_difficulty"]),
      cpc: num(info["cpc"]),
      competition: num(info["competition"]),
      competitionLevel: str(info["competition_level"]),
      lowTopOfPageBid: num(info["low_top_of_page_bid"]),
      highTopOfPageBid: num(info["high_top_of_page_bid"]),
      intent: str(intentInfo["main_intent"]),
      intentProbability: num(intentInfo["probability"]),
      serpFeatures: Array.isArray(serpInfo["serp_item_types"])
        ? (serpInfo["serp_item_types"] as unknown[]).filter(
            (t): t is string => typeof t === "string",
          )
        : [],
      serpItemsCount: num(serpInfo["se_results_count"]),
      backlinks: num(avgBacklinks["backlinks"]),
      referringDomains: num(avgBacklinks["referring_domains"]),
      rank: num(avgBacklinks["rank"]),
      lastUpdated: str(info["last_updated_time"]),
      trend,
    };
  });
}

export const KEYWORD_COLUMNS = [
  { key: "keyword", label: "Keyword", align: "left" as const },
  { key: "volume", label: "Volume", align: "right" as const },
  { key: "difficulty", label: "KD", align: "right" as const },
  { key: "cpc", label: "CPC", align: "right" as const },
  { key: "competition", label: "Comp.", align: "right" as const },
  { key: "competitionLevel", label: "Comp. level", align: "right" as const },
  { key: "lowTopOfPageBid", label: "Low bid", align: "right" as const },
  { key: "highTopOfPageBid", label: "High bid", align: "right" as const },
  { key: "intent", label: "Intent", align: "right" as const },
  { key: "intentProbability", label: "Intent prob.", align: "right" as const },
  { key: "serpFeatures", label: "SERP features", align: "left" as const },
  { key: "serpItemsCount", label: "Results", align: "right" as const },
  { key: "backlinks", label: "Avg. backlinks", align: "right" as const },
  { key: "referringDomains", label: "Avg. ref. domains", align: "right" as const },
  { key: "rank", label: "Avg. rank", align: "right" as const },
  { key: "lastUpdated", label: "Updated", align: "right" as const },
  { key: "trend", label: "Trend", align: "right" as const },
] satisfies { key: keyof KeywordRow; label: string; align: "left" | "right" }[];

export type KeywordColumnKey = (typeof KEYWORD_COLUMNS)[number]["key"];

export function formatCell(row: KeywordRow, key: KeywordColumnKey): string {
  const v = row[key];
  if (v === null || v === undefined || v === "") return "—";
  if (Array.isArray(v)) return v.length ? v.join(", ") : "—";
  if (key === "cpc" || key === "lowTopOfPageBid" || key === "highTopOfPageBid")
    return `$${(v as number).toFixed(2)}`;
  if (key === "competition" || key === "intentProbability") return (v as number).toFixed(2);
  if (typeof v === "number") return v.toLocaleString();
  return String(v);
}

export function toCsv(rows: KeywordRow[], columns: KeywordColumnKey[]) {
  const esc = (s: string) => `"${s.replace(/"/g, '""')}"`;
  const header = columns.join(",");
  const lines = rows.map((r) =>
    columns
      .map((c) => {
        const v = r[c];
        if (Array.isArray(v)) return esc(v.join(" "));
        if (v === null || v === undefined) return "";
        return typeof v === "number" ? String(v) : esc(String(v));
      })
      .join(","),
  );
  return [header, ...lines].join("\n");
}

export const LOCATIONS = [
  { code: 2840, label: "United States" },
  { code: 2826, label: "United Kingdom" },
  { code: 2276, label: "Germany" },
  { code: 2250, label: "France" },
  { code: 2724, label: "Spain" },
  { code: 2076, label: "Brazil" },
  { code: 2356, label: "India" },
  { code: 2036, label: "Australia" },
  { code: 2124, label: "Canada" },
  { code: 2528, label: "Netherlands" },
];

export const LANGUAGES = [
  { code: "en", label: "English" },
  { code: "de", label: "German" },
  { code: "fr", label: "French" },
  { code: "es", label: "Spanish" },
  { code: "pt", label: "Portuguese" },
  { code: "nl", label: "Dutch" },
];
