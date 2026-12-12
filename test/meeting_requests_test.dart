import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rainlight_application/controllers/app_controller.dart';
import 'package:rainlight_application/data/seed.dart';
import 'package:rainlight_application/data/workspace.dart';
import 'package:rainlight_application/main.dart';
import 'package:rainlight_application/models/domain.dart';
import 'package:rainlight_application/modules/meetings/controllers/meeting_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Get.testMode = true;
  });
  tearDown(() => Get.reset());

  test(
    'Authorized staff can propose a time, and only its client can confirm it',
    () async {
      final prefs = await SharedPreferences.getInstance();
      Get.put(PreferencesController(prefs));
      final app = Get.put(AppController(prefs, false));
      await app.explore(Role.client);
      final client = demoTeam[Role.client.index];
      final manager = demoTeam[Role.manager.index];
      final hr = demoTeam[Role.hr.index];
      final employee = demoTeam[Role.employee.index];
      final lead = demoTeam[Role.teamLeader.index];
      final date = DateTime.now().add(const Duration(days: 3));
      final alternative = date.add(const Duration(hours: 2));
      final project = app
          .of(Kind.project)
          .firstWhere((row) => row.id == 'forum');
      await const MeetingController().request(
        project,
        'Presentation review',
        date,
        'Please include production.',
      );
      final store = app.store!;
      final entry = (await store.watch(client).first).singleWhere(
        (row) => row.kind == Kind.meetingRequest,
      );
      expect(entry.status, 'pending');
      for (final reviewer in [manager, hr, lead]) {
        expect(
          (await store.watch(reviewer).first).any((row) => row.id == entry.id),
          isTrue,
        );
      }
      expect(
        (await store.watch(employee).first).any((row) => row.id == entry.id),
        isFalse,
      );
      await expectLater(
        store.respondToMeeting(employee, entry, 'approved', ''),
        throwsStateError,
      );
      await expectLater(
        store.respondToMeeting(client, entry, 'approved', ''),
        throwsStateError,
      );
      await expectLater(
        store.respondToMeeting(
          hr,
          entry,
          'changeProposed',
          '',
          proposedTime: alternative,
        ),
        throwsArgumentError,
      );
      await store.respondToMeeting(
        lead,
        entry,
        'changeProposed',
        'Studio busy.',
        proposedTime: alternative,
      );
      await expectLater(
        store.respondToMeeting(manager, entry, 'approved', ''),
        throwsStateError,
      );
      final proposed = (await store.watch(client).first).singleWhere(
        (row) => row.id == entry.id,
      );
      expect(proposed.fields['reviewNote'], 'Studio busy.');
      expect(proposed.status, 'changeProposed');
      await store.respondToMeeting(client, proposed, 'approved', '');
      final confirmed = (await DemoWorkspace(
        prefs,
      ).watch(hr).first).singleWhere((row) => row.id == entry.id);
      expect(confirmed.status, 'approved');
      expect(
        confirmed.fields['confirmedAt'],
        alternative.millisecondsSinceEpoch,
      );
      expect(confirmed.fields['reviewNote'], 'Studio busy.');
    },
  );

  testWidgets('Client Meetings opens the request form from its plus button', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    Get.put(PreferencesController(prefs));
    final app = Get.put(AppController(prefs, false));
    await app.explore(Role.client);
    await tester.pumpWidget(const RainlightApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Meetings'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New meeting'));
    await tester.pumpAndSettle();
    expect(find.text('Meeting subject'), findsOneWidget);
    expect(find.text('Choose date and time'), findsOneWidget);
    expect(find.text('Send meeting request'), findsOneWidget);
  });
}
