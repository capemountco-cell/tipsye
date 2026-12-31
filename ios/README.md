# Tipsy for iPhone

SwiftUI app (iOS 17+) with a widget extension for the Home Screen, Lock Screen, Live Activity and Dynamic Island.

- `Core/` logic with no UI: money, shifts, tip pools, pay periods, taxes, sync. Test it anywhere with `swift test`.
- `Shared/` code used by both the app and the widgets.
- `App/`, `Widget/`, `UITests/`
- `project.yml` generates the Xcode project: `xcodegen generate`.
- `supabase/` the database schema for backup and sync, in the Supabase project Atom.

The **iOS** workflow runs the tests and builds `Tipsy.ipa`, which has no certificate and must be re-signed by a sideloading
tool. Keep the app extension when the tool asks: the widgets and Live Activity live in it.

Records are stored on the phone first. An account is optional and only adds backup and sync.
