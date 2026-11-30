-- Métricas de uso e registro de erros. Anônimos: o aparelho tem um código
-- aleatório (não ligado à conta, nem a nome ou e-mail). Qualquer um pode
-- mandar; ninguém lê pela API: só no painel do Supabase.

create table if not exists public.events (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  device text not null check (char_length(device) <= 40),
  name text not null check (char_length(name) <= 40),
  level text check (char_length(level) <= 40),
  props jsonb not null default '{}'::jsonb check (pg_column_size(props) < 2000),
  version text not null default '' check (char_length(version) <= 20),
  platform text not null default '' check (char_length(platform) <= 20)
);
create index if not exists events_nome_data on public.events (name, created_at);
alter table public.events enable row level security;
create policy "eventos: qualquer um manda" on public.events
  for insert to anon, authenticated with check (true);

create table if not exists public.errors (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  device text not null check (char_length(device) <= 40),
  message text not null check (char_length(message) <= 2000),
  stack text not null default '' check (char_length(stack) <= 8000),
  context text not null default '' check (char_length(context) <= 200),
  version text not null default '' check (char_length(version) <= 20),
  platform text not null default '' check (char_length(platform) <= 20)
);
create index if not exists errors_data on public.errors (created_at);
alter table public.errors enable row level security;
create policy "erros: qualquer um manda" on public.errors
  for insert to anon, authenticated with check (true);
