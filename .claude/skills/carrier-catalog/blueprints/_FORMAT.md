# Blueprint format

A blueprint is a natural-language spec for the HTML implementation of one catalog entry. html-composer reads it (or generates a fresh one at runtime if absent) and implements the HTML accordingly.

Format is **prose, not JSON**, because the composer is an LLM and prose reads more usably than schema fields for behavioral specs.

## Template

Every blueprint has these sections, in this order:

```
# Blueprint: <id> (<name_zh> / <english name>)

## 1. Page shell
- Aspect ratio + dimensions
- Background (page-wide), font stacks, color palette
- Outer chrome (if any: phone-frame, magazine page, dark-desk surround)

## 2. Asset slots
- For each slot from catalog.entry.slots: what it represents, how it's used in the HTML, expected dimensions

## 3. Default state
- What's on screen before any user interaction
- What loops (if anything)

## 4. Interaction inputs
- Which DOM region listens for which Pointer Events
- Thresholds (hold time, drag distance, flick velocity, etc.)

## 5. State machine
- Each catalog.entry.states[] entry expanded into a paragraph
- Transitions: trigger condition → next state, with timing
- Visual treatment per state (filters, transforms, opacity, masks)

## 6. Feedback
- Haptic (navigator.vibrate patterns)
- Sound (if any — usually skip in v1)
- Visual cues during gesture (progress bar, scale change, color shift)

## 7. Reset / replay
- How the user gets back to the default state
- Optional "reset button" placement

## 8. UI affordances
- Top hint text
- Bottom CTA (if any)
- Any "re-upload" / "edit" buttons

## 9. Technical constraints (always the same)
- Single self-contained HTML file
- All CSS + JS inline
- All assets (SVG / video) inlined as data URIs or inline elements
- Mobile-first vertical, dvh units
- Pointer Events for touch + mouse parity
- No external CDN, no Google Fonts loader
- Font fallback stack must work without PP fonts installed
- Accessibility: alt text, keyboard fallback where it makes sense
```

## The reference example (the bubble brief)

This is the quality bar. EVERY blueprint should be approximately this length and specificity:

> 请设计一个移动端竖屏（9:16）的单页面互动H5。页面包含以下逻辑与视觉布局：
> 1. 首页提供一个照片上传区域（展示cover图作为占位），用户上传照片后，将照片作为背景，并初始化交互。
> 2. 默认状态下循环播放 `chewing_loop` 视频，表现人物正在闭嘴咀嚼。
> 3. 交互逻辑：监听面部区域的 `pointerdown`（长按）事件。一旦长按，切换并播放 `blowing_bubble` 视频，使泡泡逐渐变大。
> 4. 如果在5秒内松开手（`pointerup`），则立即切换到 `shrinking_bubble` 视频，播放泡泡缩回并消失的动画，随后自动回到 `chewing_loop` 状态。
> 5. 如果长按时间达到或超过5秒，触发爆炸效果：播放 `bubble_pop` 视频，伴随轻微的屏幕震动反馈（CSS animation shake），并在屏幕最上层覆盖一层半透明、粘稠的彩色糖胶污渍贴图。
> 6. 爆炸后，用户可以点击屏幕任意位置或摇晃手机（模拟shake），清理掉屏幕上的污渍，使画面重置回 `chewing_loop` 状态。
> 7. 整体UI保持极简，仅在顶部显示提示文字，底部提供一个'重新上传'按钮。所有资源、样式和逻辑必须打包在单个HTML文件中。

Notice:
- Numbered steps, each one a discrete behavior or visual moment
- Concrete asset slot names referenced (`chewing_loop`, `blowing_bubble`, `bubble_pop`)
- Explicit thresholds (5 seconds)
- Explicit fallback (release before threshold → shrink → return)
- Specific feedback (CSS shake animation, sticky overlay)
- Clear reset gesture (tap or shake)
- Single-file constraint stated last

A good blueprint reads like a brief to a junior frontend engineer — they could implement it without further questions.

## Generation at runtime

If `blueprints/<id>.md` does NOT exist, html-composer generates one inline at runtime to `.catnip/runs/<run-id>/04-blueprint.md`. The format above is what they emit. The runtime blueprint inherits all data from `01-brief.json` (style, content_states, ref_image) and `02-interactions.json` (entry id, slot mapping) — but PHRASED as an implementation brief.

Always echo the blueprint in the agent's chat reply (in a markdown block) so the user can audit "what was the agent told to build?".
