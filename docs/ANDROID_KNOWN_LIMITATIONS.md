# Android known limitations

**Not tested**
- On a physical phone, only installing and opening the app was checked. No live server, real account or real school data.
- Real push delivery, live chat socket, fingerprint prompt, camera scanning, GPS tracking for drivers, and online payment.
- Speed, memory and battery were not measured.
- TalkBack was not used; labels were read from the emulator's accessibility tree.

**Missing on Android**
- Lesson plan evaluations: create, mark and results (web only).
- "Fee payments" refunds and cancellations (web only, because money moves).
- Applying a scholarship to fees, and creating scholarship schemes (web only).
- Result and report *designers* are desktop tools.
- College modules are not included.

**Behaviour to know**
- Notification history stays on the device.
- When a request is refused (403/404), some older screens show an empty page without saying why. Server and connection failures are always announced.
- Older screens still have their own look inside the new shell, and account for most of the 71 analyzer warnings.
- Changes cannot be made offline.
- The version is set in `android/app/build.gradle.kts` and repeated in `pubspec.yaml` (both 1.1.0, code 72). Change both together.
