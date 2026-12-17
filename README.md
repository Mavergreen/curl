# curl for Mavericks

[curl and libcurl](https://curl.se/) for Mac OS X 10.9 Mavericks, with HTTP and HTTPS support.

## How to use

Install [ca-certs](https://github.com/Mavergreen/ca-certs) and
[OpenSSL 3.5](https://github.com/Mavergreen/openssl-35), then the
[curl package](https://github.com/Mavergreen/curl/releases/latest).

Run `mavergreen-curl https://curl.se/`. Apple's `curl` stays in place.

Or unpack the standalone tarball and run `bin/curl` from there.
Run `deps/ca-certs/libexec/ca-certs-compile --standalone` once after unpacking
and again whenever you change your Keychain trust settings.

To link with libcurl, see [the build instructions](docs/BUILD.md).
