Ferrily is a native iPhone app in SwiftUI (iOS 17+) for people who were told to take iron. The project is generated
by XcodeGen from `ios/project.yml`; never commit the generated `.xcodeproj`.

- The app never says whether to take iron, how much or how often. The user copies that from their prescription.
- Gaps between iron and other things are editable starting points. Their sources are in `docs/leaflet-rules.md`.
- User data must never be lost. Never delete or overwrite the store. Never edit a shipped schema.
- Logic lives in `ios/Ferrily/Model`, imports only Foundation and holds no UI text, so `swift test` runs it on Linux.
- UI text is English, written as `Text("…")` or `String(localized: "…")`, ready for translation.
- Every logic change comes with a test in `ios/FerrilyTests`.
- App Store rule 4.3: keep the design, main screen and content clearly different from Igor's other medicine apps.
