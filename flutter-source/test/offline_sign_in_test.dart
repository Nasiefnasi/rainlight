import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rainlight_application/controllers/app_controller.dart';
import 'package:rainlight_application/models/domain.dart';
import 'package:rainlight_application/modules/access/controllers/access_controller.dart';
import 'package:rainlight_application/modules/access/models/account_access.dart';
import 'package:rainlight_application/modules/access/models/entry_model.dart';
import 'package:rainlight_application/modules/access/models/offline_accounts.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Local test account only opens the chosen role after 0000', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final workspace = AppController(
      prefs,
      false,
      localAccounts: OfflineAccounts(prefs),
    );
    final access = AccessController(workspace, AccountAccessService());
    access.chooseMode(false);
    access.chooseRole(Role.manager);

    await access.start(localTestEmail, localTestPassword, '');
    expect(access.step.value, AccessStep.code, reason: access.error.value);
    expect(workspace.me.value, isNull);
    await access.verify('0001');
    expect(access.error.value, 'Incorrect verification code.');
    expect(workspace.me.value, isNull);
    await access.verify(localTestCode);
    expect(access.error.value, '');
    expect(workspace.me.value?.role, Role.manager);
    expect(workspace.me.value?.name, localTestUsername);
    expect(workspace.localAccounts?.restore()?.role, Role.manager);
    await workspace.logout();
    expect(workspace.localAccounts?.restore(), isNull);
  });

  test(
    'Offline registration saves a profile and requires subsequent sign-in',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final workspace = AppController(
        prefs,
        false,
        localAccounts: OfflineAccounts(prefs),
      );
      final access = AccessController(workspace, AccountAccessService());
      access.chooseMode(true);
      access.chooseRole(Role.designer3d);
      const email = 'designer@rainlight.example';
      const password = 'local-password-123';
      await access.start(email, password, 'designer');
      await access.verify(localTestCode);
      expect(access.step.value, AccessStep.profile, reason: access.error.value);
      access.photo.value = Uint8List.fromList([1, 2, 3]);
      await access.finish('Design User', 'designer');
      expect(access.error.value, '');
      expect(workspace.me.value, isNull);
      expect(access.register.value, isFalse);
      expect(
        await workspace.localAccounts!.signIn(email, password, Role.manager),
        isNull,
      );

      await access.start(email, password, '');
      await access.verify(localTestCode);
      expect(access.error.value, '');
      expect(workspace.me.value?.name, 'Design User');
      expect(workspace.avatar.value, [1, 2, 3]);
      expect(workspace.demo, isFalse);
      expect(workspace.records, isEmpty);
      await workspace.logout();
    },
  );
}
