# Implementation Patterns — production-grade reference knowledge

This document is **knowledge transfer** distilled from a production-grade interactive H5 demo. The html-composer agent **reads this as REFERENCE** when implementing tear / peel / scratch / layered-reveal mechanics. It is NOT a library to inline — it is a vocabulary of mechanical techniques the agent applies on its own.

## How the agent uses this doc

Every html-composer run:
1. Reads the catalog entry's gesture + carrier
2. Reads this PATTERNS doc to find the matching pattern(s)
3. Reads the hard constraints (in its own prompt)
4. Reads the brief (state machine + style)
5. **Implements HTML from scratch**, applying the pattern's techniques but not copy-pasting from any library

Result: every output is freshly composed; quality matches production because the agent shares the production engineer's mental model; flexibility preserved because each output is tailored.

The simplified templates in `templates/*.html` (tear / scratch / stamp / pop / etc) are LEGACY low-quality scaffolds. Composer should prefer this PATTERNS doc + from-scratch generation over those.

---

## Pattern 1 — Tear (paper torn apart at perforation)

### WHAT
A single asset (e.g. a Polaroid, a calendar page, a coupon) is torn into two physical halves along a line. The two halves visibly separate; the underlying reveal becomes visible through the gap.

### WHY this beats naive implementations
A naive tear is "two divs with clip-path: polygon() and `transform: translateX`". It looks fake because:
- The tear edge is geometrically clean (no paper fiber)
- The halves don't rotate inversely (no recoil from the tear force)
- No dust / particles to suggest fiber separation
- No depth cue (the underneath layer just appears, doesn't sit physically beneath)

Production tear has FOUR mechanical features:

### KEY TECHNIQUES

1. **Paper-fiber edge via SVG filter chain**

   Apply this filter to BOTH halves (each half has its OWN tear edge):
   ```
   <filter id="torn">
     <feTurbulence type="fractalNoise" baseFrequency="0.03" numOctaves="10" seed="<random>"/>
       → "paper_noise"
     <feDiffuseLighting in="paper_noise" surfaceScale="3" lighting-color="white">
       <feDistantLight azimuth="45" elevation="60"/>
     </feDiffuseLighting>
       → "paper"
     <feTurbulence baseFrequency="0.05" type="turbulence" numOctaves="10" seed="<random>"/>
       → "edge_noise"
     <feGaussianBlur stdDeviation="0.5" in="SourceGraphic"/>
     <feMorphology operator="erode" radius="5"/>
     <feOffset dx="-2" dy="-2"/>
     <feDisplacementMap scale="10" xChannelSelector="B" yChannelSelector="G" in2="edge_noise"/>
       → "edge"
     <feComposite in="paper" in2="edge" operator="atop"/>
     <feComposite in="SourceGraphic" in2="edge" operator="atop"/>
     <feBlend mode="multiply"/>
   </filter>
   ```

   Apply with `filter: url(#torn);` on each half. The seed should differ between halves (or randomize once per page load) so the two tear edges aren't mirror images.

2. **Inverse rotation as `--tear` grows**

   Each half has its own `transform: rotate(α deg) translate(δx, δy)` where α and δ are derived from `--tear`:
   - left half: `rotate(calc(var(--tear) * -7deg)) translate(calc(var(--tear) * -16%), calc(var(--tear) * 6%))`
   - right half: `rotate(calc(var(--tear) * 7deg)) translate(calc(var(--tear) * 16%), calc(var(--tear) * 6%))`

   The slight DOWNWARD drift (`6%`) suggests gravity acting on the now-loose halves.

3. **Dust puff at tear line**

   At the moment `--tear` crosses 0.1 → 0.4, emit ~6-10 small circles (CSS or canvas) at the midpoint of the tear line. Each circle has:
   - random initial position within ±10px of midpoint
   - radial drift outward over 600ms
   - opacity fades from 0.7 → 0
   - size 1-3px

4. **Layered reveal underneath**

   Beneath the two halves, place the underneath layer (the reveal asset) with `position: absolute; inset: 0; z-index: 0;`. It's always there but only becomes visible as the halves drift apart.

5. **Drag input**

   The tear is driven by user dragging along a diagonal perforation line. The line is a `position: absolute` element with `cursor: grab; touch-action: none`. The cumulative drag distance maps to `--tear` (0 → 1).

   `pointerdown` → start tracking; `pointermove` → accumulate Δdistance; `pointerup` → if not complete, ease `--tear` back to 0 (320ms cubic-bezier(.4,.05,.7,1)). At `--tear ≥ 1`, lock the state (no more revert).

### ANTI-PATTERNS — do NOT
- Use straight-line `clip-path: polygon()` with 4-5 points for the tear edge. Looks like cardboard scissor-cut, not paper tear.
- Use the SAME filter seed on both halves. The tear edges look mirrored.
- Skip the dust puff. The transition feels sudden / video-game.
- Use only `opacity` to reveal underneath. The halves should physically move apart.
- Use `linear` easing for the recoil. Use cubic-bezier(.4,.05,.7,1) for paper-springiness.

### ACCEPTANCE
- I should be able to tell, just from a still frame at `--tear: 0.5`, that paper is being torn (not cut).
- The two halves should look like they have weight (the downward drift, the rotation recoil).
- The reveal should feel like there's a layer underneath, not like the halves are floating in space.

---

## Pattern 2 — Peel (corner-anchored 3D paper peel)

### WHAT
A flat surface (a sticker, a postcard, a Polaroid in some treatments) is peeled away from one corner. As the user drags toward the opposite corner, the peeled portion curls over to expose its back side, and the underlying layer becomes visible.

### WHY this beats naive implementations
A naive peel is a `transform: rotateY(45deg)` on a single rectangle with a clip-path. It looks like a flat board flipping, not paper curling. Production peel has:

- A "peel line" — a straight or curved line that divides the surface into peeled and unpeeled portions. The line MOVES as the user drags.
- The peeled portion is mirrored + 3D-rotated to show its BACK side (which has its own texture / color)
- A drop shadow under the peeled portion (paper has thickness)
- A subtle reflection / gloss gradient on the back surface (fakes light catching paper)
- A back-shadow on the underlying revealed area (depth cue)

### KEY TECHNIQUES

1. **Three-layer DOM model**

   ```
   .peel-bottom    z=0   what's underneath (always visible after peel)
   .peel-back      z=1   the back side of the peeled portion (clipped to peeled area)
   .peel-top       z=2   the front side (clipped to unpeeled area)
   ```

   Each layer is full-bleed. Clipping defines what's visible per layer at any peel-line position.

2. **The peel line**

   A straight line segment from one point on the perimeter to another, both moving as the user drags. The peel line's perpendicular distance from the peel corner determines how much surface is peeled. As `--peel-distance` grows from 0 → 1, the peel line moves from "at the corner" to "fully across the diagonal".

   Implementation: track the user's drag position. Compute the line that is perpendicular to the corner-to-cursor vector and passes through the midpoint between corner and cursor. Apply two `clip-path: polygon()` declarations:
   - `.peel-top` clipped to the side containing the corner
   - `.peel-back` clipped to the side NOT containing the corner

3. **Back-side transform**

   The `.peel-back` element is the SAME content as `.peel-top` but mirrored — apply `transform: scaleX(-1)` (or scaleY if peeling from a vertical edge). Then apply an additional `rotate` matching the peel-line angle to make the curl appear continuous.

   For a 3D effect, add `transform: perspective(800px) rotate3d(<axis>, <angle>)` with the axis aligned to the peel line. The angle grows as `--peel-distance` grows.

4. **Shadow stack (3 shadows, all functions of `--peel-distance`)**

   - **Top shadow** — on the front edge where it's curling. Soft drop-shadow, offsetY ~3-6px, blur ~12-20px, alpha fades in then out (bell curve: peaks at peel-distance 0.5, falls to 0 at extremes).
   - **Back shadow** — under the peeled portion, on the underlying layer. Drop-shadow with stronger offset (8-14px) to suggest the peeled paper is held up off the surface.
   - **Bottom shadow** — on the underlying layer immediately under the peel line. Suggests light blocked by the curling paper. Use linear-gradient overlay with `mix-blend-mode: multiply`.

5. **Back reflection (gloss)**

   On the `.peel-back`, overlay a `linear-gradient(<angle>, transparent 0%, rgba(255,255,255,0.25) 50%, transparent 100%)`. The angle should be perpendicular to the peel line. This fakes "light catching the curled paper".

6. **Drag input + hit area**

   The peel is initiated by `pointerdown` on a corner zone (a `position: absolute; width: 25%; height: 25%` hit-area at the chosen corner). Subsequent `pointermove` tracks the cursor; the peel line is recomputed every frame. `pointerup` decides: if past 60% peel, complete (animate to 100% with easing); else recoil (animate back to 0).

7. **Modes**

   - **Sticker mode** (default): peel from any corner, paper has stickiness so partial peel can stick back (high recoil threshold).
   - **Book mode**: peel constrained to the right edge only (book opens left-to-right). Use peel-path constraints on the top and bottom edges.
   - **Calendar mode**: peel constrained to the TOP edge (tear off a calendar page). Peel direction is downward.

### ANTI-PATTERNS — do NOT
- Use a single rotateY without clip-path. The whole rectangle flips, no peel line, no underneath visible during the gesture.
- Forget the back reflection. The curled paper looks matte / dead.
- Use the same shadow intensity throughout. Shadow should grow as peel progresses, peak at mid-peel, then decay.
- Use straight-line corners on the peel line for an "organic" peel — a slight bezier curve makes it look like paper is bending, not folding.

### ACCEPTANCE
- I should see the BACK side of the paper during the peel.
- The peel should have depth — the curling part visibly sits ABOVE the underlying layer.
- A still frame at peel-distance 0.5 should look like a Polaroid being peeled off a fridge.

---

## Pattern 3 — Scratch reveal (cumulative erase with phase progression)

### WHAT
An opaque top layer obscures one or more layers beneath. The user scratches (repeated drag) to erode the top layer, progressively revealing what's underneath. Multi-phase scratch can advance through several layers in sequence.

### KEY TECHNIQUES

1. **Canvas + destination-out compositing**

   The top layer is a `<canvas>` filled with the texture-to-be-scratched. User drag erases via:
   ```
   ctx.globalCompositeOperation = 'destination-out';
   ctx.lineWidth = SCRATCH_RADIUS * 2;
   ctx.lineCap = 'round';
   ctx.beginPath();
   ctx.moveTo(prev.x, prev.y);
   ctx.lineTo(curr.x, curr.y);
   ctx.stroke();
   ```

   This punches transparent holes through the canvas, revealing whatever's beneath in the DOM stack.

2. **Stipple instead of solid stroke**

   For "lottery card / sticker scratched off" feel, replace the line stroke with a STIPPLE pattern — many small randomized circles per stroke point. Per-segment, generate 18-22 small circles in a 4-6px radius around the path point, each circle 1-3px. This creates the speckled / granular look of actual scratch dust.

3. **Coverage sampling for state transitions**

   Periodically sample a 16×16 grid of pixels across the canvas. Count opaque pixels (alpha > 60). The ratio of opaque → total tells you what % of the top is still covering. When ratio drops below threshold (e.g. 5%), advance to next phase.

   ```
   function sampleOpaque(canvas, ctx) {
     const G = 16;
     let opaque = 0;
     for (let i=0; i<G; i++) for (let j=0; j<G; j++) {
       const x = ((i+0.5) * canvas.width  / G) | 0;
       const y = ((j+0.5) * canvas.height / G) | 0;
       if (ctx.getImageData(x,y,1,1).data[3] > 60) opaque++;
     }
     return opaque / (G*G);
   }
   ```

4. **Multi-phase progression**

   Stack TWO canvases (or more): `.scratch-a` on top with z-index 2, `.scratch-b` beneath with z-index 1, and a static `.scratch-bg` (the deepest reveal) at z-index 0.

   Phase tracking: when `.scratch-a` is mostly erased, lock further scratching to advance to `.scratch-b`. Critical detail: lock the active phase at `pointerdown` so a single hold doesn't accidentally pass through two layers — only re-check phase on `pointerup`.

5. **Visual feedback during scratch**

   - Subtle haptic pulse on each ~10% milestone (`navigator.vibrate(6)`)
   - Cursor changes to `crosshair`
   - Slight `filter: brightness(1.02)` on the canvas as it gets more transparent (suggests light bleeding through)

### ANTI-PATTERNS
- Single-layer scratch (no underneath). Boring; you erase to a blank canvas.
- Solid line stroke. Looks like wiping a window, not scratching a coin off.
- Free-scratch with no threshold. User can scratch forever and "reveal" 99% but you never advance state.
- Allowing phase advance MID-DRAG. Feels chaotic — the user expected to keep scratching the same layer.

### ACCEPTANCE
- The scratch should leave a textured / granular trail, not a smooth line.
- The cumulative coverage % should be invisible to the user (no UI element shows it), but the state transitions naturally at the threshold.
- Multi-phase should feel like discovering deeper layers, not like flipping pages.

---

## Pattern 4 — Layered reveal (multi-asset progressive uncover)

### WHAT
Multiple assets stacked in the DOM, each progressively revealing a deeper state as the user's gesture progresses. The aesthetic-director's `content_states[]` corresponds directly to these layers.

### KEY TECHNIQUES

1. **DOM stack matching state count**

   For N states, render N stacked layers, each `position: absolute; inset: 0;`. z-index ascends with state index (s0 on top, sN at bottom).

2. **CSS variable as the progression driver**

   Set `--progress` on the root or a wrapper, updated by the gesture handler (long-press timer, scratch coverage, peel distance, tear distance — whichever the catalog entry's gesture provides).

3. **Per-layer opacity / clip / transform driven by `--progress`**

   Each layer has its own threshold:
   - layer 0: visible when `--progress < 0.3`
   - layer 1: cross-fades in 0.3 → 0.65
   - layer 2: cross-fades in 0.65 → 1.0
   - layer 3: visible when `--progress >= 1.0`

   For 2-state: simple `opacity: var(--progress)` cross-fade. For 3+ state: each layer's opacity is a `clamp((progress - threshold-low) / (threshold-high - threshold-low), 0, 1)` expression.

4. **Style consistency across layers**

   Layers must share: lens / framing / aspect ratio / background. ONLY the inner-content changes (the carrier state). This is why aesthetic-director writes "constants" into every prompt — to guarantee through-line.

### ACCEPTANCE
- Watching the gesture, you should feel like the SAME image is transforming, not like 3 different images are cross-fading.
- The hand-off between layers should be invisible (no sudden snap from layer 0 to layer 1).

---

## Pattern 5 — Phone-frame chrome

### WHAT
The interactive HTML is presented inside an iPhone-shaped frame on a dark background, simulating "this is a mobile experience" even when viewed on desktop.

### KEY TECHNIQUES

1. **Outer container**
   ```
   <body> with background: radial-gradient(circle, #1a1a1a 0%, #000 100%); flex center.
   <div class="phone"> with:
     width: 390px; height: 844px;
     aspect-ratio: 390 / 844;
     max-height: 100vh;  /* but use 100% of host container, NOT vh, per hard constraints */
     background: #000;
     border-radius: 36px;
     overflow: hidden;
     box-shadow:
       0 30px 90px rgba(0,0,0,0.6),
       0 0 0 8px #222,
       0 0 0 9px #333;
   ```

   The two outer ring-shadows (8px #222, 9px #333) simulate the phone bezel layers.

2. **Responsive scaling**

   Two media queries:
   - On small screens (max-width: 430px): phone becomes full-viewport, lose the border-radius
   - On short viewports (max-height: 860px): scale phone to fit, preserving aspect ratio

3. **Inner safe area**

   The phone frame has a 36px border-radius. The interactive content inside must respect this — top and bottom 18-24px padding so UI doesn't get clipped.

4. **Optional notch/dynamic-island**

   A subtle `::before` pseudo-element with `position: absolute; top: 18px; left: 50%; transform: translateX(-50%); width: 80px; height: 6px; border-radius: 3px; background: rgba(255,255,255,0.08);` adds a faint dynamic-island hint. Optional.

### ANTI-PATTERNS
- Full-viewport interactive content (no phone frame) on desktop — looks like a unstyled page.
- Hardcoded phone dimensions that don't scale with viewport.
- Using `100vh` for the phone (breaks hard constraint — use percentage of host container instead).

---

## Pattern 6 — Polaroid frame (the carrier visual)

### WHAT
A white-bordered photo with proportions matching a Polaroid 600 instant film (4.2:3.5 outer, with a distinctly wider bottom strip).

### KEY TECHNIQUES

1. **Proportional padding**
   ```
   .polaroid {
     background: #f8f5ee;
     padding: 6% 6% 18% 6%;   /* note bottom = 3x sides */
     box-shadow: 0 4px 12px rgba(0,0,0,0.18), 0 12px 30px rgba(0,0,0,0.12);
     border-radius: 2px;       /* very slight rounding, not 8px */
     transform: rotate(-2deg); /* slight tilt for hand-placed feel */
   }
   ```

2. **The image area**
   - Photos are 4:3 inside the inner padding. The image element has `aspect-ratio: 4/3; object-fit: cover; filter: contrast(1.05) saturate(0.94);` for instant-film feel.

3. **Handwritten caption on bottom strip**
   - Use a faded-blue serif font in the bottom 18% strip. Optional dim date stamp.
   - Font fallback stack: 'Caveat', 'Bradley Hand', 'Marker Felt', cursive — none of these are CDN-loaded, all OS-installed.

4. **Wear and tear (optional)**
   - Slight `filter: sepia(0.08)` on the whole polaroid for archival warmth
   - Subtle inset-shadow on the inner border to suggest the photo is glued into the frame
   - Tiny `::after` corner crease decoration

### ANTI-PATTERNS
- Equal margins all around (looks like a Polaroid clone, not the real proportions).
- Modern san-serif date in the bottom strip — wrong era.
- High-saturation photo — Polaroid 600 has notably muted colors.

---

## Pattern 7 — Asset binding via `asset.key`

### WHAT
Every asset in `03-assets.json` has a `key` field. The HTML binds assets to DOM by that key — never by hallucinating new asset names, never by inventing slots.

### KEY TECHNIQUES

1. **Build a `<div>` or `<img>` for each asset, with `data-asset-key="<key>"`**
   ```html
   <img data-asset-key="s0_intact" src="<url or inline data>" alt="<alt>" />
   ```

2. **For videos**: `<video autoplay playsinline controls loop data-asset-key="<key>" src="<url>"></video>`. NEVER autoplay with sound (browsers block); add `muted` if no BGM, omit `muted` if BGM is the audio.

3. **For SVG content (mock mode)**: inline the SVG content directly inside `<div data-asset-key="<key>">…inlined svg…</div>`. The SVG carries its own dimensions.

4. **Hard rule**: every asset in `03-assets.json` must produce exactly one DOM element with `data-asset-key`. Every `data-asset-key` in the HTML must correspond to an asset in `03-assets.json`. No orphans either way.

---

## Pattern 8 — BGM handling

### WHAT
When `brief.bgm` is set, a soundtrack plays during the interaction, optionally trimmed to a clip window with loop.

### KEY TECHNIQUES

1. **Audio element + user-gesture unlock**
   ```html
   <audio id="bgm" src="<bgm.url>" preload="auto"></audio>
   ```
   Browsers block autoplay-with-sound. Start playback in the FIRST `pointerdown` / `touchstart` listener on the document.

2. **Volume**: `audio.volume = brief.bgm.volume || 0.6;`

3. **Trimmed loop**: if `trimStart` + `trimEnd` are set:
   ```js
   audio.addEventListener('loadedmetadata', () => { audio.currentTime = trimStart; });
   audio.addEventListener('timeupdate', () => {
     if (audio.currentTime >= trimEnd) audio.currentTime = trimStart;
   });
   ```

4. **No global player UI** — BGM is ambient; user doesn't control it. No play/pause buttons, no volume slider, no track display.

### ANTI-PATTERNS
- Loading the audio file from a CDN URL hard-coded into the HTML. Always inline-base64 or use a relative path from the project.
- Trying to autoplay on page load. Won't work; user gesture required.

---

## Quality acceptance — what production-grade looks like

When the html-composer is done, the HTML should pass these qualitative tests:

1. **First impression**: at the static cover state, the page already looks designed. No "this is a draft" feel.
2. **Gesture feedback**: every gesture has a per-frame visual response. No "tap and wait 200ms then state jumps".
3. **Through-line**: states feel like one object transforming, not three images cross-fading.
4. **Tactile fidelity**: tear has fiber, peel has curl + shadow, scratch has granular dust. The mechanic is recognizable from a still frame.
5. **No debug UI**: no progress bars, no percentage displays, no developer-mode controls unless the catalog entry literally specifies them.
6. **Mobile-vertical at home**: opens at 320-480px wide and stays centered. No horizontal scroll, no layout break.
7. **Single file**: the HTML opens from `file://` and works end-to-end. No 404s, no missing fonts, no CDN dependence.

If ANY of these fail at the html-composer's verify step, regenerate the affected section.

---

## How this doc relates to existing legacy templates

The `templates/*.html` files in this skill (tear.html / scratch.html / stamp.html / etc) are **legacy low-quality scaffolds** from an earlier Catnip era. They violate at least 2-3 of the Pattern 1-4 anti-patterns each. Composer should **prefer this PATTERNS doc + from-scratch generation** over loading those templates.

To explicitly opt-out of a legacy template for a given catalog entry, set its `has_template: false` in catalog.json. As of v4, ALL entries should be `has_template: false` (the templates exist only as historical reference, not as the path forward).

When existing entries STILL have `has_template: "<id>"` set, treat that as guidance ("this gesture maps to this Pattern in this doc") not as "load and copy".
