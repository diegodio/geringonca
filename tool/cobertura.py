#!/usr/bin/env python3
"""Confere a cobertura dos testes: lista as linhas de lib/ que nenhum teste roda.

Uso:  flutter test --coverage && python3 tool/cobertura.py

Sai com erro se faltar alguma linha. Os arquivos que o Flutter não consegue
medir ficam em FORA, cada um com o motivo.
"""
import pathlib
import sys

FORA = {
    'lib/ui/platform/link.dart': 'só escolhe entre a versão do navegador e a de fora dele',
    'lib/ui/platform/link_web.dart': 'só no navegador: test/navegador',
    'lib/game/sound/sound_web.dart': 'só no navegador: test/navegador',
    'lib/core/i18n_en.dart': 'só o dicionário, sem código: test/i18n_test.dart',
}

total, faltam, vistos, atual = 0, {}, set(), ''
for linha in open('coverage/lcov.info'):
    if linha.startswith('SF:'):
        atual = linha[3:].strip()
        vistos.add(atual)
    elif linha.startswith('DA:'):
        n, vezes = linha[3:].split(',')[:2]
        total += 1
        if int(vezes) == 0:
            faltam.setdefault(atual, []).append(int(n))

for arq, linhas in sorted(faltam.items()):
    texto = pathlib.Path(arq).read_text().splitlines()
    print(arq)
    for n in linhas:
        print(f'  {n}: {texto[n - 1].strip()[:120]}')
esquecidos = sorted(str(p) for p in pathlib.Path('lib').rglob('*.dart') if str(p) not in vistos and str(p) not in FORA)
for arq in esquecidos:
    print(f'{arq}: nenhum teste carrega este arquivo')
n = sum(map(len, faltam.values()))
print(f'Cobertura: {100 * (total - n) / max(1, total):.2f}% ({total - n} de {total} linhas)')
sys.exit(1 if n or esquecidos else 0)
