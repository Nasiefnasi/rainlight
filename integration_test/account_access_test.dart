import 'dart:convert';
import 'dart:math';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rainlight_application/main.dart' as rainlight;
import 'package:rainlight_application/controllers/app_controller.dart';
import 'package:rainlight_application/modules/access/controllers/access_controller.dart';

class FixturePicker extends FilePicker {
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    final b = await rootBundle.load('assets/brand/logo.png');
    return FilePickerResult([
      PlatformFile(
        name: 'rainlight.png',
        size: b.lengthInBytes,
        bytes: b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes),
      ),
    ]);
  }
}

Future<String> readCode(String email) async => (await readMail(email)).code;

Future<({String id, String code})> readMail(
  String email, {
  String? previous,
}) async {
  for (var i = 0; i < 30; i++) {
    final list =
        jsonDecode(
              (await http.get(Uri.parse('http://10.0.2.2:1080/email'))).body,
            )
            as List;
    for (final m in list) {
      if (m['id'] == previous ||
          !(m['to'] as List).any(
            (a) => a['address'].toString().toLowerCase() == email.toLowerCase(),
          )) {
        continue;
      }
      final msg = jsonDecode(
        (await http.get(
          Uri.parse('http://10.0.2.2:1080/email/${m['id']}'),
        )).body,
      );
      return (
        id: m['id'] as String,
        code: RegExp(r'code is (\d{6})').firstMatch(msg['text'])!.group(1)!,
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
  throw StateError('No test message arrived.');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Pixel registers, explicitly signs in, restores its session and signs out',
    (t) async {
      expect(emulate, isTrue);
      SharedPreferences.setMockInitialValues({});
      await rainlight.main();
      Future<void> until(Finder f) async {
        for (var i = 0; i < 150 && f.evaluate().isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 200));
        }
        if (f.evaluate().isEmpty && Get.isRegistered<AccessController>()) {
          fail(
            'Expected $f. Account service: ${Get.find<AccessController>().error.value}',
          );
        }
        expect(f, findsWidgets);
      }

      Future<void> tap(Finder f) async {
        await until(f);
        await t.ensureVisible(f.last);
        await t.tap(f.last);
        await t.pumpAndSettle();
      }

      Future<void> input(String key, String val) async {
        final f = find.byKey(ValueKey(key));
        await until(f);
        await t.ensureVisible(f);
        await t.enterText(f, val);
        await t.pump();
      }

      final oldPicker = FilePicker.platform;
      FilePicker.platform = FixturePicker();
      addTearDown(() => FilePicker.platform = oldPicker);
      final user = 'pixel${DateTime.now().microsecondsSinceEpoch}',
          email = '$user@rainlight.example';
      final secret = 'Px${Random.secure().nextInt(1 << 30)}z4';
      await until(find.text('Meet Rainlight'));
      await tap(find.text('Next'));
      await until(find.text('From 3D to branding'));
      await tap(find.text('Next'));
      await until(find.text('Your part in the event'));
      await tap(find.text('Create an account'));
      await until(find.text('Choose your role'));
      await tap(find.byKey(const ValueKey('role-designer3d')));
      await until(find.text('Language').first);
      await tap(find.byKey(const ValueKey('language-ar')));
      await until(find.text('إنشاء حساب').first);
      expect(
        Directionality.of(
          t.element(find.byKey(const ValueKey('signup-username'))),
        ),
        TextDirection.rtl,
      );
      await input('signup-username', user);
      await input('identity-true', email);
      await input('password', secret);
      await tap(find.text('إرسال رمز التحقق'));
      await until(find.text('التحقق من البريد الإلكتروني'));
      final registrationMail = await readMail(email);
      await input('otp', registrationMail.code);
      await tap(find.text('تأكيد الرمز'));
      await until(find.text('إعداد ملفك الشخصي'));
      await tap(find.text('اختيار صورة شخصية'));
      await until(find.text('تغيير الصورة'));
      await input('display-name', 'Pixel Designer');
      await tap(find.text('حفظ الملف الشخصي'));
      await until(find.text('تم إنشاء الحساب. سجّل الدخول للمتابعة.'));
      expect(app.me.value, isNull);
      expect(find.byKey(const ValueKey('signup-username')), findsNothing);
      await input('identity-false', user);
      await input('password', secret);
      await tap(find.text('إرسال رمز التحقق'));
      await until(find.text('التحقق من البريد الإلكتروني'));
      await input(
        'otp',
        (await readMail(email, previous: registrationMail.id)).code,
      );
      await tap(find.text('تأكيد الرمز'));
      await until(find.textContaining('Pixel!'));
      expect(app.me.value?.role.name, 'designer3d');
      expect(app.avatar.value, isNotEmpty);
      expect(app.demo, isFalse);
      await app.restore();
      await t.pumpAndSettle();
      expect(app.me.value?.email, email);
      await tap(find.byIcon(Icons.person_outline).last);
      await tap(find.text('تسجيل الخروج'));
      await until(find.text('تسجيل الدخول'));
      expect(find.byKey(const ValueKey('change-role')), findsOneWidget);
      expect(find.text('اختر دورك'), findsNothing);
    },
  );
}
