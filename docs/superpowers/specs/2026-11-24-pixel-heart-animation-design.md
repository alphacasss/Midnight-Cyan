# Pixel heart animation design

## Intent

Add a small frame-by-frame pixel animation to the FR165ResourceWatch face. The
user asked for "pixel animation" and delegated the choice of what and how. The
HR heart icon is the right subject: it is the only element on the face that
represents a live, repeating bodily signal, and it is already a distinct icon.

## Goals

- A 4-frame pixel-art heart pulse, played while the watch face is awake.
- Frame 0 matches the current static heart as closely as possible, so the
  resting face still reads as Mockup A.
- No change to layout, typography, data sources, settings keys, persistence,
  day rollover, ring, bars, date, or AOD behaviour.
- No animation while asleep; AOD stays blank.

## Non-goals

- No 30 fps or continuous high-rate animation.
- No animation of the clock, cards, week bars, ring, or date.
- No new user setting or persisted state.
- No new permission or external library.

## Anti-goals

- Reintroducing the icon/value or HR-sparkline overlap that was just fixed.
- Turning the mockup-exact face into a visibly different design at rest.
- Meaningful battery drain from unnecessary sensor reads or redraws.

## Constraints

- Monkey C / Connect IQ SDK 9.3.0, API 5.2, FR165 390×390 AMOLED.
- The face currently redraws only on system `onUpdate`; there is no animation
  timer. `Toybox.Timer.Timer.start(callback, interval, true)` is available and
  already used in SDK samples.
- `collectData()` reads sensors and clock time; it must not run on every
  animation tick.
- Existing harness `tools/check-ui-refresh.ps1` guards the layout and glyph
  pipeline; it must be extended, not weakened.
- Both `fr165` and `fr165m` must build with no warnings; version stays `1.0.3`.

## Approaches considered

1. **Blink the colon dots on the existing 1 Hz update.** Cheapest and needs no
   new assets, but it is not really pixel animation and says nothing about the
   live data. Rejected.
2. **Animate the HR heart icon with a 4-frame pixel sprite.** Localized, cheap,
   expresses a live signal, and leaves the rest of the mockup untouched. Frame
   0 can match today's heart. Chosen.
3. **Animate the ring or add a new pixel-art element.** Larger visual change,
   breaks the exact mockup match, and costs more pixels and redraw time.
   Rejected.

## Chosen design

- Generate `Pulse0.png` … `Pulse3.png` in `tools/makeglyphs.ps1`: 24×24 alpha
  bitmaps, crisp pixel edges, heart ink close to the current ~17 px icon.
  Frame 0 is the resting heart; frames 1–3 contract, flare, and settle.
- Declare the four frames in `resources/drawables/drawables.xml`.
- In `source/FR165WatchView.mc`:
  - import `Toybox.Timer`;
  - add `_animTimer`, `_animFrame`, `_animationTick`;
  - start a 300 ms repeating timer in `onShow()` and `onExitSleep()`, stop it in
    `onHide()` and `onEnterSleep()`;
  - the callback sets `_animationTick = true` and calls
    `WatchUi.requestUpdate()`;
  - `onUpdate()` skips `collectData()` on animation ticks and only advances the
    frame when the HR metric is visible and `_hr > 0`;
  - `drawMetricIcon()` draws the pulse sprite for `METRIC_HR` instead of the
    vector heart.
- Keep the timer stopped during AOD; `_sleeping` remains the authoritative
  guard.
- Extend `tools/check-ui-refresh.ps1` with assertions for the frame resources,
  timer lifecycle, animation-tick data skip, and HR-only frame advance. Keep
  all existing layout assertions.
- Verify with harness PASS, both `monkeyc.bat` builds, simulator captures of
  frames 0–3, and MTP reinstall with copy-back hash verification.

## Builder calls already made

- Generator lives in the existing `makeglyphs.ps1` rather than a new script.
- Frame rate is 300 ms (about 3.3 fps), a compromise between visible motion and
  battery cost.
- No animation setting is added; if the user dislikes it, stopping the timer is
  a one-line revert.

## Left to the builder

Follow `docs/superpowers/plans/` workflow after this design: write the plan,
implement step by step with red/green harness checks, rebuild both products,
capture the four frames, update the verification record and ledger, then
reinstall to the watch with hash verification.
