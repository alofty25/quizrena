-- Quizrena local database schema (SQLite / SQLCipher)
-- Timestamps are Unix epoch milliseconds (INTEGER). Booleans are INTEGER 0/1.
-- Foreign keys are OFF by default in SQLite: run on every connection (sqflite onConfigure):
--   PRAGMA foreign_keys = ON;

-- ---------------------------------------------------------------------------
-- players: local users (Firebase uid, incl. anonymous guests) and remote players
-- (owners of downloaded packs, challengers). Pass-and-play friends are not stored here.
-- ---------------------------------------------------------------------------
CREATE TABLE players (
  id         TEXT    PRIMARY KEY,                                   -- Firebase uid
  nickname   TEXT    NOT NULL COLLATE NOCASE
                     CHECK (length(nickname) BETWEEN 3 AND 15),
  is_guest   INTEGER NOT NULL DEFAULT 1 CHECK (is_guest IN (0, 1)),  -- anonymous, not registered yet
  is_remote  INTEGER NOT NULL DEFAULT 0 CHECK (is_remote IN (0, 1)), -- another player, never a local user
  joined_at  INTEGER NOT NULL,
  CHECK (NOT (is_guest = 1 AND is_remote = 1))
);

-- Registered local players have unique nicknames on this device
-- (global uniqueness is enforced in Firestore at registration).
CREATE UNIQUE INDEX idx_players_nickname_local_registered
  ON players (nickname)
  WHERE is_guest = 0 AND is_remote = 0;

-- ---------------------------------------------------------------------------
-- categories: cached Open Trivia DB category list
-- ---------------------------------------------------------------------------
CREATE TABLE categories (
  id            INTEGER PRIMARY KEY,          -- Open Trivia DB category id
  name          TEXT    NOT NULL UNIQUE,
  last_updated  INTEGER NOT NULL              -- refresh the list when older than N days
);

-- ---------------------------------------------------------------------------
-- cached_questions: questions fetched from the API (and received in challenges),
-- stored decoded. id = hash(question + correct_answer); insert with INSERT OR IGNORE.
-- ---------------------------------------------------------------------------
CREATE TABLE cached_questions (
  id                 TEXT    PRIMARY KEY,
  type               TEXT    NOT NULL CHECK (type IN ('multiple', 'boolean')),
  category_id        INTEGER NOT NULL REFERENCES categories (id) ON DELETE NO ACTION,
  difficulty         TEXT    NOT NULL CHECK (difficulty IN ('easy', 'medium', 'hard')),
  question           TEXT    NOT NULL,
  correct_answer     TEXT    NOT NULL,
  incorrect_answers  TEXT    NOT NULL,      -- JSON array: 3 items (multiple) or 1 (boolean)
  used_at            INTEGER                -- NULL = not played offline yet
);

-- Offline rotation: next unused question of a category, and the category reset.
CREATE INDEX idx_cached_questions_rotation
  ON cached_questions (category_id, used_at);

-- ---------------------------------------------------------------------------
-- question_packs: custom packs, own or downloaded.
-- A pack needs 5-50 questions to be saved (checked in the pack editor view-model).
-- A pack that has been played is never hard-deleted.
-- ---------------------------------------------------------------------------
CREATE TABLE question_packs (
  id            TEXT    PRIMARY KEY,                                -- UUID = Firestore document id
  owner_id      TEXT    NOT NULL REFERENCES players (id) ON DELETE NO ACTION,
  title         TEXT    NOT NULL,
  is_shared     INTEGER NOT NULL DEFAULT 0 CHECK (is_shared IN (0, 1)),
  last_updated  INTEGER NOT NULL,                                   -- newer wins; bumped on question edits
  deleted_at    INTEGER                                             -- soft delete
);

-- Unique title per owner among packs that are not deleted, so a soft-deleted
-- pack's title can be reused; also serves the "my packs" list.
CREATE UNIQUE INDEX idx_question_packs_owner_title
  ON question_packs (owner_id, title)
  WHERE deleted_at IS NULL;

