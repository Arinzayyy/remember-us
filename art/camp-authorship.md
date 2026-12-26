# CHAPTER 1 — who made what

*Updated after the kit swap (Session #3). Read straight off the baked scene file.*

Four CC0 Quaternius kits are now in play — **Stylized Nature**, **Survival**, **Fantasy
Props**, **Medieval Village** — all by the same artist, which is what stops them clashing.

| group | mine | kit |
|---|---:|---:|
| Terrain | 21 | 26 |
| FarBand (incl. **the PRISON**) | 15 | 30 |
| MidBand | 7 | 34 |
| NearBand | 0 | 84 |
| Camp | 57 | 38 |
| Foreground | 1 | 13 |
| **TOTAL** | **101** | **225** |

The camp went from **72 mine / 27 kit** to **57 mine / 38 kit**.

## What got replaced

| was | now |
|---|---|
| LeanTo — 4 cylinder poles + 5 canvas boxes | **Survival/Tent** + Fantasy **Crate_Wooden** |
| ColdAsh + 2 charred logs | **Survival/Bonfire** (flame killed), **Wood Log**, **Pot** |
| CupWhole, CupChipped — 2 cylinders | **Fantasy/Mug** ×2, one on its side |
| PackHis — a cylinder | **Survival/Backpack** |
| WagonWheel — torus + hub + 7 box spokes | **Village/Prop_Wagon** |
| — | added **Bucket_Wooden_1** + **Rope_1** on the well rim, **Barrel** by the bedrolls |

## What is still hand-built, and why

| still mine | count | why |
|---|---:|---|
| **TallyTree marks** | 41 | The count is the point. No kit ships a number. |
| **SmokeCh2 puffs** | 6 | No smoke model in any of the four kits. |
| **Her boots + the ledge cap** | 5 | No boot in any kit. The cap must match the collision box exactly or the platforming lies. |
| **The bedrolls** | 2 | No bedroll in any kit — and the *distance between them* is the beat. |
| **The well collar** | 2 | No well in any of the four. Dressed with a kit bucket and rope instead. |
| **The heavy slab** | 1 | A dressed stone slab *is* a box. |
| **The PRISON** | 5 | Story object. The only built silhouette on the horizon and the only straight lines among domes. Never a kit. |

## Two things the swap needed that weren't obvious

**The bonfire ships lit.** A burning fire in this camp says somebody is home, which is
the opposite of the scene. The `Fire` surface is repainted to ash in `_band_material()`.

**The two megakits are painted much more saturated than the nature kit.** Dropped in raw
they read as somebody else's assets sitting on our ground — the actual asset-flip tell.
Fantasy Props and Medieval Village keep their colour in the *texture*, so tinting the
material does nothing; that needed `art/kits/prop_tone.gdshader`. The Survival GLBs are
the opposite — flat named materials, no texture at all — so running *them* through the
same shader painted every one of them white. `_band_material()` branches on which kind
it is.

## For the Steam disclosure form

None of the above is AI-generated: code-built primitives plus CC0 kit models, attribution
in `art/kits/CREDITS.md`. The AI-generated content in this project is the **character
pipeline** — the Meshy meshes and the reference images behind them. That is what needs
declaring if those meshes ship. The level does not.
