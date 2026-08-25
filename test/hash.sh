#!/usr/bin/env bash
#
# Speak one fixed sentence and check the legacy and native 22.05 kHz samples
# against their committed hashes.
#
# This is the only check that needs neither Wine nor IBM's objects, which makes
# it the one a machine that has never seen the SDK can run. It does not prove
# the engine right -- test/suite.sh does that, against IBM's own binary -- it
# proves it unchanged, which is what catches a careless edit.
#
# The default GCC build is deterministic. Clang currently differs even on the
# parent branch, so these hashes are regression gates for the supported build
# rather than a claim that every compiler produces identical PCM.
#
# usage: hash.sh [binary]        default build/evv

set -u
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
bin=${1:-$here/../build/evv}
text="The quick brown fox jumps over the lazy dog."

[ -x "$bin" ] || { echo "hash: no binary at $bin" >&2; exit 2; }

out=$(mktemp) || exit 1
out22=$(mktemp) || { rm -f "$out"; exit 1; }
trap 'rm -f "$out" "$out22"' EXIT

# A Windows binary runs itself on Windows and wants Wine in front of it
# anywhere else.
case $(uname -s 2>/dev/null) in
MINGW*|MSYS*|CYGWIN*) PE= ;;
*)                    PE=wine ;;
esac

case $bin in
*.exe)
    $PE "$bin" -o "$out" "$text" >/dev/null 2>&1
    $PE "$bin" -R 22050 -o "$out22" "$text" >/dev/null 2>&1
    ;;
*)
    "$bin" -o "$out" "$text" >/dev/null 2>&1
    "$bin" -R 22050 -o "$out22" "$text" >/dev/null 2>&1
    ;;
esac

[ -s "$out" ] && [ -s "$out22" ] \
    || { echo "hash: it produced nothing" >&2; exit 1; }

have=$(sha256sum < "$out" | cut -d' ' -f1)
want=$(cut -d' ' -f1 < "$here/samples.sha256")
have22=$(sha256sum < "$out22" | cut -d' ' -f1)
want22=$(cut -d' ' -f1 < "$here/samples-22050.sha256")

if [ "$have" = "$want" ] && [ "$have22" = "$want22" ]; then
    echo "hash: the legacy and native 22.05 kHz samples match"
    exit 0
fi

echo "hash: the samples have moved" >&2
echo "  wanted $want" >&2
echo "  got    $have" >&2
echo "  wanted 22.05 kHz $want22" >&2
echo "  got    22.05 kHz $have22" >&2
echo "If that was deliberate -- a change to the language data -- run" >&2
echo "test/suite.sh to see what IBM's binary says, then put the new hash in" >&2
echo "test/samples.sha256 or test/samples-22050.sha256, as appropriate." >&2
exit 1
