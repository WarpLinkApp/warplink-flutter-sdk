import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:warplink_flutter/src/channel.dart';
import 'package:warplink_flutter/warplink_flutter.dart';

import 'support/fake_native.dart';

const String otherKey = 'wl_live_zyxwvutsrqponmlkjihgfedcba987654';

/// The plugin runs the automatic deferred check itself, after the launch link.
/// A claim or a trial made before it asked native for that check would reach
/// native with no check in flight, and be sent without the install it matches.
/// So both wait until the check was asked for. Native then waits for its answer.
/// An install whose first check is done holds nothing, and no hold outlives the
/// limit of the call.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeNative native;

  setUpNative((value) => native = value);
  setUp(() {
    native.handlers[WarpLinkMethod.isAttributionComplete] = (_) => false;
    native.handlers[WarpLinkMethod.checkDeferredDeepLink] = (_) => null;
    native.handlers[WarpLinkMethod.claimReferral] = (_) => <String, Object?>{
      'status': 'none',
    };
    native.handlers[WarpLinkMethod.trialStarted] = (_) => 'counted';
  });

  Future<void> claimAndStartTrial() async {
    await (
      WarpLink.claimReferral('user-42'),
      WarpLink.trialStarted('user-42'),
    ).wait;
  }

  /// The claim, trial and check calls native received, in order.
  List<String> sent() => native.calls
      .map((call) => call.method)
      .where(
        <String>[
          WarpLinkMethod.checkDeferredDeepLink,
          WarpLinkMethod.claimReferral,
          WarpLinkMethod.trialStarted,
        ].contains,
      )
      .toList();

  const List<String> checkFirst = <String>[
    WarpLinkMethod.checkDeferredDeepLink,
    WarpLinkMethod.claimReferral,
    WarpLinkMethod.trialStarted,
  ];
  const List<String> callsOnly = <String>[
    WarpLinkMethod.claimReferral,
    WarpLinkMethod.trialStarted,
  ];

  test(
    'WL-S79 both are sent after native was asked for the check, not after its '
    'answer',
    () async {
      final complete = Completer<bool>();
      final answer = Completer<Object?>();
      native.handlers[WarpLinkMethod.isAttributionComplete] = (_) =>
          complete.future;
      native.handlers[WarpLinkMethod.checkDeferredDeepLink] = (_) =>
          answer.future;
      final configured = WarpLink.configure(apiKey: validKey);

      final calls = claimAndStartTrial();
      await pump();
      expect(sent(), isEmpty);
      complete.complete(false);
      await (configured, calls).wait;

      expect(sent(), checkFirst);
      answer.complete(null);
    },
  );

  test(
    'WL-S79 both wait for the launch link that comes before the check',
    () async {
      final pending = Completer<void>();
      native.pendingGate = pending;
      await WarpLink.configure(apiKey: validKey, onLink: (_) {});

      final calls = claimAndStartTrial();
      await pump();
      expect(sent(), isEmpty);
      pending.complete();
      await calls;

      expect(sent(), checkFirst);
    },
  );

  test(
    'WL-S79 both are sent when the check turns out not to be needed',
    () async {
      native.handlers[WarpLinkMethod.isAttributionComplete] = (_) => true;
      final configured = WarpLink.configure(apiKey: validKey);

      await claimAndStartTrial();
      await configured;

      expect(sent(), callsOnly);
    },
  );

  test('WL-S79 both are sent when native refuses the configuration', () async {
    native.handlers[WarpLinkMethod.configure] = (_) =>
        throw PlatformException(code: 'E_SERVER_ERROR', message: 'refused');
    final configured = expectLater(
      WarpLink.configure(apiKey: validKey),
      throwsA(isA<WarpLinkException>()),
    );

    await claimAndStartTrial();
    await configured;

    expect(sent(), callsOnly);
  });

  test('WL-S79 with the automatic check off they are sent at once', () async {
    native.pendingGate = Completer<void>();
    await WarpLink.configure(
      apiKey: validKey,
      onLink: (_) {},
      automaticDeferredDeepLinks: false,
    );

    await claimAndStartTrial();

    expect(sent(), callsOnly);
  });

  test('WL-S79 before configure they go to native at once', () async {
    await claimAndStartTrial();

    expect(sent(), callsOnly);
  });

  test(
    'WL-S79 both wait through a second configure with another key',
    () async {
      final first = Completer<bool>();
      final second = Completer<bool>();
      native.handlers[WarpLinkMethod.isAttributionComplete] = (_) =>
          first.future;
      await WarpLink.configure(apiKey: validKey);
      await pump();
      final calls = claimAndStartTrial();

      native.handlers[WarpLinkMethod.isAttributionComplete] = (_) =>
          second.future;
      await WarpLink.configure(apiKey: otherKey);
      first.complete(false);
      await pump();
      expect(sent(), isEmpty);
      second.complete(false);
      await calls;

      expect(sent(), checkFirst);
    },
  );

  for (final (name, answer) in <(String, Object? Function())>[
    ('the first check is done', () => true),
    ('native cannot say', () => throw PlatformException(code: 'E_STORAGE')),
  ]) {
    test(
      'WL-S79 both are sent before an unanswered launch link when $name',
      () async {
        native.handlers[WarpLinkMethod.isAttributionComplete] = (_) => answer();
        native.pendingGate = Completer<void>();
        await WarpLink.configure(apiKey: validKey, onLink: (_) {});

        final calls = claimAndStartTrial();
        await pump();

        expect(sent(), callsOnly);
        await calls;
      },
    );
  }

  testWidgets(
    'WL-S79 a check never asked for holds each call 15 seconds, then it is '
    'sent once',
    (tester) async {
      // A runtime built in setUp would answer outside the test's fake clock.
      await WarpLink.resetForTesting();
      final launchLink = Completer<void>();
      native.pendingGate = launchLink;
      await WarpLink.configure(apiKey: validKey, onLink: (_) {});

      final calls = claimAndStartTrial();
      await tester.pump(const Duration(milliseconds: 14999));
      expect(sent(), isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      expect(sent(), callsOnly);
      await calls;

      launchLink.complete();
      // The ledger replay needs the real event loop, then the test's microtasks.
      await tester.runAsync(pump);
      await tester.pumpAndSettle();
      expect(sent(), <String>[
        ...callsOnly,
        WarpLinkMethod.checkDeferredDeepLink,
      ]);
    },
  );

  testWidgets('WL-S79 the 15 seconds count from the call, not from configure', (
    tester,
  ) async {
    native.pendingGate = Completer<void>();
    await WarpLink.configure(apiKey: validKey, onLink: (_) {});
    await tester.pump(const Duration(seconds: 10));

    final claim = WarpLink.claimReferral('user-42');
    await tester.pump(const Duration(milliseconds: 14999));
    expect(sent(), isEmpty);
    await tester.pump(const Duration(milliseconds: 1));

    expect(sent(), <String>[WarpLinkMethod.claimReferral]);
    await claim;
  });
}
