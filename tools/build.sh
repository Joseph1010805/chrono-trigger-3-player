#!/bin/bash
# Builds the three patches.  rom/ct3p.sfc = 3 Player + FMV (what the tests use);
# dist/*.bps = patches for a plain US ROM (CRC32 2D206BF7).
cd C:/Users/Deck/ChronoMods
for v in both 3p fmv; do
  cp rom/ct_msu_clean.sfc out/b_$v.sfc
  ./tools/asar/asar.exe --no-title-check src/build_$v.asm out/b_$v.sfc 2>&1 | grep -v DEPRECATION | grep -v "^$" | grep -iv "warnpc\" is deprecated" ; s=${PIPESTATUS[0]}
  [ "$s" = 0 ] || { echo "build $v FAILED"; cp rom/ct_msu_clean.sfc rom/ct3p.sfc; exit 1; }
done
cp out/b_both.sfc rom/ct3p.sfc
mkdir -p dist
python tools/mkbps.py rom/ct_plain_noheader.sfc out/b_3p.sfc   "dist/Chrono Trigger - 3 Player.bps" >/dev/null
python tools/mkbps.py rom/ct_plain_noheader.sfc out/b_fmv.sfc  "dist/Chrono Trigger - FMV.bps" >/dev/null
python tools/mkbps.py rom/ct_plain_noheader.sfc out/b_both.sfc "dist/Chrono Trigger - 3 Player + FMV.bps" >/dev/null
cp fmv/encode.py fmv/psxiso.py fmv/make_videos.py dist/fmv_kit/ 2>/dev/null
# Chrono Trigger Plus editions (base: ctplus/CT+.smc, CTSE 3.0)
if [ -f ctplus/CT+.smc ]; then
  mkdir -p "dist/CT+"
  for v in 3p fmv both; do
    cp ctplus/CT+.smc out/c_$v.sfc
    ./tools/asar/asar.exe --no-title-check src/build_ctp_$v.asm out/c_$v.sfc 2>&1 | grep -iv deprecat | grep -v "^$"; s=${PIPESTATUS[0]}
    [ "$s" = 0 ] || { echo "CT+ build $v FAILED"; exit 1; }
  done
  python tools/mkbps.py ctplus/CT+.smc out/c_3p.sfc   "dist/CT+/Chrono Trigger Plus - 3 Player.bps" >/dev/null
  python tools/mkbps.py ctplus/CT+.smc out/c_fmv.sfc  "dist/CT+/Chrono Trigger Plus - FMV.bps" >/dev/null
  python tools/mkbps.py ctplus/CT+.smc out/c_both.sfc "dist/CT+/Chrono Trigger Plus - 3 Player + FMV.bps" >/dev/null
fi
python - <<'PY'
a=open('rom/ct_msu_clean.sfc','rb').read(); b=open('rom/ct3p.sfc','rb').read()
d=[i for i in range(len(a)) if a[i]!=b[i]]
print('changed bytes', len(d), '- built 3 Player, FMV, 3 Player + FMV; patches in dist/')
PY
