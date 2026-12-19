# StudFor — Flutter Desktop + PHP REST API + PostgreSQL + SeaweedFS + AI tutor

A complete, working implementation of the **StudFor Architecture Connection Guide**:

```
Flutter Desktop  ──HTTPS/JSON──▶  PHP 8.3 REST API  ──▶  PostgreSQL   (records, permissions, chat history)
 (desktop_app)                     (api, Apache)     ──▶  SeaweedFS    (file bytes)
                                                     ──▶  AI service   (mock / Ollama / hosted)
```
**Golden rule from the guide:** Flutter talks only to PHP. PHP is the only thing that touches the database, file storage and the AI model.

## What you get

| Folder | Contents |
|---|---|
| `api/` | PHP 8.3 REST API. No Composer needed. Fully commented source. |
| `database/` | `studfor_full.sql` (schema + demo data in one file), the same split into `001_schema.sql` / `002_seed.sql`, and setup scripts. |
| `desktop_app/` | Flutter Windows desktop app (login, dashboard, resource library, upload, AI tutor). |
| `storage/` | SeaweedFS launcher for development. |
| `ai_service/` | How to switch the AI between mock, Ollama and a hosted model. |
| `docs/API_REFERENCE.md` | Every endpoint. |

### Demo accounts (password `Passw0rd!`)
`student@studfor.test` · `teacher@studfor.test` · `admin@studfor.test`

---

## Quick start (Windows)

You need: **PHP 8.3** (with `pdo_pgsql`, `curl`, `fileinfo`, `mbstring`, `openssl` enabled in `php.ini`), **PostgreSQL 14+**, and **Flutter** (with the Windows desktop toolchain — run `flutter doctor`).

**1. Database** (PowerShell, in `database\`)
```powershell
.\setup_database.ps1
```
It creates the `studfor_app` account and `studfor` database, then loads `studfor_full.sql`.
*Prefer manual?* Create the DB and run `psql -U studfor_app -d studfor -f studfor_full.sql`.

**2. API** (in `api\`) — `api\.env` is already configured for local development (local file storage + offline mock AI), so it works with no extra services:
```bat
start_api.bat
```
Open <http://127.0.0.1:8080/api/v1/health> → you should see `"status":"healthy"`.
If you changed the database password in step 1, put the same value in `api\.env` (`DB_PASS`).

**3. Desktop app** (in `desktop_app\`)
```bat
flutter create . --platforms=windows
flutter pub get
flutter run -d windows
```
`flutter create .` only adds the missing Windows runner; it keeps the existing `lib/` and `pubspec.yaml`.
Sign in with **Fill demo student login**.

> `flutter_secure_storage` on Windows needs the Visual Studio "Desktop development with C++" workload (also required by Flutter Windows itself).

That's the whole system running. Steps 4–5 are optional upgrades.

**4. (Optional) Real file storage with SeaweedFS** — download `weed.exe` from the SeaweedFS releases page into `storage\`, run `storage\start_seaweedfs.bat`, then in `api\.env` set `STORAGE_DRIVER=seaweedfs` and restart the API. Check `/api/v1/health` shows `"storage":"seaweedfs"`.

**5. (Optional) Real AI** — see `ai_service\README.md` (Ollama in 3 steps).

---

## Using the app

* **Home** – stats, system status (database / storage / AI), newest resources.
* **Resources** – search (debounced), filter by subject/type, "Saved only", pagination. Click a card to read notes, **Download & open** files, save, or **Ask AI tutor** about it.
* **Add resource** – upload a PDF/PNG/JPG/MP4/TXT or write a note. Students can add *private* items; teachers/admins can share with *everyone*.
* **AI Tutor** – chat history on the left; the tutor automatically uses study material you are allowed to read, and shows its sources.

## Configuration (`api\.env`)

| Key | Meaning |
|---|---|
| `DB_*` | PostgreSQL connection (use the non-superuser `studfor_app`). |
| `TOKEN_TTL_HOURS` | Login lifetime (default 12). |
| `STORAGE_DRIVER` | `local` (dev fallback, `api/storage_data`) or `seaweedfs`. |
| `SEAWEED_FILER_URL` | Filer HTTP address, keep private. |
| `MAX_UPLOAD_MB` | Upload limit (also check PHP's `upload_max_filesize` and `post_max_size` in `php.ini`, defaults are small). |
| `AI_DRIVER` / `AI_ENDPOINT` / `AI_MODEL` / `AI_API_KEY` | AI provider (`mock`, `ollama`, `openai`). |
| `RATE_*` | Rate limits for login, uploads, AI. |

Flutter's API address is `http://127.0.0.1:8080` by default. Change it without editing code:
`flutter run -d windows --dart-define=API_BASE_URL=https://api.your-domain.example`

## Apache (as in the guide)
`api\apache-vhost.conf` is a ready virtual host. The document root must be `api/public` only. Enable `mod_rewrite`, `AllowOverride All`, and PHP 8.3.

## Security built in (guide §12)
* Passwords hashed with `password_hash()`; tokens are random, **stored only as SHA-256 hashes**, expire, and are revoked on logout.
* Prepared statements everywhere; server-side validation on every input.
* One central permission rule (`ResourceService::accessSql`) used by list, detail, download, bookmark and AI context → no insecure direct object references. Unknown id → 404, someone else's private id → 403.
* Uploads: size limit, extension whitelist, **MIME detected from content**, server-generated storage keys, files kept outside the web root.
* Rate limits on login/register, upload and AI. Errors are logged server-side; clients only see safe messages.
* Flutter keeps the token in OS secure storage and never sees database, storage or AI credentials.

## Tested
`api/tests/smoke_test.php` runs 24 end-to-end checks (health, login/rejection, registration validation, search, upload, byte-identical download, 403/404 handling, fake-PDF rejection, bookmarks, AI + history ownership, logout revocation):
```bat
start_api.bat                                   :: terminal 1
php tests\smoke_test.php http://127.0.0.1:8080  :: terminal 2
```
It passes 24/24 against real PostgreSQL, with both the `local` and the real **SeaweedFS** storage drivers. Stopping SeaweedFS makes uploads return a clean `503` while the rest of the app keeps working.

**Honest limits:** the Flutter app could not be compiled in the environment where this was built (no Flutter SDK available), so run `flutter pub get` and `flutter analyze` on your PC first; if your Flutter version flags a small API change, it will be a one-line fix. The Ollama / hosted-AI drivers follow those services' documented request formats but were not run against a live model (the mock driver was).

## Before production (guide §13, milestone 9)
Serve the API over **HTTPS** only; set `APP_ENV=production`; use a strong `DB_PASS`; keep SeaweedFS/PostgreSQL ports private; back up PostgreSQL and SeaweedFS separately and test a restore; set a real server address via `API_BASE_URL`.

## Troubleshooting
| Symptom | Fix |
|---|---|
| `could not find driver` | Enable `extension=pdo_pgsql` (and `curl`, `fileinfo`, `mbstring`) in `php.ini`. |
| Health says `database: down` | Check `DB_*` in `api\.env`; confirm PostgreSQL is running. |
| App says "Cannot reach the StudFor server" | Start the API; confirm the URL in `--dart-define` matches. |
| Upload fails for big files | Raise `upload_max_filesize` / `post_max_size` in `php.ini`. |
| `503 File storage is unavailable` | `STORAGE_DRIVER=seaweedfs` but SeaweedFS isn't running — start it or use `local`. |
| `429 Too many requests` | Rate limit hit; wait a few minutes. |
"# StudFor_Project" 
