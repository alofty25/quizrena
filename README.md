# Quizrena

A competitive trivia game built with Flutter.

Players pick a category and difficulty, answer timed multiple-choice questions from the Open Trivia Database, and earn points for correct and fast answers. Friends can play pass-and-play on one phone, challenge each other remotely, and compete on global and weekly leaderboards.

## Features
- Solo, pass-and-play, friend challenge and custom pack modes
- Timed questions with 50/50 and skip lifelines
- Global and weekly leaderboards
- Create and share custom question packs
- Offline play from cached questions, with scores synced later
- Voice: questions read aloud, answer by voice
- Light and dark themes, phone and tablet layouts

## Tech stack
- Flutter, MVVM architecture
- State management: Provider or Bloc (TBD)
- Dio for the REST API
- Firebase Authentication and Cloud Firestore
- Encrypted SQLite for local data and the offline queue

## Project structure
| Folder | Purpose |
|--------|---------|
| `lib/core/` | App-wide config, constants, errors, networking, theme, utils, validators and device services |
| `lib/data/` | Models, datasources (Open Trivia DB API, Firebase, SQLite) and repositories |
| `lib/viewmodels/` | Screen state and logic that the views observe |
| `lib/views/` | Screens (one folder per feature) and shared widgets |
| `lib/routes/` | App navigation and route definitions |
| `android/` | Android platform project |
| `assets/` | Images and sounds bundled with the app |
| `test/` | Unit tests (`test/unit/`) and widget tests (`test/widget/`) |
| `integration_test/` | End-to-end tests that run on a device or emulator |
| `test_scripts/` | Helper scripts for running tests; logs go in `test_scripts/logs/` (git-ignored) |
| `docs/` | Project documentation |

**Layer rule:** `views -> viewmodels -> repositories -> datasources`. Each layer only talks to the one directly below it. Views never call repositories or datasources directly.

## Getting started
1. Install Flutter and Android Studio.
2. Clone the repo and run `flutter pub get`.
3. Run on an Android emulator: `flutter run --dart-define=ENV=dev`

## Team
| Name | GitHub |
|------|--------|
| Ahmed Lotfy (Team leader) | [@alofty25](https://github.com/alofty25) |
| Abdelrahman Mostafa | [@abdelrahman-m123](https://github.com/abdelrahman-m123) |
| Ahmed Alamin | [@Ahmed-Al-amin](https://github.com/Ahmed-Al-amin) |
| Mirrile Maher | [@mireillemaher](https://github.com/mireillemaher) |
| Sohila Ebrahim | [@SohilaEbrahim3](https://github.com/SohilaEbrahim3) |

## Roadmap
- [ ] UI layouts and themes
- [ ] Navigation, API, Firebase and local database
- [ ] Full release
