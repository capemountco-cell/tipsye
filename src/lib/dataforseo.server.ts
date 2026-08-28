/**
 * Shared DataForSEO proxy.
 * Credentials live in Lovable Cloud secrets and never leave the server.
 */

export type DfsResult<T = unknown> = {
  ok: boolean;
  cached: boolean;
  cost: number;
  cachedAt?: string | undefined;
  statusCode?: number | undefined;
  statusMessage?: string | undefined;
  missingSecrets?: string[] | undefined;
  data: T[];
  raw?: unknown;
};

const API_BASE = "https://api.dataforseo.com/v3/";
const DEFAULT_TTL_HOURS = 24;

export function missingCredentials(): string[] {
  const missing: string[] = [];
  if (!process.env["DATAFORSEO_LOGIN"]) missing.push("DATAFORSEO_LOGIN");
  if (!process.env["DATAFORSEO_PASSWORD"]) missing.push("DATAFORSEO_PASSWORD");
  return missing;
}

function authHeader() {
  const login = process.env["DATAFORSEO_LOGIN"] ?? "";
  const password = process.env["DATAFORSEO_PASSWORD"] ?? "";
  return `Basic ${btoa(`${login}:${password}`)}`;
}

async function sha256(input: string) {
  const bytes = new TextEncoder().encode(input);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function stableStringify(value: unknown): string {
  if (Array.isArray(value)) return `[${value.map(stableStringify).join(",")}]`;
  if (value && typeof value === "object") {
    const entries = Object.entries(value as Record<string, unknown>)
      .filter(([, v]) => v !== undefined)
      .sort(([a], [b]) => a.localeCompare(b));
    return `{${entries.map(([k, v]) => `${JSON.stringify(k)}:${stableStringify(v)}`).join(",")}}`;
  }
  return JSON.stringify(value ?? null);
}

async function admin() {
  const mod = await import("@/integrations/supabase/client.server");
  return mod.supabaseAdmin;
}

async function logUsage(entry: {
  endpoint: string;
  cost: number;
  cached: boolean;
  statusCode?: number | undefined;
  statusMessage?: string | undefined;
}) {
  try {
    const db = await admin();
    await db.from("api_usage").insert({
      endpoint: entry.endpoint,
      cost: entry.cost,
      cached: entry.cached,
      status_code: entry.statusCode ?? null,
      status_message: entry.statusMessage ?? null,
    });
  } catch (error) {
    console.error("api_usage log failed", error);
  }
}

/**
 * POST to a DataForSEO live endpoint through the cache.
 * `tasks` is always an array of task objects (DataForSEO's contract).
 */
export async function dataForSeo<T = unknown>(
  endpoint: string,
  tasks: Record<string, unknown>[],
  options: {
    ttlHours?: number | undefined;
    method?: "POST" | "GET" | undefined;
    skipCache?: boolean | undefined;
  } = {},
): Promise<DfsResult<T>> {
  const missing = missingCredentials();
  if (missing.length) {
    return {
      ok: false,
      cached: false,
      cost: 0,
      missingSecrets: missing,
      statusMessage: `Missing Lovable Cloud secret(s): ${missing.join(", ")}`,
      data: [],
    };
  }

  const ttlHours = options.ttlHours ?? DEFAULT_TTL_HOURS;
  const paramsHash = await sha256(stableStringify(tasks));
  const cacheKey = `${endpoint}:${paramsHash}`;
  const db = await admin();

  if (!options.skipCache) {
    const { data: hit } = await db
      .from("api_cache")
      .select("response, cost, created_at, expires_at")
      .eq("cache_key", cacheKey)
      .gt("expires_at", new Date().toISOString())
      .maybeSingle();

    if (hit) {
      const payload = hit.response as { tasks?: { result?: unknown[] }[] };
      await logUsage({ endpoint, cost: 0, cached: true, statusCode: 20000 });
      return {
        ok: true,
        cached: true,
        cost: Number(hit.cost ?? 0),
        cachedAt: hit.created_at as string,
        statusCode: 20000,
        data: (payload?.tasks?.[0]?.result ?? []) as T[],
        raw: payload,
      };
    }
  }

  let payload: {
    status_code?: number;
    status_message?: string;
    cost?: number;
    tasks?: { status_code?: number; status_message?: string; cost?: number; result?: unknown[] }[];
  };

  try {
    const response = await fetch(`${API_BASE}${endpoint}`, {
      method: options.method ?? "POST",
      headers: { Authorization: authHeader(), "Content-Type": "application/json" },
      ...(options.method === "GET" ? {} : { body: JSON.stringify(tasks) }),
    });
    payload = (await response.json()) as typeof payload;
  } catch (error) {
    const statusMessage = error instanceof Error ? error.message : "Network error";
    await logUsage({ endpoint, cost: 0, cached: false, statusMessage });
    return { ok: false, cached: false, cost: 0, statusMessage, data: [] };
  }

  const task = payload?.tasks?.[0];
  const statusCode = task?.status_code ?? payload?.status_code;
  const statusMessage = task?.status_message ?? payload?.status_message;
  const cost = Number(payload?.cost ?? task?.cost ?? 0);
  const ok = statusCode === 20000 && (payload?.status_code ?? 20000) === 20000;

  await logUsage({ endpoint, cost, cached: false, statusCode, statusMessage });

  if (ok) {
    const expires = new Date(Date.now() + ttlHours * 3600 * 1000).toISOString();
    try {
      await db.from("api_cache").upsert(
        {
          cache_key: cacheKey,
          endpoint,
          params_hash: paramsHash,
          response: payload as never,
          cost,
          created_at: new Date().toISOString(),
          expires_at: expires,
        },
        { onConflict: "cache_key" },
      );
    } catch (error) {
      console.error("api_cache write failed", error);
    }
  }

  return {
    ok,
    cached: false,
    cost,
    statusCode,
    statusMessage,
    data: (task?.result ?? []) as T[],
    raw: payload,
  };
}

export async function usageSummary() {
  const db = await admin();
  const monthStart = new Date();
  monthStart.setUTCDate(1);
  monthStart.setUTCHours(0, 0, 0, 0);

  const { data, error } = await db
    .from("api_usage")
    .select("cost, cached")
    .gte("created_at", monthStart.toISOString());

  if (error) return { queries: 0, cachedQueries: 0, spend: 0 };

  const rows = (data ?? []) as { cost: number | string; cached: boolean }[];
  return {
    queries: rows.length,
    cachedQueries: rows.filter((r) => r.cached).length,
    spend: rows.reduce((sum, r) => sum + Number(r.cost ?? 0), 0),
  };
}
