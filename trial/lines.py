"""lines.py <current composer.json> <few|all>: takes lines of the current template into ./composer.json"""
import json, sys
n = json.load(open(sys.argv[1])); d = json.load(open('composer.json')); few = sys.argv[2] == 'few'; told = []
def put(a, b, k, where):
    if k in b and a.get(k) != b[k]: told.append(f'{where}: {k}: {json.dumps(a.get(k))[:60]} -> {json.dumps(b[k])[:60]}'); a[k] = b[k]
    elif k in a and k not in b: told.append(f'{where}: {k} removed'); del a[k]
if 'se7enxweb/twig' in n['require']:
    put(d['require'], n['require'], 'se7enxweb/twig', 'require')
    for k in ('twig/intl-extra', 'twig/twig', 'php-http/client-common'): put(d['conflict'], n['conflict'], k, 'conflict')
    for a, b, w in ((d['config']['audit']['ignore'], n['config']['audit']['ignore'], 'audit'), (d['config']['policy']['advisories']['ignore-id'], n['config']['policy']['advisories']['ignore-id'], 'policy')):
        for k in b: put(a, b, k, w)
else:
    put(d['require'], n['require'], 'se7enxweb/site-legacy-bundle', 'require'); put(d['conflict'], n['conflict'], 'ibexa/core', 'conflict')
    put(d['require'], n['require'], 'se7enxweb/oss', 'require'); put(d['require'], n['require'], 'se7enxweb/exponential-platform-dxp', 'require')
if not few:
    for k in sorted({*d['require'], *n['require']}): put(d['require'], n['require'], k, 'require')
    for k in sorted({*d['conflict'], *n['conflict']}): put(d['conflict'], n['conflict'], k, 'conflict')
    put(d, n, 'repositories', 'top'); put(d['scripts'], n['scripts'], 'auto-scripts', 'scripts'); put(d['extra']['symfony'], n['extra']['symfony'], 'endpoint', 'extra')
    put(d, n, 'replace', 'top')
json.dump(d, open('composer.json', 'w'), indent=4, ensure_ascii=False); open('composer.json', 'a').write('\n'); print(len(told), 'lines'); print('\n'.join('   ' + t for t in told))
