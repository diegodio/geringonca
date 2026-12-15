{{flutter_js}}
{{flutter_build_config}}

// Sem o service worker antigo do Flutter (descontinuado): o jogo usa o próprio
// sw.js, gerado na publicação por tool/gen_sw.py, para abrir sem internet.
//
// Atualização ao abrir: quem já tem o jogo guardado no aparelho procura uma
// versão nova antes de o jogo começar (no máximo 3 s; sem internet, abre na
// hora). Havendo uma, a abertura mostra "Atualizando…", espera a versão nova
// ficar pronta e recarrega a página já com ela. O mesmo vale ao voltar para o
// jogo depois de deixá-lo em segundo plano. Se a versão nova só chegar com o
// jogo em uso, aparece um aviso com o botão Atualizar, sem interromper.

var jogoCarregado = false;
function carregaJogo() {
  if (jogoCarregado) return;
  jogoCarregado = true;
  _flutter.loader.load();
}

var temSw = 'serviceWorker' in navigator && (location.protocol === 'https:' || location.hostname === 'localhost');
if (!temSw) {
  carregaJogo();
} else {
  var ingl = typeof ingles !== 'undefined' && ingles;
  var tinhaVersao = !!navigator.serviceWorker.controller;
  // momento da última abertura (ou volta do segundo plano): até 10 s depois
  // dela, uma versão nova recarrega sozinha; mais tarde, só com o aviso
  var abertoEm = performance.now();
  var recarregando = false;

  // evita recarregar em laço: no máximo uma recarga automática a cada 30 s
  function podeRecarregar() {
    try {
      var ultima = Number(sessionStorage.getItem('og-atualizou') || 0);
      if (Date.now() - ultima < 30000) return false;
      sessionStorage.setItem('og-atualizou', String(Date.now()));
    } catch (e) {}
    return true;
  }

  function recarrega() {
    if (recarregando) return;
    if (!podeRecarregar()) {
      carregaJogo();
      return avisa();
    }
    recarregando = true;
    location.reload();
  }

  function mostraAtualizando() {
    function mostra() {
      var t = document.getElementById('carregando-texto');
      var el = document.getElementById('carregando');
      if (el) el.classList.add('esperando');
      if (t) t.textContent = ingl ? 'Updating…' : 'Atualizando…';
    }
    mostra();
    setTimeout(mostra, 2400); // depois da animação, a abertura troca o texto para "Carregando…"
  }

  // aviso discreto, no pé da tela, quando a versão nova chega com o jogo em uso
  function avisa() {
    if (document.getElementById('og-atualizar')) return;
    var box = document.createElement('div');
    box.id = 'og-atualizar';
    box.setAttribute('role', 'status');
    box.style.cssText = 'position:fixed;left:50%;bottom:16px;transform:translateX(-50%);z-index:2147483646;' +
      'display:flex;align-items:center;gap:12px;max-width:calc(100% - 32px);box-sizing:border-box;padding:10px 12px 10px 16px;' +
      'border-radius:12px;background:#1b2a32;color:#fff;font:14px/1.3 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;' +
      'box-shadow:0 6px 24px rgba(0,0,0,.3)';
    var txt = document.createElement('span');
    txt.textContent = ingl ? 'A new version is ready.' : 'Há uma versão nova do jogo.';
    var btn = document.createElement('button');
    btn.type = 'button';
    btn.textContent = ingl ? 'Update' : 'Atualizar';
    btn.style.cssText = 'border:0;border-radius:8px;padding:8px 14px;background:#5fb0ec;color:#0e1a22;font:600 14px system-ui,sans-serif;cursor:pointer';
    btn.addEventListener('click', function () {
      recarregando = true;
      location.reload();
    });
    var fecha = document.createElement('button');
    fecha.type = 'button';
    fecha.setAttribute('aria-label', ingl ? 'Close' : 'Fechar');
    fecha.textContent = '×';
    fecha.style.cssText = 'border:0;background:none;color:#fff;font:20px/1 system-ui,sans-serif;cursor:pointer;padding:4px';
    fecha.addEventListener('click', function () { box.remove(); });
    box.append(txt, btn, fecha);
    document.body.appendChild(box);
  }

  // a versão nova assumiu (o sw.js novo chama skipWaiting e clients.claim)
  navigator.serviceWorker.addEventListener('controllerchange', function () {
    if (!tinhaVersao) return; // primeira visita: não havia versão antiga
    if (!jogoCarregado || performance.now() - abertoEm < 10000) recarrega();
    else avisa();
  });

  navigator.serviceWorker.register('sw.js').then(function (reg) {
    // voltar ao jogo conta como abrir: procura de novo
    document.addEventListener('visibilitychange', function () {
      if (document.visibilityState !== 'visible') return;
      abertoEm = performance.now();
      reg.update().catch(function () {});
    });
    if (!tinhaVersao) return carregaJogo();
    var limite = setTimeout(carregaJogo, 3000);
    reg.update().then(function () {
      clearTimeout(limite);
      if (jogoCarregado) return;
      if (!reg.installing && !reg.waiting) return carregaJogo();
      // achou: espera a versão nova assumir (a página recarrega); se demorar
      // demais (rede lenta), abre a versão guardada e o aviso aparece depois
      mostraAtualizando();
      setTimeout(carregaJogo, 25000);
    }, function () {
      clearTimeout(limite);
      carregaJogo(); // sem internet: abre a versão guardada
    });
  }, carregaJogo);

  // Depois de abrir, conta ao service worker o que foi usado (o CanvasKit deste
  // navegador, as fontes...) para ele guardar também.
  window.addEventListener('flutter-first-frame', function () {
    setTimeout(function () {
      var base = new URL('./', document.baseURI).href;
      var urls = performance.getEntriesByType('resource').map(function (e) { return e.name; })
        .filter(function (u) { return u.indexOf(base) === 0 || u.indexOf('https://fonts.gstatic.com/') === 0; });
      navigator.serviceWorker.ready.then(function (reg) {
        if (reg.active) reg.active.postMessage({ tipo: 'guardar', urls: urls });
      });
    }, 3000);
  });
}
