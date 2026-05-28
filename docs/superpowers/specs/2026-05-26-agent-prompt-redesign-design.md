# Catnip Harness · Agent Prompt Redesign

**Date**: 2026-05-26
**Status**: Design (pending implementation plan)
**Scope**: Harness backend only — agent prompts, brief schema, dialogue checklist. Studio frontend, backend spawn, and live event rendering are explicitly out of scope.

---

## 1. Problem

The current 4-agent pipeline runs from a single sentence directly to autonomous execution. Each agent prompt is ~40–70 lines — short, generic, and missing the explicit thinking dimensions a designer would walk through.

Concretely, given an input like:

> "幫我生成一個長按氣球爆炸，每次爆炸之後畫面中會產生一個畫面被炸開的示意圖，同時在爆炸之後顯示一個呈現矇逼的表情，人物頭髮呈現誇張被炸開花的風格，基於 80, 90 年代的風格來生成這個內容"

the current pipeline does NOT think about:

| Missing dimension | Why it matters |
|---|---|
| **Carrier** (the visual object the interaction is anchored to — here, a balloon) | Long-press on a balloon ≠ long-press on a card. Visual treatment must be carrier-shaped, not interaction-template-shaped. |
| **Content state machine** (the sequence of visual states — intact → charging → burst → aftermath) | Without explicit states, "before/after" collapses into one transition. The user wanted four moments. |
| **Style era** (80s/90s halftone vs VHS vs ink-line) | The aesthetic vocabulary varies wildly inside "80s/90s" — needs disambiguation. |
| **Reference assets** (selfie for the dazed-face moment) | The output needs the user's identity baked in; the pipeline never asks. |
| **Adapting templates to carrier** (rendering long-press as a balloon-shape instead of a square card) | Otherwise the visual is always Catnip's default card UI. |

The user wants:

1. Agents that **explicitly reason** across these dimensions
2. A **multi-turn conversational intake** that asks for missing pieces (always ref image)
3. Interactions constrained to **the 13 in the catalog**, but free combinations with **arbitrary carriers** and **multi-state content transitions**

## 2. Goals & non-goals

**Goals**

- Add multi-turn conversational intake before the autonomous pipeline kicks off
- Restructure each agent prompt to ~200–300 lines with explicit thinking checklists + a worked example
- Expand the brief schema to make `carrier` and `content_states[]` first-class
- All five agents reference the SAME worked example ("balloon burst, 80s") so the quality bar is anchored
- Implementation does NOT change the existing studio frontend, the backend spawn behavior, or the events.jsonl tool-use timeline

**Non-goals**

- Studio UI changes (chat panel, ref-image upload widget) — handled in a later spec
- Spawn-side multi-turn support (`claude -p` is non-interactive; dialogue runs in main session only) — out of scope
- Real Seedream/Seedance API integration — already addressed by `bin/seedream.py` & `bin/seedance.py`
- Architectural pattern change (still Pipeline; no QA loop yet)

## 3. New pipeline shape

```
[user input + ref-image upload]
    │  (in Claude Code main chat — multi-turn)
    ▼
[stage 00] creative-director       ← NEW, conversational
    │       ↳ chats with user until brief is complete
    │       ↳ writes .catnip/runs/<id>/intake-log.jsonl per turn
    │       ↳ writes .catnip/runs/<id>/00-intake.json when done
    ▼
[stage 01] intent-analyst          ← BEEFED
    │       ↳ reads 00-intake.json + dialogue transcript
    │       ↳ synthesizes structured 01-brief.json
    ▼
[stage 02] interaction-curator     ← BEEFED
    │       ↳ picks 1-3 interactions + maps each to carrier + state machine
    │       ↳ writes 02-interactions.json (expanded schema)
    ▼
[stage 03] aesthetic-director      ← BEEFED
    │       ↳ per state writes one carrier+content prompt
    │       ↳ invokes bin/seedream.py / bin/seedance.py via Bash
    │       ↳ writes 03-assets.json + echoes prompts to chat
    ▼
[stage 04] html-composer           ← BEEFED
    │       ↳ adapts chosen template to carrier shape
    │       ↳ wires state machine transitions
    │       ↳ writes output/<slug>.html
    ▼
output/<slug>.html
```

