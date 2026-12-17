#!/bin/sh
# platform: macOS-only -- verify both clients against the delivered dependency layout
# spec: docs/BUILD.md
. tests/lib/tls-fixture.sh
mv "$p" "$d/generated"
cp -R "$t" "$p"
for name in openssl35 ca-certs; do
  if [ -L "$p/deps/$name" ]; then
    test "$(readlink "$p/deps/$name")" = "../../$name"
    original=$(cd "$t/deps/$name" && pwd -P)
    cp -R "$original" "$d/deps/$name"
  fi
done
both 'issuer|untrusted'
both ok root.pem
trust=$(cd "$p/deps/ca-certs" && pwd -P)
case $trust in "$d/deps/ca-certs"|"$p/deps/ca-certs") ;; *) exit 1;; esac
mv "$trust/var" "$d/original-var"
mkdir -p "$store"
ln -s build "$system/current"
echo 'mavergreen-trust 2' >"$store/format"
: >"$store/keychain-anchors.pem"
: >"$store/deny"
cp unrelated.pem "$anchors"
both 'issuer|untrusted'
cp root.pem "$anchors"
both ok
"$o" x509 -in leaf.pem -outform DER -out der
echo "sha256 $("$o" dgst -sha256 -r der | cut -d' ' -f1)" >"$store/deny"
both 'reject|denied' root.pem
echo bad >"$store/format"
both '/format' root.pem
