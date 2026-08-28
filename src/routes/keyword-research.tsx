import { createFileRoute } from "@tanstack/react-router";
import { useServerFn } from "@tanstack/react-start";
import { useMemo, useState } from "react";
import { Download, Search, SlidersHorizontal } from "lucide-react";
import { PageHeader } from "@/components/app-shell";
import { Sparkline } from "@/components/sparkline";
import { searchKeywords } from "@/lib/dataforseo.functions";
import {
  KEYWORD_COLUMNS,
  LANGUAGES,
  LOCATIONS,
  formatCell,
  toCsv,
  type KeywordColumnKey,
  type KeywordRow,
} from "@/lib/dataforseo-normalize";

export const Route = createFileRoute("/keyword-research")({
  head: () => ({
    meta: [
      { title: "Keyword Research — OpenSEO" },
      {
        name: "description",
        content:
          "Live DataForSEO keyword ideas: volume, difficulty, CPC, bids, intent, SERP features and 12-month trend, with column toggles and CSV export.",
      },
      { property: "og:title", content: "Keyword Research — OpenSEO" },
      {
        property: "og:description",
        content: "Seed keyword in, live DataForSEO metrics out — every field returned, nothing dropped.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: KeywordResearch,
});

type SortKey = KeywordColumnKey;

const DEFAULT_COLUMNS: KeywordColumnKey[] = [
  "keyword",
  "volume",
  "difficulty",
  "cpc",
  "competition",
  "intent",
  "serpFeatures",
  "trend",
];

type SearchResult = Awaited<ReturnType<typeof searchKeywords>>;

function difficultyTone(d: number | null) {
  if (d === null) return "text-muted-foreground";
  if (d < 30) return "text-success";
  if (d < 60) return "text-foreground";
  return "text-destructive";
}

function KeywordResearch() {
  const run = useServerFn(searchKeywords);

  const [seed, setSeed] = useState("");
  const [locationCode, setLocationCode] = useState(2840);
  const [languageCode, setLanguageCode] = useState("en");
  const [mode, setMode] = useState<"ideas" | "suggestions" | "related">("ideas");

  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [result, setResult] = useState<SearchResult | null>(null);

  const [minVolume, setMinVolume] = useState("");
  const [maxVolume, setMaxVolume] = useState("");
  const [minKd, setMinKd] = useState("");
  const [maxKd, setMaxKd] = useState("");

  const [visible, setVisible] = useState<KeywordColumnKey[]>(DEFAULT_COLUMNS);
  const [showColumns, setShowColumns] = useState(false);

  const [sortKey, setSortKey] = useState<SortKey>("volume");
  const [sortDir, setSortDir] = useState<"asc" | "desc">("desc");

  const raw = result?.rows ?? [];

  const rows = useMemo(() => {
    const nMinV = minVolume === "" ? -Infinity : Number(minVolume);
    const nMaxV = maxVolume === "" ? Infinity : Number(maxVolume);
    const nMinK = minKd === "" ? -Infinity : Number(minKd);
    const nMaxK = maxKd === "" ? Infinity : Number(maxKd);

    const filtered = raw.filter((r) => {
      const v = r.volume ?? 0;
      const k = r.difficulty ?? 0;
      return v >= nMinV && v <= nMaxV && k >= nMinK && k <= nMaxK;
    });

    const dir = sortDir === "asc" ? 1 : -1;
    return [...filtered].sort((a, b) => {
      const av = a[sortKey];
      const bv = b[sortKey];
      if (typeof av === "number" || typeof bv === "number")
        return (((av as number) ?? -1) - ((bv as number) ?? -1)) * dir;
      return String(av ?? "").localeCompare(String(bv ?? "")) * dir;
    });
  }, [raw, minVolume, maxVolume, minKd, maxKd, sortKey, sortDir]);

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    if (!seed.trim()) return;
    setLoading(true);
    setError(null);
    try {
      const res = await run({ data: { seed: seed.trim(), locationCode, languageCode, mode, limit: 200 } });
      setResult(res);
      if (!res.ok) {
        setError(
          res.missingSecrets.length
            ? `Missing Lovable Cloud secret(s): ${res.missingSecrets.join(", ")}. Add them in Lovable Cloud settings.`
            : `DataForSEO ${res.statusCode ?? ""} — ${res.statusMessage ?? "request failed"}`,
        );
      }
    } catch (err) {
      setError(err instanceof Error ? err.message : "Request failed");
    } finally {
      setLoading(false);
    }
  }

  function sortBy(key: SortKey) {
    if (key === sortKey) setSortDir((d) => (d === "asc" ? "desc" : "asc"));
    else {
      setSortKey(key);
      setSortDir(key === "keyword" ? "asc" : "desc");
    }
  }

  function exportCsv() {
    const blob = new Blob([toCsv(rows, visible)], { type: "text/csv;charset=utf-8" });
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = `openseo-${seed.replace(/\s+/g, "-") || "keywords"}-${locationCode}.csv`;
    a.click();
    URL.revokeObjectURL(url);
  }

  const totalVolume = rows.reduce((s, r) => s + (r.volume ?? 0), 0);
  const withKd = rows.filter((r) => r.difficulty !== null);
  const avgKd = withKd.length
    ? Math.round(withKd.reduce((s, r) => s + (r.difficulty ?? 0), 0) / withKd.length)
    : 0;

  const columns = KEYWORD_COLUMNS.filter((c) => visible.includes(c.key));

  return (
    <>
      <PageHeader
        title="Keyword Research"
        description="Live DataForSEO Labs data — volume, difficulty, CPC, bids, intent, SERP features and 12-month trend."
      />

      <div className="mx-auto max-w-7xl px-8 py-8">
        <form className="rounded-lg border border-border bg-card p-4" onSubmit={submit}>
          <div className="flex flex-wrap items-end gap-3">
            <div className="min-w-64 flex-1">
              <label htmlFor="seed" className="block pb-1 text-[12px] text-muted-foreground">
                Seed keyword
              </label>
              <input
                id="seed"
                value={seed}
                onChange={(e) => setSeed(e.target.value)}
                placeholder="e.g. project management software"
                className="h-9 w-full rounded-md border border-input bg-background px-3 text-[13px] outline-none focus:border-ring focus:ring-2 focus:ring-ring/40"
              />
            </div>
            <div>
              <label htmlFor="mode" className="block pb-1 text-[12px] text-muted-foreground">
                Endpoint
              </label>
              <select
                id="mode"
                value={mode}
                onChange={(e) => setMode(e.target.value as typeof mode)}
                className="h-9 rounded-md border border-input bg-background px-2 text-[13px] outline-none focus:border-ring"
              >
                <option value="ideas">Keyword ideas</option>
                <option value="suggestions">Keyword suggestions</option>
                <option value="related">Related keywords</option>
              </select>
            </div>
            <div>
              <label htmlFor="location" className="block pb-1 text-[12px] text-muted-foreground">
                Location
              </label>
              <select
                id="location"
                value={locationCode}
                onChange={(e) => setLocationCode(Number(e.target.value))}
                className="h-9 rounded-md border border-input bg-background px-2 text-[13px] outline-none focus:border-ring"
              >
                {LOCATIONS.map((c) => (
                  <option key={c.code} value={c.code}>
                    {c.label}
                  </option>
                ))}
              </select>
            </div>
            <div>
              <label htmlFor="language" className="block pb-1 text-[12px] text-muted-foreground">
                Language
              </label>
              <select
                id="language"
                value={languageCode}
                onChange={(e) => setLanguageCode(e.target.value)}
                className="h-9 rounded-md border border-input bg-background px-2 text-[13px] outline-none focus:border-ring"
              >
                {LANGUAGES.map((l) => (
                  <option key={l.code} value={l.code}>
                    {l.label}
                  </option>
                ))}
              </select>
            </div>
            <button
              type="submit"
              disabled={loading || !seed.trim()}
              className="inline-flex h-9 items-center gap-1.5 rounded-md bg-primary px-3.5 text-[13px] font-medium text-primary-foreground transition-opacity hover:opacity-90 disabled:opacity-40"
            >
              <Search className="h-4 w-4" strokeWidth={2} />
              {loading ? "Running…" : "Run search"}
            </button>
          </div>

          <div className="mt-3 flex flex-wrap items-center gap-x-6 gap-y-2 border-t border-border pt-3 text-[12px] text-muted-foreground">
            {result ? (
              <>
                <span className="tnum">
                  Cost{" "}
                  <span className="font-medium text-foreground">${result.cost.toFixed(4)}</span>
                </span>
                {result.cached ? (
                  <span className="rounded bg-accent px-1.5 py-0.5 font-medium text-accent-foreground">
                    Cached
                  </span>
                ) : (
                  <span>Live call — cached for 24 hours</span>
                )}
                <span className="truncate">{result.endpoint}</span>
              </>
            ) : (
              <span>Results are cached for 24 hours, so repeat lookups cost nothing.</span>
            )}
          </div>
        </form>

        {error ? (
          <p className="mt-3 rounded-md border border-destructive/40 bg-destructive/5 px-3 py-2 text-[13px] text-destructive">
            {error}
          </p>
        ) : null}

        <div className="mt-4 flex flex-wrap items-end justify-between gap-3">
          <div className="flex flex-wrap items-end gap-3">
            <RangeFilter label="Volume" min={minVolume} max={maxVolume} onMin={setMinVolume} onMax={setMaxVolume} />
            <RangeFilter label="Difficulty" min={minKd} max={maxKd} onMin={setMinKd} onMax={setMaxKd} />
          </div>
          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={() => setShowColumns((s) => !s)}
              className="inline-flex h-8 items-center gap-1.5 rounded-md border border-input bg-card px-3 text-[13px] font-medium transition-colors hover:bg-muted"
            >
              <SlidersHorizontal className="h-3.5 w-3.5" strokeWidth={2} />
              Columns
            </button>
            <button
              type="button"
              onClick={exportCsv}
              disabled={!rows.length}
              className="inline-flex h-8 items-center gap-1.5 rounded-md border border-input bg-card px-3 text-[13px] font-medium transition-colors hover:bg-muted disabled:opacity-40"
            >
              <Download className="h-3.5 w-3.5" strokeWidth={2} />
              Export CSV
            </button>
          </div>
        </div>

        {showColumns ? (
          <div className="mt-3 flex flex-wrap gap-x-5 gap-y-2 rounded-lg border border-border bg-card p-3 text-[12px]">
            {KEYWORD_COLUMNS.map((c) => (
              <label key={c.key} className="flex items-center gap-1.5">
                <input
                  type="checkbox"
                  checked={visible.includes(c.key)}
                  onChange={(e) =>
                    setVisible((v) =>
                      e.target.checked ? [...v, c.key] : v.filter((k) => k !== c.key),
                    )
                  }
                />
                {c.label}
              </label>
            ))}
          </div>
        ) : null}

        <p className="tnum mt-3 text-[12px] text-muted-foreground">
          {rows.length.toLocaleString()} keywords · {totalVolume.toLocaleString()} combined monthly
          searches · avg. difficulty {avgKd}
          {result ? ` · ${result.totalCount.toLocaleString()} available` : ""}
        </p>

        <div className="mt-3 overflow-x-auto rounded-lg border border-border bg-card">
          <table className="w-full text-[13px]">
            <thead>
              <tr className="border-b border-border text-[11px] uppercase tracking-wider text-muted-foreground">
                {columns.map((c) => (
                  <Th
                    key={c.key}
                    label={c.label}
                    k={c.key}
                    sortKey={sortKey}
                    dir={sortDir}
                    onClick={sortBy}
                    align={c.align}
                  />
                ))}
              </tr>
            </thead>
            <tbody>
              {rows.map((r: KeywordRow, i) => (
                <tr key={`${r.keyword}-${i}`} className="border-b border-border last:border-0 hover:bg-muted/60">
                  {columns.map((c) => (
                    <td
                      key={c.key}
                      className={`px-3 py-1.5 ${c.align === "left" ? "" : "tnum text-right"} ${
                        c.key === "difficulty" ? `font-medium ${difficultyTone(r.difficulty)}` : ""
                      }`}
                    >
                      {c.key === "trend" ? (
                        <div className="flex justify-end">
                          {r.trend.length ? <Sparkline data={r.trend} /> : "—"}
                        </div>
                      ) : (
                        formatCell(r, c.key)
                      )}
                    </td>
                  ))}
                </tr>
              ))}
              {!rows.length ? (
                <tr>
                  <td
                    colSpan={Math.max(1, columns.length)}
                    className="px-3 py-12 text-center text-[13px] text-muted-foreground"
                  >
                    {loading
                      ? "Querying DataForSEO…"
                      : result
                        ? "No keywords match these filters."
                        : "Enter a seed keyword and run a search."}
                  </td>
                </tr>
              ) : null}
            </tbody>
          </table>
        </div>
      </div>
    </>
  );
}

function RangeFilter({
  label,
  min,
  max,
  onMin,
  onMax,
}: {
  label: string;
  min: string;
  max: string;
  onMin: (v: string) => void;
  onMax: (v: string) => void;
}) {
  return (
    <div>
      <span className="block pb-1 text-[12px] text-muted-foreground">{label} range</span>
      <div className="flex items-center gap-1.5">
        <input
          inputMode="numeric"
          value={min}
          onChange={(e) => onMin(e.target.value.replace(/\D/g, ""))}
          placeholder="min"
          aria-label={`Minimum ${label}`}
          className="tnum h-8 w-20 rounded-md border border-input bg-card px-2 text-[13px] outline-none focus:border-ring"
        />
        <span className="text-muted-foreground">–</span>
        <input
          inputMode="numeric"
          value={max}
          onChange={(e) => onMax(e.target.value.replace(/\D/g, ""))}
          placeholder="max"
          aria-label={`Maximum ${label}`}
          className="tnum h-8 w-20 rounded-md border border-input bg-card px-2 text-[13px] outline-none focus:border-ring"
        />
      </div>
    </div>
  );
}

function Th({
  label,
  k,
  sortKey,
  dir,
  onClick,
  align = "right",
}: {
  label: string;
  k: SortKey;
  sortKey: SortKey;
  dir: "asc" | "desc";
  onClick: (k: SortKey) => void;
  align?: "left" | "right";
}) {
  const active = sortKey === k;
  return (
    <th className={`whitespace-nowrap px-3 py-2 font-medium ${align === "left" ? "text-left" : "text-right"}`}>
      <button
        onClick={() => onClick(k)}
        type="button"
        className={`inline-flex items-center gap-1 uppercase tracking-wider transition-colors hover:text-foreground ${
          active ? "text-foreground" : ""
        }`}
      >
        {label}
        <span className={active ? "opacity-100" : "opacity-0"}>{dir === "asc" ? "↑" : "↓"}</span>
      </button>
    </th>
  );
}
