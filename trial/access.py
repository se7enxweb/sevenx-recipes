"""What a visitor and the administrator get at the same addresses: access.py <base> <file with views> <password of the editor>. One line for each, to compare."""
import html, http.cookiejar, re, sys, urllib.error, urllib.parse, urllib.request
base = sys.argv[1]
views = open(sys.argv[2]).read().split()
addresses = ['/', '/there-is-no-such-page', '/login', '/user/login', '/user/register', '/content/view/full/2', '/content/view/full/5',
             '/content/view/full/14', '/content/view/full/43', '/content/view/sitemap/2', '/content/draft', '/content/trash',
             '/content/dashboard', '/content/edit/1', '/setup/cache', '/setup/info', '/setup/menu', '/role/list', '/section/list',
             '/class/grouplist', '/shop/orderlist', '/state/groups', '/package/list', '/workflow/grouplist', '/url/list/all']
def session():
    opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
    def get(path, data=None, referer='/login'):
        opener.addheaders = [('User-Agent', 'trial'), ('Origin', base), ('Referer', base + referer)]
        try:
            r = opener.open(base + path, urllib.parse.urlencode(data).encode() if data else None, timeout=120)
            return r.status, r.geturl(), r.read().decode('utf8', 'replace')
        except urllib.error.HTTPError as e:
            return e.code, e.geturl(), e.read().decode('utf8', 'replace')
        except Exception as e:
            return 0, path, str(e)
    return get
def show(who, get, path):
    code, url, text = get(path)
    title = re.search(r'<title>(.*?)</title>', text, re.S)
    title = re.sub(r'\s+', ' ', html.unescape(title[1])).strip()[:90] if title else '-'
    form = 'asks for the sign-in' if re.search(r'<input[^>]*type="password"', text) else 'no sign-in form'
    ends = urllib.parse.urlsplit(url).path
    print(f'{who} {path}: {code}, {form}, {title}' + ('' if ends == path else f', ends at {ends}'), flush=True)
visitor = session()
admin = session()
code, url, text = admin('/login')
token = re.search(r'name="_csrf_token"[^>]*value="([^"]*)"', text)
code, url, text = admin('/login_check', {'_username': 'admin', '_password': 'publish', '_csrf_token': token[1] if token else ''})
print('administrator signed in' if code < 400 and '/login' not in url else f'administrator NOT signed in: {code} {url}')
code, url, front = visitor('/')
pictures = re.findall(r'(?:src|href)="(/[^"]*(?:/storage/|/_aliases/|/imagevariations/)[^"]*)"', front)[:3]
downloads = [p for p in re.findall(r'href="(/[^"]*download[^"]*)"', front)][:3]
print(f'pictures on the front page: {len(pictures)}, downloads: {len(downloads)}')
more = ['/content/search?SearchText=fitness', '/search?searchText=fitness', '/content/view/full/5/(offset)/10', '/content/versionview/1/1/eng-GB',
        '/content/download/1/1', '/ezjscore/hello', '/ezjscore/call/ezjsctemplate::ezjsc:test', '/ezjscore/run', '/no-module/no-view', '/content/no-view',
        '/there-is-no-such-page/below', '/keine-solche-seite-%C3%BC', '/nothing.html', '/trialmodule/hello', '/trialmodule',
        '/Content/view/full/2', '/CONTENT/view/full/2', '/content', '/content/', '/setup/', '/%63ontent/view/full/2', '/there-is-no-such-page/',
        '/There-Is-No-Such-Page', '/%74here-is-no-such-page', '//there-is-no-such-page', '/(offset)/10', '/?x=1', '/fh_eng', '/fh_eng/',
        '/fh_eng/there-is-no-such-page', '/fh_eng/content/view/full/2', '/trialword/forward', '/TrialWord/Forward', '/trialword/forward/', '/trialword/moved', '/trialoffer', '/trialoffermoved',
        '/trialword', '/trialwild/hello', '/trialwildmoved/hello', '/media', '/media/images', '/users', '/users/editors', '/index.php/content/view/full/2'] + pictures + downloads
for prefix in ('', '/bold_eng', '/bold_ger'):
    editor = session()
    code, url, text = editor(prefix + '/login')
    token = re.search(r'name="_csrf_token"[^>]*value="([^"]*)"', text)
    code, url, text = editor(prefix + '/login_check', {'_username': 'trialeditor', '_password': sys.argv[3], '_csrf_token': token[1] if token else ''}, prefix + '/login')
    print('editor signed in' if code < 400 and '/login' not in url else f'editor NOT signed in: {code} {url}')
    for path in addresses + more + views:
        show('visitor', visitor, prefix + path)
        if path not in ('/user/logout', '/user/login', '/login'): show('editor', editor, prefix + path)
        if not prefix and path in addresses + more: show('administrator', admin, path)
code, url, text = admin('/logout')
print('administrator signed out at', urllib.parse.urlsplit(url).path, code)
for path in ('/setup/info', '/content/dashboard', '/there-is-no-such-page'):
    show('after the sign-out', admin, path)
