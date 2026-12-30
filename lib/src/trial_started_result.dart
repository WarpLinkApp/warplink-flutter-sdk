/// The answer to `WarpLink.trialStarted`. All three are ordinary answers, not
/// errors.
enum TrialStartedResult {
  /// The trial was counted for the link this install came from.
  counted('counted'),

  /// The trial of this user was counted before.
  alreadyCounted('already_counted'),

  /// Nothing was counted: counting free trials is off for this app in the
  /// dashboard, or no WarpLink link led to this install. With debug logging on,
  /// the native SDK logs which.
  notCounted('not_counted');

  const TrialStartedResult(this.wireValue);

  /// The value used on the platform channel.
  final String wireValue;

  /// Parses a channel value. A value this version cannot read is [notCounted],
  /// since a trial report must never fail the trial that triggered it.
  static TrialStartedResult fromWire(Object? value) => values.firstWhere(
    (result) => result.wireValue == value,
    orElse: () => notCounted,
  );
}
