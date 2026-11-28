-- Quem entra com o Google não preenche o nome: ele vem da conta Google
-- (full_name ou name). O perfil usa o primeiro que existir.
create or replace function public.criar_perfil()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, left(coalesce(
    nullif(new.raw_user_meta_data ->> 'display_name', ''),
    nullif(new.raw_user_meta_data ->> 'full_name', ''),
    nullif(new.raw_user_meta_data ->> 'name', ''),
    ''), 40))
  on conflict (id) do nothing;
  return new;
end;
$$;

-- só o gatilho chama a função (ninguém de fora, pela API)
revoke execute on function public.criar_perfil() from public, anon, authenticated;
