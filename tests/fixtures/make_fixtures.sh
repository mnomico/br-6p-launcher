#!/usr/bin/env bash
# Regenerates the VCDIFF fixtures with xdelta3, the reference encoder.
# Each case NAME has NAME.src, NAME.tgt and NAME.vcdiff (NAME.src is empty when the
# delta has no source). The tests decode NAME.vcdiff over NAME.src and expect NAME.tgt.
#   tests/fixtures/make_fixtures.sh
set -euo pipefail
cd "$(dirname "$0")"
python3 -I - <<'PY'
import random
r = random.Random(6)
text = "".join("line %d: the dealer loads the shotgun with %d live shells\n" % (i, r.randint(1, 8)) for i in range(400)).encode()
edited = text.replace(b"line 17:", b"LINE 17 (edited):").replace(b"shotgun", b"sawed-off shotgun", 30) + b"appended tail\n"
binary = bytes(r.getrandbits(8) for _ in range(60000))
moved = binary[30000:] + bytes(r.getrandbits(8) for _ in range(500)) + binary[:30000]
runs = b"\x00" * 5000 + b"abc" * 2000 + b"\xff" * 3000
big = bytes(r.getrandbits(8) for _ in range(200000))
big_edit = big[:50000] + b"inserted" * 100 + big[50000:150000] + big[160000:]
for name, src, tgt in [("text", text, edited), ("binary", binary, moved), ("runs", b"", runs),
                       ("windows", big, big_edit), ("checksum", text, edited), ("appheader", binary, moved)]:
    open(name + ".src", "wb").write(src)
    open(name + ".tgt", "wb").write(tgt)
PY
enc() { xdelta3 -e -f "$@"; }
enc -A -S none -n -s text.src text.tgt text.vcdiff
enc -A -S none -n -s binary.src binary.tgt binary.vcdiff
enc -A -S none -n runs.tgt runs.vcdiff                                    # no source: self copies and runs
enc -A -S none -n -W 16384 -B 65536 -s windows.src windows.tgt windows.vcdiff  # many windows
enc -A -S none -s checksum.src checksum.tgt checksum.vcdiff               # with Adler-32
enc -S none -n -s appheader.src appheader.tgt appheader.vcdiff            # with the application header
xdelta3 -e -f -A -n -S djw -s text.src text.tgt secondary.vcdiff          # secondary compression: rejected
echo "Fixtures written."
