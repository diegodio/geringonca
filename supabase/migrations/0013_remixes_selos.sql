-- Remixes desta fase e selos das fases da comunidade.

-- ---------- remixes ----------
-- Um remix guarda a fase de origem em data.basedOn.code. O índice deixa listar
-- os remixes publicados de uma fase.
create index if not exists levels_remixes on public.levels ((data -> 'basedOn' ->> 'code')) where is_public;

-- Novo tipo de aviso: alguém publicou um remix de uma fase sua.
alter table public.notifications drop constraint if exists notifications_kind_check;
alter table public.notifications add constraint notifications_kind_check check (kind in ('joinha', 'tempo', 'moderacao', 'remix'));

-- Quando um remix é publicado, avisa quem criou a fase de origem (uma vez por
-- remix; não avisa quem remixou a própria fase).
create or replace function public.avisar_remix()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  origem text := new.data -> 'basedOn' ->> 'code';
  f record;
  quem record;
begin
  if origem is null or not new.is_public or (tg_op = 'UPDATE' and old.is_public) then
    return new;
  end if;
  select l.id, l.owner, l.name, l.code into f from public.levels l where l.code = origem;
  if f.owner is null or f.owner = new.owner then
    return new;
  end if;
  if exists (select 1 from public.notifications n where n.user_id = f.owner and n.kind = 'remix' and n.data ->> 'remix' = new.code) then
    return new;
  end if;
  select p.nickname, p.tag into quem from public.profiles p where p.id = new.owner;
  insert into public.notifications (user_id, kind, data)
  values (f.owner, 'remix', jsonb_build_object(
    'level', f.id, 'name', f.name, 'code', f.code,
    'remix', new.code, 'remix_name', new.name,
    'by', coalesce(quem.nickname, '?') || '#' || quem.tag, 'tag', quem.tag));
  return new;
end;
$$;
revoke execute on function public.avisar_remix() from public, anon, authenticated;
drop trigger if exists remix_avisa on public.levels;
create trigger remix_avisa after insert or update of is_public on public.levels
  for each row execute function public.avisar_remix();

-- ---------- selos ----------
-- Quem venceu uma fase da comunidade (tem solução nela) marca selos prontos,
-- sem texto livre. Cada pessoa marca cada selo uma vez; quem criou a fase não
-- marca a própria. A contagem fica em levels.seals ({"criativa": 3, ...}).
alter table public.levels add column if not exists seals jsonb not null default '{}'::jsonb;
revoke select on public.levels from anon, authenticated;
grant select (id, code, name, data, verified, is_public, likes, seals, owner, hidden, created_at, updated_at, published_at)
  on public.levels to anon, authenticated;

create table if not exists public.level_seals (
  level_id uuid not null references public.levels (id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  seal text not null check (seal in ('criativa', 'dificil', 'engracada', 'caprichada')),
  created_at timestamptz not null default now(),
  primary key (level_id, user_id, seal)
);
create index if not exists level_seals_user on public.level_seals (user_id);
alter table public.level_seals enable row level security;

revoke all on public.level_seals from anon, authenticated;
grant select, delete on public.level_seals to authenticated;
grant insert (level_id, user_id, seal) on public.level_seals to authenticated;

create policy "selos: ver os próprios" on public.level_seals
  for select to authenticated using (user_id = auth.uid());
create policy "selos: marcar fase vencida" on public.level_seals
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and exists (select 1 from public.levels l where l.id = level_id and l.is_public and l.owner <> auth.uid())
    and exists (select 1 from public.solutions s where s.level_id = level_seals.level_id and s.user_id = auth.uid())
  );
create policy "selos: tirar os próprios" on public.level_seals
  for delete to authenticated using (user_id = auth.uid());

create or replace function public.contar_selos()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  r record := case when tg_op = 'INSERT' then new else old end;
  d integer := case when tg_op = 'INSERT' then 1 else -1 end;
begin
  update public.levels l
    set seals = jsonb_set(l.seals, array[r.seal], to_jsonb(greatest(coalesce((l.seals ->> r.seal)::integer, 0) + d, 0)))
    where l.id = r.level_id;
  return r;
end;
$$;
revoke execute on function public.contar_selos() from public, anon, authenticated;
drop trigger if exists selo_contado on public.level_seals;
create trigger selo_contado after insert or delete on public.level_seals
  for each row execute function public.contar_selos();
