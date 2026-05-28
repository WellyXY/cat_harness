# Catnip Harness — portable bundle

This folder is the **shippable copy** of the Catnip Harness pipeline. It mirrors
`.claude/agents/`, `.claude/skills/`, and `bin/` from this project so the entire
implementation lives in ONE visible place.

If you only want to inspect "where is the harness implemented", read this folder.

If you want to deploy this harness into another Claude Code project, run
`./INSTALL.sh <path-to-target-project>` (see Installation below).

## What's inside

```
harness/
├── README.md         ← this file
├── INSTALL.sh        ← copy bundle into another Claude Code project
├── agents/           ← 6 subagent definitions (Claude Code reads these)
│   ├── creative-director.md     (Stage 00 — inline dialogue intake)
│   ├── intent-analyst.md        (Stage 01 — brief synthesizer)
│   ├── interaction-curator.md   (Stage 02 — carrier-catalog picker)
│   ├── aesthetic-director.md    (Stage 03 — image/video prompt writer)
│   ├── html-composer.md         (Stage 04 — single-file HTML builder)
│   └── qa-reviewer.md           (Stage 05 — independent critic)
├── skills/
│   ├── catnip-flow/SKILL.md     ← pipeline orchestrator (auto-triggers on intent)
│   ├── carrier-catalog/         ← 50 carrier × gesture × payoff entries
│   │   ├── SKILL.md
│   │   ├── catalog.json
│   │   ├── IMPLEMENTATION_PATTERNS.md  (8 production-grade patterns as text)
│   │   ├── blueprints/<id>.md   (optional 9-section implementation contracts)
│   │   └── templates/<id>.html  (legacy scaffolds; deprecated, patterns are primary)
│   ├── seedream/SKILL.md        ← wraps bin/seedream.py
│   └── seedance/SKILL.md        ← wraps bin/seedance.py
└── bin/
    ├── seedream.py              ← image generation: mock SVG / real Seedream 5.0 stub
    └── seedance.py              ← video generation: mock animated SVG / real Seedance 2.0 stub
```

## How it runs

There is no orchestrator binary. **Claude Code is the runtime.** This bundle is
all configuration:

1. User types a sentence in Claude Code (e.g. `做一個讓人撕拍立得的爽感互動`)
2. Claude Code auto-loads `skills/catnip-flow/SKILL.md` because its `description`
   front-matter triggers on that kind of sentence
3. Catnip-flow's procedure runs: generate run-id → conduct intake dialogue inline
   → dispatch the 5 subagents in sequence
4. Each subagent dispatch loads its `agents/<name>.md` as the system prompt and
   does its job, writing JSON to `.catnip/runs/<run-id>/`
5. Stage 04 produces `output/<slug>.html`; Stage 05 reviews it and may loop back
   to Stage 04 up to 3 times

## Installation into another Claude Code project

```bash
# From this folder:
./INSTALL.sh /path/to/other/project
```

The script copies:
- `agents/*.md`       → `<target>/.claude/agents/`
- `skills/*`          → `<target>/.claude/skills/`
- `bin/*.py`          → `<target>/bin/`

It DOES NOT overwrite existing files unless `--force` is passed.

After install, in the target project:
```bash
export CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1
# Open Claude Code in <target>, type your sentence — catnip-flow auto-triggers.
```

## Re-syncing this bundle from the active runtime

If you edit `.claude/agents/`, `.claude/skills/`, or `bin/` in the source project,
re-sync this bundle with:

```bash
# From the project root (one level up from harness/):
cp -R .claude/agents/. harness/agents/
cp -R .claude/skills/.  harness/skills/
cp -R bin/.             harness/bin/
```

Or just nuke and copy fresh:

```bash
rm -rf harness/agents harness/skills harness/bin
cp -R .claude/agents harness/agents
cp -R .claude/skills harness/skills
cp -R bin            harness/bin
```

## Hard rules baked into this harness

1. **English-only UI chrome** in any interactive HTML the pipeline produces.
   (`agents/html-composer.md` §10.)
2. **Image prompts follow the editorial house grammar** — 80-130 words, single
   English paragraph, one harsh light source with direction, 3-4 named palette
   colors, one brand/magazine anchor, aspect ratio at the end.
   (`agents/aesthetic-director.md` §A-§K.)
3. **No `vh`/`vw`/`dvh`/`position:fixed`/Google Fonts/CDN** in the HTML output.
   (`agents/html-composer.md` Hard constraints + Layout hard constraints.)
4. **The catalog entry's `gesture` is canonical** — don't substitute easier
   gestures. (`agents/html-composer.md` interactionType vocabulary.)

## Swap mock → real image/video generation

Edit `bin/seedream.py` → `call_real_seedream_api()` (HTTP call to Doubao Ark or
your chosen Seedream 5.0 host). Same shape for `bin/seedance.py`.

Then export `CATNIP_SEEDREAM_API_KEY` and either pass `--mode=real` per call or
set `CATNIP_SEEDREAM_MODE=real`. No other pipeline change needed.
