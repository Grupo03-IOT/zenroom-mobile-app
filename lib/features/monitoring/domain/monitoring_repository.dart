import 'room.dart';

abstract interface class MonitoringRepository {
  Future<List<Room>> rooms(String token);
  Future<List<Site>> sites(String token);
  Future<List<RoomType>> roomTypes(String token, String siteId);
  Future<Room> room(String token, String id);
  Future<List<Reading>> readings(
    String token,
    String roomId,
    DateTime from,
    DateTime to,
  );

  /// Última lectura de la sala, para las muestras en vivo del detalle.
  /// Null si la sala no ha reportado todavía.
  Future<Reading?> latestSample(String token, String roomId);
  Future<Site> createSite(String token, Map<String, dynamic> site);
  Future<RoomType> createRoomType(
    String token,
    String siteId,
    Map<String, dynamic> type,
  );

  /// Crea una sala con el tipo interno del local y las personas cuando está ocupada.
  Future<Room> createRoom(
    String token, {
    required String siteId,
    required String name,
    required String roomTypeId,
    int? capacity,
  });

  /// Cambia las personas que usan la sala cuando está ocupada (1 a 500).
  Future<Room> updateRoomCapacity(String token, String roomId, int capacity);

  /// Borrado lógico: la sala deja de listarse, su historial se conserva y sus
  /// dispositivos se borran con ella.
  Future<void> deleteRoom(String token, String roomId);

  /// Coworkings a los que se unió el miembro.
  Future<List<String>> joinedSites(String token);
  Future<void> joinSite(String token, String siteId);
  Future<void> leaveSite(String token, String siteId);
}

/// Todas las salas son de coworking: usan un único tipo interno ("Meeting room")
/// que define sus umbrales. La app no lo muestra; lo asigna sola a cada sala nueva.
const defaultRoomTypeData = <String, dynamic>{
  'code': 'meeting-room',
  'displayName': 'Meeting room',
  'description': '',
};

RoomType? defaultRoomType(List<RoomType> types) {
  for (final type in types) {
    if (type.code == defaultRoomTypeData['code']) return type;
  }
  for (final type in types) {
    if (RegExp(
      'meeting',
      caseSensitive: false,
    ).hasMatch('${type.code} ${type.name}')) {
      return type;
    }
  }
  return types.isEmpty ? null : types.first;
}

/// Tipo interno de las salas del local; se crea si el local aún no tiene ninguno.
Future<RoomType> ensureDefaultRoomType(
  MonitoringRepository repository,
  String token,
  String siteId,
) async {
  final types = await repository.roomTypes(token, siteId);
  return defaultRoomType(types) ??
      await repository.createRoomType(token, siteId, defaultRoomTypeData);
}
