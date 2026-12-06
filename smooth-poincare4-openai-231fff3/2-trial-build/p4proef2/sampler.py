# sampler.py <uitvoer.tsv> <stopbestand> <lean-binary>
# Eigen script (poincare4 fase 2). Leest elke 0,5 s /proc en de cgroup; schrijft per lean-proces
# (pid, module) de laatst geziene VmHWM, plus begin/eind en de cgroup-waarden. Leest alleen.
# Reeks (.cgroup): t_s, aantal lean-processen, memory.current B, memory.peak B, som VmRSS lean B.
import os, sys, time

out, stopf, leanbin = sys.argv[1], sys.argv[2], os.path.realpath(sys.argv[3])

def rd(p):
    try:
        with open(p) as f:
            return f.read()
    except OSError:
        return None

def cg(name):
    v = rd('/sys/fs/cgroup/' + name)
    return int(v) if v and v.strip().isdigit() else -1

procs = {}   # pid -> dict
series = open(out + '.cgroup', 'w')
t0 = time.time()
while not os.path.exists(stopf):
    now = time.time()
    seen = set(); rss_sum = 0
    for pid in os.listdir('/proc'):
        if not pid.isdigit():
            continue
        try:
            exe = os.path.realpath('/proc/%s/exe' % pid)
        except OSError:
            continue
        if exe != leanbin:
            continue
        cmd = rd('/proc/%s/cmdline' % pid)
        st = rd('/proc/%s/status' % pid)
        if not cmd or not st:
            continue
        args = cmd.split('\0')
        src = next((a for a in args if a.endswith('.lean')), '?')
        hwm = rss = 0
        for line in st.splitlines():
            if line.startswith('VmHWM:'):
                hwm = int(line.split()[1])
            elif line.startswith('VmRSS:'):
                rss = int(line.split()[1])
        p = procs.setdefault(pid + ':' + src, {'src': src, 'first': now, 'hwm': 0})
        p['last'] = now
        p['hwm'] = max(p['hwm'], hwm)
        p['cgpeak'] = cg('memory.peak')
        rss_sum += rss
        seen.add(pid)
    series.write('%.1f\t%d\t%d\t%d\t%d\n' % (now - t0, len(seen), cg('memory.current'), cg('memory.peak'), rss_sum * 1024))
    series.flush()
    time.sleep(0.5)
series.close()
with open(out, 'w') as f:
    f.write('bron\teerst_gezien_s\tlaatst_gezien_s\tVmHWM_kB\tcgroup_memory.peak_bij_laatste_meting_B\n')
    for k, p in sorted(procs.items(), key=lambda kv: kv[1]['first']):
        f.write('%s\t%.1f\t%.1f\t%d\t%d\n' % (p['src'], p['first'] - t0, p['last'] - t0, p['hwm'], p['cgpeak']))
