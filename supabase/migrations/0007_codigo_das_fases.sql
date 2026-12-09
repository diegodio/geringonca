-- Código de cada fase, no mesmo formato do código dos perfis (6 letras e
-- números, sem l, o, 0 e 1). Aparece na página da fase e no perfil de quem
-- criou, e abre a fase por link (#f=código).

create or replace function public.novo_codigo_fase()
returns text
language plpgsql
volatile
security definer -- confere o código contra todas as fases, inclusive as privadas de outros
set search_path = ''
as $$
declare
  letras constant text := 'abcdefghijkmnpqrstuvwxyz23456789';
  c text;
begin
  loop
    c := '';
    for i in 1..6 loop
      c := c || substr(letras, 1 + floor(random() * length(letras))::int, 1);
    end loop;
    exit when not exists (select 1 from public.levels l where l.code = c);
  end loop;
  return c;
end;
$$;
-- quem cria a fase roda a função pelo valor padrão da coluna
revoke execute on function public.novo_codigo_fase() from public, anon;
grant execute on function public.novo_codigo_fase() to authenticated;

alter table public.levels add column if not exists code text;
update public.levels set code = public.novo_codigo_fase() where code is null;
alter table public.levels alter column code set default public.novo_codigo_fase();
alter table public.levels alter column code set not null;
create unique index if not exists levels_code on public.levels (code);