**Mechanical note**: a Claude Code subagent cannot do multi-turn dialogue (each dispatch is one round-trip). So `creative-director` is NOT dispatched via the `Agent` tool. Its definition lives at `.claude/agents/creative-director.md` for organizational consistency (and so Claude Code surfaces it in the skill list) but the `catnip-flow` skill instructions explicitly tell the main session: "read this file and conduct the dialogue inline; do NOT dispatch it as a subagent". When the brief is complete, the main session dispatches `intent-analyst` (a real one-shot subagent) which synthesizes the JSON.

If a future user accidentally invokes `Agent(subagent_type=creative-director, ...)` directly, the subagent's own prompt body opens with a refusal — pointing the caller back to catnip-flow's main-session dialogue mode. This keeps the file useful as a guide without misuse.

## 4. Expanded brief schema (`01-brief.json`)

Bold = new fields.

```json
{
  "user_sentence": "<verbatim, possibly multi-line>",
  "run_id": "<UTC YYYYMMDD-HHMMSS>",
  "subject": "self-portrait | object | scene | abstract",
  "carrier": "balloon",
  "transformation": "intact balloon → exploded with dazed face emerging",
  "content_states": [
    { "id": "s0_intact",    "name": "balloon hovering",          "desc": "<short visual description>" },
    { "id": "s1_charging",  "name": "balloon stretching",        "desc": "<...>" },
    { "id": "s2_burst",     "name": "comic-book explosion",      "desc": "<...>" },
    { "id": "s3_aftermath", "name": "dazed face + crazy hair",   "desc": "<...>" }
  ],
  "vibe": ["80s-90s", "comic-book burst", "saturated halftone"],
  "interaction_intent": "long-press to charge, release to burst",
  "aesthetic_style": "<English, magazine-grade — single paragraph absorbed verbatim downstream>",
  "ref_image_path": ".catnip/runs/<id>/ref/selfie.jpg",
  "language": "zh-TW",
  "title_hint": "氣球轟爆",
  "slug": "balloon-burst-80s"
}
```

New constraints:

- `carrier` is **free text** (no catalog) — `aesthetic-director` translates into prompt language; `html-composer` interprets to adapt template shape
- `content_states[]` MUST have ≥ 2 entries. Most flows have 2–4. Each state is a discrete visual moment the user will see
- `ref_image_path` is **REQUIRED** if `subject == self-portrait`; optional otherwise. Stored under `.catnip/runs/<id>/ref/`

## 5. Stage 00 — `creative-director` (NEW, conversational)

### 5.1 Role

Hold a multi-turn dialogue with the user until the brief checklist is filled. Then write the raw intake artifact and hand off.

### 5.2 Checklist (the agent's internal state)

```
□ user_sentence            — captured from the first turn
□ subject                  — inferred or asked
□ carrier                  — free text; ASK if not implicit in input
□ interaction_intent       — gesture hint; ASK only if user mentions one, else "auto"
□ content_states           — ASK to enumerate at least the start and end states
□ style                    — ASK to disambiguate if vibe term is broad (e.g. "80s" → halftone? VHS? MTV?)
□ ref_image                — ALWAYS ASK if subject == self-portrait or user implies their own face/body
□ language                 — inferred from user's input language
```

### 5.3 Per-turn algorithm

```
1. Parse the user's latest message + uploaded files
2. Update the checklist (mark items satisfied or partial)
3. Identify the SINGLE most important unfilled item
4. Ask one focused question OR (if all filled) summarize the brief and ask
   for "開工 / proceed" confirmation
5. Append a turn entry to .catnip/runs/<id>/intake-log.jsonl
```

### 5.4 Question prioritization

1. `ref_image` (always required if subject is self/portrait) > everything else
2. `carrier` (if not in initial sentence)
3. `content_states` (at least start + end if not enumerated)
4. `style` disambiguation (only if vibe term is genuinely ambiguous)
5. `interaction_intent` (LOW — only confirm if user explicitly named a gesture)

### 5.5 Hard rules

- **Never ask more than 1 question per turn.** Multi-question messages overwhelm.
- **Never ask about something the user already said.** Re-parse before each turn.
- **Cap the dialogue at 6 turns.** If still missing info after 6 turns, fill defaults and proceed.
- **Always confirm before handing off** ("Brief 完整。要不要先讓我把整份 brief 唸給你聽再開工？或直接動工：「開工」").

### 5.6 Output artifacts

