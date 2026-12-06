import json, sys, subprocess, re
d = json.load(open(sys.argv[1])); repo = sys.argv[2]
# strip comments (nested block comments, line comments) and string literals roughly
def strip(src):
    out, i, depth, n = [], 0, 0, len(src)
    while i < n:
        if src.startswith('/-', i): depth += 1; i += 2; continue
        if depth and src.startswith('-/', i): depth -= 1; i += 2; continue
        if depth: out.append('\n' if src[i]=='\n' else ' '); i += 1; continue
        if src.startswith('--', i):
            j = src.find('\n', i); j = n if j < 0 else j; out.append(' '*(j-i)); i = j; continue
        out.append(src[i]); i += 1
    return ''.join(out)
KW = ['sorry', 'admit', 'axiom', 'native_decide', 'implemented_by', 'extern', 'unsafe', 'opaque',
      'decide +kernel', 'ofReduceBool', 'trustCompiler', 'run_cmd', 'run_tac', '#eval', 'initialize',
      'builtin_initialize', 'macro', 'elab', 'syntax', 'set_option', 'debug.skipKernelTC', 'IO.', 'System.']
pat = {k: re.compile(r'(?<![\w.])' + re.escape(k) + (r'(?![\w])' if k[-1].isalnum() else '')) for k in KW}
hits = {k: [] for k in KW}
for m, (sha, _) in sorted(d['modules'].items()):
    src = subprocess.run(['git', '-C', repo, 'cat-file', 'blob', sha], capture_output=True, check=True).stdout.decode()
    code = strip(src)
    for ln_no, ln in enumerate(code.splitlines(), 1):
        for k, p in pat.items():
            if p.search(ln): hits[k].append((m, ln_no, ln.strip()[:160]))
for k in KW:
    print(f'== {k}: {len(hits[k])}')
    for h in hits[k][:int(sys.argv[3])]: print('  ', *h)
