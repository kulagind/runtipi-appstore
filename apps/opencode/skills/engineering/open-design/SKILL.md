---
name: open-design
description: Generate or refine designs through the self-hosted Open Design service - landing pages, dashboards, decks, presentations, prototypes, images, video - and get real files back to keep working on. Use when the user asks for a design, mockup, page, deck or prototype instead of hand-writing it, or wants a change to something Open Design made earlier.
---

Open Design runs the prompt with its own agent (OpenCode on the user's own model plan) and writes real files into a project. Call it from the shell, then treat the downloaded files as yours to read, edit, copy into the workspace, or refine through another run.

**Script:** `bash /root/.config/opencode/skills/engineering/open-design/open-design.sh <command>`. It needs nothing but the mounted token and blocks until the run finishes. Add `--json` for one JSON object instead of text.

1. **Optional inputs.** `systems [filter]` lists design systems (brand kits), `skills [filter]` lists recipes such as a landing page or a pitch deck. Pass ids with `--system` and `--skill`. Skip both when the user did not ask for a specific brand or format.
2. **Generate.** `generate --dir <target> "<brief>"`. Write the brief as for a designer: audience, goal, sections or slides, tone, must-have content. Use a fresh directory, never the repository root.
3. **Keep working.** The output names the entry file and lists the files under `<target>`. Read them and wire them into the project, or change them locally. To iterate inside Open Design, run `run <project> "<what to change>" --dir <target>` with the project id from the previous output. `pull <project> --dir <target>` downloads the current files without starting a run.

Rules:

- One brief per call. Do not rewrite the user's brief through another model.
- Runs take seconds to a few minutes. The script waits up to 20 minutes; do not cancel or start a duplicate run.
- `status: failed` means the agent could not finish. Read `error:`, make the brief simpler and more concrete, try once more, then report the error to the user.
- Do not call it for code-only tasks, copywriting or questions. It is for things that get designed.
