import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rainlight_application/controllers/app_controller.dart';
import 'package:rainlight_application/models/domain.dart';
import 'package:rainlight_application/modules/pavilion/controllers/pavilion_controller.dart';
import 'package:rainlight_application/modules/pavilion/models/pavilion_delivery.dart';
import 'package:rainlight_application/modules/pavilion/views/pavilion_delivery.dart';
import 'package:rainlight_application/modules/splash/controllers/splash_controller.dart';
import 'package:rainlight_application/modules/splash/models/splash_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Get.testMode = true;
  });
  tearDown(Get.reset);
  test(
    'First install, skip and returning sessions use distinct startup paths',
    () async {
      final prefs = await SharedPreferences.getInstance();
      SplashController start(bool signedIn) => SplashController(
        prefs,
        restoreSession: () async => signedIn,
        showWelcome: true,
        minimumDuration: Duration.zero,
      );
      final first = start(false);
      await first.start();
      expect(first.phase.value, SplashPhase.welcome);
      await first.next();
      await first.next();
      expect(first.index.value, 2);
      await first.finish();
      expect(first.phase.value, SplashPhase.ready);
      final returning = start(false);
      await returning.start();
      expect(returning.phase.value, SplashPhase.ready);
      await prefs.remove(SplashController.seenKey);
      final signedIn = start(true);
      await signedIn.start();
      expect(signedIn.phase.value, SplashPhase.ready);
    },
  );
  test(
    'Approvals are revision-specific, role-gated and survive reopening',
    () async {
      final prefs = await SharedPreferences.getInstance(),
          c = PavilionController(prefs);
      Future<void> act(String from, String to, Role role) async => expect(
        await c.advance(from, to, role),
        isTrue,
        reason: '$from → $to',
      );
      const designer = Role.designer3d,
          lead = Role.teamLeader,
          branding = Role.graphicDesigner,
          client = Role.client;
      expect(await c.advance('clientCad11', 'done11', client), isFalse);
      await act('pdfPick1', 'pdfReady1', designer);
      await act('pdfReady1', 'teamWait1', designer);
      expect(await c.advance('teamReview1', 'brandWait1', designer), isFalse);
      await act('teamReview1', 'teamChanges', lead);
      await act('pdfPick2', 'pdfReady2', designer);
      await act('pdfReady2', 'teamWait2', designer);
      await act('teamReview2', 'brandWait2', lead);
      await act('brandReview2', 'pdfWait2', branding);
      await act('clientPdf2', 'pdfOK2', client);
      expect(c.current.value.percent, 80);
      await act('cadPick21', 'cadFile21', designer);
      await act('cadFile21', 'cadWait21', designer);
      await act('clientCad21', 'cadChanges21', client);
      await act('cadPick22', 'cadFile22', designer);
      await act('cadFile22', 'cadWait22', designer);
      expect(await c.advance('clientCad21', 'done21', client), isFalse);
      await act('clientCad22', 'done22', client);
      expect(PavilionController(prefs).current.value.percent, 100);
    },
  );
  testWidgets(
    'Phone walkthrough opens its references and completes both approvals',
    (t) async {
      final prefs = await SharedPreferences.getInstance();
      Get.put(PreferencesController(prefs));
      t.view.physicalSize = const Size(360, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.runAsync(() => PavilionBook.bundled);
      await t.pumpWidget(const GetMaterialApp(home: PavilionDelivery()));
      await t.pumpAndSettle();
      Future<void> tap(String text) async {
        final f = find.text(text);
        if (f.evaluate().isEmpty) {
          await t.scrollUntilVisible(
            f,
            190,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await t.ensureVisible(f.last);
        await t.pumpAndSettle();
        await t.tap(f.last);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: text);
      }

      for (final label in [
        'Project website',
        'Back to task',
        'Attach PDF presentation',
        'AF018_M04_P01.pdf',
        'Send to team reviewer',
        'Open team member review',
        'Approve & hand off to branding',
        'Open branding designer review',
        'Confirm branding & send to client',
        'Open client review inbox',
        'Review presentation',
        'Approve PDF presentation',
        'Open Rayan’s CAD handoff',
        'Choose CAD file',
        'AF018_M04_P01_C01.dwg',
        'CAD preparation tips',
        'Back to drawing',
        'Send CAD for client approval',
        'Open client review inbox',
        'Review CAD drawing',
        'Approve CAD drawing',
      ]) {
        await tap(label);
      }
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('3D handoff complete'), findsOneWidget);
    },
  );
}
