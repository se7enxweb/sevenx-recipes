# symfony.lock of the template + the entries a real Flex run added; existing entries stay as they are
import json,sys,os
old,flex,root,out=sys.argv[1:5]; raw=open(old).read(); a=json.loads(raw); b=json.load(open(flex)); n0=len(a)
print('entries changed by Flex (kept as they were):',[k for k in a if k in b and a[k]!=b[k]],'gone in Flex result:',[k for k in a if k not in b])
new={k:v for k,v in b.items() if k not in a}
for k,v in new.items():
    if 'files' in v and any(not os.path.exists(os.path.join(root,f)) for f in v['files']): print('without its file list:',k,len(v['files'])); del v['files']
srt=list(a)==sorted(a); a.update(new); a=dict(sorted(a.items())) if srt else a
l=raw.split('\n')[1]; out_=json.dumps(a,indent=len(l)-len(l.lstrip()),ensure_ascii=False)+('\n' if raw.endswith('\n') else ''); open(out,'w').write(out_)
import difflib
d=[x for x in difflib.unified_diff(raw.splitlines(),out_.splitlines(),lineterm='',n=0) if x[:1] in '+-' and x[:3] not in('+++','---')]
print('entries',n0,'->',len(a),'; lines added',sum(x[0]=='+' for x in d),'removed',[x for x in d if x[0]=='-'][:5]); print('new:',' '.join(new))
