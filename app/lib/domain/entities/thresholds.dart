class Thresholds {
  const Thresholds({
    this.co2ElevatedPpm = 800,
    this.co2HighPpm = 1200,
    this.staleAfterSec = 15,
    this.offlineAfterSec = 60,
    this.vacancyTimeoutMin = 10,
    this.co2RisePpmPer5Min = 30,
    this.driftMarginPpm = 100,
    this.driftWindowMin = 30,
  });

  final int co2ElevatedPpm;
  final int co2HighPpm;
  final int staleAfterSec;
  final int offlineAfterSec;
  final int vacancyTimeoutMin;
  final int co2RisePpmPer5Min;
  final int driftMarginPpm;
  final int driftWindowMin;

  @override
  bool operator ==(Object other) =>
      other is Thresholds &&
      other.co2ElevatedPpm == co2ElevatedPpm &&
      other.co2HighPpm == co2HighPpm &&
      other.staleAfterSec == staleAfterSec &&
      other.offlineAfterSec == offlineAfterSec &&
      other.vacancyTimeoutMin == vacancyTimeoutMin &&
      other.co2RisePpmPer5Min == co2RisePpmPer5Min &&
      other.driftMarginPpm == driftMarginPpm &&
      other.driftWindowMin == driftWindowMin;

  @override
  int get hashCode => Object.hash(
    co2ElevatedPpm,
    co2HighPpm,
    staleAfterSec,
    offlineAfterSec,
    vacancyTimeoutMin,
    co2RisePpmPer5Min,
    driftMarginPpm,
    driftWindowMin,
  );
}

/// Only the fields that are set are sent to the server.
class ThresholdsUpdate {
  const ThresholdsUpdate({
    this.capacity,
    this.co2ElevatedPpm,
    this.co2HighPpm,
    this.staleAfterSec,
    this.offlineAfterSec,
    this.vacancyTimeoutMin,
    this.co2RisePpmPer5Min,
    this.driftMarginPpm,
    this.driftWindowMin,
  });

  final int? capacity;
  final int? co2ElevatedPpm;
  final int? co2HighPpm;
  final int? staleAfterSec;
  final int? offlineAfterSec;
  final int? vacancyTimeoutMin;
  final int? co2RisePpmPer5Min;
  final int? driftMarginPpm;
  final int? driftWindowMin;
}
