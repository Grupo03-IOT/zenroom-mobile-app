import '../../../core/network/cloud_client.dart';
import '../domain/monitoring_repository.dart';
import '../domain/room.dart';

class CloudMonitoringRepository implements MonitoringRepository {
  CloudMonitoringRepository(this.client);
  final CloudClient client;
  @override
  Future<List<Room>> rooms(String token) async =>
      (await client.request('GET', '/api/v1/rooms', token: token) as List)
          .map((e) => Room.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
  @override
  Future<List<Site>> sites(String token) async =>
      (await client.request('GET', '/api/v1/sites', token: token) as List)
          .map((e) => Site.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
  @override
  Future<List<RoomType>> roomTypes(String token, String siteId) async =>
      (await client.request(
                'GET',
                '/api/v1/sites/$siteId/room-types',
                token: token,
              )
              as List)
          .map((e) => RoomType.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
  @override
  Future<Room> room(String token, String id) async => Room.fromJson(
    Map<String, dynamic>.from(
      await client.request('GET', '/api/v1/rooms/$id', token: token) as Map,
    ),
  );
  @override
  Future<List<Reading>> readings(
    String token,
    String roomId,
    DateTime from,
    DateTime to,
  ) async {
    final query = Uri(
      queryParameters: {
        'from': from.toUtc().toIso8601String(),
        'to': to.toUtc().toIso8601String(),
      },
    ).query;
    return (await client.request(
              'GET',
              '/api/v1/rooms/$roomId/readings?$query',
              token: token,
            )
            as List)
        .map((e) => Reading.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  @override
  Future<Reading?> latestSample(String token, String roomId) async {
    try {
      return Reading.fromJson(
        Map<String, dynamic>.from(
          await client.request(
            'GET',
            '/api/v1/rooms/$roomId/readings/latest',
            token: token,
          )
          as Map,
        ),
      );
    } on CloudException catch (error) {
      if (error.statusCode == 404) return null; // la sala aún no ha reportado
      rethrow;
    }
  }

  @override
  Future<Site> createSite(String token, Map<String, dynamic> site) async =>
      Site.fromJson(
        Map<String, dynamic>.from(
          await client.request(
                'POST',
                '/api/v1/sites',
                token: token,
                body: site,
              )
              as Map,
        ),
      );
  @override
  Future<RoomType> createRoomType(
    String token,
    String siteId,
    Map<String, dynamic> type,
  ) async => RoomType.fromJson(
    Map<String, dynamic>.from(
      await client.request(
            'POST',
            '/api/v1/sites/$siteId/room-types',
            token: token,
            body: type,
          )
          as Map,
    ),
  );
  @override
  Future<Room> createRoom(
    String token, {
    required String siteId,
    required String name,
    required String roomTypeId,
    int? capacity,
  }) async => Room.fromJson(
    Map<String, dynamic>.from(
      await client.request(
            'POST',
            '/api/v1/rooms',
            token: token,
            body: {
              'siteId': siteId,
              'displayName': name,
              'roomTypeId': roomTypeId,
              'capacity': ?capacity,
            },
          )
          as Map,
    ),
  );
  @override
  Future<Room> updateRoomCapacity(
    String token,
    String roomId,
    int capacity,
  ) async => Room.fromJson(
    Map<String, dynamic>.from(
      await client.request(
            'PATCH',
            '/api/v1/rooms/$roomId',
            token: token,
            body: {'capacity': capacity},
          )
          as Map,
    ),
  );
  @override
  Future<void> deleteRoom(String token, String roomId) =>
      client.request('DELETE', '/api/v1/rooms/$roomId', token: token);
  @override
  Future<List<String>> joinedSites(String token) async =>
      ((await client.request('GET', '/api/v1/sites/joined', token: token))
                  as List? ??
              const [])
          .map((id) => '$id')
          .toList();
  @override
  Future<void> joinSite(String token, String siteId) =>
      client.request('POST', '/api/v1/sites/$siteId/membership', token: token);
  @override
  Future<void> leaveSite(String token, String siteId) => client.request(
    'DELETE',
    '/api/v1/sites/$siteId/membership',
    token: token,
  );
}
