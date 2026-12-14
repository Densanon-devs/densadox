#!/bin/bash
# DensaDox round trips on every example, on the Python build and the Rust binary (when built):
#   lift -> build -> byte compare (verify), plans lifted by one build and built by the other, and the other formats.
#   PY=python3.10+ tests/run.sh            (after building densadox.outline with the assembler into build/)
cd "$(dirname "$0")/.."
PY=${PY:-python3}
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
fails=0
say() { echo "$@"; }
bad() { echo "FAIL: $*"; fails=$((fails + 1)); }

BACKENDS=("python:$PY build/cli.py")
[ -x build/rust/app ] && BACKENDS+=("rust:build/rust/app") || say "(no build/rust/app: build the Rust binary with the assembler for the Rust round trips)"

# files DensaDox wrote itself: each .dox plan built to txt and md (byte-exact on lift)
first=${BACKENDS[0]#*:}
for d in examples/*.dox; do
  n=$(basename "$d" .dox)
  for f in txt md; do $first build "$d" --to $f -o "$T/$n.$f" || bad "build $d --to $f"; done
done
FILES=(examples/*.md examples/*.txt examples/*.csv examples/*.json examples/*.png examples/real/* examples/binary/* "$T"/*.txt "$T"/*.md densadox.outline)
# hand-written files the doc kind cannot write back as they are: verify must name the line that differs
DIFFERS=(examples/handwritten.md examples/real/guide.md)

for b in "${BACKENDS[@]}"; do
  name=${b%%:*}; run=${b#*:}
  say "== $name"
  for f in "${FILES[@]}"; do
    out=$($run verify "$f"); code=$?
    say "  ${out/#$T/(built)}"
    if [[ " ${DIFFERS[*]} " == *" $f "* ]]; then
      [[ $code == 1 && $out == *DIFFERS* && $out != *"packed plan builds other"* ]] || bad "$name verify $f should report what differs (and pack exactly)"
    else
      [[ $code == 0 && $out == *"same bytes" ]] || bad "$name verify $f"
    fi
  done
  # baseline JPEG packs as DXJ (its coefficients re-coded), not stored
  for f in examples/binary/*.jpg; do
    $run pack "$f" -o "$T/j.dx" && [[ $(head -c 3 "$T/j.dx") == DXJ ]] || bad "$name pack $f is not DXJ"
  done
  # the other formats a plan builds
  for to in txt md html pdf; do $run build examples/fair.dox --to $to -o "$T/fair-$name.$to" || bad "$name fair --to $to"; done
  # lifted to a file first: a native Windows build cannot open the /dev/fd path of <(...) under Git Bash
  $run lift examples/bookings.csv -o "$T/bookings-$name.dox" || bad "$name lift bookings"
  for to in md html txt; do $run build "$T/bookings-$name.dox" --to $to -o "$T/bookings-$name.$to" || bad "$name bookings --to $to"; done
  grep -q '| 1 | 2026-03-01 | Riverside Community Centre |' "$T/bookings-$name.md" || bad "$name bookings.md table"
done

# a plan lifted (and packed) by one build is built (and unpacked) by the other, byte for byte
if [ ${#BACKENDS[@]} -gt 1 ]; then
  py=${BACKENDS[0]#*:}; rs=${BACKENDS[1]#*:}
  for f in "${FILES[@]}"; do
    [[ " ${DIFFERS[*]} " == *" $f "* ]] && continue
    $py lift "$f" -o "$T/p.dox" && $rs build "$T/p.dox" -o "$T/back" && cmp -s "$f" "$T/back" || bad "python lift -> rust build: $f"
    $rs lift "$f" -o "$T/p.dox" && $py build "$T/p.dox" -o "$T/back" && cmp -s "$f" "$T/back" || bad "rust lift -> python build: $f"
  done
  for f in "${FILES[@]}"; do
    $py pack "$f" -o "$T/py.dx" && $rs pack "$f" -o "$T/rs.dx" && cmp -s "$T/py.dx" "$T/rs.dx" || bad "python and rust pack $f differently"
    $rs build "$T/py.dx" -o "$T/back" && cmp -s "$f" "$T/back" || bad "python pack -> rust build: $f"
    $py unpack "$T/rs.dx" -o "$T/u.dox" && $rs build "$T/u.dox" -o "$T/back" && cmp -s "$f" "$T/back" || bad "rust pack -> python unpack -> rust build: $f"
  done
  for to in txt md html; do cmp -s "$T/fair-python.$to" "$T/fair-rust.$to" || bad "fair --to $to: python and rust differ"; done
  for to in md html txt; do cmp -s "$T/bookings-python.$to" "$T/bookings-rust.$to" || bad "bookings --to $to: python and rust differ"; done
  say "== cross: plans lifted by one build, built by the other: checked"
fi

[ $fails = 0 ] && say "ALL PASS" || say "$fails FAILED"
exit $((fails > 0))
