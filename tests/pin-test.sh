#!/bin/sh
# platform: macOS-only -- verifies public-key pins against a loopback server
# spec: ca-certs trust-cases/CONSUMER.md rule 5
. tests/lib/tls-fixture.sh
cp root.pem "$anchors"
"$o" x509 -in leaf.pem -pubkey -noout >key.pem
pin() {
  "$p/bin/curl" -q --noproxy '*' --max-time 10 -kfsS --pinnedpubkey key.pem "$url"
}
pin >result
cmp body.txt result
"$o" x509 -in leaf.pem -outform DER -out der
echo "sha256 $("$o" dgst -sha256 -r der | cut -d' ' -f1)" >"$store/deny"
rejected() {
  rc=0
  pin >result 2>err || rc=$?
  test "$rc" = 60
  test ! -s result
  grep -F "$1" err
}
rejected 'certificate rejected'
echo invalid >"$store/deny"
rejected '/deny: is malformed'
