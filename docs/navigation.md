# Quizrena — Navigation & Route Guards

This document specifies the app navigation graph, named routes (including notification deep-link targets), auth/guest route guards, and back-button policies implemented in:

- `lib/routes/app_routes.dart`
- `lib/routes/route_guards.dart`
- `lib/routes/app_router.dart`
- `lib/viewmodels/auth_session_viewmodel.dart`
- `lib/main.dart`

---

## 1. Navigation Diagram

```mermaid
flowchart TD
    Splash["Splash ('/')"] -->|signed out| Login["Login ('/login')"]
    Splash -->|authenticated or guest| Home["Home ('/home')"]

    Login -->|Create an account| Register["Register ('/register')"]
    Register -->|Back / Log in| Login
    Register -->|Registered| Home

    Login -->|Forgot password| Forgot["Forgot Password ('/forgot-password')"]
    Forgot -->|Back| Login

    Login -->|Log in / Continue as guest| Home

    Home -->|Solo / Pass & Play| Setup["Game Setup ('/game-setup')"]
    Home -->|"Challenge a Friend / Custom Pack (Account Only)"| Setup
    Home -->|"Daily Challenge Play (Account Only)"| Daily["Daily Challenge ('/daily-challenge')"]
    Home -->|"Leaderboards & Profile (Account Only)"| LB["Leaderboards & Profile ('/leaderboard-profile')"]
    Home -->|"Question Packs (Account Only)"| Packs["Question Packs ('/question-packs')"]

    Setup -->|Start| Question["Question ('/question')"]
    Daily -->|Starts 5-question match| Question
    Packs -->|Play pack| Question

    Question -->|All questions completed or timed out| Results["Results ('/results')"]
    Question -->|"Back / Close (Confirm Leave)"| Home

    Results -->|Play again| Question
    Results -->|Home| Home
    Results -->|"Send as challenge (Account Only)"| Challenge["Challenges Tab ('/challenge')"]

    Challenge -->|Back / Home| Home
    LB -->|Back / Home| Home
    Packs -->|Back / Home| Home
    Setup -->|Back / Home| Home
```

---

## 2. Named Routes

Every screen is registered in `AppRouter.onGenerateRoute` via `AppRoutes`. Notification targets can be launched directly with `Navigator.pushNamed(...)` or as `initialRoute`.

| Route Constant | Path | Screen / Behaviour | Notification Target? | Access Level |
| --- | --- | --- | --- | --- |
| `AppRoutes.splash` | `/` | `SplashScreen` → routes to `/home` or `/login` | No | Public |
| `AppRoutes.login` | `/login` | `LoginScreen` (supports post-login redirect) | No | Public |
| `AppRoutes.register` | `/register` | `RegisterScreen` | No | Public |
| `AppRoutes.forgotPassword` | `/forgot-password` | `ForgotPasswordScreen` | No | Public |
| `AppRoutes.home` | `/home` | `HomeScreen` (root after auth/guest) | **Yes** | Guest + Account |
| `AppRoutes.gameSetup` | `/game-setup` | `GameSetupScreen` (`solo`, `passAndPlay`, `challengeFriend`, `customPack`) | No | Solo / Pass & Play: Guest + Account; Challenge / Custom Pack: Account Only |
| `AppRoutes.question` | `/question` | `QuestionScreen` | No | Guest + Account |
| `AppRoutes.results` | `/results` | `ResultsScreen` (uses `ResultsRouteArgs`, active `GameViewModel`, or fallback summary) | **Yes** | Guest + Account |
| `AppRoutes.leaderboardProfile` | `/leaderboard-profile` | `LeaderboardProfileScreen` (Global / Weekly / Challenges / Profile tabs) | No | Account Only |
| `AppRoutes.questionPacks` | `/question-packs` | `QuestionPacksScreen` (List & Editor) | No | Account Only |
| `AppRoutes.challenge` | `/challenge` | `LeaderboardProfileScreen` opened on the **Challenges** tab (`index 2`) | **Yes** | Account Only |
| `AppRoutes.dailyChallenge` | `/daily-challenge` | Starts a Daily Challenge session and opens `QuestionScreen` | **Yes** | Account Only |

---

## 3. Auth & Guest Route Guard Matrix

`RouteGuards.evaluate` enforces access consistently in both in-app navigation (`RouteGuards.navigateGuarded`) and direct named-route navigation (`AppRouter.onGenerateRoute`).

| Route Access Level | Signed Out (`AuthStatus.signedOut`) | Guest (`AuthStatus.guest`) | Signed In (`AuthStatus.authenticated`) |
| --- | --- | --- | --- |
| **Public** (`/`, `/login`, `/register`, `/forgot-password`) | Allow | Allow | Allow |
| **Guest Allowed** (`/home`, `/game-setup` Solo & Pass & Play, `/question`, `/results`) | Redirect to `/login` | Allow | Allow |
| **Account Only** (`/leaderboard-profile`, `/question-packs`, `/challenge`, `/daily-challenge`, `/game-setup` Challenge & Custom Pack) | Redirect to `/login` | Prompt to sign in (`Sign in required` dialog / gate with option to open `/login` or stay/return Home) | Allow |

---

## 4. Back-Button & No-Dead-End Policy

- **Auth → Home clears back stack:** Signing in, registering, or continuing as guest uses `pushNamedAndRemoveUntil(AppRoutes.home, (_) => false)` so pressing Back on Home never returns to Splash or Login.
- **Active game confirmation (`QuestionScreen`):** Wrapped in `PopScope(canPop: isFinished)` and hooked to the header close button. Leaving an active match pauses the countdown timer and opens a `"Leave game?"` confirmation dialog (`Keep playing` resumes the timer; `Leave` resets the session and exits).
- **Question Packs editor (`QuestionPacksScreen`):** On phones, pressing Back while editing closes the editor pane first before leaving the screen.
- **No dead ends on deep links:** Every screen reachable via named routes (`GameSetupScreen`, `QuestionScreen`, `ResultsScreen`, `LeaderboardProfileScreen`, `QuestionPacksScreen`, and the guest sign-in gate) checks `Navigator.canPop()` and provides a Home action (`AppRouter.goHome`) whenever it is the root route, guaranteeing every screen can return to `/home`.