- `.catnip/runs/<id>/intake-log.jsonl` — one entry per turn: `{turn, role, content, checklist_state}`
- `.catnip/runs/<id>/00-intake.json` — final consolidated draft (passed to intent-analyst):
  ```json
  {
    "run_id": "<id>",
    "checklist": { "carrier": true, "ref_image": true, ... },
    "raw_dialogue_summary": "<consolidated narrative paragraph>",
    "fields": {
      "user_sentence": "...",
      "carrier": "balloon",
      "interaction_intent": "long-press to charge, release to burst",
      "content_states_draft": ["intact", "charging", "burst", "aftermath"],
      "style_hints": ["80s halftone", "comic-book"],
      "ref_image_path": ".catnip/runs/<id>/ref/selfie.jpg",
      "language": "zh-TW"
    }
  }
  ```

## 6. Stage 01 — `intent-analyst` (BEEFED)

### 6.1 New role

No longer parses raw sentence. Now SYNTHESIZES: takes `00-intake.json` + `intake-log.jsonl`, produces the canonical `01-brief.json` (the expanded schema in §4).

### 6.2 Explicit thinking checklist (in the prompt)

```
For each field in the brief schema:
  1. Does the intake give us this verbatim?     → copy it
  2. Does the intake imply this?                → infer it
  3. Does the intake leave this open?           → apply documented default + record assumption
```

Special transforms:

- `aesthetic_style` is rewritten from `style_hints[]` into a single dense English paragraph following the magazine-prompt vocabulary (lens / lighting / palette / texture / reference). This is the field downstream agents inherit verbatim.
- `content_states[]` is normalized: each draft string → `{id, name, desc}` with a stable id for downstream references.
- `slug` is generated from `title_hint` (kebab-case ASCII).

### 6.3 Output contract

`01-brief.json` per §4 schema, plus a sidecar `01-assumptions.jsonl` recording any fields the analyst had to infer/default.

## 7. Stage 02 — `interaction-curator` (BEEFED)

### 7.1 New responsibilities

1. Pick 1–3 interactions from the 13 catalog entries
2. For each pick, map it to the brief's `carrier` and `content_states`
3. Decide composition mode (single / layered / sequential)

### 7.2 Explicit thinking checklist

```
For each catalog entry:
  □ Does its gesture match `interaction_intent` if user specified one?
  □ Does its payoff type match the brief's transformation feel?
  □ Does its temporal_feel suit the content state count?
  □ Can it be visually anchored on the brief's carrier?
  □ How would its slots map to the brief's content_states?

Then:
  □ Pick the smallest viable set
  □ For each pick, declare its carrier_treatment (how the template visual adapts to carrier)
  □ For each pick, declare its state_mapping (which state goes in which slot)
```

### 7.3 Output schema (`02-interactions.json`)

Expanded:

```json
{
  "run_id": "<id>",
  "selected": [
    {
      "id": "long-press",
      "role": "primary",
      "why": "<one-sentence justification>",
      "carrier_treatment": "Template's central card replaced by a SVG balloon. Pointer hold inflates+deforms the balloon SVG; release triggers the burst overlay.",
      "state_mapping": {
        "before_image":   "s0_intact",
        "during_image":   "s1_charging",
        "burst_overlay":  "s2_burst",
        "after_image":    "s3_aftermath"
      }
    }
  ],
  "composition": "single | layered | sequential",
  "sequence_note": "<...>"
}
```

The new `carrier_treatment` and `state_mapping` fields are what unlock the html-composer to actually adapt visuals.

### 7.4 Slot invention rule

`state_mapping` keys MAY be slot names that **do not exist** in the chosen template (e.g. `during_image`, `burst_overlay`). When that happens, the curator is signaling that the chosen template's default 2-state pattern needs extending. This is allowed — html-composer is responsible for splicing the new slots into the template (see §9.4). The curator MUST still include all of the template's REQUIRED default slots in `state_mapping` (so they get filled); inventive slots are additive, not replacements.

## 8. Stage 03 — `aesthetic-director` (BEEFED)

### 8.1 New responsibilities

For EACH `content_state` × selected interaction's slot, write ONE prompt. Invoke `bin/seedream.py` (or `bin/seedance.py`) via Bash. Echo all prompts in markdown to chat. Output `03-assets.json`.

### 8.2 Explicit thinking checklist (per slot)

```
1. Which content_state does this slot represent?
2. What's the carrier's visual treatment in this state? (intact balloon vs deformed vs burst)
3. What CONSTANTS carry across all states? (same balloon material, same background, same lighting)
4. What CHANGES? (deformation amount, color shift, comic effects overlay)
5. Style application: how does the brief's era/palette specifically show in this state?
6. Reference image integration: if state involves a face/body, MUST reference ref_image_path
7. Lens / framing / aspect — same across all states for through-line
```

