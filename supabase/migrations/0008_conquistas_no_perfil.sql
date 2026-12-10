-- Conquistas no perfil público: fases prontas vencidas, medalhas (tempo,
-- peças, custo) e desafios extras de cada pessoa. O progresso continua
-- privado; esta função devolve só esse resumo, e só das fases prontas do jogo
-- (ids l1, l2, ...): nada de engenhocas, recordes, fases próprias ou tentativas.

create or replace function public.conquistas_perfil(perfil uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'done', coalesce((
      select jsonb_agg(v) from jsonb_array_elements_text(p.data -> 'done') v where v ~ '^l[0-9]+$'
    ), '[]'::jsonb),
    'medals', coalesce((
      select jsonb_object_agg(k, v) from jsonb_each(p.data -> 'medals') e(k, v)
      where k ~ '^l[0-9]+$' and jsonb_typeof(v) = 'object'
    ), '{}'::jsonb),
    'badges', coalesce((
      select jsonb_object_agg(k, v) from jsonb_each(p.data -> 'badges') e(k, v)
      where k ~ '^l[0-9]+$' and jsonb_typeof(v) = 'array'
    ), '{}'::jsonb)
  )
  from public.progress p
  where p.user_id = perfil
    and jsonb_typeof(p.data -> 'done') = 'array';
$$;
revoke execute on function public.conquistas_perfil(uuid) from public;
grant execute on function public.conquistas_perfil(uuid) to anon, authenticated;
