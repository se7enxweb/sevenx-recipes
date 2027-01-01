import os,re,sys
p='.env' if sys.argv[1]=='own_env' else '.env.local'
t=re.sub(r'^APP_SECRET=.*\n','',open(p).read(),flags=re.M)
m='###> se7enxweb/exponential-platform-dxp ###\n'; o='APP_SECRET='+os.environ['OWN']+'\n'
inside=p=='.env' and m in t
open(p,'w').write(t.replace(m,m+o) if inside else t+'\n'+o)
print('  own secret in',p+', inside the block of the recipe:',inside)
