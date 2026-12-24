# Android development progress

Branch: `feature/android-next-generation-modernization` (local only, not pushed).

| Commit | What |
|---|---|
| `17c0a17` | The work that was uncommitted before this project, saved unchanged |
| `2afa795` | Session, routing, design system, new shell |
| `c02d6b3` | Dedicated workspaces, School Chat, scanner |
| `d9b0fb7` | Crashes and clipped layouts found by the every-page test |
| `8043e9f` | Invigilator check-in, incidents, duty exchange |
| later commits | Failure notice, system bars, safety cases, clubs, scholarships, working days, teacher id fix, profile editing, documents |

Numbers come from `ANDROID_FEATURE_PARITY_MATRIX.md`: 277 of 280 applicable features.

Next steps, in order:
1. Test on real phones with test accounts, including push, camera, fingerprint and driver GPS.
2. Fix the backend addresses listed in `ANDROID_SECURITY_REVIEW.md`.
3. Lesson plan evaluations.
4. Move older screens to the shared design components.
