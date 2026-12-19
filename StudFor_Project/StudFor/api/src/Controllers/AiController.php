<?php
declare(strict_types=1);
namespace StudFor\Controllers;

use StudFor\Core\{Db, Env, Request, Response};
use StudFor\Services\{AiService, AuthService, RateLimiter, Validator};

final class AiController
{
    /** POST /api/v1/ai/chat  {message, conversation_id?, resource_id?} */
    public function chat(Request $req): void
    {
        $user = AuthService::require($req);
        RateLimiter::hit('ai', (string) $user['id'], 'RATE_AI');                 // usage limit
        $b = $req->body(); $v = Validator::make();
        $msg = $v->string($b, 'message', 1, Env::int('AI_MAX_MESSAGE_CHARS', 2000));   // request-size limit
        $cid = $v->optionalId($b, 'conversation_id');
        $rid = $v->optionalId($b, 'resource_id');
        $v->check();
        Response::json(AiService::chat($user, $cid, $msg, $rid), 'Answer ready');
    }

    /** GET /api/v1/ai/conversations */
    public function conversations(Request $req): void
    {
        $user = AuthService::require($req);
        Response::json(Db::all('SELECT id, title, created_at FROM ai_conversations WHERE user_id = ? ORDER BY id DESC LIMIT 100', [$user['id']]));
    }

    /** GET /api/v1/ai/conversations/{id} */
    public function conversation(Request $req): void
    {
        $user = AuthService::require($req);
        $c = AiService::ownConversation($user, $req->id());
        $c['messages'] = Db::all('SELECT id, role, content, created_at FROM ai_messages WHERE conversation_id = ? ORDER BY id', [$c['id']]);
        Response::json($c);
    }
}