-- ---------------------------------------------------------------------------
-- pack_questions: custom questions inside a pack, in order.
-- ---------------------------------------------------------------------------
CREATE TABLE pack_questions (
  id                 TEXT    PRIMARY KEY,                           -- UUID
  pack_id            TEXT    NOT NULL REFERENCES question_packs (id) ON DELETE CASCADE,
  position           INTEGER NOT NULL,
  type               TEXT    NOT NULL CHECK (type IN ('multiple', 'boolean')),
  category_id        INTEGER REFERENCES categories (id) ON DELETE NO ACTION,  -- NULL = no category
  difficulty         TEXT    NOT NULL DEFAULT 'medium'
                             CHECK (difficulty IN ('easy', 'medium', 'hard')),
  question           TEXT    NOT NULL CHECK (length(trim(question)) > 0),
  correct_answer     TEXT    NOT NULL CHECK (length(trim(correct_answer)) > 0),
  incorrect_answers  TEXT    NOT NULL       -- JSON array: 3 items (multiple) or 1 (boolean)
);

-- Load a pack's questions in order.
CREATE UNIQUE INDEX idx_pack_questions_order
  ON pack_questions (pack_id, position);

-- ---------------------------------------------------------------------------
-- matches: one game. mode = who plays; pack_id set = custom pack questions.
-- ---------------------------------------------------------------------------
CREATE TABLE matches (
  id              TEXT    PRIMARY KEY,                              -- UUID
  mode            TEXT    NOT NULL CHECK (mode IN ('solo', 'pass_and_play', 'challenge')),
  pack_id         TEXT    REFERENCES question_packs (id) ON DELETE NO ACTION,
  challenge_id    TEXT,                                             -- Firestore challenge document id
  category_id     INTEGER REFERENCES categories (id) ON DELETE NO ACTION,  -- NULL = any / pack
  difficulty      TEXT    CHECK (difficulty IN ('easy', 'medium', 'hard')),  -- NULL = any
  question_count  INTEGER NOT NULL CHECK (question_count BETWEEN 5 AND 50),
  status          TEXT    NOT NULL DEFAULT 'setup'
                          CHECK (status IN ('setup', 'playing', 'finished')),
  started_at      INTEGER NOT NULL,
  finished_at     INTEGER,                                          -- NULL until finished
  daily_date      TEXT,                                             -- 'YYYY-MM-DD' for the daily challenge
  CHECK ((mode = 'challenge') = (challenge_id IS NOT NULL)),
  CHECK (NOT (mode = 'challenge' AND pack_id IS NOT NULL))
);

-- Match history: finished matches, newest first.
CREATE INDEX idx_matches_history
  ON matches (status, finished_at);

-- Home: was today's daily challenge played? Daily streak.
CREATE INDEX idx_matches_daily
  ON matches (daily_date);

-- Has this pack been played? (blocks hard delete)
CREATE INDEX idx_matches_pack
  ON matches (pack_id);

-- Has this player finished this challenge? Only the first completed attempt
-- of each player counts, checked by the app when a match is saved.
CREATE INDEX idx_matches_challenge
  ON matches (challenge_id, status);

-- ---------------------------------------------------------------------------
-- match_participants: one seat in a match (solo = 1, pass-and-play = 2-4).
-- ---------------------------------------------------------------------------
CREATE TABLE match_participants (
  id                TEXT    PRIMARY KEY,                            -- UUID
  match_id          TEXT    NOT NULL REFERENCES matches (id) ON DELETE CASCADE,
  player_id         TEXT    REFERENCES players (id) ON DELETE NO ACTION,  -- NULL = pass-and-play friend
  seat              INTEGER NOT NULL CHECK (seat BETWEEN 1 AND 4),
  display_name      TEXT    NOT NULL COLLATE NOCASE,
  score             INTEGER NOT NULL DEFAULT 0,
  correct_count     INTEGER NOT NULL DEFAULT 0,                     -- denormalised for accuracy charts
  best_streak       INTEGER NOT NULL DEFAULT 0,
  used_fifty_fifty  INTEGER NOT NULL DEFAULT 0 CHECK (used_fifty_fifty IN (0, 1)),
  used_skip         INTEGER NOT NULL DEFAULT 0 CHECK (used_skip IN (0, 1))
);

