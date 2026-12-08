import '../../../domain/entities/room_snapshot.dart';
import '../../../domain/entities/thresholds.dart';

/// One editable number on the room settings screen.
class ThresholdField {
  const ThresholdField({
    required this.id,
    required this.label,
    required this.unit,
    required this.help,
    required this.min,
    required this.max,
    required this.read,
    this.defaultValue,
  });

  final String id;
  final String label;
  final String unit;
  final String help;
  final int min;
  final int max;
  final int Function(RoomSnapshot room) read;
  final int? defaultValue;
}

const _d = Thresholds();

final roomFieldGroups = <(String, List<ThresholdField>)>[
  (
    'Room',
    [
      ThresholdField(
        id: 'capacity',
        label: 'Capacity',
        unit: 'people',
        help:
            'How many people the room is meant to hold. More than this raises an alert.',
        min: 1,
        max: 10000,
        read: (r) => r.capacity,
      ),
    ],
  ),
  (
    'Air quality',
    [
      ThresholdField(
        id: 'co2ElevatedPpm',
        label: 'CO2 elevated from',
        unit: 'ppm',
        help: 'At or above this the air is shown as Elevated.',
        min: 300,
        max: 10000,
        read: (r) => r.thresholds.co2ElevatedPpm,
        defaultValue: _d.co2ElevatedPpm,
      ),
      ThresholdField(
        id: 'co2HighPpm',
        label: 'CO2 high above',
        unit: 'ppm',
        help: 'Above this the air is High and an alert starts.',
        min: 300,
        max: 10000,
        read: (r) => r.thresholds.co2HighPpm,
        defaultValue: _d.co2HighPpm,
      ),
    ],
  ),
  (
    'Device timing',
    [
      ThresholdField(
        id: 'staleAfterSec',
        label: 'Stale after',
        unit: 's',
        help: 'Readings older than this are greyed out as Stale.',
        min: 1,
        max: 3600,
        read: (r) => r.thresholds.staleAfterSec,
        defaultValue: _d.staleAfterSec,
      ),
      ThresholdField(
        id: 'offlineAfterSec',
        label: 'Offline after',
        unit: 's',
        help: 'A device silent for this long is Offline and raises an alert.',
        min: 2,
        max: 86400,
        read: (r) => r.thresholds.offlineAfterSec,
        defaultValue: _d.offlineAfterSec,
      ),
    ],
  ),
  (
    'Occupancy',
    [
      ThresholdField(
        id: 'vacancyTimeoutMin',
        label: 'Vacant after',
        unit: 'min',
        help:
            'How long the count must be 0 and CO2 not rising before the room is Vacant.',
        min: 1,
        max: 240,
        read: (r) => r.thresholds.vacancyTimeoutMin,
        defaultValue: _d.vacancyTimeoutMin,
      ),
      ThresholdField(
        id: 'co2RisePpmPer5Min',
        label: 'CO2 rise that means someone is in',
        unit: 'ppm per 5 min',
        help: 'With a count of 0, a rise this big shows Likely occupied.',
        min: 1,
        max: 1000,
        read: (r) => r.thresholds.co2RisePpmPer5Min,
        defaultValue: _d.co2RisePpmPer5Min,
      ),
      ThresholdField(
        id: 'driftMarginPpm',
        label: 'Empty-room margin',
        unit: 'ppm',
        help:
            'CO2 within this much of the room\'s empty level counts as empty.',
        min: 0,
        max: 2000,
        read: (r) => r.thresholds.driftMarginPpm,
        defaultValue: _d.driftMarginPpm,
      ),
      ThresholdField(
        id: 'driftWindowMin',
        label: 'Drift check window',
        unit: 'min',
        help:
            'If CO2 stays near empty this long with no crossings, the count is flagged as drifted.',
        min: 5,
        max: 240,
        read: (r) => r.thresholds.driftWindowMin,
        defaultValue: _d.driftWindowMin,
      ),
    ],
  ),
];

final allThresholdFields = [for (final g in roomFieldGroups) ...g.$2];

/// Builds an update with only the fields in [changed].
ThresholdsUpdate buildUpdate(Map<String, int> changed) => ThresholdsUpdate(
  capacity: changed['capacity'],
  co2ElevatedPpm: changed['co2ElevatedPpm'],
  co2HighPpm: changed['co2HighPpm'],
  staleAfterSec: changed['staleAfterSec'],
  offlineAfterSec: changed['offlineAfterSec'],
  vacancyTimeoutMin: changed['vacancyTimeoutMin'],
  co2RisePpmPer5Min: changed['co2RisePpmPer5Min'],
  driftMarginPpm: changed['driftMarginPpm'],
  driftWindowMin: changed['driftWindowMin'],
);
