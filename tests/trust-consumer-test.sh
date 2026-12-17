#!/bin/sh
# platform: macOS-only -- executes the CLI and linked verifier
# spec: ca-certs trust-cases/CONSUMER.md
. tests/lib/tls-fixture.sh
for format in 1 2; do
  echo "mavergreen-trust $format" >"$store/format"
  cp unrelated.pem "$anchors"
  both 'issuer|untrusted'
  both ok root.pem
  cp root.pem "$anchors"
  both ok
  for cert in leaf intermediate root; do
    for hash in sha1 sha256; do
      "$o" x509 -in "$cert.pem" -outform DER -out der
      digest=$("$o" dgst "-$hash" -r der | cut -d' ' -f1)
      echo "$hash $digest" >"$store/deny"
      both 'reject|denied'
      both 'reject|denied' root.pem
    done
  done
  : >"$store/deny"
done
echo junk >"$store/deny"
both '/deny' root.pem
: >"$store/deny"
echo junk >"$store/format"
both '/format' root.pem
echo 'mavergreen-trust 2' >"$store/format"
mv "$anchors" saved
both 'bundle-anchors.pem'
mv saved "$anchors"
url=https://127.0.0.1:$port/body.txt
both 'subject|host name|IP address'
serve expired
both expired
serve leaf
"$o" x509 -in leaf.pem -outform DER -out der
lengths=$("$o" asn1parse -inform DER -in der | sed -n 's/^ *4:d=1 *hl= *\([0-9]*\) *l= *\([0-9]*\) *cons: *SEQUENCE.*/\1 \2/p')
test -n "$lengths"
dd if=der bs=1 skip=4 count=$((${lengths% *} + ${lengths#* })) of=tbs 2>/dev/null
digest=$("$o" dgst -sha256 -r tbs | cut -d' ' -f1)
echo "tbs-sha256 $digest" >"$store/deny"
both 'reject|denied'
echo 'mavergreen-trust 1' >"$store/format"
both '/deny'
"$o" x509 -in intermediate.pem -outform DER -out der
digest=$("$o" dgst -sha256 -r der | cut -d' ' -f1)
echo "host localhost sha256 $digest" >"$store/deny"
echo 'mavergreen-trust 2' >"$store/format"
both '/deny' root.pem
echo 'mavergreen-trust 3' >"$store/format"
both 'reject|denied'
both 'reject|denied' root.pem
echo "host other.test sha256 $digest" >"$store/deny"
both ok
both ok root.pem
echo "host localhost sha256 invalid" >"$store/deny"
both '/deny' root.pem
