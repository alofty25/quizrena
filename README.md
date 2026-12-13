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
- Qiri, an in-app support assistant powered by a local model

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

## Qiri, the support assistant (demo)
Qiri answers questions about Quizrena using a small model that runs on the dev laptop. There is no hosted API. If the model can't be reached, the app keeps working and Qiri shows as sleeping, with a Retry button.

**1. Start the model before running the app**
- Model: `Qwen3.5-4B-Q4_K_M.gguf` (about 2.7 GB) from [unsloth/Qwen3.5-4B-GGUF](https://huggingface.co/unsloth/Qwen3.5-4B-GGUF). Keep it outside the repo.
- Start llama.cpp's server (thinking mode is turned off by the app for each request):
  ```
  llama-server -m Qwen3.5-4B-Q4_K_M.gguf -ngl 99 -c 8192 --jinja --host 0.0.0.0 --port 8081
  ```
  Docker Desktop ships a Vulkan build at `%USERPROFILE%\.docker\bin\inference\llama-server.exe`. With that build, run `--list-devices` first and pick the NVIDIA GPU with `--device VulkanN`.
- Check it: `curl http://localhost:8081/health` should return `{"status":"ok"}`.

**2. Run the app with the chatbot address**
```
flutter run --dart-define-from-file=env/emulator.json
```
`env/emulator.json` sets `CHATBOT_BASE_URL` to `http://10.0.2.2:8081` (the laptop as the emulator sees it). Without it, Qiri just sleeps. Plain HTTP is only allowed to `10.0.2.2` (`android/app/src/main/res/xml/network_security_config.xml`).

**3. Open the chat:** tap the floating Qiri on the Home screen.

**Real phone (later):** expose the server through a Cloudflare named tunnel (HTTPS, so no network security change is needed), then run with `--dart-define=CHATBOT_BASE_URL=https://<your-tunnel-host>`. A public URL lets anyone use the laptop's GPU, so add an API key (`llama-server --api-key`) before sharing it.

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
