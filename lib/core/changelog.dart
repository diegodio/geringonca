// Histórico de versões, da mais nova para a mais antiga. A primeira entrada é a
// versão atual do jogo (veja version.dart); a janela que abre ao tocar na versão,
// no pé do menu, mostra a lista inteira.
//
// Formato 0.xx.yy: xx sobe a cada atualização grande (e yy volta a 00); yy
// conta as pequenas atualizações da mesma versão. Toda publicação ganha uma
// entrada no topo, com a data do dia em GMT-3 (horário de Brasília). Os textos
// passam por tr(); a tradução fica em i18n_en.dart.
//
// As versões até a 0.21.00 vêm das publicações no GitHub Pages (a 0.18 falhou
// e não saiu; o conteúdo dela foi na 0.19.00).

typedef ChangelogEntry = ({String version, String date, List<String> items});

const List<ChangelogEntry> kChangelog = [
  (
    version: '0.43.03',
    date: '2026-12-30',
    items: [
      'Bancada: ao arrastar, a peça fica exatamente embaixo do dedo; antes, ficava um pouco à frente em movimentos rápidos.',
      'Avisos: tocar em um aviso agora mostra o destaque do toque.',
    ],
  ),
  (
    version: '0.43.02',
    date: '2026-12-30',
    items: [
      'Comunidade e perfis mais leves: só as fases perto da tela são montadas, e as miniaturas não são refeitas à toa.',
      'Jogar pesa menos: as telas do menu esperam embaixo da bancada, sem se refazer a cada mudança.',
      'Publicar logo depois de criar uma fase não a duplica mais na sua conta.',
      'Editor: tocar para desenhar um morro não causa mais um erro no desenho da bancada.',
    ],
  ),
  (
    version: '0.43.01',
    date: '2026-12-30',
    items: [
      'Textos: a dica da fase Centenário e o subtítulo do capítulo Grandes obras não dizem mais que são o fim do jogo.',
    ],
  ),
  (
    version: '0.43.00',
    date: '2026-12-30',
    items: [
      '20 fases novas, em dois capítulos no fim do jogo: "Sem moldura" e "Invenções". Elas têm a etiqueta "NOVA" na tela de Fases até você abrir cada uma.',
      'Editor: em "Bordas da fase", quatro botões fecham ou abrem cada lado (em cima, embaixo, à esquerda e à direita), e três atalhos mudam todos de uma vez.',
      'Na bancada, o lado fechado aparece com linha cheia, e o lado aberto, com linha tracejada.',
      'Tela inicial: todos os cartões têm o mesmo tamanho.',
    ],
  ),
  (
    version: '0.42.01',
    date: '2026-12-29',
    items: [
      'Métricas (só para quem administra): a lista de dias mostra quantos aparelhos e quantas contas jogaram. Tocar num dia mostra quem jogou com a conta, com apelido, e-mail, nome, quando a conta foi criada, o último acesso e quantas fases venceu, e um botão copia os e-mails.',
      'Privacidade: a página explica o que a administração do jogo vê das contas.',
    ],
  ),
  (
    version: '0.42.00',
    date: '2026-12-17',
    items: [
      'Remixes desta fase: a página de uma fase da comunidade lista os remixes publicados a partir dela, e quem criou a fase recebe um aviso quando alguém publica um remix.',
      'Selos: quem vence uma fase da comunidade com a conta marca selos prontos (Criativa, Difícil, Engraçada, Caprichada), na vitória ou na página da fase. A fase mostra quantos marcaram cada um, o cartão mostra o mais marcado, e a Comunidade filtra por selo.',
    ],
  ),
  (
    version: '0.41.00',
    date: '2026-12-17',
    items: [
      'Bata meu tempo: depois de vencer, um botão manda um link para alguém tentar bater o seu melhor tempo na fase. Quem abre joga a fase com o seu tempo como meta (mesmo sem conta e mesmo que a fase ainda esteja bloqueada) e vê no fim se bateu. Com conta, o tempo vai para o ranking e você recebe um aviso; nos avisos, o botão Revanche abre a fase com o tempo de quem te bateu.',
      'Imagem da vitória: depois de vencer, um botão gera uma imagem com a fase, a sua engenhoca, o tempo e as medalhas, pronta para postar. No celular abre o compartilhar; no computador, baixa o arquivo.',
    ],
  ),
  (
    version: '0.40.01',
    date: '2026-12-15',
    items: [
      'Editor: as caixas soltas sumiam ao testar quando a fase tinha mais de 40. Agora uma fase pode ter até 50 caixas, e o editor avisa quando chega no limite de cada tipo de peça do cenário, em vez de deixar desenhar a mais.',
      'Atualização ao abrir: o jogo procura uma versão nova ao abrir (e ao voltar do segundo plano) e, se houver, já reabre com ela. Se a versão nova chegar com o jogo em uso, aparece um aviso com o botão Atualizar.',
    ],
  ),
  (
    version: '0.40.00',
    date: '2026-12-15',
    items: [
      'Fase 7: a Descida (a primeira sem motor) saiu do capítulo 1 e agora fica no capítulo Gravidade, logo depois da Ladeira; no lugar dela entra o Salto, e a parte sem conta termina numa fase mais leve.',
      'Fase nova no capítulo Terreno: Dupla, um degrau que só duas rodas ligadas por uma barra sobem; ela prepara Túnel e fosso. O jogo agora tem 104 fases. Quem já tinha passado dali não fica travado.',
      'Sons: novo controle de Volume nas Opções, e os sons passam por uma mixagem que segura os picos, para não estourarem quando tocam juntos.',
      'Sons e efeitos: a bola faz um "toc" e solta poeira quando bate com força; peças postas e apagadas ganham um anel rápido; a vitória solta confete. A física não muda.',
      'Com "reduzir movimento" ligado no aparelho, os efeitos animados somem e fica só um círculo parado na vitória.',
      'Salvamento mais seguro: o progresso guarda uma cópia de segurança, nada danificado é apagado, e o jogo avisa se não conseguir salvar no aparelho.',
      'Textos em vermelho e verde ficaram um pouco mais escuros no tema claro, para ler melhor.',
      'Cenário: sumiu a linha fina que ainda aparecia na emenda entre blocos encostados (por exemplo, nos degraus da Escada).',
    ],
  ),
  (
    version: '0.39.04',
    date: '2026-12-14',
    items: [
      'Segurança: o servidor confere cada solução enviada para a comunidade e os rankings (peças, custo e peças permitidas batem com a engenhoca); números impossíveis são recusados.',
      'Segurança: a página só carrega código dela mesma e só conversa com o servidor do jogo, e permissões do banco que o jogo não usa foram fechadas.',
    ],
  ),
  (
    version: '0.39.03',
    date: '2026-12-12',
    items: [
      'Cenário: chão, morros e blocos que se encostam aparecem como uma peça só, sem a linha entre eles; o contorno fica só onde o cinza encontra outra cor.',
    ],
  ),
  (
    version: '0.39.02',
    date: '2026-12-12',
    items: [
      'O capítulo 1 das fases agora se chama "Primeiras peças", para não confundir com a Oficina, onde ficam as suas fases.',
    ],
  ),
  (
    version: '0.39.01',
    date: '2026-12-11',
    items: [
      'Excluir uma fase aberta pela Oficina volta para a Oficina (antes ia para a fase 1); se ela estava na comunidade, o botão avisa que sai de lá também.',
      'O perfil desconta na hora a fase tirada da comunidade, e os textos de ajuda apontam para a Oficina para publicar.',
      'Editor: a dica da ferramenta não aparece mais repetida embaixo da bancada. Desafio do dia: o texto não fica cortado no celular.',
    ],
  ),
  (
    version: '0.39.00',
    date: '2026-12-11',
    items: [
      'Oficina: as fases que você criou ficam numa tela própria, só sua, com Jogar, Editar, Publicar e Tirar da comunidade. Na página de uma fase sua na comunidade também há o botão Tirar da comunidade.',
    ],
  ),
  (
    version: '0.38.05',
    date: '2026-12-11',
    items: [
      'Com o celular deitado, Rodar e Parar saem de cima da bancada e ficam no pé do painel lateral: o canto da bancada fica livre para construir.',
    ],
  ),
  (
    version: '0.38.04',
    date: '2026-12-11',
    items: [
      'Replays voltam à tela de sempre, mas abrem pausados no início: toque no play (embaixo) para começar.',
    ],
  ),
  (
    version: '0.38.03',
    date: '2026-12-11',
    items: [
      'Replays abrem parados, com a engenhoca montada: toque em Soltar para começar.',
    ],
  ),
  (
    version: '0.38.02',
    date: '2026-12-10',
    items: [
      'Remix com crédito: a página da fase mostra «Remixada de "fase original" por autor», com links para a fase e para o perfil; os cartões da comunidade ganham a etiqueta Remix, e o editor mostra a origem.',
    ],
  ),
  (
    version: '0.38.01',
    date: '2026-12-10',
    items: [
      'Editor: a seta de voltar funciona, e Cancelar volta para o início quando a fase foi criada pelo menu (antes ia para a fase 1). Com mudança sem salvar, o jogo pergunta antes de sair.',
      'Sem conta, vencer a fase 7 abre a conta para entrar e continuar jogando; entrando, o jogo segue direto para a fase 8.',
    ],
  ),
  (
    version: '0.38.00',
    date: '2026-12-10',
    items: [
      'Soluções e rankings na ordem certa: o melhor primeiro (menor tempo, depois menor custo e menos peças), com medalhas para os três primeiros.',
      'Ao sair de um replay aberto pela página da fase, você volta para a página da fase, com as soluções.',
      'Moderação: fases com conteúdo impróprio podem ser tiradas da comunidade e apelidos impróprios trocados. Quem for moderado recebe um aviso.',
    ],
  ),
  (
    version: '0.37.01',
    date: '2026-12-10',
    items: ['Fases da comunidade: quando uma vitória nova não entra na lista porque a sua solução guardada é melhor, o botão "Usar como minha solução" troca pela nova mesmo assim.'],
  ),
  (
    version: '0.37.00',
    date: '2026-12-10',
    items: [
      'Desafio do dia: uma fase por dia, a mesma para todos, aberta também sem conta. Com a conta, vencer coloca você no ranking do dia.',
      'Ranking nas fases do jogo: os melhores tempos de cada fase, com os replays. Os replays abrem depois que você vence a fase (também na comunidade).',
      'Avisos na conta: quando suas fases ganham joinhas e quando alguém bate o seu tempo.',
      'Denunciar conteúdo impróprio em fases e perfis, com uma pesquisa rápida sobre onde está o problema e o que ele tem.',
      'Remixar: abra uma cópia de uma fase da comunidade no editor. A fase nova mostra em qual foi baseada.',
      'Editor mais fácil de usar: passos da fase no topo, ferramentas agrupadas por tipo e a explicação de cada uma à vista.',
      'Links de fases e perfis aparecem com título e imagem quando compartilhados (WhatsApp, Instagram etc.).',
    ],
  ),
  (
    version: '0.36.00',
    date: '2026-12-10',
    items: [
      'Perfil com conquistas e medalhas: fases vencidas, medalhas de tempo, peças e custo, desafios extras e capítulos completos, além das fases publicadas na comunidade.',
      'Nomes de jogadores viram link para o perfil, também na lista de soluções e na sua conta.',
      'Busca pelo nome e filtros nas Fases (a vencer, vencidas, faltam medalhas) e na Comunidade (a vencer, vencidas, sem soluções ainda).',
    ],
  ),
  (
    version: '0.35.01',
    date: '2026-12-09',
    items: ['Lupa maior: o que aparece dentro dela é um pouco maior que a maior roda, para ver a roda inteira enquanto monta.'],
  ),
  (
    version: '0.35.00',
    date: '2026-12-09',
    items: ['Código das fases: cada fase da comunidade tem um código, como o dos jogadores (#hy8fr5). Ele aparece na página da fase e no perfil de quem criou, e o link da fase leva direto a ela.'],
  ),
  (
    version: '0.34.01',
    date: '2026-12-09',
    items: ['Joinhas: a contagem fica igual em todas as telas. Dar o joinha na vitória já aparece na comunidade, e tirar não deixa o número negativo.'],
  ),
  (
    version: '0.34.00',
    date: '2026-12-06',
    items: [
      'Apelido: na primeira vez que entra com o Google, você escolhe um apelido de até 15 letras. Ele pode se repetir; o código depois do # (como #bs76bd) é só seu.',
      'Perfil público: cada jogador tem uma página com as fases que publicou, aberta a qualquer um e com link para compartilhar.',
      'Comunidade aberta a todos, mesmo sem conta. Cada fase mostra quem criou e as soluções de quem venceu, as melhores primeiro, para assistir.',
      'Editor: a bola pode ficar fora da área de construção; nesse caso, ela fica fixa no jogo.',
      'Mais leve: engenhocas grandes e o zoom com dois dedos ficaram mais rápidos, e a lista de fases abre mais depressa.',
    ],
  ),
  (
    version: '0.33.00',
    date: '2026-12-04',
    items: ['Fase nova no capítulo Truques: Basquete, arremessar a bola numa cesta com tampa. O jogo agora tem 103 fases.'],
  ),
  (
    version: '0.32.00',
    date: '2026-11-30',
    items: ['Fase nova no capítulo Truques: Meta nas alturas, com a meta flutuando lá no alto. O jogo agora tem 102 fases.'],
  ),
  (
    version: '0.31.01',
    date: '2026-11-29',
    items: ['Ajustes internos.'],
  ),
  (
    version: '0.31.00',
    date: '2026-11-29',
    items: [
      'Tela inicial nova, com as opções do jogo; as fases ficam numa tela própria.',
      'Replay por link: mande a sua engenhoca para alguém assistir no jogo, sem precisar de conta.',
      'Comunidade: publique as suas fases e jogue e dê joinha nas dos outros (com conta).',
      'As argolas da borracha batem só no cenário e atravessam as outras peças e a bola.',
      'A lupa fica num canto, longe do dedo; nas Opções dá para desligar ou escolher a posição.',
      'Nas fases prontas, "Editar esta fase" virou "Copiar para Minhas fases": a cópia abre no editor e a original não muda.',
      'Estatísticas anônimas e registro de erros, para melhorar o jogo (dá para desligar nas Opções).',
    ],
  ),
  (
    version: '0.30.00',
    date: '2026-11-28',
    items: ['Fase nova no capítulo Truques: Freio motor, uma ladeira em que a bola precisa cair dentro do vão. O jogo agora tem 101 fases.'],
  ),
  (
    version: '0.29.00',
    date: '2026-11-28',
    items: ['32 fases novas, até a fase 100, em três capítulos: Engrenagens, Truques e Grandes obras.'],
  ),
  (
    version: '0.28.00',
    date: '2026-11-28',
    items: ['Fase 68, Obra-prima: a mais difícil de todas, no fim do capítulo Mestre de obras.'],
  ),
  (
    version: '0.27.00',
    date: '2026-11-28',
    items: [
      'Conta com o Google: entre para jogar todas as fases e guardar o progresso e as suas fases na nuvem, iguais em qualquer aparelho.',
      'Sem conta, as 7 primeiras fases continuam abertas, com o progresso guardado no aparelho.',
      'Página de política de privacidade.',
    ],
  ),
  (
    version: '0.26.01',
    date: '2026-11-20',
    items: ['O pingo do I no logotipo do menu fica parado: o menu quase não gasta bateria.'],
  ),
  (
    version: '0.26.00',
    date: '2026-11-19',
    items: [
      'Abrir um link de compartilhamento com o jogo já aberto leva direto à fase.',
      'Link ou código quebrado avisa que é inválido, em vez de travar ou criar uma fase vazia.',
      'Os símbolos ★ e ⋮ aparecem mesmo sem internet.',
      'Com o celular deitado, a vitória mostra inteiro o quanto faltou para cada medalha.',
    ],
  ),
  (
    version: '0.25.00',
    date: '2026-11-19',
    items: [
      'Corrigida a trava ao salvar uma fase do editor e voltar ao menu.',
    ],
  ),
  (
    version: '0.24.00',
    date: '2026-11-17',
    items: [
      'Botão Refazer ao lado do Desfazer, na construção e no editor.',
      'Lupa: ao arrastar a ponta de uma barra ou uma junta, um círculo acima do dedo mostra ampliado o que está embaixo dele.',
    ],
  ),
  (
    version: '0.23.00',
    date: '2026-11-17',
    items: [
      'Rodas, ímãs e barras precisam caber inteiros na área de construção; o que passa da borda fica vermelho e não é construído.',
      'A área de construção vai até o chão.',
      'As argolas na borda das rodas não batem em nada: quem bate é o círculo da roda.',
    ],
  ),
  (
    version: '0.22.00',
    date: '2026-11-17',
    items: [
      'Barra ou borracha com a ponta fora da área de construção fica vermelha antes de soltar.',
      'Criar fase sempre começa em branco, com chão; o chão liga e desliga no editor e no menu ⋮.',
      'Só dá para salvar uma fase depois de vencê-la no Testar.',
      'Editor mais firme ao ir e voltar do teste.',
    ],
  ),
  (
    version: '0.21.02',
    date: '2026-11-14',
    items: ['No pé do menu, só o número da versão abre o histórico.'],
  ),
  (
    version: '0.21.01',
    date: '2026-11-14',
    items: [
      'Histórico com todas as versões, desde a primeira.',
      'Versões no formato 0.xx.yy: o último número conta as pequenas atualizações.',
      'Datas no horário de Brasília.',
    ],
  ),
  (
    version: '0.21.00',
    date: '2026-11-14',
    items: [
      'Créditos do estúdio no pé do menu.',
      'Histórico de versões: toque na versão, no pé do menu, para abrir.',
    ],
  ),
  (
    version: '0.20.00',
    date: '2026-11-14',
    items: ['A versão do jogo aparece no pé do menu e nas Opções.'],
  ),
  (
    version: '0.19.00',
    date: '2026-11-13',
    items: [
      'Barras de madeira não podem começar cruzando nada que não esteja ligado a elas por uma junta.',
      'As 67 fases foram revistas e reorganizadas em 7 capítulos, em ordem de dificuldade.',
      'Menu novo, como um caderno de laboratório, com a miniatura de cada fase.',
      'Abertura nova do Aftershock Studios.',
    ],
  ),
  (
    version: '0.17.00',
    date: '2026-11-10',
    items: [
      'Tutorial guiado na primeira fase.',
      'Caixas soltas: caem, podem ser empurradas e apertam botões.',
      'Dá para pular uma fase que empacar.',
      'Tela cheia nas Opções.',
    ],
  ),
  (
    version: '0.16.00',
    date: '2026-11-09',
    items: ['Madeira não atravessa madeira nem outras peças; a borracha atravessa, mas as pontas batem.'],
  ),
  (
    version: '0.15.00',
    date: '2026-11-08',
    items: ['Capítulo Morros e rampas: o morro entra no cenário e no editor, com 10 fases novas.'],
  ),
  (
    version: '0.14.00',
    date: '2026-11-08',
    items: ['O jogo carrega mais rápido (WebAssembly e fontes embutidas) e grava o progresso com menos frequência.'],
  ),
  (
    version: '0.13.00',
    date: '2026-11-08',
    items: ['Testar uma fase do editor volta a funcionar com o celular em pé.'],
  ),
  (
    version: '0.12.00',
    date: '2026-11-08',
    items: ['Editor de fases completo: ajustar elementos, propriedades, testar sem sair, verificação, modelos e abas.'],
  ),
  (
    version: '0.11.00',
    date: '2026-11-07',
    items: [
      'Dá para jogar sem internet.',
      'Compartilhar uma fase com a engenhoca por link.',
      'Versão em inglês.',
      'Melhor desempenho em celulares simples e ícones novos.',
    ],
  ),
  (
    version: '0.10.00',
    date: '2026-11-07',
    items: ['A tela de carregamento monta a palavra peça por peça; um toque pula.'],
  ),
  (
    version: '0.09.00',
    date: '2026-11-06',
    items: [
      'Com a tela deitada, peças e ferramentas ficam na lateral.',
      'Opções, sons e vibração.',
      'Tela de carregamento com o pingo do i quicando.',
    ],
  ),
  (
    version: '0.08.00',
    date: '2026-11-06',
    items: ['Logotipo e ícone desenhados com as peças do jogo.'],
  ),
  (
    version: '0.07.00',
    date: '2026-11-06',
    items: ['O app instalado funciona com a tela deitada, e as rodas batem em toda madeira.'],
  ),
  (
    version: '0.06.00',
    date: '2026-11-05',
    items: ['50 fases em 5 capítulos.', 'Elevador com poço, bola solta e orçamento máximo.'],
  ),
  (
    version: '0.05.00',
    date: '2026-11-04',
    items: [
      'O motor só gira com o eixo da roda preso a alguma coisa.',
      'Interface pensada para celular e tablet.',
      'Tela de vitória, peças permitidas por fase e desafios extras.',
    ],
  ),
  (
    version: '0.04.00',
    date: '2026-11-03',
    items: ['Menu inicial e 5 fases novas em ordem de dificuldade.'],
  ),
  (
    version: '0.03.00',
    date: '2026-11-03',
    items: [
      'Pausa, câmera lenta e rastro da bola.',
      'Fases liberadas em sequência.',
      'A mesma física em todo aparelho.',
    ],
  ),
  (
    version: '0.02.00',
    date: '2026-11-03',
    items: ['Bancada nova, peças sólidas, setas nas rodas, botão de encaixe e o nome Geringonça.'],
  ),
  (
    version: '0.01.00',
    date: '2026-11-02',
    items: ['Primeira versão publicada na web.'],
  ),
];

/// Todos os textos do histórico (para o teste de tradução).
List<String> get changelogTexts => [for (final e in kChangelog) ...e.items];
