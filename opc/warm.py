# warm.py <platform admin path> <pages per area> <file with the list of pages>: signs in and opens pages of the four areas.
# Without the file it follows links and writes the list; with the file it opens the same pages again.
import sys,re,json,os,time,html,urllib.request,urllib.parse,http.cookiejar
B='http://127.0.0.1:8080'; admin,limit,store=sys.argv[1],int(sys.argv[2]),sys.argv[3]
SKIP=re.compile(r'logout|login|delete|remove|trash|download|/action|restart|clear|\.(css|js|png|jpe?g|gif|svg|pdf|webp|ico|xml|txt|woff2?)(\?|$)',re.I)
def browser():
    o=urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
    o.addheaders=[('User-Agent','Mozilla/5.0'),('Origin',B),('Referer',B+'/'),('Accept','text/html')]
    def get(u,data=None):
        try:
            r=o.open(u,urllib.parse.urlencode(data).encode() if data else None,timeout=120); return r.status,r.geturl(),r.read().decode('utf-8','replace')
        except urllib.error.HTTPError as e: return e.code,u,e.read().decode('utf-8','replace')
        except Exception as e: return 0,u,str(e)
    return get
def signin(get,path,user,pw):
    c,u,h=get(B+path)
    for f in re.findall(r'<form\b.*?</form>',h,re.S|re.I):
        if 'name="%s"'%user not in f: continue
        d={}
        for t in re.findall(r'<input\b[^>]*>',f,re.I):
            n=re.search(r'name="([^"]*)"',t); v=re.search(r'value="([^"]*)"',t); ty=re.search(r'type="([^"]*)"',t)
            if n and not (ty and ty[1] in('checkbox',)): d[html.unescape(n[1])]=html.unescape(v[1]) if v else ''
        d[user]='admin'; d[pw]='publish'
        if user=='Login': d['LoginButton']='Log in'
        a=re.search(r'action="([^"]*)"',f); return get(urllib.parse.urljoin(u,html.unescape(a[1]) if a and a[1] else u),d)
    return 0,path,''
def state(): return json.loads(urllib.request.urlopen(B+'/opcache-state.php',timeout=60).read())
known=json.load(open(store)) if os.path.exists(store) else None; lists={}
areas=[('Platform site','/','/',None),('Platform administration',admin+'/dashboard',admin,(admin+'/login','_username','_password')),
       ('Exponential site','/legacy_site/','/legacy_site',None),('Exponential administration','/legacy_admin/content/dashboard','/legacy_admin',('/legacy_admin/user/login','Login','Password'))]
print('start',json.dumps(state()))
for name,start,prefix,login in areas:
    get=browser(); t=time.time(); ok=''
    if login:
        c,u,h=signin(get,*login); e=re.search(r'class="[^"]*(?:alert|error)[^"]*".*?</',h,re.S|re.I)
        if 'name="%s"'%login[1] in h: print('   sign-in page:',u,' '.join(re.sub(r'<[^>]*>?',' ',e[0]).split())[:200] if e else 'no message')
        ok='signed in: %s, '%('yes' if 'name="%s"'%login[1] not in h and c==200 else 'no (%s)'%c)
    t=time.time(); todo=list(known[name]) if known else [start]; seen=set(todo); done=[]; codes={}
    while todo and len(done)<limit and time.time()-t<420:
        p=todo.pop(0); c,u,h=get(B+p); done.append(p); codes[c]=codes.get(c,0)+1
        if c>=400 and not known: print('   ANSWER',c,p,'|',' '.join(re.sub(r'<(style|script)\b.*?</\1>|<[^>]*>',' ',h,flags=re.S).split())[:160])
        if known: continue
        for l in re.findall(r'<a\b[^>]*href="([^"#]+)',h,re.I):
            x=urllib.parse.urlsplit(urllib.parse.urljoin(u,html.unescape(l)))
            if x.netloc!='127.0.0.1:8080': continue
            q=x.path+('?'+x.query if x.query else '')
            if q in seen or SKIP.search(q): continue
            if prefix=='/' and re.match(r'/(legacy_|%s|api|_)'%admin.strip('/'),q): continue
            if prefix!='/' and not q.startswith(prefix): continue
            seen.add(q); todo.append(q)
    ok+='%d ms per page, '%(1000*(time.time()-t)/max(1,len(done))); lists[name]=done; print(name,'|',ok+'pages:',len(done),'answers:',json.dumps(codes),'|',json.dumps(state()),flush=True)
if not known: json.dump(lists,open(store,'w'))
