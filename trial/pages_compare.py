"""Compares two lists of pages.py: pages_compare.py <before> <after>. Says what answers no more, what opens, and what changes its view."""
import collections, json, sys
def read(name): return {(r['site'], r['kind'], r['path']): r for r in map(json.loads, open(name))}
before, after = read(sys.argv[1]), read(sys.argv[2])
if len(before) < 300 or before.keys() != after.keys(): sys.exit(f'WRONG: {len(before)} and {len(after)} answers, not the same addresses')
is_open = lambda r: 200 <= r['code'] < 400 and not r.get('form')
short = lambda r: f"{r['code']}{' sign-in' if r.get('form') else ''} [{r.get('view','')}] {r.get('title','')}{' -> ' + r['to'] if r.get('to') else ''}"
groups, shown, wrong = collections.Counter(), collections.Counter(), 0
for key, a in before.items():
    b = after[key]
    view = lambda r: (r.get('view') or '').split(' ')[:2]
    if b['code'] == 0: what = 'NO ANSWER'
    elif is_open(b) and not is_open(a): what = 'OPENS'
    elif is_open(a) and not is_open(b): what = 'answers no more'
    elif view(a) != view(b): what = 'changes its view'
    elif (a['code'], a.get('form'), a.get('to')) != (b['code'], b.get('form'), b.get('to')): what = 'changes its answer'
    else: what = 'same'
    groups[key[0], key[1], what] += 1
    if what == 'same': continue
    if what in ('NO ANSWER', 'OPENS') or key[1] in ('own', 'file'): wrong += 1; print('WRONG', end=' ')
    shown[key[0], key[1], what] += 1
    if shown[key[0], key[1], what] <= 12: print(f'{what}: {key[0]} {key[1]} {key[2]}: {short(a)}  =>  {short(b)}')
for key in sorted(groups): print('sum', *key, groups[key])
if wrong: sys.exit(f'WRONG: {wrong} addresses open, or are content or files of the site itself and changed')
print('right: nothing opens, and the addresses of the site itself and its files answer as before')
