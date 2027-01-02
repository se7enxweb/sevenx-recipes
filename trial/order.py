# order.py <own.json: the editor without our tags> <with.json> <none|group|siteaccess>: are the editor's or project's own buttons all there, in their order, and where are ours
import json,sys
own,new=(json.load(open(f)) for f in sys.argv[1:3]); how=sys.argv[3]; bad=0
def say(g,t):
    global bad; bad+=not g; print('   ','PASS' if g else 'FAIL',t)
for k in ('ezadd','text'):
    o,n=own[k] or [],new[k] or []; ours=[x for x in n if x not in o]
    say([x for x in n if x in o]==o,f'{k}: all {len(o)} own buttons are there, in their order')
    print('    NOTE',k,'ours:',len(ours),'| all:',' '.join(n[:30]))
    if how=='none': say(len(ours)>0 and n[:len(o)]==o,f'{k}: ours are there and come after the own ones')
if how=='group':
    say(new['ezadd'][:3]==['eztable','callout','ezheading'] and 'faq' not in new['ezadd'],'the order of the project wins, and a tag it hides stays hidden'); say(new['text'][0]=='abbreviation','the same for the toolbar of selected text')
sys.exit(1 if bad else 0)
