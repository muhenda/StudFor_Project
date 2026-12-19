-- StudFor FULL database: schema + demo data. Import with:  psql -U studfor_app -d studfor -f studfor_full.sql
-- Demo logins (password Passw0rd!): admin@studfor.test / teacher@studfor.test / student@studfor.test
-- =====================================================================
-- StudFor  |  PostgreSQL schema (Milestone 2)
-- Run as the database owner:  psql -U postgres -d studfor -f 001_schema.sql
-- PostgreSQL stores METADATA only. File bytes live in SeaweedFS.
-- =====================================================================

-- ---------- Users & roles ----------
CREATE TABLE IF NOT EXISTS roles (
  id        SMALLSERIAL PRIMARY KEY,
  role_name VARCHAR(30) NOT NULL UNIQUE            -- student | teacher | admin
);

CREATE TABLE IF NOT EXISTS users (
  id            BIGSERIAL PRIMARY KEY,
  full_name     VARCHAR(120) NOT NULL,
  email         VARCHAR(190) NOT NULL UNIQUE,      -- unique constraint = no duplicate accounts
  password_hash TEXT NOT NULL,                     -- created with PHP password_hash(), never plain text
  status        VARCHAR(20) NOT NULL DEFAULT 'active',
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS user_roles (
  user_id BIGINT   NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  role_id SMALLINT NOT NULL REFERENCES roles(id) ON DELETE CASCADE,
  PRIMARY KEY (user_id, role_id)
);

-- Opaque bearer tokens. Only a SHA-256 hash is stored, so a DB leak cannot be replayed.
CREATE TABLE IF NOT EXISTS api_tokens (
  id         BIGSERIAL PRIMARY KEY,
  user_id    BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  token_hash CHAR(64) NOT NULL UNIQUE,
  expires_at TIMESTAMPTZ NOT NULL,
  revoked_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ---------- Catalogue ----------
CREATE TABLE IF NOT EXISTS subjects (
  id            BIGSERIAL PRIMARY KEY,
  name          VARCHAR(120) NOT NULL,
  level         VARCHAR(40)  NOT NULL,             -- e.g. "S4", "Year 1"
  syllabus_code VARCHAR(30),
  UNIQUE (name, level)
);

CREATE TABLE IF NOT EXISTS resources (
  id            BIGSERIAL PRIMARY KEY,
  title         VARCHAR(200) NOT NULL,
  description   TEXT,
  subject_id    BIGINT REFERENCES subjects(id) ON DELETE SET NULL,
  level         VARCHAR(40),
  resource_type VARCHAR(30) NOT NULL,              -- pdf | image | video | note
  storage_key   TEXT,                              -- SeaweedFS path / local key (NULL for text notes)
  original_name VARCHAR(255),
  mime_type     VARCHAR(100),
  size_bytes    BIGINT,
  body_text     TEXT,                              -- extracted/plain text, used by the AI tutor
  uploaded_by   BIGINT REFERENCES users(id) ON DELETE SET NULL,
  visibility    VARCHAR(20) NOT NULL DEFAULT 'private',  -- public | private | restricted
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (visibility IN ('public','private','restricted'))
);

-- Optional per-role / per-user restrictions for visibility = 'restricted'
CREATE TABLE IF NOT EXISTS resource_access (
  resource_id BIGINT NOT NULL REFERENCES resources(id) ON DELETE CASCADE,
  role_id     SMALLINT REFERENCES roles(id) ON DELETE CASCADE,
  user_id     BIGINT   REFERENCES users(id) ON DELETE CASCADE,
  CHECK (role_id IS NOT NULL OR user_id IS NOT NULL)
);

CREATE TABLE IF NOT EXISTS bookmarks (
  user_id     BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  resource_id BIGINT NOT NULL REFERENCES resources(id) ON DELETE CASCADE,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (user_id, resource_id)
);

-- ---------- Learning progress ----------
CREATE TABLE IF NOT EXISTS topics (
  id         BIGSERIAL PRIMARY KEY,
  subject_id BIGINT NOT NULL REFERENCES subjects(id) ON DELETE CASCADE,
  name       VARCHAR(150) NOT NULL
);

CREATE TABLE IF NOT EXISTS learning_progress (
  user_id    BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  subject_id BIGINT NOT NULL REFERENCES subjects(id) ON DELETE CASCADE,
  topic_id   BIGINT NOT NULL REFERENCES topics(id) ON DELETE CASCADE,
  status     VARCHAR(20) NOT NULL DEFAULT 'not_started',   -- not_started | in_progress | done
  score      SMALLINT CHECK (score BETWEEN 0 AND 100),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (user_id, topic_id)
);

-- ---------- AI tutor ----------
CREATE TABLE IF NOT EXISTS ai_conversations (
  id         BIGSERIAL PRIMARY KEY,
  user_id    BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  title      VARCHAR(160) NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS ai_messages (
  id              BIGSERIAL PRIMARY KEY,
  conversation_id BIGINT NOT NULL REFERENCES ai_conversations(id) ON DELETE CASCADE,
  role            VARCHAR(12) NOT NULL CHECK (role IN ('user','assistant')),
  content         TEXT NOT NULL,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ---------- Rate limiting & audit ----------
CREATE TABLE IF NOT EXISTS rate_limits (
  bucket     VARCHAR(120) NOT NULL,                -- e.g. "login:127.0.0.1"
  hit_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS audit_log (
  id         BIGSERIAL PRIMARY KEY,
  user_id    BIGINT REFERENCES users(id) ON DELETE SET NULL,
  action     VARCHAR(60) NOT NULL,
  detail     TEXT,
  ip         VARCHAR(45),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ---------- Indexes for frequent searches ----------
CREATE INDEX IF NOT EXISTS idx_resources_subject ON resources(subject_id);
CREATE INDEX IF NOT EXISTS idx_resources_level   ON resources(level);
CREATE INDEX IF NOT EXISTS idx_resources_type    ON resources(resource_type);
CREATE INDEX IF NOT EXISTS idx_resources_title   ON resources (LOWER(title));
CREATE INDEX IF NOT EXISTS idx_tokens_user       ON api_tokens(user_id);
CREATE INDEX IF NOT EXISTS idx_messages_conv     ON ai_messages(conversation_id);
CREATE INDEX IF NOT EXISTS idx_rate_bucket       ON rate_limits(bucket, hit_at);

-- =====================================================================
-- StudFor | demo seed data. Demo password for ALL demo users: Passw0rd!
-- (hash below is a bcrypt hash created with PHP password_hash())
-- =====================================================================
INSERT INTO roles (role_name) VALUES ('student'),('teacher'),('admin') ON CONFLICT DO NOTHING;

INSERT INTO users (full_name, email, password_hash) VALUES
 ('Admin User',   'admin@studfor.test',   '$2y$10$MRf.St8tmY7DEoPBjUsv7.4m6GuZDqtLrTDCYJxHrTolvP1ZTjSmq'),
 ('Grace Teacher','teacher@studfor.test', '$2y$10$MRf.St8tmY7DEoPBjUsv7.4m6GuZDqtLrTDCYJxHrTolvP1ZTjSmq'),
 ('Sam Student',  'student@studfor.test', '$2y$10$MRf.St8tmY7DEoPBjUsv7.4m6GuZDqtLrTDCYJxHrTolvP1ZTjSmq')
ON CONFLICT (email) DO NOTHING;

INSERT INTO user_roles (user_id, role_id)
SELECT u.id, r.id FROM users u JOIN roles r ON
  (u.email='admin@studfor.test'   AND r.role_name='admin') OR
  (u.email='teacher@studfor.test' AND r.role_name='teacher') OR
  (u.email='student@studfor.test' AND r.role_name='student')
ON CONFLICT DO NOTHING;

INSERT INTO subjects (name, level, syllabus_code) VALUES
 ('Computer Networks','Year 2','CN201'),
 ('Mathematics','S4','MATH-S4'),
 ('Physics','S4','PHY-S4'),
 ('Biology','S3','BIO-S3'),
 ('English Literature','S5','ENG-S5')
ON CONFLICT DO NOTHING;

INSERT INTO topics (subject_id, name)
SELECT s.id, t.name FROM subjects s JOIN (VALUES
 ('Computer Networks','OSI Model'),('Computer Networks','TCP/IP & Routing'),
 ('Mathematics','Quadratic Equations'),('Mathematics','Trigonometry'),
 ('Physics','Newton''s Laws'),('Physics','Electric Circuits'),
 ('Biology','Cell Structure'),('English Literature','Poetry Analysis')
) AS t(subj,name) ON s.name = t.subj;

INSERT INTO resources (title, description, subject_id, level, resource_type, body_text, uploaded_by, visibility)
SELECT x.title, x.descr, s.id, s.level, 'note', x.body, u.id, 'public'
FROM subjects s, users u, (VALUES
 ('Computer Networks','Computer Networks Study Notes','Summary of the OSI model and TCP/IP layers.',
  'The OSI model has seven layers: Physical, Data Link, Network, Transport, Session, Presentation, Application. TCP provides reliable ordered delivery, UDP is connectionless and faster. IP handles addressing and routing between networks.'),
 ('Mathematics','Solving Quadratic Equations','Factorising, completing the square and the quadratic formula.',
  'A quadratic equation has the form ax^2 + bx + c = 0. The quadratic formula is x = (-b ± sqrt(b^2 - 4ac)) / 2a. The discriminant b^2 - 4ac tells you how many real roots exist.'),
 ('Physics','Newton''s Three Laws','Inertia, F = ma and action-reaction pairs.',
  'First law: an object stays at rest or in uniform motion unless a net force acts. Second law: F = ma. Third law: every action has an equal and opposite reaction.'),
 ('Biology','The Animal Cell','Organelles and their functions.',
  'The nucleus stores DNA, mitochondria release energy through respiration, ribosomes make proteins, the cell membrane controls what enters and leaves.')
) AS x(subj,title,descr,body)
WHERE s.name = x.subj AND u.email='teacher@studfor.test';
