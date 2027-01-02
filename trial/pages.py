"""What a visitor gets at every address of a list: pages.py <base> <list of tree.php> <siteaccess without a prefix>. One line of JSON each."""
import html, json, re, sys, urllib.error, urllib.parse, urllib.request
base, default = sys.argv[1], sys.argv[3]
class Stay(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *a, **k): return None
opener = urllib.request.build_opener(Stay)
def get(path):
    try: r = opener.open(base + urllib.parse.quote(path, safe="/?=&%:()@+,;~'!$*"), timeout=120)
    except urllib.error.HTTPError as e: r = e
    except Exception as e: return {'code': 0, 'title': str(e)[:90]}
    text = r.read().decode('utf8', 'replace')
    title = re.search(r'<title>(.*?)</title>', text, re.S)
    return {'code': r.status if hasattr(r, 'status') else r.code, 'to': r.headers.get('Location') or '', 'view': r.headers.get('X-Trial') or '',
            'title': re.sub(r'\s+', ' ', html.unescape(title[1])).strip()[:90] if title else '-', 'form': bool(re.search(r'<input[^>]*type="password"', text))}
def files():
    try: text = opener.open(base + '/', timeout=120).read().decode('utf8', 'replace')
    except Exception: return []
    return list(dict.fromkeys(re.findall(r'(?:src|href)="(/[^"]*(?:/storage/|/_aliases/|/imagevariations/|download)[^"]*)"', text)))[:4]
rows = list(dict.fromkeys(tuple(line.rstrip('\n').split('\t')) for line in open(sys.argv[2])))
names = list(dict.fromkeys(r[0] for r in rows))
rows += [(name, 'file', f) for f in files() for name in names]
for name, kind, path in rows:
    answer = get(('' if name == default else '/' + name) + path)
    print(json.dumps({'site': name, 'kind': kind, 'path': path, **answer}), flush=True)
