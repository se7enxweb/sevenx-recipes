"""Compares two lists of access.py: compare.py <before> <after>. Ends with 1 if an address opens something that was closed."""
import collections, re, sys
def read(name):
    lists = collections.OrderedDict()
    for line in open(name):
        m = re.match(r'(.+?) (/\S*): (\d+), (asks for the sign-in|no sign-in form), (.*)$', line.rstrip('\n'))
        if m: lists[m[1], m[2]] = (int(m[3]), m[4] == 'asks for the sign-in', m[5])
    return lists
before, after = read(sys.argv[1]), read(sys.argv[2])
if len(before) < 300 or before.keys() != after.keys():
    sys.exit(f'WRONG: {len(before)} and {len(after)} answers, not the same addresses')
is_open = lambda a: 0 < a[0] < 400 and not a[1]
# the only addresses that may change, and only from the sign-in page to 404: their first word is no module
# ("users", "var", the name of a second siteaccess behind the first, and two aliases that exist only in English)
unknown = re.compile(r'(?:/(?:fh_eng|bold_eng|bold_ger))*//?(?:there-is-|There-Is-|%74here-is-|keine-|nothing\.html|no-module/|C(?:ontent|ONTENT)/|index\.php/|users/|var/)|(?:/(?:fh_eng|bold_eng|bold_ger))+/fh_eng(?:/|$)|/bold_ger/trialoffer(?:moved)?$')
unexpected = 0
counts, opened, other = collections.Counter(), 0, collections.Counter()
for key in before:
    a, b = before[key], after[key]
    counts[key[0]] += 1
    if b[0] == 0 or (is_open(b) and not is_open(a)):
        opened += 1; print('MORE ACCESS or no answer', *key, a, '->', b)
    elif a != b:
        other[key[0]] += 1; print('changed', *key, a, '->', b)
        # expected is only: the sign-in page before, 404 now
        if a[:2] != b[:2] and not (unknown.match(key[1]) and a[1] and b[0] == 404 and not b[1]):
            unexpected += 1; print('UNEXPECTED', *key)
who = collections.defaultdict(dict)
for (person, path), answer in before.items(): who[person][path] = answer
differ = sum(1 for path, answer in who['editor'].items() if who['visitor'].get(path) != answer)
print('compared:', dict(counts), 'changed:', dict(other), f'the editor gets another answer than a visitor at {differ} addresses')
if not who['editor'] or not differ: sys.exit('WRONG: the editor was not signed in')
if opened: sys.exit(f'WRONG: {opened} addresses')
if unexpected: sys.exit(f'WRONG: {unexpected} addresses changed that should not')
print('right: no address opens something that was closed')
