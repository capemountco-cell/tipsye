import { createFileRoute } from "@tanstack/react-router";
import { useMemo, useState } from "react";
import { Download, Search } from "lucide-react";
import { PageHeader } from "@/components/app-shell";
import { Sparkline } from "@/components/sparkline";
import {
  COUNTRIES,
  LANGUAGES,
  generateKeywords,
  toCsv,
  type KeywordRow,
} from "@/lib/mock-keywords";

export const Route = createFileRoute("/keyword-research")({
  head: () => ({
    meta: [
      { title: "Keyword Research — OpenSEO" },
      {
        name: "description",
        content:
          "Find keyword ideas with monthly volume, difficulty, CPC, competition and 12-month trend. Sort, filter and export to CSV.",
      },
      { property: "og:title", content: "Keyword Research — OpenSEO" },
      {
        property: "og:description",
        content: "Seed keyword in, ranked ideas out — volume, difficulty, CPC and trend.",
      },
    ],
  }),
  component: KeywordResearch,
});

type SortKey = "keyword" | "volume" | "difficulty" | "cpc" | "competition";
const COST_PER_QUERY = 0.0075;

function difficultyTone(d: number) {
  if (d < 30) return "text-success";
  if (d < 60) return "text-foreground";
  return "text-destructive";
}

