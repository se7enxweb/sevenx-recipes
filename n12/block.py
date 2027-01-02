# block.py <README.md>: the commands of the quick start from step 3 on, as they stand there
import re,sys
s=open(sys.argv[1]).read(); b=re.search(r'## Quick Start\n.*?```bash\n(.*?)```',s,re.S)[1]; b=b[b.index('# 3. '):]
for l in b.split('\n'):
    l=re.sub(r'\s+#.*$','',l) if not l.startswith('#') else ''
    if l.strip(): print(l.rstrip())
