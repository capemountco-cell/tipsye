import { createFileRoute } from "@tanstack/react-router";
import { Link2 } from "lucide-react";
import { PageHeader } from "@/components/app-shell";
import { ModuleEmptyState } from "@/components/module-empty-state";

export const Route = createFileRoute("/backlinks")({
  head: () => ({
    meta: [
      { title: "Backlinks — OpenSEO" },
      {
        name: "description",
        content:
          "Referring domains, anchor text distribution, domain rating and first-seen / lost dates for any domain.",
      },
      { property: "og:title", content: "Backlinks — OpenSEO" },
      {
        property: "og:description",
        content: "Referring domains, anchors and domain rating over time.",
      },
    ],
  }),
  component: Backlinks,
});

function Backlinks() {
  return (
    <>
      <PageHeader
        title="Backlinks"
        description="Referring domains and anchor profile for your tracked domains."
      />
      <ModuleEmptyState
        icon={Link2}
        title="No backlink data yet"
        description="Scaffolded for phase 2. Backlink pulls are the priciest DataForSEO calls, so results will be cached aggressively and cost-estimated before each run."
        bullets={[
          "Referring domains with domain rating",
          "Anchor text distribution",
          "First seen and lost dates with a net-change chart",
        ]}
      />
    </>
  );
}
