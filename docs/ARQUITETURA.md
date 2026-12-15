# Arquitetura

Como as partes compartilhadas do código se encaixam. Para o que o jogo é, veja
[GDD.md](GDD.md).

## Camadas

- `lib/core/`: regras puras, sem Flutter — modelo (`model.dart`), fases
  (`levels.dart`), física (`sim.dart`, Forge2D), códigos de compartilhamento
  (`share.dart`), desafio do dia (`daily.dart`).
- `lib/game/`: estado do jogo. `GameController` junta construção, câmera,
  simulação, editor e tutorial (mixins em arquivos `part of`). A bancada é um
  jogo Flame (`oficina_game.dart`) que só desenha o que o controlador diz.
- `lib/ui/`: telas Flutter. Ouvem o controlador (`ChangeNotifier`) e chamam
  métodos dele; não guardam regra de jogo.
- `lib/net/`: Supabase (conta, comunidade, rankings) e métricas anônimas.

## Determinismo

A simulação anda em passos fixos de 1/60 s (`kDt`), qualquer que seja a taxa de
quadros. Câmera lenta e pausa só mudam quantos passos cabem num quadro.
Senos e cossenos vêm de `detmath.dart`. `test/determinism_test.dart` guarda
impressões digitais da simulação; elas não podem mudar, nem em
`--platform chrome --wasm`.

Regra para quem mexe no código: **nada fora de `sim.dart` escreve na física.**
Efeitos visuais e sons só leem (por exemplo, `Sim.ballVel`).

## Salvamento

Tudo no aparelho fica no `SharedPreferences` (no navegador, `localStorage`),
em chaves com prefixo `og-` e valores JSON (`lib/game/storage.dart`).

- **Versão do formato:** `og-schema` guarda `kSaveVersion`. Uma mudança de
  formato sobe o número e ganha um passo em `Store._migrations` (um por versão;
  nunca apagar um passo publicado). Um formato mais novo que o do jogo é lido,
  mas o número não é rebaixado (`Store.newerSave`).
- **Cópia de segurança:** as chaves de `Store.kBackedUp` (fases próprias,
  fases vencidas, medalhas, recordes, desafios, publicadas) guardam a versão
  anterior em `og-chave.bak`.
- **Dado danificado:** o texto original vai para `og-chave.corrupt` e nunca é
  apagado; o jogo usa a cópia de segurança (ou começa do zero naquela chave) e
  avisa na linha de dicas.
- **Falha ao gravar** (sem espaço, armazenamento bloqueado): `Store.onWriteError`
  avisa uma vez por sessão.
- **Gravações agrupadas:** `set` anota e `flush` grava meio segundo depois, ou na
  hora quando o app vai para o fundo.
- **Nuvem:** com conta, o progresso também vai para o Supabase
  (`progress_sync.dart`), que junta os dois lados sem perder vitórias.

Testes: `test/storage_test.dart` (ida e volta, cópia, dado danificado, versão).

## Sons e efeitos

O controlador só diz o que aconteceu (`Sfx` em `fx.dart`); a saída toca o som e
a vibração. Os sons são sintetizados com Web Audio (nenhum arquivo), em
`sound/sound_web.dart`:

- todo som passa por um **volume geral** (opção Volume, levada ao quadrado) e um
  **compressor** que segura os picos;
- o mesmo som repetido em menos de 30 ms (70 ms para batidas) toca uma vez só;
- sons frequentes variam um pouco de altura (±4%), para não soarem iguais.

Efeitos visuais curtos (`FxMark`) — anel ao pôr ou apagar peça, poeira quando a
bola bate (mudança de velocidade acima de `kBumpDv` em um passo), confete na
vitória — vivem em `GameController.marks`, envelhecem em tempo real e são
desenhados por `drawMarks` em `oficina_game.dart`. Com "reduzir movimento"
ligado no sistema, ficam só o som e um círculo parado na vitória.

## Atualização do jogo

O `sw.js` (gerado por `tool/gen_sw.py` a cada publicação) guarda o jogo para abrir
sem internet. `web/flutter_bootstrap.js` cuida da atualização:

- Quem já tem o jogo guardado procura uma versão nova **antes** de o jogo
  começar (até 3 s; sem internet, abre na hora). Achou: a abertura mostra
  "Atualizando…" e a página recarrega quando a versão nova assume.
- Voltar ao jogo depois do segundo plano procura de novo; até 10 s depois de
  abrir ou voltar, a versão nova recarrega sozinha.
- Mais tarde, com o jogo em uso, aparece um aviso com o botão Atualizar.
- No máximo uma recarga automática a cada 30 s (evita laço).

## Cores e acessibilidade

`Palette` (claro e escuro) tem cores próprias para texto (`goalText`,
`zoneText`). `test/palette_test.dart` exige contraste de pelo menos 4,5:1 para
todas as cores de texto, nos dois temas.
