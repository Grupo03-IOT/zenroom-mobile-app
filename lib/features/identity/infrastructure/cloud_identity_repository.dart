import '../../../core/network/cloud_client.dart';
import '../domain/identity_repository.dart';
import '../domain/session.dart';

class CloudIdentityRepository implements IdentityRepository {
  CloudIdentityRepository(this.client);
  final CloudClient client;

  @override
  Future<Session> signIn(String email, String password) async {
    final Map json;
    try {
      json =
          await client.request(
                'POST',
                '/api/v1/auth/login',
                body: {'email': email, 'password': password},
              )
              as Map;
    } on CloudException catch (error) {
      final message = loginErrorMessage(error);
      if (message == null) rethrow;
      throw CloudException(error.statusCode, message, code: error.code);
    }
    return Session.fromJwt(
      '${json['accessToken']}',
      (json['expiresIn'] as num?)?.toInt() ?? 3600,
    );
  }

  @override
  Future<void> signUp(
    String name,
    String email,
    String password, {
    bool admin = false,
  }) async {
    await client.request(
      'POST',
      admin ? '/api/v1/auth/sign-up/admin' : '/api/v1/users',
      body: {'displayName': name, 'email': email, 'password': password},
    );
  }

  @override
  Future<String> createEdgeCredential(
    String token,
    String code,
    String siteCode,
  ) async {
    final json =
        await client.request(
              'POST',
              '/api/v1/credentials',
              token: token,
              body: {
                'code': code,
                'scopes': [
                  'readings:write',
                  'thresholds:read',
                  'edges:heartbeat',
                  'alerts:write',
                ],
                'siteCode': siteCode,
              },
            )
            as Map;
    return '${json['apiKey'] ?? ''}';
  }

  @override
  Future<String> updateDisplayName(String token, String displayName) async {
    final json =
        await client.request(
              'PATCH',
              '/api/v1/users/me',
              token: token,
              body: {'displayName': displayName},
            )
            as Map?;
    return '${json?['displayName'] ?? displayName}';
  }

  @override
  Future<void> changePassword(
    String token,
    String currentPassword,
    String newPassword,
  ) => client.request(
    'POST',
    '/api/v1/users/me/password',
    token: token,
    body: {'currentPassword': currentPassword, 'newPassword': newPassword},
  );
}
