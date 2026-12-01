import 'session.dart';

abstract interface class IdentityRepository {
  Future<Session> signIn(String email, String password);

  /// Registro público. Con [admin] la cuenta administra un coworking
  /// (`/auth/sign-up/admin`); el rol lo fija el endpoint, no el cuerpo.
  Future<void> signUp(
    String name,
    String email,
    String password, {
    bool admin = false,
  });

  /// Crea la clave de un nodo Edge atada al local [siteCode].
  Future<String> createEdgeCredential(
    String token,
    String code,
    String siteCode,
  );

  /// Cambia el nombre de la cuenta que inició sesión y devuelve el nombre guardado.
  Future<String> updateDisplayName(String token, String displayName);
  Future<void> changePassword(
    String token,
    String currentPassword,
    String newPassword,
  );
}
