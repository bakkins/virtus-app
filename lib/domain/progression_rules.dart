/// Shared thresholds used by the progression engine.
abstract final class ProgressionRules {
  /// Divisor in the RIR-adjusted strength estimate.
  static const strengthRirDivisor = 30.0;

  /// RIR above this value is treated as this value.
  static const maxRirCredit = 5;

  /// Volume is reduced by this amount per RIR.
  static const volumeRirPenalty = 0.05;

  /// Volume never drops below this multiplier.
  static const minVolumeFactor = 0.5;

  /// Strength change above this percentage counts as progressing.
  static const strengthProgressBuffer = 1.5;

  /// Strength change at or above this percentage can still be progressing
  /// when RIR or reps improve.
  static const strengthHoldBuffer = -0.5;

  /// RIR improvement needed to count as progressing.
  static const rirProgressThreshold = 0.5;

  /// Strength change below this percentage counts as falling.
  static const strengthFallBuffer = -1.5;

  /// RIR decline needed to count as falling.
  static const rirFallThreshold = -1.0;
}
