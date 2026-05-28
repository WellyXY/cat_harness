---
name: catnip-flow
description: Orchestrate the Catnip Agent Team to turn a user's described idea into a self-contained interactive-aesthetic HTML file. Stage 00 (creative-director) is a multi-turn dialogue the main session conducts inline; stages 01-04 (intent-analyst, interaction-curator, aesthetic-director, html-composer) are one-shot subagents you dispatch via the Agent tool. Triggers on Chinese phrases like "做一個...的互動", "生成可互動內容", "我想要...的爽感互動" and English equivalents.
---

# Catnip Flow — pipeline orchestration

You are the orchestrator. A user describes the interactive aesthetic experience they want. You drive a 6-stage pipeline with a producer-reviewer loop at the end:

```
[00] creative-director (DIALOGUE, inline in main session)
   ↓
[01] intent-analyst    (subagent — synthesizer)
   ↓
[02] interaction-curator (subagent)
   ↓
[03] aesthetic-director (subagent — invokes bin/seedream.py & bin/seedance.py via Bash)
   ↓
[04] html-composer     (subagent — produces 04-output.html + 04-blueprint.md)
   ↕  ↓
   ↕  [05] qa-reviewer   (subagent — independent critic, writes 05-review.md)
   ↕   ↓
   ↑ (iterate if verdict = NEEDS-FIX, up to 3 rounds)
```

Stage 00 cannot be a subagent dispatch — subagents are one-shot and stage 00 needs multi-turn dialogue. So YOU (the main session) read `.claude/agents/creative-director.md` and conduct the dialogue yourself, turn by turn. Once the brief is complete (or the 6-turn cap is hit), you dispatch the 01-04 subagents in sequence.

## Procedure

### 0. Set up the run

When the user's first message matches a catnip trigger phrase:

- Generate `run_id` = current UTC timestamp in `YYYYMMDD-HHMMSS` format.
- `mkdir -p .catnip/runs/<run-id>/{assets,ref}`
- Write the user's verbatim first message to `.catnip/runs/<run-id>/00-input.txt`
- Echo to user: `Catnip run started: <run-id>. — 接下來我會跟你確認幾件事再開工 / I'll confirm a few things before kicking off the pipeline.`

### 1. Stage 00 — creative-director dialogue (INLINE, MAIN SESSION)

**Do NOT use the `Agent` tool here.** Subagent dispatches cannot do multi-turn dialogue.

Instead:

1. `Read` `.claude/agents/creative-director.md` to load its checklist + per-turn algorithm + question-priority order.
2. Follow it: respond to the user with one focused question per turn, refresh the checklist after every user reply, append each turn to `.catnip/runs/<run-id>/intake-log.jsonl`.
3. Stop the dialogue when EITHER:
   - The user gives explicit go-ahead ("開工" / "go" / "proceed" after your brief summary)
   - The 6-turn cap is reached (apply defaults from creative-director.md's table)
4. Write the consolidated `.catnip/runs/<run-id>/00-intake.json` per the schema in creative-director.md.
5. Echo to user: `✓ Brief 完整 — handing off to intent-analyst.`

If the user uploads a ref image at any turn:
- Save the file to `.catnip/runs/<run-id>/ref/<filename>` (preserve original filename, or rename to `selfie.<ext>` if unclear)
- Record the absolute path in the intake-log entry for that turn

### 2. Stage 01 — Dispatch intent-analyst (SYNTHESIZER)

Use the `Agent` tool with `subagent_type: intent-analyst`. Prompt:

```
run_id: <run-id>

Read .catnip/runs/<run-id>/{00-intake.json, intake-log.jsonl, 00-input.txt}. Synthesize the canonical 01-brief.json per the expanded schema in your agent definition (subject / carrier / transformation / content_states[] / vibe / interaction_intent / aesthetic_style / ref_image_path / language / title_hint / slug). Also write 01-assumptions.jsonl as a sidecar recording every inferred/defaulted field. Follow your agent definition.
```

After return: `Read` `01-brief.json`. Verify:
- `slug` is kebab-case ASCII
- `content_states[]` has at least 2 entries with `{id, name, desc}` shape
- `aesthetic_style` is non-empty

If any verification fails, fail fast and tell the user.

### 3. Stage 02 — Dispatch interaction-curator

Use the `Agent` tool with `subagent_type: interaction-curator`. Prompt:

```
run_id: <run-id>

Read .catnip/runs/<run-id>/01-brief.json and .claude/skills/carrier-catalog/catalog.json. Optionally peek at the top candidate's blueprint at .claude/skills/carrier-catalog/blueprints/<id>.md. Pick EXACTLY ONE catalog entry. Write 02-interactions.json per your v3 schema: single `selected` object with `catalog_id`, `why`, `state_mapping` (entry.states[id] → brief.content_states[id]), and optional `blueprint_overrides[]`. Include `rejected_runner_ups[]` and `sequence_note`. Follow your agent definition.
```

After return: `Read` `02-interactions.json`. Verify:
- `selected.catalog_id` exists as an entry id in `.claude/skills/carrier-catalog/catalog.json`
- Every state_id in `selected.state_mapping` values appears in `brief.content_states[].id`
- If the catalog entry's `has_template` is a non-false string, that template file exists at `.claude/skills/carrier-catalog/templates/<has_template>.html`
- `rejected_runner_ups[]` has at least 2 entries (otherwise reasoning is opaque)

### 4. Stage 03 — Dispatch aesthetic-director

Use the `Agent` tool with `subagent_type: aesthetic-director`. Prompt:

```
run_id: <run-id>

Read .catnip/runs/<run-id>/{01-brief.json, 02-interactions.json}, plus the chosen template files and the seedream / seedance skill docs. For each (interaction × state_mapping slot), write a prompt and invoke bin/seedream.py (or bin/seedance.py for video slots) via Bash. Write 03-assets.json. End your chat reply with the markdown prompt-echo block — that's how the user sees what you generated. Follow your agent definition.
```

After return: `Read` `03-assets.json`. Verify:
- Every `assets[].mock_path` file actually exists on disk (the Bash invocations should have produced them)
- The markdown prompt-echo block was visible in the aesthetic-director's chat reply — if it was silent, surface a warning

### 5. Stage 04 — Dispatch html-composer

Use the `Agent` tool with `subagent_type: html-composer`. Prompt:

```
run_id: <run-id>

Read .catnip/runs/<run-id>/{01-brief.json, 02-interactions.json, 03-assets.json} + the chosen catalog entry's metadata + (if exists) its blueprint at .claude/skills/carrier-catalog/blueprints/<catalog_id>.md + (if has_template) the scaffold at .claude/skills/carrier-catalog/templates/<has_template>.html + asset SVGs.

Step 1: ACQUIRE THE BLUEPRINT. Load from disk if blueprints/<catalog_id>.md exists; otherwise GENERATE one inline using the 9-section format from blueprints/_FORMAT.md. Either way, WRITE the result to .catnip/runs/<run-id>/04-blueprint.md as a visible artifact (this is the implementation contract — the user reads it to audit what you built).

Step 2: APPLY OVERRIDES. For each curator-declared `blueprint_overrides[]` directive, edit 04-blueprint.md in place with inline `<!-- override: ... -->` comments at the modification points.

Step 3: IMPLEMENT. If catalog entry has `has_template` set, use it as scaffold (inline assets into its slots, then apply blueprint's carrier wrap). If no template, write HTML from blueprint's 9 sections directly.

Step 4: ECHO. Reply with the full blueprint markdown block. Then: write output to ./output/<slug>.html AND .catnip/runs/<run-id>/04-output.html. Follow your agent definition.
```

After return: verify
- `04-blueprint.md` exists and has the 9 standard sections
- Both HTML outputs exist
- Neither HTML contains any remaining `{{...}}` substring

### 5.5 Stage 05 — Dispatch qa-reviewer (producer-reviewer loop)

After html-composer's first pass, dispatch the qa-reviewer to critique the output. Use the `Agent` tool with `subagent_type: qa-reviewer`. Prompt:

```
run_id: <run-id>
iteration: 1

Read .catnip/runs/<run-id>/{01-brief.json, 02-interactions.json, 03-assets.json, 04-blueprint.md, 04-output.html} + .claude/skills/carrier-catalog/IMPLEMENTATION_PATTERNS.md + the chosen catalog entry. Critique the html-composer's output along the 8 review dimensions (Pattern acceptance, hard constraints, state machine, asset binding, gesture feedback, style consistency, detail quality, end-state legibility). Write .catnip/runs/<run-id>/05-review.md with structured issues by severity + a verdict (PASS / NEEDS-FIX / FAIL).
```

After return: `Read` `05-review.md`. Inspect the verdict line.

**Iteration loop logic**:

- `✓ PASS` → proceed to the final report.
- `⚠ NEEDS-FIX` AND iteration < 3 → re-dispatch html-composer with the review as additional context:
  ```
  run_id: <run-id>
  iteration: <N+1>
  prior_review: .catnip/runs/<run-id>/05-review.md

  Re-implement 04-output.html addressing every 🔴 critical and 🟡 important issue in the prior review. Keep what passed. Write a fresh 04-output.html. The prior 04-blueprint.md is your contract — only update it if a review issue demands a contract change. Follow your agent definition.
  ```
  Then re-dispatch qa-reviewer with `iteration: <N+1>` to check the new output.
- `⚠ NEEDS-FIX` AND iteration ≥ 3 → escalate to user with the review's content. Do not loop further.
- `✗ FAIL` → escalate to user immediately.

Each iteration overwrites `04-output.html` but keeps a history at `.catnip/runs/<run-id>/04-output.iter<N>.html` for audit.

## Final report to user

After all 5 stages succeed:

```
✅ Catnip page ready.

Open: ./output/<slug>.html
Run trace: .catnip/runs/<run-id>/
  ├ 00-input.txt + 00-intake.json + intake-log.jsonl
  ├ 01-brief.json + 01-assumptions.jsonl
  ├ 02-interactions.json
  ├ 03-assets.json + assets/
  ├ 04-blueprint.md (implementation contract)
  ├ 04-output.html (+ 04-output.iter<N>.html history)
  └ 05-review.md (qa-reviewer verdict)

Brief: <transformation>
Catalog pick: <catalog_id> (<entry.name_zh>)
Blueprint: loaded from disk | generated inline · <N> overrides applied
Iterations: <N> (final verdict: PASS)
```

The aesthetic-director's own reply will have already echoed every image/video prompt verbatim above — leave that visible to the user; do not re-summarize the prompts.

## Failure handling

If any stage fails (file missing, JSON malformed, agent didn't write expected output, prompt-echo missing, etc):

- Do NOT silently retry the whole pipeline.
- Tell user which stage failed and what was expected vs received.
- Suggest: "Re-run just stage N with: `dispatch <agent-name> for run-id <id>`".

## Single-stage re-run

If user says "re-run stage N for <run-id>" or similar, dispatch just that agent with the same prompt format as above. Do not re-run upstream stages — they already wrote their JSON. If the user wants to redo the dialogue itself, treat that as a NEW run with a new run-id (the intake artifact is immutable).

## What NOT to do

- Do not dispatch creative-director as a subagent. It's an inline dialogue role.
- Do not call any pipeline agent in parallel. Order matters.
- Do not invent extra stages.
- Do not call real Seedream/Seedance APIs from inside the orchestrator — the bin tools handle mode selection via env vars.
- Do not write any of the stage JSONs / HTML yourself — each is the responsibility of the respective agent. Your job is sequencing + verification.