CREATE UNIQUE INDEX idx_participants_seat
  ON match_participants (match_id, seat);

-- Spec: unique player names in pass-and-play.
CREATE UNIQUE INDEX idx_participants_name
  ON match_participants (match_id, display_name);

-- Profile: match history and accuracy per player.
CREATE INDEX idx_participants_player
  ON match_participants (player_id);

-- ---------------------------------------------------------------------------
-- match_answers: one answer per question per participant.
-- ---------------------------------------------------------------------------
CREATE TABLE match_answers (
  id                  TEXT    PRIMARY KEY,                          -- UUID
  participant_id      TEXT    NOT NULL REFERENCES match_participants (id) ON DELETE CASCADE,
  question_number     INTEGER NOT NULL CHECK (question_number >= 1),
  cached_question_id  TEXT    REFERENCES cached_questions (id) ON DELETE NO ACTION,
  pack_question_id    TEXT    REFERENCES pack_questions (id) ON DELETE NO ACTION,
  chosen_answer       TEXT,                                         -- NULL = skipped or time ran out
  is_correct          INTEGER NOT NULL DEFAULT 0 CHECK (is_correct IN (0, 1)),
  time_taken_ms       INTEGER NOT NULL CHECK (time_taken_ms >= 0),
  CHECK ((cached_question_id IS NULL) <> (pack_question_id IS NULL))  -- exactly one source
);

-- Results & Review: a participant's answers in order.
CREATE UNIQUE INDEX idx_answers_order
  ON match_answers (participant_id, question_number);

-- ---------------------------------------------------------------------------
-- pending_scores: offline queue of scores to upload to the leaderboards.
-- participant_id is also the Firestore document id, so a retry overwrites.
-- ---------------------------------------------------------------------------
CREATE TABLE pending_scores (
  participant_id   TEXT    PRIMARY KEY REFERENCES match_participants (id) ON DELETE NO ACTION,
  week_key         TEXT    NOT NULL,                                -- ISO week in UTC, e.g. '2026-W49'
  status           TEXT    NOT NULL DEFAULT 'pending'
                           CHECK (status IN ('pending', 'failed', 'submitted')),
  attempts         INTEGER NOT NULL DEFAULT 0,
  created_at       INTEGER NOT NULL,
  last_attempt_at  INTEGER,
  last_error       TEXT
);

-- Sync worker: rows not yet submitted, oldest first.
CREATE INDEX idx_pending_scores_queue
  ON pending_scores (status, created_at);

-- ---------------------------------------------------------------------------
-- pending_changes: offline queue for every other upload (shared packs, sent challenges).
-- One row per entity: repeated edits merge into one upload.
-- ---------------------------------------------------------------------------
CREATE TABLE pending_changes (
  id               TEXT    PRIMARY KEY,                             -- UUID
  entity_type      TEXT    NOT NULL CHECK (entity_type IN ('pack', 'challenge')),
  entity_id        TEXT    NOT NULL,          -- question_packs.id or matches.id (no FK: polymorphic)
  operation        TEXT    NOT NULL CHECK (operation IN ('create', 'update', 'delete')),
  status           TEXT    NOT NULL DEFAULT 'pending'
                           CHECK (status IN ('pending', 'failed', 'submitted')),
  attempts         INTEGER NOT NULL DEFAULT 0,
  created_at       INTEGER NOT NULL,
  last_attempt_at  INTEGER,
  last_error       TEXT
);

CREATE UNIQUE INDEX idx_pending_changes_entity
  ON pending_changes (entity_type, entity_id);

-- Sync worker: rows not yet submitted, oldest first.
CREATE INDEX idx_pending_changes_queue
  ON pending_changes (status, created_at);
