import subprocess, sys, re, json
repo, root = sys.argv[1], sys.argv[2]
tree = {}
for line in open(sys.argv[3], encoding='utf-8'):
    meta, path = line.rstrip('\n').split('\t', 1)
    _, typ, sha = meta.split()
    tree[path] = sha
def path_of(mod): return 'lean/' + mod.replace('.', '/') + '.lean'
def git(args, inp=None):
    return subprocess.run(['git', '-C', repo] + args, input=inp, capture_output=True, check=True).stdout
def fetch(shas):
    # explicit batched fetch of missing blobs
    git(['-c', 'fetch.negotiationAlgorithm=noop', 'fetch', '-q', 'origin', '--no-tags',
         '--no-write-fetch-head', '--recurse-submodules=no', '--filter=blob:none', '--stdin'],
        ('\n'.join(shas) + '\n').encode())
IMP = re.compile(r'^\s*(?:(?:public|private)\s+)?(?:meta\s+)?import\s+(?:all\s+)?(.+)$')
seen, ext, sizes, frontier, missing = set(), {}, {}, [root], []
order = []
while frontier:
    batch = [m for m in frontier if m not in seen]
    seen.update(batch)
    shas = [tree[path_of(m)] for m in batch if path_of(m) in tree]
    missing += [m for m in batch if path_of(m) not in tree]
    for i in range(0, len(shas), 500):
        fetch(shas[i:i+500])
    nxt = []
    for m in batch:
        p = path_of(m)
        if p not in tree: continue
        data = git(['cat-file', 'blob', tree[p]])
        sizes[m] = len(data)
        order.append(m)
        for ln in data.decode('utf-8').splitlines():
            s = ln.strip()
            if s == '' or s.startswith('--') or s == 'module' or s.startswith('/-') : 
                pass
            mm = IMP.match(ln)
            if mm:
                for name in mm.group(1).split():
                    if name.startswith('OAI'): nxt.append(name)
                    else: ext[name] = ext.get(name, 0) + 1
    frontier = nxt
    print('laag', len(batch), 'totaal', len(seen), file=sys.stderr)
json.dump({'modules': {m: [tree[path_of(m)], sizes[m]] for m in order}, 'external': ext, 'missing': missing},
          open(sys.argv[4], 'w'), indent=0, sort_keys=True)
print(len(order), sum(sizes.values()), len(missing))
