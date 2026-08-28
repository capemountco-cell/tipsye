import { createFileRoute } from "@tanstack/react-router";
import { ClipboardCheck } from "lucide-react";
import { PageHeader } from "@/components/app-shell";
import { ModuleEmptyState } from "@/components/module-empty-state";

export const Route = createFileRoute("/site-audit")({
  head: () => ({
    meta: [
      { title: "Site Audit — OpenSEO" },
      {
        name: "description",
        content:
          "Crawl a URL and list technical SEO issues grouped by severity: critical, warning and notice.",
      },
      { property: "og:title", content: "Site Audit — OpenSEO" },
      {
        property: "og:description",
        content: "Crawl any URL and triage technical SEO issues by severity.",
      },
    ],
  }),
  component: SiteAudit,
});

function SiteAudit() {
  return (
    <>
      <PageHeader title="Site Audit" description="Crawl a site and triage technical issues." />
      <ModuleEmptyState
        icon={ClipboardCheck}
        title="No crawls run yet"
        description="Scaffolded for phase 2. Each crawl will store a run record so you can diff issue counts between crawls."
        bullets={[
          "Issues grouped as critical, warning and notice",
          "Per-page detail with the exact failing rule",
          "Crawl history with issue-count deltas",
        ]}
      />
    </>
  );
}
