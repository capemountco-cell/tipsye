-- Already applied to the Supabase project "Atom" as migration "tipsy_schema".
-- Kept under ios/ on purpose: the repository's top-level supabase/ folder belongs to the Lovable web project.
-- Every object is prefixed tipsy_ because Atom is shared by several apps. Money is stored in integer cents.

create table public.tipsy_workplaces (
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  id uuid not null,
  name text not null check (char_length(name) between 1 and 120),
  role text not null default '' check (char_length(role) <= 120),
  hourly_wage_cents integer not null default 0 check (hourly_wage_cents between 0 and 100000000),
  updated_at timestamptz not null,
  deleted_at timestamptz,
  synced_at timestamptz not null default clock_timestamp(),
  primary key (user_id, id)
);

create table public.tipsy_shifts (
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  id uuid not null,
  started_at timestamptz not null,
  minutes integer not null check (minutes between 0 and 10080),
  cash_cents integer not null default 0 check (cash_cents >= 0),
  card_cents integer not null default 0 check (card_cents >= 0),
  tip_out_cents integer not null default 0 check (tip_out_cents >= 0),
  cash_declared_cents integer check (cash_declared_cents >= 0),
  workplace_id uuid,
  notes text not null default '' check (char_length(notes) <= 4000),
  updated_at timestamptz not null,
  deleted_at timestamptz,
  synced_at timestamptz not null default clock_timestamp(),
  primary key (user_id, id)
);

create table public.tipsy_paychecks (
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  id uuid not null,
  workplace_id uuid,
  frequency text not null check (frequency in ('weekly','biweekly','semimonthly','monthly','custom')),
  period_start timestamptz not null,
  period_end timestamptz not null,
  card_cents integer not null default 0,
  cash_reported_cents integer not null default 0,
  tip_out_cents integer not null default 0,
  adjustment_cents integer not null default 0,
  include_cash boolean not null default true,
  include_tip_outs boolean not null default true,
  actual_cents integer not null default 0,
  notes text not null default '' check (char_length(notes) <= 4000),
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  synced_at timestamptz not null default clock_timestamp(),
  primary key (user_id, id)
);

create table public.tipsy_preferences (
  user_id uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  data jsonb not null,
  updated_at timestamptz not null,
  synced_at timestamptz not null default clock_timestamp()
);

-- Last write wins on the client's edit time; synced_at is the server-side pull cursor.
create function public.tipsy_before_write() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'UPDATE' and new.updated_at < old.updated_at then
    return null;
  end if;
  new.synced_at := clock_timestamp();
  return new;
end $$;
revoke execute on function public.tipsy_before_write() from public, anon, authenticated;

create index tipsy_workplaces_sync on public.tipsy_workplaces (user_id, synced_at);
create index tipsy_shifts_sync on public.tipsy_shifts (user_id, synced_at);
create index tipsy_paychecks_sync on public.tipsy_paychecks (user_id, synced_at);

do $$
declare t text;
begin
  foreach t in array array['tipsy_workplaces','tipsy_shifts','tipsy_paychecks','tipsy_preferences'] loop
    execute format('create trigger %I before insert or update on public.%I for each row execute function public.tipsy_before_write()', t || '_write', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
    execute format('create policy "own rows" on public.%I for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()))', t);
  end loop;
end $$;
