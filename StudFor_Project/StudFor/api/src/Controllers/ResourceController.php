<?php
declare(strict_types=1);
namespace StudFor\Controllers;

use StudFor\Core\{Db, Env, HttpException, Request, Response};
use StudFor\Services\{AuthService, RateLimiter, ResourceService, StorageService, Validator};

final class ResourceController
{
    /** Allowed uploads. Detected MIME (finfo) must match - the client's filename/MIME is never trusted. */
    private const ALLOWED = [
        'application/pdf' => ['pdf', 'pdf'],
        'image/png'       => ['png', 'image'],
        'image/jpeg'      => ['jpg', 'image'],
        'video/mp4'       => ['mp4', 'video'],
        'text/plain'      => ['txt', 'note'],
    ];

    /** GET /api/v1/subjects */
    public function subjects(Request $req): void
    {
        AuthService::require($req);
        Response::json(Db::all('SELECT id, name, level, syllabus_code FROM subjects ORDER BY name, level'));
    }

    /** GET /api/v1/resources?q=&subject_id=&type=&level=&bookmarked=1&page=1&per_page=20 */
    public function index(Request $req): void
    {
        $user = AuthService::require($req);
        $page = max(1, (int) $req->query('page', '1'));
        $per = min(50, max(1, (int) $req->query('per_page', '20')));
        $type = $req->query('type');
        if ($type && !in_array($type, ['pdf', 'image', 'video', 'note'], true)) throw HttpException::invalid(['type' => 'unknown type']);
        $sid = $req->query('subject_id');
        if ($sid && !ctype_digit($sid)) throw HttpException::invalid(['subject_id' => 'must be an integer']);

        Response::json(ResourceService::list($user, [
            'q' => $req->query('q'), 'subject_id' => $sid, 'type' => $type,
            'level' => $req->query('level'), 'bookmarked' => $req->query('bookmarked') === '1',
        ], $page, $per), 'Resources loaded');
    }

    /** GET /api/v1/resources/{id} */
    public function show(Request $req): void
    {
        $user = AuthService::require($req);
        $r = ResourceService::find($user, $req->id());
        // Text notes are small, so we include the body for in-app reading.
        if ($r['resource_type'] === 'note') {
            $r['body_text'] = Db::scalar('SELECT body_text FROM resources WHERE id = ?', [$r['id']]);
        }
        Response::json($r, 'Resource loaded');
    }

