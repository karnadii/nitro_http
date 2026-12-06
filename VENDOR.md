# Vendor patches for Tale Haven

This is `karnadii/nitro_http`, a fork of
[`Shreemanarjun/nitro_http`](https://github.com/Shreemanarjun/nitro_http), used
by [`packages/flutter/network_nitro`](../packages/flutter/network_nitro) through
a path dependency. Branch: `vendor/tale-haven`.

Upstream is consumed as-is except for the patches below. Re-apply or rebase them
on every upstream sync, then rebuild the Flutter Linux app and run the
conformance gate:

```sh
cd packages/flutter/http_benchmark
flutter build linux --release
./build/linux/x64/release/bundle/http_benchmark --conformance --only=nitro
```

## Patches

| Area             | Change                                                                                                                                                                                                                       | Files                                                                                                                               |
| ---------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| Per-request DNS  | `RawRequestOptions.resolvedHosts`, `RequestOptions.resolvedHosts`, and `strictResolvedHosts`. Applies expirable `+host:port:ip` `CURLOPT_RESOLVE` entries, and in strict mode installs `CURLOPT_RESOLVER_START_FUNCTION` (forbidding system DNS fallback) and `CURLOPT_OPENSOCKETFUNCTION` against an engine-level refcounted `(ip, port)` allowlist. | `lib/src/nitro_http.native.dart`, `lib/src/api/request.dart`, `lib/src/internal/raw_mapping.dart`, `src/engine/Common.h`, `src/engine/CurlEngine.{h,cpp}`, `src/engine/RequestTask.{h,cpp}` |
| Per-request cap  | `RawRequestOptions.maxResponseBytes` and `RequestOptions.maxResponseBytes` (`-1` inherit, `0` unlimited, `>0` byte limit), checked on both `CURLOPT_MAXFILESIZE_LARGE` and decoded bytes so buffered calls can enforce a ceiling without breaking streaming downloads. | `lib/src/nitro_http.native.dart`, `lib/src/api/request.dart`, `lib/src/internal/raw_mapping.dart`, `src/engine/RequestTask.cpp` |
| Encoded body     | `RawRequestOptions.decodeContent` and `RequestOptions.decodeContent`; `beginContentDecoding` becomes a no-op when false. Lets the shared observer cap a decompression bomb before inflation.                                 | same as above, plus `src/engine/RequestTask.cpp`                                                                                    |
| HTTP/1.0 & H3    | `RawHttpVersionPref.http10Only` (mapped to `CURL_HTTP_VERSION_1_0`; `PIPEWAIT` off) placed at end of enum; `http3Only` fails closed when `CURLOPT_HTTP_VERSION_3ONLY` or QUIC is absent; `NITRO_HTTP_ALLOW_SYSTEM_CURL` defaults to `OFF`. | native spec, `api/settings.dart`, `internal/raw_mapping.dart`, `src/deps.cmake`, `src/engine/ClientConfig.cpp`                      |
| HTTPS proxy      | `RawProxyMode.https` (at end of enum), `ProxyKind.https`, `ProxySettings.https`, mapped to `CURLPROXY_HTTPS`, with `CertStore` using default/platform CA roots under `RootCaSource::None`/`CustomPem` (never clearing `PROXY_SSL_VERIFYPEER` for origin pins) and using `CURLOPT_PROXYUSERNAME`/`CURLOPT_PROXYPASSWORD`. | native spec, `api/settings.dart`, `internal/raw_mapping.dart`, `src/engine/{ClientConfig,CertStore,RequestTask}.{h,cpp}`            |
| SOCKS4           | `RawProxyMode.socks4`, `ProxyKind.socks4`, `ProxySettings.socks4`, mapped to `CURLPROXY_SOCKS4`.                                                                                                                             | same as HTTPS proxy                                                                                                                 |
| Explicit proxy   | An explicit proxy sets `CURLOPT_NOPROXY` even when the list is empty, so `NO_PROXY` in the environment cannot silently bypass it for loopback.                                                                               | `src/engine/ClientConfig.cpp`                                                                                                       |
| Platform headers | The iOS and macOS bridge headers are regenerated from `lib/src/generated/cpp/nitro_http.bridge.g.h`; the committed copies were missing the HTTP/1.0, HTTPS-proxy and SOCKS4 enum values.                                     | `ios/.../nitro_http.bridge.g.h`, `macos/.../nitro_http.bridge.g.h`                                                                  |

Regenerate the bridge after editing the native spec:

```sh
flutter pub get
dart run build_runner build
```

`pubspec.yaml` pins `nitro_generator` to the version that generated the
committed bridge (0.9.1), so a regeneration does not rewrite every generated
file with a generator upgrade.

After regenerating the canonical header, copy it to both platform copies:

```sh
cp lib/src/generated/cpp/nitro_http.bridge.g.h \
  ios/nitro_http/Sources/NitroHttpCpp/include/nitro_http.bridge.g.h
cp lib/src/generated/cpp/nitro_http.bridge.g.h \
  macos/nitro_http/Sources/NitroHttpCpp/include/nitro_http.bridge.g.h
```

The copies are byte-identical and carry no platform-specific definitions. A
macOS/iOS build is still required to prove the Xcode targets compile.

## Native build

The package downloads/builds libcurl on the first Flutter build. The adapter
keeps `enableCompression: true` for buffered requests and sets
`decodeContent: false` per observed transfer, then decodes gzip/deflate in Dart
so the size cap applies before inflation. The connection pool is raised by the
adapter through `PoolSettings`, not here.
