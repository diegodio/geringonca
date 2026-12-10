-- Ranking das fases prontas e do desafio do dia, avisos na conta (joinhas e
-- tempo batido) e denúncias de conteúdo impróprio.

-- ---------- ranking ----------
-- Uma linha por pessoa e por chave: "l12" (fase pronta) ou
-- "d2026-12-10:l42" (desafio do dia, com a fase do dia). Fica a melhor de
-- cada pessoa (tempo, depois custo, depois peças), como nas soluções.
create table if not exists public.rankings (
  key text not null check (key ~ '^(l[0-9]{1,4}|d[0-9]{4}-[0-9]{2}-[0-9]{2}:l[0-9]{1,4})$'),
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  t real not null check (t > 0 and t < 600),
  n integer not null check (n between 1 and 200),
  c integer not null check (c >= 0),
  data jsonb not null check (pg_column_size(data) < 100000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (key, user_id)
);
create index if not exists rankings_melhores on public.rankings (key, t, c, n);
create index if not exists rankings_user on public.rankings (user_id);
alter table public.rankings enable row level security;

revoke all on public.rankings from anon, authenticated;
grant select on public.rankings to anon, authenticated;
grant insert (key, user_id, t, n, c, data) on public.rankings to authenticated;
grant update (t, n, c, data, updated_at) on public.rankings to authenticated;

create policy "ranking: ver todos" on public.rankings
  for select to anon, authenticated using (true);
-- o desafio do dia só aceita resultado no próprio dia (horário de Brasília)
create policy "ranking: mandar o próprio" on public.rankings
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and (key like 'l%' or key like 'd' || to_char((now() at time zone 'America/Sao_Paulo')::date, 'YYYY-MM-DD') || ':%')
  );
create policy "ranking: melhorar o próprio" on public.rankings
  for update to authenticated
  using (user_id = auth.uid())
  with check (
    user_id = auth.uid()
    and (key like 'l%' or key like 'd' || to_char((now() at time zone 'America/Sao_Paulo')::date, 'YYYY-MM-DD') || ':%')
  );

-- Manda um resultado; fica só se for melhor que o anterior da pessoa.
-- Verdadeiro quando ficou.
create or replace function public.enviar_ranking(chave text, tempo real, pecas integer, custo integer, dados jsonb)
returns boolean
language sql
security invoker
set search_path = ''
as $$
  with r as (
    insert into public.rankings as s (key, t, n, c, data)
    values (chave, tempo, pecas, custo, dados)
    on conflict (key, user_id) do update
      set t = excluded.t, n = excluded.n, c = excluded.c, data = excluded.data, updated_at = now()
      where (excluded.t, excluded.c, excluded.n) < (s.t, s.c, s.n)
    returning 1
  )
  select exists (select 1 from r);
$$;
revoke execute on function public.enviar_ranking(text, real, integer, integer, jsonb) from public, anon;
grant execute on function public.enviar_ranking(text, real, integer, integer, jsonb) to authenticated;

