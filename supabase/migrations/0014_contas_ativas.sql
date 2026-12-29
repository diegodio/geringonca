-- Quem jogou com a conta em cada dia, para quem administra o jogo.
-- As estatísticas anônimas (events) continuam sem ligação com as contas: isto
-- vem só do que a própria conta faz (abrir o jogo com a conta, entrar,
-- sincronizar o progresso, mandar soluções e resultados de ranking).

-- Dias em que cada conta abriu o jogo (um registro por conta e por dia).
create table if not exists public.account_days (
  user_id uuid not null references auth.users (id) on delete cascade,
  day date not null,
  primary key (user_id, day)
);
create index if not exists account_days_dia on public.account_days (day);
alter table public.account_days enable row level security;
revoke all on public.account_days from anon, authenticated;

-- O jogo chama ao abrir (ou ao entrar) com a conta: marca o dia de hoje em Brasília.
create or replace function public.marcar_dia()
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.account_days (user_id, day)
  select auth.uid(), (now() at time zone 'America/Sao_Paulo')::date
  where auth.uid() is not null
  on conflict do nothing;
$$;
revoke execute on function public.marcar_dia() from public, anon;
grant execute on function public.marcar_dia() to authenticated;

-- Contas ativas entre dois dias (Brasília). Junta o registro do dia com o que
-- já existia antes dele (entrada, conta criada, progresso, soluções, ranking),
-- para os dias anteriores também aparecerem, mesmo que incompletos.
create or replace function public.atividade_contas(d0 date, d1 date)
returns table (user_id uuid, dia date)
language sql
stable
security definer
set search_path = ''
as $$
  select distinct a.user_id, a.dia from (
    select d.user_id, d.day as dia from public.account_days d
    union all select u.id, (u.last_sign_in_at at time zone 'America/Sao_Paulo')::date from auth.users u where u.last_sign_in_at is not null
    union all select u.id, (u.created_at at time zone 'America/Sao_Paulo')::date from auth.users u
    union all select p.user_id, (p.updated_at at time zone 'America/Sao_Paulo')::date from public.progress p
    union all select s.user_id, (s.updated_at at time zone 'America/Sao_Paulo')::date from public.solutions s
    union all select r.user_id, (r.updated_at at time zone 'America/Sao_Paulo')::date from public.rankings r
  ) a
  where a.dia between d0 and d1;
$$;
revoke execute on function public.atividade_contas(date, date) from public, anon, authenticated;

-- Quantas contas jogaram em cada dia do período (só quem administra).
create or replace function public.contas_por_dia(dias integer default 14)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  hoje date := (now() at time zone 'America/Sao_Paulo')::date;
begin
  if not exists (select 1 from public.admins a where a.user_id = auth.uid()) then
    raise exception 'sem permissão' using errcode = '42501';
  end if;
  return (
    select coalesce(jsonb_agg(jsonb_build_object('dia', to_char(dia, 'YYYY-MM-DD'), 'contas', n) order by dia desc), '[]'::jsonb)
    from (
      select dia, count(*) as n
      from public.atividade_contas(hoje - greatest(1, least(dias, 90)) + 1, hoje)
      group by dia
    ) x
  );
end;
$$;
revoke execute on function public.contas_por_dia(integer) from public, anon;
grant execute on function public.contas_por_dia(integer) to authenticated;

-- Quem jogou com a conta num dia: apelido, código, e-mail, nome da conta,
-- quando a conta foi criada, o último acesso e quantas fases do jogo venceu.
create or replace function public.jogadores_do_dia(dia date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not exists (select 1 from public.admins a where a.user_id = auth.uid()) then
    raise exception 'sem permissão' using errcode = '42501';
  end if;
  return (
    select coalesce(jsonb_agg(jsonb_build_object(
      'apelido', coalesce(p.nickname, ''),
      'codigo', coalesce(p.tag, ''),
      'email', coalesce(u.email, ''),
      'nome', coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', ''),
      'entrada', coalesce(u.raw_app_meta_data ->> 'provider', ''),
      'criada', u.created_at,
      'ultimo_acesso', u.last_sign_in_at,
      'vencidas', (select count(*) from jsonb_array_elements_text(coalesce(pr.data -> 'done', '[]'::jsonb)) e where e ~ '^l[0-9]+$')
    ) order by lower(coalesce(nullif(p.nickname, ''), u.email))), '[]'::jsonb)
    from (select distinct user_id from public.atividade_contas(dia, dia)) a
    join auth.users u on u.id = a.user_id
    left join public.profiles p on p.id = a.user_id
    left join public.progress pr on pr.user_id = a.user_id
  );
end;
$$;
revoke execute on function public.jogadores_do_dia(date) from public, anon;
grant execute on function public.jogadores_do_dia(date) to authenticated;
