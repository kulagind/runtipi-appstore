# OpenCode

[OpenCode](https://opencode.ai) is an open-source AI coding agent. This app runs its server (`opencode serve`, pinned to 2.6.7) in a sandboxed container with the web UI and API on the app port. The agent works in the mounted workspace and, as configured in the template, reaches the Home Assistant, Zigbee2MQTT and EMQX folders of this RunTipi instance.

## Open Design skill

The agent carries a skill, `open-design`, that lets it hand design work to the **Open Design** app in the same app store and keep working with what comes back: `generate` a landing page, deck or prototype from a brief, `run` a change on an existing project, `pull` the current files. Open Design executes the brief with its own agent and answers with real files, which the skill downloads into a directory of the workspace.

The skill connects to `http://open-design:7456` with the token that the Open Design app publishes to its `agent/open-design.env`; that folder is mounted read-only at `/mnt/open-design`. Without the Open Design app the skill reports that the token is missing and does nothing else.

The skill lives in the app data (`config/skills/engineering/open-design/`). The canonical copy is `skills/engineering/open-design/` in this app's folder of the app store.
