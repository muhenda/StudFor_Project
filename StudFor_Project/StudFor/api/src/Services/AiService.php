<?php
declare(strict_types=1);
namespace StudFor\Services;

use StudFor\Core\{Db, Env, HttpException};

/**
 * AI adapter. The rest of the app only calls AiService::chat().
 * Switch model/provider by changing AI_DRIVER in .env - the Flutter API contract never changes.
 *   mock   - offline demo answers built from your own study resources (no model needed)
 *   ollama - local model runtime (POST {endpoint}/api/chat)
 *   openai - any OpenAI-compatible hosted endpoint (POST {endpoint}/v1/chat/completions)
 * Privacy: only the student's message, recent chat turns and permitted study excerpts are sent.
 * Passwords, tokens and emails are never included.
 */
final class AiService
{
    private const SYSTEM = 'You are StudFor Tutor, a patient study assistant for students. Explain step by step, '
        . 'use simple language and short examples. Prefer the provided study material when it is relevant. '
        . 'If you are unsure, say so instead of guessing.';

    public static function chat(array $user, ?int $conversationId, string $message, ?int $resourceId): array
    {
        $conv = $conversationId ? self::ownConversation($user, $conversationId) : null;

        [$context, $sources] = self::buildContext($user, $message, $resourceId);
        $history = $conv ? self::recentMessages((int) $conv['id'], 10) : [];
        $messages = self::buildPrompt($history, $message, $context);

        $answer = self::sendToModel($messages, $message, $sources);
        $answer = self::checkAnswer($answer);

        // Persist only after the model answered successfully.
        $pdo = Db::pdo();
        $pdo->beginTransaction();
        try {
            if (!$conv) {
                $title = mb_strimwidth($message, 0, 60, '…');
                $cid = (int) Db::scalar('INSERT INTO ai_conversations (user_id, title) VALUES (?,?) RETURNING id', [$user['id'], $title]);
            } else { $cid = (int) $conv['id']; }
            Db::run('INSERT INTO ai_messages (conversation_id, role, content) VALUES (?,?,?)', [$cid, 'user', $message]);
            Db::run('INSERT INTO ai_messages (conversation_id, role, content) VALUES (?,?,?)', [$cid, 'assistant', $answer]);
            $pdo->commit();
        } catch (\Throwable $e) { $pdo->rollBack(); throw $e; }

        return ['conversation_id' => $cid, 'answer' => $answer, 'sources' => $sources];
    }

    // ---- conversation helpers (every one checks ownership => no IDOR) ----
    public static function ownConversation(array $user, int $id): array
    {
        $c = Db::one('SELECT * FROM ai_conversations WHERE id = ?', [$id]);
        if (!$c) throw HttpException::notFound('Conversation not found');
        if ((int) $c['user_id'] !== (int) $user['id']) throw HttpException::forbidden();
        return $c;
    }

    public static function recentMessages(int $convId, int $limit): array
    {
        $rows = Db::all('SELECT role, content FROM (SELECT id, role, content FROM ai_messages WHERE conversation_id = ? ORDER BY id DESC LIMIT ' . (int) $limit . ') t ORDER BY id', [$convId]);
        return $rows;
    }

    /** Pull up to 3 study excerpts the user is ALLOWED to read (explicit resource, or keyword match). */
    private static function buildContext(array $user, string $message, ?int $resourceId): array
    {
        $rows = [];
        if ($resourceId) {
            $r = ResourceService::internal($user, $resourceId);                 // throws 403/404 if not allowed
            if (!empty($r['body_text'])) $rows[] = $r;
        } else {
            preg_match_all('/[\p{L}\p{N}]{4,}/u', mb_strtolower($message), $m);
            $words = array_slice(array_unique($m[0]), 0, 6);
            if ($words) {
                $p = [':uid' => $user['id']]; $like = [];
                foreach ($words as $i => $w) { $p[":w$i"] = '%' . addcslashes($w, '%_\\') . '%'; $like[] = "(LOWER(r.title) LIKE :w$i OR LOWER(r.body_text) LIKE :w$i)"; }
                $rows = Db::all('SELECT r.id, r.title, r.body_text FROM resources r WHERE r.body_text IS NOT NULL AND ('
                    . implode(' OR ', $like) . ') AND ' . ResourceService::accessSql($user) . ' ORDER BY r.created_at DESC LIMIT 3', $p);
            }
        }
        $ctx = []; $src = [];
        foreach ($rows as $r) {
            $ctx[] = "### {$r['title']}\n" . mb_substr($r['body_text'], 0, 1500);
            $src[] = ['id' => (int) $r['id'], 'title' => $r['title']];
        }
        return [implode("\n\n", $ctx), $src];
    }

