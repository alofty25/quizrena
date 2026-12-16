# Local Database

Quizrena keeps a local SQLite database (encrypted with SQLCipher) as the app's source of truth on the device. Every screen reads from it, so the app works offline. Firestore holds the shared copy (profiles, leaderboards, challenges, shared packs), and the app's own queues upload local changes when the connection returns.

- Full definitions: [`schema.sql`](schema.sql)
- Diagram source (dbdiagram.io): `schema.dbml`, image: `erd.png`

## Entity relationship diagram

```mermaid
erDiagram
  players ||--o{ question_packs : owns
  players |o--o{ match_participants : "plays as"
  categories ||--o{ cached_questions : groups
  categories |o--o{ pack_questions : tags
  categories |o--o{ matches : "setup filter"
  question_packs ||--o{ pack_questions : contains
  question_packs |o--o{ matches : "played in"
  matches ||--|{ match_participants : has
  match_participants ||--o{ match_answers : gives
  cached_questions |o--o{ match_answers : "answered in"
  pack_questions |o--o{ match_answers : "answered in"
  match_participants ||--o| pending_scores : "queued as"

  players {
    TEXT id PK "Firebase uid"
    TEXT nickname "NOCASE, 3-15 chars"
    INTEGER is_guest "0/1"
    INTEGER is_remote "0/1"
    INTEGER joined_at
  }
  categories {
    INTEGER id PK "Open Trivia DB id"
    TEXT name UK
    INTEGER last_updated
  }
  cached_questions {
    TEXT id PK "hash(question + answer)"
    TEXT type "multiple / boolean"
    INTEGER category_id FK
    TEXT difficulty
    TEXT question "decoded"
    TEXT correct_answer
    TEXT incorrect_answers "JSON array"
    INTEGER used_at "NULL = unused"
  }
  question_packs {
    TEXT id PK "UUID = Firestore id"
    TEXT owner_id FK
    TEXT title
    INTEGER is_shared "0/1"
    INTEGER last_updated
    INTEGER deleted_at "soft delete"
  }
  pack_questions {
    TEXT id PK "UUID"
    TEXT pack_id FK
    INTEGER position
    TEXT type
    INTEGER category_id FK "nullable"
    TEXT difficulty
    TEXT question
    TEXT correct_answer
    TEXT incorrect_answers "JSON array"
  }
  matches {
    TEXT id PK "UUID"
    TEXT mode "solo / pass_and_play / challenge"
    TEXT pack_id FK "nullable"
    TEXT challenge_id "Firestore id"
    INTEGER category_id FK "nullable"
    TEXT difficulty "nullable"
    INTEGER question_count "5-50"
    TEXT status "setup / playing / finished"
    INTEGER started_at
    INTEGER finished_at
    TEXT daily_date "YYYY-MM-DD"
  }
  match_participants {
    TEXT id PK "UUID"
    TEXT match_id FK
    TEXT player_id FK "NULL = pass-and-play friend"
    INTEGER seat "1-4"
    TEXT display_name
    INTEGER score
    INTEGER correct_count
    INTEGER best_streak
    INTEGER used_fifty_fifty "0/1"
    INTEGER used_skip "0/1"
  }
  match_answers {
    TEXT id PK "UUID"
    TEXT participant_id FK
    INTEGER question_number
    TEXT cached_question_id FK "XOR"
    TEXT pack_question_id FK "XOR"
    TEXT chosen_answer "NULL = skipped / timeout"
    INTEGER is_correct "0/1"
    INTEGER time_taken_ms
  }
  pending_scores {
    TEXT participant_id PK "FK, = Firestore id"
    TEXT week_key "ISO week, UTC"
    TEXT status "pending / failed / submitted"
    INTEGER attempts
    INTEGER created_at
    INTEGER last_attempt_at
    TEXT last_error
  }
  pending_changes {
    TEXT id PK "UUID"
    TEXT entity_type "pack / challenge"
    TEXT entity_id "no FK"
    TEXT operation "create / update / delete"
    TEXT status
    INTEGER attempts
    INTEGER created_at
    INTEGER last_attempt_at
    TEXT last_error
  }
```

## Conventions

