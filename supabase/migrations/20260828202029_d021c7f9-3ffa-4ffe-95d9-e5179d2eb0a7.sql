CREATE TABLE public.api_usage (
  id uuid primary key default gen_random_uuid(),
  endpoint text not null,
  cost numeric(12,6) not null default 0,
  cached boolean not null default false,
  status_code integer,
  status_message text,
  created_at timestamptz not null default now()
);
GRANT ALL ON public.api_usage TO service_role;
ALTER TABLE public.api_usage ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.api_cache (
  cache_key text primary key,
  endpoint text not null,
  params_hash text not null,
  response jsonb not null,
  cost numeric(12,6) not null default 0,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null
);
CREATE INDEX api_cache_expires_idx ON public.api_cache (expires_at);
GRANT ALL ON public.api_cache TO service_role;
ALTER TABLE public.api_cache ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.projects (
  id uuid primary key default gen_random_uuid(),
  domain text not null unique,
  name text,
  location_code integer not null default 2840,
  language_code text not null default 'en',
  created_at timestamptz not null default now()
);
GRANT ALL ON public.projects TO service_role;
ALTER TABLE public.projects ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.keywords (
  id uuid primary key default gen_random_uuid(),
  project_id uuid references public.projects(id) on delete cascade,
  keyword text not null,
  location_code integer not null default 2840,
  language_code text not null default 'en',
  search_volume integer,
  keyword_difficulty integer,
  cpc numeric(10,2),
  competition numeric(6,4),
  search_intent text,
  data jsonb,
  created_at timestamptz not null default now()
);
CREATE INDEX keywords_project_idx ON public.keywords (project_id);
GRANT ALL ON public.keywords TO service_role;
ALTER TABLE public.keywords ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.rank_history (
  id uuid primary key default gen_random_uuid(),
  project_id uuid references public.projects(id) on delete cascade,
  keyword text not null,
  domain text not null,
  location_code integer not null default 2840,
  language_code text not null default 'en',
  position integer,
  url text,
  serp_features jsonb,
  checked_at timestamptz not null default now()
);
CREATE INDEX rank_history_keyword_idx ON public.rank_history (domain, keyword, checked_at DESC);
GRANT ALL ON public.rank_history TO service_role;
ALTER TABLE public.rank_history ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.backlinks_snapshots (
  id uuid primary key default gen_random_uuid(),
  target text not null,
  summary jsonb,
  referring_domains integer,
  backlinks integer,
  rank integer,
  spam_score integer,
  captured_at timestamptz not null default now()
);
CREATE INDEX backlinks_snapshots_target_idx ON public.backlinks_snapshots (target, captured_at DESC);
GRANT ALL ON public.backlinks_snapshots TO service_role;
ALTER TABLE public.backlinks_snapshots ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.audit_runs (
  id uuid primary key default gen_random_uuid(),
  target text not null,
  task_id text,
  status text not null default 'pending',
  crawl_progress text,
  summary jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
CREATE INDEX audit_runs_target_idx ON public.audit_runs (target, created_at DESC);
GRANT ALL ON public.audit_runs TO service_role;
ALTER TABLE public.audit_runs ENABLE ROW LEVEL SECURITY;