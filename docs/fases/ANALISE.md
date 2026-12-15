# Análise das fases — ritmo e dificuldade

Análise feita em 2026-12-14 com o método da skill *level-design* (ensinar com
falha barata, subir a dificuldade em dente de serra, descanso antes de pico).
As propostas 1 e 2 foram aprovadas e feitas na versão 0.40.00 (veja "O que mudou" no fim); as outras continuam só propostas.

## Dados usados

- **Fases e metas:** `lib/core/levels.dart` (ordem de `kBuiltin`).
- **Soluções de referência:** uma por fase, rodadas na física do jogo.
- **Jogadores reais:** métricas anônimas do Supabase (eventos `rodar` e
  `vitoria`), por aparelho, desde o início das métricas. A amostra é pequena
  (cerca de 20 aparelhos no começo do jogo, 2 a 5 nas fases depois da 10) e
  inclui aparelhos de teste, então os números indicam tendências, não certezas.

## O começo do jogo (fases 1 a 14)

| # | Fase | Peças na referência | Aparelhos que jogaram | Venceram | Rodadas até vencer (média) |
|---|---|---|---|---|---|
| 1 | Primeiros passos | 1 | 21 | 19 | 1,9 |
| 2 | Marcha à ré | 1 | 22 | 19 | 4,4 |
| 3 | Degrau | 1 | 18 | 18 | 4,8 |
| 4 | Túnel | 1 | 16 | 16 | 4,2 |
| 5 | Peso no botão | 2 | 15 | 15 | 3,6 |
| 6 | Entrega | 2 | 15 | 12 | 7,9 |
| 7 | **Descida** | 1 | 11 | 8 | **11,5** |
| 8 | Vale | 1 | 6 | 5 | 9,8 |
| 9 | Boliche | 1 | 5 | 5 | 7,2 |
| 10 | Salto | 1 | 5 | 5 | 5,8 |
| 11 | Ponte | 2 | 5 | 5 | 3,4 |
| 12 | Rampa improvisada | 2 | 5 | 5 | 1,2 |
| 13 | **Túnel e fosso** | 5 | 5 | 5 | **13,6** |
| 14 | **Escada** | 5 | 5 | 4 | **12,5** |

## O que os dados mostram

1. **Pico na fase 7 (Descida), no fim da parte sem conta.** É a primeira fase
   sem motor — um tema que o jogo só desenvolve no capítulo 4 (Gravidade). Ela
   tem a maior média de tentativas do capítulo 1 e 3 de 11 aparelhos não
   venceram. Também é a última fase aberta sem conta: quem empaca aqui vê o
   pedido de conta logo depois de uma frustração. A queda de 15 para 11
   aparelhos entre as fases 6 e 7, e de 11 para 6 na fase 8, mistura os dois
   efeitos (dificuldade e conta) e não dá para separar com estes dados.
2. **Salto de 1–2 para 5 peças nas fases 13 e 14.** Até a 12, toda referência
   usa no máximo 2 peças. "Túnel e fosso" e "Escada" pedem 5 de uma vez
   (triângulo com duas rodas). As duas têm as maiores médias de tentativas do
   começo do jogo. Falta um degrau intermediário que ensine "ligar duas rodas"
   com falha barata.
3. **Fase 6 (Entrega) já pede uma ideia nova** (empurrar em vez de carregar) e
   sobe a média para 7,9; ela funciona como pico do capítulo, mas vem logo antes
   de outro pico (fase 7), sem fase de descanso entre os dois.
4. **Descansos funcionam:** depois dos picos, as fases 11 e 12 (Ponte, Rampa
   improvisada) são vencidas com 1 a 3 rodadas — o dente de serra aparece ali.
5. **Do capítulo 3 em diante** há poucos aparelhos (2 a 4 por fase); vale
   repetir esta análise quando houver mais gente. Destaques com 2 aparelhos:
   "Obra-prima" (fase 68, média de 70 rodadas) e "Freio motor" (fase 90, 22 rodadas).

## Propostas (para o autor decidir)

Cada uma é independente. Nenhuma foi feita.

1. **Trocar a fase 7.** Mover "Descida" para o capítulo Gravidade, onde "sem
   motor" é o tema, e pôr no lugar uma fase já existente e mais fácil do
   capítulo 1 (por exemplo, "Salto" ou "Boliche"). Assim a parte sem conta
   termina numa vitória.
2. **Degrau antes do triângulo.** Uma fase nova entre "Rampa improvisada" e
   "Túnel e fosso" que peça só **duas rodas ligadas por uma barra**, sem túnel
   nem fosso, para ensinar a ideia antes de cobrá-la.
3. **Descanso entre Entrega e Descida.** Se a proposta 1 não for feita, trocar
   a ordem para que uma fase de 1 a 2 rodadas fique entre os dois picos.
4. **Dica mais direta na Descida.** A dica atual já diz "uma roda grande rola
   por cima"; dá para testar uma versão que diga também que a roda sem motor
   está na lista de peças. (Muda texto do jogo: precisa de aprovação.)
5. **Repetir a análise** quando o começo do jogo tiver 100+ aparelhos, e
   acompanhar a tela Métricas › "Onde mais desistem".

## O que mudou (0.40.00)

- **Proposta 1:** a Descida saiu da fase 7 e foi para o capítulo Gravidade, logo
  depois da Ladeira (que apresenta as fases sem motor). O Salto passou a ser a
  fase 7, a última sem conta. O capítulo 1 ficou com 9 fases.
- **Proposta 2:** fase nova **Dupla** (`l104`) antes de Túnel e fosso: um degrau
  de 60 de altura que nenhuma roda sozinha sobe e duas rodas grandes ligadas por
  uma barra sobem (referência: 3 peças, 2,45 s). Quem já tinha vencido Túnel e
  fosso não fica travado por ela (`kAddedLater` em `lib/core/levels.dart`).
- A tabela acima é da ordem antiga. Os próximos dados mostram se o pico da fase
  7 e o salto de peças diminuíram.

## Como refazer esta análise

Consulta usada no Supabase (tabela `events`):

```sql
with r as (
  select level, device,
         count(*) filter (where name = 'rodar')   as ro,
         count(*) filter (where name = 'vitoria') as vi
  from events
  where level ~ '^l[0-9]+$' and name in ('rodar', 'vitoria')
  group by level, device)
select level, count(*) as aparelhos,
       count(*) filter (where vi > 0) as venceram,
       round(avg(ro) filter (where vi > 0), 1) as rodadas_ate_vencer
from r group by level order by aparelhos desc;
```
