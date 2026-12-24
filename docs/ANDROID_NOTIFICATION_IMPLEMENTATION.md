# Android notifications

- **Icon:** `ic_notification_tpis` (white silhouette, five densities) is set for the app, Firebase and the driver's location service. The large icon is the school crest.
- **Permission:** Android 13+ asks for `POST_NOTIFICATIONS`.
- **Device token:** registered at `/api/notifications/register-device` after sign-in.
- **Opening the right page:** `lib/features/notifications/notification_routing.dart` maps the server's `screen` and `type` to a page and category. The page still passes the role check in `AppRouter`. Unknown payloads open nothing.
- **Payment links** open outside the app, and only when they use `https`.
- **Notification centre:** categories, read and unread, search. The last 200 are kept on the device, because the server has no history API; they do not follow the user to a new phone.
- **Deep links:** `pathseekers://<page>`, e.g. `pathseekers://school-chat`.

Tested: the routing rules (automated) and deep links (emulator). **Not tested:** receiving a real push, or how the icon looks in a phone's status bar.
