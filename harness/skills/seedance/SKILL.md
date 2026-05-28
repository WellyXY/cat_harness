---
name: seedance
description: Video generation tool wrapping Seedance 2.0. Aesthetic-director invokes the CLI tool `bin/seedance.py` via Bash to produce each video asset. Currently runs in mock mode (animated SVG); switch to real API by editing `call_real_seedance_api()` and setting `CATNIP_SEEDANCE_MODE=real` + `CATNIP_SEEDANCE_API_KEY`.
---

# Seedance — video generation tool

A real CLI tool, not an inline-instruction skill. Lives at `bin/seedance.py`.

Use whenever the chosen interaction needs a moving asset (none of the v1
templates require it yet — they're all image-driven — but the path is
ready for future templates that do).

## Invocation

```
python3 bin/seedance.py \
  --run-id <run-id> \
  --slot <slot_label> \
  --prompt "<full prompt>" \
  --motion "<motion hint, e.g. 'slow zoom in'>" \
  --width 832 --height 1280 \
  --out .catnip/runs/<run-id>/assets/<slot>.svg
```

Output path:
- In `mock` mode: animated `.svg` (CSS-driven 2–4s loop)
- In `real` mode: raw `.mp4` bytes from Seedance 2.0 (caller writes them verbatim)

In real mode the html-composer should produce `<video autoplay muted loop
playsinline>` instead of inline SVG — encode the file as base64 data URI.

## Switching to real Seedance 2.0

1. Edit `bin/seedance.py` → `call_real_seedance_api()`.
2. Seedance is async — submit a job, poll for status, then download the
   resulting MP4. A skeleton is in the docstring.
3. Export key: `export CATNIP_SEEDANCE_API_KEY="ark-xxxxxxxx"`
4. Re-run the pipeline with `CATNIP_SEEDANCE_MODE=real` exported (or pass `--mode=real` per call).
