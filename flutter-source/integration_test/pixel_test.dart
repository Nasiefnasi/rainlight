import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rainlight_application/main.dart' as rainlight;
import 'package:rainlight_application/controllers/app_controller.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Pixel opens the full-screen Manager dashboard and switches language in profile settings',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      await rainlight.main();
      Future<void> until(Finder target) async {
        for (var i = 0; i < 120 && target.evaluate().isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(target, findsWidgets);
      }

      Finder action(String name) => find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == name,
      );
      Future<void> tap(Finder f) async {
        await until(f);
        await t.ensureVisible(f.first);
        await t.pumpAndSettle();
        await t.tap(f.first);
        await t.pumpAndSettle();
      }

      if (!const bool.fromEnvironment('DESIGN_ONLY')) {
        await until(find.text('Meet Rainlight'));
        await tap(find.text('Already registered? Sign in'));
        await tap(find.byKey(const ValueKey('role-manager')));
        await tap(find.byKey(const ValueKey('language-en')));
        await until(find.text('Sign in'));
        expect(
          find.text(
            emulate ? 'Send verification code' : 'Continue to verification',
          ),
          findsOneWidget,
        );
        return;
      }
      for (
        var i = 0;
        i < 100 &&
            find.text('Skip').evaluate().isEmpty &&
            find.text('Open design preview').evaluate().isEmpty;
        i++
      ) {
        await t.pump(const Duration(milliseconds: 100));
      }
      if (find.text('Skip').evaluate().isNotEmpty) await tap(find.text('Skip'));
      await tap(find.text('Open design preview'));
      await until(find.byKey(const ValueKey('false-6')));
      expect(find.byType(AppBar), findsNothing);
      await tap(action('Profile'));
      await tap(action('Settings'));
      await tap(action('Language and theme'));
      await tap(action('Arabic'));
      await until(find.byKey(const ValueKey('true-44')));
      expect(preferences.arabic.value, isTrue);
      expect(
        Directionality.of(t.element(action('الإنجليزية').first)),
        TextDirection.rtl,
      );
      await tap(action('الإنجليزية'));
      await until(find.byKey(const ValueKey('false-44')));
    },
  );
}
