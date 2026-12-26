#!/bin/sh
# T368 D9: the 40/80 DISPLAY key and RUN/STOP + RESTORE on the REAL KERNAL (local bench, never in CI: the ROM files live outside the repository). The machine starts in 40 and in 80
# columns; twice the switch is set to the other value at READY and RUN/STOP + RESTORE is pressed. Checked: the KERNAL's screen ($D7), READY on it, the 40/80 switch in $D505.
# Printed: the core's activity words and the changes of the VIC's picture after it, the numbers the application's tests use.
#   C128_ROMDIR=<dir with the VICE-named ROM files> sh cores/c128/sim/run_key4080.sh [40] [80]
set -u
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
build=${C128_BUILD:-$here/build}
: "${C128_ROMDIR:?set C128_ROMDIR to the directory with the ROM files}"
[ -x "$build/obj/tb_c128" ] || sh "$here/build_machine.sh" "$build" || exit 1
pids=""
for col in ${*:-40 80}; do
  run="$build/run_key$col"; rm -rf "$run"; mkdir -p "$run"; cp -a "$build/run/." "$run/"
  python3 "$root/tools/c128_rom_image.py" "$C128_ROMDIR" "$run/mem/c128_rom.mem" --mem > /dev/null || exit 1
  python3 -I - "$run/mem/prgscript.txt" "$col" <<'PY'
import sys
o, to80 = [], sys.argv[2] == "40"
def state(n): o.extend("8 %04x %s" % (a, n) for a in (0xD7, 0x9D, 0x7F, 0x0A27)); o.append("9 10 %s" % n); o.append("10 %s" % n)
state("ready")
for n in ("first", "second"):
    o += ["11 %d" % to80, "5 200", "12 8000000000000000", "5 100", "13 1", "5 100", "13 0", "5 200", "12 0", "5 2500"]
    state(n); to80 = not to80
open(sys.argv[1], "w").write("\n".join(o) + "\n")
PY
  d80=""; [ "$col" = 80 ] && d80=+D80
  (cd "$run" && "$build/obj/tb_c128" +MS="${KEY_MS:-11900}" +NODEV $d80 +ACTDBG +KEYLOG +PRG_AT="${KEY_AT:-5500000}" > "$run/log" 2>&1) &
  pids="$pids $!"
done
wait
python3 -I - "$build" ${*:-40 80} <<'PY'
import sys
bad = 0
def check(ok, what):
    global bad
    print(("ok   " if ok else "FAIL ") + what); bad += not ok
for col in sys.argv[2:]:
    st, scr, cur, act, pic, press, d505 = {}, {}, None, [], [], [], []
    for l in open("%s/run_key%s/log" % (sys.argv[1], col), errors="replace"):
        p = l.rstrip("\n").split("|")
        if p[0] == "st": st.setdefault(p[1], {})[p[2]] = int(p[3], 16)
        elif p[0] == "both": cur = None if p[1] == "end" else scr.setdefault(p[1], {"scr": [], "vdc": []})
        elif p[0] in ("scr", "vdc") and cur is not None: cur[p[0]].append("|".join(p[1:]).rstrip())
        elif p[0] == "actdbg": w = p[3].split(); act.append((float(p[1].split()[0]), int(w[1]), int(w[3]), int(w[5])))
        elif p[0] == "vicpic": pic.append(float(p[1]))
        elif p[0] == "d505": d505.append((float(p[1]), p[2], p[3]))
        elif p[0] == "key" and p[2] == "RESTORE 1": press.append(float(p[1].split()[0]))
    want80 = col == "80"
    for i, n in enumerate(("ready", "first", "second")):
        k, o = ("vdc", "scr") if want80 else ("scr", "vdc")
        s, name = st.get(n, {}), "80" if want80 else "40"
        print("--- start in %s, %s: $D7=%02x, $0A27=%02x, VDC R10=%02x" % (col, n, s.get("00d7", 255), s.get("0a27", 255), s.get("R10", 255)))
        for x in ("scr", "vdc"): print("    %s: %s" % (x, " / ".join(y.strip() for y in scr.get(n, {}).get(x, []) if y.strip()) or "(blank)"))
        check(bool(s) and (s["00d7"] >> 7) == want80, "the KERNAL's screen is the %s-column one" % name)
        check("READY." in "\n".join(scr.get(n, {}).get(k, [])) and "READY." not in "\n".join(scr.get(n, {}).get(o, [])), "READY. stands there and only there")
        if i and i <= len(press):
            t = press[i - 1]
            print("    $D505 after RESTORE: " + (" ".join("%.1f:%s%s" % (a - t, b, c) for a, b, c in d505 if 0 <= a - t < 2800) or "not touched"))
            f = [(a - t, v, c, d) for a, v, c, d in act if 0 <= a - t < 2800]
            print("    frames with work, ms after RESTORE: (vic cram vdc) " + " ".join("%.0f:(%d %d %d)" % x for x in f if x[1] > 40 or x[2] or x[3]))
            print("    VIC register writes in the other frames: %s" % sorted({x[1] for x in f if x[1] <= 40}))
            print("    VIC picture changes, ms after RESTORE: " + " ".join("%.0f" % (a - t) for a in pic if 0 <= a - t < 2800))
        want80 = not want80
sys.exit(1 if bad else 0)
PY
rc=$?
[ $rc = 0 ] && echo "PASS run_key4080" || echo "FAIL run_key4080"
exit $rc
