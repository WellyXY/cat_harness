# Blueprint: polaroid-flick (Polaroid 顯影 / shake-to-develop polaroid)

## 1. Page shell

Mobile vertical 9:16 single-page HTML. Background is a dark wood-grain or felt surface (`#1a1410`), evoking a "tabletop where you just took a polaroid". Center-screen sits the polaroid object (described in §2). Font stack: `'Helvetica Neue', Helvetica, 'Arial', system-ui, sans-serif` for any UI text; no Google Fonts. Palette: cream polaroid frame `#f4f0e6`, polaroid border ink `#e8e2d0`, undeveloped chemistry haze gray `#a8a4a0`, fully-developed image inherits whatever the selfie asset provides. Add a subtle radial vignette over the background to focus attention on the polaroid.

## 2. Asset slots

- **selfie_image** (832×832, square within the polaroid window) — the actual selfie content. In `s0` it's invisible/hidden under the chemistry haze; emerges progressively across `s1`→`s2`.
- **polaroid_strip** (cream-colored polaroid border with the thick white bottom strip) — drawn in CSS, not an asset, so the proportions are exact.

## 3. Default state

`s0_blank` — the polaroid sits centered, scaled to ~78% of viewport width, tilted ~−3°. The image window is fully filled by an opaque chemistry haze (CSS gradient mixing `#cfcac3` and `#a8a4a0` with subtle noise). The bottom white strip shows a small hand-written date in cursive (CSS-drawn via SVG path), e.g. today's date.

Optional ambient motion: very slow ±0.5° wobble of the polaroid (CSS keyframes, 6s loop). Hint at "still developing".

## 4. Interaction inputs

The polaroid element listens for shake-emulation gestures:

- **Pointer-based**: track horizontal pointer velocity. Two rapid left↔right pointer-down + drag + pointer-up cycles within ~1.5s count as "two flicks".
- **Accelerometer (mobile)**: if `DeviceMotionEvent.requestPermission` is available and granted, listen for shake events (accel magnitude > 12 m/s² twice within 1.5s).
- Pointer-based is the canonical input — accelerometer is bonus.

Each flick increments a developer counter. State transitions:
- 1 flick → `s1_half_developing`
- 2 flicks (within 1.5s of the first) → `s2_revealed`

## 5. State machine

### `s0_blank` (initial)
Image window: chemistry haze fully opaque (opacity 1). Selfie underneath invisible.

### `s1_half_developing` (after 1st flick)
Trigger: 1 flick detected.
Visuals:
- Polaroid does a fast tilt (~+8° → back to −3°) over 320ms with cubic-bezier(.4,1.6,.5,1) — like the physical motion of being flicked.
- Chemistry haze opacity drops from 1.0 → 0.5 over 600ms.
- Selfie underneath becomes partially visible — apply a strong gaussian blur (16px) + slight grayscale, decreasing as time passes.
- Subtle horizontal "develop streaks" overlay (slight darker bands at ~20% height) fade in for atmosphere.
- Haptic: `navigator.vibrate(20)` if available.

### `s2_revealed` (after 2nd flick)
Trigger: 2nd flick within 1.5s of the 1st.
Visuals:
- Polaroid tilts again (~−8° this time) on the same 320ms spring.
- Chemistry haze opacity drops from 0.5 → 0 over 800ms.
- Selfie blur reduces from 16px → 0 in parallel.
- Grayscale 0%, full color.
- A soft drop shadow appears under the polaroid (it "settled").
- Haptic: `navigator.vibrate([10, 30, 20])` — a small celebratory pattern.
- Hint text at top fades out; bottom shows a small "reset" affordance.

### Edge cases
- If only 1 flick happens and 1.5s passes → state stays at `s1_half_developing`. User can still trigger 2nd flick later to fully develop.
- Multiple rapid flicks beyond 2 → ignored, no further effect (already revealed).

## 6. Feedback

- Haptic: 1 short pulse on 1st flick (20ms), 3-pulse pattern on 2nd flick (10/30/20ms)
- Visual: polaroid tilt + haze opacity is the primary feedback
- Sound: none in v1
- Subtle "develop hiss" SVG-noise filter on the haze could be added if time allows

## 7. Reset / replay

Bottom-center subtle text button: `Re-shoot` in Helvetica 11pt, hairline letter-spacing, color `rgba(244,240,230,0.55)`. Tap it to reset to `s0_blank` with all CSS transitions disabled momentarily (instant reset), then restored after 100ms. Polaroid tilt jiggles slightly to confirm reset.

## 8. UI affordances

- Top center hint text in `s0`: `Shake to develop ↔` (Helvetica 13pt, cream `rgba(244,240,230,0.6)`)
- Hint stays through `s1`, hides during `s2` transition
- Bottom: small `Re-shoot` affordance (always-visible after `s2`, hidden in `s0` and `s1`)
- No top app-bar, no nav

## 9. Technical constraints

- Single self-contained HTML file
- All CSS + JS inline
- Selfie SVG inlined verbatim into the image-window div (the SVG's content IS the visual)
- Mobile-first 9:16 with `dvh` units
- Pointer Events for the flick detection; `DeviceMotionEvent` opt-in for accelerometer
- No external CDN, no Google Fonts
- Helvetica system fallback stack must look clean without Helvetica Neue installed
- Accessibility: polaroid has `role="button" aria-label="Polaroid — shake to develop"`. Keyboard fallback: pressing the **Space bar** counts as one flick (so two Space presses develop the photo).
