import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/splash_model.dart';
import '../../access/models/entry_model.dart';

class SplashController extends GetxController {
  static const seenKey = 'welcome.completed.v1';
  final SharedPreferences prefs;
  final Future<bool> Function() restoreSession;
  final bool preview, showWelcome, working;
  final Duration minimumDuration;
  final phase = SplashPhase.splash.obs;
  final index = 0.obs;
  final saving = false.obs;
  final error = ''.obs;
  bool _starting = false;
  SplashController(
    this.prefs, {
    required this.restoreSession,
    this.preview = false,
    this.showWelcome = false,
    this.working = false,
    this.minimumDuration = const Duration(milliseconds: 1100),
  });

  @override
  void onReady() {
    super.onReady();
    start();
  }

  Future<void> start() async {
    if (_starting || phase.value != SplashPhase.splash) return;
    _starting = true;
    error.value = '';
    try {
      final session = restoreSession();
      await Future.wait<void>([
        session.then<void>((_) {}),
        Future<void>.delayed(minimumDuration),
      ]);
      final signedIn = await session;
      phase.value =
          signedIn ||
              !showWelcome ||
              preview ||
              prefs.getBool(working ? introSeenKey : seenKey) == true
          ? SplashPhase.ready
          : SplashPhase.welcome;
    } catch (failure, stack) {
      if (kDebugMode) {
        debugPrint("Rainlight startup failed: ${failure.runtimeType}");
        debugPrintStack(stackTrace: stack);
      }
      error.value = 'Could not open Rainlight. Please try again.';
    } finally {
      _starting = false;
    }
  }

  Future<void> next() async {
    if (phase.value != SplashPhase.welcome || saving.value) return;
    if (index.value + 1 < welcomePages.length) {
      index.value++;
      return;
    }
    await finish();
  }

  void reopenWelcome() {
    index.value = 0;
    error.value = '';
    phase.value = SplashPhase.welcome;
  }

  Future<void> finish({bool create = true}) async {
    if (saving.value || phase.value != SplashPhase.welcome) return;
    saving.value = true;
    try {
      if (working && !await prefs.setBool(createIntentKey, create)) {
        throw StateError('entry');
      }
      if (!await prefs.setBool(working ? introSeenKey : seenKey, true)) {
        throw StateError('welcome');
      }
      phase.value = SplashPhase.ready;
    } catch (_) {
      error.value = 'Could not save your preference. Please try again.';
    } finally {
      saving.value = false;
    }
  }
}