    /** POST /api/v1/resources  (JSON) - create a text note without a file. */
    public function create(Request $req): void
    {
        $user = AuthService::require($req);
        $b = $req->body(); $v = Validator::make();
        $title = $v->string($b, 'title', 3, 200);
        $desc  = $v->string($b, 'description', 0, 2000, false);
        $body  = $v->string($b, 'body_text', 1, 20000);
        $sid   = $v->optionalId($b, 'subject_id');
        $vis   = $this->visibility($v, $b, $user);
        $v->check();

        $level = $sid ? Db::scalar('SELECT level FROM subjects WHERE id = ?', [$sid]) : null;
        if ($sid && $level === false) throw HttpException::invalid(['subject_id' => 'unknown subject']);
        $id = (int) Db::scalar("INSERT INTO resources (title, description, subject_id, level, resource_type, body_text, uploaded_by, visibility)
                               VALUES (?,?,?,?,'note',?,?,?) RETURNING id", [$title, $desc, $sid, $level ?: null, $body, $user['id'], $vis]);
        Response::json(ResourceService::find($user, $id), 'Note created', 201);
    }

    /** POST /api/v1/resources/upload (multipart: file, title, description, subject_id, visibility) */
    public function upload(Request $req): void
    {
        $user = AuthService::require($req);
        RateLimiter::hit('upload', (string) $user['id'], 'RATE_UPLOAD');

        $f = $_FILES['file'] ?? null;
        if (!$f || $f['error'] === UPLOAD_ERR_NO_FILE) throw HttpException::invalid(['file' => 'is required']);
        if ($f['error'] !== UPLOAD_ERR_OK) throw HttpException::invalid(['file' => 'upload failed (code ' . $f['error'] . ')']);
        $max = Env::int('MAX_UPLOAD_MB', 25) * 1048576;
        if ($f['size'] > $max) throw HttpException::invalid(['file' => 'is larger than ' . Env::int('MAX_UPLOAD_MB', 25) . ' MB'], 'File too large');
        if (!is_uploaded_file($f['tmp_name'])) throw new HttpException('Invalid upload', 400);

        $mime = (new \finfo(FILEINFO_MIME_TYPE))->file($f['tmp_name']);      // detect from CONTENT
        if (!isset(self::ALLOWED[$mime])) throw HttpException::invalid(['file' => 'type not allowed (PDF, PNG, JPG, MP4, TXT only)'], 'Unsupported file type');
        [$ext, $type] = self::ALLOWED[$mime];

        $b = $_POST; $v = Validator::make();
        $title = $v->string($b, 'title', 3, 200);
        $desc  = $v->string($b, 'description', 0, 2000, false);
        $sid   = $v->optionalId($b, 'subject_id');
        $vis   = $this->visibility($v, $b, $user);
        $v->check();
        $level = $sid ? Db::scalar('SELECT level FROM subjects WHERE id = ?', [$sid]) : null;
        if ($sid && $level === false) throw HttpException::invalid(['subject_id' => 'unknown subject']);

        $key = StorageService::put($f['tmp_name'], $ext, $mime);              // 1) bytes -> SeaweedFS
        $text = $type === 'note' ? mb_substr((string) file_get_contents($f['tmp_name']), 0, 20000) : null;
        $orig = mb_substr(preg_replace('/[^\w.\- ]/u', '_', basename($f['name'])), 0, 200);
        $id = (int) Db::scalar('INSERT INTO resources (title, description, subject_id, level, resource_type, storage_key, original_name,
                                mime_type, size_bytes, body_text, uploaded_by, visibility) VALUES (?,?,?,?,?,?,?,?,?,?,?,?) RETURNING id',
            [$title, $desc, $sid, $level ?: null, $type, $key, $orig, $mime, $f['size'], $text, $user['id'], $vis]);   // 2) metadata -> PostgreSQL
        Db::run("INSERT INTO audit_log (user_id, action, detail, ip) VALUES (?, 'resource.upload', ?, ?)", [$user['id'], "resource #$id", $req->ip()]);
        Response::json(ResourceService::find($user, $id), 'Resource uploaded', 201);
    }

    /** GET /api/v1/resources/{id}/download - authorises, then streams from storage. */
    public function download(Request $req): void
    {
        $user = AuthService::require($req);
        $r = ResourceService::internal($user, $req->id());
        if (!$r['storage_key']) throw HttpException::notFound('This resource has no downloadable file');
        if (!StorageService::exists($r['storage_key'])) throw HttpException::notFound('The file is missing from storage');
        StorageService::stream($r['storage_key'], $r['mime_type'], $r['original_name'] ?: ($r['title'] . '.bin'));
        exit;
    }

    /** POST /api/v1/resources/{id}/bookmark */
    public function bookmark(Request $req): void
    {
        $user = AuthService::require($req);
        $r = ResourceService::find($user, $req->id());          // must be allowed to see it to bookmark it
        Db::run('INSERT INTO bookmarks (user_id, resource_id) VALUES (?,?) ON CONFLICT DO NOTHING', [$user['id'], $r['id']]);
        Response::json(['bookmarked' => true], 'Bookmarked', 201);
    }

    /** DELETE /api/v1/resources/{id}/bookmark */
    public function unbookmark(Request $req): void
    {
        $user = AuthService::require($req);
        Db::run('DELETE FROM bookmarks WHERE user_id = ? AND resource_id = ?', [$user['id'], $req->id()]);
        Response::json(['bookmarked' => false], 'Bookmark removed');
    }

    /** Students may only publish "private"; teachers/admins may also use public/restricted. */
    private function visibility(Validator $v, array $b, array $user): string
    {
        $vis = $v->oneOf($b, 'visibility', ['private', 'public', 'restricted'], 'private') ?? 'private';
        if ($vis !== 'private' && !AuthService::hasRole($user, 'teacher', 'admin')) {
            throw HttpException::forbidden('Only teachers and admins can share resources with others');
        }
        return $vis;
    }
}
