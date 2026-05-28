---
name: carrier-catalog
description: The canonical catalog of 50 carrier × gesture × payoff combinations the Catnip system supports. Each entry is a named "interaction experience" — e.g. polaroid-flick (撕拍立得 + 顯影), scratch-card (刮開銀膜露出 selfie), paper-airplane (摺紙飛機寄出). interaction-curator picks ONE entry from this catalog per run; html-composer reads the entry's blueprint (or generates one inline if absent) to actually produce the HTML. Replaces v2's free-text `carrier_treatment` field.
---

# Carrier Catalog — 50 named experiences

A closed catalog of carrier × gesture × payoff combinations grouped into 5 categories. Curator picks from this set; composer implements based on the entry's blueprint.

## Files

- `catalog.json` — metadata for all 50 entries. Read this first.
- `blueprints/<id>.md` — detailed HTML implementation spec for select entries (bubble-style natural-language brief). Not every entry has one yet; composer generates inline if missing.

## Entry schema

```json
{
  "id": "polaroid-flick",
  "cat": 1,
  "name_zh": "Polaroid 顯影",
  "carrier": "拍立得照片",
  "gesture": "flick × 2 (左右甩動)",
  "payoff": "半顯影 → 完全顯影",
  "states": ["s0_blank", "s1_half", "s2_revealed"],
  "slots": ["selfie_image"],
  "keywords": ["拍立得", "polaroid", "顯影", "instant photo", "復古"],
  "register": ["nostalgia", "ritual", "intimate"],
  "use_for": ["selfie 顯影過程作為內容", "重現 instant camera 儀式"],
  "has_template": false,
  "has_blueprint": true
}
```

### Field meanings

| Field | What |
|---|---|
| `id` | kebab-case, unique. Curator outputs this. |
| `cat` | category 1-5. 1=承載 / 2=揭露 / 3=修飾 / 4=收納傳遞 / 5=混合 ritual. |
| `gesture` | the primary motion. Vocabulary broader than the 13 atomic templates: flick / pinch / drag / scrub / shake / tap / long-press / swipe / multi-stage. |
| `states` | the visual moments. Min 2, typical 3-4, ritual entries up to 6. |
| `slots` | what asset slots the entry needs. Almost always includes `selfie_image`. May include `metadata_strip`, `signature`, `postmark`, `stamp_glyph`, etc. |
| `keywords` | what brief signals (terms in user_sentence / vibe / transformation) match this entry. |
| `register` | emotional/temporal register — helps curator match brief's mood. |
| `use_for` | when curator should pick this entry. |
| `has_template` | true if `.claude/skills/carrier-catalog/templates/<base>.html` can be reused as scaffold (with carrier adaptation). False = composer writes HTML from scratch using the blueprint. |
| `has_blueprint` | true if `blueprints/<id>.md` exists. False = composer generates blueprint inline at runtime. |

## How interaction-curator uses this catalog

Read `catalog.json`. Score every entry against the brief:
- term overlap between `brief.keywords` and `entry.keywords`
- `brief.vibe[]` overlap with `entry.register[]`
- explicit gesture match (if user named one)
- carrier coherence (does entry.carrier suit brief.subject?)

Pick exactly 1 entry. Output the id in `02-interactions.json`. (Layered/sequential composition still possible by picking a `cat:5` ritual entry that BUILDS IN multi-stage; primary case stays single.)

## How html-composer uses this catalog

After reading the curator's entry id:

1. Try `blueprints/<id>.md`. If exists → read it as the implementation spec.
2. If not, generate a fresh blueprint inline using the format documented in `.claude/skills/carrier-catalog/blueprints/_FORMAT.md` (the bubble-style natural-language spec) and write it to `.catnip/runs/<run-id>/04-blueprint.md` as a visible artifact.
3. Implement the HTML based on that blueprint.

The blueprint is intentionally human-readable — the user can audit "what was the agent told to build?" and edit the blueprint if they want to redirect.

## How to extend

To add a 51st entry:
1. Add to `catalog.json` with full metadata
2. (Optional but recommended) Write `blueprints/<id>.md` — the bubble-style detailed spec
3. (Optional) Add a template under `.claude/skills/carrier-catalog/templates/` if reuse is intended

To grow blueprint coverage:
- Start with the highest-frequency entries (curator-picked most often)
- Hand-tune their blueprints once → composer reads them verbatim
- Quality bar matches the example bubble spec at the top of blueprints/_FORMAT.md
