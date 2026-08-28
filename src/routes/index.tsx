import { createFileRoute, Link } from "@tanstack/react-router";
import { PageHeader } from "@/components/app-shell";
import { Sparkline } from "@/components/sparkline";

export const Route = createFileRoute("/")({
  head: () => ({
    meta: [
      { title: "Dashboard — OpenSEO" },
      {
        name: "description",
        content:
          "OpenSEO dashboard: tracked domains, monitored keywords, average position and backlink totals in one plain, readable view.",
      },
      { property: "og:title", content: "Dashboard — OpenSEO" },
      {
        property: "og:description",
        content: "Pay-as-you-go SEO research. Bring your own DataForSEO key.",
      },
    ],
  }),
  component: Dashboard,
});

const STATS = [
  { label: "Tracked domains", value: "3", meta: "of 10 included" },
  { label: "Keywords monitored", value: "1,284", meta: "+42 this week", delta: "up" as const },
  { label: "Average position", value: "18.4", meta: "-1.2 vs last check", delta: "up" as const },
  { label: "Referring domains", value: "9,617", meta: "-84 lost in 30d", delta: "down" as const },
  { label: "Last crawl", value: "2h ago", meta: "opencart.example.com" },
];

const RECENT = [
  { domain: "acme.io", keywords: 612, avg: 12.1, change: 2.4, crawl: "2h ago" },
  { domain: "northline.co", keywords: 421, avg: 21.7, change: -0.8, crawl: "1d ago" },
  { domain: "hexplate.dev", keywords: 251, avg: 27.9, change: 3.1, crawl: "3d ago" },
];

const TRAFFIC = [820, 910, 870, 1040, 1180, 1120, 1310, 1420, 1380, 1510, 1690, 1740];

function Dashboard() {
  return (
    <>
      <PageHeader
        title="Dashboard"
        description="A snapshot across every project. All figures below are mock data until a DataForSEO key is configured."
        actions={
          <Link
            to="/settings"
            className="rounded-md bg-primary px-3 py-1.5 text-[13px] font-medium text-primary-foreground transition-opacity hover:opacity-90"
          >
            Connect API key
          </Link>
        }
      />

      <div className="mx-auto max-w-6xl px-8 py-10">
        <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-5">
          {STATS.map((s) => (
            <div key={s.label} className="rounded-lg border border-border bg-card p-4">
              <p className="text-[12px] text-muted-foreground">{s.label}</p>
              <p className="tnum mt-2 text-2xl font-semibold tracking-tight">{s.value}</p>
              <p
                className={`tnum mt-1 text-[12px] ${
                  s.delta === "up"
                    ? "text-success"
                    : s.delta === "down"
                      ? "text-destructive"
                      : "text-muted-foreground"
                }`}
              >
                {s.meta}
              </p>
            </div>
          ))}
        </div>

        <div className="mt-8 grid gap-3 lg:grid-cols-3">
          <section className="rounded-lg border border-border bg-card lg:col-span-2">
            <div className="border-b border-border px-4 py-3">
              <h2 className="text-[13px] font-semibold">Projects</h2>
            </div>
            <table className="w-full text-[13px]">
              <thead>
                <tr className="border-b border-border text-left text-[11px] uppercase tracking-wider text-muted-foreground">
                  <th className="px-4 py-2 font-medium">Domain</th>
                  <th className="px-4 py-2 text-right font-medium">Keywords</th>
                  <th className="px-4 py-2 text-right font-medium">Avg. pos.</th>
                  <th className="px-4 py-2 text-right font-medium">Change</th>
                  <th className="px-4 py-2 text-right font-medium">Last crawl</th>
                </tr>
              </thead>
              <tbody>
                {RECENT.map((r) => (
                  <tr key={r.domain} className="border-b border-border last:border-0">
                    <td className="px-4 py-2 font-medium">{r.domain}</td>
                    <td className="tnum px-4 py-2 text-right">{r.keywords.toLocaleString()}</td>
                    <td className="tnum px-4 py-2 text-right">{r.avg.toFixed(1)}</td>
                    <td
                      className={`tnum px-4 py-2 text-right ${r.change >= 0 ? "text-success" : "text-destructive"}`}
                    >
                      {r.change >= 0 ? "+" : ""}
                      {r.change.toFixed(1)}
                    </td>
                    <td className="px-4 py-2 text-right text-muted-foreground">{r.crawl}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </section>

          <section className="rounded-lg border border-border bg-card p-4">
            <h2 className="text-[13px] font-semibold">Estimated organic traffic</h2>
            <p className="tnum mt-3 text-2xl font-semibold tracking-tight">17.4k</p>
            <p className="text-[12px] text-success">+12.6% vs previous 12 months</p>
            <div className="mt-4">
              <Sparkline data={TRAFFIC} width={280} height={64} />
            </div>
          </section>
        </div>
      </div>
    </>
  );
}
