import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// The Firebase CLI may replace this file with its generated configuration.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    const emulator = bool.fromEnvironment('USE_FIREBASE_EMULATORS');
    const project = String.fromEnvironment(
      'FIREBASE_PROJECT_ID',
      defaultValue: emulator ? 'demo-rainlight' : '',
    );
    const key = String.fromEnvironment(
      'FIREBASE_API_KEY',
      defaultValue: emulator ? 'development-api-key' : '',
    );
    const app = String.fromEnvironment(
      'FIREBASE_APP_ID',
      defaultValue: emulator ? '1:1234567890:web:123abc' : '',
    );
    if (project.isEmpty || key.isEmpty || app.isEmpty) {
      throw StateError('Firebase configuration required');
    }
    return FirebaseOptions(
      projectId: project,
      apiKey: key,
      appId: app,
      messagingSenderId: const String.fromEnvironment(
        'FIREBASE_SENDER_ID',
        defaultValue: '1234567890',
      ),
      authDomain: '$project.firebaseapp.com',
      storageBucket: const String.fromEnvironment(
        'FIREBASE_STORAGE_BUCKET',
        defaultValue: emulator ? 'demo-rainlight.appspot.com' : '',
      ),
      iosBundleId: defaultTargetPlatform == TargetPlatform.iOS
          ? 'com.example.rainlightApplication'
          : null,
    );
  }
}
