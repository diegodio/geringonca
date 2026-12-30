import 'model.dart';

Seg _s(double ax, double ay, double bx, double by) => Seg(Pt(ax, ay), Pt(bx, by));

/// Peças sem motor, para as fases em que tudo se move por gravidade ou ímã.
const _noMotor = ['rod', 'water', 'free', 'magN', 'magS'];

/// Fases que entraram no meio da lista depois de o jogo já ter jogadores.
/// Quem já venceu a fase seguinte não precisa delas para seguir (veja
/// Progress.isUnlocked); elas continuam abertas para jogar.
const kAddedLater = {'l104'};

/// Fases da última leva: levam a etiqueta "NOVA" na tela de Fases até a pessoa
/// abrir cada uma pela primeira vez.
final Set<String> kNewLevels = {for (var i = 105; i <= 124; i++) 'l$i'};

/// Capítulos: nome, subtítulo e quantas fases têm, na ordem de [kBuiltin].
const kChapters = [
  ('Primeiras peças', 'Uma ideia por peça', 9),
  ('Terreno', 'Pontes, rampas, degraus e morros', 11),
  ('Carga solta', 'Nada se prende à bola', 10),
  ('Gravidade', 'Sem motor: rampas, quedas e alavancas', 11),
  ('Cenário vivo', 'Elevadores, gangorras, portas e botões', 10),
  ('Ímãs e braços', 'Atração, repulsão e guindastes', 9),
  ('Mestre de obras', 'Tudo junto, do jeito difícil', 9),
  ('Engrenagens', 'Tetos baixos, balsas e gangorras', 10),
  ('Truques', 'Ímãs, guindastes, portas e relógios', 14),
  ('Grandes obras', 'Tudo junto, em obras maiores', 11),
  ('Sem moldura', 'Bordas abertas, tetos fechados e muito vazio', 10),
  ('Invenções', 'Cada fase pede uma máquina que você nunca fez', 10),
];

