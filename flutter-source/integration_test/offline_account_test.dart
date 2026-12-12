import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:get/get.dart';
import 'package:rainlight_application/modules/access/controllers/access_controller.dart';
import 'package:rainlight_application/controllers/app_controller.dart';
import 'package:rainlight_application/main.dart' as rainlight;
import 'package:rainlight_application/models/domain.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_access_test.dart' show FixturePicker;

Future<void> verifyCode(WidgetTester tester, Finder field) async {
  await tester.ensureVisible(field);
  await tester.enterText(field, '0000');
  final editor = tester.widget<EditableText>(
    find.descendant(of: field, matching: find.byType(EditableText)),
  );
  expect(editor.controller.text, '0000');
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Fresh offline app verifies the fixture and registers a local account',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final originalPicker = FilePicker.platform;
      FilePicker.platform = FixturePicker();
      addTearDown(() => FilePicker.platform = originalPicker);

      await rainlight.main();
      Finder byKey(String name) => find.byKey(ValueKey(name));
      Future<void> until(Finder finder) async {
        for (var i = 0; i < 160 && finder.evaluate().isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        if (finder.evaluate().isEmpty && Get.isRegistered<AccessController>()) {
          final access = Get.find<AccessController>();
          fail(
            'Missing $finder. Step ${access.step.value.name}, access error ${access.error.value}, active role ${app.me.value?.role.name}.',
          );
        }
        expect(finder, findsWidgets);
      }

      Future<void> tap(String label) async {
        final finder = find.text(label).last;
        await until(finder);
        await t.ensureVisible(finder);
        await t.tap(finder);
        await t.pumpAndSettle();
      }

      Future<void> enter(String key, String value) async {
        await until(byKey(key));
        await t.ensureVisible(byKey(key));
        await t.enterText(byKey(key), value);
        await t.pump();
      }

      await until(find.text('Meet Rainlight'));
      await tap('Already registered? Sign in');
      await tap('Manager');
      await tap('English');
      expect(app.connected, isFalse);
      expect(app.offline, isTrue);
      await tap('Use test account (abcd)');
      await tap('Continue to verification');
      await until(find.text('Verify test account'));
      await verifyCode(t, byKey('otp'));
      await until(find.text('Welcome, abcd!'));
      expect(app.me.value?.role, Role.manager);
      expect(app.localAccounts?.restore()?.username, 'abcd');
      await app.restore();
      await t.pumpAndSettle();
      expect(app.me.value?.role, Role.manager);
      await app.logout();
      await t.pumpAndSettle();

      final username = 'crew${Random.secure().nextInt(1 << 30)}';
      const password = 'example-local-test';
      await tap('Create an account');
      await tap('3D Designer');
      await tap('English');
      await enter('signup-username', username);
      await enter('identity-true', '$username@rainlight.example');
      await enter('password', password);
      await tap('Continue to verification');
      await verifyCode(t, byKey('otp'));
      await tap('Choose profile photo');
      await until(find.text('Change photo'));
      await enter('display-name', 'Local Designer');
      await tap('Save profile');
      await until(find.text('Account created. Sign in to continue.'));
      expect(app.me.value, isNull);
      expect(
        await app.localAccounts!.signIn(username, password, Role.manager),
        isNull,
      );
      await enter('identity-false', username);
      await enter('password', password);
      await tap('Continue to verification');
      await verifyCode(t, byKey('otp'));
      await until(find.text('Welcome, Local!'));
      expect(app.me.value?.role, Role.designer3d);
      expect(app.avatar.value, isNotEmpty);
      expect(app.records, isEmpty);
      await app.logout();
      await t.pumpAndSettle();
    },
  );
}
