import sqlite3,sys,hashlib
d=sqlite3.connect(sys.argv[1])
for t,n,q in d.execute("select type,name,sql from sqlite_master where name not like 'sqlite_%' order by type desc,name").fetchall():
    if t=='table':
        r=sorted(repr(x) for x in d.execute('select * from "%s"'%n)); print('table',n,len(r),'rows',hashlib.md5('\n'.join(r).encode()).hexdigest()[:8],hashlib.md5((q or '').encode()).hexdigest()[:8])
    else: print(t,n)
