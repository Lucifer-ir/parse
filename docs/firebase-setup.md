# Firebase Cloud Messaging setup

The Android app registers its FCM device token with the Parse PHP API after student login. Firebase is used only for push delivery; the PHP/MySQL backend remains the source of truth for notification history and read state.

## Firebase Android app

1. Create/select a Firebase project and enable **Firebase Cloud Messaging API (HTTP v1)**.
2. Register an Android app with package ID `com.example.parse_language_academy`.
3. Copy the Android app's API key, App ID, sender ID/project number, project ID and (if present) storage bucket.
4. Build with these Dart defines (do not put a service-account key in the mobile app):

```bash
flutter pub get
flutter build apk --release \
  --dart-define=PARSE_FIREBASE_API_KEY=YOUR_API_KEY \
  --dart-define=PARSE_FIREBASE_APP_ID=YOUR_ANDROID_APP_ID \
  --dart-define=PARSE_FIREBASE_SENDER_ID=YOUR_SENDER_ID \
  --dart-define=PARSE_FIREBASE_PROJECT_ID=YOUR_PROJECT_ID \
  --dart-define=PARSE_FIREBASE_STORAGE_BUCKET=YOUR_STORAGE_BUCKET
```

FCM initialization is skipped if the required values are missing, so normal API/login functionality can still run. The user is asked for notification permission after login. Foreground pushes are shown through a local notification; background notification payloads are displayed by Android. For GitHub Actions release builds, add repository Actions secrets with these exact names: `PARSE_FIREBASE_API_KEY`, `PARSE_FIREBASE_APP_ID`, `PARSE_FIREBASE_SENDER_ID`, `PARSE_FIREBASE_PROJECT_ID`, and `PARSE_FIREBASE_STORAGE_BUCKET`. The workflow passes them to both APK and AAB builds.

## PHP server

Create a service account in the Firebase project with permission to send FCM messages. Store its JSON key outside the web root and add to the existing server `.env`:

```dotenv
FCM_PROJECT_ID=YOUR_PROJECT_ID
FCM_SERVICE_ACCOUNT_FILE=/secure/path/firebase-service-account.json
APP_TIMEZONE=Asia/Tehran
```

Enable PHP `curl` and `openssl`, apply `database/push_notifications_migration.sql` from the backend patch, and schedule `cron/notification_scheduler.php` every five minutes. Never commit or upload the service-account JSON to GitHub or the Flutter app.

## Delivery caveat

The PHP server must reach `oauth2.googleapis.com` and `fcm.googleapis.com` over HTTPS/443. Android devices also need working Google Play services and direct FCM connectivity (normally TCP 5228-5230 and 443). If a device or network blocks Google services, push delivery cannot be guaranteed; the notification remains stored in MySQL and appears in the in-app notifications page on the next successful API sync.