/// As 124 fases prontas, em ordem crescente de dificuldade, divididas em 12
/// capítulos por tema. Cada fase pede uma ideia própria. As ids não seguem a
/// ordem porque as fases mantêm a id original (o progresso salvo usa a id). Cada fase tem uma
/// solução de referência em test/levels_test.dart, que confere que ela vence,
/// que as três medalhas são alcançáveis e que os truques simples não bastam.
List<Level> buildBuiltinLevels() => [
      // ---------- capítulo: Primeiras peças ----------
      // 1
      Level(
        id: 'l1',
        name: 'Primeiros passos',
        tip: 'Leve a bola até a área vermelha. Toque em Rodar para testar o exemplo.',
        zone: zone0(),
        goal: R(790, 360, 180, 140),
        ball: Pt(170, 440),
        plats: [_s(470, 508, 520, 480), _s(520, 480, 600, 480), _s(600, 480, 650, 508)],
        targets: Targets(t: 2.0, n: 2, c: 35),
      ),
      // 2
      Level(
        id: 'l8',
        name: 'Marcha à ré',
        tip: 'A meta ficou para trás. Qual roda gira para o outro lado?',
        zone: R(650, 270, 310, 230),
        goal: R(30, 360, 180, 140),
        ball: Pt(830, 478),
        targets: Targets(t: 1.6, n: 1, c: 25),
      ),
      // 3
      Level(
        id: 'l14',
        name: 'Degrau',
        tip: 'Um degrau antes da meta. Qual tamanho de roda sobe?',
        zone: zone0(),
        goal: R(800, 330, 190, 130),
        ball: Pt(170, 440),
        blocks: [R(600, 460, 400, 40)],
        targets: Targets(t: 2.4, n: 1, c: 25),
      ),
      // 4
      Level(
        id: 'l9',
        name: 'Túnel',
        tip: 'O túnel é baixo: uma roda grande demais fica entalada.',
        zone: zone0(),
        goal: R(790, 360, 180, 140),
        ball: Pt(170, 440),
        blocks: [R(420, 0, 280, 410)], // parede que desce do teto: passagem de 90 px
        targets: Targets(t: 2.1, n: 1, c: 25),
      ),
      // 5
      Level(
        id: 'l7',
        name: 'Peso no botão',
        tip: 'A porta só abre com algo em cima do botão roxo, que fica dentro da área verde.',
        zone: zone0(),
        goal: R(790, 360, 180, 140),
        ball: Pt(250, 440),
        doors: [R(620, 330, 30, 170)],
        buttons: [Pt(60, 500)],
        targets: Targets(t: 1.4, n: 2, c: 40),
      ),
      // 6
      Level(
        id: 'l10',
        name: 'Entrega',
        tip: 'A bola tem que cair no buraco, mas nenhuma roda cabe nele. Empurre a bola em vez de carregá-la.',
        ground: false,
        zone: zone0(),
        goal: R(700, 500, 50, 60),
        ball: Pt(200, 478),
        plats: [_s(0, 508, 692, 508), _s(758, 508, 1000, 508)],
        blocks: [R(690, 560, 70, 40)],
        // o motor só liga com o eixo preso: a solução mais simples tem roda + barra
        targets: Targets(t: 6.0, n: 2, c: 30),
      ),
      // 7
      Level(
        id: 'l62',
        name: 'Salto',
        tip: 'Embale na rampa e salte até a prateleira. Rodas grandes andam mais rápido.',
        zone: zone0(),
        goal: R(790, 240, 190, 130),
        ball: Pt(170, 440),
        plats: [_s(500, 508, 680, 430)],
        blocks: [R(760, 380, 240, 120)],
        targets: Targets(t: 1.9, n: 1, c: 25),
      ),
      // 8
      Level(
        id: 'l3',
        name: 'Vale',
        tip: 'Sem chão no meio. Faça uma engenhoca comprida o bastante para atravessar.',
        ground: false,
        zone: R(40, 270, 330, 230),
        goal: R(790, 360, 180, 140),
        ball: Pt(190, 440),
        plats: [_s(0, 508, 430, 508), _s(570, 508, 1000, 508)],
        targets: Targets(t: 1.9, n: 1, c: 25),
      ),
      // 9
      Level(
        id: 'l61',
        name: 'Boliche',
        tip: 'As caixas são soltas: dá para derrubá-las. Só precisa de embalo.',
        zone: zone0(),
        goal: R(790, 360, 180, 140),
        ball: Pt(170, 440),
        crates: [R(520, 450, 50, 50), R(520, 400, 50, 50), R(520, 350, 50, 50), R(575, 450, 50, 50), R(575, 400, 50, 50)],
        targets: Targets(t: 3.6, n: 1, c: 25),
      ),
      // ---------- capítulo: Terreno ----------
      // 10
      Level(
        id: 'l23',
        name: 'Ponte',
        tip: 'Nenhum carro atravessa este vão. A área verde alcança as duas bordas: construa uma ponte.',
        ground: false,
        zone: R(40, 300, 720, 200),
        goal: R(800, 360, 180, 140),
        ball: Pt(120, 440),
        plats: [_s(0, 508, 400, 508), _s(700, 508, 1000, 508)],
        targets: Targets(t: 2.7, n: 2, c: 35),
      ),
      // 11
      Level(
        id: 'l24',
        name: 'Rampa improvisada',
        tip: 'A meta está em cima de um bloco sem rampa. Apoie uma barra nele e suba por ela.',
        zone: R(40, 250, 620, 250),
        goal: R(800, 250, 190, 130),
        ball: Pt(150, 440),
        blocks: [R(600, 380, 400, 120)],
        targets: Targets(t: 2.7, n: 2, c: 35),
      ),
      // 12
      Level(
        id: 'l104',
        name: 'Dupla',
        tip: 'Um degrau alto demais para uma roda sozinha. Ligue duas rodas com uma barra: a de trás empurra a da frente para cima.',
        zone: zone0(),
        goal: R(800, 300, 190, 135),
        ball: Pt(170, 440),
        blocks: [R(520, 440, 480, 60)],
        targets: Targets(t: 2.6, n: 3, c: 60),
      ),
      // 13
      Level(
        id: 'l11',
        name: 'Túnel e fosso',
        tip: 'Rodas grandes não entram no túnel; uma roda pequena sozinha cai no fosso. Ligue duas rodas com barras em triângulo.',
        ground: false,
        zone: R(40, 270, 330, 230),
        goal: R(790, 360, 180, 140),
        ball: Pt(190, 440),
        plats: [_s(0, 508, 600, 508), _s(740, 508, 1000, 508)],
        blocks: [R(380, 0, 200, 410)], // passagem baixa de 90 px
        targets: Targets(t: 2.7, n: 5, c: 80),
      ),
      // 14
      Level(
        id: 'l25',
        name: 'Escada',
        tip: 'Degraus altos demais para uma roda sozinha. Duas rodas ligadas se ajudam a subir.',
        zone: zone0(),
        goal: R(800, 200, 190, 135),
        ball: Pt(170, 440),
        blocks: [R(480, 445, 520, 55), R(620, 390, 380, 55), R(760, 335, 240, 55)],
        targets: Targets(t: 4.6, n: 5, c: 80),
      ),
      // 15
      Level(
        id: 'l57',
        name: 'Teto no morro',
        tip: 'Um morro íngreme com o teto quase encostando no topo: só uma engenhoca baixa e forte passa.',
        zone: R(40, 300, 260, 200),
        goal: R(780, 380, 190, 120),
        ball: Pt(150, 472),
        hills: [R(320, 360, 400, 140)],
        blocks: [R(420, 0, 200, 300)],
        targets: Targets(t: 3.5, n: 1, c: 25),
      ),
      // 16
      Level(
        id: 'l58',
        name: 'Empurrãozinho',
        tip: 'A bola equilibra no topo de um morro íngreme. Suba a encosta e dê só um empurrãozinho para o lado da meta.',
        zone: R(40, 300, 240, 200),
        goal: R(760, 380, 220, 120),
        ball: Pt(500, 258),
        hills: [R(280, 280, 440, 220)],
        targets: Targets(t: 3.5, n: 2, c: 30),
      ),
      // 17
      Level(
        id: 'l18',
        name: 'Braço comprido',
        tip: 'A bola está numa prateleira fora do alcance das rodas. Um braço firme empurra de longe.',
        zone: R(40, 250, 250, 250),
        goal: R(420, 380, 200, 120),
        ball: Pt(390, 398),
        blocks: [R(330, 420, 90, 80)],
        targets: Targets(t: 1.5, n: 5, c: 80),
      ),
      // 18
      Level(
        id: 'l67',
        name: 'Degrau de caixa',
        tip: 'O paredão é alto demais. Empurre a caixa até ele e use-a como degrau.',
        zone: zone0(),
        goal: R(800, 110, 180, 150),
        ball: Pt(170, 440),
        blocks: [R(660, 260, 340, 240)],
        crates: [R(400, 380, 240, 120)],
        targets: Targets(t: 5.0, n: 6, c: 90),
      ),
      // 19
      Level(
        id: 'l64',
        name: 'Muro',
        tip: 'Arrastada pelo chão, a bola não sobe o muro. Leve-a no alto, entre duas rodas grandes.',
        zone: zone0(),
        goal: R(790, 230, 180, 140),
        ball: Pt(170, 440),
        blocks: [R(560, 370, 440, 130)],
        targets: Targets(t: 4.0, n: 6, c: 90),
      ),
      // 20
      Level(
        id: 'l30',
        name: 'Orçamento curto',
        tip: 'Dois vãos largos e só \$60 para gastar.',
        ground: false,
        budget: 60,
        zone: R(40, 300, 780, 200),
        goal: R(840, 360, 150, 140),
        ball: Pt(120, 440),
        plats: [_s(0, 508, 250, 508), _s(480, 508, 560, 508), _s(790, 508, 1000, 508)],
        targets: Targets(t: 2.9, n: 3, c: 45),
      ),
      // ---------- capítulo: Carga solta ----------
      // 21
      Level(
        id: 'l19',
        name: 'Bola solta',
        tip: 'Nada pode ser preso à bola. Leve-a numa gaiola por cima do vão.',
        ground: false,
        looseBall: true,
        zone: zone0(),
        goal: R(790, 360, 180, 140),
        ball: Pt(170, 440),
        plats: [_s(0, 508, 500, 508), _s(580, 508, 1000, 508)],
        targets: Targets(t: 3.4, n: 6, c: 90),
      ),
      // 22
      Level(
        id: 'l20',
        name: 'Gaiola na subida',
        tip: 'Bola solta e uma rampa forte: a gaiola precisa segurar a bola na subida.',
        looseBall: true,
        zone: zone0(),
        goal: R(780, 210, 200, 150),
        ball: Pt(170, 440),
        blocks: [R(720, 360, 280, 140)],
        plats: [_s(520, 508, 726, 368)],
        targets: Targets(t: 2.6, n: 6, c: 90),
      ),
      // 23
      Level(
        id: 'l26',
        name: 'Lombadas',
        tip: 'Bola solta em terreno ondulado: uma gaiola aberta em cima deixa a bola pular fora.',
        looseBall: true,
        zone: zone0(),
        goal: R(800, 360, 180, 140),
        ball: Pt(170, 440),
        plats: [
          _s(430, 508, 470, 478), _s(470, 478, 510, 508),
          _s(560, 508, 600, 478), _s(600, 478, 640, 508),
          _s(690, 508, 730, 478), _s(730, 478, 770, 508),
        ],
        targets: Targets(t: 2.9, n: 6, c: 90),
      ),
      // 24
      Level(
        id: 'l22',
        name: 'Carga no túnel',
        tip: 'Bola solta, um túnel baixo e um vão logo depois: a gaiola precisa ser baixinha.',
        ground: false,
        looseBall: true,
        zone: zone0(),
        goal: R(790, 360, 180, 140),
        ball: Pt(170, 446),
        blocks: [R(420, 0, 280, 400)],
        plats: [_s(0, 508, 720, 508), _s(800, 508, 1000, 508)],
        targets: Targets(t: 2.9, n: 6, c: 90),
      ),
      // 25
      Level(
        id: 'l27',
        name: 'Ladeira íngreme',
        tip: 'Bola solta numa rampa muito inclinada. Gaiola curta e rodas fortes.',
        looseBall: true,
        zone: zone0(),
        goal: R(800, 230, 190, 140),
        ball: Pt(170, 440),
        blocks: [R(760, 370, 240, 130)],
        plats: [_s(660, 508, 766, 378)],
        targets: Targets(t: 3.0, n: 6, c: 90),
      ),
      // 26
      Level(
        id: 'l63',
        name: 'Tapa-buraco',
        tip: 'O buraco é largo e fundo demais. Empurre a caixa para dentro dele e passe por cima.',
        ground: false,
        zone: R(40, 170, 310, 230),
        goal: R(790, 260, 180, 140),
        ball: Pt(170, 340),
        blocks: [R(0, 400, 480, 160), R(720, 400, 280, 160), R(480, 500, 240, 60)],
        crates: [R(360, 300, 200, 100)],
        targets: Targets(t: 2.6, n: 6, c: 90),
      ),
      // 27
      Level(
        id: 'l28',
        name: 'Ponte de carga',
        tip: 'Um vão largo e a bola solta: ponte e gaiola na mesma fase.',
        ground: false,
        looseBall: true,
        zone: R(40, 300, 720, 200),
        goal: R(800, 360, 180, 140),
        ball: Pt(150, 440),
        plats: [_s(0, 508, 400, 508), _s(700, 508, 1000, 508)],
        targets: Targets(t: 3.3, n: 7, c: 100),
      ),
      // 28
      Level(
        id: 'l56',
        name: 'Sobe e desce',
        tip: 'Bola solta e três morros até o platô da meta.',
        looseBall: true,
        zone: R(40, 300, 260, 200),
        goal: R(860, 260, 130, 140),
        ball: Pt(160, 420),
        hills: [R(320, 420, 180, 80), R(510, 400, 180, 100), R(700, 400, 300, 100)],
        blocks: [R(850, 400, 150, 100)],
        targets: Targets(t: 4.6, n: 6, c: 90),
      ),
      // 29
      Level(
        id: 'l59',
        name: 'Salto do platô',
        tip: 'Bola solta. A área verde não alcança o outro lado do vale: desça embalado e salte com a bola junto.',
        ground: false,
        looseBall: true,
        zone: R(40, 80, 330, 170),
        goal: R(780, 260, 210, 120),
        ball: Pt(150, 150),
        blocks: [R(0, 250, 380, 250), R(600, 380, 400, 120)],
        targets: Targets(t: 2.4, n: 6, c: 90),
      ),
      // 30
      Level(
        id: 'l60',
        name: 'Grande descida',
        tip: 'Bola solta e orçamento curto: desça a ladeira, passe por baixo do teto e salte até a meta.',
        ground: false,
        looseBall: true,
        budget: 100,
        zone: R(40, 80, 300, 170),
        goal: R(800, 350, 190, 120),
        ball: Pt(150, 150),
        blocks: [R(0, 250, 340, 310), R(340, 430, 300, 130), R(760, 470, 240, 90), R(450, 0, 160, 150)],
        hills: [R(40, 250, 600, 180)],
        targets: Targets(t: 2.1, n: 6, c: 90),
      ),
      // ---------- capítulo: Gravidade ----------
      // 31
      Level(
        id: 'l13',
        name: 'Ladeira',
        tip: 'Nesta fase não há motor. Use a rampa: o que rola lá de cima empurra a bola.',
        zone: R(40, 140, 400, 190),
        goal: R(520, 360, 220, 140),
        ball: Pt(390, 312),
        plats: [_s(40, 220, 330, 340), _s(330, 340, 430, 340)],
        allowed: ['rod', 'water', 'free', 'magN', 'magS'],
        targets: Targets(t: 4.6, n: 1, c: 15),
      ),
      // 32
      Level(
        id: 'l2',
        name: 'Descida',
        tip: 'Sem motor. A bola desce a ladeira sozinha, mas para no degrau do fim. Uma roda grande rola por cima dele.',
        zone: R(40, 120, 300, 180),
        goal: R(800, 330, 180, 140),
        ball: Pt(170, 290),
        plats: [_s(0, 250, 620, 508)],
        blocks: [R(700, 480, 300, 20)],
        allowed: _noMotor,
        targets: Targets(t: 4.9, n: 1, c: 15),
      ),
      // 33
      Level(
        id: 'l51',
        name: 'Ladeira abaixo',
        tip: 'Só barras. A bola sai rolando do poleiro e cai seca no chão: monte uma rampa firme para ela descer embalada até a meta.',
        allowed: ['rod'],
        zone: R(40, 120, 330, 380),
        goal: R(680, 380, 200, 120),
        ball: Pt(75, 160),
        plats: [_s(55, 190, 150, 200)],
        targets: Targets(t: 5, n: 3, c: 30),
      ),
      // 34
      Level(
        id: 'l15',
        name: 'Dominó',
        tip: 'Sem motor. A bola está fora da área verde: derrube algo em cima dela.',
        ground: false,
        zone: R(40, 150, 220, 350),
        goal: R(470, 400, 420, 155),
        ball: Pt(300, 478),
        plats: [_s(0, 508, 330, 508), _s(330, 508, 560, 545), _s(560, 545, 1000, 556)],
        allowed: _noMotor,
        targets: Targets(t: 4.6, n: 2, c: 25),
      ),
      // 35
      Level(
        id: 'l16',
        name: 'Freio',
        tip: 'A bola desce rápido demais e passa por cima do buraco. Construa algo para ela bater.',
        ground: false,
        zone: R(660, 260, 200, 240),
        goal: R(600, 500, 50, 60),
        ball: Pt(64, 106),
        plats: [_s(40, 130, 420, 508), _s(420, 508, 592, 508), _s(658, 508, 860, 508)],
        blocks: [R(590, 560, 70, 40)],
        allowed: _noMotor,
        targets: Targets(t: 3.6, n: 3, c: 30),
      ),
      // 36
      Level(
        id: 'l52',
        name: 'Zigue-zague',
        tip: 'Só barras. A bola desce a prateleira para a direita, mas a meta está embaixo dela, à esquerda.',
        allowed: ['rod'],
        zone: R(640, 60, 340, 440),
        goal: R(220, 400, 200, 100),
        ball: Pt(150, 228),
        plats: [_s(120, 240, 700, 330)],
        targets: Targets(t: 9.5, n: 3, c: 30),
      ),
      // 37
      Level(
        id: 'l17',
        name: 'Defletor',
        tip: 'A bola voa para a direita, mas a meta fica embaixo, à esquerda. Faça um anteparo.',
        ground: false,
        zone: R(480, 220, 220, 280),
        goal: R(30, 400, 200, 140),
        ball: Pt(64, 126),
        plats: [_s(40, 150, 420, 300), _s(0, 548, 720, 508)],
        allowed: _noMotor,
        targets: Targets(t: 6.0, n: 3, c: 30),
      ),
      // 38
      Level(
        id: 'l55',
        name: 'Calha',
        tip: 'Sem motor. A bola voa do platô e cai antes do pedestal da meta. Pegue-a no ar com uma calha que desça até lá em cima.',
        allowed: _noMotor,
        zone: R(380, 200, 240, 300),
        goal: R(620, 300, 110, 100),
        ball: Pt(30, 75),
        blocks: [R(0, 300, 330, 200), R(620, 400, 110, 100)],
        hills: [R(-330, 100, 660, 200)],
        targets: Targets(t: 3.5, n: 4, c: 40),
      ),
      // 39
      Level(
        id: 'l21',
        name: 'Catapulta',
        tip: 'Sem motor. Algo pesado caindo na ponta alta da gangorra lança a bola para a prateleira.',
        zone: R(200, 40, 220, 220),
        goal: R(850, 210, 140, 130),
        ball: Pt(670, 462),
        blocks: [R(850, 340, 150, 160)],
        seesaws: [_s(300, 400, 700, 490)],
        allowed: _noMotor,
        targets: Targets(t: 2.0, n: 3, c: 40),
      ),
      // 40
      Level(
        id: 'l54',
        name: 'Trampolim',
        tip: 'Sem motor. Um calço barra a bola antes do buraco. Apoie uma rampa nele para ela voar até o outro lado.',
        allowed: _noMotor,
        ground: false,
        zone: R(420, 330, 270, 170),
        goal: R(800, 380, 180, 120),
        ball: Pt(205, 20),
        hills: [R(-200, 40, 760, 460)],
        blocks: [R(0, 500, 690, 60), R(750, 500, 250, 60), R(650, 470, 40, 30)],
        targets: Targets(t: 5.4, n: 1, c: 10),
      ),
      // 41
      Level(
        id: 'l29',
        name: 'Ponte levadiça',
        tip: 'Sem motor. A porta segura a bola por 2 s: faça algo tombar sobre o vão antes.',
        ground: false,
        zone: R(330, 120, 140, 380),
        goal: R(640, 360, 340, 140),
        ball: Pt(80, 376),
        plats: [_s(40, 400, 420, 508), _s(420, 508, 450, 508), _s(650, 508, 1000, 508)],
        doors: [R(150, 300, 20, 110)],
        allowed: _noMotor,
        targets: Targets(t: 12.0, n: 1, c: 10),
      ),
      // ---------- capítulo: Cenário vivo ----------
      // 42
      Level(
        id: 'l6',
        name: 'Gangorra',
        tip: 'Passe do eixo e a gangorra vira uma ponte até o degrau.',
        zone: zone0(),
        goal: R(800, 300, 190, 140),
        ball: Pt(170, 440),
        blocks: [R(780, 440, 220, 60)],
        seesaws: [_s(400, 493, 800, 385)],
        targets: Targets(t: 2.0, n: 1, c: 25),
      ),
      // 43
      Level(
        id: 'l53',
        name: 'Caixa no botão',
        tip: 'O botão está no fundo de um buraco estreito. Empurre a caixa para dentro dele.',
        ground: false,
        zone: zone0(),
        goal: R(790, 360, 180, 140),
        ball: Pt(170, 440),
        blocks: [R(0, 500, 560, 60), R(620, 500, 380, 60), R(560, 550, 60, 10)],
        crates: [R(460, 450, 50, 50)],
        buttons: [Pt(590, 550)],
        doors: [R(680, 330, 30, 170)],
        targets: Targets(t: 2.8, n: 1, c: 25),
      ),
      // 44
      Level(
        id: 'l5',
        name: 'Elevador',
        tip: 'O elevador para 20 cm abaixo do topo do bloco. Uma roda sozinha não sobe esse degrau; duas rodas ligadas sobem.',
        zone: zone0(),
        goal: R(790, 150, 190, 130),
        ball: Pt(170, 440),
        blocks: [R(760, 280, 240, 220)],
        lifts: [Lift(Pt(640, 508), Pt(640, 308), 220, 3)],
        targets: Targets(t: 8.3, n: 5, c: 80),
      ),
      // 45
      Level(
        id: 'l31',
        name: 'Elevador e túnel',
        tip: 'No alto do bloco o teto é baixo: só passa uma engenhoca pequena.',
        zone: zone0(),
        goal: R(790, 215, 200, 85),
        ball: Pt(170, 440),
        blocks: [R(760, 300, 240, 200), R(700, 0, 300, 215)],
        lifts: [Lift(Pt(640, 508), Pt(640, 308), 220, 3)],
        targets: Targets(t: 4.5, n: 1, c: 25),
      ),
      // 46
      Level(
        id: 'l33',
        name: 'Na hora certa',
        tip: 'O elevador tem seu ritmo. Chegue quando ele estiver embaixo: o tamanho da roda muda a velocidade.',
        zone: zone0(),
        goal: R(790, 170, 190, 130),
        ball: Pt(170, 440),
        blocks: [R(760, 300, 240, 200)],
        lifts: [Lift(Pt(640, 508), Pt(640, 308), 220, 2.4)],
        targets: Targets(t: 5.2, n: 1, c: 25),
      ),
      // 47
      Level(
        id: 'l32',
        name: 'Gangorra dupla',
        tip: 'Duas gangorras seguidas sobre o vazio. Devagar, elas não viram a tempo.',
        ground: false,
        zone: R(40, 270, 260, 230),
        goal: R(840, 300, 150, 140),
        ball: Pt(150, 440),
        plats: [_s(0, 508, 320, 508)],
        blocks: [R(830, 440, 170, 60)],
        seesaws: [_s(300, 493, 600, 430), _s(600, 470, 860, 440)],
        targets: Targets(t: 5.0, n: 1, c: 25),
      ),
      // 48
      Level(
        id: 'l35',
        name: 'Elevador e vale',
        tip: 'Lá em cima ainda há um vão para atravessar.',
        zone: zone0(),
        goal: R(870, 170, 120, 130),
        ball: Pt(170, 440),
        blocks: [R(760, 300, 60, 200), R(940, 300, 60, 200)],
        lifts: [Lift(Pt(640, 508), Pt(640, 308), 220, 3)],
        targets: Targets(t: 4.7, n: 1, c: 25),
      ),
      // 49
      Level(
        id: 'l34',
        name: 'Dois elevadores',
        tip: 'Um elevador leva ao primeiro degrau, o outro ao segundo. Eles não andam juntos.',
        zone: zone0(),
        goal: R(870, 110, 120, 140),
        ball: Pt(170, 440),
        blocks: [R(600, 400, 120, 100), R(860, 250, 140, 250)],
        lifts: [Lift(Pt(510, 508), Pt(510, 408), 180, 3), Lift(Pt(790, 408), Pt(790, 258), 140, 4.5)],
        targets: Targets(t: 4.6, n: 1, c: 25),
      ),
      // 50
      Level(
        id: 'l36',
        name: 'Botão distante',
        tip: 'O botão fica atrás da área verde. Uma engenhoca vai apertá-lo enquanto outra leva a bola.',
        zone: R(150, 270, 250, 230),
        goal: R(790, 360, 180, 140),
        ball: Pt(330, 440),
        doors: [R(620, 300, 30, 200)],
        buttons: [Pt(60, 500)],
        targets: Targets(t: 1.8, n: 3, c: 55),
      ),
      // 51
      Level(
        id: 'l65',
        name: 'Antena',
        tip: 'O botão está no alto, embaixo da plataforma. Algo na engenhoca precisa alcançá-lo.',
        zone: zone0(),
        goal: R(855, 360, 135, 140),
        ball: Pt(170, 440),
        doors: [R(810, 290, 30, 210)],
        buttons: [Pt(520, 330)],
        plats: [_s(480, 290, 560, 290)],
        blocks: [R(800, 0, 50, 286)],
        targets: Targets(t: 3.0, n: 7, c: 100),
      ),
      // ---------- capítulo: Ímãs e braços ----------
      // 52
      Level(
        id: 'l41',
        name: 'Atração',
        tip: 'Sem motor. O ímã fixo é sul: um ímã norte na engenhoca é puxado até ele.',
        zone: R(300, 300, 250, 200),
        goal: R(480, 360, 200, 140),
        ball: Pt(420, 478),
        magnets: [FixedMag(700, 478, 'S')],
        allowed: _noMotor,
        targets: Targets(t: 5.1, n: 3, c: 55),
      ),
      // 53
      Level(
        id: 'l42',
        name: 'Repulsão',
        tip: 'Sem motor. O ímã fixo atrás é norte: norte empurra norte.',
        zone: R(80, 300, 250, 200),
        goal: R(380, 360, 220, 140),
        ball: Pt(200, 478),
        magnets: [FixedMag(40, 478, 'N')],
        allowed: _noMotor,
        targets: Targets(t: 4.4, n: 3, c: 55),
      ),
      // 54
      Level(
        id: 'l4',
        name: 'Campo magnético',
        tip: 'O calombo é alto demais para qualquer roda. Um ímã norte na frente da engenhoca é puxado pelo ímã fixo sul e ajuda a subir.',
        zone: zone0(),
        goal: R(790, 360, 180, 140),
        ball: Pt(170, 440),
        blocks: [R(560, 440, 40, 60)],
        magnets: [FixedMag(700, 330, 'S')],
        targets: Targets(t: 3.0, n: 3, c: 65),
      ),
      // 55
      Level(
        id: 'l43',
        name: 'Corrida de ímãs',
        tip: 'Sem motor. Um ímã atrás empurra, outro na frente puxa: use os dois.',
        zone: R(80, 300, 200, 200),
        goal: R(520, 360, 200, 140),
        ball: Pt(180, 478),
        magnets: [FixedMag(40, 478, 'N'), FixedMag(740, 478, 'S')],
        allowed: _noMotor,
        targets: Targets(t: 10.7, n: 5, c: 95),
      ),
      // 56
      Level(
        id: 'l44',
        name: 'Ímã e gaiola',
        tip: 'Sem motor e com a bola solta: uma gaiola puxada pelo ímã.',
        looseBall: true,
        zone: R(300, 300, 260, 200),
        goal: R(440, 360, 200, 140),
        ball: Pt(420, 478),
        magnets: [FixedMag(660, 470, 'S')],
        allowed: _noMotor,
        targets: Targets(t: 2.5, n: 7, c: 100),
      ),
      // 57
      Level(
        id: 'l45',
        name: 'Guindaste',
        tip: 'A meta fica numa prateleira. Uma roda com motor presa numa armação gira um braço com a bola na ponta.',
        zone: R(40, 200, 360, 300),
        goal: R(380, 150, 120, 130),
        ball: Pt(150, 230),
        blocks: [R(380, 280, 200, 220)],
        targets: Targets(t: 0.9, n: 6, c: 75),
      ),
      // 58
      Level(
        id: 'l66',
        name: 'Roda-gigante',
        tip: 'A meta fica acima da área verde. Uma barra presa em dois pontos da borda da roda gira junto com ela.',
        zone: zone0(),
        goal: R(100, 150, 200, 115),
        ball: Pt(170, 440),
        targets: Targets(t: 0.7, n: 6, c: 75),
      ),
      // 59
      Level(
        id: 'l46',
        name: 'Por cima do muro',
        tip: 'A meta fica atrás de um muro que nenhum carro sobe. Gire a bola por cima dele com um guindaste.',
        zone: R(40, 120, 360, 380),
        goal: R(425, 330, 140, 170),
        ball: Pt(160, 400),
        blocks: [R(400, 370, 15, 130)],
        targets: Targets(t: 2.5, n: 6, c: 75),
      ),
      // 60
      Level(
        id: 'l47',
        name: 'Guindaste alto',
        tip: 'Prateleira mais alta: o guindaste precisa de uma armação mais alta.',
        zone: R(40, 120, 360, 380),
        goal: R(400, 40, 140, 140),
        ball: Pt(120, 150),
        blocks: [R(400, 180, 200, 320)],
        targets: Targets(t: 3.5, n: 6, c: 75),
      ),
      // ---------- capítulo: Mestre de obras ----------
      // 61
      Level(
        id: 'l12',
        name: 'Travessia',
        tip: 'Túnel, fosso e uma porta. O botão fica lá atrás, dentro da área verde.',
        ground: false,
        zone: R(40, 270, 330, 230),
        goal: R(790, 360, 180, 140),
        ball: Pt(250, 440),
        plats: [_s(0, 508, 600, 508), _s(740, 508, 1000, 508)],
        blocks: [R(380, 0, 200, 410)], // passagem baixa de 90 px
        buttons: [Pt(50, 500)],
        doors: [R(750, 300, 30, 200)],
        targets: Targets(t: 2.8, n: 6, c: 95),
      ),
      // 62
      Level(
        id: 'l37',
        name: 'Elevador com carga',
        tip: 'Bola solta no elevador: a gaiola precisa caber nele.',
        looseBall: true,
        zone: zone0(),
        goal: R(790, 170, 190, 130),
        ball: Pt(170, 440),
        blocks: [R(760, 300, 240, 200)],
        lifts: [Lift(Pt(640, 508), Pt(640, 308), 220, 3)],
        targets: Targets(t: 4.6, n: 6, c: 90),
      ),
      // 63
      Level(
        id: 'l38',
        name: 'Carga na gangorra',
        tip: 'Bola solta na gangorra: passe do eixo sem deixar a bola cair.',
        looseBall: true,
        zone: zone0(),
        goal: R(800, 300, 190, 140),
        ball: Pt(170, 440),
        blocks: [R(780, 440, 220, 60)],
        seesaws: [_s(400, 493, 800, 385)],
        targets: Targets(t: 2.6, n: 6, c: 90),
      ),
      // 64
      Level(
        id: 'l39',
        name: 'Botão e elevador',
        tip: 'A porta no alto só abre com o botão lá atrás, e o elevador tem seu ritmo.',
        zone: R(150, 270, 250, 230),
        goal: R(870, 170, 120, 130),
        ball: Pt(330, 440),
        blocks: [R(760, 300, 240, 200)],
        lifts: [Lift(Pt(640, 508), Pt(640, 308), 220, 2.6)],
        doors: [R(840, 150, 25, 150)],
        buttons: [Pt(60, 500)],
        targets: Targets(t: 10.4, n: 3, c: 55),
      ),
      // 65
      Level(
        id: 'l48',
        name: 'Guindaste e botão',
        tip: 'Uma porta fica no caminho do braço. O botão lá atrás abre.',
        zone: R(100, 200, 300, 300),
        goal: R(380, 150, 120, 130),
        ball: Pt(150, 230),
        blocks: [R(380, 280, 200, 220)],
        doors: [R(355, 40, 20, 170)],
        buttons: [Pt(40, 500)],
        targets: Targets(t: 0.9, n: 8, c: 105),
      ),
      // 66
      Level(
        id: 'l40',
        name: 'Hora do rush',
        tip: 'Botão atrás, elevador, porta e bola solta: tudo ao mesmo tempo.',
        looseBall: true,
        zone: R(150, 270, 250, 230),
        goal: R(870, 170, 120, 130),
        ball: Pt(300, 440),
        blocks: [R(760, 300, 240, 200)],
        lifts: [Lift(Pt(630, 508), Pt(630, 308), 260, 3.2)],
        doors: [R(840, 150, 25, 150)],
        buttons: [Pt(60, 500)],
        targets: Targets(t: 5.0, n: 8, c: 120),
      ),
      // 67
      Level(
        id: 'l49',
        name: 'Mestre de obras',
        tip: 'Ponte, elevador e uma porta com botão atrás: junte tudo.',
        ground: false,
        zone: R(100, 300, 470, 200),
        goal: R(870, 170, 120, 130),
        ball: Pt(330, 440),
        plats: [_s(0, 508, 440, 508)],
        blocks: [R(760, 300, 240, 200)],
        lifts: [Lift(Pt(650, 508), Pt(650, 308), 200, 3.2)],
        doors: [R(840, 150, 25, 150)],
        buttons: [Pt(40, 500)],
        targets: Targets(t: 4.5, n: 4, c: 65),
      ),
      // 68
      Level(
        id: 'l50',
        name: 'Grande final',
        tip: 'Ponte, elevador, porta com botão, bola solta e orçamento curto. Boa sorte!',
        ground: false,
        looseBall: true,
        budget: 160,
        zone: R(100, 300, 470, 200),
        goal: R(870, 170, 120, 130),
        ball: Pt(330, 440),
        plats: [_s(0, 508, 440, 508)],
        blocks: [R(760, 300, 240, 200)],
        lifts: [Lift(Pt(650, 508), Pt(650, 308), 200, 3.6)],
        doors: [R(840, 150, 25, 150)],
        buttons: [Pt(40, 500)],
        targets: Targets(t: 4.0, n: 9, c: 130),
      ),
      // 69
      Level(
        id: 'l68',
        name: 'Obra-prima',
        tip: 'Morro, gangorra, elevador e a porta com o botão lá atrás, com a bola solta e orçamento curto. A última obra.',
        ground: false,
        looseBall: true,
        budget: 130,
        zone: R(70, 330, 230, 170),
        goal: R(870, 170, 120, 130),
        ball: Pt(185, 440),
        plats: [_s(0, 508, 430, 508)],
        hills: [R(300, 458, 120, 50)],
        seesaws: [_s(440, 500, 560, 500)],
        blocks: [R(760, 300, 240, 200)],
        lifts: [Lift(Pt(650, 508), Pt(650, 308), 200, 3.6)],
        doors: [R(840, 150, 25, 150)],
        buttons: [Pt(25, 500)],
        targets: Targets(t: 9.0, n: 8, c: 120),
      ),
      // 70
      Level(
        id: 'l69',
        name: 'Escadaria',
        tip: 'Dois elevadores, um depois do outro, e a bola solta: a gaiola precisa caber nos dois.',
        looseBall: true, zone: R(40, 330, 240, 170), goal: R(830, 60, 160, 140), ball: Pt(160, 440), blocks: [R(560, 340, 180, 160), R(780, 200, 220, 300)], lifts: [Lift(Pt(440, 508), Pt(440, 348), 200, 0), Lift(Pt(670, 340), Pt(670, 208), 200, 1.5)],
        targets: Targets(t: 2.5, n: 6, c: 90),
      ),
      // 71
      Level(
        id: 'l70',
        name: 'Poço com teto',
        tip: 'O elevador afunda no poço e sobe; logo depois, um teto baixo. Nem alto demais, nem pequeno demais.',
        looseBall: true, zone: R(40, 330, 240, 170), goal: R(830, 360, 160, 140), ball: Pt(160, 440), lifts: [Lift(Pt(520, 508), Pt(520, 340), 240, 1.5)], blocks: [R(660, 0, 140, 380)],
        targets: Targets(t: 4.4, n: 6, c: 90),
      ),
      // 72
      Level(
        id: 'l71',
        name: 'Ilhas com teto',
        tip: 'Vãos no chão e um teto baixo em cima: rodas grandes passam os vãos, mas batem no teto.',
        ground: false, zone: R(40, 330, 240, 170), goal: R(840, 360, 150, 140), ball: Pt(160, 450), plats: [_s(0, 508, 300, 508), _s(380, 508, 520, 508), _s(600, 508, 1000, 508)], blocks: [R(300, 0, 400, 390)],
        targets: Targets(t: 2.2, n: 5, c: 80),
      ),
      // 73
      Level(
        id: 'l72',
        name: 'Morro com teto',
        tip: 'Um morro comprido embaixo de um teto: a engenhoca precisa subir sem raspar em cima.',
        zone: R(40, 330, 240, 170), goal: R(830, 360, 160, 140), ball: Pt(160, 470), blocks: [R(330, 0, 440, 355)], hills: [R(420, 450, 260, 50)],
        targets: Targets(t: 2.1, n: 5, c: 80),
      ),
      // 74
      Level(
        id: 'l73',
        name: 'Morros e teto',
        tip: 'Três morros e um teto baixo, com a bola solta: a gaiola sobe e desce sem raspar.',
        looseBall: true, zone: R(40, 330, 240, 170), goal: R(840, 360, 150, 140), ball: Pt(160, 440), hills: [R(320, 450, 140, 50), R(480, 450, 140, 50), R(640, 450, 140, 50)], blocks: [R(300, 0, 500, 345)],
        targets: Targets(t: 4.1, n: 6, c: 90),
      ),
      // 75
      Level(
        id: 'l74',
        name: 'Elevador com teto',
        tip: 'O elevador sobe até a borda, mas há um teto no caminho até ele.',
        zone: R(40, 330, 240, 170), goal: R(830, 230, 160, 140), ball: Pt(160, 440), blocks: [R(330, 0, 300, 170), R(720, 370, 280, 130)], lifts: [Lift(Pt(520, 508), Pt(520, 378), 180, 0.5)],
        targets: Targets(t: 4.2, n: 6, c: 90),
      ),
      // 76
      Level(
        id: 'l75',
        name: 'Teto baixo',
        tip: 'Um túnel baixo com um calombo no meio: só passa o que for bem baixinho.',
        zone: R(40, 330, 240, 170), goal: R(830, 360, 160, 140), ball: Pt(160, 470), blocks: [R(340, 0, 420, 410)], hills: [R(470, 470, 160, 30)],
        targets: Targets(t: 2.7, n: 5, c: 80),
      ),
      // 77
      Level(
        id: 'l76',
        name: 'Duas balsas',
        tip: 'Duas balsas andando de lado, cada uma no seu ritmo, e a bola solta.',
        looseBall: true, ground: false, zone: R(40, 330, 220, 170), goal: R(860, 360, 130, 140), ball: Pt(150, 440), plats: [_s(0, 508, 260, 508), _s(560, 508, 600, 508), _s(880, 508, 1000, 508)], lifts: [Lift(Pt(330, 508), Pt(490, 508), 120, 0.5), Lift(Pt(660, 508), Pt(820, 508), 120, 1)],
        targets: Targets(t: 3.4, n: 6, c: 90),
      ),
      // 78
      Level(
        id: 'l77',
        name: 'Gangorra tripla',
        tip: 'Três gangorras seguidas sobre o vazio. Cada uma balança de um jeito.',
        ground: false, zone: R(40, 330, 240, 170), goal: R(860, 360, 130, 140), ball: Pt(160, 440), plats: [_s(0, 508, 290, 508), _s(850, 508, 1000, 508)], seesaws: [_s(300, 500, 470, 500), _s(480, 500, 650, 500), _s(660, 500, 840, 500)],
        targets: Targets(t: 3.5, n: 6, c: 90),
      ),
      // 79
      Level(
        id: 'l78',
        name: 'Balsa',
        tip: 'Uma balsa atravessa o vão de lado. Chegue na hora certa, com a bola solta.',
        looseBall: true, ground: false, zone: R(40, 330, 240, 170), goal: R(830, 360, 160, 140), ball: Pt(160, 440), plats: [_s(0, 508, 300, 508), _s(720, 508, 1000, 508)], lifts: [Lift(Pt(390, 508), Pt(630, 508), 160, 1)],
        targets: Targets(t: 3.4, n: 6, c: 90),
      ),
      // 80
      Level(
        id: 'l79',
        name: 'Balsa e porta',
        tip: 'A porta só abre com o botão lá atrás, e a balsa não espera.',
        ground: false, looseBall: true, zone: R(40, 330, 300, 170), goal: R(870, 360, 120, 140), ball: Pt(240, 440), plats: [_s(0, 508, 350, 508), _s(740, 508, 1000, 508)], lifts: [Lift(Pt(430, 508), Pt(650, 508), 160, 0.5)], doors: [R(840, 340, 25, 160)], buttons: [Pt(-10, 500)],
        targets: Targets(t: 2.2, n: 8, c: 120),
      ),
      // 81
      Level(
        id: 'l80',
        name: 'Ilhas',
        tip: 'Ilhas com vãos largos e a bola solta: rodas pequenas caem.',
        ground: false, looseBall: true, zone: R(40, 330, 240, 170), goal: R(840, 360, 150, 140), ball: Pt(160, 440), plats: [_s(0, 508, 300, 508), _s(410, 508, 480, 508), _s(590, 508, 660, 508), _s(770, 508, 1000, 508)],
        targets: Targets(t: 3.1, n: 6, c: 90),
      ),
      // 82
      Level(
        id: 'l81',
        name: 'Cabo de guerra',
        tip: 'Sem motor. Dois ímãs norte, um em cada ponta: a engenhoca para onde as forças se igualam.',
        zone: R(80, 300, 200, 200), goal: R(420, 380, 80, 120), ball: Pt(180, 472), magnets: [FixedMag(40, 472, 'N'), FixedMag(760, 472, 'N')], allowed: _noMotor,
        targets: Targets(t: 5.6, n: 3, c: 55),
      ),
      // 83
      Level(
        id: 'l82',
        name: 'Balança de ímãs',
        tip: 'Sem motor. Um ímã atrás e dois na frente: o ponto de equilíbrio não fica no meio.',
        zone: R(80, 300, 160, 200), goal: R(340, 380, 70, 120), ball: Pt(160, 472), magnets: [FixedMag(40, 472, 'N'), FixedMag(700, 472, 'N'), FixedMag(760, 472, 'N')], allowed: _noMotor,
        targets: Targets(t: 3.6, n: 3, c: 55),
      ),
      // 84
      Level(
        id: 'l83',
        name: 'Muralha',
        tip: 'Uma muralha alta entre a bola e a meta: passe por cima.',
        zone: R(100, 200, 330, 300), goal: R(500, 360, 200, 140), ball: Pt(170, 440), blocks: [R(440, 300, 40, 200)],
        targets: Targets(t: 3.1, n: 6, c: 75),
      ),
      // 85
      Level(
        id: 'l84',
        name: 'Caixa, botão e elevador',
        tip: 'A porta lá em cima abre com o botão perto do elevador. A caixa está no caminho.',
        looseBall: true, zone: R(40, 330, 240, 170), goal: R(830, 160, 160, 140), ball: Pt(160, 440), blocks: [R(780, 300, 220, 200)], crates: [R(380, 440, 60, 60)], buttons: [Pt(700, 500)], doors: [R(780, 140, 25, 160)], lifts: [Lift(Pt(670, 508), Pt(670, 308), 180, 1)],
        targets: Targets(t: 5.8, n: 6, c: 90),
      ),
      // 86
      Level(
        id: 'l85',
        name: 'Degrau e porta',
        tip: 'Um degrau alto e uma porta com o botão lá atrás.',
        zone: R(70, 330, 260, 170), goal: R(800, 250, 180, 140), ball: Pt(200, 440), blocks: [R(560, 390, 440, 110)], doors: [R(760, 220, 25, 170)], buttons: [Pt(25, 500)],
        targets: Targets(t: 4.4, n: 7, c: 110),
      ),
      // 87
      Level(
        id: 'l86',
        name: 'Ponte de gangorras',
        tip: 'Duas gangorras seguidas sobre o vazio: a primeira vira, a segunda também.',
        ground: false, zone: R(40, 330, 240, 170), goal: R(830, 360, 160, 140), ball: Pt(160, 440), plats: [_s(0, 508, 300, 508), _s(780, 508, 1000, 508)], seesaws: [_s(310, 500, 530, 500), _s(550, 500, 770, 500)],
        targets: Targets(t: 3.2, n: 6, c: 90),
      ),
      // 88
      Level(
        id: 'l87',
        name: 'Portão-relógio',
        tip: 'A porta no alto abre e fecha sozinha. O elevador tem o seu ritmo: combine os dois.',
        looseBall: true, zone: R(40, 330, 240, 170), goal: R(870, 160, 120, 140), ball: Pt(160, 440), blocks: [R(760, 300, 240, 200)], lifts: [Lift(Pt(650, 508), Pt(650, 308), 200, 1)], doors: [R(840, 140, 25, 160)],
        targets: Targets(t: 11.1, n: 6, c: 90),
      ),
      // 89
      Level(
        id: 'l88',
        name: 'Gangorra e porta',
        tip: 'Uma gangorra longa sobre o vazio e uma porta com o botão lá atrás.',
        ground: false, looseBall: true, zone: R(70, 330, 260, 170), goal: R(860, 360, 130, 140), ball: Pt(200, 440), plats: [_s(0, 508, 350, 508), _s(700, 508, 1000, 508)], seesaws: [_s(360, 500, 690, 500)], doors: [R(830, 340, 25, 160)], buttons: [Pt(25, 500)],
        targets: Targets(t: 4.8, n: 8, c: 120),
      ),
      // 90
      Level(
        id: 'l89',
        name: 'Muralha com teto',
        tip: 'A muralha de novo, mas agora com um teto: o braço não pode subir muito.',
        zone: R(100, 200, 330, 300), goal: R(500, 360, 200, 140), ball: Pt(170, 440), blocks: [R(440, 300, 40, 200), R(100, 0, 500, 150)],
        targets: Targets(t: 10.1, n: 6, c: 75),
      ),
      // 91
      Level(
        id: 'l101',
        name: 'Freio motor',
        tip: 'Uma ladeira comprida e, no fim, a meta dentro do vão. Rápido demais, a bola pula por cima.',
        ground: false,
        zone: R(0, -30, 310, 230),
        goal: R(590, 480, 180, 140),
        ball: Pt(130, 40),
        plats: [_s(0, 20, 720, 440), _s(780, 480, 920, 560)],
        targets: Targets(t: 5.5, n: 1, c: 25),
      ),
      // 92
      Level(
        id: 'l102',
        name: 'Meta nas alturas',
        tip: 'A meta flutua lá no alto, longe da área verde. Basta a bola caber inteira nela por um instante.',
        zone: zone0(),
        goal: R(790, 120, 180, 70),
        ball: Pt(260, 380),
        allowed: ['rod', 'water', 'cw', 'ccw'],
        targets: Targets(t: 3.3, n: 7, c: 115),
      ),
      // 93
      Level(
        id: 'l103',
        name: 'Basquete',
        tip: 'Arremesse a bola na cesta pelo funil. A tampa lá em cima sobe e desce.',
        zone: zone0(),
        goal: R(800, 200, 80, 300),
        ball: Pt(170, 440),
        blocks: [R(700, 200, 100, 300), R(880, 200, 100, 300)],
        plats: [_s(740, 100, 800, 200), _s(940, 100, 880, 200)],
        lifts: [Lift(Pt(840, 100), Pt(840, 0), 160)],
        targets: Targets(t: 1.9, n: 8, c: 75),
      ),
      // 94
      Level(
        id: 'l90',
        name: 'Ilhas e elevador',
        tip: 'Uma ilha no meio do vazio e o elevador até o alto, com a bola solta.',
        ground: false, looseBall: true, zone: R(40, 330, 240, 170), goal: R(860, 160, 130, 140), ball: Pt(160, 440), plats: [_s(0, 508, 300, 508), _s(370, 508, 520, 508)], blocks: [R(760, 300, 240, 200)], lifts: [Lift(Pt(650, 508), Pt(650, 308), 200, 2)],
        targets: Targets(t: 4.6, n: 6, c: 90),
      ),
      // 95
      Level(
        id: 'l91',
        name: 'Escadaria e porta',
        tip: 'Dois elevadores e, lá no alto, uma porta com o botão lá atrás.',
        looseBall: true, zone: R(70, 330, 240, 170), goal: R(870, 60, 120, 140), ball: Pt(200, 440), blocks: [R(560, 340, 180, 160), R(780, 200, 220, 300)], lifts: [Lift(Pt(440, 508), Pt(440, 348), 200, 0), Lift(Pt(670, 340), Pt(670, 208), 200, 1)], doors: [R(840, 40, 25, 160)], buttons: [Pt(25, 500)],
        targets: Targets(t: 4.1, n: 8, c: 120),
      ),
      // 96
      Level(
        id: 'l92',
        name: 'Gangorra e elevador',
        tip: 'Uma gangorra sobre o vazio leva até o elevador.',
        looseBall: true, ground: false, zone: R(40, 330, 240, 170), goal: R(860, 160, 130, 140), ball: Pt(160, 440), plats: [_s(0, 508, 300, 508)], seesaws: [_s(310, 500, 530, 500)], blocks: [R(760, 300, 240, 200)], lifts: [Lift(Pt(650, 508), Pt(650, 308), 200, 1)],
        targets: Targets(t: 6.4, n: 6, c: 90),
      ),
      // 97
      Level(
        id: 'l93',
        name: 'Balsa e elevador',
        tip: 'A balsa leva até o elevador; o elevador leva até a meta.',
        ground: false, looseBall: true, zone: R(40, 330, 240, 170), goal: R(870, 160, 120, 140), ball: Pt(160, 440), plats: [_s(0, 508, 290, 508)], blocks: [R(760, 300, 240, 200)], lifts: [Lift(Pt(360, 508), Pt(520, 508), 120, 0.5), Lift(Pt(660, 508), Pt(660, 308), 180, 1)],
        targets: Targets(t: 6.3, n: 6, c: 90),
      ),
      // 98
      Level(
        id: 'l94',
        name: 'Duas balsas e porta',
        tip: 'Duas balsas fora de ritmo e uma porta com o botão lá atrás.',
        ground: false, looseBall: true, zone: R(40, 330, 300, 170), goal: R(890, 360, 100, 140), ball: Pt(240, 440), plats: [_s(0, 508, 340, 508), _s(620, 508, 660, 508), _s(920, 508, 1000, 508)], lifts: [Lift(Pt(410, 508), Pt(550, 508), 120, 0.5), Lift(Pt(720, 508), Pt(860, 508), 120, 0.5)], doors: [R(870, 340, 20, 160)], buttons: [Pt(-10, 500)],
        targets: Targets(t: 4.3, n: 8, c: 120),
      ),
      // 99
      Level(
        id: 'l95',
        name: 'Ilhas e balsa',
        tip: 'Uma ilha pequena e, depois, uma balsa: pule para ela na hora certa.',
        ground: false, looseBall: true, zone: R(40, 330, 240, 170), goal: R(860, 360, 130, 140), ball: Pt(160, 440), plats: [_s(0, 508, 290, 508), _s(380, 508, 480, 508), _s(860, 508, 1000, 508)], lifts: [Lift(Pt(560, 508), Pt(780, 508), 140, 1)],
        targets: Targets(t: 3.4, n: 6, c: 90),
      ),
      // 100
      Level(
        id: 'l96',
        name: 'Escadaria tripla',
        tip: 'Três elevadores, cada um mais estreito e mais alto que o anterior.',
        looseBall: true, zone: R(40, 330, 220, 170), goal: R(880, 40, 110, 120), ball: Pt(150, 440), blocks: [R(450, 380, 140, 120), R(680, 260, 140, 240), R(880, 160, 120, 340)], lifts: [Lift(Pt(360, 508), Pt(360, 388), 160, 0), Lift(Pt(635, 380), Pt(635, 268), 80, 1), Lift(Pt(850, 260), Pt(850, 168), 60, 1.5)],
        targets: Targets(t: 5.0, n: 6, c: 90),
      ),
      // 101
      Level(
        id: 'l97',
        name: 'Morro e balsa',
        tip: 'Suba o morro e desça direto na balsa, com a bola solta.',
        ground: false, looseBall: true, zone: R(40, 330, 220, 170), goal: R(840, 360, 150, 140), ball: Pt(150, 440), plats: [_s(0, 508, 420, 508), _s(760, 508, 1000, 508)], hills: [R(270, 460, 140, 48)], lifts: [Lift(Pt(500, 508), Pt(680, 508), 140, 1)],
        targets: Targets(t: 4.4, n: 6, c: 90),
      ),
      // 102
      Level(
        id: 'l98',
        name: 'Balsa e gangorra',
        tip: 'Da balsa para a gangorra, e da gangorra para a meta.',
        ground: false, looseBall: true, zone: R(40, 330, 240, 170), goal: R(860, 360, 130, 140), ball: Pt(160, 440), plats: [_s(0, 508, 280, 508), _s(860, 508, 1000, 508)], lifts: [Lift(Pt(360, 508), Pt(520, 508), 140, 1)], seesaws: [_s(610, 500, 850, 500)],
        targets: Targets(t: 5.7, n: 6, c: 90),
      ),
      // 103
      Level(
        id: 'l99',
        name: 'Gangorra com teto',
        tip: 'A ponte de gangorras de novo, agora com um teto baixo em cima.',
        ground: false, zone: R(40, 330, 240, 170), goal: R(830, 360, 160, 140), ball: Pt(160, 450), plats: [_s(0, 508, 300, 508), _s(780, 508, 1000, 508)], seesaws: [_s(310, 500, 530, 500), _s(550, 500, 770, 500)], blocks: [R(320, 0, 440, 380)],
        targets: Targets(t: 4.7, n: 5, c: 80),
      ),
      // 104
      Level(
        id: 'l100',
        name: 'Centenário',
        tip: 'Gangorra, elevador e a porta com o botão lá atrás, com a bola solta. Parabéns por chegar até aqui!',
        ground: false, looseBall: true, zone: R(40, 330, 300, 170), goal: R(890, 160, 100, 140), ball: Pt(240, 440), plats: [_s(0, 508, 340, 508), _s(560, 508, 600, 508)], seesaws: [_s(350, 500, 550, 500)], blocks: [R(760, 300, 240, 200)], lifts: [Lift(Pt(670, 508), Pt(670, 308), 160, 1.5)], doors: [R(860, 140, 25, 160)], buttons: [Pt(-10, 500)],
        targets: Targets(t: 5.6, n: 8, c: 120),
      ),
      // ---------- capítulo: Sem moldura ----------
      // 105
      Level(
        id: 'l105',
        name: 'Piscina de caixas',
        tip: 'O fosso está cheio de caixas soltas. Atravesse por cima delas e suba do outro lado.',
        looseBall: true, ground: false, zone: R(30, 220, 240, 180), goal: R(860, 250, 130, 110), ball: Pt(150, 350), blocks: [R(0, 400, 300, 160), R(700, 360, 300, 200), R(300, 540, 400, 20)], crates: [for (var j = 0; j < 4; j++) for (var i = 0; i < 12; i++) R(304.0 + i * 33, 499.0 - 31 * j, 30, 30)],
        targets: Targets(t: 2.6, n: 6, c: 90),
      ),
      // 106
      Level(
        id: 'l106',
        name: 'Catraca',
        tip: 'As tábuas em pé giram, mas não saem do lugar. Passe por elas sem perder a bola nem travar.',
        looseBall: true, zone: R(30, 330, 240, 170), goal: R(860, 390, 130, 110), ball: Pt(150, 450), blocks: [R(330, 0, 480, 300)], seesaws: [_s(420, 312, 420, 488), _s(600, 312, 600, 488), _s(770, 312, 770, 488)],
        targets: Targets(t: 2.7, n: 6, c: 90),
      ),
      // 107
      Level(
        id: 'l107',
        name: 'Campainha',
        tip: 'O botão está no alto, na parede de trás. Construa algo parado que bata nele enquanto a bola segue.',
        topClosed: true, zone: R(70, 110, 310, 390), goal: R(870, 400, 120, 100), ball: Pt(330, 450), blocks: [R(0, 150, 60, 24), R(560, 0, 40, 330)], doors: [R(565, 330, 30, 170)], buttons: [Pt(30, 150)],
        targets: Targets(t: 1.7, n: 7, c: 85),
      ),
      // 108
      Level(
        id: 'l108',
        name: 'Vira-volta',
        tip: 'A meta fica embaixo de onde você começa. Depois da queda, a engenhoca tem que andar para o outro lado.',
        zone: R(30, 50, 260, 200), goal: R(20, 390, 130, 110), ball: Pt(150, 190), blocks: [R(0, 250, 560, 40)],
        targets: Targets(t: 4.1, n: 3, c: 60),
      ),
      // 109
      Level(
        id: 'l109',
        name: 'Teleférico',
        tip: 'Sem motor e sem chão. O cabo passa por cima da meta: a bola precisa ir pendurada, na altura certa.',
        ground: false, leftOpen: true, rightOpen: true, zone: R(30, 40, 260, 280), goal: R(700, 400, 110, 90), ball: Pt(150, 270), plats: [_s(40, 140, 900, 320)], blocks: [R(480, 460, 180, 100), R(660, 490, 340, 70)], allowed: _noMotor,
        targets: Targets(t: 3.3, n: 2, c: 20),
      ),
      // 110
      Level(
        id: 'l110',
        name: 'Estrela',
        tip: 'Degraus altos demais para rodas. Invente uma roda que não seja redonda.',
        topClosed: true, zone: R(30, 270, 270, 230), goal: R(870, 30, 120, 120), ball: Pt(170, 400), blocks: [R(340, 430, 120, 70), R(460, 360, 120, 140), R(580, 290, 120, 210), R(700, 220, 120, 280), R(820, 150, 180, 350)],
        targets: Targets(t: 4.6, n: 7, c: 85),
      ),
      // 111
      Level(
        id: 'l111',
        name: 'Madeira!',
        tip: 'A bola está no topo de uma torre de caixas. Derrube a torre para o lado certo.',
        looseBall: true, rightOpen: true, zone: R(30, 200, 280, 300), goal: R(660, 270, 170, 130), ball: Pt(420, 158), blocks: [R(660, 400, 170, 100)], crates: [for (var i = 0; i < 8; i++) R(400, 460.0 - i * 40, 40, 40)],
        targets: Targets(t: 2.3, n: 5, c: 80),
      ),
      // 112
      Level(
        id: 'l112',
        name: 'Avalanche',
        tip: 'Sem motor. Em 2 s a porta sobe e as caixas descem a ladeira: prepare algo que aproveite o empurrão.',
        zone: R(350, 330, 220, 170), goal: R(790, 370, 150, 130), ball: Pt(420, 470), plats: [_s(-10, 80, 310, 496)], doors: [R(266, 120, 16, 320)], crates: [for (final (x, y) in [(210.0, 301.0), (158.0, 233.4), (106.0, 165.8)]) for (var j = 0; j < 3; j++) R(x, y - j * 51, 50, 50)], blocks: [R(650, 476, 60, 24)], allowed: _noMotor,
        targets: Targets(t: 9.7, n: 1, c: 15),
      ),
      // 113
      Level(
        id: 'l113',
        name: 'Apoio no teto',
        tip: 'O vão é mais largo do que parece, e o carro tomba para a frente. O teto pode ajudar a segurar.',
        ground: false, rightOpen: true, zone: R(30, 260, 260, 240), goal: R(860, 380, 130, 120), ball: Pt(160, 450), plats: [_s(0, 508, 300, 508), _s(490, 508, 1000, 508)], blocks: [R(0, 190, 720, 60)],
        targets: Targets(t: 2.5, n: 6, c: 95),
      ),
      // 114
      Level(
        id: 'l114',
        name: 'Estacas',
        tip: 'Só três estacas finas no meio do vazio. Quem é curto cai entre uma e outra.',
        ground: false, leftOpen: true, rightOpen: true, zone: R(20, 330, 330, 170), goal: R(880, 380, 120, 120), ball: Pt(160, 450), plats: [_s(0, 508, 350, 508)], blocks: [R(525, 500, 20, 60), R(720, 500, 20, 60), R(915, 500, 85, 60)],
        targets: Targets(t: 2.8, n: 8, c: 125),
      ),
      // ---------- capítulo: Invenções ----------
      // 115
      Level(
        id: 'l115',
        name: 'Pistões',
        tip: 'O chão sobe e desce a cada 2 s. Suba de pistão em pistão com a bola solta.',
        topClosed: true, looseBall: true, zone: R(30, 330, 230, 170), goal: R(870, 40, 120, 110), ball: Pt(150, 450), blocks: [R(420, 390, 90, 110), R(640, 270, 90, 230), R(860, 150, 140, 350)], doors: [R(300, 500, 118, 112), R(512, 390, 126, 122), R(732, 270, 126, 122)],
        targets: Targets(t: 10.7, n: 6, c: 90),
      ),
      // 116
      Level(
        id: 'l116',
        name: 'Chaminé',
        tip: 'Só há duas paredes e um teto. Suba apertado entre elas.',
        topClosed: true, zone: R(420, 330, 160, 170), goal: R(420, 0, 160, 90), ball: Pt(500, 470), blocks: [R(300, 90, 120, 410), R(580, 90, 120, 410)],
        targets: Targets(t: 1.0, n: 3, c: 60),
      ),
      // 117
      Level(
        id: 'l117',
        name: 'Demolição',
        tip: 'Uma parede de caixas fecha o túnel. Empurre tudo para fora: a direita está aberta.',
        rightOpen: true, zone: R(30, 300, 270, 200), goal: R(840, 400, 130, 100), ball: Pt(160, 450), blocks: [R(380, 0, 460, 325)], crates: [for (var i = 0; i < 3; i++) for (var j = 0; j < 4; j++) R(460.0 + i * 41, 460.0 - j * 40, 40, 40)],
        targets: Targets(t: 2.4, n: 5, c: 80),
      ),
      // 118
      Level(
        id: 'l118',
        name: 'Pêndulo',
        tip: 'Sem motor. A área verde acaba antes do vão, mas o que balança pode ir além dela.',
        ground: false, zone: R(60, 80, 300, 420), goal: R(500, 180, 110, 100), ball: Pt(120, 160), plats: [_s(0, 508, 380, 508)], blocks: [R(500, 280, 110, 280)], allowed: _noMotor,
        targets: Targets(t: 1.4, n: 4, c: 25),
      ),
      // 119
      Level(
        id: 'l119',
        name: 'Pregos',
        tip: 'A bola cai entre os pregos. Com só \$20 em barras, desvie a queda até a divisória certa.',
        looseBall: true, zone: R(360, 215, 280, 110), goal: R(255, 440, 90, 60), ball: Pt(505, 50), plats: [for (var j = 0; j < 5; j++) for (var i = 0; i < 8; i++) if (j != 2 || i < 3 || i > 4) _s(147.0 + i * 100 + (j.isOdd ? 50 : 0), 130.0 + j * 70, 153.0 + i * 100 + (j.isOdd ? 50 : 0), 130.0 + j * 70)], blocks: [for (var i = 0; i < 8; i++) R(140.0 + i * 100, 450, 10, 50)], allowed: ['rod', 'water'], budget: 20,
        targets: Targets(t: 3.7, n: 2, c: 20),
      ),
      // 120
      Level(
        id: 'l120',
        name: 'De cabeça para baixo',
        tip: 'Não há chão até a meta, só um teto cheio de ímãs. Ande por ele.',
        ground: false, rightOpen: true, zone: R(120, 240, 220, 260), goal: R(850, 240, 120, 130), ball: Pt(200, 440), plats: [_s(0, 508, 340, 508)], blocks: [R(100, 170, 880, 70)], magnets: [for (var i = 0; i < 14; i++) FixedMag(140.0 + i * 60, 220, 'S')],
        targets: Targets(t: 4.2, n: 3, c: 60),
      ),
      // 121
      Level(
        id: 'l121',
        name: 'O trem',
        tip: 'O trem passa lá embaixo, vem de fora da tela e não espera. Chegue à beirada na hora certa.',
        ground: false, leftOpen: true, rightOpen: true, zone: R(300, 120, 240, 140), goal: R(820, 340, 160, 135), ball: Pt(400, 210), blocks: [R(300, 260, 200, 30), R(640, 0, 60, 370)], lifts: [Lift(Pt(-160, 470), Pt(1160, 470), 220, 0, 160)],
        targets: Targets(t: 5.6, n: 1, c: 25),
      ),
      // 122
      Level(
        id: 'l122',
        name: 'Tacada',
        tip: 'A bola está parada na beira, sem nada em volta. Construa um taco e acerte a força.',
        ground: false, leftOpen: true, rightOpen: true, looseBall: true, zone: R(40, 150, 260, 290), goal: R(560, 200, 220, 190), ball: Pt(330, 398), plats: [_s(0, 448, 290, 448)], blocks: [R(310, 420, 40, 140), R(560, 390, 220, 170)],
        targets: Targets(t: 1.2, n: 6, c: 60),
      ),
      // 123
      Level(
        id: 'l123',
        name: 'Canhão',
        tip: 'A bola desce rolando até você, devagar demais para pular o vão. Faça uma máquina que a dispare.',
        ground: false, rightOpen: true, looseBall: true, zone: R(330, 230, 240, 262), goal: R(760, 230, 210, 190), ball: Pt(60, 170), plats: [_s(20, 200, 330, 380), _s(320, 500, 580, 500)], blocks: [R(760, 420, 240, 140)],
        targets: Targets(t: 2.8, n: 7, c: 75),
      ),
      // 124
      Level(
        id: 'l124',
        name: 'A grande fuga',
        tip: 'Catraca, caixas no caminho e um pistão até o alto, com a bola solta e o vazio dos dois lados. A última de todas!',
        ground: false, topClosed: true, leftOpen: true, rightOpen: true, looseBall: true, zone: R(40, 330, 300, 170), goal: R(880, 180, 110, 120), ball: Pt(240, 440), plats: [_s(0, 508, 350, 508)], seesaws: [_s(455, 325, 455, 480)], blocks: [R(420, 500, 250, 60), R(400, 200, 230, 110), R(800, 300, 200, 260)], crates: [R(560, 460, 40, 40), R(560, 420, 40, 40)], doors: [R(672, 500, 126, 206)],
        targets: Targets(t: 11.8, n: 6, c: 90),
      ),
    ];

