# MartLLM — Agent + Provider Template

Everything needed to run your coding agent and your media generation on **MartLLM**: one
OpenAI-compatible API, one prepaid balance, ~775 chat / image / video / music / speech / 3D
models from many providers. No API key is in this repo — you link your own in two minutes.

```
martllm-kit/
├── README.md              ← this file: what it is, how it works, how to set it up
├── setup.sh               ← writes your key to ~/.uberllm/key with the right permissions
├── templates/
│   ├── models.yml         ← provider block for omp (paste under `providers:`)
│   ├── settings.json      ← Claude Code settings (apiKeyHelper + ANTHROPIC_BASE_URL)
│   └── mcp.json           ← MCP server entry for Cursor / any mcpServers client
└── skills/                ← 11 agent skills, one per job (image, video, music, chat, …)
```

---

## 1. What MartLLM is, in one paragraph

An open market for AI inference. `https://api.martllm.com/v1` speaks the standard OpenAI
chat/images/audio protocol (and `https://api.martllm.com` speaks the Anthropic one), and one
key of the form `ull_…` reaches every model listed at martllm.com. Sellers offer capacity
per model; you pay what the provider charged — no platform fee on requests. Prices float
daily; every reply tells you what it cost (`usage.cost_usd`, header `X-MartLLM-Cost-USD`).
Credit is prepaid: add it at <https://martllm.com/dashboard/account#add-credit>.

Two base URLs, one key:

| Protocol | Base URL | For |
|---|---|---|
| OpenAI-compatible | `https://api.martllm.com/v1` | `/chat/completions`, `/images/generations`, `/images/edits`, `/video/generations`, `/music/generations`, `/audio/speech`, `/audio/transcriptions`, `/3d/generations`, `/answers`, `/embeddings`, `/quote`, `/models`, `/balance` |
| Anthropic-compatible | `https://api.martllm.com` | `/v1/messages` — Claude Code, Anthropic SDK |

## 2. Get a key (no signup form — browser approval)

The cleanest path is the **device-link flow**; it works from any terminal agent:

```sh
curl -sS -X POST https://api.martllm.com/api/v1/cli/link/start \
  -H 'content-type: application/json' \
  -d '{"client_name":"my-agent","client_platform":"win32"}'
```

The response has `verification_url` and `link_code`. Open the URL, sign in with Google or a
6-digit emailed code (this creates the account if you have none), check the code, press
**Connect**. Then poll:

```sh
curl -sS -X POST https://api.martllm.com/api/v1/cli/link/poll \
  -H 'content-type: application/json' -d '{"device_code":"<device_code from step 1>"}'
```

On `"status":"approved"` you get `api_key` (`ull_…`) — shown exactly once. Store it with
`./setup.sh` (below) or at <https://martllm.com/dashboard/keys> if you prefer to paste one.

**Never** commit the key, paste it into a chat, or write it into a settings file. It lives in
one file, `~/.uberllm/key`, mode 600, or in the environment variable `MARTLLM_API_KEY`.

## 3. Verify it works (both calls are free)

```sh
KEY="${MARTLLM_API_KEY:-$(cat ~/.uberllm/key)}"
# balance
curl -sS https://api.martllm.com/v1/balance -H "Authorization: Bearer $KEY"
# the live catalog — never quote model ids or prices from memory, they change
curl -sS 'https://api.martllm.com/v1/models?type=chat' | jq length
```

`available_usd` of 0 → add credit, then continue.

## 4. Wire your tool

### 4a. omp (this repo's origin)

Paste `templates/models.yml` under `providers:` in `~/.omp/agent/models.yml`, replace the
`apiKey` placeholder, and set a role in `~/.omp/agent/config.yml`:

```yaml
modelRoles:
  default: martllm/qwen/qwen3.8-flash:medium
```

Restart omp. Model strings are `martllm/<catalog-id>:<effort>` — the catalog id keeps its
slash (`qwen/qwen3.8-flash`), so quote it in shells. Switch per-session with
`/model martllm/openai/gpt-6-luna`.

### 4b. Claude Code

Either the official installer (does the browser link itself):

```sh
curl -fsSL https://martllm.com/install/claude-code.sh | sh          # all projects
curl -fsSL https://martllm.com/install/claude-code.sh | sh -s -- --project   # this project only
```

…or merge `templates/settings.json` into `~/.claude/settings.json` (global) or
`<project>/.claude/settings.local.json` (one project). Key points:

- `apiKeyHelper: "cat ~/.uberllm/key"` keeps the key out of the settings file.
- `ANTHROPIC_BASE_URL=https://api.martllm.com` routes requests to MartLLM.
- Map every model slot (`ANTHROPIC_MODEL`, `_OPUS_`, `_SONNET_`, `_HAIKU_`,
  `CLAUDE_CODE_SUBAGENT_MODEL`) or unset slots keep asking for real Claude at Claude prices.
- 1M-context models need `[1m]` on the id, e.g. `deepseek/deepseek-v4-pro[1m]`, or
  Claude Code assumes 200k and compacts early.
- Remove any `ANTHROPIC_*` vars from your shell profile first — settings env usually wins,
  and leftovers cause ghost bugs.
- The cost Claude Code displays is a list-price estimate; the real bill is at
  <https://martllm.com/dashboard/logs>.

### 4c. Any OpenAI-compatible SDK / tool

