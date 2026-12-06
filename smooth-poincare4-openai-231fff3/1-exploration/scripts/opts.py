import json, sys, subprocess, re, collections
d = json.load(open(sys.argv[1])); repo = sys.argv[2]
c = collections.Counter()
for m, (sha, _) in d['modules'].items():
    src = subprocess.run(['git','-C',repo,'cat-file','blob',sha],capture_output=True,check=True).stdout.decode()
    for x in re.findall(r'set_option\s+([\w.]+)(?:\s+(\S+))?', src): c[x] += 1
for k, v in c.most_common(): print(v, *k)
