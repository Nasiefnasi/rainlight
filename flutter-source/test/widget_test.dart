import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rainlight_application/main.dart';
import 'package:rainlight_application/controllers/app_controller.dart';
import 'package:rainlight_application/data/seed.dart';
import 'package:rainlight_application/data/workspace.dart';
import 'package:rainlight_application/models/domain.dart';
import 'package:rainlight_application/views/records.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Get.testMode = true;
  });
  tearDown(() => Get.reset());
  test('Artwork decisions, attendance, and finance respect role access', () {
    final rows = demoRecords(),
        art = rows.firstWhere((e) => e.kind == Kind.artwork);
    expect(
      actionsFor(art, demoTeam[Role.client.index]),
      containsAll(['approved', 'revisionRequested']),
    );
    expect(actionsFor(art, demoTeam[Role.employee.index]), isEmpty);
    expect(
      rows
          .firstWhere((e) => e.kind == Kind.expense)
          .visible(demoTeam[Role.employee.index]),
      false,
    );
  });
  test(
    'Local edits survive a new repository and stale approvals fail',
    () async {
      final prefs = await SharedPreferences.getInstance(),
          workspace = DemoWorkspace(prefs),
          m = demoTeam[Role.client.index];
      final e = workspace.rows.firstWhere((r) => r.kind == Kind.artwork);
      await workspace.advance(m, e, 'approved', '');
      expect(
        () => workspace.advance(m, e, 'revisionRequested', 'change'),
        throwsStateError,
      );
      expect(
        DemoWorkspace(prefs).rows.firstWhere((r) => r.id == e.id).status,
        'approved',
      );
    },
  );
  test(
    'Leave keeps one decision for the applicant and all approvers',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final workspace = DemoWorkspace(prefs);
      final applicant = demoTeam[Role.designer3d.index];
      final otherStaff = demoTeam[Role.sales.index];
      final approvers = [
        Role.superAdmin,
        Role.admin,
        Role.manager,
      ].map((role) => demoTeam[role.index]).toList();
      for (final status in ['approved', 'rejected']) {
        final now = DateTime(2026, 12, 11);
        final request = Entry(
          id: status,
          title: 'Leave application',
          kind: Kind.leave,
          owner: applicant.uid,
          projectId: '',
          status: 'pending',
          readers: [applicant.uid],
          assignees: const [],
          fields: const {},
          created: now,
          updated: now,
        );
        expect(applicant.role.creates(Kind.leave), isTrue);
        expect(request.visible(otherStaff), isFalse);
        expect(actionsFor(request, applicant), isEmpty);
        await workspace.create(applicant, request);
        for (final approver in approvers) {
          expect(approver.role.creates(Kind.leave), isFalse);
          expect(actionsFor(request, approver), ['approved', 'rejected']);
          expect(
            (await workspace.watch(approver).first)
                .singleWhere((e) => e.id == request.id)
                .status,
            'pending',
          );
        }
        await workspace.advance(approvers.last, request, status, 'Decision');
        await expectLater(
          workspace.advance(approvers.first, request, 'approved', ''),
          throwsStateError,
        );
        for (final viewer in [applicant, ...approvers]) {
          final current = (await workspace.watch(viewer).first).singleWhere(
            (e) => e.id == request.id,
          );
          expect(current.status, status);
          expect(
            actionsFor(current, viewer),
            status == 'rejected' && viewer.role == Role.admin
                ? ['approved']
                : isEmpty,
          );
        }
        if (status == 'rejected') {
          final admin = approvers[1];
          final rejected = (await workspace.watch(admin).first).singleWhere(
            (entry) => entry.id == request.id,
          );
          await workspace.advance(admin, rejected, 'approved', '');
          final approved = (await workspace.watch(admin).first).singleWhere(
            (entry) => entry.id == request.id,
          );
          expect(approved.status, 'approved');
          expect(
            (approved.fields['history'] as List).first['reason'],
            'Decision',
          );
        }
      }
    },
  );
  test('Production files require artwork approval', () async {
    final workspace = DemoWorkspace(await SharedPreferences.getInstance());
    final designer = demoTeam[Role.graphicDesigner.index];
    final client = demoTeam[Role.client.index];
    final artwork = workspace.rows.firstWhere(
      (entry) => entry.kind == Kind.artwork,
    );
    final file = Entry(
      id: 'production-file-test',
      kind: Kind.file,
      title: 'Production file',
      owner: designer.uid,
      projectId: artwork.projectId,
      status: 'published',
      readers: [designer.uid],
      assignees: const [],
      fields: {'sourceArtworkId': artwork.id},
      created: artwork.created,
      updated: artwork.updated,
    );
    final lead = demoTeam[Role.teamLeader.index];
    final printJob = Entry.from('linked-print-job', {
      ...file.json,
      'kind': 'printJob',
      'status': 'queued',
      'owner': lead.uid,
      'readers': [lead.uid],
    });
    await expectLater(workspace.create(lead, printJob), throwsStateError);
    await expectLater(workspace.create(designer, file), throwsStateError);
    await workspace.advance(client, artwork, 'approved', '');
    await workspace.create(designer, file);
    await workspace.create(lead, printJob);
    expect(
      workspace.rows
          .singleWhere((entry) => entry.id == printJob.id)
          .fields['sourceArtworkId'],
      artwork.id,
    );
    expect(workspace.rows.any((entry) => entry.id == file.id), isTrue);
  });

  testWidgets('Rainlight navigation fits compact phones and wide windows', (
    t,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    Get.put(PreferencesController(prefs));
    final a = Get.put(AppController(prefs, false));
    await a.explore(Role.superAdmin);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    for (final width in [300.0, 390.0, 1024.0]) {
      t.view.physicalSize = Size(width, 780);
      await t.pumpWidget(const RainlightApp());
      await t.pumpAndSettle();
      for (final label in ['Home', 'Analytics', 'Departments', 'More']) {
        expect(find.byTooltip(label), findsOneWidget);
      }
      await t.tap(find.byTooltip('Analytics'));
      await t.pumpAndSettle();
      expect(find.text('Performance').hitTestable(), findsOneWidget);
      await t.tap(find.byTooltip('Home'));
      await t.pumpAndSettle();
    }
  });

  testWidgets(
    'Super Admin directory filters contacts and opens contact details',
    (t) async {
      final prefs = await SharedPreferences.getInstance();
      Get.put(PreferencesController(prefs));
      final a = Get.put(AppController(prefs, false));
      await a.explore(Role.superAdmin);
      await t.pumpWidget(const RainlightApp());
      await t.pumpAndSettle();

      await t.tap(find.text('Contacts'));
      await t.pumpAndSettle();
      expect(find.text('Department contacts'), findsOneWidget);
      expect(find.text('10 contacts'), findsOneWidget);
      await t.tap(find.text('All departments'));
      await t.pumpAndSettle();
      await t.tap(find.text('Design'));
      await t.pumpAndSettle();
      expect(find.text('3 contacts'), findsOneWidget);
      expect(find.text('Raya Saleh'), findsOneWidget);
      expect(find.text('Rayan'), findsOneWidget);
      expect(find.text('Lina Mansour'), findsOneWidget);
      expect(find.text('Sara Malik'), findsNothing);

      await t.tap(find.text('Contact').first);
      await t.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Phone contact'), findsOneWidget);
      expect(find.text('Raya Saleh'), findsOneWidget);
      expect(find.text('No work number saved'), findsOneWidget);
      expect(find.text('Open phone'), findsNothing);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('3 contacts'), findsOneWidget);
    },
  );

  testWidgets(
    'A new upcoming project is visible on Home and opens its own tab',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      Get.put(PreferencesController(prefs));
      final controller = Get.put(AppController(prefs, false));
      await controller.explore(Role.superAdmin);
      await tester.pumpWidget(const RainlightApp());
      await tester.pumpAndSettle();
      final template = demoRecords().firstWhere(
        (entry) => entry.kind == Kind.project,
      );
      final now = DateTime.now();
      Entry project(
        String id,
        String name,
        String state,
        DateTime created,
        DateTime starts,
      ) => Entry.from(id, {
        ...template.json,
        'title': name,
        'status': state,
        'created': created.toIso8601String(),
        'updated': created.toIso8601String(),
        'fields': {'start': starts.toIso8601String()},
      });
      controller.records.assignAll([
        project(
          'open',
          'Already underway',
          'active',
          now.subtract(const Duration(days: 1)),
          now,
        ),
        project(
          'soon',
          'Newest scheduled event',
          'planning',
          now,
          now.add(const Duration(days: 7)),
        ),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('1 active · 1 upcoming').hitTestable(), findsOneWidget);
      expect(
        find.byKey(const ValueKey('project-card-layer-1')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('project-card-layer-2')), findsNothing);
      expect(find.text('Week ending'), findsOneWidget);
      final initial = controller.records.toList();
      controller.records.addAll([
        for (var i = 0; i < 4; i++)
          project(
            'extra-$i',
            'Extra $i',
            'active',
            now.subtract(Duration(days: 2 + i)),
            now,
          ),
      ]);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('project-card-layer-4')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('project-card-layer-5')), findsNothing);
      expect(
        find.byKey(const ValueKey('project-card-stack-overflow')),
        findsOneWidget,
      );
      controller.records.assignAll(initial);
      await tester.pumpAndSettle();
      expect(find.text('Newest scheduled event').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Company overview'));
      await tester.pumpAndSettle();
      expect(find.text('1 upcoming project'), findsOneWidget);
      expect(find.text('Newest scheduled event'), findsOneWidget);
      expect(find.text('Already underway'), findsNothing);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Active'));
      await tester.pumpAndSettle();
      expect(find.text('1 active project'), findsOneWidget);
      expect(find.text('Already underway'), findsOneWidget);
      final task = demoRecords().firstWhere((entry) => entry.kind == Kind.task);
      controller.records.add(
        Entry.from('work-started', {
          ...task.json,
          'projectId': 'soon',
          'status': 'active',
        }),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 active projects'), findsOneWidget);
      expect(find.text('Newest scheduled event'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Upcoming'));
      await tester.pumpAndSettle();
      expect(find.text('0 upcoming projects'), findsOneWidget);
      expect(find.text('Newest scheduled event'), findsNothing);
    },
  );

  testWidgets('Print production shows sample artwork and retains job details', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 860);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final prefs = await SharedPreferences.getInstance();
    Get.put(PreferencesController(prefs));
    final controller = Get.put(AppController(prefs, false));
    await controller.explore(Role.superAdmin);
    await tester.pumpWidget(const RainlightApp());
    await tester.pumpAndSettle();
    openList(Kind.printJob);
    await tester.pumpAndSettle();
    expect(find.text('Printing jobs'), findsOneWidget);
    await tester.tap(find.text('Welcome panels'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome panels'), findsOneWidget);
    expect(find.text('Sample design preview'), findsOneWidget);
    expect(find.text('Dimensions'), findsOneWidget);
    expect(find.text('Vinyl'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'In progress'), findsOneWidget);
  });

  test('Design photo upload is available only to the designated roles', () {
    expect(Role.values.where((role) => role.canUploadDesignPhoto).toSet(), {
      Role.graphicDesigner,
      Role.designer3d,
      Role.teamLeader,
    });
  });

  test('Only Admin can update print dimensions and quality checks', () async {
    final prefs = await SharedPreferences.getInstance();
    final workspace = DemoWorkspace(prefs);
    final admin = demoTeam[Role.admin.index];
    final job = workspace.rows.singleWhere((entry) => entry.id == 'signs');
    await expectLater(
      workspace.updatePrintJob(demoTeam[Role.superAdmin.index], job, {
        'width': 300,
        'height': 150,
      }),
      throwsStateError,
    );
    await workspace.updatePrintJob(admin, job, {'width': 300, 'height': 150});
    await expectLater(
      workspace.updatePrintJob(admin, job, {'dispatchConfirmed': true}),
      throwsStateError,
    );
    final updated = workspace.rows.singleWhere((entry) => entry.id == job.id);
    await workspace.updatePrintJob(admin, updated, {
      'colourProofVerified': true,
    });
    final saved = DemoWorkspace(
      prefs,
    ).rows.singleWhere((entry) => entry.id == job.id);
    expect(saved.fields, containsPair('width', 300));
    expect(saved.fields, containsPair('height', 150));
    expect(saved.fields, containsPair('colourProofVerified', true));
    expect(saved.status, job.status);
  });

  testWidgets(
    'Save client refreshes the project dropdown and retains the form',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 860);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final prefs = await SharedPreferences.getInstance();
      Get.put(PreferencesController(prefs));
      final controller = Get.put(AppController(prefs, false));
      await controller.explore(Role.superAdmin);
      await tester.pumpWidget(const RainlightApp());
      await tester.pumpAndSettle();
      Get.to(() => const EntryForm(Kind.project));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).first,
        'Preserve this project',
      );
      await tester.tap(find.widgetWithText(TextButton, 'Add client'));
      await tester.pumpAndSettle();
      final nameField = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Client name',
      );
      await tester.enterText(nameField, 'Nora Test Contact');
      await tester.ensureVisible(find.text('Save client'));
      await tester.tap(find.widgetWithText(FilledButton, 'Save client'));
      await tester.pumpAndSettle();

      final contact = controller.of(Kind.clientContact).single;
      expect(contact.title, 'Nora Test Contact');
      expect(contact.assignees, isEmpty);
      expect(find.text('Preserve this project'), findsOneWidget);
      await tester.tap(find.text('Select client').hitTestable());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nora Test Contact').hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Nora Test Contact').hitTestable(), findsOneWidget);

      final graphic = find.widgetWithText(CheckboxListTile, 'Graphic Design');
      final model = find.widgetWithText(CheckboxListTile, '3D Design');
      await tester.scrollUntilVisible(
        graphic,
        320,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(tester.element(graphic), alignment: .5);
      await tester.pumpAndSettle();
      await tester.tap(graphic);
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxListTile>(graphic).value, isTrue);
      await Scrollable.ensureVisible(tester.element(model), alignment: .5);
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxListTile>(model).value, isFalse);
      await tester.tap(model);
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxListTile>(graphic).value, isTrue);
      expect(tester.widget<CheckboxListTile>(model).value, isTrue);
      expect(find.text('Lina Mansour'), findsNothing);
      expect(find.text('Rayan'), findsNothing);
    },
  );

  for (final role in [Role.superAdmin, Role.teamLeader]) {
    testWidgets('Stages opens the shared timeline with ${role.name} access', (
      tester,
    ) async {
      final prefs = await SharedPreferences.getInstance();
      Get.put(PreferencesController(prefs));
      final controller = Get.put(AppController(prefs, false));
      await controller.explore(role);
      await tester.pumpWidget(const RainlightApp());
      await tester.pumpAndSettle();
      final project = demoRecords().firstWhere(
        (record) => record.kind == Kind.project,
      );
      controller.records.assignAll([project]);
      await tester.pumpAndSettle();
      if (role == Role.superAdmin) {
        await tester.tap(find.text('Stages').hitTestable());
      } else {
        openStagesTimeline();
      }
      await tester.pumpAndSettle();
      expect(find.text('Project timeline'), findsOneWidget);
      expect(find.text('Choose project'), findsOneWidget);
      expect(find.text('Delivery milestones'), findsOneWidget);
      expect(find.text('2D Branding'), findsOneWidget);
      expect(
        find.byTooltip('Create new'),
        role == Role.superAdmin ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('Mark as done'),
        role == Role.superAdmin ? findsOneWidget : findsNothing,
      );
    });
  }

  for (final role in Role.values) {
    testWidgets(
      'Dashboard, workspace and Arabic language switch: ${role.name}',
      (t) async {
        final prefs = await SharedPreferences.getInstance();
        Get.put(PreferencesController(prefs));
        final a = Get.put(AppController(prefs, false));
        await a.explore(role);
        await t.pumpWidget(const RainlightApp());
        await t.pumpAndSettle();
        if (role == Role.superAdmin) {
          expect(find.text('Company overview').hitTestable(), findsOneWidget);
          await t.tap(find.byTooltip('Departments'));
          await t.pumpAndSettle();
          expect(find.text('Design studio').hitTestable(), findsOneWidget);
          await t.tap(find.byTooltip('Home'));
          await t.pumpAndSettle();
          await t.tap(find.byTooltip('Profile'));
        } else if (role == Role.client) {
          expect(find.text('Your events'), findsOneWidget);
          await t.tap(find.byTooltip('Projects'));
          await t.pumpAndSettle();
          expect(find.text('Branding items'), findsOneWidget);
          await t.tap(find.byTooltip('Profile'));
        } else {
          if (role == Role.admin) {
            expect(find.text('Operations overview'), findsOneWidget);
            expect(find.text('DESIGN THROUGHPUT'), findsOneWidget);
            expect(find.byTooltip('Leave approvals'), findsNothing);
            await t.scrollUntilVisible(find.text('Leave approvals'), 240);
            await t.tap(find.text('Leave approvals'));
            await t.pumpAndSettle();
            expect(
              find.text('No leave requests awaiting approval.'),
              findsOneWidget,
            );
            await t.tap(find.text('Approved'));
            await t.pumpAndSettle();
            expect(find.text('No approved requests yet.'), findsOneWidget);
            await t.tap(find.text('Rejected'));
            await t.pumpAndSettle();
            expect(find.text('No rejected requests yet.'), findsOneWidget);
            await t.tap(find.text('Pending'));
            await t.pumpAndSettle();
            expect(
              find.text('No leave requests awaiting approval.'),
              findsOneWidget,
            );
            await t.pageBack();
            await t.pumpAndSettle();
            await t.tap(find.byTooltip('Projects'));
            await t.pumpAndSettle();
            expect(find.text('Projects').hitTestable(), findsWidgets);
            await t.pageBack();
            await t.pumpAndSettle();
            await t.tap(find.byTooltip('Profile'));
          } else {
            expect(find.textContaining('Welcome,'), findsOneWidget);
            await t.tap(find.byIcon(Icons.grid_view).last);
            await t.pumpAndSettle();
            expect(find.text('Event operations'), findsOneWidget);
            await t.tap(find.byIcon(Icons.person_outline).last);
          }
        }
        await t.pumpAndSettle();
        await t.tap(find.text('Language and theme'));
        await t.pumpAndSettle();
        await t.tap(find.text('العربية').first);
        await t.pumpAndSettle();
        expect(find.text('اللغة والمظهر'), findsOneWidget);
        expect(
          Directionality.of(t.element(find.text('اللغة والمظهر'))),
          TextDirection.rtl,
        );
      },
    );
  }
}
