-- Apelidos, perfis públicos e soluções das fases da comunidade.
--
-- * Cada pessoa escolhe um apelido (até 15 letras) na primeira vez que entra.
--   Apelidos podem se repetir: quem identifica a pessoa é o código (#bs76bd),
--   sorteado sozinho e único.
-- * O perfil público mostra só apelido e código. O nome da conta Google
--   (display_name) continua visível só para a própria pessoa.
-- * Fases publicadas e o perfil de quem criou ficam abertos a qualquer um,
--   mesmo sem conta. O autor sai do perfil (apelido#código), não mais do nome.
-- * Soluções: quem vence uma fase da comunidade manda a engenhoca; fica a
--   melhor de cada pessoa, e qualquer um pode assistir.

-- ---------- código do perfil ----------
create or replace function public.novo_codigo()
returns text
language plpgsql
volatile
set search_path = ''
as $$
declare
  letras constant text := 'abcdefghijkmnpqrstuvwxyz23456789'; -- sem l, o, 0, 1 (confundem)
  c text;
begin
  loop
    c := '';
    for i in 1..6 loop
      c := c || substr(letras, 1 + floor(random() * length(letras))::int, 1);
    end loop;
    exit when not exists (select 1 from public.profiles p where p.tag = c);
  end loop;
  return c;
end;
$$;
revoke execute on function public.novo_codigo() from public, anon, authenticated;

alter table public.profiles add column if not exists nickname text
  check (nickname is null or (char_length(nickname) between 1 and 15 and nickname = btrim(nickname)));
alter table public.profiles add column if not exists tag text;
update public.profiles set tag = public.novo_codigo() where tag is null;
alter table public.profiles alter column tag set default public.novo_codigo();
alter table public.profiles alter column tag set not null;
create unique index if not exists profiles_tag on public.profiles (tag);

-- qualquer um vê apelido e código; o nome da conta, só a própria pessoa (nem por coluna)
revoke all on public.profiles from anon, authenticated;
grant select (id, nickname, tag) on public.profiles to anon, authenticated;
grant update (nickname) on public.profiles to authenticated;
create policy "perfil: apelido e código são públicos" on public.profiles
  for select to anon, authenticated using (true);

-- ---------- fases: abertas a todos, autor pelo perfil ----------
alter table public.levels add constraint levels_owner_perfil foreign key (owner) references public.profiles (id) on delete cascade;
alter policy "fases: ler as próprias e as públicas" on public.levels to anon, authenticated using (owner = auth.uid() or is_public);
create index if not exists levels_owner_publicas on public.levels (owner) where is_public;

-- o nome da conta não vai mais junto da fase
update public.levels set author_name = '' where author_name <> '';
revoke insert, update on public.levels from anon, authenticated;
grant insert (owner, name, data, verified, is_public, published_at) on public.levels to authenticated;
grant update (name, data, verified, is_public, published_at) on public.levels to authenticated;

-- ---------- soluções ----------
create table if not exists public.solutions (
  level_id uuid not null references public.levels (id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  t real not null check (t > 0 and t < 600),
  n integer not null check (n between 1 and 200),
  c integer not null check (c >= 0),
  data jsonb not null check (pg_column_size(data) < 100000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (level_id, user_id)
);
create index if not exists solutions_melhores on public.solutions (level_id, t, c, n);
create index if not exists solutions_user on public.solutions (user_id);
alter table public.solutions enable row level security;

revoke all on public.solutions from anon, authenticated;
grant select on public.solutions to anon, authenticated;
grant insert (level_id, user_id, t, n, c, data) on public.solutions to authenticated;
grant update (t, n, c, data, updated_at) on public.solutions to authenticated;

create policy "soluções: ver as de fases públicas" on public.solutions
  for select to anon, authenticated
  using (user_id = auth.uid() or exists (select 1 from public.levels l where l.id = level_id and l.is_public));
create policy "soluções: mandar a própria em fase pública" on public.solutions
  for insert to authenticated
  with check (user_id = auth.uid() and exists (select 1 from public.levels l where l.id = level_id and l.is_public));
create policy "soluções: melhorar a própria" on public.solutions
  for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Manda uma solução; fica só se for melhor que a anterior da pessoa (tempo,
-- depois custo, depois peças). Verdadeiro quando ficou.
create or replace function public.enviar_solucao(fase uuid, tempo real, pecas integer, custo integer, dados jsonb)
returns boolean
language sql
security invoker
set search_path = ''
as $$
  with r as (
    insert into public.solutions as s (level_id, t, n, c, data)
    values (fase, tempo, pecas, custo, dados)
    on conflict (level_id, user_id) do update
      set t = excluded.t, n = excluded.n, c = excluded.c, data = excluded.data, updated_at = now()
      where (excluded.t, excluded.c, excluded.n) < (s.t, s.c, s.n)
    returning 1
  )
  select exists (select 1 from r);
$$;
revoke execute on function public.enviar_solucao(uuid, real, integer, integer, jsonb) from public, anon;
grant execute on function public.enviar_solucao(uuid, real, integer, integer, jsonb) to authenticated;
