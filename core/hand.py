import re,sys,os
b='config/bundles.php'; r='config/routes/netgen_layouts.yaml'; s=open(b).read()
N=['Netgen\\Bundle\\LayoutsBundle\\NetgenLayoutsBundle','Netgen\\Bundle\\LayoutsAdminBundle\\NetgenLayoutsAdminBundle']
if sys.argv[1]=='break':
    for n in N:
        t=re.sub(r'(?m)^ *'+re.escape(n)+r'::class => .*\n','',s); assert t!=s,n; s=t
    os.remove(r)
else:
    i=s.rindex('];'); s=s[:i]+''.join("    %s::class => ['all' => true],\n"%n for n in N)+s[i:]
    open(r,'w').write('netgen_layouts:\n    resource: "@NetgenLayoutsBundle/Resources/config/routing.yaml"\n    prefix: "%netgen_layouts.route_prefix%"\n')
open(b,'w').write(s)
