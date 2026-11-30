-- Fases da comunidade: a pessoa publica uma fase sua (verificada) e quem entrou
-- na conta pode jogar e dar joinha. Um joinha por pessoa por fase; a contagem
-- fica na própria fase e só o banco mexe nela.

alter table public.levels add column if not exists author_name text not null default '' check (char_length(author_name) <= 40);
alter table public.levels add column if not exists likes integer not null default 0;
alter table public.levels add column if not exists published_at timestamptz;
create index if not exists levels_publicas on public.levels (is_public, likes desc);

-- fases públicas: só para quem entrou na conta
alter policy "fases: ler as próprias e as públicas" on public.levels to authenticated using (owner = auth.uid() or is_public);

-- a contagem de joinhas não pode ser escrita por ninguém de fora
revoke insert, update on public.levels from anon, authenticated;
grant insert (owner, name, data, verified, is_public, author_name, published_at) on public.levels to authenticated;
grant update (name, data, verified, is_public, author_name, published_at) on public.levels to authenticated;

create table if not exists public.level_likes (
  level_id uuid not null references public.levels (id) on delete cascade,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (level_id, user_id)
);
create index if not exists level_likes_user on public.level_likes (user_id);
alter table public.level_likes enable row level security;

create policy "joinhas: ver os próprios" on public.level_likes
  for select to authenticated using (user_id = auth.uid());
create policy "joinhas: dar em fase pública" on public.level_likes
  for insert to authenticated with check (user_id = auth.uid() and exists (select 1 from public.levels l where l.id = level_id and l.is_public));
create policy "joinhas: tirar os próprios" on public.level_likes
  for delete to authenticated using (user_id = auth.uid());

create or replace function public.contar_joinhas()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    update public.levels set likes = likes + 1 where id = new.level_id;
    return new;
  end if;
  update public.levels set likes = greatest(likes - 1, 0) where id = old.level_id;
  return old;
end;
$$;
revoke execute on function public.contar_joinhas() from public, anon, authenticated;

create trigger joinha_contado after insert or delete on public.level_likes
  for each row execute function public.contar_joinhas();
