# StudFor AI service

The Flutter app never talks to a model. **PHP** (`api/src/Services/AiService.php`) is the only caller,
so you can swap models by editing `api/.env` — the app does not change.

| `AI_DRIVER` | What it does | Needs |
|---|---|---|
| `mock` (default) | Offline demo: answers using excerpts from your own study notes. | nothing |
| `ollama` | Local model on your PC. | [Ollama](https://ollama.com) |
| `openai` | Any OpenAI-compatible hosted endpoint. | an API key |

## Local model with Ollama (Windows)
1. Install Ollama, then in a terminal: `ollama pull llama3.2`
2. In `api\.env` set:
   ```
   AI_DRIVER=ollama
   AI_ENDPOINT=http://127.0.0.1:11434
   AI_MODEL=llama3.2
   ```
3. Restart the API. The dashboard's "AI engine" row should now read `ollama`.

## Hosted endpoint
```
AI_DRIVER=openai
AI_ENDPOINT=https://api.openai.com        # or any compatible base URL
AI_MODEL=<model name from your provider>
AI_API_KEY=<your key>                     # lives only in api\.env, never in the app
```

## What is (and is not) sent to the model
Sent: the student's message, the last 10 turns of that chat, and up to 3 excerpts (1,500 chars each)
from resources **that student is allowed to read**. Never sent: passwords, tokens, emails.
Limits: 2,000 chars per message, 30 AI requests per 5 minutes per user.
