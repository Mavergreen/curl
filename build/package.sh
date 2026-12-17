#!/bin/sh
# platform: host-agnostic
# spec: tests/package-test.sh
. "$(dirname "$0")/lib.sh"
o=$(cd "$1" && pwd -P)
V=$2
cd "$ROOT"
case "$V" in "$version"-mavericks.*) ;; *) exit 2;; esac
case ${V##*.} in ''|*[!0-9]*) exit 2;; esac
ID=$(sh "$SHIPYARD/product-name.sh" identifier curl)
test "$ID" = dev.mavergreen.curl
flags=$(sh "$SHIPYARD/cc-env.sh" --sh components/clang22)
eval "$flags"
export COPYFILE_DISABLE=1
tmp=$(mktemp -d "$o/pkg.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
DIST=$tmp/dist
mkdir -p "$DIST" "$tmp/archive/usr/local/mavergreen"
tree=$(cd "$o/tree" && pwd -P)
set --
while read -r product path; do
  pin=$(cat "components/$product/version")
  test -n "$pin"
  test -d "$tree/$path"
  ln -s "../../$product" "$tmp/$product"
  set -- "$@" --requires "$product>=$pin"
done <packaging/curl.standalone-bundled
test -x "$tree/deps/ca-certs/libexec/ca-certs-compile"
test -s "$tree/deps/ca-certs/var/trust/system/current/format"
cmp "$o/inputs" "$tree/../inputs"
cat UPSTREAM_VERSION UPSTREAM_SHA256 components/*/version | cmp - "$o/inputs"
cp -R "$tree" "$tmp/archive/usr/local/mavergreen/curl"
ARCHIVE=$DIST/curl-$V-macos-x86_64.tar.gz
sh "$SHIPYARD/stage_standalone.sh" "$tmp/archive" curl "$V" x86_64 "$ARCHIVE"
sh "$SHIPYARD/stage_pkg_from_archive.sh" --repo "$ROOT" "$@" \
  --pkg-only "$tmp/openssl35=deps/openssl35" --pkg-only "$tmp/ca-certs=deps/ca-certs" \
  "$ARCHIVE" packaging/curl.standalone-bundled "$tmp/root"
app=$(sh build/build-updater.sh "$V" "$tmp/updater")
NAME="curl for Mavericks"
sh "$SHIPYARD/stage_product.sh" --stage "$tmp/root" --product curl --name "$NAME" \
  --version "$V" "$@" --exclude bin/curl --updater-app "$app" --scripts-out "$tmp/scripts"
sh "$SHIPYARD/build_component_pkg.sh" --root "$tmp/root" --identifier "$ID" --version "$V" \
  --install-location / --scripts "$tmp/scripts" --out "$tmp/curl-component.pkg"
PKG=$DIST/curl-$V.pkg
sh "$SHIPYARD/set_install_floor.sh" --identifier "$ID" --title "$NAME" \
  --component "$tmp/curl-component.pkg" --out "$PKG" --min-os 10.9.5 --host-arch x86_64 --require-scripts
sh "$SHIPYARD/build-info.sh" "$DIST/build-info-curl.txt" variant=curl arch=x86_64 version="$V" \
  upstream="$version" clang22="$(cat components/clang22/version)"
P=curl
REPO=curl
FLOOR=10.9.5
MAVERICKS_ROOT=$ROOT
CONF=$o/conformance.txt
die() { echo "$*" >&2; exit 1; }
NOTES="$DIST/RELEASE_NOTES.md"
sh "$SHIPYARD/release-notes.sh" --tag "$V" --version "$V" --product curl --min-os "$FLOOR" \
  --standalone "$ARCHIVE" --out "$NOTES" >&2 || die "release-notes.sh failed (above)"
digest="$(sh "$SHIPYARD/release-state.sh")" || die "release-state.sh gave no digest"
[ -n "$digest" ] || die "release-state.sh gave an empty digest"
sh "$SHIPYARD/release-state-record.sh" --notes-file "$NOTES" --digest "$digest" >&2 \
  || die "release-state-record.sh failed (above)"

if printenv SPARKLE_PRIVATE_KEY | grep -q .; then
  sh "$SHIPYARD/sign_and_appcast.sh" --product "$P" --feed-dir "$DIST" --channel-title "$NAME" \
    --version "$V" --pkg-url "https://github.com/Mavergreen/$REPO/releases/download/$V/${PKG##*/}" \
    --notes-file "$NOTES" --pkg "$PKG" --min-os "$FLOOR" >&2 || die "sign_and_appcast.sh refused (above)"
else
  echo "package.sh: no SPARKLE_PRIVATE_KEY; writing an unsigned stand-in feed, never to be published" >&2
  sh "$SHIPYARD/stand-in-feeds.sh" "$DIST" "$V" >&2 || die "stand-in-feeds.sh failed (above)"
fi
[ -f "$DIST/$P.xml" ] || die "no $DIST/$P.xml"

facts="$(sh "$SHIPYARD/artifact-facts.sh" "$DIST" "$V" "$MAVERICKS_ROOT")" || die "artifact-facts.sh failed (above)"
printf '%s\n' "$facts" | grep -qx end-of-facts || die "artifact-facts.sh's stream has no end-of-facts"
rc=0
printf '%s\n' "$facts" | sh "$SHIPYARD/check-artifact-conformance.sh" > "$CONF" 2>&1 || rc=$?
cat "$CONF" >&2
[ "$rc" -eq 0 ] || die "check-artifact-conformance.sh refused $DIST (above, and in $CONF)"
[ ! -e "$o/dist" ] || { echo "Choose a fresh output directory for packaging" >&2; exit 1; }
mv "$DIST" "$o/dist"
