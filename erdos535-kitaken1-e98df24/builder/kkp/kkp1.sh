#!/usr/bin/env bash
# kkp1.sh: PROEFSTAP deel 1, alleen lezen. Welk bestand is "ontbreekt" en welk "extra" in src/math tegen 3344da5.
set -uo pipefail
echo "start $(date -u +%FT%TZ)"
G() { env -i PATH=/usr/bin:/bin HOME=/nonexistent GIT_NO_LAZY_FETCH=1 GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null git -c core.fsmonitor=false -c protocol.allow=never -c core.quotePath=false "$@"; }
REPO=/work/sunflower-3344da5/src/math
echo "HEAD: $(G -C "$REPO" rev-parse HEAD)"
T=/tmp/kkp1; rm -rf $T; mkdir -p $T
# boom met -z (ruwe bytes), alleen blobs onder lean/OAI
G -C "$REPO" ls-tree -r -z HEAD -- lean/OAI > $T/tree.z
python3 -I - "$REPO" "$T/tree.z" <<'PY'
import os, sys, hashlib, subprocess
repo, tz = sys.argv[1], sys.argv[2]
ents = [e for e in open(tz,'rb').read().split(b'\0') if e]
tree = {}
for e in ents:
    meta, path = e.split(b'\t',1)
    mode, typ, oid = meta.split(b' ')
    if typ == b'blob': tree[path] = (mode.decode(), oid.decode())
print("blobs in boom:", len(tree))
base = os.path.join(repo.encode(), b'lean')
work = set()
for d, dirs, files in os.walk(os.path.join(base, b'OAI')):
    for f in files:
        work.add(os.path.relpath(os.path.join(d,f), repo.encode()))
print("bestanden in werkmap onder lean/OAI:", len(work))
def gh(p):
    data = open(p,'rb').read()
    return hashlib.sha1(b'blob %d\0' % len(data) + data).hexdigest(), len(data)
missing = sorted(set(tree) - work); extra = sorted(work - set(tree))
for kind, lst in (("ONTBREEKT (in boom, niet in werkmap)", missing), ("EXTRA (in werkmap, niet in boom)", extra)):
    print("---", kind, len(lst))
    for p in lst:
        print("  naam (repr):", repr(p))
        print("  bytes (hex):", p.hex())
        try: print("  utf8:", p.decode('utf-8'))
        except Exception as ex: print("  geen geldige utf-8:", ex)
        if p in tree: print("  mode/blob in boom:", tree[p])
        full = os.path.join(repo.encode(), p)
        if os.path.lexists(full):
            st = os.lstat(full); print("  lstat: mode %o size %d islink %s" % (st.st_mode, st.st_size, os.path.islink(full)))
            if not os.path.islink(full): print("  git-blob-id werkbestand, bytes:", gh(full))
import unicodedata
print("--- vergelijking per paar")
for m in missing:
    for x in extra:
        mu, xu = m.decode('utf-8','replace'), x.decode('utf-8','replace')
        print("  NFC gelijk:", unicodedata.normalize('NFC',mu)==unicodedata.normalize('NFC',xu),
              " NFD gelijk:", unicodedata.normalize('NFD',mu)==unicodedata.normalize('NFD',xu),
              " casefold gelijk:", mu.casefold()==xu.casefold())
        if m in tree:
            xf = os.path.join(repo.encode(), x)
            if os.path.isfile(xf): print("  blob boom == blob extra werkbestand:", tree[m][1] == gh(xf)[0])
# ook: niet-ASCII namen in de boom en niet-.lean in extra
na = [p for p in tree if any(b>127 for b in p)]
print("niet-ASCII namen in boom:", len(na)); [print("  ", repr(p)) for p in na[:10]]
PY
echo "--- sparse-checkout patronen"; G -C "$REPO" sparse-checkout list 2>&1 | head
echo "--- git status (kort, alleen lean/OAI)"; G -C "$REPO" status --porcelain=v1 -z -- lean/OAI | tr '\0' '\n' | head -20
echo "einde $(date -u +%FT%TZ)"
