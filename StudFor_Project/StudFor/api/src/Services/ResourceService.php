<?php
declare(strict_types=1);
namespace StudFor\Services;

use StudFor\Core\{Db, HttpException};

/** Resource catalogue + the ONE place that decides who may see what (prevents IDOR bugs). */
final class ResourceService
{
    /**
     * SQL fragment that is true when user :uid may see resource alias `r`.
     * Admins see everything; everyone sees 'public'; owners see their own;
     * 'restricted' needs a matching row in resource_access (by user or by role).
     */
    public static function accessSql(array $user): string
    {
        $admin = AuthService::hasRole($user, 'admin') ? 'TRUE' : 'FALSE';   // literal from our code, not user input
        return "(r.visibility = 'public' OR r.uploaded_by = :uid OR $admin OR
                (r.visibility = 'restricted' AND EXISTS (
                   SELECT 1 FROM resource_access ra WHERE ra.resource_id = r.id AND
                   (ra.user_id = :uid OR ra.role_id IN (SELECT role_id FROM user_roles WHERE user_id = :uid)))))";
    }

    private const SELECT = "SELECT r.id, r.title, r.description, r.level, r.resource_type, r.original_name, r.mime_type,
               r.size_bytes, r.visibility, r.created_at, r.subject_id, s.name AS subject, u.full_name AS uploaded_by_name,
               (r.storage_key IS NOT NULL) AS has_file,
               EXISTS (SELECT 1 FROM bookmarks b WHERE b.resource_id = r.id AND b.user_id = :uid) AS bookmarked
          FROM resources r
          LEFT JOIN subjects s ON s.id = r.subject_id
          LEFT JOIN users u ON u.id = r.uploaded_by";

    public static function list(array $user, array $f, int $page, int $perPage): array
    {
        $where = [self::accessSql($user)];
        $p = [':uid' => $user['id']];
        if (!empty($f['q']))          { $where[] = '(LOWER(r.title) LIKE :q OR LOWER(r.description) LIKE :q)'; $p[':q'] = '%' . mb_strtolower(addcslashes($f['q'], '%_\\')) . '%'; }
        if (!empty($f['subject_id'])) { $where[] = 'r.subject_id = :sid'; $p[':sid'] = (int) $f['subject_id']; }
        if (!empty($f['type']))       { $where[] = 'r.resource_type = :t';  $p[':t'] = $f['type']; }
        if (!empty($f['level']))      { $where[] = 'r.level = :lv';         $p[':lv'] = $f['level']; }
        if (!empty($f['bookmarked'])) { $where[] = 'EXISTS (SELECT 1 FROM bookmarks b2 WHERE b2.resource_id = r.id AND b2.user_id = :uid)'; }
        $w = implode(' AND ', $where);

        $total = (int) Db::scalar("SELECT COUNT(*) FROM resources r WHERE $w", $p);
        $rows = Db::all(self::SELECT . " WHERE $w ORDER BY r.created_at DESC, r.id DESC LIMIT :lim OFFSET :off",
            $p + [':lim' => $perPage, ':off' => ($page - 1) * $perPage]);
        return ['items' => array_map([self::class, 'cast'], $rows),
                'pagination' => ['page' => $page, 'per_page' => $perPage, 'total' => $total, 'pages' => (int) ceil($total / $perPage)]];
    }

    /** Fetch one resource the user may see; 404 when it doesn't exist, 403 when it exists but is off-limits. */
    public static function find(array $user, int $id): array
    {
        $row = Db::one(self::SELECT . ' WHERE r.id = :id AND ' . self::accessSql($user), [':uid' => $user['id'], ':id' => $id]);
        if ($row) return self::cast($row);
        if (Db::scalar('SELECT 1 FROM resources WHERE id = ?', [$id])) throw HttpException::forbidden();
        throw HttpException::notFound('Resource not found');
    }

    /** Raw row incl. storage_key (never sent to clients). Access is enforced through find(). */
    public static function internal(array $user, int $id): array
    {
        self::find($user, $id);
        return Db::one('SELECT * FROM resources WHERE id = ?', [$id]);
    }

    private static function cast(array $r): array
    {
        $r['id'] = (int) $r['id'];
        $r['has_file'] = (bool) $r['has_file'];
        $r['bookmarked'] = (bool) $r['bookmarked'];
        $r['size_bytes'] = $r['size_bytes'] !== null ? (int) $r['size_bytes'] : null;
        return $r;
    }
}
