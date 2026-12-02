import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenroom/app/app_controller.dart';
import 'package:zenroom/app/screens/admin_screens.dart';
import 'package:zenroom/core/l10n/zenroom_i18n.dart';
import 'package:zenroom/features/identity/domain/session.dart';
import 'package:zenroom/features/monitoring/domain/room.dart';
import 'package:zenroom/features/monitoring/infrastructure/demo_monitoring_repository.dart';

/// Salas cuya última lectura es de hace una hora: el dispositivo no reporta.
class _StaleRooms extends DemoMonitoringRepository {
  @override
  Future<List<Room>> rooms(String token) async => [
    Room(
      id: 'stale-1',
      code: 'stale-1',
      name: 'Booth Offline',
      floor: 'Floor 1',
      siteId: 'site-1',
      latest: LatestReading(
        timestamp: DateTime.now().toUtc().subtract(const Duration(hours: 1)),
        noise: 70,
        temperature: 30,
      ),
    ),
  ];
}

Widget _host(AppController controller, Widget child) => MaterialApp(
  builder: (context, home) =>
      ZenroomI18n(language: AppLanguage.english, child: home!),
  home: Scaffold(
    body: AnimatedBuilder(animation: controller, builder: (_, _) => child),
  ),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a room without recent data still shows in the overview', (
    tester,
  ) async {
    final controller = AppController(monitoring: _StaleRooms());
    addTearDown(controller.dispose);
    await controller.signIn('admin@example.com', '', demoRole: UserRole.admin);
    final host = _host(controller, AdminOverviewScreen(controller: controller));
    await tester.pumpWidget(host);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Booth Offline'), findsOneWidget);
    expect(find.text('No recent data from this device'), findsOneWidget);
  });
}
