set -u
echo 'Script sha256: a425ee7478c883fbe05e13f889b99e4a20aee71c8fde9ce0141c98be7c753341  /buildq/files/kchk3/kchk-rustupcheck.sh'
echo 'a425ee7478c883fbe05e13f889b99e4a20aee71c8fde9ce0141c98be7c753341  /buildq/files/kchk3/kchk-rustupcheck.sh' | sha256sum -c - || exit 30
exec bash /buildq/files/kchk3/kchk-rustupcheck.sh 2>&1
