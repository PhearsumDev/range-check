#!/usr/bin/env bash
# bash tools/build.sh 1.12.0  ->  RangeCheck-1.12.0.zip and notes.md (that version's changelog)
set -euo pipefail
cd "$(dirname "$0")/.."
v="$1"
grep -q "^## Version: $v\r\?$" RangeCheck/RangeCheck.toc || { echo "RangeCheck.toc isn't at version $v"; exit 1; }
awk -v h="## $v" '$0 == h { on = 1; next } /^## / { on = 0 } on' CHANGELOG.md > notes.md
[ -s notes.md ] || { echo "CHANGELOG.md has nothing for $v"; exit 1; }
rm -f "RangeCheck-$v.zip"
zip -qr "RangeCheck-$v.zip" RangeCheck
echo "RangeCheck-$v.zip"
