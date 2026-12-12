#!/bin/sh
# Stamps the release delimiter for <version> at the top of CHANGELOG.md:
#
#   **═══ v<version> — released YYYY-MM-DD ═══**
#
# The line goes right under the "# Changelog" intro, above the topmost entry
# or delimiter, so every entry written before the release falls under it.
# Idempotent: when the topmost delimiter is already <version>, nothing changes.
#
# Usage:
#   Scripts/stamp-changelog.sh <version>

set -e

version=$1
[ -n "$version" ] || { echo "Usage: $0 <version>" >&2; exit 1; }

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CHANGELOG="$ROOT/CHANGELOG.md"
[ -f "$CHANGELOG" ] || { echo "Cannot find $CHANGELOG" >&2; exit 1; }

stamp="**═══ v${version} — released $(date +%Y-%m-%d) ═══**"

top=$(grep -m1 '^\*\*═══ v' "$CHANGELOG" || true)
case "$top" in
  "**═══ v${version} — "*) echo "CHANGELOG.md already stamped for v${version}"; exit 0 ;;
esac

tmp=$(mktemp)
awk -v stamp="$stamp" '
  !done && (/^## / || /^\*\*═══ v/) { print stamp; print ""; done = 1 }
  { print }
  END { if (!done) { print ""; print stamp } }
' "$CHANGELOG" > "$tmp"
# cat instead of mv: keeps CHANGELOG.md's permissions (mktemp creates 0600)
cat "$tmp" > "$CHANGELOG"
rm -f "$tmp"

echo "Stamped CHANGELOG.md: $stamp"
