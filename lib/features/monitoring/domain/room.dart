import '../../../core/time/utc_time.dart';
import '../../alerting/domain/threshold.dart';

enum RoomStatus { optimal, moderate, bad, noData }

/// Banda de una lectura frente a su umbral, para las etiquetas de las tarjetas.
enum RangeBand { inRange, nearLimit, outOfRange }

/// Métricas que llegan al dispositivo: son las únicas que fijan su semáforo
/// (el LED nunca mira el PPD ni la ocupación).
const deviceStatusMetrics = <String>{'laeq', 'temp_c', 'rh_pct'};

/// Límites de fábrica del dispositivo (DeviceSignals.h, lado alto): se usan
/// mientras la sala no tenga umbrales configurados o estos no se puedan
/// consultar, para que el estado siga coincidiendo con el LED.
const defaultDeviceThresholds = <Threshold>[
  Threshold(
    metric: 'laeq',
    warnValue: 55,
    criticalValue: 60,
    sustainedMinutes: 5,
  ),
  Threshold(
    metric: 'temp_c',
    warnValue: 26,
    criticalValue: 28,
    sustainedMinutes: 5,
  ),
  Threshold(
    metric: 'rh_pct',
    warnValue: 60,
    criticalValue: 70,
    sustainedMinutes: 5,
  ),
];

/// Umbrales habilitados de las métricas del dispositivo; si no hay ninguno
/// cae a los de fábrica (igual que el dispositivo sin configuración).
List<Threshold> effectiveThresholds(List<Threshold> thresholds) {
  final applicable = [
    for (final threshold in thresholds)
      if (threshold.enabled && deviceStatusMetrics.contains(threshold.metric))
        threshold,
  ];
  return applicable.isEmpty ? defaultDeviceThresholds : applicable;
}

/// Estado de la sala con los umbrales configurados en Cloud y solo lecturas
/// vigentes: coincide con lo que muestra el LED de la sala.
RoomStatus roomStatus(Room room, List<Threshold> thresholds, DateTime now) {
  if (room.latest == null || !room.hasRecentReading(now)) {
    return RoomStatus.noData;
  }
  final applicable = effectiveThresholds(thresholds);
  bool over(Threshold threshold, double? limit) =>
      limit != null &&
      limit > 0 &&
      (room.valueFor(threshold.metric) ?? 0) >= limit;
  if (applicable.any((threshold) => over(threshold, threshold.criticalValue))) {
    return RoomStatus.bad;
  }
  if (applicable.any((threshold) => over(threshold, threshold.warnValue))) {
    return RoomStatus.moderate;
  }
  return RoomStatus.optimal;
}

/// Banda de una lectura frente a su umbral; null si no hay valor o la métrica
/// no tiene un umbral habilitado.
RangeBand? rangeBand(double? value, Threshold? threshold) {
  if (value == null || threshold == null || !threshold.enabled) return null;
  if (threshold.criticalValue > 0 && value >= threshold.criticalValue) {
    return RangeBand.outOfRange;
  }
  return value >= threshold.warnValue
      ? RangeBand.nearLimit
      : RangeBand.inRange;
}

class TemperatureForecast {
  const TemperatureForecast({
    required this.probability,
    required this.horizonMin,
    required this.temperatureLimitC,
    this.modelVersion,
    this.generatedAt,
  });

  final double probability;
  final int horizonMin;
  final double temperatureLimitC;
  final String? modelVersion;
  final DateTime? generatedAt;

  factory TemperatureForecast.fromJson(Map<String, dynamic> json) =>
      TemperatureForecast(
        probability: (json['probability'] as num).toDouble(),
        horizonMin: (json['horizonMin'] as num).toInt(),
        temperatureLimitC: (json['temperatureLimitC'] as num).toDouble(),
        modelVersion: json['modelVersion'] as String?,
        generatedAt: parseUtc(json['generatedAt']),
      );
}

class LatestReading {
  const LatestReading({
    this.timestamp,
    this.noise,
    this.temperature,
    this.humidity,
    this.ppd,
    this.occupancy,
    this.forecast,
    this.sensors,
    this.complete = true,
  });
  final DateTime? timestamp;
  final double? noise;
  final double? temperature;
  final double? humidity;
  final double? ppd;
  final double? occupancy;
  final TemperatureForecast? forecast;
  final SensorMetrics? sensors;
  final bool complete;

  /// Ruido mostrado: LAeq; si la lectura no lo trae, el potenciómetro
  /// convertido a dB(A) con la regla del firmware (30..90).
  double? get noiseValue => noise ?? sensors?.noiseDb;

