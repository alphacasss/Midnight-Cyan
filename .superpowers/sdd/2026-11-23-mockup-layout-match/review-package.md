# Review package — Mockup A full layout match

Plan: docs/superpowers/plans/2026-11-23-mockup-layout-match.md
Spec: docs/superpowers/specs/2026-11-23-mockup-layout-match-design.md
Ledger (rulings): .superpowers/sdd/2026-11-23-mockup-layout-match/progress.md
Changed source: source/FR165WatchView.mc
Changed harness: tools/check-ui-refresh.ps1

No git repo exists; this package describes the exact edits instead of a diff.

## Edits to source/FR165WatchView.mc

1. Layout constants (were → now):
   - TIME_CY 88 → 142
   - BATTERY_Y 32 → 64
   - BAR_BASE_Y 330 → 339
   - BAR_MAX_H 52 → 56
   - DATE_Y 350 → 363
   - CARD_ICON_Y 158 → 236
   - CARD_VALUE_Y 191 → 263
   - CARD_FOOT_Y 245 → 285
   (comments updated to cite Mockup A 292→390 scaling)

2. onUpdate card calls: x 86 → 97 (left), 304 → 293 (right); centre CX unchanged.

3. drawDataCard: `var valueFont = large ? Graphics.FONT_MEDIUM : Graphics.FONT_SMALL;`
   → `var valueFont = Graphics.FONT_SMALL;`  (the `large` parameter is now unused
   in the body but remains in the signature and call sites).

4. drawWeekChart: `var gap = 9;` → `var gap = 11;` (barW stays 15).

5. drawFootprint replaced by drawStepsGlyph (half-filled disc, radius 11):
   fillCircle accent r11; fillRectangle(cx, cy-11, 11, 22) in bgAt(cx+5,cy) to
   uncover right half; drawCircle accent r11 penWidth 2 outline.

6. drawPin replaced by drawDistGlyph (crosshair, radius 10):
   drawCircle accent r10 penWidth 2; drawLine(cx-13,cy,cx+13,cy);
   drawLine(cx,cy-13,cx,cy+13); fillCircle accent r2 centre dot.

7. drawMetricIcon dispatch: HR drawHeart(...,12) (was 9); STEPS drawStepsGlyph;
   DIST drawDistGlyph. CAL/FLOORS/ACTIVE unchanged.

## Edits to tools/check-ui-refresh.ps1
- Replaced the two carried-invariant assertions (DATE_Y=350, BAR_BASE_Y=330)
  with a layout block asserting the new constants, card x 97/293, uniform
  FONT_SMALL, bar gap 11.
- Added glyph block: drawStepsGlyph/drawDistGlyph exist + dispatched, heart size
  12, old drawFootprint/drawPin removed.

## Verification already run
- Harness RED watched ('battery Y not 64', 'drawStepsGlyph missing') then GREEN
  'UI refresh checks PASS'.
- Both monkeyc builds (fr165, fr165m) BUILD SUCCESSFUL, no warnings.
- Simulator row-band scan confirms content at mockup bands (battery 50-69, clock
  100-179, cyan icons 220-249, values 250-269, foot 270-299, bars 330-339, date
  350-379). Probes: icons cyan 7BEAFF; steps half-disc left filled/right dark;
  date NOV 23 centred ~195 inside bezel; centre (195,195)=102C41.

## Review Focus (check each deliberately)
1. One- vs two-digit hour at new TIME_CY: clock stays horizontally centred
   (trackedWidth/totalW/x0 assertions still green).
2. Card values at FONT_SMALL with x spacing 97/195/293: longest strings (12.4K,
   9,999, 5.24) must not collide with neighbours or the ring.
3. Compact date at DATE_Y 363 near bezel: NOV 23 fits safe area.
4. HR sparkline / unit foot at CARD_FOOT_Y 285 stays inside the ring lane.
5. AOD blank clear and seven-day persistence unchanged.

## Known ruling to weigh
- The `large` parameter of drawDataCard is now unused (dead param). Kept to avoid
  changing call sites. Judge whether this is acceptable or a finding.

## Task for reviewer
Read the spec, plan, and the current source/FR165WatchView.mc and
tools/check-ui-refresh.ps1. Verify the edits implement the spec mapping exactly,
introduce no data/settings/persistence/AOD regression, and check each Review
Focus item against the real code. Report findings graded Critical / Important /
Minor with file:line and a concrete fix. Do not edit files.