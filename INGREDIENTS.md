# Build ingredients

## Versioning

- port

## Inputs

* curl (curl license) from curl.se/download. Update UPSTREAM_VERSION and UPSTREAM_SHA256 together after checking the detached signature against 27EDEAF22F3ABCEB50DB9A125CC908FDB71E12C2. Verify the hash before extraction on every build.
* components/clang22/version selects the Shipyard compiler. Shipyard supplies SDK 10.9 including zlib, Recaulk integration and Sparkle.
* components/openssl35/version pins the Apache-2.0 OpenSSL archive. Shipyard checks the release SHA256SUMS before staging x86_64.
* components/ca-certs/version awaits a standalone release with compiled trust. Distribution remains blocked until the archive and the Shipyard curl registry entry are released.