- **Types.** SQLite has five storage classes (NULL, INTEGER, REAL, TEXT, BLOB). Booleans are `INTEGER` 0/1 with a `CHECK`. Timestamps are `INTEGER` Unix milliseconds, which map directly to Dart's `DateTime`.
- **Ids.** Rows that sync use the same id as their Firestore document: players use the Firebase uid, and packs, matches and participants use a UUID generated on the phone. Cached API questions use a hash of the question text and correct answer, since the API provides no id.
- **Foreign keys.** SQLite ignores foreign keys unless `PRAGMA foreign_keys = ON` is run on every connection (in sqflite's `onConfigure`). Rows referenced by history are never deleted, so most foreign keys use `ON DELETE NO ACTION`. Only a pack's questions and a match's participants and answers cascade.
- **Decoding.** Questions are requested from the API in an encoded format and decoded in the model layer, so the database only stores plain text.

## Tables

| Table | Holds | Notes |
| --- | --- | --- |
| players | Local users (registered and anonymous guests) and remote players (pack owners, challengers) | Pass-and-play friends are not stored here. Guests and remote players are excluded from the nickname unique index. |
| categories | Cached Open Trivia DB category list | Refreshed when online and `last_updated` is older than the refresh interval. |
| cached_questions | API questions, plus questions received in challenges | Inserted with `INSERT OR IGNORE`, so the same question is never stored twice. |
| question_packs | Custom packs, own and downloaded | Title is unique per owner and shown as "Title by nickname". Soft-deleted via `deleted_at`. |
| pack_questions | Questions inside a pack, in `position` order | Same answer format as cached_questions, so the game treats both alike. |
| matches | One game: mode, settings, state and timing | `mode` says who plays; `pack_id` set means the questions come from a pack. |
| match_participants | One seat in a match (solo = 1, pass-and-play = 2 to 4) | Holds the score, answer streak and lifelines used. `correct_count` is a deliberate denormalisation of match_answers for fast accuracy charts. |
| match_answers | One answer per question per participant | Points to exactly one question source (cached or pack). Keeps question order, which challenges replay. |
| pending_scores | Queue of scores to upload to the leaderboards or to a challenge | One row per participant score. |
| pending_changes | Queue of every other upload (shared packs, sent challenges) | One row per entity, so repeated offline edits produce one upload. |

## Constraints and validation

| Rule (source) | Where it is enforced |
| --- | --- |
| Nickname 3-15 characters and unique | `CHECK` on length, `COLLATE NOCASE`, partial unique index for local registered players. Global uniqueness: Firestore `nicknames/{nickname}` document created in a transaction at registration. |
| Unique player names in pass-and-play | `UNIQUE (match_id, display_name)` on match_participants (case-insensitive). |
| 5-50 questions | `CHECK (question_count BETWEEN 5 AND 50)` on matches. A pack must have 5-50 questions to be saved, checked in the pack editor view-model (SQLite cannot check across rows). |
| Custom question: text, non-empty options, exactly one correct answer | `CHECK` on non-empty question and correct answer. Four different options and the option count are checked in the pack editor view-model. |
| Game states setup, playing, finished | `CHECK` on matches.status. |
| A challenge match has a challenge and no pack | Two `CHECK`s on matches. |
| Each answer has exactly one question source | `CHECK ((cached_question_id IS NULL) <> (pack_question_id IS NULL))`. |

## Indexes

Each index serves a specific screen or background job.

| Index | Query | Used by |
| --- | --- | --- |
| `idx_cached_questions_rotation (category_id, used_at)` | Next unused cached questions of a category; check whether a category is used up and reset it | Question screen (offline play) |
| `idx_players_nickname_local_registered (nickname) WHERE is_guest = 0 AND is_remote = 0` | Nickname taken on this device? | Registration, Profile settings |
| `idx_question_packs_owner_title (owner_id, title) WHERE deleted_at IS NULL` unique | A player's packs; unique title per owner among packs that are not deleted | Question Packs |
| `idx_pack_questions_order (pack_id, position)` unique | A pack's questions in order | Question Packs editor, custom pack game |
| `idx_matches_history (status, finished_at)` | Finished matches, newest first | Leaderboards & Profile (match history) |
| `idx_matches_daily (daily_date)` | Was today's daily challenge played? Daily streak | Home, streak reminder notification |
| `idx_matches_pack (pack_id)` | Has this pack been played? | Pack delete (blocks hard delete) |
| `idx_matches_challenge (challenge_id, status)` | Has this player already finished this challenge? | Saving a challenge match |
| `idx_participants_seat (match_id, seat)` unique | Players of a match in turn order | Pass-and-play turns, Results |
| `idx_participants_name (match_id, display_name)` unique | Unique names within a match | Game Setup validation |
| `idx_participants_player (player_id)` | A player's matches and accuracy by mode | Leaderboards & Profile (history, accuracy charts) |
| `idx_answers_order (participant_id, question_number)` unique | A participant's answers in order | Results & Review |
| `idx_pending_scores_queue (status, created_at)` | Scores not yet submitted, oldest first | Sync worker, connection status indicator |
| `idx_pending_changes_entity (entity_type, entity_id)` unique | One queued change per entity | Queue merge |
| `idx_pending_changes_queue (status, created_at)` | Changes not yet submitted, oldest first | Sync worker, connection status indicator |

## Offline rotation

Offline play must not repeat cached questions until all cached questions of a category have been used.

1. Pick questions with `category_id = ? AND used_at IS NULL`.
2. When a question is played, set `used_at` to the current time.
3. When no unused question is left in that category, reset it with `UPDATE cached_questions SET used_at = NULL WHERE category_id = ?`.

## Conflict strategy

| Conflict (spec) | Strategy |
| --- | --- |
| A score upload retried after a lost connection must not count twice | The score's Firestore document id is the `participant_id`, which is the primary key of pending_scores. A retry writes the same document again (an idempotent write) instead of adding a new one, and a score cannot be queued twice locally. |
| A player attempts the same challenge more than once: only the first completed attempt counts | Locally, the transaction that saves the match first looks for a finished attempt by the same player and, if there is one, saves nothing. In Firestore, the result is stored at `challenges/{id}/results/{uid}`, and the upload creates that document only if it does not exist. Security rules should allow creating it but never updating it. |
| Keep each player's best weekly score | Each score carries a `week_key` (ISO week computed in UTC on every device). The upload updates `weekly_scores/{week_key}_{uid}` in a Firestore transaction only when the new score is higher. |
| A shared pack edited on two devices | `last_updated` decides: the newer version wins. |

### Why these strategies

- **The phone makes the id.** The app cannot know whether an upload without an answer arrived. With a fixed document id it does not need to know: sending again finds the same document. Ids made by the server would need a search for duplicates.
- **First attempt wins, instead of last write wins.** A player who could replay a challenge would already know the questions, so a later attempt must not replace the first.
- **Keep the higher score in a transaction.** Reading the best score and then writing it in two steps could lose a score when two phones upload together. Firestore runs a transaction again if the data changed in between.
- **No server code.** The project must stay on the free Spark plan without Cloud Functions, so the rules run in the app's transactions and should be protected by security rules.

### Limits

- If a player finishes the same challenge offline on two phones, the attempt that is uploaded first counts. The finish times are not compared, because a phone's clock can be changed.
- Challenge results are not added to the global and weekly leaderboards.

Version 2 of the database replaced the unique index `idx_matches_challenge_finished`. It allowed one finished attempt per phone, so a second account on the same phone could not finish a challenge.

## Offline queue and sync

Changes made offline are written to SQLite and added to the app's own queue. A sync worker uploads them when the connection returns. Firestore's built-in offline cache is not relied on.

- **pending_scores** holds leaderboard scores and challenge results. A match with a `challenge_id` is uploaded to its challenge, every other one to the leaderboards. **pending_changes** holds everything else: shared packs (`entity_type = 'pack'`) and challenges sent while offline (`entity_type = 'challenge'`, `entity_id` = the match id).
- **Status flow:** `pending` → `submitted`, or `pending` → `failed` → (retry) → `submitted`. Each attempt increments `attempts` and records `last_attempt_at` and `last_error`, so retries can be spaced out.
- **Retries:** the wait after a failed attempt is 30 seconds and doubles up to 15 minutes, with no attempt limit. A returning connection or a tap on the status banner retries at once. A connection error stops the run; any other error only skips that score.
- **When it runs:** app start, resume, login, reconnect and after a finished match. The database is closed in the background, so nothing is uploaded there.
- **Firestore documents:** `scores/{participant_id}` and `weekly_scores/{week_key}_{uid}`, written together in one transaction. A score that already exists is left as it is.
- **Merging (pending_changes, one row per entity):**
  - create, then update → stays create (the latest version is uploaded)
  - update, then update → stays update
  - any operation, then delete → becomes delete
  - create, then delete before the first upload → the queue row is removed, since Firestore never knew about the pack
  - every merge resets the status to `pending`
- **What is uploaded:** only data of the signed-in registered player. Guest scores and scores of other accounts on the phone stay in pending_scores and are not counted as waiting. Shared packs are queued only when `is_shared = 1`. Pass-and-play friends (`player_id IS NULL`) are never uploaded.

## Guest accounts

- A guest signs in with Firebase anonymous auth and gets a real uid, stored with `is_guest = 1`. Guest data is not uploaded.
- **Guest registers:** the anonymous account is linked to the new credentials (`linkWithCredential`), so the uid stays the same. `is_guest` becomes 0, and all of the guest's finished matches are added to pending_scores.
- **Guest logs into an existing account:** the uid changes, so the guest's participants are moved to the account's uid, then their finished matches are queued the same way.

## Encryption

The database file is encrypted with SQLCipher (`sqflite_sqlcipher`), so its contents are unreadable at rest, including whenever the app is inactive. The key is generated on first launch and kept in the platform keystore through `flutter_secure_storage`. The app also closes the database when it moves to the background and reopens it on resume.

## Kept outside SQLite

- Theme choice and similar settings: `shared_preferences`.
- Open Trivia DB session token: secure storage, managed by the token interceptor.
- Leaderboards and challenge lists are read live from Firestore, so they are only available online.
