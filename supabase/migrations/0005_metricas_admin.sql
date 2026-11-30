-- Resumo das métricas para quem administra o jogo (tabela admins). As tabelas
-- events e errors continuam sem leitura pela API; só esta função lê, e ela
-- recusa quem não é admin.

create table if not exists public.admins (
  user_id uuid primary key references auth.users (id) on delete cascade
);
alter table public.admins enable row level security;
create policy "admins: ver se é" on public.admins
  for select to authenticated using (user_id = auth.uid());

-- a conta do dono do jogo (a primeira conta criada, pelo Google)
insert into public.admins (user_id) values ('fba4a5e3-a005-4c6a-8640-af98d3d6ee66') on conflict do nothing;

create or replace function public.metricas(dias integer default 14)
returns jsonb
language plpgsql
stable
security definer set search_path = ''
as $$
declare
  desde timestamptz := now() - make_interval(days => greatest(1, least(dias, 90)));
begin
  if not exists (select 1 from public.admins a where a.user_id = auth.uid()) then
    raise exception 'sem permissão' using errcode = '42501';
  end if;
  return jsonb_build_object(
    'aparelhos', (select count(distinct device) from public.events where created_at >= desde),
    'aberturas', (select count(*) from public.events where name = 'abrir' and created_at >= desde),
    'vitorias', (select count(*) from public.events where name = 'vitoria' and created_at >= desde),
    'contas', (select count(*) from auth.users),
    'publicadas', (select count(*) from public.levels where is_public),
    'joinhas', (select count(*) from public.level_likes),
    'por_dia', (
      select coalesce(jsonb_agg(jsonb_build_object('dia', dia, 'aparelhos', ap, 'aberturas', ab, 'vitorias', vi) order by dia), '[]'::jsonb)
      from (
        select to_char((created_at at time zone 'America/Sao_Paulo')::date, 'YYYY-MM-DD') as dia,
               count(distinct device) as ap,
               count(*) filter (where name = 'abrir') as ab,
               count(*) filter (where name = 'vitoria') as vi
        from public.events where created_at >= desde group by 1
      ) x),
    'fases', (
      select coalesce(jsonb_agg(jsonb_build_object('fase', level, 'rodaram', ro, 'venceram', ve, 'tentativas', tent, 'tempo', tempo)), '[]'::jsonb)
      from (
        select level,
               count(distinct device) filter (where name = 'rodar') as ro,
               count(distinct device) filter (where name = 'vitoria') as ve,
               round(avg((props ->> 'tent')::numeric) filter (where name = 'vitoria'), 1) as tent,
               round(avg((props ->> 't')::numeric) filter (where name = 'vitoria'), 2) as tempo
        from public.events where created_at >= desde and level is not null and name in ('rodar', 'vitoria') group by level
      ) x),
    'tutorial', (
      select coalesce(jsonb_agg(jsonb_build_object('passo', passo, 'aparelhos', ap) order by passo), '[]'::jsonb)
      from (
        select (props ->> 'passo')::int as passo, count(distinct device) as ap
        from public.events where created_at >= desde and name = 'tutorial' and props ? 'passo' group by 1
      ) x),
    'tutorial_fim', (select count(distinct device) from public.events where created_at >= desde and name = 'tutorial_fim'),
    'tutorial_pulado', (select count(distinct device) from public.events where created_at >= desde and name = 'tutorial_pulado'),
    'eventos', (
      select coalesce(jsonb_object_agg(name, n), '{}'::jsonb)
      from (select name, count(*) as n from public.events where created_at >= desde group by name) x),
    'erros', (
      select coalesce(jsonb_agg(jsonb_build_object('msg', msg, 'vezes', n, 'aparelhos', ap, 'ultimo', ult, 'versao', v) order by ult desc), '[]'::jsonb)
      from (
        select left(message, 300) as msg, count(*) as n, count(distinct device) as ap, max(created_at) as ult, max(version) as v
        from public.errors where created_at >= desde group by 1 order by max(created_at) desc limit 30
      ) x)
  );
end;
$$;
revoke execute on function public.metricas(integer) from public, anon;
grant execute on function public.metricas(integer) to authenticated;
