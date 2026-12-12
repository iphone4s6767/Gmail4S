#!/usr/bin/env bash
# Build Jana 4S as .ipa. Run inside WSL. Builds a copy on the Linux filesystem.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
: "${THEOS:?THEOS is not set}"
WORK="${WORK:-/root/build/gmail4s}"
mkdir -p "$WORK"
rsync -a --delete --exclude .theos --exclude packages --exclude build --exclude .git "$ROOT/" "$WORK/"
find "$WORK" -path "$WORK/.theos" -prune -o -type d -exec chmod 0755 {} +
find "$WORK" -path "$WORK/.theos" -prune -o -type f -exec chmod 0644 {} +
cd "$WORK"
make clean >/dev/null
make -j2 FINALPACKAGE=1
APP=""
for c in .theos/obj/Gmail4S.app .theos/obj/debug/Gmail4S.app; do [ -f "$c/Info.plist" ] && { APP="$c"; break; }; done
[ -n "$APP" ] || { echo "Gmail4S.app not found" >&2; exit 1; }
VERSION="$(grep '^Version:' control | awk '{print $2}')"
OUT="$ROOT/build"; STAGE="$(mktemp -d)"
mkdir -p "$OUT" "$STAGE/Payload"
cp -R "$APP" "$STAGE/Payload/"
rm -rf "$STAGE/Payload/Gmail4S.app/"*.dSYM
"$THEOS/bin/ldid" -S"$WORK/entitlements.plist" "$STAGE/Payload/Gmail4S.app/Gmail4S"
# App artwork for sideloaders (Sideloadly / 3uTools / iTunes read iTunesArtwork at the IPA root)
ART=""
[ -f "$WORK/artwork/iTunesArtwork" ] && { cp "$WORK/artwork/iTunesArtwork" "$STAGE/iTunesArtwork"; ART="$ART iTunesArtwork"; }
[ -f "$WORK/artwork/iTunesArtwork@2x" ] && { cp "$WORK/artwork/iTunesArtwork@2x" "$STAGE/iTunesArtwork@2x"; ART="$ART iTunesArtwork@2x"; }
rm -f "$OUT/Gmail4S-$VERSION.ipa"
( cd "$STAGE" && zip -qr "$OUT/Gmail4S-$VERSION.ipa" Payload $ART )
rm -rf "$STAGE"
echo "IPA: $OUT/Gmail4S-$VERSION.ipa"