### 8.3 Prompt construction template (used per slot)

```
<shot type + carrier in current state>, <lens + framing>, <lighting>,
<palette + texture>, <era + style references>, <reference image cue if applicable>,
consistent with: <constants from §8.2.3>.
```

### 8.4 Tool invocation rule

```
For each asset:
  python3 bin/seedream.py \
    --run-id <id> --slot <state_id> --prompt "<the constructed prompt>" \
    --width 832 --height 1280 \
    --out .catnip/runs/<id>/assets/<state_id>.svg
```

### 8.5 Prompt echo format

In the agent's final chat reply (per existing requirement), echo ALL prompts in this format:

```markdown
### Image prompts (4 slots)

**[s0_intact]** (832 × 1280) · seedream
> <prompt verbatim>

**[s1_charging]** (832 × 1280) · seedream
> <prompt verbatim>

**[s2_burst]** (832 × 1280) · seedream
> <prompt verbatim>

**[s3_aftermath]** (832 × 1280) · seedream
> <prompt verbatim>

### Copy
- title: <...>
- hint: <...>
- ...
```

### 8.6 Output schema (`03-assets.json`)

```json
{
  "run_id": "<id>",
  "assets": [
    {
      "state_id": "s0_intact",
      "slot": "before_image",
      "kind": "image",
      "prompt": "<verbatim>",
      "mock_path": ".catnip/runs/<id>/assets/s0_intact.svg",
      "alt": "<accessibility text>",
      "dimensions": [832, 1280]
    },
    ...
  ],
  "copy": {
    "title": "<...>", "hint": "<...>", "release_hint": "<...>", "credit": "<...>"
  }
}
```

## 9. Stage 04 — `html-composer` (BEEFED)

### 9.1 New responsibilities

1. Read chosen template AND brief AND `02-interactions.json` (for `carrier_treatment` + `state_mapping`)
2. Substitute slots — but ALSO apply `carrier_treatment` directives to morph template visuals
3. Wire state machine: implement transitions between `content_states[]`
4. Write single-file HTML to `output/<slug>.html`

### 9.2 Explicit thinking checklist

```
1. Which template? (from interactions[].id → templates/<id>.html)
2. What's the template's default visual? (typically a centered card)
3. How does carrier_treatment override that default? (e.g. card → SVG balloon)
4. How many states does state_mapping declare?
5. Does the template's existing JS support N states, or does it need extension?
6. How are state assets inlined? (SVG inline; <video> base64 for kind=video)
7. Style fidelity — does the brief's era show in the page chrome
   (typography weight, color accents) beyond just the SVG content?
8. Mobile-first vertical viewport preserved?
9. All `{{slot}}` placeholders filled? (any leftover = failure)
```

### 9.3 Template adaptation principles

- The template file is the STRUCTURE (JS state machine, gesture handlers, layout)
- The brief's `carrier_treatment` text is INTERPRETED to override CSS/HTML for the visual layer
- The composer may add CSS variables / extra elements / additional state classes to the template body — but must not remove its functional JS
- If `carrier_treatment` would conflict with the template (e.g. carrier "infinite scroll feed" with the long-press template), composer downgrades carrier treatment with a comment, doesn't break the JS

### 9.4 Handling invented slots

When `state_mapping` (§7.4) references a slot name NOT in the template's default placeholders, the composer:

1. Locates the most semantically similar existing slot (e.g. `during_image` ≈ a new layer above `before_image`)
2. Adds a new `<div class="layer X">…</div>` to the template body, inlining the corresponding asset
3. Extends the template's JS state machine: adds a CSS class transition that reveals/hides this new layer at the appropriate `--progress` threshold (e.g. `during_image` shows when `0.3 < --progress < 0.9`, `burst_overlay` shows when `--progress >= 0.95 && --progress < 1.05`)
4. Records every inserted slot in an HTML comment near the top of the output: `<!-- catnip: inserted slot 'burst_overlay' (state s2_burst) — fades in at progress 0.95 -->`

If the composer can't figure out where an invented slot belongs, it inlines the asset in a hidden `<div data-orphan-slot>` block and logs the issue rather than failing.

## 10. The balloon worked example (anchors every prompt)

