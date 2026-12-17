#!/bin/sh
# platform: macOS-only -- exercises ambient trust with Darwin binaries
# spec: ca-certs trust-cases/CONSUMER.md
. tests/lib/tls-fixture.sh
cp unrelated.pem "$anchors"
mkdir roots
cp root.pem roots/
"$o" rehash roots
for envvar in SSL_CERT_FILE SSL_CERT_DIR CURL_CA_BUNDLE; do
  value=$d/root.pem
  if [ "$envvar" = SSL_CERT_DIR ]; then value=$d/roots; fi
  export "$envvar=$value"
  both 'issuer|untrusted'
  unset "$envvar"
done
cp root.pem "$anchors"
both ok
export SSL_CERT_FILE=$d/root.pem
chmod o+w "$p/deps/ca-certs"
both 'issuer|untrusted'
chmod o-w "$p/deps/ca-certs"
mv "$p/deps/ca-certs" isolated
ln -s "$d/isolated" "$p/deps/ca-certs"
both 'issuer|untrusted'
unlink "$p/deps/ca-certs"
mkdir "$p/deps/ca-certs"
both 'issuer|untrusted'
both ok root.pem
unset SSL_CERT_FILE
mv isolated/var "$p/deps/ca-certs/"
both ok
"$p/bin/curl" -q -vfsS --noproxy '*' --max-time 10 "$url" "$url" >twice 2>sessions
cat body.txt body.txt >expected
resumed() {
  cmp twice expected
  grep -i 'reusing session' sessions
  if grep -i 'session not resumed' sessions; then exit 1; fi
}
resumed
CURL_PROBE_REPEAT=1 "$d/bin/probe" "$url" >twice 2>sessions
resumed
rc=0
"$p/bin/curl" -q --noproxy '' --max-time 8 --proxy "https://127.0.0.1:$port" -fsS https://example.invalid/ >result 2>err || rc=$?
test "$rc" = 60
grep -i 'subject name' err
# spec: docs/BUILD.md -- an HTTPS-only caller must reject a redirect to HTTP
printf 'HTTP/1.0 302 Found\r\nLocation: http://localhost:%s/body.txt\r\n\r\n' "$port" >redirect.txt
serve leaf -HTTP
url=https://localhost:$port/redirect.txt
both 'disabled|not supported|disallowed'
