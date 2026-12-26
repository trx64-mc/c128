#!/bin/sh
# T368 D8: ESC X on the REAL KERNAL (local bench, never in CI: the ROM files live outside the repository). The machine starts in 40 and in 80 columns (+D80); what c128.cc's
# screen_follow() writes to take the typing to the other screen is replayed (ESC and X into the keyboard buffer $034A, the count $D0), then text is typed. Printed and checked:
#   - on which screen the start message is and what the other one holds
#   - the variables c128.cc decides by, at READY on each screen, in the machine language monitor and while a BASIC program waits at INPUT
#   - the typed text lands on the screen that was switched to, and back, also out of quote mode
#   C128_ROMDIR=<dir with the VICE-named ROM files> sh cores/c128/sim/run_escx.sh [40] [80]
set -u
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
build=${C128_BUILD:-$here/build}
: "${C128_ROMDIR:?set C128_ROMDIR to the directory with the ROM files}"
[ -x "$build/obj/tb_c128" ] || sh "$here/build_machine.sh" "$build" || exit 1
python3 -I - "$build/escx.txt" <<'PY'
import sys
o = []
def keys(b): o.extend("2 %04x %02x" % (0x34A + i, c) for i, c in enumerate(b)); o.append("2 00d0 %02x" % len(b))
def wait(ms): o.append("5 %d" % ms)
def state(n): o.extend("8 %04x %s" % (a, n) for a in (0x3C, 0x7F, 0x9D, 0xD0, 0xD1, 0xD6, 0xD7, 0xF0, 0x0A21, 0x0A27)); o.append("9 10 %s" % n)
def jiffy(n): o.append("8 00a2 %s" % n); wait(40); o.append("8 00a2 %s" % n)
ESCX = b"\x1bX"
state("ready"); jiffy("ready"); o.append("10 start")
keys(ESCX); wait(300); state("switched"); keys(b"OTHER"); wait(200); o.append("10 typed1")
keys(ESCX); wait(300); state("back"); keys(b'"FIRST'); wait(200); o.append("10 typed2")
keys(ESCX); wait(300); keys(b"QUOTE"); wait(200); o.append("10 typed3")
keys(b"\r"); wait(400); keys(b"MONITOR\r"); wait(600); state("monitor"); keys(b"X\r"); wait(400)
keys(b"1INPUTA\r"); wait(200); keys(b"RUN\r"); wait(400); state("input"); o.append("10 input")
open(sys.argv[1], "w").write("\n".join(o) + "\n")
PY
rc=0
pids=""
for col in ${*:-40 80}; do
  run="$build/run_escx$col"; rm -rf "$run"; mkdir -p "$run"; cp -a "$build/run/." "$run/"
  python3 "$root/tools/c128_rom_image.py" "$C128_ROMDIR" "$run/mem/c128_rom.mem" --mem > /dev/null || exit 1
  cp "$build/escx.txt" "$run/mem/prgscript.txt"
  d80=""; [ "$col" = 80 ] && d80=+D80
  (cd "$run" && "$build/obj/tb_c128" +MS="${ESCX_MS:-10200}" +NODEV $d80 +PRG_AT="${ESCX_AT:-5500000}" > "$run/log" 2>&1) &
  pids="$pids $!"
done
wait
python3 -I - "$build" ${*:-40 80} <<'PY' || rc=1
import sys
bad = 0
def check(ok, what):
    global bad
    print(("ok   " if ok else "FAIL ") + what); bad += not ok
for col in sys.argv[2:]:
    st, scr, cur = {}, {}, None
    for l in open("%s/run_escx%s/log" % (sys.argv[1], col), errors="replace"):
        p = l.rstrip("\n").split("|", 1)
        if p[0] == "st":
            n, a, v = [x.strip() for x in p[1].split("|")]; st.setdefault(n, {}).setdefault(a, []).append(int(v, 16))
        elif p[0] == "both":
            cur = None if p[1].strip() == "end" else scr.setdefault(p[1].strip(), {"scr": [], "vdc": []})
        elif p[0] in ("scr", "vdc") and cur is not None:
            cur[p[0]].append(p[1].rstrip())
    act, oth = ("vdc", "scr") if col == "80" else ("scr", "vdc")
    name = {"scr": "40-column", "vdc": "80-column"}
    text = lambda n, k: "\n".join(scr.get(n, {}).get(k, []))
    for k in (act, oth):
        print("--- start in %s columns, the %s screen:" % (col, name[k])); print("\n".join("    " + x for x in scr.get("start", {}).get(k, []) if x.strip()) or "    (blank)")
    check("BASIC V7.0" in text("start", act) and "READY." in text("start", act), "%s: the start message is on the %s screen" % (col, name[act]))
    def waits(n, k):
        s = {a: v[0] for a, v in st.get(n, {}).items()}
        if not s: return False
        direct = s["009d"] == 0xC0 or (s["009d"] == 0x80 and s["007f"] == 0 and s["003c"] == 0xFF)
        cursor = (s["R10"] & 0x60) != 0x20 if k == "vdc" else s["0a27"] == 0
        return direct and cursor and not (s["00d0"] or s["00d1"] or s["00d6"] or s["0a21"]) and s["00f0"] != 0x1B and (s["00d7"] >> 7) == (k == "vdc")
    for n, k, want in (("ready", act, 1), ("switched", oth, 1), ("back", act, 1), ("monitor", oth, 1), ("input", oth, 0)):
        print("    %s: %s" % (n, " ".join("%s=%02x" % (a, v[0]) for a, v in st.get(n, {}).items())))
        check(n in st and waits(n, k) == bool(want), "%s: %s: the editor %s on the %s screen" % (col, n, "waits" if want else "is a program's", name[k]))
    j = st.get("ready", {}).get("00a2", [0, 0])
    check(len(j) == 2 and j[0] != j[1], "%s: the KERNAL's clock counts" % col)
    check("OTHER" in text("typed1", oth) and "OTHER" not in text("typed1", act), "%s: typed after ESC X: on the %s screen" % (col, name[oth]))
    check('"FIRST' in text("typed2", act) and "FIRST" not in text("typed2", oth), "%s: and after the next one on the %s screen again" % (col, name[act]))
    check("QUOTE" in text("typed3", oth) and "QUOTE" not in text("typed3", act), "%s: out of quote mode too" % col)
sys.exit(1 if bad else 0)
PY
[ $rc = 0 ] && echo "PASS run_escx" || echo "FAIL run_escx"
exit $rc
