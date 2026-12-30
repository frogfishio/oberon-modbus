#!/bin/sh
# readme.sh PROGRAM SOURCE N: the Nth program in README.md is SOURCE, and the text under it is what PROGRAM prints. Heap reports of the
# test runner go to standard error and do not count.
block() { awk -v kind="$1" -v want="$2" '
  /^```/ { if (inside) { inside = 0 } else if ($0 == "```" kind) { n++; inside = 1 } ; next }
  inside && n == want' README.md; }
work=$(mktemp -d) || exit 1
block oberon "$3" >"$work/source"; block text "$3" >"$work/text"
"$1" >"$work/printed" && [ -s "$work/source" ] && [ -s "$work/text" ] && diff "$work/source" "$2" && diff "$work/text" "$work/printed"
status=$?
rm -f "$work/source" "$work/text" "$work/printed"; rmdir "$work"
exit $status