-- ---------- avisos ----------
-- Preenchidos pelo banco: "joinha" (alguém deu joinha numa fase sua) e
-- "tempo" (alguém bateu o seu tempo numa fase). A pessoa só lê, marca como
-- lido e apaga os próprios.
create table if not exists public.notifications (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  kind text not null check (kind in ('joinha', 'tempo')),
  data jsonb not null default '{}'::jsonb,
  read boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists notifications_user on public.notifications (user_id, created_at desc);
alter table public.notifications enable row level security;

revoke all on public.notifications from anon, authenticated;
grant select, delete on public.notifications to authenticated;
grant update (read) on public.notifications to authenticated;
create policy "avisos: ver os próprios" on public.notifications
  for select to authenticated using (user_id = auth.uid());
create policy "avisos: marcar os próprios" on public.notifications
  for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "avisos: apagar os próprios" on public.notifications
  for delete to authenticated using (user_id = auth.uid());

-- joinha numa fase: avisa quem criou (não avisa o próprio joinha)
create or replace function public.avisar_joinha()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  f record;
begin
  select l.owner, l.name, l.code into f from public.levels l where l.id = new.level_id;
  if f.owner is not null and f.owner <> new.user_id then
    insert into public.notifications (user_id, kind, data)
    values (f.owner, 'joinha', jsonb_build_object('level', new.level_id, 'name', f.name, 'code', f.code));
  end if;
  return new;
end;
$$;
revoke execute on function public.avisar_joinha() from public, anon, authenticated;
drop trigger if exists joinha_avisa on public.level_likes;
create trigger joinha_avisa after insert on public.level_likes
  for each row execute function public.avisar_joinha();

-- Tempo batido: quem estava na frente (ou empatado) e agora ficou atrás
-- recebe um aviso. No máximo 50 por resultado.
create or replace function public.avisar_tempo_ranking()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  antes real := case when tg_op = 'UPDATE' then old.t else 'infinity'::real end;
  quem record;
begin
  if new.t >= antes then
    return new;
  end if;
  select p.nickname, p.tag into quem from public.profiles p where p.id = new.user_id;
  insert into public.notifications (user_id, kind, data)
  select r.user_id, 'tempo', jsonb_build_object('key', new.key, 'by', coalesce(quem.nickname, '?') || '#' || quem.tag, 'tag', quem.tag, 't', new.t, 'mine', r.t)
  from public.rankings r
  where r.key = new.key and r.user_id <> new.user_id and r.t > new.t and r.t <= antes
  order by r.t
  limit 50;
  return new;
end;
$$;
revoke execute on function public.avisar_tempo_ranking() from public, anon, authenticated;
drop trigger if exists ranking_avisa on public.rankings;
create trigger ranking_avisa after insert or update of t on public.rankings
  for each row execute function public.avisar_tempo_ranking();

create or replace function public.avisar_tempo_solucao()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  antes real := case when tg_op = 'UPDATE' then old.t else 'infinity'::real end;
  quem record;
  f record;
begin
  if new.t >= antes then
    return new;
  end if;
  select p.nickname, p.tag into quem from public.profiles p where p.id = new.user_id;
  select l.name, l.code into f from public.levels l where l.id = new.level_id;
  insert into public.notifications (user_id, kind, data)
  select s.user_id, 'tempo', jsonb_build_object('level', new.level_id, 'name', f.name, 'code', f.code,
           'by', coalesce(quem.nickname, '?') || '#' || quem.tag, 'tag', quem.tag, 't', new.t, 'mine', s.t)
  from public.solutions s
  where s.level_id = new.level_id and s.user_id <> new.user_id and s.t > new.t and s.t <= antes
  order by s.t
  limit 50;
  return new;
end;
$$;
revoke execute on function public.avisar_tempo_solucao() from public, anon, authenticated;
drop trigger if exists solucao_avisa on public.solutions;
create trigger solucao_avisa after insert or update of t on public.solutions
  for each row execute function public.avisar_tempo_solucao();

-- ---------- denúncias ----------
-- Quem entrou na conta denuncia uma fase da comunidade ou um perfil, dizendo
-- onde está o problema e o que é. Uma denúncia por pessoa e por alvo. Só quem
-- administra o jogo lê.
create table if not exists public.reports (
  id bigint generated always as identity primary key,
  reporter uuid default auth.uid() references public.profiles (id) on delete set null,
  target text not null check (target in ('fase', 'perfil')),
  target_id uuid not null,
  place text not null check (place in ('nome', 'montagem', 'apelido', 'outro')),
  reason text not null check (reason in ('ofensivo', 'sexual', 'violencia', 'spam', 'outro')),
  note text not null default '' check (char_length(note) <= 300),
  status text not null default 'nova' check (status in ('nova', 'vista', 'resolvida')),
  created_at timestamptz not null default now()
);
create unique index if not exists reports_uma_por_pessoa on public.reports (reporter, target, target_id);
alter table public.reports enable row level security;

revoke all on public.reports from anon, authenticated;
grant insert (reporter, target, target_id, place, reason, note) on public.reports to authenticated;
grant select on public.reports to authenticated;
grant update (status) on public.reports to authenticated;
create policy "denúncias: mandar" on public.reports
  for insert to authenticated with check (reporter = auth.uid());
create policy "denúncias: só quem administra lê" on public.reports
  for select to authenticated using (exists (select 1 from public.admins a where a.user_id = auth.uid()));
create policy "denúncias: só quem administra marca" on public.reports
  for update to authenticated
  using (exists (select 1 from public.admins a where a.user_id = auth.uid()))
  with check (exists (select 1 from public.admins a where a.user_id = auth.uid()));
