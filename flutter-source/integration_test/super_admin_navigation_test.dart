import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rainlight_application/controllers/app_controller.dart';
import 'package:rainlight_application/main.dart' as rainlight;
import 'package:rainlight_application/models/domain.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Offline Super Admin opens each Rainlight navigation tab', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await rainlight.main();
    Future<void> tap(Finder finder) async {
      for (
        var attempt = 0;
        attempt < 120 && finder.evaluate().isEmpty;
        attempt++
      ) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(finder, findsOneWidget);
      await t.ensureVisible(finder);
      await t.tap(finder);
      await t.pumpAndSettle();
    }

    await tap(find.text('Already registered? Sign in'));
    await tap(find.byKey(const ValueKey('role-superAdmin')));
    await tap(find.byKey(const ValueKey('language-en')));
    await tap(find.text('Use test account (abcd)'));
    await tap(find.text('Continue to verification'));
    final code = find.byKey(const ValueKey('otp'));
    await t.ensureVisible(code);
    await t.enterText(code, '0000');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(app.me.value?.role, Role.superAdmin);
    expect(find.text('Company overview').hitTestable(), findsOneWidget);
    await tap(find.byTooltip('Analytics'));
    await tap(find.text('Design mix'));
    expect(find.text('Design work by team').hitTestable(), findsOneWidget);
    await tap(find.text('Sales trend'));
    expect(find.text('Sales work updated').hitTestable(), findsOneWidget);
    await tap(find.byTooltip('Departments'));
    await tap(find.text('Design studio'));
    expect(find.widgetWithText(AppBar, 'Design studio'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(find.text('In review'));
    expect(find.widgetWithText(AppBar, 'In review'), findsOneWidget);
    expect(find.textContaining('Entrance artwork'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(find.byTooltip('More'));
    await tap(find.text('Team chat'));
    expect(find.widgetWithText(AppBar, 'Conversations'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(find.byTooltip('Home'));
    await tap(find.byTooltip('Profile'));
    expect(find.text('Language and theme'), findsOneWidget);
    await tap(find.text('Sign out'));
    expect(app.me.value, isNull);
  });
}
