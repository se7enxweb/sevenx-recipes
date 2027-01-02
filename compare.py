"""The state of each test before and after: compare.py <before.xml> <after.xml>. Fails if nothing newly runs or a test fails after."""
import sys
import xml.etree.ElementTree as E


def read(name):
    states = {}
    for case in E.parse(name).iter('testcase'):
        state = next((c.tag for c in case if c.tag in ('skipped', 'failure', 'error', 'warning')), 'passed')
        states[case.get('class') + '::' + case.get('name')] = state
    return states


before, after = read(sys.argv[1]), read(sys.argv[2])
for name, states in (('before', before), ('after', after)):
    print(name, {s: list(states.values()).count(s) for s in sorted(set(states.values()))}, 'of', len(states))
changed = sorted(k for k in before.keys() | after.keys() if before.get(k) != after.get(k))
counts = {}
for k in changed:
    pair = f'{before.get(k)} -> {after.get(k)}'
    counts.setdefault(pair, []).append(k)
for pair, names in counts.items():
    print(f'== {pair}: {len(names)}')
    shown = names if not pair.endswith('passed') else names[:15]
    print('\n'.join('  ' + n for n in shown))
bad = [k for k, s in after.items() if s in ('failure', 'error')]
newly = sum(1 for k in changed if before.get(k) == 'skipped' and after.get(k) not in ('skipped', None))
print('newly run:', newly, 'failing after:', len(bad))
sys.exit(1 if bad or not newly else 0)
