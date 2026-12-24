# Android security review

## In the app

| Area | State |
|---|---|
| Session token | Android Keystore through `flutter_secure_storage`; never in plain preferences |
| Transport | HTTPS only in release (`usesCleartextTraffic="false"`). The debug build allows HTTP for a local test server |
| Backup | `allowBackup="false"` |
| Logs | `print` and `debugPrint` are silenced in release; the HTTP log never contains bodies, queries or tokens |
| Expired session | 401 on a signed-in request signs the user out once |
| Retries | None. A receipt or other write is never sent twice by the app |
| Offline data | Only timetable, periods, calendar, circulars, exam schedule, diary, assignments, own attendance and resources. Fees, results, health, chat and profiles are never saved. Kept per user and branch, cleared at sign-out, 14 days at most |
| Permissions | Microphone, storage, media and Bluetooth permissions pulled in by libraries are removed |
| App lock | Optional fingerprint or PIN after the app was in the background |
| Signing | The existing key is used; `android/key.properties` is ignored by Git |

## Found and fixed

- **Wrong person in teacher assignments.** `/teachers` returns the *employee* id as `id`, while subject teachers and class incharges are stored by *user* id. When the numbers overlap, the server accepts it and assigns somebody else. Android now sends `user_id`, and a test guards it.

## For the owner of the backend and Apple app

Found by reading source. Nothing was sent to the live server.

1. **Changes without sign-in.** `/terms`, `/academic-years` and `/combined-exam-schemes` have create, update and delete routes, and neither the route files, the controllers nor `server.js` check a token. Add `authenticateUser` and `authorizeRole`.
2. **Reports without sign-in.** The same holds for `/result-report`, `/student-result-report` and `/final-report`, which produce student results.
3. **Worth checking:** `/upload`, `/openai`, `/fcm`, `/whatsapp`, `/receipt-pdf`, `/student-caste-report`, `/chat` and `/student-fee`. Their route files contain no sign-in check either, but their handlers were not read.
4. **Apple app:** `ResourceCatalog_academics.swift` line 5 (`teacherSource`) has the teacher id fault described above. Existing assignments made from it are worth a look.
5. Before adding checks, confirm no web page calls these addresses without a token.
