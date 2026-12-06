import json, sys, subprocess
d = json.load(open(sys.argv[1])); repo = sys.argv[4]
def tree(f):
    t = {}
    for line in open(f, encoding='utf-8'):
        meta, path = line.rstrip('\n').split('\t', 1); t[path] = meta.split()[2]
    return t
old = tree(sys.argv[2])
sf = set(l.split()[1] for l in open(sys.argv[3]) if l.startswith('M '))
mods = d['modules']
import re
IMP = re.compile(r'^\s*(?:(?:public|private)\s+)?(?:meta\s+)?import\s+(?:all\s+)?(.+)$')
deps = {}
for m, (sha, size) in mods.items():
    data = subprocess.run(['git', '-C', repo, 'cat-file', 'blob', sha], capture_output=True, check=True).stdout.decode()
    deps[m] = [n for ln in data.splitlines() if (mm := IMP.match(ln)) for n in mm.group(1).split() if n.startswith('OAI')]
path = lambda m: 'lean/' + m.replace('.', '/') + '.lean'
same = {m for m in mods if m in sf and old.get(path(m)) == mods[m][0]}
reuse = set(same)
changed = True
while changed:
    changed = False
    for m in list(reuse):
        if any(x not in reuse for x in deps[m]): reuse.discard(m); changed = True
insf = {m for m in mods if m in sf}
existed = {m for m in mods if path(m) in old}
print('in sluiting', len(mods), sum(v[1] for v in mods.values()))
print('bestond op 3344da5', len(existed))
print('in zonnebloemsluiting', len(insf))
print('  waarvan bron gelijk', len(same))
print('  herbruikbaar (bron en alle OAI-imports gelijk)', len(reuse), sum(mods[m][1] for m in reuse))
rest = set(mods) - reuse
print('te bouwen', len(rest), sum(mods[m][1] for m in rest))
import collections
print(collections.Counter('.'.join(m.split('.')[:2]) for m in rest).most_common())
print(collections.Counter('.'.join(m.split('.')[:2]) for m in reuse).most_common())
big = sorted(rest, key=lambda m: -mods[m][1])[:10]
for m in big: print(mods[m][1], m)
