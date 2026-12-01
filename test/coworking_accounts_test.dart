import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenroom/app/app_controller.dart';
import 'package:zenroom/app/screens/admin_features.dart';
import 'package:zenroom/app/screens/auth_screen.dart';
import 'package:zenroom/app/screens/help_screen.dart';
import 'package:zenroom/app/screens/member_screens.dart';
import 'package:zenroom/app/widgets/coworking_picker.dart';
import 'package:zenroom/app/widgets/zen_form_sheet.dart';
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

  group('site and room forms', () {
    test('the site code is suggested from its name', () {
      expect(siteCodeFrom('Sede Barranco'), 'sede-barranco');
      expect(siteCodeFrom('  Ñuñoa Café #2 '), 'nunoa-cafe-2');
    });

    testWidgets('the people stepper stays between 1 and 500', (tester) async {
      var people = 1;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => PeopleStepper(
              value: people,
              onChanged: (value) => setState(() => people = value),
            ),
          ),
        ),
      );
      expect(find.text('1 person'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('people-minus')));
      await tester.pump();
      expect(people, 1);

      await tester.tap(find.byKey(const ValueKey('people-plus')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('people-plus')));
      await tester.pump();
      expect(people, 3);
      expect(find.text('3 people'), findsOneWidget);
    });

    testWidgets('a confirmation returns true only when confirmed', (
      tester,
    ) async {
      bool? result;
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) => TextButton(
              onPressed: () async => result = await showZenConfirm(
                context,
                title: 'Delete Room A?',
                message: 'Message',
                confirmLabel: 'Delete room',
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(result, isFalse);

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirm-action')));
      await tester.pumpAndSettle();
      expect(result, isTrue);
    });
  });

  group('sign-in fields', () {
    test('the email is checked before calling the API', () {
      expect(emailProblem(''), 'Enter your email.');
      expect(emailProblem('paulu@gmail'), startsWith('Enter a valid email'));
      expect(
        emailProblem('paulu gmail.com'),
        startsWith('Enter a valid email'),
      );
      expect(emailProblem(' paulu@gmail.com '), isNull);
    });

    test('the field errors have a Spanish translation', () {
      for (final key in [
        'Enter your email.',
        'Enter a valid email, for example name@mail.com.',
        'Enter your password.',
        'Enter your first name.',
        'Enter your last name.',
        'An account with this email already exists.',
      ]) {
        expect(translate(AppLanguage.spanish, key), isNot(key));
      }
    });
  });

  group('coworking picker', () {
    const site = Site(
      id: 's',
      code: 'zen-miraflores',
      name: 'ZenRoom Miraflores',
      address: 'Av. Larco 123, Lima',
    );

    test('searches by name, address or code, ignoring case and accents', () {
      expect(siteMatches(site, ''), isTrue);
      expect(siteMatches(site, 'miraflores'), isTrue);
      expect(siteMatches(site, 'LARCO lima'), isTrue);
      expect(siteMatches(site, 'zen-mira'), isTrue);
      expect(siteMatches(site, 'Mirafloreś'), isFalse);
      expect(siteMatches(site, 'barranco'), isFalse);
      expect(
        siteMatches(
          const Site(id: 'x', code: 'c', name: 'Café Ñuñoa'),
          'cafe nunoa',
        ),
        isTrue,
      );
    });

    test('a member starts on a coworking they joined', () async {
      final controller = AppController();
      await controller.signIn('', '');
      final second = controller.sites[1];
      await controller.toggleMembership(second.id);

      controller.selectedSite = null;
      await controller.refresh();
      expect(controller.selectedSite?.id, second.id);
    });

    testWidgets('the picker lists joined coworkings first and filters', (
      tester,
    ) async {
      final controller = AppController();
      await tester.runAsync(() async {
        await controller.signIn('', '');
        await controller.toggleMembership(controller.sites[1].id);
      });
      await tester.pumpWidget(
        _host(CoworkingPickerSheet(controller: controller)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Your coworkings'), findsOneWidget);
      expect(find.text('All coworkings'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('coworking-search')),
        'zzz',
      );
      await tester.pumpAndSettle();
      expect(find.text('No coworking matches your search.'), findsOneWidget);
    });
  });
}
