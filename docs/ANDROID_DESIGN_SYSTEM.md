# Android design system

Source: `lib/core/design/` (`tokens.dart`, `theme.dart`, `components.dart`).

- **Material 3**, light and dark, chosen in Settings or following the phone.
- **Colour:** Pathseeker blue `#3346A8` is the seed; midnight `#061A38` and navy for headers; gold `#D6A735` as an accent. Each role has its own header gradient (`roleGradient`). Use `context.tpis` for surfaces and status colours, never a literal.
- **Spacing:** 4, 8, 12, 16, 20, 28. Page gutter 16. Corners 12, 16, 22. Text pages stop at 760 px on wide screens (`Readable`).
- **Components:** `TCard`, `SectionTitle`, `StatusPill`, `Monogram`, `EmptyState`, `ErrorState`, `AsyncView`, `NoticeBar`, `toast`, `confirm`.
- **System bars** are transparent. `systemBars(page, header: …)` picks icon colours. A coloured app bar must set `foregroundColor`.

Rules that came from real defects:

1. Nothing that holds text gets a fixed height. Use `MediaQuery.textScalerOf(context).scale(...)`.
2. A failed load must never look like an empty list. The app-wide notice is a safety net, not a replacement for `ErrorState`.
3. State is never shown by colour alone.
4. Confirm before anything destructive; disable input while a request runs.
