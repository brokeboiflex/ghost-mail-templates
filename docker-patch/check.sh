#!/usr/bin/env sh
# Compare the four template folders with a Ghost image before deploying.
#
#   sh docker-patch/check.sh ghost:6.83.0
#
# A directory bind mount replaces the whole folder, so:
#   MISSING  the image has a file this folder lacks. The mount hides it and
#            Ghost fails when it loads it. Copy it in from the image.
#   EXTRA    this folder has a file the image lacks. Ghost never reads it:
#            the template moved or was renamed.
#   MOVED    the image keeps this folder elsewhere: update the paths.
#   CHANGED  the file differs from the image: your edit, or a stock file
#            that is out of date for this version.
# Exits non-zero on MOVED, MISSING or EXTRA.
set -eu

IMAGE="${1:?usage: sh docker-patch/check.sh ghost:<version>}"
HERE="$(CDPATH= cd "$(dirname "$0")" && pwd)"
C=/var/lib/ghost/current/core/server
STOCK="$(mktemp -d)"

ID="$(docker create "$IMAGE")"
trap 'docker rm "$ID" >/dev/null; rm -rf "$STOCK"' EXIT
bad=0
for pair in newsletter:services/email-service/email-templates \
            system:lib/mail/templates \
            staff-notifications:services/staff/email-templates \
            email-rendering:lib/email-rendering/partials; do
  dir="${pair%%:*}"; src="$C/${pair#*:}"
  docker cp -q "$ID:$src" "$STOCK/$dir" 2>/dev/null \
    || { echo "MOVED    $dir: $src does not exist in $IMAGE"; bad=1; }
done

list() { (cd "$1" && find . -type f | sed 's|^\./||' | LC_ALL=C sort); }
list "$STOCK" > "$STOCK.img"
list "$HERE/templates" > "$STOCK.repo"

for f in $(comm -23 "$STOCK.img" "$STOCK.repo"); do echo "MISSING  $f"; bad=1; done
for f in $(comm -13 "$STOCK.img" "$STOCK.repo"); do echo "EXTRA    $f"; bad=1; done
for f in $(comm -12 "$STOCK.img" "$STOCK.repo"); do
  cmp -s "$STOCK/$f" "$HERE/templates/$f" || echo "CHANGED  $f"
done
rm -f "$STOCK.img" "$STOCK.repo"

[ "$bad" = 0 ] && echo "OK: every file $IMAGE loads from these folders is present"
exit "$bad"
