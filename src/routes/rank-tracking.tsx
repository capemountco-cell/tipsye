import { createFileRoute } from "@tanstack/react-router";
import { LineChart } from "lucide-react";
import { PageHeader } from "@/components/app-shell";
import { ModuleEmptyState } from "@/components/module-empty-state";

export const Route = createFileRoute("/rank-tracking")({
  head: () => ({
    meta: [
      { title: "Rank Tracking — OpenSEO" },
      {
        name: "description",
        content:
          "Track daily positions for a domain and keyword list: current rank, change since last check, and best/worst positions.",
      },
      { property: "og:title", content: "Rank Tracking — OpenSEO" },
      {
        property: "og:description",
        content: "Daily positions, deltas and best/worst rank per keyword.",
      },
    ],
  }),
  component: RankTracking,
});

function RankTracking() {
  return (
    <>
      <PageHeader
        title="Rank Tracking"
        description="Monitor how a domain moves for a list of keywords over time."
      />
      <ModuleEmptyState
        icon={LineChart}
        title="No tracked domains yet"
        description="Rank tracking arrives in the next phase. It will run a scheduled position check for each keyword you add to a project."
        bullets={[
          "Add a domain and paste a keyword list",
          "Current position, change vs last check, best and worst",
          "Daily or weekly check cadence with per-check cost shown up front",
        ]}
      />
    </>
  );
}
