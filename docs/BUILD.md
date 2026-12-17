# Building and testing curl for Mavericks

## Automated transfers

Set `P` to the extracted tree or `/usr/local/mavergreen/curl`. Keep `-q` first to ignore user configuration. Restrict both the original URL and all redirects to HTTPS.

```sh
"$P/bin/curl" -q -fsSL --proto '=https' --proto-redir '=https' \
  --max-time 60 https://downloads.claude.ai/claude-code-releases/latest
```

Check the exit status before using a download. For an installer that calls bare curl, set `PATH="$P/bin:$PATH"` only for the child process.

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

For an installed dependency, set `P=/usr/local/mavergreen/curl` and use `-I"$P/include" -L"$P/lib" -lcurl -Wl,-rpath,"$P/lib"`. The relocatable pkg-config file supplies the include and library flags. The client supplies the rpath. Keep the client and its private dependencies in directories other users cannot write.

## Trust and updates

The package uses the shared ca-certs store and its LaunchDaemon. For a standalone copy, set
`P` to the directory where you unpacked curl. Run this as the user who owns the tree before
first use, after replacing the archive and whenever Keychain trust changes.

```sh
"$P/deps/ca-certs/libexec/ca-certs-compile" --standalone
```

For a persistent installation, schedule this command with a per-user LaunchAgent or equivalent.
Use an absolute path, trigger it when trust settings change and include a periodic fallback.
Keep one job per private copy. Avoid overlapping scheduled and manual runs. Check for a
successful run that began after the change, then restart clients that cache trust. See the
[ca-certs installer guide](https://github.com/Mavergreen/ca-certs/blob/main/docs/ca-certs-compile.md#keeping-an-archive-current). The package daemon never
refreshes this copy. Until a refresh succeeds, a newly distrusted issuer can still be accepted.

**Known limitation.** Even a successful refresh misses hostname-specific trust settings.
See [the Mavericks comparison](MAVERICKS.md) for the measured differences from Apple curl.

Use explicit `--cacert` or `CURLOPT_CAINFO` for private roots. Ambient CA variables are ignored. An explicit root cannot undo a compiled denial. Do not disable peer verification. The tests cover store formats 1 and 2, including rejection when deny data is broken.

Replace a standalone tree as a unit and refresh it again. The package includes a Sparkle updater. Remove the installed product with `sudo mavergreen uninstall curl` after removing dependents that link to it.

## Build and verify

Use a Shipyard installation with clang22 and SDK 10.9. Packaging requires a Shipyard release that registers curl.

```sh
. build/output.sh
shipyard-cmake --preset x86_64
shipyard-cmake --build --preset x86_64
version=$(sh build/version.sh auto | sed -n 's/^FULL=//p')
sh build/package.sh "$CURL_OUT" "$version"
. build/msc.sh
sh "$SHIPYARD/run-repo-tests.sh" --strict-host
sh "$SHIPYARD/check-family-conventions.sh"
```

Use fresh package output for each build. For offline builds stage the toolchain, SDK, Sparkle and Shipyard tools first, put the pinned source tarball in CURL_CACHE, and set MAVERGREEN_RELEASES to a file URL mirroring the pinned GitHub releases including SHA256SUMS. Never publish a fixture build or unsigned feed.

Release acceptance requires the unmodified release dependencies and the clean-guest test in the release workflow. The VM boots without the AquaTransport layer. Its base image uses Mavergreen OpenSSH for access. Before installing curl, the workflow checks package receipts and trust settings, then uses sandbox-exec to block reads of /usr/local/mavergreen during the moved archive test. This test isolates the archive from the installed family prefix. The guest still has its SSH service.

## Compatibility baseline

The initial ABI uses `@rpath/libcurl.4.dylib` with compatibility version 4.0.0 and current version 4.8.0. The upgrade fixture reuses a prelinked client across reinstallation. Cross-version compatibility is unverified until a previous published release is available to test against its successor.
