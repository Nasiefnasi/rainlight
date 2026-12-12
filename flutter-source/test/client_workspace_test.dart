import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rainlight_application/controllers/app_controller.dart';
import 'package:rainlight_application/data/seed.dart';
import 'package:rainlight_application/data/workspace.dart';
import 'package:rainlight_application/main.dart';
import 'package:rainlight_application/models/domain.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Get.testMode = true;
  });
  tearDown(() => Get.reset());

  test('Whole-event approval and feedback survive a restart', () async {
    final prefs = await SharedPreferences.getInstance();
    final local = DemoWorkspace(prefs);
    final client = demoTeam[Role.client.index];
    final project = local.rows.singleWhere((e) => e.id == 'forum');
    final artwork = local.rows
        .where(
          (e) =>
              e.kind == Kind.artwork &&
              e.projectId == project.id &&
              e.visible(client),
        )
        .toList();

    await expectLater(
      local.submitClientFeedback(client, project, 5, ''),
      throwsStateError,
    );
    await expectLater(
      local.approveClientEvent(client, project, []),
      throwsStateError,
    );
    await local.approveClientEvent(client, project, artwork);
    await local.approveClientEvent(client, project, artwork);
    expect(
      local.rows.firstWhere((e) => e.id == artwork.first.id).status,
      'approved',
    );
    await expectLater(
      local.submitClientFeedback(client, project, 0, ''),
      throwsArgumentError,
    );
    await local.submitClientFeedback(client, project, 4, '');
    await local.submitClientFeedback(client, project, 5, 'Duplicate attempt');
    final saved = (await DemoWorkspace(
      prefs,
    ).clientReviews(client).first)[project.id]!;
    expect(saved.rating, 4);
    expect(saved.comment, isEmpty);
  });

  testWidgets(
    'Client can navigate, approve an event and send stars with no comment',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      Get.put(PreferencesController(prefs));
      final workspace = Get.put(AppController(prefs, false));
      await workspace.explore(Role.client);
      await tester.pumpWidget(const RainlightApp());
      await tester.pumpAndSettle();

      expect(find.text('Your events'), findsOneWidget);
      expect(find.text('Future Forum'), findsOneWidget);
      expect(find.byTooltip('Meetings'), findsOneWidget);
      await tester.tap(find.byTooltip('Meetings'));
      await tester.pumpAndSettle();
      expect(find.text('Client design walkthrough'), findsOneWidget);

      await tester.tap(find.byTooltip('Files'));
      await tester.pumpAndSettle();
      expect(find.text('Latest file'), findsOneWidget);

      await tester.tap(find.byTooltip('Projects'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Your project'));
      await tester.pumpAndSettle();
      expect(find.text('Choose project'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      await tester.tap(find.text('Harbour House Launch'));
      await tester.pumpAndSettle();
      expect(find.text('Choose project'), findsNothing);
      expect(find.text('Harbour House Launch'), findsOneWidget);

      await tester.tap(find.text('Your project'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Future Forum').last);
      await tester.pumpAndSettle();
      final approve = find.text('Approve entire event');
      await tester.scrollUntilVisible(approve.hitTestable(), 130);
      await tester.tap(approve);
      await tester.pumpAndSettle();
      final confirm = find.text('Confirm full event approval');
      await tester.scrollUntilVisible(confirm.hitTestable(), 130);
      await tester.tap(confirm);
      await tester.pumpAndSettle();

      final submit = find.widgetWithText(FilledButton, 'Submit feedback');
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.ensureVisible(find.byTooltip('4 stars'));
      await tester.tap(find.byTooltip('4 stars'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('Feedback submitted'), findsOneWidget);
    },
  );
}
