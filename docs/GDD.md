# Geringonça — documento de design

Uma página sobre o que o jogo é. Os detalhes de cada parte ficam no código e
nos documentos ligados abaixo; números (metas, custos, limites) vivem no código
e não são copiados aqui.

## O jogo em uma frase

Monte uma engenhoca com barras, rodas e ímãs na área verde e leve a bola até a
área vermelha. A física é determinística: a mesma engenhoca sempre faz o mesmo
caminho, em qualquer aparelho.

## Pilares

1. **Uma ideia por fase.** Cada fase pede um jeito novo de pensar; os truques
   simples não bastam (conferido por teste em `test/levels_test.dart`).
2. **Testar é barato.** Rodar, parar, mudar uma peça e rodar de novo leva
   segundos. Errar faz parte e não custa nada.
3. **Justo e repetível.** Física com passo fixo e matemática própria
   (`lib/core/detmath.dart`): recordes, replays e rankings valem para todos.
4. **Feito para o celular.** Bancada grande, toques largos, funciona offline e
   no navegador, sem instalar.

## Ciclo principal

Ler a dica → montar → **Rodar** → ver a bola (rastro, câmera lenta) → ajustar →
vencer → medalhas (tempo, peças, custo) e desafios extras → próxima fase ou
melhorar a solução.

## Público e plataforma

Quem gosta de quebra-cabeça e de "inventar máquina", a partir de uns 10 anos.
Web (Flutter compilado para WebAssembly), publicado no GitHub Pages; conta e
comunidade no Supabase. Português e inglês.

## Partes do jogo

| Parte | Situação | Onde está |
|---|---|---|
| Construção (peças, encaixe, lupa, desfazer) | implementado | `lib/game/build_tools.dart` |
| Simulação, replay, câmera lenta, rastro | implementado | `lib/core/sim.dart`, `lib/game/run_control.dart` |
| 103 fases em 10 capítulos | implementado | `lib/core/levels.dart`; análise em [fases/ANALISE.md](fases/ANALISE.md) |
| Medalhas e desafios extras | implementado | `lib/game/progress.dart` |
| Editor de fases e Oficina | implementado | `lib/game/level_editor.dart`, `lib/ui/oficina_page.dart` |
| Conta, progresso na nuvem | implementado | `lib/game/account.dart`, [SUPABASE.md](SUPABASE.md) |
| Comunidade, remix, joinhas, denúncias | implementado | `lib/ui/community_page.dart` |
| Rankings e Desafio do dia | implementado | `lib/core/daily.dart` |
| Sons e efeitos (game feel) | implementado | `lib/game/fx.dart`, [ARQUITETURA.md](ARQUITETURA.md#sons-e-efeitos) |
| Salvamento no aparelho | implementado | `lib/game/storage.dart`, [ARQUITETURA.md](ARQUITETURA.md#salvamento) |
| Seguir criadores, selos, "bata meu tempo" | ideia | — |

## Decisões

| Data | Decisão | Por quê |
|---|---|---|
| 2026-12 | Sem conta, o jogo vai até a fase 7 | Trazer quem joga para a conta sem bloquear a primeira impressão |
| 2026-12 | Texto livre só no nome e nas denúncias | Comentários exigiriam moderação constante |
| 2026-12 | Efeitos são só desenho e som, nunca física | Manter replays e rankings idênticos |
| 2026-12 | Fases, metas, regras e textos só mudam com aprovação do autor | O design é do autor; análises viram propostas |
