import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenroom/app/app_controller.dart';
import 'package:zenroom/app/screens/admin_features.dart';
import 'package:zenroom/app/screens/help_screen.dart';
import 'package:zenroom/app/screens/member_screens.dart';
import 'package:zenroom/core/l10n/zenroom_i18n.dart';
import 'package:zenroom/features/identity/domain/session.dart';
import 'package:zenroom/features/monitoring/domain/monitoring_repository.dart';
import 'package:zenroom/features/monitoring/domain/room.dart';

String _jwt(List<String> roles) {
  String part(Map<String, dynamic> json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  return '${part({'alg': 'none'})}.${part({'sub': 'a@b.test', 'email': 'a@b.test', 'roles': roles})}.x';
}

Widget _host(Widget child, {AppLanguage language = AppLanguage.english}) =>
    MaterialApp(
      builder: (context, home) => ZenroomI18n(language: language, child: home!),
      home: Scaffold(body: child),
    );

void main() {
  group('Session', () {
    test('PLATFORM_ADMIN is an administrator that sees every coworking', () {
      final session = Session.fromJwt(_jwt(['ADMIN', 'PLATFORM_ADMIN']), 60);
      expect(session.role, UserRole.admin);
      expect(session.platform, isTrue);
    });

    test('a coworking administrator is not a platform administrator', () {
      final session = Session.fromJwt(_jwt(['ADMIN']), 60);
      expect(session.role, UserRole.admin);
      expect(session.platform, isFalse);
      expect(session.withName('Sandra').name, 'Sandra');
    });
  });

  group('rooms', () {
    test('every room uses the internal "Meeting room" type', () {
      const types = [
        RoomType(id: '1', code: 'call-booth', name: 'Call booth'),
        RoomType(id: '2', code: 'meeting-room', name: 'Meeting room'),
      ];
      expect(defaultRoomType(types)?.id, '2');
      expect(defaultRoomType(const []), isNull);
    });

    test('people when occupied: empty is 1 and the range is 1 to 500', () {
      expect(parseCapacity(''), 1);
      expect(parseCapacity('12'), 12);
      expect(parseCapacity('0'), isNull);
      expect(parseCapacity('501'), isNull);
      expect(parseCapacity('2.5'), isNull);
    });

    test('an administrator creates, edits and deletes a room', () async {
      final controller = AppController();
      await controller.signIn('', '', demoRole: UserRole.admin);
      final siteId = controller.sites.first.id;

      final room = await controller.createRoom(
        siteId: siteId,
        name: 'Phone booth',
        capacity: 2,
      );
      expect(controller.rooms.map((item) => item.id), contains(room.id));

      await controller.updateRoomCapacity(room.id, 4);
      expect(
        controller.rooms.firstWhere((item) => item.id == room.id).capacity,
        4,
      );

      await controller.deleteRoom(room.id);
      expect(controller.rooms.map((item) => item.id), isNot(contains(room.id)));
    });
  });

  group('membership', () {
    test('a member joins a coworking and can leave it', () async {
      final controller = AppController();
      await controller.signIn('', '');
      final siteId = controller.sites.first.id;

      expect(await controller.toggleMembership(siteId), isTrue);
      expect(controller.joinedSites, contains(siteId));
      expect(await controller.toggleMembership(siteId), isFalse);
      expect(controller.joinedSites, isNot(contains(siteId)));
    });

    testWidgets('the join button switches to "Joined · Leave"', (tester) async {
      final controller = AppController();
      await tester.runAsync(() => controller.signIn('', ''));
      final siteId = controller.sites.first.id;

      await tester.pumpWidget(
        _host(JoinCoworkingButton(controller: controller, siteId: siteId)),
      );
      expect(find.text('Join this coworking'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('join-coworking')));
      await tester.pumpAndSettle();
      expect(find.text('Joined · Leave'), findsOneWidget);
    });

    testWidgets('a room card shows the "Joined" badge', (tester) async {
      const room = Room(id: 'r', code: 'r', name: 'Room', floor: '');
      await tester.pumpWidget(_host(const RoomCard(room: room, joined: true)));
      expect(find.byKey(const ValueKey('joined-badge')), findsOneWidget);

      await tester.pumpWidget(_host(const RoomCard(room: room)));
      expect(find.byKey(const ValueKey('joined-badge')), findsNothing);
    });
  });

  group('help', () {
    test('administrators and members see their own questions', () {
      final admin = faqsFor(admin: true).map((faq) => faq.question);
      final member = faqsFor(admin: false).map((faq) => faq.question);
      expect(admin, contains('How do I add a room?'));
      expect(member, isNot(contains('How do I add a room?')));
      expect(member, contains('How do I report a problem in a room?'));
    });

    test('every question and answer has a Spanish translation', () {
      for (final faq in [...faqsFor(admin: true), ...faqsFor(admin: false)]) {
        expect(
          translate(AppLanguage.spanish, faq.question),
          isNot(faq.question),
        );
        expect(translate(AppLanguage.spanish, faq.answer), isNot(faq.answer));
      }
    });

    testWidgets('a question opens and closes its answer', (tester) async {
      final controller = AppController();
      await tester.runAsync(() => controller.signIn('', ''));
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, home) =>
              ZenroomI18n(language: AppLanguage.english, child: home!),
          home: HelpScreen(controller: controller),
        ),
      );
      final answer = faqsFor(admin: false).first.answer;
      expect(find.text(answer), findsNothing);

      await tester.tap(find.text(faqsFor(admin: false).first.question));
      await tester.pumpAndSettle();
      expect(find.text(answer), findsOneWidget);

      await tester.tap(find.text(faqsFor(admin: false).first.question));
      await tester.pumpAndSettle();
      expect(find.text(answer), findsNothing);
    });
  });
}
