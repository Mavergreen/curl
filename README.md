# curl for Mavericks

An x86_64 curl command and shared libcurl SDK for Mac OS X 10.9.5. Both use the same library, Mavergreen OpenSSL 3.5 and the trust store compiled by ca-certs. This port targets HTTP and HTTPS.

**Pre-release.** The standalone ca-certs archive and Shipyard's curl registry entry are still pending. No public build is ready. A fixture package is for disposable tests only.

## Use the command

The package layout puts curl under `/usr/local/mavergreen/curl` and exports only `mavergreen-curl`. Install ca-certs and openssl35 before curl. For the archive, unpack it and point P at the extracted directory. Keep its entire tree together.

```sh
P=/usr/local/mavergreen/curl
"$P/bin/curl" -q -fsSL --proto '=https' --proto-redir '=https' \
  --max-time 60 https://downloads.claude.ai/claude-code-releases/latest
```

Keep `-q` first for automation so user configuration cannot change verification. Both protocol restrictions matter when a server redirects. Check the transfer's exit status before using a download. For an installer that invokes bare curl, set `PATH="$P/bin:$PATH"` only on its child process. The first download still needs a trusted delivery channel. This product leaves system curl, other programs' embedded clients and shell profiles alone.

Run `"$P/bin/curl" -q -V` for the actual feature list. The local candidate reported curl and libcurl 8.24.0, OpenSSL 3.5.10, zlib 1.2.5, HTTP, HTTPS, HTTPS proxies and IPv6.

## Link an application

Place the extracted tree at `app/deps/curl`. From the project root, with Shipyard installed, compile a client at `app/bin/probe`.

```sh
. build/msc.sh
flags=$(sh "$SHIPYARD/cc-env.sh" --sh --arch x86_64 components/clang22) || exit 1
eval "$flags"
mkdir -p app/bin
"$CC" $CFLAGS -Iapp/deps/curl/include tests/fixtures/consumer.c \
  $LDFLAGS -Lapp/deps/curl/lib -lcurl \
  -Wl,-rpath,@executable_path/../deps/curl/lib -o app/bin/probe
```

For an installed dependency, use `-I"$P/include" -L"$P/lib" -lcurl -Wl,-rpath,"$P/lib"`. The relocatable pkg-config file supplies the include and library flags. The client supplies the rpath. Keep the client and its private dependencies in directories other users cannot write.

## Trust and updates

The archive starts with a compiled seed. It cannot know your local roots or distrust decisions. The planned refresh command is `"$P/deps/ca-certs/libexec/ca-certs-compile" --standalone`. Run it after extraction and after keychain changes, then restart clients. **Refresh with a released archive remains unverified.** For a managed installation the package links to the shared ca-certs and openssl35 products.

Use explicit `--cacert` or `CURLOPT_CAINFO` for private roots. Ambient CA variables are ignored. An explicit root cannot undo a denial. Do not disable peer verification. The tests cover store formats 1 and 2, including rejection when deny data is broken.

Replace a standalone tree as a unit and refresh it again. The package includes a Sparkle updater. Remove the installed product with `sudo mavergreen uninstall curl` after removing dependents that link to it.

## Build and verify

Use a Shipyard installation with clang22 and SDK 10.9. The build deliberately fails until `components/ca-certs/version` names a verified standalone release. Add the pin to the declared state in INGREDIENTS.md at the same time. A registry release is required for packaging.

```sh
shipyard-cmake --preset x86_64
shipyard-cmake --build --preset x86_64
out="$PWD/out/x86_64/product"
version=$(sh build/version.sh auto | sed -n 's/^FULL=//p')
sh build/package.sh "$out" "$version"
. build/msc.sh
sh "$SHIPYARD/run-repo-tests.sh" --strict-host
sh "$SHIPYARD/check-family-conventions.sh"
```

Use fresh package output for each build. For offline builds stage the toolchain, SDK, Sparkle and Shipyard tools first, put the pinned source tarball in CURL_CACHE, and set MAVERGREEN_RELEASES to a file URL mirroring the pinned GitHub releases including SHA256SUMS. Never publish a fixture build or unsigned feed.

Release acceptance requires the unmodified release dependencies and the clean-guest test in the release workflow. The guest exercises the moved archive before installing packages. The clean guest, Linux and modern macOS paths remain unverified locally.

## Compatibility baseline

The first candidate uses `@rpath/libcurl.4.dylib` with compatibility version 4.0.0 and current version 4.8.0. The upgrade fixture reuses a prelinked client across reinstallation. Cross-version compatibility is unverified until a previous published release is available to test against its successor.
