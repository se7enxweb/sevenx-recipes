# Uses the forms like a visitor. Prints no address that is not an example.
import html,http.cookiejar,re,sqlite3,subprocess,sys,time,urllib.error,urllib.parse,urllib.request
mode,DB,RC=sys.argv[1:4]; B="http://127.0.0.1:8080"; bad=0
_c=sqlite3.connect(DB); NEW=bool(_c.execute("select 1 from sqlite_master where name='ibexa_content_field'").fetchall()); _c.close()
MAP=[("ezcontentobject_attribute","ibexa_content_field"),("ezcontentclass_attribute","ibexa_content_type_field_definition"),("ezcontentobject_tree","ibexa_content_tree"),("ezcontentobject","ibexa_content"),("ezcontentclass","ibexa_content_type"),("contentclassattribute_id","content_type_field_definition_id"),("contentclass_id","content_type_id"),("version=0","status=0"),("'ezbinaryfile'","'ibexa_binaryfile'")]
def tr(s):
    for a,b in MAP: s=re.sub(r"(?<![\w])"+re.escape(a)+r"(?!\w)",b,s)
    return s
def q(s,*a):
    if NEW: s=tr(s)
    c=sqlite3.connect(DB,timeout=30); r=c.execute(s,a).fetchall(); c.commit(); c.close(); return r
def ck(ok,*a):
    global bad; bad|=not ok; print("ok  " if ok else "FAILED",*a)
class R308(urllib.request.HTTPRedirectHandler):
    http_error_308=urllib.request.HTTPRedirectHandler.http_error_302
    def redirect_request(s,r,fp,code,msg,h,new):
        if code==308 and r.get_method()=="GET": return urllib.request.Request(new,headers=r.headers)
        return super().redirect_request(r,fp,code,msg,h,new)
