-- Moderação pela conta admin (tabela admins), a partir das denúncias:
-- ocultar uma fase da comunidade (ou mostrar de novo) e trocar um apelido.
-- Quem foi moderado recebe um aviso na conta. E duas leituras novas para as
-- métricas: onde os jogadores mais desistem e o desafio do dia.

create or replace function public.sou_admin()
returns boolean
language sql
stable
security definer set search_path = ''
as $$
  select exists (select 1 from public.admins a where a.user_id = auth.uid());
$$;
revoke execute on function public.sou_admin() from public, anon;
grant execute on function public.sou_admin() to authenticated;

-- ---------- fases ocultadas ----------
alter table public.levels add column if not exists hidden boolean not null default false;

-- a fase ocultada não volta para a comunidade pelas mãos do dono
create or replace function public.travar_fase_oculta()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.hidden and new.is_public then
    raise exception 'Esta fase foi ocultada pela moderação e não pode ser publicada.' using errcode = '42501';
  end if;
  return new;
end;
$$;
drop trigger if exists travar_fase_oculta on public.levels;
create trigger travar_fase_oculta before insert or update on public.levels
  for each row execute function public.travar_fase_oculta();

-- quem administra vê também as fases ocultadas (para revisar as denúncias)
drop policy if exists "fases: quem administra vê todas" on public.levels;
create policy "fases: quem administra vê todas" on public.levels
  for select to authenticated using ((select public.sou_admin()));

-- ---------- avisos de moderação ----------
alter table public.notifications drop constraint if exists notifications_kind_check;
alter table public.notifications add constraint notifications_kind_check check (kind in ('joinha', 'tempo', 'moderacao'));

-- Oculta (ou mostra de novo) uma fase. Ocultar tira da comunidade, avisa o dono
-- e dá as denúncias da fase por resolvidas. Mostrar de novo só libera: o dono
-- publica outra vez se quiser.
create or replace function public.moderar_fase(fase uuid, ocultar boolean)
returns void
language plpgsql
security definer set search_path = ''
as $$
declare
  f record;
begin
  if not public.sou_admin() then
    raise exception 'sem permissão' using errcode = '42501';
  end if;
  update public.levels l set hidden = ocultar, is_public = case when ocultar then false else l.is_public end
    where l.id = fase returning l.owner, l.name, l.code into f;
  if not found then
    raise exception 'fase não encontrada';
  end if;
  insert into public.notifications (user_id, kind, data)
  values (f.owner, 'moderacao', jsonb_build_object('acao', case when ocultar then 'fase_oculta' else 'fase_liberada' end, 'name', f.name, 'code', f.code));
  if ocultar then
    update public.reports set status = 'resolvida' where target = 'fase' and target_id = fase and status <> 'resolvida';
  end if;
end;
$$;
revoke execute on function public.moderar_fase(uuid, boolean) from public, anon;
grant execute on function public.moderar_fase(uuid, boolean) to authenticated;

-- Troca o apelido de alguém (o código continua o mesmo), avisa a pessoa e dá
-- as denúncias do perfil por resolvidas.
create or replace function public.moderar_apelido(perfil uuid, novo text)
returns void
language plpgsql
security definer set search_path = ''
as $$
declare
  antes text;
begin
  if not public.sou_admin() then
    raise exception 'sem permissão' using errcode = '42501';
  end if;
  novo := btrim(novo);
  select p.nickname into antes from public.profiles p where p.id = perfil;
  if not found then
    raise exception 'perfil não encontrado';
  end if;
  update public.profiles set nickname = novo where id = perfil;
  insert into public.notifications (user_id, kind, data)
  values (perfil, 'moderacao', jsonb_build_object('acao', 'apelido', 'antes', antes, 'novo', novo));
  update public.reports set status = 'resolvida' where target = 'perfil' and target_id = perfil and status <> 'resolvida';
end;
$$;
revoke execute on function public.moderar_apelido(uuid, text) from public, anon;
grant execute on function public.moderar_apelido(uuid, text) to authenticated;

-- ---------- métricas: onde desistem e o desafio do dia ----------
-- Desistência nas fases do jogo: aparelhos que rodaram a fase no período e não
-- a venceram no período. As fases com mais desistências primeiro.
create or replace function public.metricas_desistencia(dias integer default 14)
returns jsonb
language plpgsql
stable
security definer set search_path = ''
as $$
declare
  desde timestamptz := now() - make_interval(days => greatest(1, least(dias, 90)));
begin
  if not public.sou_admin() then
    raise exception 'sem permissão' using errcode = '42501';
  end if;
  return (
    select coalesce(jsonb_agg(jsonb_build_object('fase', level, 'rodaram', ro, 'desistiram', de, 'tentativas', tent) order by de desc, ro desc), '[]'::jsonb)
    from (
      select level, count(*) as ro, count(*) filter (where not venceu) as de,
             round(avg(tent) filter (where not venceu), 1) as tent
      from (
        select level, device,
               bool_or(name = 'vitoria') as venceu,
               count(*) filter (where name = 'rodar') as tent
        from public.events
        where created_at >= desde and level ~ '^l[0-9]+$' and name in ('rodar', 'vitoria')
        group by level, device
        having count(*) filter (where name = 'rodar') > 0
      ) por_aparelho
      group by level
      having count(*) filter (where not venceu) > 0
      order by 3 desc, 2 desc
      limit 20
    ) x
  );
end;
$$;
revoke execute on function public.metricas_desistencia(integer) from public, anon;
grant execute on function public.metricas_desistencia(integer) to authenticated;

-- Desafio do dia, por dia: aparelhos que abriram, que venceram e contas no ranking.
create or replace function public.metricas_desafio(dias integer default 14)
returns jsonb
language plpgsql
stable
security definer set search_path = ''
as $$
declare
  desde timestamptz := now() - make_interval(days => greatest(1, least(dias, 90)));
begin
  if not public.sou_admin() then
    raise exception 'sem permissão' using errcode = '42501';
  end if;
  return (
    select coalesce(jsonb_agg(jsonb_build_object('dia', d.dia, 'fase', d.fase, 'abriram', d.ab, 'venceram', coalesce(v.ve, 0), 'ranking', coalesce(r.n, 0)) order by d.dia desc), '[]'::jsonb)
    from (
      select to_char((created_at at time zone 'America/Sao_Paulo')::date, 'YYYY-MM-DD') as dia,
             max(level) as fase, count(distinct device) as ab
      from public.events where created_at >= desde and name = 'desafio_do_dia' group by 1
    ) d
    left join (
      select substr(level, 2) as dia, count(distinct device) as ve
      from public.events where created_at >= desde and name = 'vitoria' and level ~ '^d[0-9]{4}-[0-9]{2}-[0-9]{2}$' group by 1
    ) v on v.dia = d.dia
    left join (
      select substr(split_part(key, ':', 1), 2) as dia, count(*) as n
      from public.rankings where key like 'd%' group by 1
    ) r on r.dia = d.dia
  );
end;
$$;
revoke execute on function public.metricas_desafio(integer) from public, anon;
grant execute on function public.metricas_desafio(integer) to authenticated;