    /** buildPrompt(user, conversation, message) from the guide. */
    private static function buildPrompt(array $history, string $message, string $context): array
    {
        $system = self::SYSTEM . ($context !== '' ? "\n\nStudy material you may use:\n$context" : '');
        return array_merge([['role' => 'system', 'content' => $system]], $history, [['role' => 'user', 'content' => $message]]);
    }

    /** sendToModel(prompt) - dispatches to the configured driver. */
    private static function sendToModel(array $messages, string $question, array $sources): string
    {
        return match (Env::get('AI_DRIVER', 'mock')) {
            'ollama' => self::http(rtrim(Env::get('AI_ENDPOINT'), '/') . '/api/chat',
                ['model' => Env::get('AI_MODEL'), 'messages' => $messages, 'stream' => false], fn($j) => $j['message']['content'] ?? null),
            'openai' => self::http(rtrim(Env::get('AI_ENDPOINT'), '/') . '/v1/chat/completions',
                ['model' => Env::get('AI_MODEL'), 'messages' => $messages], fn($j) => $j['choices'][0]['message']['content'] ?? null, true),
            default  => self::mock($messages, $sources),
        };
    }

    private static function http(string $url, array $payload, callable $extract, bool $auth = false): string
    {
        $headers = ['Content-Type: application/json'];
        if ($auth && Env::get('AI_API_KEY')) $headers[] = 'Authorization: Bearer ' . Env::get('AI_API_KEY');
        $ch = curl_init($url);
        curl_setopt_array($ch, [CURLOPT_POST => true, CURLOPT_POSTFIELDS => json_encode($payload), CURLOPT_HTTPHEADER => $headers,
            CURLOPT_RETURNTRANSFER => true, CURLOPT_CONNECTTIMEOUT => 5, CURLOPT_TIMEOUT => 90]);
        $raw = curl_exec($ch);
        $code = curl_getinfo($ch, CURLINFO_RESPONSE_CODE);
        $err = curl_error($ch);
        curl_close($ch);
        $text = ($raw && $code === 200) ? $extract(json_decode($raw, true) ?: []) : null;
        if (!is_string($text) || trim($text) === '') {
            error_log("[StudFor] AI service error: HTTP $code $err");   // handleModelError: log detail, hide it from client
            throw new HttpException('The AI tutor is unavailable right now. Please try again shortly.', 503);
        }
        return $text;
    }

    /** Offline demo "model": quotes the best study excerpt so the whole pipeline can be tested without a model. */
    private static function mock(array $messages, array $sources): string
    {
        $sys = $messages[0]['content'];
        if ($sources && preg_match('/### (.+)\n(.+)/', $sys, $m)) {
            $snippet = mb_strimwidth($m[2], 0, 420, '…');
            return "Here is what your study material \"{$m[1]}\" says:\n\n$snippet\n\n"
                 . "Try explaining this back in your own words, then ask me for a practice question.\n(Demo mode: set AI_DRIVER to ollama or openai for real AI answers.)";
        }
        return "I could not find matching notes in your library, but here is a good way to start: break the question into smaller parts, "
             . "write down what you already know, then tackle one part at a time.\n(Demo mode: set AI_DRIVER to ollama or openai for real AI answers.)";
    }

    /** returnAnswer() safety net: trim and cap the response size. */
    private static function checkAnswer(string $a): string
    {
        return mb_substr(trim($a), 0, 8000);
    }
}
