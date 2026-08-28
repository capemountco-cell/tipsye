import { Link } from "@tanstack/react-router";
import {
  LayoutDashboard,
  Search,
  LineChart,
  Users,
  Link2,
  ClipboardCheck,
  Sparkles,
  Settings,
  type LucideIcon,
} from "lucide-react";
import type { ReactNode } from "react";

type NavItem = { to: string; label: string; icon: LucideIcon };

const NAV: { group: string; items: NavItem[] }[] = [
  {
    group: "Research",
    items: [
      { to: "/", label: "Dashboard", icon: LayoutDashboard },
      { to: "/keyword-research", label: "Keyword Research", icon: Search },
      { to: "/competitors", label: "Competitor Insights", icon: Users },
    ],
  },
  {
    group: "Monitoring",
    items: [
      { to: "/rank-tracking", label: "Rank Tracking", icon: LineChart },
      { to: "/backlinks", label: "Backlinks", icon: Link2 },
      { to: "/site-audit", label: "Site Audit", icon: ClipboardCheck },
      { to: "/ai-visibility", label: "AI Visibility", icon: Sparkles },
    ],
  },
];

export function AppShell({ children }: { children: ReactNode }) {
  return (
    <div className="min-h-screen bg-background text-foreground">
      <aside className="fixed inset-y-0 left-0 z-20 hidden w-60 flex-col border-r border-border bg-sidebar md:flex">
        <div className="flex h-14 items-center gap-2 px-5">
          <span className="h-2.5 w-2.5 rounded-[2px] bg-primary" />
          <span className="text-[15px] font-semibold tracking-tight">OpenSEO</span>
        </div>

        <nav className="flex-1 overflow-y-auto px-3 pb-4">
          {NAV.map((section) => (
            <div key={section.group} className="mb-5">
              <p className="px-2 pb-1.5 text-[11px] font-medium uppercase tracking-wider text-muted-foreground">
                {section.group}
              </p>
              <ul className="space-y-0.5">
                {section.items.map((item) => (
                  <li key={item.to}>
                    <Link
                      to={item.to}
                      activeOptions={{ exact: item.to === "/" }}
                      className="group flex items-center gap-2.5 rounded-md px-2 py-1.5 text-[13px] text-muted-foreground transition-colors hover:bg-sidebar-accent hover:text-foreground"
                      activeProps={{
                        className:
                          "bg-sidebar-accent text-foreground font-medium shadow-[inset_2px_0_0_0_var(--primary)]",
                      }}
                    >
                      <item.icon className="h-4 w-4 shrink-0" strokeWidth={1.75} />
                      {item.label}
                    </Link>
                  </li>
                ))}
              </ul>
            </div>
          ))}
        </nav>

        <div className="border-t border-sidebar-border p-3">
          <Link
            to="/settings"
            className="flex items-center gap-2.5 rounded-md px-2 py-1.5 text-[13px] text-muted-foreground transition-colors hover:bg-sidebar-accent hover:text-foreground"
            activeProps={{ className: "bg-sidebar-accent text-foreground font-medium" }}
          >
            <Settings className="h-4 w-4" strokeWidth={1.75} />
            Settings
          </Link>
          <p className="px-2 pt-2 text-[11px] text-muted-foreground">
            Mock data — no API key set
          </p>
        </div>
      </aside>

      <main className="md:pl-60">{children}</main>
    </div>
  );
}

export function PageHeader({
  title,
  description,
  actions,
}: {
  title: string;
  description?: string;
  actions?: ReactNode;
}) {
  return (
    <header className="border-b border-border bg-card px-8 py-6">
      <div className="mx-auto flex max-w-6xl items-start justify-between gap-6">
        <div>
          <h1 className="text-xl font-semibold tracking-tight">{title}</h1>
          {description ? (
            <p className="mt-1 max-w-2xl text-[13px] text-muted-foreground">{description}</p>
          ) : null}
        </div>
        {actions}
      </div>
    </header>
  );
}
