# REMEMBER US — HE, palette spec
Measured against the Chapter 1 backdrop directly behind him, which renders at
luminance **0.087**. Everything below is relative luminance (WCAG), not brightness
in the art program.

## The problem with the current flats
| part | hex | luminance |
|---|---|---|
| cloak_lit | `#284831` | 0.053 |
| cloak_mid | `#203927` | 0.034 |
| cloak_dark | `#1D2C21` | 0.022 |
| tunic | `#3B3737` | 0.039 |
| leather_a | `#4E3322` | 0.041 |
| leather_b | `#422E22` | 0.032 |
| leather_c | `#3B2B20` | 0.028 |
| leather_d | `#34241B` | 0.021 |
| leather_e | `#3E281B` | 0.026 |
| darkbrown | `#2F2018` | 0.017 |
| darkgrey | `#272320` | 0.017 |
| leggings | `#1A1A1A` | 0.010 |

Every piece of the costume sits between **0.010 and 0.053**. Top-to-bottom contrast
inside the costume is **1.71 : 1** — effectively one value. At 146 px you cannot tell
cloak from tunic from belt; it is a single dark mass with a face on top.

Cloak against the woods behind him: **1.33 : 1**.

## OPTION C — middle

Keeps a recognisably deep green. Safe.

| part | from | to | luminance |
|---|---|---|---|
| cloak_lit | `#284831` | `#6C7E56` | 0.188 |
| cloak_mid | `#203927` | `#546444` | 0.114 |
| cloak_dark | `#1D2C21` | `#3C4A32` | 0.061 |
| tunic | `#3B3737` | `#484038` | 0.053 |
| leather_a | `#4E3322` | `#6C492F` | 0.082 |
| leather_b | `#422E22` | `#5E412C` | 0.063 |
| leather_c | `#3B2B20` | `#543A28` | 0.051 |
| leather_d | `#34241B` | `#483223` | 0.038 |
| leather_e | `#3E281B` | `#503624` | 0.045 |
| darkbrown | `#2F2018` | `#3A291E` | 0.026 |
| darkgrey | `#272320` | `#322D28` | 0.027 |
| leggings | `#1A1A1A` | `#242221` | 0.016 |

Cloak vs backdrop **1.74 : 1** · internal costume range **3.59 : 1**

## OPTION A — cloak carries the value

Strongest read. Cloak becomes sage.

| part | from | to | luminance |
|---|---|---|---|
| cloak_lit | `#284831` | `#96A576` | 0.347 |
| cloak_mid | `#203927` | `#75855C` | 0.213 |
| cloak_dark | `#1D2C21` | `#546242` | 0.110 |
| tunic | `#3B3737` | `#564C42` | 0.075 |
| leather_a | `#4E3322` | `#7C5436` | 0.109 |
| leather_b | `#422E22` | `#6C4A32` | 0.083 |
| leather_c | `#3B2B20` | `#60422D` | 0.066 |
| leather_d | `#34241B` | `#523827` | 0.048 |
| leather_e | `#3E281B` | `#5C3D28` | 0.058 |
| darkbrown | `#2F2018` | `#422E22` | 0.032 |
| darkgrey | `#272320` | `#3A342E` | 0.036 |
| leggings | `#1A1A1A` | `#2C2A28` | 0.023 |

Cloak vs backdrop **2.90 : 1** · internal costume range **5.41 : 1**

## Unchanged on purpose

- **Skin** `#9F5C2F` (0.152) and its shadow `#7E4925` (0.093). Already the second-
  brightest thing on him after the clasp, and it sits at the face. Leave it.
- **Clasp** `#AF7627`. The single warm spark, at the throat, pointing up at the face.
  It is the best-designed thing in the drawing.

## Not a colour problem

- **Eyes.** Pure `#FFFFFF` sclera with a pinprick iris reads as two headlights.
  Fixed in the attached PNGs: sclera `#EEE6DC` (never pure white), iris 70% of the
  eye, pupil 34%, one highlight upper-left.
- **Cloak length.** It reaches the calf. He is thrown and he throws; a calf-length
  cloak needs a bone chain or it scissors through his legs. Hip length is free.
- **A-pose.** Arms are about 40 degrees off the body. Ask for 45-50 — auto-riggers
  weight the armpit badly below that.
