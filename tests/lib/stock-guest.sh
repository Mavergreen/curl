#!/bin/sh
# platform: macOS-only -- disposable Mavericks guest with OpenSSH for VM access
# spec: docs/BUILD.md
set -eu
d=$(mktemp -d /tmp/stock.XXXXXX)
trap 'rm -rf "$d"' EXIT
pkgutil --pkgs > "$d/receipts"
launchctl list > "$d/jobs"
sudo -n launchctl list >> "$d/jobs"
ps -ax > "$d/processes"
sudo -n find /Library -iname '*aquatransport*' > "$d/files"
if test -d /usr/local; then sudo -n find /usr/local -iname '*aquatransport*' >> "$d/files"; fi
if grep -Ei 'aqua[ ._-]*transport' "$d"/*; then exit 1; fi
if grep '^dev\.mavergreen\.' "$d/receipts" | grep -Ev '^dev\.mavergreen\.(base|openssh)$'; then exit 1; fi
security find-certificate -a -Z /Library/Keychains/System.keychain > "$d/certs"
awk '
  /^SHA-1 hash:/ { count++ }
  /"labl"<blob>="com\.apple\.(systemdefault|kerberos\.kdc)"$/ { print; known++ }
  END { exit (count != known || count > 2) }
' "$d/certs"
for domain in -d ""; do
  security dump-trust-settings $domain > "$d/trust" 2>&1 || true
  cat "$d/trust"
  grep -Fxq 'SecTrustSettingsCopyCertificates: No Trust Settings were found.' "$d/trust"
done
profile='(version 1)(allow default)(deny file-read* (subpath "/usr/local/mavergreen"))'
if test -e /usr/local/mavergreen; then
  ssh=/usr/local/mavergreen/openssh/bin/ssh
  /bin/cat "$ssh" >/dev/null
  /usr/bin/sandbox-exec -p "$profile" /bin/sh -ec '
    test ! -e /usr/local/mavergreen
    if /bin/cat "$1" >/dev/null; then exit 1; fi
  ' sh "$ssh"
fi
/usr/bin/sandbox-exec -p "$profile" /bin/sh tests/smoke-mavericks.sh "$@"
