# System preferences on Mavericks

## Apple’s build

On Mac OS X 10.9.5 (13F1911), `/usr/bin/what /usr/bin/curl /usr/lib/libcurl.4.dylib`
reported `PROJECT:curl-78.94.1` for both. `/usr/bin/curl -V` reported curl and libcurl
7.30.0, SecureTransport and zlib 1.2.5. `/usr/bin/curl-config --configure` printed

```
--disable-static --enable-hidden-symbols --enable-threaded-resolver --with-gssapi --with-darwinssl --without-libssh2
```

Those options match [Apple’s Xcode configuration](https://github.com/apple-oss-distributions/curl/blob/curl-78.94.1/xcconfigs/common.xcconfig#L15).
Apple’s [proxy selection](https://github.com/apple-oss-distributions/curl/blob/curl-78.94.1/curl/lib/url.c#L4073-L4144)
checks environment variables. Its [TLS backend](https://github.com/apple-oss-distributions/curl/blob/curl-78.94.1/curl/lib/curl_darwinssl.c#L850-L910)
configures peer verification and the peer name through Secure Transport.

## Measured behavior

[Guest run 50114731201](https://github.com/Mavergreen/curl/actions/runs/50114731201)
ran [this comparison](https://github.com/Mavergreen/curl/blob/dcd08e0/tests/guest-preferences.py)
on a disposable 10.9.5 VM using the curl 8.24.0 artifacts from
[run 50107288904](https://github.com/Mavergreen/curl/actions/runs/50107288904).
It changed the guest’s active network service and admin TLS trust settings. Each request
started a new CLI process with `-q`. The HTTPS fixture served a leaf and intermediate,
with the private root omitted. The tests used `security add-trusted-cert -d -p ssl` and
waited six seconds after trust changes. Refresh means running the archive’s
`deps/ca-certs/libexec/ca-certs-compile --standalone`.

| Test | Apple | Package | Archive |
|---|---|---|---|
| `http_proxy` or `--proxy` | proxy | proxy | proxy |
| Matching `no_proxy` | direct | direct | direct |
| System HTTP proxy or PAC | direct | direct | direct |
| System HTTPS proxy, closed origin port | direct, 7 | direct, 7 | direct, 7 |
| Unknown private root | 60 | 60 | 60 |
| Trust root, before refresh | 0 | 0 | 60 |
| Trust root, after refresh | 0 | 0 | 0 |
| Deny issuer for localhost only, after refresh | 60 | 0 | 0 |
| Deny issuer for all TLS hosts, before refresh | 60 | 60 | 0 |
| Same denial after refresh, including with explicit `--cacert` | 60 | 60 | 60 |

Exit 0 means success, 7 means connection failure and 60 means rejection of the certificate.
`scutil --proxy` showed HTTPEnable and HTTPSEnable set to 1 on port 18681 for the manual
test, then ProxyAutoConfigEnable set to 1 with the local PAC URL. The earlier run using
the first service in the list configured an inactive serial port and is excluded.

`/usr/bin/python2.7 -B tests/fixtures/proxy-routes.py /usr/bin/curl out/real/tree/bin/curl`
reported ten passing loopback checks per binary on the development Mac. These check
routing and CONNECT requests, without changing system settings. Other proxy modes,
per-application trust, live libcurl handles and TLS resumption across trust changes
remain unverified by this comparison.
