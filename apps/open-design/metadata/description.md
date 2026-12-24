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

## AI agents

The image ships no agent CLI, so no coding agent shows up as available. Two ways to run AI:

- **BYOK chat.** Configure a provider (base URL, key, model) in the UI. It is streamed by the daemon itself and needs no CLI. Endpoints on your LAN or in the Docker network (Ollama, LiteLLM, ...) must be listed in *Internal hosts allowed for BYOK model providers*.
- **Agent runs on project files.** These need a CLI such as `opencode` inside the container. Mount one through the app's *User config* `docker-compose.yml` override and point `OPENCODE_BIN` at it.

## Limitations behind a reverse proxy

Endpoints that only trust loopback peers answer `403` when the app is reached through RunTipi: connecting integrations (Composio key, GitHub and other OAuth flows), browser-extension library pairing and the diagnostics export.
