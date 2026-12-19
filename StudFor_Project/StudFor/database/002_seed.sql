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
