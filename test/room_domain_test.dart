import 'package:flutter_test/flutter_test.dart';
import 'package:zenroom/features/alerting/domain/threshold.dart';
import 'package:zenroom/features/monitoring/domain/room.dart';

Threshold _t(String metric, double warn, [double? critical]) => Threshold(
  metric: metric,
  warnValue: warn,
  criticalValue: critical ?? 0,
  sustainedMinutes: 5,
);

Room _room(Map<String, dynamic> latest, {DateTime? ts}) => Room.fromJson({
  'id': 'r',
  'code': 'sala-03',
  'displayName': 'Sala 03',
  'floor': '1',
  'classified': true,
  'roomTypeId': 'type-1',
  'latest': {'ts': (ts ?? DateTime.now()).toUtc().toIso8601String(), ...latest},
});

void main() {
  final now = DateTime.now();

  test('Cloud room JSON maps snake-normalized keys and comfort status', () {
    final room = _room({
      'laeq': 51,
      'tempC': 22.8,
      'rhPct': 55,
      'occupiedPct': 0,
      'complete': true,
    });
    expect(room.name, 'Sala 03');
    expect(
      roomStatus(room, [_t('laeq', 50, 60)], now),
      RoomStatus.moderate,
    );
    expect(room.isFree, isTrue);
  });

  test('a room without a reading is explicitly no data', () {
    final room = Room.fromJson({
      'id': 'room-2', 'code': 'sala-02', 'displayName': 'Lounge',
      'floor': '2', 'classified': false, 'latest': null,
    });
    expect(roomStatus(room, const [], now), RoomStatus.noData);
  });

  test('latest reading exposes a separate temperature forecast', () {
    final room = _room({
      'laeq': 42,
      'tempC': 23.2,
      'rhPct': 52,
      'occupiedPct': 70,
      'complete': true,
      'forecast': {
        'probability': 0.91,
        'horizonMin': 15,
        'temperatureLimitC': 25.0,
        'modelVersion': 'zenroom-5x16x16-v1',
        'generatedAt': '2026-10-06T10:00:00Z',
      },
    });

    expect(room.latest?.forecast?.probability, 0.91);
    expect(room.latest?.forecast?.horizonMin, 15);
    expect(roomStatus(room, const [], now), RoomStatus.optimal);
  });

  test('status follows the configured thresholds, including humidity', () {
    final thresholds = [
      _t('laeq', 50, 60),
      _t('temp_c', 26, 28),
      _t('rh_pct', 60, 70),
    ];
    expect(roomStatus(_room({'laeq': 45, 'rhPct': 65}), thresholds, now),
        RoomStatus.moderate);
    expect(roomStatus(_room({'laeq': 45, 'rhPct': 72}), thresholds, now),
        RoomStatus.bad);
    expect(roomStatus(_room({'laeq': 45, 'rhPct': 50}), thresholds, now),
        RoomStatus.optimal);
  });

  test('ppd never turns the room red: the LED does not look at it', () {
    expect(
      roomStatus(_room({'laeq': 40, 'tempC': 22, 'rhPct': 50, 'ppd': 45}),
          const [], now),
      RoomStatus.optimal,
    );
  });

  test('a stale reading (older than 5 minutes) is no data', () {
    final stale = _room(
      {'laeq': 90, 'tempC': 35, 'rhPct': 90},
      ts: now.subtract(const Duration(minutes: 6)),
    );
    expect(roomStatus(stale, const [], now), RoomStatus.noData);
  });

  test('without configured thresholds the device defaults apply', () {
    // Límites de fábrica: ruido 55/60, temperatura 26/28, humedad 60/70.
    expect(roomStatus(_room({'laeq': 57}), const [], now), RoomStatus.moderate);
    expect(roomStatus(_room({'laeq': 62}), const [], now), RoomStatus.bad);
    expect(
      roomStatus(_room({'laeq': 40, 'tempC': 27}), const [], now),
      RoomStatus.moderate,
    );
    expect(
      roomStatus(_room({'laeq': 40, 'rhPct': 72}), const [], now),
      RoomStatus.bad,
    );
  });

  test('attention reason follows the metric and its threshold', () {
    final thresholds = [
      _t('laeq', 50, 60),
      _t('temp_c', 26, 28),
      _t('rh_pct', 60, 70),
    ];
    expect(
      _room({'laeq': 65, 'tempC': 22}).attentionReasonFor(thresholds, now),
      'Noise above 60 dB(A)',
    );
    expect(
      _room({'laeq': 55}).attentionReasonFor(thresholds, now),
      'Noise above 50 dB(A)',
    );
    expect(
      _room({'tempC': 29}).attentionReasonFor(thresholds, now),
      'Temperature above 28 °C',
    );
    expect(
      _room({'rhPct': 75}).attentionReasonFor(thresholds, now),
      'Humidity above 70 %',
    );
    expect(
      _room({'laeq': 40, 'tempC': 22, 'rhPct': 50}).attentionReasonFor(
        thresholds,
        now,
      ),
      isNull,
    );
  });

  test('range band compares the reading with its threshold', () {
    final noise = _t('laeq', 50, 60);
    expect(rangeBand(45, noise), RangeBand.inRange);
    expect(rangeBand(55, noise), RangeBand.nearLimit);
    expect(rangeBand(65, noise), RangeBand.outOfRange);
    expect(rangeBand(null, noise), isNull);
    expect(rangeBand(45, null), isNull);
    expect(
      rangeBand(
        45,
        Threshold(
          metric: 'laeq',
          warnValue: 50,
          criticalValue: 60,
          sustainedMinutes: 5,
          enabled: false,
        ),
      ),
      isNull,
    );
  });

  test('a reading without LAeq falls back to the potentiometer in dB', () {
    final adc = SensorMetrics.fromJson({'potentiometer': 4095});
    expect(adc.noiseDb, 90);
    expect(SensorMetrics.fromJson({'potentiometer': 0}).noiseDb, 30);
    // Con LAeq presente no se convierte nada.
    final reading = LatestReading.fromJson({
      'ts': now.toUtc().toIso8601String(),
      'laeq': 41,
      'sensors': {'potentiometer': 4095},
    });
    expect(reading.noiseValue, 41);
    expect(
      LatestReading.fromJson({
        'ts': now.toUtc().toIso8601String(),
        'sensors': {'potentiometer': 2048},
      }).noiseValue,
      closeTo(30 + 60 * 2048 / 4095, 0.01),
    );
  });

  test('a room or coworking without a name falls back to its code', () {
    final room = Room.fromJson({
      'id': 'r9', 'code': 'sala-09', 'displayName': '', 'floor': '1',
    });
    expect(room.name, 'sala-09');
    final site = Site.fromJson({'id': 's1', 'code': 'zen-code', 'name': '  '});
    expect(site.displayName, 'zen-code');
  });
}
