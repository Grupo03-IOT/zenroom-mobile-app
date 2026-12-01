import 'dart:convert';

enum UserRole { admin, member }

class Session {
  const Session({
    required this.token,
    required this.email,
    required this.name,
    required this.role,
    required this.expiresAt,
    this.platform = false,
  });
  final String token;
  final String email;
  final String name;
  final UserRole role;
  final DateTime expiresAt;

  /// Administra la plataforma y ve todos los coworkings (rol PLATFORM_ADMIN).
  final bool platform;

  Session withName(String value) => Session(
    token: token,
    email: email,
    name: value,
    role: role,
    expiresAt: expiresAt,
    platform: platform,
  );

  bool get isExpired => !DateTime.now().isBefore(expiresAt);

  factory Session.fromJwt(String token, int expiresIn) {
    final parts = token.split('.');
    if (parts.length < 2) throw const FormatException('Token inválido.');
    final payload =
        jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))))
            as Map<String, dynamic>;
    final roles =
        (payload['roles'] as List?)?.map((e) => e.toString()).toList() ?? [];
    final email = '${payload['email'] ?? payload['sub'] ?? ''}';
    return Session(
      token: token,
      email: email,
      name: '${payload['name'] ?? email}',
      role: roles.contains('ADMIN') || roles.contains('PLATFORM_ADMIN')
          ? UserRole.admin
          : UserRole.member,
      platform: roles.contains('PLATFORM_ADMIN'),
      expiresAt: DateTime.now().add(Duration(seconds: expiresIn)),
    );
  }
}
