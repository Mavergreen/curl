#!/bin/sh
# platform: macOS-only -- runs the standalone trust compiler in a disposable tree
# spec: ca-certs tests/compile-cli.sh standalone test domains
. tests/lib/tls-fixture.sh
ca=$p/deps/ca-certs
cp -R "$t/deps/ca-certs/share" "$t/deps/ca-certs/libexec" "$ca/"
mv "$system" "$d/generated"
cp -R "$t/deps/ca-certs/var/trust/system" "$system"
cp -R "$system" "$d/seed"
both ok root.pem
mkdir empty
cat >empty.plist <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>trustList</key><dict/>
<key>trustVersion</key><integer>1</integer>
</dict></plist>
PLIST
export CA_CERTS_STANDALONE_ADMIN_PLIST=$d/empty.plist CA_CERTS_STANDALONE_ADMIN_CERTS=$d/empty
export CA_CERTS_STANDALONE_USER_PLIST=$d/empty.plist CA_CERTS_STANDALONE_USER_CERTS=$d/empty
cp intermediate.pem "$ca/share/ca-certs/blocked/fixture.pem"
both ok root.pem
"$ca/libexec/ca-certs-compile" --standalone
diff -r "$d/seed" "$system"
test -s "$ca/var/trust/uid/$(id -u)/current/deny"
both 'reject|denied' root.pem
