<?php
/**
 * End-to-end smoke test for the StudFor API (Milestone 8 "Hardening" helper).
 * Usage:  php -S 127.0.0.1:8080 -t public      (terminal 1)
 *         php tests/smoke_test.php http://127.0.0.1:8080   (terminal 2)
 * Uses the demo accounts from database/002_seed.sql.
 */
$base = rtrim($argv[1] ?? 'http://127.0.0.1:8080', '/');
$pass = 0; $fail = 0;

function call(string $method, string $path, ?array $json = null, ?string $token = null, ?array $multipart = null): array {
    global $base;
    $ch = curl_init($base . $path);
    $h = ['Accept: application/json'];
    if ($token) $h[] = "Authorization: Bearer $token";
    $opts = [CURLOPT_CUSTOMREQUEST => $method, CURLOPT_RETURNTRANSFER => true];
    if ($json !== null) { $h[] = 'Content-Type: application/json'; $opts[CURLOPT_POSTFIELDS] = json_encode($json); }
    if ($multipart !== null) $opts[CURLOPT_POSTFIELDS] = $multipart;
    $opts[CURLOPT_HTTPHEADER] = $h;
    curl_setopt_array($ch, $opts);
    $raw = curl_exec($ch);
    $code = curl_getinfo($ch, CURLINFO_RESPONSE_CODE);
    curl_close($ch);
    return [$code, json_decode($raw, true), $raw];
}
function check(string $name, bool $ok): void {
    global $pass, $fail;
    echo ($ok ? "  PASS  " : "  FAIL  ") . $name . "\n";
    $ok ? $pass++ : $fail++;
}

echo "1. Health\n";
[$c, $d] = call('GET', '/api/v1/health');
check('health returns 200 + healthy', $c === 200 && $d['data']['status'] === 'healthy');

echo "2. Authentication\n";
[$c] = call('POST', '/api/v1/auth/login', ['email' => 'student@studfor.test', 'password' => 'wrong']);
check('invalid login rejected (401)', $c === 401);
[$c, $d] = call('POST', '/api/v1/auth/login', ['email' => 'student@studfor.test', 'password' => 'Passw0rd!']);
check('valid student login (200)', $c === 200 && !empty($d['data']['token']));
$stu = $d['data']['token'];
[, $d] = call('POST', '/api/v1/auth/login', ['email' => 'teacher@studfor.test', 'password' => 'Passw0rd!']);
$tea = $d['data']['token'];
[$c] = call('GET', '/api/v1/resources');
check('logged-out request rejected (401)', $c === 401);
[$c, $d] = call('GET', '/api/v1/me', null, $stu);
check('/me returns student role', $c === 200 && $d['data']['roles'] === ['student']);
$email = 'smoke' . time() . '@studfor.test';
[$c] = call('POST', '/api/v1/auth/register', ['full_name' => 'Smoke Test', 'email' => $email, 'password' => 'short']);
check('weak password rejected (422)', $c === 422);
[$c] = call('POST', '/api/v1/auth/register', ['full_name' => 'Smoke Test', 'email' => $email, 'password' => 'GoodPass123']);
check('register succeeds (201)', $c === 201);

echo "3. Catalogue\n";
[$c, $d] = call('GET', '/api/v1/resources', null, $stu);
check('student lists public resources', $c === 200 && count($d['data']['items']) >= 4);
[, $d] = call('GET', '/api/v1/resources?q=quadratic', null, $stu);
check('search finds "quadratic"', count($d['data']['items']) === 1);
[$c] = call('GET', '/api/v1/subjects', null, $stu);
check('subjects endpoint works', $c === 200);

echo "4. Upload / download / permissions\n";
$tmp = tempnam(sys_get_temp_dir(), 'sf'); file_put_contents($tmp, "Photosynthesis converts light into chemical energy.\n");
$up = fn($tok, $vis) => call('POST', '/api/v1/resources/upload', null, $tok, ['file' => new CURLFile($tmp, 'text/plain', 'bio.txt'), 'title' => 'Photosynthesis notes', 'visibility' => $vis]);
[$c, $d] = $up($tea, 'private');
check('teacher uploads private file (201)', $c === 201);
$rid = $d['data']['id'];
[$c, , $raw] = call('GET', "/api/v1/resources/$rid/download", null, $tea);
check('owner downloads identical bytes', $c === 200 && $raw === file_get_contents($tmp));
[$c] = call('GET', "/api/v1/resources/$rid/download", null, $stu);
check('other student gets 403 on private file', $c === 403);
[$c] = call('GET', "/api/v1/resources/$rid", null, $stu);
check('other student gets 403 on private detail', $c === 403);
[$c] = call('GET', '/api/v1/resources/999999', null, $stu);
check('missing resource gives 404', $c === 404);
[$c] = $up($stu, 'public');
check('student cannot publish publicly (403)', $c === 403);
file_put_contents($tmp, "%EXE binary \x00\x01"); 
[$c] = call('POST', '/api/v1/resources/upload', null, $stu, ['file' => new CURLFile($tmp, 'application/pdf', 'evil.pdf'), 'title' => 'Fake pdf']);
check('fake PDF rejected by MIME inspection (422)', $c === 422);
[$c] = call('POST', "/api/v1/resources/1/bookmark", null, $stu);
check('bookmark works (201)', $c === 201);
[, $d] = call('GET', '/api/v1/resources?bookmarked=1', null, $stu);
check('bookmarked filter returns 1', count($d['data']['items']) === 1);

echo "5. AI tutor\n";
[$c, $d] = call('POST', '/api/v1/ai/chat', ['message' => 'Explain the quadratic formula'], $stu);
check('AI answers using study notes', $c === 200 && !empty($d['data']['sources']));
$cid = $d['data']['conversation_id'];
[$c, $d] = call('GET', "/api/v1/ai/conversations/$cid", null, $stu);
check('history stored (2 messages)', $c === 200 && count($d['data']['messages']) === 2);
[$c] = call('GET', "/api/v1/ai/conversations/$cid", null, $tea);
check("other user can't read the conversation (403)", $c === 403);
[$c] = call('POST', '/api/v1/ai/chat', ['message' => str_repeat('x', 5000)], $stu);
check('over-long prompt rejected (422)', $c === 422);

echo "6. Logout\n";
[$c] = call('POST', '/api/v1/auth/logout', null, $stu);
[$c2] = call('GET', '/api/v1/me', null, $stu);
check('token revoked after logout', $c === 200 && $c2 === 401);

echo "\nResult: $pass passed, $fail failed\n";
exit($fail ? 1 : 0);
