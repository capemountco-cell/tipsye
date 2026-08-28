import { createServerFn } from "@tanstack/react-start";
import { z } from "zod";

const keywordInput = z.object({
  seed: z.string().min(1).max(200),
  locationCode: z.number().int(),
  languageCode: z.string().min(2).max(8),
  mode: z.enum(["ideas", "suggestions", "related"]).default("ideas"),
  limit: z.number().int().min(1).max(1000).default(200),
});

export const searchKeywords = createServerFn({ method: "POST" })
  .inputValidator((data) => keywordInput.parse(data))
  .handler(async ({ data }) => {
    const { dataForSeo } = await import("./dataforseo.server");
    const { normalizeKeywordItems } = await import("./dataforseo-normalize");

    const endpoint =
      data.mode === "related"
        ? "dataforseo_labs/google/related_keywords/live"
        : data.mode === "suggestions"
          ? "dataforseo_labs/google/keyword_suggestions/live"
          : "dataforseo_labs/google/keyword_ideas/live";

    const task: Record<string, unknown> = {
      location_code: data.locationCode,
      language_code: data.languageCode,
      limit: data.limit,
      include_serp_info: true,
      include_clickstream_data: false,
    };
    if (data.mode === "ideas") task["keywords"] = [data.seed];
    else task["keyword"] = data.seed;
    if (data.mode === "related") task["depth"] = 2;

    const result = await dataForSeo(endpoint, [task]);
    const first = (result.data?.[0] ?? {}) as { items?: unknown[]; total_count?: number };

    return {
      ok: result.ok,
      cached: result.cached,
      cachedAt: result.cachedAt ?? null,
      cost: result.cost,
      statusCode: result.statusCode ?? null,
      statusMessage: result.statusMessage ?? null,
      missingSecrets: result.missingSecrets ?? [],
      endpoint,
      totalCount: first.total_count ?? 0,
      rows: normalizeKeywordItems(first.items ?? []),
    };
  });

export const testConnection = createServerFn({ method: "POST" }).handler(async () => {
  const { dataForSeo, missingCredentials } = await import("./dataforseo.server");

  const missing = missingCredentials();
  if (missing.length) {
    return {
      connected: false,
      missingSecrets: missing,
      statusCode: null,
      statusMessage: `Missing secret(s): ${missing.join(", ")}`,
      login: null as string | null,
      balance: null as number | null,
      rates: [] as { name: string; limit: number | null; used: number | null }[],
    };
  }

  const result = await dataForSeo("appendix/user_data", [{}], { skipCache: true });
  const info = (result.data?.[0] ?? {}) as {
    login?: string;
    money?: { balance?: number };
    rates?: { limits?: Record<string, unknown> };
    price?: unknown;
    limits?: Record<string, unknown>;
  };

  const rateSource = (info.rates ?? info.limits ?? {}) as Record<string, unknown>;
  const rates = Object.entries(rateSource)
    .filter(([, v]) => typeof v === "number" || (v && typeof v === "object"))
    .map(([name, v]) => {
      if (typeof v === "number") return { name, limit: v, used: null as number | null };
      const o = v as Record<string, unknown>;
      return {
        name,
        limit: typeof o["limit"] === "number" ? (o["limit"] as number) : null,
        used: typeof o["used"] === "number" ? (o["used"] as number) : null,
      };
    })
    .slice(0, 12);

  return {
    connected: result.ok,
    missingSecrets: [] as string[],
    statusCode: result.statusCode ?? null,
    statusMessage: result.statusMessage ?? null,
    login: info.login ?? null,
    balance: typeof info.money?.balance === "number" ? info.money.balance : null,
    rates,
  };
});

export const getUsage = createServerFn({ method: "GET" }).handler(async () => {
  const { usageSummary } = await import("./dataforseo.server");
  return usageSummary();
});
