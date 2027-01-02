# the line "conflict" of composer.json that the older template has: it refuses the corrected jwt 4.3.3
s=open('composer.json').read(); a='"lcobucci/jwt": "<4.3.1 || >4.3.1 <5.6.2"'; assert s.count(a)==1
open('composer.json','w').write(s.replace(a,'"lcobucci/jwt": "<4.3.3 || >=5.0 <5.6.3 || >=5.7 <5.7.1"'))
