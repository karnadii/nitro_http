import 'dart:io';

import 'package:test/test.dart';

void main() {
  test(
    'bridge headers for iOS and macOS stay byte-identical to canonical cpp copy',
    () {
      final canonical = File('lib/src/generated/cpp/nitro_http.bridge.g.h');
      final ios = File(
        'ios/nitro_http/Sources/NitroHttpCpp/include/nitro_http.bridge.g.h',
      );
      final macos = File(
        'macos/nitro_http/Sources/NitroHttpCpp/include/nitro_http.bridge.g.h',
      );

      expect(canonical.existsSync(), isTrue);
      expect(ios.existsSync(), isTrue);
      expect(macos.existsSync(), isTrue);

      final canonicalBytes = canonical.readAsBytesSync();
      expect(ios.readAsBytesSync(), orderedEquals(canonicalBytes));
      expect(macos.readAsBytesSync(), orderedEquals(canonicalBytes));
    },
  );
}
