# Catnip Harness

A Claude-Code-native agent team that turns a single user sentence into a self-contained interactive-aesthetic HTML "Catnip page".

## Quick start

```bash
# 1. Enable Claude Code subagent teams (one-time, per shell)
export CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1

# 2. Open Claude Code in this repo and say something like:
#    做一個讓人長按就能看到自己變成黃金雕像的爽感互動
#    (or any sentence describing the interactive aesthetic content you want)
```

The `catnip-flow` skill auto-triggers, conducts a short intake dialogue, then runs the 5-agent pipeline. The deliverable lands at `output/<slug>.html`.

## The flow

```
0.  user types a sentence in Claude Code
    │
    │   catnip-flow skill picks up the request
    │   creates run-id (timestamp), echoes "run started"
    ▼
00. creative-director  (inline dialogue, main session)
    │   confirms subject / carrier / content_states / vibe / aesthetic
    │   writes 00-intake.json + intake-log.jsonl
    ▼
01. intent-analyst  (subagent — synthesizer)
    │   writes 01-brief.json (subject, transformation, content_states[],
    │   aesthetic_style, slug, etc.) + 01-assumptions.jsonl
    ▼
02. interaction-curator  (subagent)
    │   picks ONE entry from the 50-entry carrier-catalog
    │   writes 02-interactions.json (catalog_id + state_mapping + overrides)
    ▼
03. aesthetic-director  (subagent)
    │   for each (state × slot): writes a Y2K editorial Seedream/Seedance
    │   prompt per the house grammar (aesthetic-director.md §A-§K),
    │   invokes bin/seedream.py / bin/seedance.py via Bash to materialize
    │   writes 03-assets.json
    ▼
04. html-composer  (subagent)
    │   loads or generates 04-blueprint.md (the implementation contract),
    │   applies curator overrides, writes the single-file HTML using
    │   IMPLEMENTATION_PATTERNS.md as the vocabulary reference
    │   writes 04-blueprint.md + 04-output.html + output/<slug>.html
    ▼
05. qa-reviewer  (subagent — independent critic)
    │   reviews 04-output.html along 8 dimensions, writes 05-review.md
    │   verdict: PASS / NEEDS-FIX / FAIL
    │
    │   if NEEDS-FIX and iteration < 3 → re-dispatch html-composer with
    │   the review as context, then re-review (producer-reviewer loop)
    ▼
✅  Final report — points to ./output/<slug>.html
```

Every stage hands off via an on-disk JSON. Single-stage re-runs are possible — point the same agent at the same run-id.

## Architecture (Harness Pipeline + Producer-Reviewer)

```
.claude/agents/
├── creative-director.md      ← inline dialogue (main session, NOT a subagent dispatch)
├── intent-analyst.md         ← Stage 01 synthesizer
├── interaction-curator.md    ← Stage 02 carrier-catalog picker
├── aesthetic-director.md     ← Stage 03 prompt writer + asset materializer
├── html-composer.md          ← Stage 04 HTML builder
└── qa-reviewer.md            ← Stage 05 independent critic

.claude/skills/
├── catnip-flow/SKILL.md      ← pipeline orchestrator (auto-triggers on intent)
├── carrier-catalog/          ← 50 carrier × gesture × payoff entries
│   ├── SKILL.md
│   ├── catalog.json
│   ├── IMPLEMENTATION_PATTERNS.md   ← 8 patterns (tear/peel/scratch/...) as text knowledge
│   ├── blueprints/<id>.md           ← 9-section implementation contracts (per entry, optional)
│   └── templates/<id>.html          ← legacy scaffolds (deprecated; patterns are primary)
├── seedream/SKILL.md         ← wraps bin/seedream.py
└── seedance/SKILL.md         ← wraps bin/seedance.py

bin/
├── seedream.py               ← image generation: mock SVG by default, real Seedream 5.0 stub
└── seedance.py               ← video generation: mock animated SVG, real Seedance 2.0 stub
```

## Run trace

Every run leaves a folder at `.catnip/runs/<run-id>/`:

```
00-input.txt              verbatim user sentence
00-intake.json            creative-director conversational intake
intake-log.jsonl          per-turn dialogue log
01-brief.json             canonical creative brief
01-assumptions.jsonl      every inferred/defaulted field (audit trail)
02-interactions.json      catalog pick + state_mapping + overrides
03-assets.json            per-slot prompts + asset paths + on-screen copy
assets/<state>.svg        materialized asset files
04-blueprint.md           implementation contract for html-composer
04-output.html            final HTML (copy)
04-output.iter<N>.html    iteration history (kept on NEEDS-FIX re-runs)
05-review.md              qa-reviewer verdict + structured issue list
ref/<file>                user-uploaded reference images (if any)
```

The deliverable also lands at `output/<slug>.html` for direct opening.

## Two hard rules

1. **English-only UI chrome in the interactive HTML** — `<title>`, hints, button labels, release-tags, aria-labels — all English regardless of `brief.language`. (html-composer.md §10)
2. **Image prompts follow the editorial house grammar** — 80-130 words, single English paragraph, one harsh light source with direction, 3-4 named palette colors, one brand/magazine anchor, aspect ratio at the end. (aesthetic-director.md §A-§K)

## Extending

**Add a carrier**: register a new entry in `.claude/skills/carrier-catalog/catalog.json` (carrier × gesture × payoff + states list). Optionally drop a `blueprints/<id>.md` with the 9-section format from `blueprints/_FORMAT.md`. The composer can also generate the blueprint inline if you skip the file.

**Swap mock → real generation**: edit `call_real_seedream_api()` / `call_real_seedance_api()` in `bin/seedream.py` / `bin/seedance.py`, then export `CATNIP_SEEDREAM_API_KEY` (and set `CATNIP_SEEDREAM_MODE=real`). Nothing else in the pipeline changes.

**Adjust review strictness**: edit `qa-reviewer.md`'s verdict logic (§ Stop conditions). Default: PASS = 0 critical + ≤ 2 important; NEEDS-FIX = ≥ 1 critical OR ≥ 3 important.

## House style

- Aesthetic vocabulary lives in English (Seedream/Nano Banana prompt-friendly).
- Type: PP Editorial New for display, PP Neue Montreal for body — system fallbacks only (no Google Fonts, no CDN).
- Mobile-first vertical 2:3, max-width 480px. Root fills the parent host container — NO `vh`/`vw`/`dvh`, NO `position: fixed` for app UI.
- Pointer Events for touch+mouse parity. Keyboard fallbacks where the gesture allows.
