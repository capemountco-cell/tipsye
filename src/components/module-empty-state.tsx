import type { LucideIcon } from "lucide-react";
import type { ReactNode } from "react";

export function ModuleEmptyState({
  icon: Icon,
  title,
  description,
  bullets,
  children,
}: {
  icon: LucideIcon;
  title: string;
  description: string;
  bullets?: string[];
  children?: ReactNode;
}) {
  return (
    <div className="mx-auto max-w-6xl px-8 py-10">
      <div className="rounded-lg border border-dashed border-border bg-card px-8 py-14 text-center">
        <div className="mx-auto flex h-10 w-10 items-center justify-center rounded-md bg-muted">
          <Icon className="h-5 w-5 text-muted-foreground" strokeWidth={1.75} />
        </div>
        <h2 className="mt-4 text-[15px] font-semibold">{title}</h2>
        <p className="mx-auto mt-1.5 max-w-md text-[13px] leading-relaxed text-muted-foreground">
          {description}
        </p>
        {bullets?.length ? (
          <ul className="mx-auto mt-6 max-w-sm space-y-1.5 text-left text-[13px] text-muted-foreground">
            {bullets.map((b) => (
              <li key={b} className="flex gap-2">
                <span className="mt-[7px] h-1 w-1 shrink-0 rounded-full bg-primary" />
                {b}
              </li>
            ))}
          </ul>
        ) : null}
        {children ? <div className="mt-6">{children}</div> : null}
      </div>
    </div>
  );
}
