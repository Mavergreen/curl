# platform: macOS-only -- runs the packaged OpenSSL and curl
# spec: ca-certs trust-cases/CONSUMER.md
set -eu
umask 077
unset DYLD_LIBRARY_PATH DYLD_INSERT_LIBRARIES DYLD_FALLBACK_LIBRARY_PATH SSL_CERT_DIR SSL_CERT_FILE CURL_CA_BUNDLE OPENSSL_CONF OPENSSL_MODULES
. build/output.sh
t=$(cd "${1:-$CURL_OUT/tree}" && pwd -P)
d=$(mktemp -d "${TMPDIR:-/tmp}/curl-test.XXXXXX")
d=$(cd "$d" && pwd -P)
cleanup() {
  if [ -n "${server:-}" ]; then kill "$server" 2>/dev/null || :; wait "$server" || :; fi
  rm -rf "$d"
}
trap cleanup EXIT
p=$d/deps/curl
ssl=$p/deps/openssl35
system=$p/deps/ca-certs/var/trust/system
store=$system/build
mkdir -p "$ssl" "$store" "$d/bin"
ln -s build "$system/current"
cp -R "$t/bin" "$t/lib" "$p/"
for part in bin lib etc; do cp -R "$t/deps/openssl35/$part" "$ssl/"; done
chmod -R go-w "$p"
if [ -n "${CURL_PROBE:-}" ]; then cp "$CURL_PROBE" "$d/bin/probe"
else sh tests/consumer-link-test.sh "$t" "$d/bin/probe" >/dev/null; fi
cd "$d"
export HOME=$d CURL_HOME=$d
echo insecure >.curlrc
o=$ssl/bin/openssl
"$o" version -d | grep -F "$ssl/etc/ssl"
root() {
  "$o" req -x509 -newkey rsa:2048 -nodes -subj "/CN=$1" -days 2 -keyout "$1.key" -out "$1.pem" 2>log
}
issue() {
  "$o" req -new -newkey rsa:2048 -nodes -subj "/CN=$1" -keyout "$1.key" -out "$1.csr" 2>log
  echo "$3" >ext
  "$o" x509 -req -in "$1.csr" -CA "$2.pem" -CAkey "$2.key" -CAcreateserial ${4:--days 1} -extfile ext -out "$1.pem" 2>log
}
root root
root unrelated
issue intermediate root 'basicConstraints=critical,CA:TRUE'
issue leaf intermediate 'subjectAltName=DNS:localhost'
issue expired intermediate 'subjectAltName=DNS:localhost' '-not_before 200101000000Z -not_after 210101000000Z'
echo 'verified body' >body.txt
serve() {
  if [ -n "${server:-}" ]; then kill "$server"; wait "$server" || :; fi
  port=$((20000 + $$ % 30000))
  "$o" s_server -quiet "${2:--WWW}" -accept "127.0.0.1:$port" -cert "$1.pem" -key "$1.key" -cert_chain intermediate.pem >server.log 2>&1 &
  server=$!
  sleep 1
  kill -0 "$server" || { cat server.log; exit 1; }
  url=https://localhost:$port/body.txt
}
serve leaf
anchors=$store/bundle-anchors.pem
: >"$store/keychain-anchors.pem"
: >"$store/deny"
echo 'mavergreen-trust 2' >"$store/format"
both() {
  expected=$1
  shift
  for client in cli api; do
    rc=0
    if [ "$client" = cli ]; then
      if [ "$#" -gt 0 ]; then explicit_ca=$1; set -- --cacert "$explicit_ca"; fi
      "$p/bin/curl" -q --noproxy '*' --max-time 8 -fsSL --proto '=https' --proto-redir '=https' "$@" "$url" >result 2>err || rc=$?
      if [ "$#" -gt 0 ]; then set -- "$explicit_ca"; fi
    else
      "$d/bin/probe" "$url" "$@" >result 2>err || rc=$?
    fi
    echo "$client $expected returned $rc"
    if [ "$expected" = ok ]; then
      [ "$rc" = 0 ] && cmp body.txt result || { tail err; exit 1; }
    else
      # spec: openssl-35 INGREDIENTS.md 0006 -- ca-certs' refusal, a broken store's included, is the only
      #       error queued (3.5.10-mavericks.19), an SSL certificate-verify failure, so curl reports 60.
      case $expected in disabled*) code=1;; *) code=60;; esac
      [ "$rc" = "$code" ] && grep -Ei "$expected" err && [ ! -s result ] || { tail err; exit 1; }
    fi
  done
}
