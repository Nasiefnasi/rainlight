import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rainlight_application/modules/splash/models/install_state.dart';
import 'package:rainlight_application/models/domain.dart';
import 'package:rainlight_application/modules/access/controllers/access_controller.dart';
import 'package:rainlight_application/modules/access/models/account_access.dart';
import 'package:rainlight_application/modules/access/models/entry_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rainlight_application/controllers/app_controller.dart';
import 'package:rainlight_application/modules/splash/controllers/splash_controller.dart';
import 'package:rainlight_application/modules/splash/models/splash_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Working onboarding retains the chosen path and only remembers a verified role',
    () async {
      SharedPreferences.setMockInitialValues({SplashController.seenKey: true});
      final prefs = await SharedPreferences.getInstance();
      final app = AppController(prefs, false);
      SplashController launch(bool restored) => SplashController(
        prefs,
        showWelcome: true,
        working: true,
        restoreSession: () async => restored,
        minimumDuration: Duration.zero,
      );
      final fresh = launch(false);
      await fresh.start();
      expect(fresh.phase.value, SplashPhase.welcome);
      await fresh.finish();
      final signup = AccessController(app, AccountAccessService());
      expect(signup.register.value, true);
      expect(signup.entry.value, EntryPage.role);
      signup.chooseRole(Role.sales);
      expect(signup.entry.value, EntryPage.language);
      expect(prefs.getString(lastVerifiedRoleKey), isNull);
      expect(signupRoles.keys.toSet(), Role.values.toSet());
      expect(signupRoles.keys.take(2), [Role.superAdmin, Role.admin]);
      final signed = launch(true);
      await signed.start();
      expect(signed.phase.value, SplashPhase.ready);
      fresh.reopenWelcome();
      await fresh.finish(create: false);
      final unknown = AccessController(app, AccountAccessService());
      expect(unknown.register.value, false);
      expect(unknown.entry.value, EntryPage.role);
      await prefs.setString(lastVerifiedRoleKey, Role.sales.name);
      final returning = AccessController(app, AccountAccessService());
      expect(returning.entry.value, EntryPage.form);
      expect(returning.section.value, Role.sales);
    },
  );
  test(
    'Android reinstall removes restored access choices before onboarding',
    () async {
      SharedPreferences.setMockInitialValues({
        introSeenKey: true,
        createIntentKey: false,
        lastVerifiedRoleKey: 'manager',
        'arabic': true,
      });
      final prefs = await SharedPreferences.getInstance();
      var markerExists = false;
      const channel = MethodChannel('rainlight/install_state');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (method) async {
        if (method.method == 'isFreshInstall') return !markerExists;
        if (method.method == 'markInitialized') markerExists = true;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      expect(await prepareInstallation(prefs), isTrue);
      expect(prefs.getBool(introSeenKey), isNull);
      expect(prefs.getBool(createIntentKey), isNull);
      expect(prefs.getString(lastVerifiedRoleKey), isNull);
      expect(prefs.getBool('arabic'), isTrue);

      await markInstallationReady();
      await prefs.setBool(introSeenKey, true);
      await prefs.setString(lastVerifiedRoleKey, 'manager');
      expect(await prepareInstallation(prefs), isFalse);
      expect(prefs.getString(lastVerifiedRoleKey), 'manager');
    },
  );
  test(
    'Startup can continue on an Android host without the install marker',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      expect(await prepareInstallation(prefs), isTrue);
      await markInstallationReady();
      await prefs.setBool(introSeenKey, true);
      expect(await prepareInstallation(prefs), isFalse);
    },
  );
  test('A saved preview role cannot sign in to the working app', () async {
    SharedPreferences.setMockInitialValues({'demo.role': 'superAdmin'});
    final prefs = await SharedPreferences.getInstance(),
        controller = AppController(prefs, false);
    final splash = SplashController(
      prefs,
      minimumDuration: Duration.zero,
      restoreSession: () async {
        await controller.restore();
        return controller.me.value != null;
      },
    );
    await splash.start();
    expect(splash.phase.value, SplashPhase.ready);
    expect(controller.me.value, isNull);
    expect(controller.store, isNull);
  });
}
