## 3.1.0

- Added `AdaptiveBottomSheetRoute`, an `auto_route` route that opens its page as a Cupertino sheet on iOS and as a modal bottom sheet on other platforms. Apps that have their own copy should remove it and import this one, since importing both makes the name ambiguous
- Updated the router skill to use `AdaptiveBottomSheetRoute` from `wisecore`
- Fixed `LoadingStreamProvider` showing an empty state during the first fetch: until the first `refresh()` finishes, a `null` or empty emission no longer notifies listeners, so the UI stays on loading
- Deprecated `whenStream`; use Riverpod's `when` instead, since `LoadingStreamProvider` now handles the initial loading state itself
- Removed `LoadingStreamProvider.initialLoading`, which is no longer needed
- Fixed missing cancel button in `confirmAction` and missing second button in two-button custom dialogs on Android

## 3.0.0

- **Breaking:** Uses the decoupled `material_ui` package instead of `package:flutter/material.dart`. `TimeOfDayExtension`, `int.timeOfDay` and `DateTime.onlyTime` now work with the `material_ui` `TimeOfDay`, and the snackbar helper looks up the `material_ui` `ScaffoldMessenger`. Apps should migrate their own imports as well (add the packages, then run `dart fix --apply`): `package:flutter/material.dart` and `material_ui` are separate copies, so a theme or `ScaffoldMessenger` provided by one is not found by widgets built with the other
- Requires Flutter 3.47 or later, the minimum `material_ui` supports

## 2.2.13

- Removed Copilot support and the `--agent` option from the AI skills script; it now syncs for Claude Code only
- Improved general skill with rules for scope, helpers and localization
- Improved widgets skill with logic placement, sizes and navigation
- Improved screens skill with screen structure and submit bars
- Improved router, database, providers, repositories and models skills
- Added the `controllers/` folder to the feature structure skill

## 2.2.12

- Improved AI skills script
- Improved clickable widgets skills
- Improved provider skills

## 2.2.11

- Fixed skills naming
- Improved widget instructions

## 2.2.10

- Moved instructions to skills folder
- Expanded ai sync script to also sync the copilot-instructions.md file

## 2.2.9

- Changed darken and lighten color extensions to use a positional parameter instead of a named one
- Added Github Copilot instructions
- Added script to sync skills from the packages to the local project

## 2.2.8

- Add VisibleAwareStateMixin

## 2.2.7

- Add sync skills script

## 2.2.6

- Fixed custom alert options order

## 2.2.5

- Fixed the whenStream extension on `AsyncValue<T>`

## 2.2.4

- [bugfix] LoadingStreamProvider > $StreamNotifier

## 2.2.3

- Updated riverpod to >=3.0.0

## 2.2.2

- Unstuck riverpod dependency

## 2.2.1

- Dependency update

## 2.2.0

- Added mixin `LoadingStreamProvider` for stream providers
- Added `whenStream` extension as a replacement for riverpod's when
- Added `isNullOrEmpty` extension for nullable lists
- Removed `correctEllipsis` extension (Flutter fixed issue that made this necessary)

## 2.1.0

- Changed alert/error dialogs

## 2.0.2

- Removed classes and functions that weren't being used
- Removed Sentry and OneSignal
- Added documentation
- Slightly changed structure

## 2.0.1

- Removed Isar

## 2.0.0

- Removed auto router and routing
- Changed imports to support upgrades
- Changed url_launcher implementations
- Removed generated code files
- Removed models

## 1.0.14

- Updated Sentry_flutter to 8.3.0

## 1.0.13

- Fixed `AsyncValue` error dialog shower extension method

## 1.0.12

- Added error parsing for DioException
- Added `customErrorMessage` to `showErrorDialog` 

## 1.0.11

- Removed Secure storage, updated packages

## 1.0.10

- Updated packages

## 1.0.8

- Improved `showErrorDialog` on `AsyncValue`

## 1.0.7

- Updated packages

## 1.0.6

- Added `.history` folder to `.gitignore`
- Updated packages

## 1.0.5

- Moved repo and updated packages

## 1.0.4

- First version for pub.dev
