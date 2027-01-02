# text.py <page>: title, headings, style sheets and the beginning of the visible text, addresses masked
import re,sys
s=open(sys.argv[1],encoding='utf8',errors='replace').read()
m=lambda t:re.sub(r'(G|GTM|UA|AW)-[A-Z0-9]{6,}','<ID>',re.sub(r'[\w.+-]+@[\w-]+\.[\w.]+','<address>',re.sub(r'\s+',' ',t))).strip()
print('   title:',[m(x)[:100] for x in re.findall(r'<title[^>]*>(.*?)</title>',s,re.S)][:2],'ends with </html>:',s.rstrip().endswith('</html>'))
print('   headings:',[m(re.sub('<[^>]+>','',x))[:60] for x in re.findall(r'<h[1-3][^>]*>(.*?)</h[1-3]>',s,re.S)][:12])
print('   css/js:',re.findall(r'(?:href|src)="([^"]+\.(?:css|js)[^"]*)"',s)[:8])
b=re.sub(r'<(script|style).*?</\1>','',s,flags=re.S); print('   text:',m(re.sub('<[^>]+>',' ',b))[:700])
