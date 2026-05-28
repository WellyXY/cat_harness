---
name: seedream
description: Image generation tool wrapping Seedream 5.0. Aesthetic-director invokes the CLI tool `bin/seedream.py` via Bash to produce each image asset. Currently runs in mock mode (deterministic SVG placeholder); switch to real API by editing `call_real_seedream_api()` in the script and setting `CATNIP_SEEDREAM_MODE=real` + `CATNIP_SEEDREAM_API_KEY`.
---

# Seedream — image generation tool

A real CLI tool, not an inline-instruction skill. Lives at `bin/seedream.py`.

## Invocation

The aesthetic-director invokes this tool via the `Bash` tool:

```
python3 bin/seedream.py \
  --run-id <run-id> \
  --slot <slot_label> \
  --prompt "<full prompt>" \
  --width 832 --height 1280 \
  --out .catnip/runs/<run-id>/assets/<slot>.svg
```

This produces a single visible tool-call in the agent's transcript and an on-disk asset file. The asset is what html-composer binds in stage 04.

On success, the tool prints the output path to stdout and returns 0. On failure, it prints the error to stderr and returns 1.

## Modes

| Mode | Trigger | Behavior |
|------|---------|----------|
| `mock` (default) | none, or `--mode=mock`, or unset env | Deterministic SVG placeholder. Hash-of-prompt → gradient + prompt text overlay. No network. |
| `real` | `--mode=real`, or `CATNIP_SEEDREAM_MODE=real` | Calls `call_real_seedream_api()` in `bin/seedream.py`. Currently raises `NotImplementedError` until you plug in the actual API. |

## Switching to real Seedream 5.0

1. Open `bin/seedream.py`.
2. Replace the body of `call_real_seedream_api()` with the actual HTTP call. A skeleton for Doubao Ark (canonical Seedream host) is in the docstring.
3. Export your key: `export CATNIP_SEEDREAM_API_KEY="ark-xxxxxxxx"`
4. Re-run the pipeline with `CATNIP_SEEDREAM_MODE=real` exported (or pass `--mode=real` per call).

Nothing else in the Catnip pipeline changes — same prompt contract, same `03-assets.json` schema.
