import { createFileRoute } from "@tanstack/react-router";
import { useState } from "react";
import { PageHeader } from "@/components/app-shell";

export const Route = createFileRoute("/settings")({
  head: () => ({
    meta: [
      { title: "Settings — OpenSEO" },
      {
        name: "description",
        content:
          "Connect your own DataForSEO API credentials, test the connection and control response caching.",
      },
      { property: "og:title", content: "Settings — OpenSEO" },
      {
        property: "og:description",
        content: "Bring your own DataForSEO key — stored server-side, never in the browser.",
      },
    ],
  }),
  component: Settings,
});

function Settings() {
  const [login, setLogin] = useState("");
  const [key, setKey] = useState("");
  const [status, setStatus] = useState<null | "testing" | "unconfigured">(null);

  return (
    <>
      <PageHeader
        title="Settings"
        description="OpenSEO is bring-your-own-key. Credentials are stored server-side and never shipped to the browser."
      />

      <div className="mx-auto max-w-3xl px-8 py-10">
        <section className="rounded-lg border border-border bg-card">
          <div className="border-b border-border px-5 py-3.5">
            <h2 className="text-[13px] font-semibold">DataForSEO credentials</h2>
            <p className="mt-0.5 text-[12px] text-muted-foreground">
              Find these under API Access in your DataForSEO dashboard.
            </p>
          </div>

          <form
            className="space-y-4 px-5 py-5"
            onSubmit={(e) => {
              e.preventDefault();
              setStatus("testing");
              setTimeout(() => setStatus("unconfigured"), 600);
            }}
          >
            <div>
              <label htmlFor="login" className="block pb-1 text-[12px] text-muted-foreground">
                API login (email)
              </label>
              <input
                id="login"
                value={login}
                onChange={(e) => setLogin(e.target.value)}
                placeholder="you@company.com"
                className="h-9 w-full rounded-md border border-input bg-background px-3 text-[13px] outline-none focus:border-ring focus:ring-2 focus:ring-ring/40"
              />
            </div>
            <div>
              <label htmlFor="apikey" className="block pb-1 text-[12px] text-muted-foreground">
                API password / key
              </label>
              <input
                id="apikey"
                type="password"
                value={key}
                onChange={(e) => setKey(e.target.value)}
                placeholder="••••••••••••••••"
                className="h-9 w-full rounded-md border border-input bg-background px-3 text-[13px] outline-none focus:border-ring focus:ring-2 focus:ring-ring/40"
              />
            </div>

            <div className="flex items-center gap-3 pt-1">
              <button
                type="submit"
                className="h-9 rounded-md bg-primary px-3.5 text-[13px] font-medium text-primary-foreground transition-opacity hover:opacity-90"
              >
                Save & test connection
              </button>
              <span className="text-[12px] text-muted-foreground">
                {status === "testing"
                  ? "Testing…"
                  : status === "unconfigured"
                    ? "Backend not wired yet — key storage lands with the DataForSEO proxy."
                    : "Not connected. All modules run on mock data."}
              </span>
            </div>
          </form>
        </section>

        <section className="mt-4 rounded-lg border border-border bg-card px-5 py-5">
          <h2 className="text-[13px] font-semibold">Caching & spend</h2>
          <dl className="mt-3 space-y-2 text-[13px]">
            <div className="flex justify-between border-b border-border pb-2">
              <dt className="text-muted-foreground">Cache window</dt>
              <dd className="tnum">24 hours</dd>
            </div>
            <div className="flex justify-between border-b border-border pb-2">
              <dt className="text-muted-foreground">Queries this month</dt>
              <dd className="tnum">0</dd>
            </div>
            <div className="flex justify-between">
              <dt className="text-muted-foreground">Estimated spend</dt>
              <dd className="tnum">$0.00</dd>
            </div>
          </dl>
        </section>
      </div>
    </>
  );
}
