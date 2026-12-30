import 'dart:async';

/// The longest a claim or a trial report is held for the automatic deferred
/// check, counted from the call. Both natives put the same limit on their own
/// wait.
const Duration callWaitCeiling = Duration(seconds: 15);

/// Holds back the calls that report this install while the plugin has yet to
/// ask native for its automatic deferred check.
///
/// Native makes a claim or a trial report wait for a check that is in flight.
/// The plugin asks for that check only after the launch link and a native
/// round trip, so without a hold a call made right after `configure` would
/// reach native first and be sent without the install the check matches.
final class CheckHandoff {
  final Set<Future<void>> _holds = <Future<void>>{};

  /// Starts a hold. The returned step ends it: once native was asked for the
  /// check, or once it is clear that it will not be. Running it again does
  /// nothing.
  void Function() hold() {
    final ended = Completer<void>();
    _holds.add(ended.future);
    return () {
      if (!ended.isCompleted) {
        _holds.remove(ended.future);
        ended.complete();
      }
    };
  }

  /// Completes once no hold is left, those started while waiting included, and
  /// after [callWaitCeiling] at the latest.
  Future<void> checkRequested() =>
      _noHoldLeft().timeout(callWaitCeiling, onTimeout: () {});

  Future<void> _noHoldLeft() async {
    while (_holds.isNotEmpty) {
      await Future.wait(_holds.toList());
    }
  }
}