```python
from openai import OpenAI
import os
client = OpenAI(base_url="https://api.martllm.com/v1",
                api_key=os.environ["MARTLLM_API_KEY"])
r = client.chat.completions.create(
    model="deepseek/deepseek-v4-flash",
    messages=[{"role": "user", "content": "hi"}],
    max_tokens=64)
print(r.choices[0].message.content)
```

Works unchanged with Cursor, Cline, Continue, OpenCode, Aider, LangChain, LiteLLM: set
base URL `https://api.martllm.com/v1`, key = your `ull_…`, model = an id from the live
catalog. Anthropic SDK: `Anthropic(base_url="https://api.martllm.com", api_key=<key>)`.

### 4d. MCP (agent tools: generate_image, start_video, quote, balance…)

`templates/mcp.json` has the entry for `mcpServers`-style configs; Claude Code:

```sh
claude mcp add --scope user --transport http martllm https://api.martllm.com/mcp \
  --header "Authorization: Bearer $(cat ~/.uberllm/key)"
```

## 5. The skills pack

`skills/` holds 11 skills (the ones this machine runs). Each is a folder with a `SKILL.md` —
plain markdown instructions an agent loads on demand. Install into your agent's skills dir:

| Skill | Job |
|---|---|
| `martllm` | master: setup, routing, media, errors, seller API |
| `martllm-chat` | call any chat model |
| `martllm-pick-model` | cheapest/fastest model per task, price before spending |
| `martllm-generate-image` / `-edit-image` | make / edit pictures |
| `martllm-generate-video` | text-to-video, image-to-video |
| `martllm-generate-music` / `-generate-speech` | music, TTS |
| `martllm-generate-3d` | 3D models (GLB/FBX/OBJ/STL/USDZ) |
| `martllm-text-tools` | vision/OCR/caption/transcribe/moderation/LoRA |
| `martllm-ads-studio` | finished video ads from templates |

```sh
# Claude Code
cp -r skills/martllm ~/.claude/skills/
# Codex / omp-style
cp -r skills/martllm* ~/.agents/skills/
# or let the official installer fetch one skill per job:
npx skills add https://martllm.com -g -y
```

Skills read the key from `MARTLLM_API_KEY`, else `~/.uberllm/key`. They always show the price
before spending (`"validate": true` is free).

## 6. Money rules that matter

1. **`validate: true`** on any media request → exact price, nothing runs, nothing charges.
2. **`max_cost`** (media) / **`provider.max_price`** (chat, `$/M tokens`) → hard ceiling; an
   offer above it is skipped, the job fails at no charge instead of billing more.
3. **`Idempotency-Key`** header on video/music/3D jobs → a retry never double-charges (24 h).
4. Failed requests cost nothing; `failed`/`canceled`/`expired` jobs are free.
5. Chat replies carry `usage.cost_usd`; check it after long agent sessions — a wrapped
   agent loop re-sends its whole context per tool call, so the *input* price dominates.
6. Key spend caps: set per-key limits at <https://martllm.com/dashboard/keys> so a runaway
   agent cannot drain the balance.

## 7. Picking models — what we actually measured

Day = one real agent-loop day ≈ 284 tool calls ≈ 18M input + 0.25M output tokens (omp
re-sends context per call; prompt cache at ~85% hit cuts it further). On a $5 credit:

| Model | Role | Days on $5 (live offer) |
|---|---|---|
| `qwen/qwen-3-8-27b` | cheapest capable (tools+reasoning+vision) | effectively unlimited at offer; ~1.2 d at list |
| `openai/gpt-6-luna` | best experience/dollar: 1.05M ctx, reasoning, tools, files | ~5 y at offer; ~2.6 d at list |
| `qwen/qwen3.8-flash` | best daily driver at picker price ($0.11/$0.38) | ~5 d |
| `anthropic/claude-fable-5.2` | frontier quality | ~2 hours |

Rules of thumb: **output price is what kills agent budgets**, not input; 1M-context models
mean fewer compactions; `best-price:<job>` / `fastest:<job>` aliases always route to the
current cheapest/quickest. Catalog prices are `offers_now` (cheapest live offer) — the
picker inside your tool shows what you'll actually pay, which can be several times higher.

## 8. Troubleshooting

| Symptom | Fix |
|---|---|
| 401 `invalid_api_key` | re-link (section 2) or check the key file has no trailing newline: `printf '%s' "$KEY" > ~/.uberllm/key` |
| 402 `insufficient_credits` | add credit; or lower `max_tokens` / pick a cheaper model |
| 404 `model_not_found` | ids change — pick from `GET /v1/models` now, not from memory |
| 400 `wrong_endpoint` | media model sent to a chat route (or reverse); the message names the right one, nothing charged |
| 503 `no_available_provider` | nobody serves it right now; retry later or use `best-price:<job>` |
| Claude Code compacts too early | add `[1m]` to 1M-context model ids (section 4b) |
| Claude Code still on Anthropic | leftover `ANTHROPIC_API_KEY`/`ANTHROPIC_BASE_URL` in your shell — remove, restart |
| Windows: `curl` errors on `ull_` keys | PowerShell aliases `curl` — use `curl.exe` |

## 9. This repo's hygiene

- **No secrets:** nothing here contains a key; `setup.sh` takes yours from stdin/env and
  writes only to `~/.uberllm/key` (chmod 600). `models.yml` ships a placeholder.
- Repo is **private** — it documents a personal setup.
- Sources: the skills are the MartLLM docs themselves (`https://martllm.com/SKILL.md`,
  `npx skills add https://martllm.com`); the omp/Claude wiring sections are from the live
  config on this machine, redacted.
