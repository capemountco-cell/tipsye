import { createFileRoute } from "@tanstack/react-router";
import { Users } from "lucide-react";
import { PageHeader } from "@/components/app-shell";
import { ModuleEmptyState } from "@/components/module-empty-state";

export const Route = createFileRoute("/competitors")({
  head: () => ({
    meta: [
      { title: "Competitor Insights — OpenSEO" },
      {
        name: "description",
        content:
          "Compare a competitor domain against yours: overlapping keywords, keyword gaps and estimated organic traffic.",
      },
      { property: "og:title", content: "Competitor Insights — OpenSEO" },
      {
        property: "og:description",
        content: "Overlapping keywords and traffic estimates for any competitor domain.",
      },
    ],
  }),
  component: Competitors,
});

function Competitors() {
  return (
    <>
      <PageHeader
        title="Competitor Insights"
        description="See which keywords you share with a competitor and where the gaps are."
      />
      <ModuleEmptyState
        icon={Users}
        title="No competitor analysed yet"
        description="This module is scaffolded. Once wired to DataForSEO it will pull a competitor's organic keyword set and diff it against your project."
        bullets={[
          "Overlapping keywords with position for both domains",
          "Keyword gap: terms they rank for and you don't",
          "Estimated monthly organic traffic and traffic value",
        ]}
      />
    </>
  );
}
