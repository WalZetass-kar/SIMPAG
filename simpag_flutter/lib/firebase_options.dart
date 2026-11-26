import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Generated template placeholder.
/// Run `flutterfire configure` in `simpag_flutter/` to overwrite this file
/// with your actual Firebase project configuration and `google-services.json`.
class DefaultFirebaseOptions {
  static bool get isConfigured =>
      android.apiKey != 'REPLACE_WITH_FLUTTERFIRE_CONFIGURE';

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'DefaultFirebaseOptions have not been configured for web.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are only targeted for Android.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'REPLACE_WITH_FLUTTERFIRE_CONFIGURE',
    appId: '1:000000000000:android:0000000000000000000000',
    messagingSenderId: '000000000000',
    projectId: 'simpag-unconfigured',
    storageBucket: 'simpag-unconfigured.appspot.com',
  );
}
