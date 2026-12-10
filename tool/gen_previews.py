"""Prévias de link (a imagem e o título que aparecem no WhatsApp, Instagram etc.).

Quem lê o link (o robô do WhatsApp, por exemplo) não roda o jogo, só lê o HTML.
Por isso cada fase da comunidade e cada perfil ganham uma pagininha estática com
as etiquetas og:* que leva a pessoa para o jogo (#f=código ou #u=código).

Uso, depois do flutter build web:
  python3 tool/gen_previews.py fetch build/web   # lê as fases e os perfis públicos
  PREVIEW_DIR=build/web flutter test tool/make_previews_test.dart   # as imagens
  python3 tool/gen_previews.py pages build/web   # as páginas f/<código>/ e u/<código>/

Fases publicadas depois da última publicação ainda não têm página: o 404.html
leva para o jogo do mesmo jeito (sem a imagem da fase). Se o banco não responder,
nenhuma página é gerada e a publicação segue normalmente.
"""
import html
import json
import os
import re
import sys
import urllib.request

SITE = 'https://diegodio.github.io/geringonca/'
API = os.environ.get('SUPABASE_URL') or 'https://kphgpybhubdluhjdresk.supabase.co'
KEY = os.environ.get('SUPABASE_PUBLISHABLE_KEY') or 'sb_publishable_CgivNdU8UaBr0PifwIkYlw_I4-RLO8-'
CODE = re.compile(r'^[a-z0-9]{3,12}$')


def get(path):
    req = urllib.request.Request(f'{API}/rest/v1/{path}', headers={'apikey': KEY, 'Accept': 'application/json'})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)


def fetch(out):
    data = {'levels': [], 'profiles': []}
    try:
        levels = get('levels?select=code,name,likes,data,author:profiles!levels_owner_perfil(nickname,tag)'
                     '&is_public=eq.true&code=not.is.null&order=published_at.desc&limit=2000')
        profiles = get('profiles?select=nickname,tag&nickname=not.is.null&limit=5000')
    except Exception as e:  # sem banco: publica sem as prévias
        print(f'prévias: banco não respondeu ({e}); nenhuma página gerada')
        levels, profiles = [], []
    for lv in levels:
        if isinstance(lv.get('code'), str) and CODE.match(lv['code']) and isinstance(lv.get('data'), dict):
            data['levels'].append(lv)
    for p in profiles:
        if isinstance(p.get('tag'), str) and CODE.match(p['tag']):
            data['profiles'].append(p)
    with open(os.path.join(out, 'previews.json'), 'w', encoding='utf-8') as f:
        json.dump(data, f, ensure_ascii=False)
    print(f"prévias: {len(data['levels'])} fases, {len(data['profiles'])} perfis")


def page(title, desc, image, url, target, img_h=630):
    e = lambda s: html.escape(s, quote=True)  # noqa: E731
    return f'''<!doctype html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{e(title)}</title>
<meta name="description" content="{e(desc)}">
<meta property="og:type" content="website">
<meta property="og:site_name" content="Geringonça">
<meta property="og:locale" content="pt_BR">
<meta property="og:title" content="{e(title)}">
<meta property="og:description" content="{e(desc)}">
<meta property="og:url" content="{e(url)}">
<meta property="og:image" content="{e(image)}">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="{img_h}">
<meta name="twitter:card" content="summary_large_image">
<meta name="robots" content="noindex">
<meta http-equiv="refresh" content="0;url={e(target)}">
<script>location.replace({json.dumps(target)});</script>
</head>
<body style="font-family:sans-serif;background:#f3f6f7;color:#1c2a33;padding:24px">
<p><a href="{e(target)}">Abrir no Geringonça</a></p>
</body>
</html>
'''


def nick(a):
    if isinstance(a, dict) and a.get('nickname') and a.get('tag'):
        return f"{a['nickname']}#{a['tag']}"
    return None


def pages(out):
    with open(os.path.join(out, 'previews.json'), encoding='utf-8') as f:
        data = json.load(f)
    count = {}
    for lv in data['levels']:
        code = lv['code']
        name = (lv.get('name') or 'Fase').strip()[:40] or 'Fase'
        who = nick(lv.get('author'))
        likes = lv.get('likes') or 0
        tag = (lv.get('author') or {}).get('tag')
        if tag:
            count[tag] = count.get(tag, 0) + 1
        bits = [f'Fase de {who} na comunidade do Geringonça.' if who else 'Fase da comunidade do Geringonça.']
        if likes:
            bits.append(f'{likes} joinha{"s" if likes != 1 else ""}.')
        bits.append('Monte uma engenhoca e leve a bola até a meta.')
        d = os.path.join(out, 'f', code)
        os.makedirs(d, exist_ok=True)
        img = f'{SITE}f/{code}/og.png' if os.path.exists(os.path.join(d, 'og.png')) else f'{SITE}og.png'
        with open(os.path.join(d, 'index.html'), 'w', encoding='utf-8') as f:
            f.write(page(f'{name} · Geringonça', ' '.join(bits), img, f'{SITE}f/{code}/', f'../../#f={code}'))
    for p in data['profiles']:
        tag = p['tag']
        n = count.get(tag, 0)
        desc = (f'{n} fase{"s" if n != 1 else ""} publicada{"s" if n != 1 else ""} na comunidade. ' if n else '') + \
            'Veja o perfil, as conquistas e as fases no Geringonça.'
        d = os.path.join(out, 'u', tag)
        os.makedirs(d, exist_ok=True)
        with open(os.path.join(d, 'index.html'), 'w', encoding='utf-8') as f:
            f.write(page(f"{p['nickname']}#{tag} · Geringonça", desc, f'{SITE}og.png', f'{SITE}u/{tag}/', f'../../#u={tag}'))
    os.remove(os.path.join(out, 'previews.json'))
    print(f"prévias: páginas de {len(data['levels'])} fases e {len(data['profiles'])} perfis")


if __name__ == '__main__':
    {'fetch': fetch, 'pages': pages}[sys.argv[1]](sys.argv[2])
