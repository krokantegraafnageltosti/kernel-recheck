import json, sys, subprocess, re
d = json.load(open(sys.argv[1])); repo = sys.argv[2]
pat = re.compile(r'instance')
key = re.compile(r'sphere|ChartedSpace|IsManifold|EuclideanSpace|ModelWithCorners|HomotopyEquiv|Diffeomorph|Fact \(|finrank|T2Space|contDiffGroupoid', re.I)
for m, (sha, _) in sorted(d['modules'].items()):
    src = subprocess.run(['git','-C',repo,'cat-file','blob',sha],capture_output=True,check=True).stdout.decode()
    lines = src.splitlines()
    for i, ln in enumerate(lines):
        if re.match(r'^\s*(@\[[^\]]*\]\s*)?(private\s+|protected\s+)?(noncomputable\s+)?(scoped(\[[^\]]*\])?\s+|local\s+)?(noncomputable\s+)?instance\b', ln):
            blob = ' '.join(lines[i:i+3])
            if key.search(blob) and not re.search(r'\blocal\b', ln):
                print(m, i+1, blob[:200])
