# Open Design

Open Design is a local-first, open-source **collaborative AI design agent workspace** (Apache 2.0). Start from a brief and create motion, prototypes, websites, apps, dashboards, presentations, images and videos, share them with your team, and let an AI agent refine the work in the same project.

- **Agent-native, model-agnostic.** Bring your own key for OpenAI-compatible, Anthropic, Azure, Google or Ollama endpoints, or plug in the coding agent you already use (Claude Code, Codex, OpenCode, ...).
- **Brand-grade by default.** 150+ design-system packages, 100+ functional skills, design templates and plugins ship with the image.
- **Self-hosted.** Daemon, API and web UI run in one container as a non-root user with a read-only root filesystem and no capabilities. Projects, the SQLite database, settings and credentials stay in the app data folder (`data/od`), temporary files in `data/tmp`.

## Sign-in

The API is protected by a shared token that RunTipi generates at install. Requests arriving through RunTipi (published port or local domain, i.e. from anywhere but the container itself) get a browser sign-in dialog:

- **Username:** `open-design`
- **Password:** the API token, i.e. `OPEN_DESIGN_API_TOKEN` in `<runtipi>/app-data/<store>/open-design/app.env`

API clients send `Authorization: Bearer <token>`. Prefer the local domain (HTTPS): on a plain published port the token travels unencrypted. If an authenticating reverse proxy or VPN already guards the app, switch on *Disable built-in authentication* instead.

## Allowed origins

The daemon only accepts browser requests from origins it knows. Allowed out of the box: the RunTipi IP and port (`http://<ip>:<port>`), the RunTipi local domain (`https://open-design-<store>.<local domain>`), and `127.0.0.1`. Any other hostname goes into *Extra allowed browser origins*. Do not use `http://localhost` - that host is reserved by Open Design for sandboxed previews and its API calls are rejected.

## AI agent

Open Design generates nothing itself: every run is executed by an agent CLI inside its container. This app ships OpenCode in a second container, `open-design-agent`: the official image pinned to **2.6.7**, the same build as the OpenCode app in this store, so there is one OpenCode version on the box. Open Design 0.27.x still speaks the OpenCode 1.x CLI (`run --dir`), so the daemon gets a small wrapper in front of the binary that translates those calls.

- The wrapper and the binary are published to `agent/bin` and wired up through `OPENCODE_BIN`. Agent runs use Open Design's sandbox mode, so OpenCode keeps its state under `data/od/sandbox` and never writes elsewhere.
- **Your OpenCode providers work out of the box.** If the OpenCode app (id `opencode`) is installed in the same app store, its `data/auth.json` is synced read-only into the agent's home every 30 seconds, so the agent *OpenCode* offers the same providers - currently `zai-coding-plan`.
- **Other keys** (Kimi, OpenAI, ...) go into Open Design as BYOK: protocol, base URL, key and model, with the agent *OpenCode (BYOK)*.
- Without a model the agent uses the provider's default. The agent needs outbound internet for the model API and the models.dev registry.

## Calling Open Design from other apps

Containers on the RunTipi network can drive it through its REST API: create a project (`POST /api/projects`), start a run (`POST /api/runs`), poll it (`GET /api/runs/<id>`), then fetch the files (`/api/projects/<id>/files`, `/api/projects/<id>/raw/<path>`). Send `Authorization: Bearer <token>`; the daemon listens on port 7456 under the service name `open-design`, and the token is published to `agent/open-design.env`. The OpenCode app in this store has an `open-design` skill built on exactly this.

## Limitations behind a reverse proxy

Endpoints that only trust loopback peers answer `403` when the app is reached through RunTipi: connecting integrations (Composio key, GitHub and other OAuth flows), browser-extension library pairing and the diagnostics export.
