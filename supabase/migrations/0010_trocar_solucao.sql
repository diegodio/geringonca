-- Trocar a própria solução de uma fase da comunidade por uma escolhida pela
-- pessoa, mesmo que não seja melhor (o botão "Usar como minha solução" do
-- painel de vitória). Continua uma solução por pessoa em cada fase; as regras
-- de acesso da tabela (só a própria, só em fase pública) valem aqui também.
-- O aviso de tempo batido (avisar_tempo_solucao) só dispara quando o tempo cai.
create or replace function public.trocar_solucao(fase uuid, tempo real, pecas integer, custo integer, dados jsonb)
returns void
language sql
security invoker
set search_path = ''
as $$
  insert into public.solutions as s (level_id, t, n, c, data)
  values (fase, tempo, pecas, custo, dados)
  on conflict (level_id, user_id) do update
    set t = excluded.t, n = excluded.n, c = excluded.c, data = excluded.data, updated_at = now();
$$;
revoke execute on function public.trocar_solucao(uuid, real, integer, integer, jsonb) from public, anon;
grant execute on function public.trocar_solucao(uuid, real, integer, integer, jsonb) to authenticated;