Each of the 5 agent prompt files embeds the SAME worked example — but only the section relevant to that agent's stage. This is the quality anchor.

The example, in full:

**Input** (turn 1, from user):
> "幫我生成一個長按氣球爆炸，每次爆炸之後畫面中會產生一個畫面被炸開的示意圖，同時在爆炸之後顯示一個呈現矇逼的表情，人物頭髮呈現誇張被炸開花的風格，基於 80, 90 年代的風格來生成這個內容"

**creative-director's dialogue**:
- Turn 2 (agent): summarize parsed dimensions, ask for ref image
- Turn 3 (user): uploads selfie
- Turn 4 (agent): ask "80s/90s 偏好哪種視覺？ a) MTV 飽和原色 + halftone b) 復古少年漫 inked 線條 c) VHS 過曝"
- Turn 5 (user): "a"
- Turn 6 (agent): confirm brief, ask "開工?"
- Turn 7 (user): "開工"

**intent-analyst output** (`01-brief.json`):
```json
{
  "user_sentence": "幫我生成一個長按氣球爆炸…",
  "subject": "self-portrait",
  "carrier": "helium balloon — single, hovering at chest height",
  "transformation": "intact balloon → progressively stretched → comic-book burst with halftone dust ring → subject's stunned face revealed underneath, hair styled in radial 'explosion'",
  "content_states": [
    { "id": "s0_intact",    "name": "balloon hovering",     "desc": "single rubber balloon, saturated primary red, soft sheen, slight bobbing motion" },
    { "id": "s1_charging",  "name": "balloon stretching",   "desc": "balloon elongated, surface tension visible, faint creak, color slightly darkening" },
    { "id": "s2_burst",     "name": "comic-book explosion", "desc": "halftone dot ring, jagged comic 'BOOM' lettering, paper-burst confetti shards" },
    { "id": "s3_aftermath", "name": "dazed face + 炸開花",   "desc": "subject's face from ref image, eyes spiraled and mouth agape; hair radiating outward in 8 thick comic-book locks; soot smudge on cheek; saturated halftone background" }
  ],
  "vibe": ["80s-90s comic", "saturated MTV halftone", "comic-burst typography"],
  "interaction_intent": "long-press to charge, release to burst",
  "aesthetic_style": "Saturated MTV-era primary palette (#e92c2c red, #f9d423 yellow, #1ec0ff cyan), CMYK halftone dot texture overlay across every plate, thick black ink contours, 80s-90s comic-book burst typography. Lit flat with hard rim. Identity preserved from ref image. Anamorphic 4:3-aspect framing inside a 9:16 viewport for pop-magazine feel.",
  "ref_image_path": ".catnip/runs/<id>/ref/selfie.jpg",
  "language": "zh-TW",
  "title_hint": "氣球轟爆",
  "slug": "balloon-burst-80s"
}
```

**interaction-curator output** (`02-interactions.json`):
```json
{
  "selected": [{
    "id": "long-press",
    "role": "primary",
    "why": "User said 長按; brief's transformation is a slow-build then release. Perfect long-press fit.",
    "carrier_treatment": "Replace the template's centered card with a SVG balloon (red, sheen, knot at bottom). During hold, scale-Y the balloon (1.0 → 1.5) and shift hue darker. On commit, fade the balloon out and crossfade into the comic burst overlay (s2_burst SVG), then settle into s3_aftermath.",
    "state_mapping": {
      "before_image":  "s0_intact",
      "during_image":  "s1_charging",
      "burst_overlay": "s2_burst",
      "after_image":   "s3_aftermath"
    }
  }],
  "composition": "single",
  "sequence_note": "Single interaction with 4-state visual; the long-press template's progress-driven cross-fade is extended to a 4-state machine instead of the default 2."
}
```

**aesthetic-director output** (`03-assets.json` excerpt — one slot shown):
```json
{
  "assets": [{
    "state_id": "s2_burst",
    "slot": "burst_overlay",
    "kind": "image",
    "prompt": "Center-screen comic-book explosion graphic. Halftone CMYK dot ring expanding outward, color #e92c2c saturated red center fading to #f9d423 yellow rim. Jagged comic-book burst typography reading 'BOOM' or '砰' in thick black-outlined yellow letters across the center. Paper-burst confetti shards radiating outward, each a sharp triangle in primary palette (red / yellow / cyan / black). Background: subtle aged-newsprint texture (#fff7e0), faint half-tone density variation. No human figure visible. Thick black ink contour around every shape, like 80s-90s comic book layouts (Akira/Roy Lichtenstein-era pop sensibility). Mobile-vertical aspect 832×1280, composition centered.",
    "mock_path": ".catnip/runs/<id>/assets/s2_burst.svg",
    "dimensions": [832, 1280]
  }],
  "copy": {
    "title": "氣球轟爆",
    "hint": "長按蓄力",
    "release_hint": "💥 BOOM",
    "credit": "Catnip Issue · 002"
  }
}
```