function KeywordResearch() {
  const [seed, setSeed] = useState("seo tools");
  const [query, setQuery] = useState("seo tools");
  const [country, setCountry] = useState("us");
  const [language, setLanguage] = useState("en");

  const [minVolume, setMinVolume] = useState("");
  const [maxVolume, setMaxVolume] = useState("");
  const [minKd, setMinKd] = useState("");
  const [maxKd, setMaxKd] = useState("");

  const [sortKey, setSortKey] = useState<SortKey>("volume");
  const [sortDir, setSortDir] = useState<"asc" | "desc">("desc");

  const raw = useMemo(() => generateKeywords(query, country, language), [query, country, language]);

  const rows = useMemo(() => {
    const nMinV = minVolume === "" ? -Infinity : Number(minVolume);
    const nMaxV = maxVolume === "" ? Infinity : Number(maxVolume);
    const nMinK = minKd === "" ? -Infinity : Number(minKd);
    const nMaxK = maxKd === "" ? Infinity : Number(maxKd);

    const filtered = raw.filter(
      (r) =>
        r.volume >= nMinV &&
        r.volume <= nMaxV &&
        r.difficulty >= nMinK &&
        r.difficulty <= nMaxK,
    );

    const dir = sortDir === "asc" ? 1 : -1;
    return [...filtered].sort((a, b) => {
      if (sortKey === "keyword") return a.keyword.localeCompare(b.keyword) * dir;
      return ((a[sortKey] as number) - (b[sortKey] as number)) * dir;
    });
  }, [raw, minVolume, maxVolume, minKd, maxKd, sortKey, sortDir]);

  function sortBy(key: SortKey) {
    if (key === sortKey) setSortDir((d) => (d === "asc" ? "desc" : "asc"));
    else {
      setSortKey(key);
      setSortDir(key === "keyword" ? "asc" : "desc");
    }
  }

  function exportCsv() {
    const blob = new Blob([toCsv(rows)], { type: "text/csv;charset=utf-8" });
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = `openseo-${query.replace(/\s+/g, "-")}-${country}.csv`;
    a.click();
    URL.revokeObjectURL(url);
  }

  const totalVolume = rows.reduce((s, r) => s + r.volume, 0);
  const avgKd = rows.length ? Math.round(rows.reduce((s, r) => s + r.difficulty, 0) / rows.length) : 0;

  return (
    <>
      <PageHeader
        title="Keyword Research"
        description="Enter a seed keyword to expand it into ideas with volume, difficulty, CPC and 12-month trend."
      />

      <div className="mx-auto max-w-6xl px-8 py-8">
        <form
          className="rounded-lg border border-border bg-card p-4"
          onSubmit={(e) => {
            e.preventDefault();
            setQuery(seed);
          }}
        >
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
              <label htmlFor="country" className="block pb-1 text-[12px] text-muted-foreground">
                Country
              </label>
              <select
                id="country"
                value={country}
                onChange={(e) => setCountry(e.target.value)}
                className="h-9 rounded-md border border-input bg-background px-2 text-[13px] outline-none focus:border-ring"
              >
                {COUNTRIES.map((c) => (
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
                value={language}
                onChange={(e) => setLanguage(e.target.value)}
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
              className="inline-flex h-9 items-center gap-1.5 rounded-md bg-primary px-3.5 text-[13px] font-medium text-primary-foreground transition-opacity hover:opacity-90"
            >
              <Search className="h-4 w-4" strokeWidth={2} />
              Run search
            </button>
          </div>

          <div className="mt-3 flex flex-wrap items-center gap-x-6 gap-y-2 border-t border-border pt-3 text-[12px] text-muted-foreground">
            <span className="tnum">
              Estimated cost per query{" "}
              <span className="font-medium text-foreground">${COST_PER_QUERY.toFixed(4)}</span>
            </span>
            <span>Cached results are free for 24 hours</span>
            <span className="rounded bg-muted px-1.5 py-0.5 text-foreground">Mock data</span>
          </div>
        </form>

        <div className="mt-4 flex flex-wrap items-end justify-between gap-3">
          <div className="flex flex-wrap items-end gap-3">
            <RangeFilter
              label="Volume"
              min={minVolume}
              max={maxVolume}
              onMin={setMinVolume}
              onMax={setMaxVolume}
            />
            <RangeFilter
              label="Difficulty"
              min={minKd}
              max={maxKd}
              onMin={setMinKd}
              onMax={setMaxKd}
            />
          </div>
          <button
            onClick={exportCsv}
            disabled={!rows.length}
            className="inline-flex h-8 items-center gap-1.5 rounded-md border border-input bg-card px-3 text-[13px] font-medium transition-colors hover:bg-muted disabled:opacity-40"
          >
            <Download className="h-3.5 w-3.5" strokeWidth={2} />
            Export CSV
          </button>
        </div>

        <p className="tnum mt-3 text-[12px] text-muted-foreground">
          {rows.length.toLocaleString()} keywords · {totalVolume.toLocaleString()} combined monthly
          searches · avg. difficulty {avgKd}
        </p>

        <div className="mt-3 overflow-hidden rounded-lg border border-border bg-card">
          <table className="w-full text-[13px]">
            <thead>
              <tr className="border-b border-border text-[11px] uppercase tracking-wider text-muted-foreground">
                <Th label="Keyword" k="keyword" sortKey={sortKey} dir={sortDir} onClick={sortBy} align="left" />
                <Th label="Volume" k="volume" sortKey={sortKey} dir={sortDir} onClick={sortBy} />
                <Th label="KD" k="difficulty" sortKey={sortKey} dir={sortDir} onClick={sortBy} />
                <Th label="CPC" k="cpc" sortKey={sortKey} dir={sortDir} onClick={sortBy} />
                <Th label="Comp." k="competition" sortKey={sortKey} dir={sortDir} onClick={sortBy} />
                <th className="px-3 py-2 text-right font-medium">Trend</th>
              </tr>
            </thead>
            <tbody>
              {rows.map((r: KeywordRow) => (
                <tr key={r.keyword} className="border-b border-border last:border-0 hover:bg-muted/60">
                  <td className="px-3 py-1.5">{r.keyword}</td>
                  <td className="tnum px-3 py-1.5 text-right">{r.volume.toLocaleString()}</td>
                  <td className={`tnum px-3 py-1.5 text-right font-medium ${difficultyTone(r.difficulty)}`}>
                    {r.difficulty}
                  </td>
                  <td className="tnum px-3 py-1.5 text-right">${r.cpc.toFixed(2)}</td>
                  <td className="tnum px-3 py-1.5 text-right text-muted-foreground">
                    {r.competition.toFixed(2)}
                  </td>
                  <td className="px-3 py-1 text-right">
                    <div className="flex justify-end">
                      <Sparkline data={r.trend} />
                    </div>
                  </td>
                </tr>
              ))}
              {!rows.length ? (
                <tr>
                  <td colSpan={6} className="px-3 py-12 text-center text-[13px] text-muted-foreground">
                    No keywords match these filters.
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
    <th className={`px-3 py-2 font-medium ${align === "left" ? "text-left" : "text-right"}`}>
      <button
        onClick={() => onClick(k)}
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
