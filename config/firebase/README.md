Firebase client build options live here locally. Generate them with:

    python3 tool/firebase_client_config.py android /path/google-services.json config/firebase/android.json
    python3 tool/firebase_client_config.py ios /path/GoogleService-Info.plist config/firebase/ios.json

These outputs contain public Firebase client identifiers, never server credentials.
Build Android with the existing API_BASE_URL define plus:

    --dart-define-from-file=config/firebase/android.json

Use ios.json for an iPhone build. Backend service-account keys belong outside the
public web directory and must NEVER be put here or bundled in an app.
