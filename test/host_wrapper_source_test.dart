import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Dart tests script the native side, so the sdk platform each native
/// plugin declares is pinned from its source.
void main() {
  String read(String path) => File(path).readAsStringSync();

  void expectDeclaredBeforeConfigure(String source, String declare) {
    final declared = source.indexOf(declare);
    expect(
      declared,
      isNonNegative,
      reason: 'the plugin never declares flutter',
    );
    expect(declared, lessThan(source.indexOf('WarpLink.configure(')));
  }

  test('WL-S77 the iOS plugin declares flutter before it configures native', () {
    expectDeclaredBeforeConfigure(
      read(
        'ios/warplink_flutter/Sources/warplink_flutter/LiveWarpLinkNative.swift',
      ),
      'WarpLink.declareHostWrapper("flutter")',
    );
  });

  test(
    'WL-S77 the Android plugin declares flutter before it configures native',
    () {
      expectDeclaredBeforeConfigure(
        read(
          'android/src/main/kotlin/app/warplink/flutter/AndroidNativeSdk.kt',
        ),
        'WarpLink.declareHostWrapper("flutter")',
      );
    },
  );
}
