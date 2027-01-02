# settings.py: the preset identifiers of the demo are emptied, as in the pull requests
import glob,re
n=0
for f in glob.glob('src/LegacySettings/siteaccess/*/bcwebsitestatistics.ini.append.php')+glob.glob('src/ezpublish_legacy/app/settings/siteaccess/*/bcwebsitestatistics.ini.append.php'):
    s=open(f).read(); t,k=re.subn(r'(?m)^Urchin=\S+$','# Your Google measurement ID. While it is empty, the pages load no statistics script.\nUrchin=',s); n+=k; open(f,'w').write(t)
for f in glob.glob('config/app/server/dev/app.yaml'):
    s=open(f).read(); t,k=re.subn(r"(google_tag_manager_code:) '[^']+'",r"\1 ''",s); n+=k; open(f,'w').write(t)
print('settings emptied:',n)
