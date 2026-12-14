-- Segurança: o servidor confere as engenhocas enviadas e fecha o que ninguém usa.

-- 1) Soluções e rankings: a engenhoca precisa bater com os números enviados.
-- Não dá para rodar a física aqui, mas dá para recusar o que é impossível:
-- número de peças diferente das peças enviadas, custo que não bate com elas,
-- peça desconhecida ou peça que a fase da comunidade não permite.
create or replace function public.validar_engenhoca()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  pecas jsonb := new.data -> 'parts';
  p jsonb;
  tipo text;
  custo integer := 0;
  permitidas jsonb;
begin
  if jsonb_typeof(pecas) is distinct from 'array' or jsonb_array_length(pecas) <> new.n then
    raise exception 'Solução inválida.' using errcode = '22023';
  end if;
  if tg_table_name = 'solutions' then
    select l.data -> 'allowed' into permitidas from public.levels l where l.id = new.level_id;
  end if;
  for p in select value from jsonb_array_elements(pecas) loop
    tipo := case p ->> 't'
      when 'rod' then case p ->> 'k' when 'solid' then 'rod' when 'water' then 'water' end
      when 'wheel' then case when p ->> 'k' in ('cw', 'ccw', 'free') then p ->> 'k' end
      when 'mag' then case when p ->> 'k' in ('N', 'S') then 'mag' || (p ->> 'k') end
    end;
    if tipo is null then
      raise exception 'Solução inválida.' using errcode = '22023';
    end if;
    if jsonb_typeof(permitidas) = 'array' and not (permitidas ? tipo) then
      raise exception 'Solução inválida.' using errcode = '22023';
    end if;
    -- os mesmos preços do jogo (kCost em lib/core/model.dart)
    custo := custo + case tipo
      when 'rod' then 10 when 'water' then 5
      when 'cw' then 25 when 'ccw' then 25 when 'free' then 15
      else 30 end;
  end loop;
  if custo <> new.c then
    raise exception 'Solução inválida.' using errcode = '22023';
  end if;
  return new;
end;
$$;
revoke execute on function public.validar_engenhoca() from public, anon, authenticated;

drop trigger if exists validar_engenhoca on public.solutions;
create trigger validar_engenhoca before insert or update on public.solutions
  for each row execute function public.validar_engenhoca();
drop trigger if exists validar_engenhoca on public.rankings;
create trigger validar_engenhoca before insert or update on public.rankings
  for each row execute function public.validar_engenhoca();

-- 2) Coluna antiga author_name (vazia, sem uso desde os apelidos): ninguém lê nem grava.
revoke select on public.levels from anon, authenticated;
grant select (id, code, name, data, verified, is_public, likes, owner, hidden, created_at, updated_at, published_at)
  on public.levels to anon, authenticated;
revoke insert (author_name), update (author_name) on public.levels from authenticated;

-- 3) Permissões que o jogo nunca usa (vinham do padrão do banco).
do $$
declare t text;
begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('revoke truncate, trigger, references on public.%I from anon, authenticated', t);
  end loop;
end $$;
revoke delete on public.levels from anon;
