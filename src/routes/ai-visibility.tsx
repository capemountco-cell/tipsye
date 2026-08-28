import { createFileRoute } from "@tanstack/react-router";
import { Sparkles } from "lucide-react";
import { PageHeader } from "@/components/app-shell";
import { ModuleEmptyState } from "@/components/module-empty-state";

export const Route = createFileRoute("/ai-visibility")({
  head: () => ({
    meta: [
      { title: "AI Visibility — OpenSEO" },
      {
        name: "description",
        content:
          "Track whether your domain gets cited in AI answer engines for the prompts your buyers actually ask.",
      },
      { property: "og:title", content: "AI Visibility — OpenSEO" },
      {
        property: "og:description",
        content: "Citation tracking for AI answer engines.",
      },
    ],
  }),
  component: AiVisibility,
});

function AiVisibility() {
  return (
    <>
      <PageHeader
        title="AI Visibility"
        description="Measure how often answer engines cite your domain."
      />
      <ModuleEmptyState
        icon={Sparkles}
        title="No prompts tracked yet"
        description="Scaffolded for phase 2. You'll add a prompt set per project and OpenSEO will record whether your domain appears in the cited sources."
        bullets={[
          "Citation rate per prompt and per engine",
          "Which competitor domains get cited instead",
          "Share-of-voice trend over time",
        ]}
      />
    </>
  );
}
