#!/bin/sh
# platform: macOS-only -- disposable clean Mavericks guest
# spec: README.md
set -eu
[ "$#" -ge 2 ] || exit 77
test "$(sw_vers -productVersion)" = 10.9.5
d=$(mktemp -d "${TMPDIR:-/tmp}/curl-test.XXXXXX")
trap 'rm -rf "$d"' EXIT
mkdir -p "$d/app/bin" "$d/app/deps"
cp "$2" "$d/app/bin/probe"
p=$d/app/deps/curl
if [ "${3:-}" = installed ]; then
  ln -s /usr/local/mavergreen/curl "$p"
else
  pkgutil --pkgs > "$d/receipts"
  if grep -Fxq Wowfunhappy.AquaTransport "$d/receipts"; then
    echo "AquaTransport installed, need a base-only Mavericks guest" >&2
    exit 1
  fi
  /usr/bin/curl -V
  test ! -e /usr/local/mavergreen
  test ! -e /opt/pkg/bin/curl
  test ! -e /Library/Keychains/System.keychain || security find-certificate -a /Library/Keychains/System.keychain >"$d/custom"
  test ! -s "$d/custom"
  if env | grep -Ei '^(DYLD_|.*_proxy=|SSL_CERT_|CURL_CA_BUNDLE=)'; then exit 1; fi
  if { ps -ax; launchctl list; ls /Library/Launch* /Library/Frameworks; } | grep -i aquatransport; then exit 1; fi
  tar xzf "$1"/curl-*-macos-x86_64.tar.gz -C "$d"
  mv "$d"/curl-* "$p"
fi
c=$p/bin/curl
"$c" -q -V | grep -F "libcurl/$(cat UPSTREAM_VERSION)" | grep -F "OpenSSL/$(cut -d- -f1 components/openssl35/version)"
get() {
  "$c" -q -fsSL --proto '=https' --proto-redir '=https' --max-time 300 --noproxy '*' \
    -w '%{size_download} %{url_effective}\n' -o "$2" "$1" >"$d/report"
  cut -d/ -f1-3 "$d/report"
}
base=https://downloads.claude.ai/claude-code-releases
get "$base/latest" "$d/latest"
v=$(cat "$d/latest")
echo "$v" | grep -Ex '[0-9]+\.[0-9]+\.[0-9]+'
get "$base/$v/manifest.json" "$d/manifest"
"$d/app/bin/probe" "$base/$v/manifest.json" >"$d/linked" 2>"$d/images" || { tail "$d/images"; exit 1; }
sh tests/lib/check-images.sh "$p" "$d/images"
cmp "$d/linked" "$d/manifest"
sum=$(tr -d '\r\n\t' <"$d/manifest" | grep -Eo '"darwin-x64"[^}]*"checksum" *: *"[0-9a-f]{64}"' | grep -Eo '[0-9a-f]{64}')
get "$base/$v/darwin-x64/claude" "$d/claude"
echo "$sum  $d/claude" | shasum -a 256 -c -
pin=$(cat components/openssl35/version)
release=https://github.com/Mavergreen/openssl-35/releases/download/$pin
asset=openssl35-$pin-macos-universal.tar.gz
get "$release/SHA256SUMS" "$d/sums"
get "$release/$asset" "$d/$asset"
(cd "$d"; awk -v a="$asset" '$2==a {print}' sums | shasum -a 256 -c -)
[ $? -eq 0 ] || exit 1
if [ "${3:-}" != installed ]; then
  CURL_PROBE=$2 sh tests/refresh-test.sh "$p"
fi
for test in layout tls trust-consumer pin bootstrap; do CURL_PROBE=$2 sh "tests/$test-test.sh" "$p"; done
