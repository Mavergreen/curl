#!/bin/sh
# platform: macOS-only -- exercises the Darwin CLI as a child installer
# spec: docs/BUILD.md
set -eu
. tests/lib/tls-fixture.sh
cp root.pem "$anchors"
echo 'command -v curl > ran' >install.txt
before=$(command -v curl)
bootstrap() {
  work=$(mktemp -d "$d/download.XXXXXX") || return 1
  status=0
  "$p/bin/curl" -q --noproxy '*' -fsSL --max-time 10 --proto '=https' --proto-redir '=https' \
    "$1" -o "$work/installer" || status=$?
  if [ "$status" = 0 ]; then PATH="$p/bin:$PATH" sh "$work/installer" || status=$?; fi
  rm -rf "$work"
  return "$status"
}
bootstrap "https://localhost:$port/install.txt"
test "$(cat ran)" = "$p/bin/curl"
test "$(command -v curl)" = "$before"
test ! -d "$work"
rm ran
printf 'HTTP/1.0 200 OK\r\nContent-Length: 1000\r\n\r\necho partial > ran\n' >partial.txt
serve leaf -HTTP
rc=0
bootstrap "https://localhost:$port/partial.txt" || rc=$?
test "$rc" = 18
test ! -e ran
test ! -d "$work"
