import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warplink_flutter/src/channel.dart';
import 'package:warplink_flutter/warplink_flutter.dart';

import 'support/fake_native.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeNative native;

  setUpNative((value) => native = value);

  void answer(Object? value) =>
      native.handlers[WarpLinkMethod.trialStarted] = (_) => value;

  group('trialStarted', () {
    test('WL-S78 sends the user id to native as written', () async {
      answer('counted');

      await WarpLink.trialStarted(' user-42 ');

      expect(native.argumentsOf(WarpLinkMethod.trialStarted), <String, Object?>{
        'userId': ' user-42 ',
      });
    });

    for (final (wire, result) in <(String, TrialStartedResult)>[
      ('counted', TrialStartedResult.counted),
      ('already_counted', TrialStartedResult.alreadyCounted),
      ('not_counted', TrialStartedResult.notCounted),
    ]) {
      test('WL-S78 answers $wire', () async {
        answer(wire);

        expect(await WarpLink.trialStarted('user-42'), result);
      });
    }

    for (final raw in <Object?>[
      null,
      'queued',
      <String, Object?>{'status': 'counted'},
    ]) {
      test('WL-S78 an unreadable answer ($raw) is not counted', () async {
        answer(raw);

        expect(
          await WarpLink.trialStarted('user-42'),
          TrialStartedResult.notCounted,
        );
      });
    }

    for (final code in <String>[
      'E_NOT_CONFIGURED',
      'E_NETWORK_ERROR',
      'E_INVALID_API_KEY',
      'E_SERVER_ERROR',
    ]) {
      test('WL-S78 a $code failure is an error', () async {
        native.handlers[WarpLinkMethod.trialStarted] = (_) =>
            throw PlatformException(code: code, message: 'nope');

        await expectLater(
          WarpLink.trialStarted('user-42'),
          throwsA(
            isA<WarpLinkException>().having((e) => e.wireCode, 'code', code),
          ),
        );
      });
    }
  });
}
