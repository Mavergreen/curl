# Build ingredients

## Versioning

- port

## Inputs

* curl (curl license) from curl.se/download. Update UPSTREAM_VERSION and UPSTREAM_SHA256 together after checking the detached signature against 27EDEAF22F3ABCEB50DB9A125CC908FDB71E12C2. Verify the hash before extraction on every build.
* components/clang22/version selects the Shipyard compiler. Shipyard supplies SDK 10.9 including zlib, Recaulk integration and Sparkle.
* components/openssl35/version pins the Apache-2.0 OpenSSL archive. Shipyard checks the release SHA256SUMS before staging x86_64.
* components/ca-certs/version pins the standalone archive with the compiled trust store and refresh tool.

## Conformance deviations

- hold: Mavericks guest run 50114731201 exposed stale archive trust and missed hostname-specific denials; until both layouts honor these Keychain decisions for curl and libcurl.
- artifact-conformance: build/package.sh runs the gate on every packaging host. Retire when the workflow checker follows shell calls.

## Declared state

- upstream: UPSTREAM_VERSION
- clang22: components/clang22/version
- openssl35: components/openssl35/version
- ca-certs: components/ca-certs/version

## Trust

- trust: mavergreen-trust 1 and 2: tests/trust-consumer-test.sh
OpenSSL 3.5.10-mavericks.15 also reads format 3 for hostname-specific TLS denials.
Run tests/trust-consumer-test.sh and tests/tls-test.sh on both layouts in the Mavericks guest.

## SDK adaptation

With the environment from Shipyard cc-env.sh, `shipyard-cmake --build out/probe/obj` reported
`content_encoding.c:68:2: error: "zlib 1.2.5.2 or greater required"`.
`grep 'ZLIB_VERNUM\|next_in;' "$SDKROOT/usr/include/zlib.h"` showed 0x1250 and a mutable Bytef pointer.
`"$NM" -gU "$SDKROOT/usr/lib/libz.dylib" | grep inflateReset2` showed T _inflateReset2.
Patch 0001 matches this pointer type only on Apple's 1.2.5. Retire it when Recaulk supplies the compatible header or a shared zlib product replaces SDK zlib.

## CLI trust policy

Before patch 0002, `sh tests/tls-test.sh out/quick/tree` with SSL_CERT_FILE pointing at the test root printed
`cli issuer|untrusted returned 0`. The patch leaves explicit CA options intact and removes ambient CA discovery.
Afterward, the same check returned 60 for CLI and API. Retire the patch if upstream gains a build switch for this policy.

## Local validation and remaining shared work

* Update family dependency pins through Renovate. Upstream curl upgrades require a manual signed-source check before changing the version and digest.
* `sh tests/macho-test.sh out/quick/tree` first reported a post-10.9 import of _clock_gettime. With both monotonic clock probes disabled it reported four clean binaries. `llvm-otool -L` on libcurl.4.dylib reported @rpath/libcurl.4.dylib with compatibility 4.0.0 and current 4.8.0. Review that baseline on every upstream bump.
* `CURL_PROBE=$PWD/out/probe-bin sh tests/pin-test.sh out/quick/tree` printed "accepted denied leaf with matching pin" before patch 0003. Afterward it returned 60 for a denied certificate and a malformed store. This patch preserves normal insecure requests without pins. Retire it when the OpenSSL backend enforces the veto on pin-only connections.
* With an unsafe trust tree and SSL_CERT_FILE set, `sh tests/tls-test.sh out/quick/tree` reported "cli issuer|untrusted returned 0" and the OpenSSL missing-store diagnostic. Patch 0004 asks the family OpenSSL whether it has a usable compiled store before loading defaults. The same case now returns 60. `"$NM" -gU out/deps/openssl35/lib/libcrypto.3.dylib` showed T _ossl_x509_mavergreen_trust_state. This is a private interface. OpenSSL should supply a supported compiled-only default loader so this patch can go away. Recheck on every OpenSSL update.
* The archive gate reported "an undeclared dependency" in openssl.cnf and openssl.cnf.dist when running build/package.sh with test pins. Remove the installed drop-in block from the bundled configurations only. Retire the edit when openssl35 ships standalone configuration without a global include.
