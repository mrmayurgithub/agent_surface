import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Strict 3-layer dependency boundaries', () {
    test('Layer 0 (core) has ZERO package:flutter imports', () {
      final coreFiles = <File>[
        File('lib/core.dart'),
        ...Directory('lib/src/core')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart')),
      ];
      expect(coreFiles, isNotEmpty);

      for (final file in coreFiles) {
        final content = file.readAsStringSync();
        expect(
          content.contains('package:flutter/'),
          isFalse,
          reason: '${file.path} must stay pure Dart with zero Flutter imports.',
        );
      }
    });

    test('Layer 1 (headless) and Layer 2 (presets) have ZERO Material/Cupertino imports', () {
      final uiFiles = <File>[
        File('lib/headless.dart'),
        File('lib/presets.dart'),
        ...Directory('lib/src/headless')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart')),
        ...Directory('lib/src/presets')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart')),
      ];
      expect(uiFiles, isNotEmpty);

      for (final file in uiFiles) {
        final content = file.readAsStringSync();
        expect(
          content.contains('package:flutter/material.dart'),
          isFalse,
          reason: '${file.path} must not depend on Material.',
        );
        expect(
          content.contains('package:flutter/cupertino.dart'),
          isFalse,
          reason: '${file.path} must not depend on Cupertino.',
        );
      }
    });
  });
}
