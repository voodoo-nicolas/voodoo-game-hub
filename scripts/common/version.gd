extends RefCounted

## Single source of truth for the app version, shown in the hub UI.
## Bump PATCH for small fixes/content adds, MINOR for new games/features,
## MAJOR once this leaves early testing. Keep export_presets.cfg's
## version/name and version/code in sync with this by hand on each build
## (Godot's exporter doesn't read version info from GDScript).
const VERSION := "0.51.2"

## Android requires an integer versionCode that strictly increases with every
## release build, or installs of a newer APK over an older one will be rejected.
## Bump this every time a new APK is built for testers, independent of VERSION.
const BUILD_NUMBER := 76

## The "core" this app build carries: the number of its shared code (scripts/common, scripts/hub,
## scripts/account), which can also arrive later as a downloaded core pack (scripts/common/boot.gd,
## docs/claude/core-pack.md). A core pack is used only when its number is higher than this.
## `hub.py bump-app` and `hub.py bump-core` keep it rising; never lower it.
const CORE := 1
