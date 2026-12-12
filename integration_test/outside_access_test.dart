import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rainlight_application/controllers/app_controller.dart';
import 'package:rainlight_application/main.dart' as rainlight;
import 'package:rainlight_application/modules/access/controllers/access_controller.dart';
import 'account_access_test.dart' show readCode;

// All fixture creation is confined to the local demo project.
Future<void> seedManager(String name, String email, String password) async {
  final signup = await http.post(
    Uri.parse(
      'http://10.0.2.2:19099/identitytoolkit.googleapis.com/v1/accounts:signUp?key=test',
    ),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({
      'email': email,
      'password': password,
      'returnSecureToken': true,
    }),
  );
  expect(signup.statusCode, 200);
  final uid = jsonDecode(signup.body)['localId'];
  Future<void> put(String path, Map<String, dynamic> fields) async {
    final result = await http.patch(
      Uri.parse(
        'http://10.0.2.2:18080/v1/projects/demo-rainlight/databases/(default)/documents/$path',
      ),
      headers: {
        'Authorization': 'Bearer owner',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'fields': fields}),
    );
    expect(result.statusCode, 200);
  }

  await put('accounts/$uid', {
    'org': {'stringValue': 'rainlight'},
    'username': {'stringValue': name},
    'hasAvatar': {'booleanValue': true},
  });
  final photo = await rootBundle.load('assets/brand/logo.png');
  await put('accounts/$uid/private/avatar', {
    'bytes': {
      'bytesValue': base64Encode(
        photo.buffer.asUint8List(photo.offsetInBytes, photo.lengthInBytes),
      ),
    },
  });
  await put('organizations/rainlight/members/$uid', {
    'role': {'stringValue': 'manager'},
    'name': {'stringValue': 'Event Manager'},
    'email': {'stringValue': email},
    'active': {'booleanValue': true},
  });
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Manager grants one minute and the signed-in guest expires on Pixel',
    (t) async {
      expect(emulate, isTrue);
      final rand = Random.secure(), id = DateTime.now().microsecondsSinceEpoch;
      final manager = 'manager$id',
          email = '$manager@rainlight.example',
          password = 'test-${rand.nextInt(1 << 30)}';
      final guest = 'crew$id',
          phone = '+1555${(1000000 + rand.nextInt(9000000))}';
      await seedManager(manager, email, password);
      SharedPreferences.setMockInitialValues({});
      await rainlight.main();
      Future<void> until(Finder target, {int seconds = 35}) async {
        final end = DateTime.now().add(Duration(seconds: seconds));
        while (target.evaluate().isEmpty && DateTime.now().isBefore(end)) {
          await t.pump(const Duration(milliseconds: 200));
        }
        if (target.evaluate().isEmpty && Get.isRegistered<AccessController>()) {
          fail('Expected $target. ${Get.find<AccessController>().error.value}');
        }
        expect(target, findsWidgets);
      }

      Future<void> tap(Finder target) async {
        await until(target);
        await t.ensureVisible(target.last);
        await t.tap(target.last);
        await t.pumpAndSettle();
      }

      Future<void> fill(Finder target, String value) async {
        await t.ensureVisible(target.last);
        await t.enterText(target.last, value);
        await t.pump();
      }

      Finder key(String value) => find.byKey(ValueKey(value));
      Future<void> section(String label) async {
        if (key('change-role').evaluate().isNotEmpty) {
          await tap(key('change-role'));
        }
        final option = find.text(label);
        for (var i = 0; i < 6 && option.evaluate().isEmpty; i++) {
          await t.drag(find.byType(Scrollable).last, const Offset(0, -230));
          await t.pumpAndSettle();
        }
        await tap(option);
        await tap(key('language-en'));
      }

      await until(find.text('Meet Rainlight'));
      await tap(find.text('Already registered? Sign in'));
      await section('Manager');
      await fill(key('identity-false'), email);
      await fill(key('password'), password);
      await tap(find.text('Send verification code'));
      await until(find.text('Verify your email'));
      await fill(key('otp'), await readCode(email));
      await tap(find.text('Verify code'));
      await until(find.textContaining('Welcome, Event!'));
      await tap(find.byIcon(Icons.groups_outlined).last);
      await tap(find.text('Outside Employee access'));
      await fill(find.byType(TextFormField).at(0), guest);
      await fill(find.byType(TextFormField).at(1), phone);
      await tap(find.text('Hours'));
      await tap(find.text('Minutes'));
      await fill(find.byType(TextFormField).at(2), '1');
      await tap(find.text('Grant access'));
      await until(find.text('Access granted'));
      await tap(find.text('Done'));
      await tap(find.byIcon(Icons.person_outline).last);
      await tap(find.text('Sign out'));
      await until(find.text('Sign in'));
      await section('Outside Employee');
      expect(key('password'), findsNothing);
      expect(find.text('Forgot password?'), findsNothing);
      await fill(key('guest-username'), guest);
      await fill(key('guest-mobile'), phone);
      await tap(find.text('Send SMS code'));
      await until(find.text('Verify your mobile'));
      final sms = await http.get(
        Uri.parse(
          'http://10.0.2.2:19099/emulator/v1/projects/demo-rainlight/verificationCodes',
        ),
      );
      final codes = jsonDecode(sms.body)['verificationCodes'] as List;
      await fill(
        key('otp'),
        codes.lastWhere((v) => v['phoneNumber'] == phone)['code'],
      );
      await tap(find.text('Verify code'));
      await until(find.text('My event assignments'));
      expect(app.me.value?.role.name, 'outsideEmployee');
      expect(app.avatar.value, isNull);
      expect(find.textContaining('Access ends'), findsOneWidget);
      await app.restore();
      await t.pumpAndSettle();
      expect(app.me.value?.name, guest);
      await until(find.text('Sign in'), seconds: 70);
      expect(app.me.value, isNull);
      expect(app.records, isEmpty);
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