  factory LatestReading.fromJson(Map<String, dynamic> json) => LatestReading(
    timestamp: parseUtc(json['ts']),
    noise: (json['laeq'] as num?)?.toDouble(),
    temperature: (json['tempC'] as num?)?.toDouble(),
    humidity: (json['rhPct'] as num?)?.toDouble(),
    ppd: (json['ppd'] as num?)?.toDouble(),
    occupancy: (json['occupiedPct'] as num?)?.toDouble(),
    forecast: json['forecast'] is Map
        ? TemperatureForecast.fromJson(
            Map<String, dynamic>.from(json['forecast'] as Map),
          )
        : null,
    sensors: json['sensors'] is Map
        ? SensorMetrics.fromJson(
            Map<String, dynamic>.from(json['sensors'] as Map),
          )
        : null,
    complete: json['complete'] != false,
  );
}

/// Muestra de los sensores del ESP32: PIR de movimiento, sensor de distancia
/// y potenciómetro que simula el ruido.
class SensorMetrics {
  const SensorMetrics({
    this.sampledAt,
    this.movement,
    this.distanceCm,
    this.potentiometer,
  });
  final DateTime? sampledAt;
  final bool? movement;
  final double? distanceCm;
  final double? potentiometer;

  factory SensorMetrics.fromJson(Map<String, dynamic> json) => SensorMetrics(
    sampledAt: parseUtc(json['sampledAt']),
    movement: json['movement'] == true,
    distanceCm: (json['distanceCm'] as num?)?.toDouble(),
    potentiometer: (json['potentiometer'] as num?)?.toDouble(),
  );

  /// 0..4095 del potenciómetro -> 30..90 dB(A), igual que el firmware.
  double? get noiseDb =>
      potentiometer == null
          ? null
          : 30 + 60 * potentiometer!.clamp(0, 4095) / 4095;
}

class Room {
  const Room({
    required this.id,
    required this.code,
    required this.name,
    required this.floor,
    this.siteId,
    this.capacity,
    this.classified = true,
    this.roomTypeId,
    this.latest,
  });
  final String id;
  final String code;
  final String name;
  final String floor;
  final String? siteId;
  final int? capacity;
  final bool classified;

  /// Tipo de sala: define qué umbrales de Cloud aplican a esta sala.
  final String? roomTypeId;
  final LatestReading? latest;

  bool get isFree => (latest?.occupancy ?? 0) < 50;

  /// Readings older than this are not considered current.
  static const Duration staleAfter = Duration(minutes: 5);

  /// True si la lectura existe y tiene menos de [staleAfter] (con 60 s de
  /// tolerancia por relojes desfasados), como el "Sin datos" de la web.
  bool hasRecentReading(DateTime now) {
    final ts = latest?.timestamp;
    if (ts == null) return false;
    final age = now.difference(ts);
    return age <= staleAfter && age >= const Duration(seconds: -60);
  }

  /// People in the room: [capacity] (1 when null) if occupied, 0 if free.
  /// Null when there is no reading or it is stale (older than [staleAfter]).
  int? occupancyPeople(DateTime now) {
    if (!hasRecentReading(now)) return null;
    return isFree ? 0 : (capacity ?? 1);
  }

  /// Translatable label for the occupancy in people.
  String occupancyPeopleLabel(DateTime now) {
    final people = occupancyPeople(now);
    if (people == null) return 'Occupancy not available';
    return people == 1 ? '1 person' : '$people people';
  }

  /// Valor de la métrica (código de umbral) en la última lectura.
  double? valueFor(String metric) => switch (metric) {
    'laeq' => latest?.noiseValue,
    'temp_c' => latest?.temperature,
    'rh_pct' => latest?.humidity,
    _ => null,
  };

  Threshold? thresholdFor(String metric, List<Threshold> thresholds) {
    for (final threshold in thresholds) {
      if (threshold.metric == metric && threshold.enabled) return threshold;
    }
    return null;
  }

  /// Banda de la métrica frente a su umbral, para "En rango", etc.
  RangeBand? bandFor(String metric, List<Threshold> thresholds) =>
      rangeBand(valueFor(metric), thresholdFor(metric, thresholds));

