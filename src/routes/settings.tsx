import { createFileRoute } from "@tanstack/react-router";
import { useServerFn } from "@tanstack/react-start";
import { useCallback, useEffect, useState } from "react";
import { RefreshCw } from "lucide-react";
import { PageHeader } from "@/components/app-shell";
import { getUsage, testConnection } from "@/lib/dataforseo.functions";

export const Route = createFileRoute("/settings")({
  head: () => ({
    meta: [
      { title: "Settings — OpenSEO" },
      {
        name: "description",
        content:
          "Check the DataForSEO connection, account balance and rate limits, plus this month's query count and estimated spend.",
      },
      { property: "og:title", content: "Settings — OpenSEO" },
      {
        property: "og:description",
        content: "Connection status, balance, rate limits and running API spend.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: Settings,
});

type Conn = Awaited<ReturnType<typeof testConnection>>;
type Usage = Awaited<ReturnType<typeof getUsage>>;

function Settings() {
  const test = useServerFn(testConnection);
  const usageFn = useServerFn(getUsage);

  const [conn, setConn] = useState<Conn | null>(null);
  const [usage, setUsage] = useState<Usage | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const [c, u] = await Promise.all([test({}), usageFn({})]);
      setConn(c);
      setUsage(u);
    } catch (err) {
      setError(err instanceof Error ? err.message : "Connection check failed");
    } finally {
      setLoading(false);
    }
  }, [test, usageFn]);

  useEffect(() => {
    void load();
  }, [load]);

  return (
    <>
      <PageHeader
        title="Settings"
        description="DataForSEO credentials are stored as Lovable Cloud secrets and never reach the browser."
      />

      <div className="mx-auto max-w-3xl px-8 py-10">
        <section className="rounded-lg border border-border bg-card">
          <div className="flex items-start justify-between gap-4 border-b border-border px-5 py-3.5">
            <div>
              <h2 className="text-[13px] font-semibold">Connection status</h2>
              <p className="mt-0.5 text-[12px] text-muted-foreground">
                Verified live through <span className="tnum">appendix/user_data</span>.
              </p>
            </div>
            <button
              type="button"
              onClick={() => void load()}
              disabled={loading}
              className="inline-flex h-8 items-center gap-1.5 rounded-md border border-input bg-card px-3 text-[13px] font-medium transition-colors hover:bg-muted disabled:opacity-40"
            >
              <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} strokeWidth={2} />
              Re-test connection
            </button>
          </div>

          <div className="px-5 py-5 text-[13px]">
            {loading && !conn ? (
              <p className="text-muted-foreground">Checking connection…</p>
            ) : error ? (
              <p className="text-destructive">{error}</p>
            ) : conn ? (
              <>
                <div className="flex items-center gap-2">
                  <span
                    className={`inline-block h-2 w-2 rounded-full ${
                      conn.connected ? "bg-success" : "bg-destructive"
                    }`}
                  />
                  <span className="font-medium">{conn.connected ? "Connected" : "Not connected"}</span>
                </div>

                {conn.missingSecrets.length ? (
                  <div className="mt-3 rounded-md border border-destructive/40 bg-destructive/5 px-3 py-2 text-[12px] text-destructive">
                    Missing secret{conn.missingSecrets.length > 1 ? "s" : ""}:{" "}
                    <span className="font-medium">{conn.missingSecrets.join(", ")}</span>. Set{" "}
                    {conn.missingSecrets.length > 1 ? "them" : "it"} in Lovable Cloud settings
                    (Project Settings → Secrets) and re-test.
                  </div>
                ) : !conn.connected ? (
                  <div className="mt-3 rounded-md border border-destructive/40 bg-destructive/5 px-3 py-2 text-[12px] text-destructive">
                    DataForSEO {conn.statusCode ?? ""} — {conn.statusMessage ?? "credentials rejected"}.
                    Check DATAFORSEO_LOGIN and DATAFORSEO_PASSWORD in Lovable Cloud settings.
                  </div>
                ) : null}

                <dl className="mt-4 space-y-2">
                  <Row label="Account login" value={conn.login ?? "—"} />
                  <Row
                    label="Account balance"
                    value={conn.balance === null ? "—" : `$${conn.balance.toFixed(2)}`}
                  />
                </dl>

                {conn.rates.length ? (
                  <div className="mt-4">
                    <h3 className="text-[12px] font-medium text-muted-foreground">Rate limits</h3>
                    <dl className="mt-2 space-y-2">
                      {conn.rates.map((r) => (
                        <Row
                          key={r.name}
                          label={r.name}
                          value={`${r.used ?? 0} / ${r.limit ?? "—"}`}
                        />
                      ))}
                    </dl>
                  </div>
                ) : null}
              </>
            ) : null}
          </div>
        </section>

        <section className="mt-4 rounded-lg border border-border bg-card px-5 py-5">
          <h2 className="text-[13px] font-semibold">Caching & spend</h2>
          <dl className="mt-3 space-y-2 text-[13px]">
            <Row label="Cache window" value="24 hours" />
            <Row label="Queries this month" value={(usage?.queries ?? 0).toLocaleString()} />
            <Row label="Served from cache" value={(usage?.cachedQueries ?? 0).toLocaleString()} />
            <Row label="Estimated spend" value={`$${(usage?.spend ?? 0).toFixed(4)}`} />
          </dl>
        </section>
      </div>
    </>
  );
}

function Row({ label, value }: { label: string; value: string }) {
  return (
    <div className="flex justify-between gap-4 border-b border-border pb-2 last:border-0 last:pb-0">
      <dt className="text-muted-foreground">{label}</dt>
      <dd className="tnum truncate">{value}</dd>
    </div>
  );
}
