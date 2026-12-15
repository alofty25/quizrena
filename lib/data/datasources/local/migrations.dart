/// Schema changes, one list of SQL statements per database version.
///
/// `docs/schema.sql` shows the result of all versions. Never edit a version
/// that has shipped: add the next version with ALTER/CREATE statements, so
/// existing installs upgrade without losing data.
const Map<int, List<String>> migrations = <int, List<String>>{
  1: _version1,
  2: _version2,
};

/// One finished attempt per challenge and player, instead of per phone: two
/// accounts on one phone can play the same challenge. The player is in
/// another table, which a unique index cannot check, so MatchRepository
/// checks it in the transaction that saves the match.
const List<String> _version2 = <String>[
  'DROP INDEX idx_matches_challenge_finished',
  'CREATE INDEX idx_matches_challenge ON matches (challenge_id, status)',
];

const List<String> _version1 = <String>[
  // players: local users (incl. anonymous guests) and remote players
  '''
  CREATE TABLE players (
    id         TEXT    PRIMARY KEY,
    nickname   TEXT    NOT NULL COLLATE NOCASE
                       CHECK (length(nickname) BETWEEN 3 AND 15),
    is_guest   INTEGER NOT NULL DEFAULT 1 CHECK (is_guest IN (0, 1)),
    is_remote  INTEGER NOT NULL DEFAULT 0 CHECK (is_remote IN (0, 1)),
    joined_at  INTEGER NOT NULL,
    CHECK (NOT (is_guest = 1 AND is_remote = 1))
  )
  ''',
  '''
  CREATE UNIQUE INDEX idx_players_nickname_local_registered
    ON players (nickname)
    WHERE is_guest = 0 AND is_remote = 0
  ''',

  // categories: cached Open Trivia DB category list
  '''
  CREATE TABLE categories (
    id            INTEGER PRIMARY KEY,
    name          TEXT    NOT NULL UNIQUE,
    last_updated  INTEGER NOT NULL
  )
  ''',

  // cached_questions: API questions, stored decoded
  '''
  CREATE TABLE cached_questions (
    id                 TEXT    PRIMARY KEY,
    type               TEXT    NOT NULL CHECK (type IN ('multiple', 'boolean')),
    category_id        INTEGER NOT NULL REFERENCES categories (id) ON DELETE NO ACTION,
    difficulty         TEXT    NOT NULL CHECK (difficulty IN ('easy', 'medium', 'hard')),
    question           TEXT    NOT NULL,
    correct_answer     TEXT    NOT NULL,
    incorrect_answers  TEXT    NOT NULL,
    used_at            INTEGER
  )
  ''',
  '''
  CREATE INDEX idx_cached_questions_rotation
    ON cached_questions (category_id, used_at)
  ''',

  // question_packs: custom packs, own or downloaded
  '''
  CREATE TABLE question_packs (
    id            TEXT    PRIMARY KEY,
    owner_id      TEXT    NOT NULL REFERENCES players (id) ON DELETE NO ACTION,
    title         TEXT    NOT NULL,
    is_shared     INTEGER NOT NULL DEFAULT 0 CHECK (is_shared IN (0, 1)),
    last_updated  INTEGER NOT NULL,
    deleted_at    INTEGER
  )
  ''',
  '''
  CREATE UNIQUE INDEX idx_question_packs_owner_title
    ON question_packs (owner_id, title)
    WHERE deleted_at IS NULL
  ''',

  // pack_questions: questions inside a pack, in order
  '''
  CREATE TABLE pack_questions (
    id                 TEXT    PRIMARY KEY,
    pack_id            TEXT    NOT NULL REFERENCES question_packs (id) ON DELETE CASCADE,
    position           INTEGER NOT NULL,
    type               TEXT    NOT NULL CHECK (type IN ('multiple', 'boolean')),
    category_id        INTEGER REFERENCES categories (id) ON DELETE NO ACTION,
    difficulty         TEXT    NOT NULL DEFAULT 'medium'
                               CHECK (difficulty IN ('easy', 'medium', 'hard')),
    question           TEXT    NOT NULL CHECK (length(trim(question)) > 0),
    correct_answer     TEXT    NOT NULL CHECK (length(trim(correct_answer)) > 0),
    incorrect_answers  TEXT    NOT NULL
  )
  ''',
  '''
  CREATE UNIQUE INDEX idx_pack_questions_order
    ON pack_questions (pack_id, position)
  ''',

  // matches: one game
  '''
  CREATE TABLE matches (
    id              TEXT    PRIMARY KEY,
    mode            TEXT    NOT NULL CHECK (mode IN ('solo', 'pass_and_play', 'challenge')),
    pack_id         TEXT    REFERENCES question_packs (id) ON DELETE NO ACTION,
    challenge_id    TEXT,
    category_id     INTEGER REFERENCES categories (id) ON DELETE NO ACTION,
    difficulty      TEXT    CHECK (difficulty IN ('easy', 'medium', 'hard')),
    question_count  INTEGER NOT NULL CHECK (question_count BETWEEN 5 AND 50),
    status          TEXT    NOT NULL DEFAULT 'setup'
                            CHECK (status IN ('setup', 'playing', 'finished')),
    started_at      INTEGER NOT NULL,
    finished_at     INTEGER,
    daily_date      TEXT,
    CHECK ((mode = 'challenge') = (challenge_id IS NOT NULL)),
    CHECK (NOT (mode = 'challenge' AND pack_id IS NOT NULL))
  )
  ''',
  'CREATE INDEX idx_matches_history ON matches (status, finished_at)',
  'CREATE INDEX idx_matches_daily ON matches (daily_date)',
  'CREATE INDEX idx_matches_pack ON matches (pack_id)',
  '''
  CREATE UNIQUE INDEX idx_matches_challenge_finished
    ON matches (challenge_id)
    WHERE status = 'finished'
  ''',

  // match_participants: one seat in a match
  '''
  CREATE TABLE match_participants (
    id                TEXT    PRIMARY KEY,
    match_id          TEXT    NOT NULL REFERENCES matches (id) ON DELETE CASCADE,
    player_id         TEXT    REFERENCES players (id) ON DELETE NO ACTION,
    seat              INTEGER NOT NULL CHECK (seat BETWEEN 1 AND 4),
    display_name      TEXT    NOT NULL COLLATE NOCASE,
    score             INTEGER NOT NULL DEFAULT 0,
    correct_count     INTEGER NOT NULL DEFAULT 0,
    best_streak       INTEGER NOT NULL DEFAULT 0,
    used_fifty_fifty  INTEGER NOT NULL DEFAULT 0 CHECK (used_fifty_fifty IN (0, 1)),
    used_skip         INTEGER NOT NULL DEFAULT 0 CHECK (used_skip IN (0, 1))
  )
  ''',
  '''
  CREATE UNIQUE INDEX idx_participants_seat
    ON match_participants (match_id, seat)
  ''',
  '''
  CREATE UNIQUE INDEX idx_participants_name
    ON match_participants (match_id, display_name)
  ''',
  '''
  CREATE INDEX idx_participants_player
    ON match_participants (player_id)
  ''',

  // match_answers: one answer per question per participant
  '''
  CREATE TABLE match_answers (
    id                  TEXT    PRIMARY KEY,
    participant_id      TEXT    NOT NULL REFERENCES match_participants (id) ON DELETE CASCADE,
    question_number     INTEGER NOT NULL CHECK (question_number >= 1),
    cached_question_id  TEXT    REFERENCES cached_questions (id) ON DELETE NO ACTION,
    pack_question_id    TEXT    REFERENCES pack_questions (id) ON DELETE NO ACTION,
    chosen_answer       TEXT,
    is_correct          INTEGER NOT NULL DEFAULT 0 CHECK (is_correct IN (0, 1)),
    time_taken_ms       INTEGER NOT NULL CHECK (time_taken_ms >= 0),
    CHECK ((cached_question_id IS NULL) <> (pack_question_id IS NULL))
  )
  ''',
  '''
  CREATE UNIQUE INDEX idx_answers_order
    ON match_answers (participant_id, question_number)
  ''',

  // pending_scores: offline queue of leaderboard scores
  '''
  CREATE TABLE pending_scores (
    participant_id   TEXT    PRIMARY KEY REFERENCES match_participants (id) ON DELETE NO ACTION,
    week_key         TEXT    NOT NULL,
    status           TEXT    NOT NULL DEFAULT 'pending'
                             CHECK (status IN ('pending', 'failed', 'submitted')),
    attempts         INTEGER NOT NULL DEFAULT 0,
    created_at       INTEGER NOT NULL,
    last_attempt_at  INTEGER,
    last_error       TEXT
  )
  ''',
  '''
  CREATE INDEX idx_pending_scores_queue
    ON pending_scores (status, created_at)
  ''',

  // pending_changes: offline queue for shared packs and sent challenges
  '''
  CREATE TABLE pending_changes (
    id               TEXT    PRIMARY KEY,
    entity_type      TEXT    NOT NULL CHECK (entity_type IN ('pack', 'challenge')),
    entity_id        TEXT    NOT NULL,
    operation        TEXT    NOT NULL CHECK (operation IN ('create', 'update', 'delete')),
    status           TEXT    NOT NULL DEFAULT 'pending'
                             CHECK (status IN ('pending', 'failed', 'submitted')),
    attempts         INTEGER NOT NULL DEFAULT 0,
    created_at       INTEGER NOT NULL,
    last_attempt_at  INTEGER,
    last_error       TEXT
  )
  ''',
  '''
  CREATE UNIQUE INDEX idx_pending_changes_entity
    ON pending_changes (entity_type, entity_id)
  ''',
  '''
  CREATE INDEX idx_pending_changes_queue
    ON pending_changes (status, created_at)
  ''',
];