  /// Motivo (clave traducible) por el que la sala requiere atención, según la
  /// métrica y el umbral realmente superados; null si no requiere atención.
  String? attentionReasonFor(List<Threshold> thresholds, DateTime now) {
    final status = roomStatus(this, thresholds, now);
    if (status == RoomStatus.optimal || status == RoomStatus.noData) return null;
    final applicable = effectiveThresholds(thresholds);
    // Primero los críticos, luego los de advertencia.
    for (final critical in [true, false]) {
      for (final threshold in applicable) {
        final value = valueFor(threshold.metric);
        if (value == null) continue;
        final hitCritical =
            threshold.criticalValue > 0 && value >= threshold.criticalValue;
        final limit = critical
            ? (hitCritical ? threshold.criticalValue : null)
            : (!hitCritical && value >= threshold.warnValue
                  ? threshold.warnValue
                  : null);
        if (limit == null) continue;
        final shown = limit == limit.roundToDouble()
            ? '${limit.round()}'
            : '$limit';
        return switch (threshold.metric) {
          'laeq' => 'Noise above $shown dB(A)',
          'temp_c' => 'Temperature above $shown °C',
          _ => 'Humidity above $shown %',
        };
      }
    }
    return 'Conditions are moderate';
  }

  factory Room.fromJson(Map<String, dynamic> json) {
    final displayName = '${json['displayName'] ?? ''}'.trim();
    return Room(
      id: '${json['id'] ?? ''}',
      code: '${json['code'] ?? ''}',
      // Un coworking/sala sin nombre se muestra por su código, como en la web.
      name: displayName.isNotEmpty
          ? displayName
          : ('${json['code'] ?? ''}'.trim().isEmpty
                ? 'Room'
                : '${json['code']}'),
      floor: '${json['floor'] ?? ''}',
      siteId: json['siteId']?.toString(),
      capacity: (json['capacity'] as num?)?.toInt(),
      classified: json['classified'] == true,
      roomTypeId: json['roomTypeId']?.toString(),
      latest: json['latest'] is Map
          ? LatestReading.fromJson(
              Map<String, dynamic>.from(json['latest'] as Map),
            )
          : null,
    );
  }
}

class Site {
  const Site({
    required this.id,
    required this.code,
    required this.name,
    this.address = '',
    this.timezone = 'America/Lima',
  });
  final String id;
  final String code;
  final String name;
  final String address;
  final String timezone;
  factory Site.fromJson(Map<String, dynamic> json) {
    final name = '${json['name'] ?? ''}'.trim();
    final code = '${json['code'] ?? ''}'.trim();
    return Site(
      id: '${json['id'] ?? ''}',
      code: code,
      // Sin nombre se muestra el código, como en la web.
      name: name.isNotEmpty ? name : code,
      address: '${json['address'] ?? ''}',
      timezone: '${json['timezone'] ?? 'America/Lima'}',
    );
  }

  /// Nombre para la interfaz: nunca vacío (cae al código).
  String get displayName => name.trim().isNotEmpty ? name : code;
}

class RoomType {
  const RoomType({
    required this.id,
    required this.code,
    required this.name,
    this.description = '',
  });
  final String id;
  final String code;
  final String name;
  final String description;
  factory RoomType.fromJson(Map<String, dynamic> json) => RoomType(
    id: '${json['id'] ?? ''}',
    code: '${json['code'] ?? ''}',
    name: '${json['displayName'] ?? ''}',
    description: '${json['description'] ?? ''}',
  );
}

class Reading {
  const Reading({
    required this.timestamp,
    this.noise,
    this.temperature,
    this.humidity,
    this.occupancy,
    this.sensors,
  });
  final DateTime timestamp;
  final double? noise;
  final double? temperature;
  final double? humidity;
  final double? occupancy;
  final SensorMetrics? sensors;

  /// Ruido mostrado: LAeq o, si falta, el potenciómetro convertido a dB(A).
  double? get noiseValue => noise ?? sensors?.noiseDb;

  factory Reading.fromJson(Map<String, dynamic> json) {
    final acoustic = json['acoustic'] as Map?;
    final climate = json['climate'] as Map?;
    final occupied = json['occupancy'] as Map?;
    return Reading(
      timestamp: parseUtc(json['ts']) ?? DateTime.now(),
      noise: (acoustic?['laeq'] as num?)?.toDouble(),
      temperature: (climate?['tempC'] as num?)?.toDouble(),
      humidity: (climate?['rhPct'] as num?)?.toDouble(),
      occupancy: (occupied?['occupiedPct'] as num?)?.toDouble(),
      sensors: json['sensors'] is Map
          ? SensorMetrics.fromJson(
              Map<String, dynamic>.from(json['sensors'] as Map),
            )
          : null,
    );
  }
}
