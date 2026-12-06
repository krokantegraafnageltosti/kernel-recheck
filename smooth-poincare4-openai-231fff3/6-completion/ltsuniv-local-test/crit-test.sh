S=$1; eval "$(sed -n '/^stuck()/p; /^oordeel()/,/^}/p' $2)"
RC=0 NERR=0 NWARN=0; oordeel P "x"
# toy fout, met verwachte tekst aangepast via sed
sed 's/A\.{u_1} 4/PoincareConjecture.SmoothConjectureFor 4/; s/^  A\.{u} 4$/  LtsP4.SmoothConjectureFor 5/' ../toy.out > $S/N.out
printf 'theorem n : 1 = 1 := rfl\n' > $S/src/N.lean
RC=1 NERR=2 NWARN=0; oordeel N "LtsP4.SmoothConjectureFor 5"; oordeel N "LtsP4.SmoothConjectureFor 4"