**html-composer output** — single self-contained HTML at `output/balloon-burst-80s.html`. Template structure is `long-press.html`'s 4-state state machine, with:
- The default centered card replaced by an inline SVG of a red balloon (carrier_treatment)
- A new CSS transform mapping `--progress` to balloon scale-Y + hue shift (s0 → s1)
- An additional crossfade phase at progress = 1.0 that briefly shows s2_burst overlay before settling into s3_aftermath
- Page chrome: halftone background texture, 80s-style typography for title + hint

## 11. File-by-file delta

| Path | Change |
|---|---|
| `.claude/agents/creative-director.md` | NEW. ~250 lines. Contains role + checklist + per-turn algorithm + question prioritization + balloon-example dialogue script. Consumed by main session via catnip-flow, not dispatched. |
| `.claude/agents/intent-analyst.md` | REWRITTEN. ~220 lines. New role: SYNTHESIZER. Includes the §4 schema + the balloon-example brief output. |
| `.claude/agents/interaction-curator.md` | REWRITTEN. ~230 lines. New thinking checklist (§7.2) + balloon-example interactions output. |
| `.claude/agents/aesthetic-director.md` | REWRITTEN. ~280 lines. Per-slot thinking checklist (§8.2) + balloon-example assets output + prompt-echo format. |
| `.claude/agents/html-composer.md` | REWRITTEN. ~220 lines. Carrier-adaptation checklist (§9.2) + balloon-example HTML adaptation walkthrough. |
| `.claude/skills/catnip-flow/SKILL.md` | UPDATED. New stage 00 (creative-director dialogue loop). Existing stages 01-04 mostly unchanged textually but reference the new schemas. |
| `.catnip/runs/<id>/00-intake.json` | NEW artifact. |
| `.catnip/runs/<id>/intake-log.jsonl` | NEW artifact. |
| `.catnip/runs/<id>/01-assumptions.jsonl` | NEW artifact (sidecar to brief, records inferred defaults). |

No other files are touched. Studio, backend, mock tools, interaction-library are untouched.

## 12. Migration / back-compat

- Old runs (`20260526-180500`, `20260526-184500`, `20260527-053500`) keep their old-schema JSON; studio renders them fine because it tolerates missing new fields
- New runs always use the expanded schema
- The studio's stage 03 tool-call timeline keeps working — events.jsonl format unchanged

## 13. Risks & mitigations

| Risk | Mitigation |
|---|---|
| 200–300-line prompts hit Claude Code's subagent context budget | Each subagent loads only its own prompt; 200-300 lines is well within limits. Tested mentally against existing 60-line baseline ×4 — still under 2k lines total. |
| Worked example drift between agents (5 copies of "balloon-burst-80s") | Each agent only embeds the section relevant to its own stage, not the entire example. Sections quoted from §10 above are stable text. |
| User skips ref image, breaks self-portrait flow | creative-director's hard rule §5.5 makes ref image mandatory for self-portrait subject; agent loops until provided or user explicitly says "no selfie, use generated face". |
| Multi-turn dialogue can't run in studio Send (`-p` is non-interactive) | Out of scope. Main Claude Code chat handles dialogue. Studio's Send still works for single-shot users who provide everything in one sentence. |
| html-composer can't fully realize every `carrier_treatment` | Composer downgrades gracefully — applies what it can, comments what it skipped. Doesn't break the template's JS. |

## 14. Success criteria

- Given the balloon input verbatim, the new pipeline produces an HTML where:
  - The user sees an actual balloon (not a generic card) responding to long-press
  - There are visible 4 distinct visual states across the interaction
  - The 80s halftone palette is consistent across all 4 state assets
  - The final aftermath uses the uploaded ref image identity
- Each agent's chat output references its part of the balloon walkthrough in a way the user can read and audit
- A second test sentence ("撕一張今日日曆，撕完跑出明天的運勢") produces a similarly layered output — proving the template generalizes
