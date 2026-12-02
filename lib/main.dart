import 'package:flutter/material.dart';
import 'app/zenroom_app.dart';
import 'core/l10n/language_preference.dart';
import 'core/l10n/zenroom_i18n.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Pantalla amable en vez del fondo gris/rojo de Flutter si algo falla al dibujar.
  ErrorWidget.builder = (details) => _FriendlyError(details: details);
  // La app no sigue el idioma del sistema: inglés mientras no se elija otro.
  final language = await readSavedLanguage() ?? AppLanguage.english;
  runApp(ZenroomApp(language: language));
}

class _FriendlyError extends StatelessWidget {
  const _FriendlyError({required this.details});
  final FlutterErrorDetails details;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(color: Colors.white),
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Icon(Icons.sentiment_dissatisfied, size: 40, color: Colors.blueGrey),
          const SizedBox(height: 12),
          const Text(
            'Something went wrong. · Algo salió mal.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            details.exceptionAsString(),
            textAlign: TextAlign.center,
            maxLines: 6,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: Colors.blueGrey),
          ),
        ],
      ),
    ),
  );
}
