import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warplink_flutter/src/channel.dart';
import 'package:warplink_flutter/warplink_flutter.dart';

import 'support/fake_native.dart';
import 'support/referral_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeNative native;

  setUpNative((value) => native = value);

  void answer(MethodHandler reply) =>
      native.handlers[WarpLinkMethod.claimReferral] = reply;

  group('signedUp', () {
    test('WL-S80 makes the native claim call with the id as written', () async {
      answer((_) => claimMap());

      final signup = await WarpLink.signedUp(' user-42 ');

      expect(
        native.argumentsOf(WarpLinkMethod.claimReferral),
        <String, Object?>{'installerId': ' user-42 '},
      );
      expect(signup, await WarpLink.claimReferral(' user-42 '));
    });

    for (final (name, id) in <(String, String)>[
      ('empty', ''),
      ('too long', 'x' * 129),
      ('too long in two-unit characters', '\u{1F600}' * 65),
    ]) {
      test('WL-S80 a user id that is $name fails without a request', () async {
        var asked = false;
        answer((_) {
          asked = true;
          return claimMap();
        });

        await expectLater(
          WarpLink.signedUp(id),
          throwsA(
            isA<WarpLinkServerException>().having(
              (error) => error.message,
              'message',
              'userId must be 1 to 128 characters',
            ),
          ),
        );
        expect(asked, isFalse);
      });
    }

    test('WL-S80 a native failure is an error', () async {
      answer((_) => throw PlatformException(code: 'E_NOT_CONFIGURED'));

      await expectLater(
        WarpLink.signedUp('user-42'),
        throwsA(isA<WarpLinkNotConfiguredException>()),
      );
    });
  });
}
