"""Writes settings for one siteaccess of Exponential: every module that is there keeps its answer, any other address is not found.
rules.py <ezpublish_legacy> <settings file> <file for the list of views>"""
import pathlib, re, sys
legacy, settings, views = (pathlib.Path(a) for a in sys.argv[1:4])
modules = {}
for pattern in ('kernel/*/module.php', 'kernel/private/modules/*/module.php', 'extension/*/modules/*/module.php'):
    for file in legacy.glob(pattern):
        text = file.read_text('utf8', 'replace')
        modules.setdefault(file.parent.name, set()).update(re.findall(r"""\$ViewList\[\s*['"]([^'"]+)['"]\s*\]""", text))
if 'content' not in modules or 'user' not in modules or len(modules) < 30:
    sys.exit(f'WRONG: only {len(modules)} modules found')
rules = ['access;disable', 'moduleall', 'access;enable'] + [f'module;{name}' for name in sorted(modules)]
settings.parent.mkdir(parents=True, exist_ok=True)
settings.write_text('<?php /* #?ini charset="utf-8"?\n\n[SiteAccessRules]\nRules[]\n' + ''.join(f'Rules[]={r}\n' for r in rules) + '*/ ?>\n')
views.write_text(''.join(f'/{m}/{v}\n' for m in sorted(modules) for v in (sorted(modules[m]) or [''])))
print(len(modules), 'modules:', ' '.join(sorted(modules)))