class V:
    def __init__(s): s.o=urllib.request.build_opener(R308,urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
    def go(s,u,d=None,m=None,h={}):
        r=urllib.request.Request(urllib.parse.urljoin(B,u),urllib.parse.urlencode(d).encode() if d is not None else None,h,method=m)
        try: r=s.o.open(r,timeout=240)
        except urllib.error.HTTPError as e: r=e
        return r.code,r.read().decode("utf8","replace"),r.headers
at=lambda t,a: html.unescape(m.group(1)) if (m:=re.search(r'\b%s="([^"]*)"'%a,t)) else ""
def forms(b): return [f for f in re.findall(r"<form.*?</form>",b,re.S) if "information_collection" in f]
def fill(f):
    d={}
    for t in re.findall(r"<(?:input|textarea|select|button)\b[^>]*>",f):
        n=at(t,"name"); y=at(t,"type")
        if not n or y=="file": continue
        if y in("hidden","submit") or t.startswith("<button"): d[n]=at(t,"value")
        elif y in("checkbox","radio"): d.setdefault(n,at(t,"value") or "1")
        elif "middle_name" in n: d[n]=""
        elif y=="email" or "mail" in n.lower(): d[n]="visitor@example.com"
        elif t.startswith("<select"): v=re.findall(r'<option[^>]*value="([^"]+)"',f[f.index(t):].split("</select>")[0]); d[n]=v[0] if v else ""
        else: d[n]="12345" if re.search("phone|number|tel",n,re.I) else "Trial"
    return d
entries=lambda: q("select count(*) from ezinfocollection")[0][0]
rc=lambda: open(RC).read().split()
def ids(t): return [x[0] for x in q("select o.id from ezcontentobject o join ezcontentclass c on c.id=o.contentclass_id and c.version=0 where c.identifier=? and o.status=1 order by o.id",t)]
H={"X-Requested-With":"XMLHttpRequest"}
def send(v,p,want_entry,want_mail,text,change=None):
    s,b,_=v.go(p); F=forms(b); ck(s==200 and len(F)>=1,p,"opens",s,"forms",len(F))
    if not F: return
    f=F[0]; d=fill(f); a=at(re.match(r"<form[^>]*>",f).group(0),"action"); 
    if change: change(d)
    e,r=entries(),len(rc()); s,b,h=v.go(a or p,d,h=H); time.sleep(1); new=rc()[r:]
    ck(s==200 and entries()-e==want_entry and new==want_mail,text,p,"to",re.sub(r"\d+","N",a) or "the page","answer",s,"entries +%d"%(entries()-e),"mail to",new or "nobody","form again" if forms(b) else "thank-you text","cache",h.get("Cache-Control"))
    return b
def first(b,w):
    F=forms(b)
    if not F: print("FAILED no form on",w); sys.exit(1)
    return F[0]
v=V(); _n=lambda t:q("select t.contentobject_id,t.main_node_id from ezcontentobject_tree t join ezcontentobject o on o.id=t.contentobject_id join ezcontentclass c on c.id=o.contentclass_id and c.version=0 where c.identifier=? and t.node_id=t.main_node_id order by 1",t); P=["/view/content/%d/full/1/%d"%x for x in _n("ng_contact_form")]; con,job,lead=ids("ng_contact_form"),ids("ng_job_application_form"),ids("ng_lead_form")
if mode.startswith("one"):
    ok=mode=="one"
    b=send(v,P[0],1,["you@example.com"] if ok else [],"contact form")
    for k in lead[:1]:
        s0,b0,_=v.go(f"/info-collection/view-modal/{k}/2"); ck(s0==200 and len(forms(b0))==1,"pop-up enquiry",s0)
if mode=="forms":
    for p in P: send(v,p,1,["you@example.com"],"sent from")
    def empty(d):
        for k in d:
            if "sender_email" in k: d[k]=""
    b=send(v,P[0],0,[],"without the visitor's address",empty); ck(bool(b and forms(b)),"the form comes back with the error")
    def honey(d):
        k=[k for k in d if "middle_name" in k]; print("honeypot field in the form:",k or "none")
        for x in k: d[x]="filled"
    b=send(v,P[0],0,[],"with the hidden field filled in",honey); ck(bool(b and not forms(b)),"its sender sees the thank-you text")
    for n,L in("contact",con[:1]),("job application",job),("enquiry",lead):
        for i in L: 
            s,b,h=v.go(f"/info-collection/view-modal/{i}/2"); F=forms(b); ck(s==200 and len(F)==1 and "modal" in b,"pop-up",n,s,"forms",len(F),"cache",h.get("Cache-Control"))
            if n=="enquiry" and F:
                d=fill(F[0]); e,r=entries(),len(rc()); s,b,_=v.go(at(re.match(r"<form[^>]*>",F[0]).group(0),"action"),d,h=H); time.sleep(1); ck(s==200 and entries()-e==1 and rc()[r:]==["you@example.com"],"pop-up",n,"sent",s,"entries +%d"%(entries()-e),"mail to",rc()[r:] or "nobody")
    w=q("select value from (select data_text value from ezinfocollection_attribute) where value like 'http%'"); print("stored addresses of the page:",sorted({x[0] for x in w})[:4])
if mode=="refuse":
    page=ids("ng_landing_page")[:1] or ids("ng_article")[:1]; L=lead[0]; d=fill(first(v.go(f"/info-collection/view-modal/{L}")[1],"the pop-up"))
    def no(text,u,want,data=None,m=None):
        e,r=entries(),len(rc()); s,b,_=v.go(u,data,m,H); time.sleep(.5); ck(s in(want if isinstance(want,tuple) else (want,)) and entries()==e and len(rc())==r and not forms(b),text,re.sub(r"/\d+","/N",u),"answer",s)
    no("unknown id","/info-collection/view-modal/999999",404); no("unknown id","/info-collection/ajax-submit/999999",404,d); no("unknown id","/view-modal/999999",404); no("letters as id","/info-collection/view-modal/abc",404)
    no("content that is no form",f"/info-collection/view-modal/{page[0]}",404); no("content that is no form",f"/info-collection/ajax-submit/{page[0]}",404,d); no("form address opened without sending",f"/info-collection/ajax-submit/{L}",(404,405))
    clr=lambda: (subprocess.run("php bin/console cache:clear && php bin/console cache:pool:clear cache.app",shell=True,capture_output=True))
    o=q("select section_id from ezcontentobject where id=?",L)[0][0]; rows=q("select id,name from ezsection"); users=[i for i,n in rows if "user" in n.lower()][:1] or [2]
    q("update ezcontentobject set section_id=? where id=?",users[0],L); clr()
    s0=v.go(f"/view/content/{L}/full/1")[0]; print("page of the form in the section of the accounts:",s0)
    no("form the visitor may not read",f"/info-collection/view-modal/{L}",404); no("form the visitor may not read",f"/info-collection/ajax-submit/{L}",404,d); no("form the visitor may not read",f"/view-modal/{L}",404)
    q("update ezcontentobject set section_id=? where id=?",o,L); q("update ezcontentobject_tree set is_invisible=1,is_hidden=1 where contentobject_id=?",L); clr()
    no("hidden form",f"/info-collection/view-modal/{L}",404); no("hidden form",f"/info-collection/ajax-submit/{L}",404,d)
    q("update ezcontentobject_tree set is_invisible=0,is_hidden=0 where contentobject_id=?",L); clr(); s,b,_=v.go(f"/info-collection/view-modal/{L}"); ck(s==200 and forms(b),"the same form, visible again",s)
    s,b,_=v.go(f"/info-collection/view-modal/{L}/999999"); ck(s==200,"pop-up with an unknown page",s)
if mode=="more":
    import zlib
    clr=lambda: (subprocess.run("php bin/console cache:clear && php bin/console cache:pool:clear cache.app",shell=True,capture_output=True))
    L=lead[0]; words=lambda b: re.sub(r"\s+"," ",re.sub(r"<[^>]*>"," ",re.sub(r"(?s)<(script|style).*?</\1>","",b))).strip()
    # without the token of the form
    s,b,_=v.go(P[0]); f=first(b,P[0]); d=fill(f); tk=[k for k in d if "_token" in k]; print("token field in the form:",tk or "none"); a=at(re.match(r"<form[^>]*>",f).group(0),"action")
    for text,ch in("without the token",lambda d:[d.pop(k) for k in tk]),("with a wrong token",lambda d:[d.__setitem__(k,"wrong") for k in tk]):
        x=dict(d); ch(x); e,r=entries(),len(rc()); s,b,_=V().go(a,x,h=H); time.sleep(1); ck(s==200 and entries()==e and len(rc())==r and bool(forms(b)),"sent",text,"answer",s,"entries +%d"%(entries()-e),"form again" if forms(b) else "thank-you text")
    # the general window shows no more than the content's own page
    for t in("ng_article","ng_landing_page","ng_video","image","user"):
        i=ids(t)[:1]
        if not i: print("no content of type",t); continue
        s,b,_=v.go(f"/view-modal/{i[0]}"); s2,b2,_=v.go(f"/view/content/{i[0]}/full/1"); w=[x for x in re.findall(r"\w{4,}",words(b)) if x.lower() not in words(b2).lower()]
        print("window",t,s,len(words(b)),"characters, own page",s2,"words only in the window:",w[:8] or "none"); ck(s in(200,404) and not(s==200 and w),"window of",t)
        x,y,_=v.go(f"/view-modal/{i[0]}?viewType=full&layout=1"); ck(x==s and words(y)==words(b),"the address cannot choose another view")
    # a location id, and content from another subtree
    n=q("select main_node_id from ezcontentobject_tree where contentobject_id=?",L)[0][0]; s,b,_=v.go(f"/info-collection/view-modal/{n}"); owner=q("select c.identifier from ezcontentobject o join ezcontentclass c on c.id=o.contentclass_id and c.version=0 where o.id=?",n)
    print("location id of the form used as content id: answer",s,"that id is content of type",owner or "nothing"); ck(s==404 or (owner and owner[0][0] in("ng_contact_form","ng_job_application_form","ng_lead_form")),"a location id is not taken for the form")
    for sa in("/fh_eng","/bold_eng"):
        for i,t in(con[0],"contact form of the first site"),(L,"enquiry from Media"): print(sa,t,"window",v.go(f"{sa}/info-collection/view-modal/{i}")[0],"own page",v.go(f"{sa}/view/content/{i}/full/1")[0])
    # a siteaccess the visitor may not enter
    # every right to enter names only the first siteaccess, apart from the administrators'
    n=q("select max(id) from ezpolicy_limitation")[0][0]; keep=q("select id,identifier,policy_id from ezpolicy_limitation"); kv=q("select id,limitation_id,value from ezpolicy_limitation_value"); c=str(zlib.crc32(b"fh_eng"))
    P2=q("select p.id,r.name from ezpolicy p join ezrole r on r.id=p.role_id where p.module_name='user' and p.function_name='login' and r.name<>'Administrator'"); print("rights to enter:",len(P2),"of the roles",sorted({x[1] for x in P2}))
    for pid,_ in P2:
        lim=q("select id from ezpolicy_limitation where policy_id=? and identifier='SiteAccess'",pid)
        if not lim: n+=1; q("insert into ezpolicy_limitation (id,identifier,policy_id) values (?,'SiteAccess',?)",n,pid); lim=[(n,)]
        q("delete from ezpolicy_limitation_value where limitation_id=?",lim[0][0]); q("insert into ezpolicy_limitation_value (limitation_id,value) values (?,?)",lim[0][0],c)
    clr()
    w=V(); s0,b0,_=w.go("/bold_eng/"); s,b,_=w.go(f"/bold_eng/info-collection/view-modal/{L}"); e=entries(); s1,b1,_=w.go(f"/bold_eng/info-collection/ajax-submit/{L}",d,h=H); s2,b2,_=w.go(f"/bold_eng/view-modal/{con[0]}"); sf=w.go("/fh_eng/")[0]
    ck(sf==200 and (s0 in(401,403) or "_password" in b0),"the trial closed the siteaccess: front page of the closed one",s0,"of the open one",sf)
    ck(not forms(b) and not forms(b1) and not forms(b2) and entries()==e,"siteaccess without the right to enter: window",s,"sending",s1,"general window",s2)
    q("delete from ezpolicy_limitation"); q("delete from ezpolicy_limitation_value")
    for x in keep: q("insert into ezpolicy_limitation (id,identifier,policy_id) values (?,?,?)",*x)
    for x in kv: q("insert into ezpolicy_limitation_value (id,limitation_id,value) values (?,?,?)",*x)
    clr()
if mode.startswith("file"):
    import email,email.policy,glob,os,random,uuid
    why=mode[5:] or "good"; MAIL=RC+".mail"; J=job[0]; random.seed(7)
    pdf=b"%PDF-1.4\n"+random.randbytes(300001); docx=b"PK\x03\x04"+random.randbytes(40000)
    FAULT="Your file could not be sent"
    def logs(): return sum(l.count("InformationCollection action") for f in glob.glob("var/log/*.log") if "trial_info" not in f for l in open(f,errors="replace"))
    def job_form(text,files,mails,thanks,lines):
        s,b,_=v.go(f"/info-collection/view-modal/{J}/2"); f=first(b,"the job form"); d=fill(f); names=[at(t,"name") for t in re.findall(r"<input\b[^>]*>",f) if at(t,"type")=="file"]
        for k in [k for k in d if "newsletter" in k or "middle_name" in k]: d.pop(k)
        bd=uuid.uuid4().hex; o=b""
        for k,x in d.items(): o+=f'--{bd}\r\nContent-Disposition: form-data; name="{k}"\r\n\r\n{x}\r\n'.encode()
        for n in names:
            fn,ct,c=next((x for k,x in files.items() if k in n),("","application/octet-stream",b"")); o+=f'--{bd}\r\nContent-Disposition: form-data; name="{n}"; filename="{fn}"\r\nContent-Type: {ct}\r\n\r\n'.encode()+c+b"\r\n"
        o+=f"--{bd}--\r\n".encode(); e,rr,lg,ms=entries(),len(rc()),logs(),os.path.getsize(MAIL) if os.path.exists(MAIL) else 0
        q0=urllib.request.Request(urllib.parse.urljoin(B,at(re.match(r"<form[^>]*>",f).group(0),"action")),o,{**H,"Content-Type":"multipart/form-data; boundary="+bd})
        try: a=v.o.open(q0,timeout=240)
        except urllib.error.HTTPError as x: a=x
        s=a.code; b=a.read().decode("utf8","replace"); time.sleep(1); n=len(rc())-rr; got=not forms(b)
        ck(s==200 and entries()-e==1 and n==mails and got==thanks and (FAULT in html.unescape(b))==(not thanks) and logs()-lg==lines,why,text,"answer",s,"file fields",len(names),"entries +%d"%(entries()-e),"mails",n,"thank-you text" if got else "form again","'could not be sent' shown" if FAULT in html.unescape(b) else "no such error","log lines +%d"%(logs()-lg))
        if not got and FAULT not in html.unescape(b): print("errors in the form:",[re.sub(r"<[^>]*>|\s+"," ",x).strip()[:120] for x in re.findall(r'(?s)<(?:ul|span|div)[^>]*(?:error|invalid-feedback)[^>]*>(.*?)</(?:ul|span|div)>',b)][:6])
        st=[x[0] for x in q("select a.data_text from ezinfocollection_attribute a join ezcontentclass_attribute c on c.id=a.contentclass_attribute_id and c.version=0 where c.data_type_string='ezbinaryfile' and a.informationcollection_id=(select max(id) from ezinfocollection) order by a.id")]
        ck([x for x in st if x]==[x[0] for x in files.values()],"stored file names",st)
        if n:
            raw=open(MAIL,"rb").read()[ms:]; m=email.message_from_bytes(raw,policy=email.policy.default); att=list(m.iter_attachments()); want=list(files.values()) if why=="good" else []
            for p in att: print("attachment",p.get_filename(),p.get_content_type(),len(p.get_content()),"bytes")
            ck([(p.get_filename(),p.get_content_type(),p.get_content()) for p in att]==want,"the mail has exactly the uploaded files, byte by byte:",len(want))
    A={"sender_file_cv":("Résumé Trial.pdf","application/pdf",pdf)}; C={**A,"sender_motivation_letter":("letter.docx","application/vnd.openxmlformats-officedocument.wordprocessingml.document",docx)}
    m=0 if why in("none","server") else 1; l=0 if why=="good" else 1
    job_form("both files",C,m,why=="good",l); job_form("only the required file",A,m,why=="good",l)
    if why=="good":
        s0,b0,_=v.go(f"/info-collection/view-modal/{J}/2"); f=first(b0,"the job form"); d=fill(f); e,rr=entries(),len(rc()); s0,b0,_=v.go(at(re.match(r"<form[^>]*>",f).group(0),"action"),d,h=H); time.sleep(1)
        ck(s0==200 and entries()==e and len(rc())==rr and bool(forms(b0)),"without the required file: answer",s0,"entries +%d"%(entries()-e),"form again" if forms(b0) else "thank-you text","says:",re.findall(r"Value for required[^<]{0,90}",html.unescape(b0))[:3])
    e,rr,lg=entries(),len(rc()),logs(); b=send(v,P[0],1,["you@example.com"] if why in("good","off") else [],why+" form without a file, from"); ck(logs()-lg==(1 if why in("none","server") else 0),"its log lines +%d"%(logs()-lg))
if mode=="rules":
    import os,uuid
    J=job[0]; MAIL=RC+".mail"; PDF=("application.pdf","application/pdf",b"%PDF-1.4 trial"); cols=lambda t:[x[1] for x in q(f"pragma table_info({t})")]
    def copy(t,where,ch):
        c=cols(t)
        for row in q(f"select {','.join(c)} from {t} where {where}"):
            n={**dict(zip(c,row)),**ch(dict(zip(c,row)))}; q(f"insert into {t} ({','.join(c)}) values ({','.join('?'*len(c))})",*[n[x] for x in c])
    # one file may have 1 MB, and the job form gets a field for a number from 1 to 10
    q("update ezcontentclass_attribute set data_int1=1 where identifier='sender_file_cv'"); src=q("select id,contentclass_id from ezcontentclass_attribute where identifier='sender_message' and contentclass_id=(select contentclass_id from ezcontentobject where id=?) and version=0",J)[0][0]
    copy("ezcontentclass_attribute",f"id={src} and version=0",lambda o:{"id":900001,"identifier":"trial_number","data_type_string":"ibexa_integer" if NEW else "ezinteger","data_int1":1,"data_int2":10,"data_int3":None,"data_int4":3,"placement":99})
    copy("ezcontentobject_attribute",f"contentobject_id={J} and contentclassattribute_id={src}",lambda o:{"id":o["id"]+900000,("content_type_field_definition_id" if NEW else "contentclassattribute_id"):900001,"data_type_string":"ibexa_integer" if NEW else "ezinteger","data_int":None,"data_text":None,"sort_key_int":0,"sort_key_string":""})
    subprocess.run("php bin/console cache:clear && php bin/console cache:pool:clear cache.app",shell=True,capture_output=True)
    def post(text,site="",change=None,files=None,wrong=None):
        files={"sender_file_cv":PDF} if files is None else files; s,b,_=v.go(f"{site}/info-collection/view-modal/{J}/2"); f=first(b,"the job form"); d=fill(f); d={k:x for k,x in d.items() if "newsletter" not in k and "middle_name" not in k}
        N={re.search(r"\[(\w+)\]",k).group(1):k for k in d if "[" in k}; d[N["trial_number"]]="5"
        if change: change(d,N)
        bd=uuid.uuid4().hex; o=b"".join(f'--{bd}\r\nContent-Disposition: form-data; name="{k}"\r\n\r\n{x}\r\n'.encode() for k,x in d.items())
        for n in [at(t,"name") for t in re.findall(r"<input\b[^>]*>",f) if at(t,"type")=="file"]:
            fn,ct,c=next((x for k,x in files.items() if k in n),("","application/octet-stream",b"")); o+=f'--{bd}\r\nContent-Disposition: form-data; name="{n}"; filename="{fn}"\r\nContent-Type: {ct}\r\n\r\n'.encode()+c+b"\r\n"
        o+=f"--{bd}--\r\n".encode(); e,rr=entries(),len(rc()); a=urllib.request.Request(urllib.parse.urljoin(B,at(re.match(r"<form[^>]*>",f).group(0),"action")),o,{**H,"Content-Type":"multipart/form-data; boundary="+bd})
        try: a=v.o.open(a,timeout=240)
        except urllib.error.HTTPError as x: a=x
        s=a.code; b=a.read().decode("utf8","replace"); time.sleep(1); again=bool(forms(b)); got={}; ends=[x.start() for x in re.finditer(r'<div class="form-group',b)]+[len(b)]
        for i,j in zip(ends,ends[1:]):
            g=b[i:j]; u=re.search(r'(?s)<ul class="errors">(.*?)</ul>',g)
            if u: got[re.match(r'<div class="form-group (?:file-group |form-check )?([\w-]+)',g).group(1).replace("-","_")]=[html.unescape(re.sub(r"<[^>]*>","",x)).strip() for x in re.findall(r"(?s)<li>(.*?)</li>",u.group(1))]
        top=[html.unescape(re.sub(r"<[^>]*>","",x)).strip() for x in re.findall(r'(?s)<form[^>]*>\s*<ul class="errors">(.*?)</ul>',b)]
        ok=(s==200 and again and entries()==e and len(rc())==rr and list(got)==[wrong] and not top) if wrong else (s==200 and not again and entries()-e==1 and len(rc())-rr==1)
        ck(ok,(site or "/fh_eng"),text,"answer",s,"form again" if again else "thank-you text","entries +%d"%(entries()-e),"mails",len(rc())-rr,"errors at",got or "no field","on top",top or "none")
    def put(k,x): return lambda d,N: d.__setitem__(N[k],x)
    def no(k): return lambda d,N: d.pop(N[k],None)
    S2=[x for x in("/bold_ger","/fh_ger","/ger","/bold_eng") if v.go(f"{x}/info-collection/view-modal/{J}/2")[0]==200][:1]; print("second site:",S2 or "none")
    for site in [""]+S2:
        post("correct form",site); post("without the address",site,put("sender_email",""),wrong="sender_email"); post("without the required file",site,files={},wrong="sender_file_cv"); post("consent not ticked",site,no("gdpr_consent"),wrong="gdpr_consent")
    post("first name missing",change=put("sender_first_name",""),wrong="sender_first_name"); post("wrong address",change=put("sender_email","not-an-address"),wrong="sender_email")
    post("file of 1.5 MB, 1 MB allowed",files={"sender_file_cv":("big.pdf","application/pdf",b"%PDF"+b"x"*1500000)},wrong="sender_file_cv"); post("file over the limit of PHP",files={"sender_file_cv":("big.pdf","application/pdf",b"%PDF"+b"x"*2500000)},wrong="sender_file_cv")
    post("number too high",change=put("trial_number","99"),wrong="trial_number"); post("letters as number",change=put("trial_number","abc"),wrong="trial_number"); post("empty optional number",change=put("trial_number",""))
    q("update ezcontentclass_attribute set data_int4=0 where id=900001"); subprocess.run("php bin/console cache:clear && php bin/console cache:pool:clear cache.app",shell=True,capture_output=True)
if mode=="old":
    for p in("/",*P,f"/info-collection/view-modal/{lead[0]}"):
        s,b,_=v.go(p); F=forms(b); x=""
        if F:
            e=entries(); a=v.go(at(re.match(r"<form[^>]*>",F[0]).group(0),"action") or p,fill(F[0]),h=H); x=f"sending {a[0]} entries +{entries()-e}"
        ck(s<500 and " 500 " not in x+" ",re.sub(r"\d+","N",p),"answer",s,"forms",len(F),x)
if mode=="setting":
    for p in P: send(v,p,1,["setting@example.com"],"no recipient in the form, from")
if mode.startswith("none"):
    for p in P: send(v,p,1,[],"no recipient anywhere, from")
sys.exit(bool(bad))