final List<Level> kBuiltin = buildBuiltinLevels();

/// Posição de cada fase pronta em [kBuiltin], pelo id.
final Map<String?, int> _builtinAt = {for (final (i, l) in kBuiltin.indexed) l.id: i};

/// Posição da fase pronta [id] em [kBuiltin] (-1 se não for uma delas).
int builtinIndex(String? id) => _builtinAt[id] ?? -1;
bool isBuiltin(String? id) => _builtinAt.containsKey(id);

Level blankLevel() => Level(name: 'Fase nova', zone: zone0(), goal: R(790, 360, 180, 140), ball: Pt(170, 440));

/// Carrinho com gaiola para a bola, o exemplo da fase 1.
List<Part>? sampleFor(Level lv, Pt ball) {
  final bx = ball.x, by = ball.y + 30;
  final p = [
    Part.rod('solid', Pt(bx - 80, by), Pt(bx + 80, by)),
    Part.rod('solid', Pt(bx - 80, by), Pt(bx - 40, by - 70)),
    Part.rod('solid', Pt(bx + 80, by), Pt(bx + 40, by - 70)),
    Part.rod('water', Pt(bx - 40, by - 70), Pt(bx + 40, by - 70)),
    Part.wheel('cw', Pt(bx - 80, by), 28),
    Part.wheel('cw', Pt(bx + 80, by), 28),
  ];
  return p.every((q) => q.points.every(lv.zone.contains)) ? p : null;
}
