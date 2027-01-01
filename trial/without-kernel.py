#!/usr/bin/env python3
"""Turns a checkout of the project into one without the Exponential kernel: only its own settings, no package is changed.

without-kernel.py <project>, after Composer has removed the Legacy Bridge."""
import os
import re
import sys

root = sys.argv[1]


def edit(name, change):
    path = os.path.join(root, name)
    before = open(path).read()
    after = change(before)
    open(path, 'w').write(after)
    print(('changed: ' if after != before else 'was already so: ') + name)


for name in (
    'config/packages/ez_publish_legacy.yaml',
    'config/app/services/legacy.yaml',
    'src/EventListener/LegacyRequestListener.php',
    'src/EventListener/LegacyRestListener.php',
    'src/EventSubscriber/LegacyInjectedSettingsSubscriber.php',
):
    path = os.path.join(root, name)
    if os.path.exists(path):
        os.remove(path)
        print('removed: ' + name)
edit('config/bundles.php', lambda s: re.sub(r'(?m)^.*(EzPublishLegacyBundle|EzSystemsEzPlatformXmlTextFieldTypeBundle)::class.*\n', '', s))
edit('config/services.yaml', lambda s: re.sub(r'(?m)^    (ibexa\.site_access\.config\.\w+\.(legacy_mode|url_alias_router)|dfs_database_\w+):.*\n', '', s))


def siteaccesses(s):
    s = re.sub(r'(?m)^            # The Exponential 6 \(Legacy\) kernel.*\n', '', s)
    s = re.sub(r'(?m)^            legacy_group:\n(                - .*\n)+', '', s)
    s = re.sub(r'(?m)^        legacy_group:\n(            .*\n)+', '', s)
    return re.sub(r'(?m)^ +- legacy_(site|admin)\n', '', s)


edit('config/app/packages/ibexa_siteaccess.yaml', siteaccesses)
if os.path.exists(os.path.join(root, 'ezpublish_legacy')):
    sys.exit('The Exponential kernel is still there.')
print('The project has no Exponential kernel.')
