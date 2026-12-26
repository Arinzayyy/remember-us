# CHARACTER PIPELINE — the order that stops you wasting the month

Total cost of this whole plan: **$20, once.** Everything else is free.

The single rule: **the mesh inherits whatever the PNG says.** Fixing colour, eyes and
pose in the drawing costs your friend an afternoon. Fixing them in a mesh afterwards
costs you both, twice. So nothing goes near a paid generation until the art is final.

---

## PHASE 0 — all free. Do every step before paying.

### 1. Send your friend the corrected brief for HIM
Three files, already in `art/`:

| file | what it is |
|---|---|
| `he_option_C_middle.png` | his art, regraded, **with the eyes rebuilt** |
| `he-palette-spec.md` | every hex, source → target, so nobody eyedrops anything |
| `he2d_grading.png` | the three gradings at 146 px, so he can see why |

And the four changes that aren't colour:

- **Cloak to hip length.** It reaches the calf now. He is thrown and he throws — a
  calf-length cloak scissors through his legs the first time he runs.
- **A-pose 45–50°.** Auto-riggers weight the armpit badly below that.
- **Eyes** as in the regraded PNG: sclera `#EEE6DC` (never pure white), iris 70% of
  the eye, pupil 34%, one highlight upper-left.
- **A back view and a side view** if he can. Meshy's output improves a lot from more
  than one angle.

### 2. Same pass for HER
- Her cape stays **`#75C58C`**. His cloak moves to **`#48886A`** — decided, in the bible.
- Same eye fix.
- **Bow and hip quiver** need adding — they're canon and they're missing from the model.
- Short shoulder cape stays as drawn. That's the silhouette fix and it works.

### 3. Send me both finished PNGs
Before any generation, I re-run the tests that are free and catch the expensive problems:
value against the Chapter 1 backdrop, silhouette at 146 px, and the pair test — can you
tell whose body is whose mid-throw. Roughly ten minutes and it has caught something
every single time so far.

### 4. Use the free credits to sanity-check, not to produce
Free plan is **100 credits/month = 4 image-to-3D generations.** You cannot download them
— but you can look. Use them to confirm the corrected art produces a better mesh before
you pay for the run that counts.

> **GATE — do not pay until 1, 2 and 3 are ticked.**

---

## PHASE 1 — the one payment

### 5. Buy ONE month of Meshy Pro. $20.
Not a subscription you keep. A month you use and cancel.

### 6. Regenerate BOTH characters from the corrected PNGs *while subscribed*
**Do not try to rescue the free-tier models.** Free-plan outputs are licensed **CC BY 4.0**
— shipping one means crediting Meshy in your game. Models created **while subscribed**
are yours, stay private indefinitely, and stay yours **after you cancel**. That is the
whole reason the one-month plan works.

**Image-to-3D costs 25 credits.** 1,000 credits = **40 generations.** You need maybe ten.
Budget is not your constraint; finished art is.

### 7. Iterate inside that month
Monthly credits **reset and do not roll over.** Unused is wasted, so do the whole
character pass in one sitting rather than spreading it over weeks.

### 8. Download as **glTF/GLB**, then cancel before renewal.
Not FBX — Godot reads glTF natively, and it's what the whole project already uses.

---

## PHASE 2 — free again

### 9. Rigging
**Correction to what I told you earlier:** Meshy's rigging and animation are **free —
0 credits.** I implied it cost money. Try Meshy's own rig first now that the mesh is
actually riggable; the reason it looked weird before was the mesh, not the rigger
(cloak welded to arms, A-pose too narrow, geometry touching itself).

If it's still bad, **Mixamo** — free, needs an Adobe ID, no Creative Cloud. Humanoid
auto-rig, royalty-free commercial, and you get idle/walk/run/jump/carry animations
thrown in. Godot 4 retargets a Mixamo skeleton fine. Only catch: Mixamo exports FBX,
so it comes to me for conversion.

### 10. Send me the file
Blender runs in this session — verified, not assumed. I do:
- split the cape into its own object so it stops deforming like skin
- decimate to a sane triangle budget
- fix scale, origin and orientation to the **1.8 m collision box** `player.gd` already uses
- build the cape bone chain and weight it with a falloff so it swings
- export glTF, wire it into the scene, render to check

---

## What this costs

| | |
|---|---|
| Meshy Pro, one month | **$20** |
| Mixamo | free |
| Blender / Godot work | free |
| **Total** | **$20** |

And nothing is blocked while you wait: `character_rig.gd` is animating both characters
in code right now. The Meshy model is an upgrade, not a dependency.

---

*Sources: Meshy pricing docs (credit costs, rollover), Meshy help centre (post-cancellation
licence), Mixamo FAQ (free, humanoid-only, commercial use). Verified 28 Aug 2026.*
