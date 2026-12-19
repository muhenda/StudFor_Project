# StudFor API reference (v1)

Base URL (dev): `http://127.0.0.1:8080` — every response uses this envelope:

```json
{ "success": true, "data": { }, "message": "..." }
```
Errors: `{ "success": false, "data": null, "message": "...", "errors": { "field": "reason" } }`.
Status codes: 200 OK · 201 created · 400 bad input · 401 not signed in · 403 forbidden · 404 not found ·
422 validation · 429 rate limited · 503 a backing service (storage/AI) is down · 500 unexpected.

Protected endpoints need `Authorization: Bearer <token>`.

| Method | Path | Auth | Body / query | Notes |
|---|---|---|---|---|
| GET | `/api/v1/health` | – | | DB/storage/AI status |
| POST | `/api/v1/auth/register` | – | `full_name, email, password` | always creates a *student* |
| POST | `/api/v1/auth/login` | – | `email, password` | returns `token`, `user` (10 tries / 5 min) |
| POST | `/api/v1/auth/logout` | ✔ | | revokes the token |
| GET | `/api/v1/me` | ✔ | | current user + roles |
| GET | `/api/v1/subjects` | ✔ | | |
| GET | `/api/v1/resources` | ✔ | `q, subject_id, type, level, bookmarked=1, page, per_page(≤50)` | only items the user may see |
| GET | `/api/v1/resources/{id}` | ✔ | | includes `body_text` for notes |
| POST | `/api/v1/resources` | ✔ | `title, body_text, description?, subject_id?, visibility?` | text note |
| POST | `/api/v1/resources/upload` | ✔ | multipart: `file, title, description?, subject_id?, visibility?` | PDF/PNG/JPG/MP4/TXT, ≤ 25 MB, MIME sniffed |
| GET | `/api/v1/resources/{id}/download` | ✔ | | authorises, then streams from storage |
| POST / DELETE | `/api/v1/resources/{id}/bookmark` | ✔ | | |
| POST | `/api/v1/ai/chat` | ✔ | `message, conversation_id?, resource_id?` | returns `answer, sources, conversation_id` |
| GET | `/api/v1/ai/conversations` | ✔ | | own chats only |
| GET | `/api/v1/ai/conversations/{id}` | ✔ | | 403 if not yours |

Visibility: `private` (owner + admin) · `public` (everyone signed in) · `restricted` (rows in `resource_access`).
Students may only create `private` items; teachers/admins may also create `public`/`restricted`.
