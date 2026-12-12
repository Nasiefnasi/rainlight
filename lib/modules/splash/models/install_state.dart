import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../access/models/entry_model.dart';

const _channel = MethodChannel('rainlight/install_state');

bool get _usesInstallMarker =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

Future<bool> prepareInstallation(SharedPreferences preferences) async {
  var newInstallation = false;
  if (_usesInstallMarker) {
    try {
      newInstallation =
          await _channel.invokeMethod<bool>('isFreshInstall') ?? false;
    } on MissingPluginException {
      // Older Android hosts can still use the saved onboarding flag.
    }
  }
  if (newInstallation) {
    for (final key in [introSeenKey, createIntentKey, lastVerifiedRoleKey]) {
      await preferences.remove(key);
    }
  }
  return newInstallation || preferences.getBool(introSeenKey) != true;
}

Future<void> markInstallationReady() async {
  if (_usesInstallMarker) {
    try {
      await _channel.invokeMethod<void>('markInitialized');
    } on MissingPluginException {
      // Older Android hosts have no native marker to update.
    }
  }
}
