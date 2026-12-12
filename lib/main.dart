import 'package:flutter/material.dart';
import 'modules/splash/models/splash_model.dart';
import 'modules/splash/models/install_state.dart';
import 'modules/splash/controllers/splash_controller.dart';
import 'modules/splash/views/splash_view.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'controllers/app_controller.dart';
import 'modules/home/views/home_view.dart';
import 'views/design_preview.dart';
import 'views/session.dart';
import 'modules/access/views/account_view.dart';
import 'modules/access/models/offline_accounts.dart';
import 'views/style.dart';
import 'modules/pavilion/views/pavilion_delivery.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  Get.put(PreferencesController(prefs), permanent: true);
  const designOnly = bool.fromEnvironment('DESIGN_ONLY');
  const hasFirebaseConfig =
      emulate || String.fromEnvironment('FIREBASE_PROJECT_ID') != '';
  const useFirebase = !designOnly && hasFirebaseConfig;
  final language = Uri.base.queryParameters['lang'];
  if (language == 'ar' || language == 'en') {
    await preferences.language(language == 'ar');
  }
  final target =
      Uri.base.queryParameters['screen'] ??
      const String.fromEnvironment('START_SCREEN');
  final screen = int.tryParse(target);
  final showPavilion =
      designOnly &&
      (const bool.fromEnvironment('START_PAVILION') || target == 'pavilion');
  final showDesign =
      designOnly && screen != null && screen >= 1 && screen <= 83;
  final splash = Get.put(
    SplashController(
      prefs,
      preview: showPavilion || showDesign,
      showWelcome: true,
      working: !designOnly,
      restoreSession: () async {
        if (!Get.isRegistered<AppController>()) {
          Get.put(
            AppController(
              prefs,
              useFirebase && await startFirebase(),
              localAccounts: !designOnly && !useFirebase
                  ? OfflineAccounts(prefs)
                  : null,
            ),
            permanent: true,
          );
        }
        if (designOnly) {
          await app.restore(allowDemo: true);
        } else if (await prepareInstallation(prefs)) {
          if (app.connected || app.offline) {
            await app.discardRestoredSession();
            await markInstallationReady();
          }
        } else {
          await app.restore();
        }
        return app.me.value != null;
      },
    ),
    permanent: true,
  );
  once(splash.phase, (phase) {
    if (phase == SplashPhase.ready && (showPavilion || showDesign)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (showPavilion) {
          Get.to(() => const PavilionDelivery());
        } else {
          Get.to(() => DesignPreview(initial: screen!));
        }
      });
    }
  }, condition: () => splash.phase.value == SplashPhase.ready);
  runApp(const RainlightApp());
}

class RainlightApp extends StatelessWidget {
  const RainlightApp({super.key});
  @override
  Widget build(BuildContext context) => GetMaterialApp(
    title: 'Rainlight Event Manager',
    debugShowCheckedModeBanner: false,
    theme: rainTheme(Brightness.light),
    darkTheme: rainTheme(Brightness.dark),
    themeMode: preferences.mode.value,
    locale: Locale(preferences.arabic.value ? 'ar' : 'en'),
    supportedLocales: const [Locale('en'), Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (context, child) => Obx(
      () => Localizations.override(
        context: context,
        locale: Locale(preferences.arabic.value ? 'ar' : 'en'),
        child: child!,
      ),
    ),
    home: Obx(
      () =>
          Get.isRegistered<SplashController>() &&
              Get.find<SplashController>().phase.value != SplashPhase.ready
          ? const SplashView()
          : app.me.value == null
          ? (const bool.fromEnvironment('DESIGN_ONLY')
                ? const DesignLoginView()
                : const AccountView())
          : HomeShell(key: ValueKey(app.me.value!.uid)),
    ),
  );
}
