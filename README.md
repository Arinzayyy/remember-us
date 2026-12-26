# Remember Us — M1 Prototype

**Lazy Gamer Studios** · Creative Director: Arinze Ohaemesi

This is the M1 milestone from the PRD: an ugly, grey-box prototype that exists to answer
**one question**, and only that question —

> **Is it fun for two real people to argue out loud about how to feel?**

Everything here is a placeholder. Boxes instead of sprites, no art, no story, no sound.
That is deliberate. If the core loop isn't fun as boxes, no amount of pixel art fixes it.

---

## Character select

The game opens on **WHO ARE YOU?** — because with only one controller, whoever wants it
should get to choose their character rather than being forced into HE.

Each device picks a side with **its own left/right**, then locks in with **its own action
button**. Keyboard: `A`/`D` then `F`, or arrows then `Right Shift`. Pad: stick or d-pad then `A`.
Once both HE and SHE are claimed, the game starts.

A controller can be either character. So can either half of the keyboard. Every on-screen
prompt — including the whole tutorial — then names **the buttons that player is actually
holding**, so a pad player is never told to press "A and D".

---

## Setup (5 minutes)

1. **Install Godot 4** — free, ~100MB, from [godotengine.org](https://godotengine.org/download).
   Get **Godot 4.x (Standard)**, not the .NET/C# build. It's a single executable; no installer.
2. **Get this project** — clone the repo (or unzip the folder).
3. **Open Godot** → **Import** → select the `project.godot` file in this folder → **Import & Edit**.
4. Press **F5** (or the ▶ button, top right) to play.

To quit: **Esc**. To restart at any time: **R**.

---

## The tutorial

The game opens with a built-in tutorial written for someone who has never played a game before.
It teaches **one thing at a time**, and each player gets their own ✓ tick so the newer player can
see she did it right instead of waiting to be told. Nothing in it can be failed.

It walks through: walking → jumping → standing together → conjuring a feeling together →
**deliberately getting it wrong** → being carried → being launched.

That fifth step is on purpose: the first mistake you make should happen while someone is
telling you to make it, so the first *real* mistake later feels familiar instead of alarming.

Press **Tab** (or Start on a gamepad) to skip it.

---

## Controls

Whoever claimed HE uses the left column, whoever claimed SHE the right — the character
select decides which device that is, so a controller can be either one.

| | Keyboard (WASD half) | Keyboard (arrows half) | Gamepad |
|---|---|---|---|
| Move | `A` / `D` | `←` / `→` | left stick only |
| Jump | `W` | `↑` | `A` |
| Action (lift/throw, or bow) | `F` | `Right Shift` | `X` |
| Sword | `G` or `Space` | `/` | `Y` |
| ANGER / SADNESS / LOVE | `1` `2` `3` | `8` `9` `0` | d-pad ← ↓ → |
| Gate answers 1–4 | `1`–`4` | `7`–`0` | d-pad ← ↓ → ↑ |

`Start` (or Tab) skips the tutorial · `Back`/`Select` (or R) restarts · Esc quits.

The bottom-left of the screen always shows who is driving whom, e.g.
`HE = Pad 0 — PS5 Controller · SHE = Keyboard (arrows)`. If a controller does nothing,
check that line first — if it isn't named there, Windows isn't exposing it as a gamepad.

---

## How the emotion mechanic works

1. **Get close to each other.** You can't conjure a feeling from across the level.
2. **Both hold a feeling button at the same time.** A bar fills at the top of the screen.
3. If you both held the **same** feeling → it fires.
   If you held **different** feelings → something else happens, and it isn't useful.

**You cannot see what your partner is holding.** The HUD shows you only your own feeling.
This is the entire design — you have to *say it out loud*.

What the feelings do:

- **ANGER** burns things (the green wall of foliage)
- **SADNESS** makes water from tears (fills the pit so you can cross)
- **LOVE** moves the immovable (the heavy grey block)

---

## The throw, her jump, and her bow

This is the traversal loop, and neither of you can do any of it alone:

1. **HE: tap F** next to her → he picks her up.
2. **HE: HOLD F** → a line of golden dots shows exactly where she'll fly. The angle sweeps
   up and down while you hold. **Release F** to throw her along that arc.
3. **SHE: press ↑ in mid-air** → one extra jump, to stretch or correct the arc.
   She only gets this *after he throws her* — she can't double-jump on her own.
4. **SHE: press Right Shift** → she fires a line at the wall opposite. It becomes a bridge
   **he** walks across.

So he throws her over, and she builds the way back for him. She isn't cargo — she's the
one who opens the road.

---

## His sword

Press `G` (or Space) facing a wall and he **buries the sword in it** — it becomes a step.
Press `G` again and it **comes back to his hand**, Thor-style, and the step vanishes.
Yes, that means you can call it back while she's standing on it. This is allowed.

Why it exists: **she jumps higher than he does.** The shelf at the end of the level is
sized so she clears it from flat ground and he simply can't. The sword is how he keeps up
with her — not how he carries her.

---

## The level

A straight line with six things in it, in this order:

1. **Foliage wall** — needs anger
2. **A pit** — needs sadness
3. **A heavy block** — needs love
4. **A gap far too wide to jump** — needs the throw, her mid-air jump, and her bow
5. **The memory gate** — both of you reach it, and it asks a question
6. **A high shelf** — she jumps it; he plants the sword in its face and climbs

At the gate, you each pick an answer **in secret** (HE presses `1`–`4`, SHE presses `7`–`0`).
No cursor is shown, so neither of you can see the other choosing.

- **You match** → the gate opens.
- **You don't match** → **tug-of-war mash-off.** Mash your action key for five seconds.
  Whoever mashes more gets *their* version made canon — which is the point:
  when a couple disagrees about who they are, the winner isn't the truth, it's whoever fought harder.

Then walk to the yellow marker to finish.

---

## What I need you two to notice

Play it together, then compare notes. The things that actually matter:

**The emotion sync — this is the whole game**
- Did you end up talking to each other? Shouting? Laughing?
- Is `0.85s` of holding the right length, or does it feel sluggish / too twitchy?
- Is "you have to be near each other" a good constraint or an annoyance?
- When you mismatched, was it funny — or just a failure?

**Movement**
- Does jumping feel good? Floaty? Heavy?

**The throw — biggest open question**
- Does the aim sweep move at the right speed? (`AIM_SWEEP_SPEED`, currently 62°/sec)
- Is throwing her *fun for him* and *fun for her*, or does she feel like luggage?
  **Ask her directly.** She must never feel like cargo.
- Is the gap the right width? Flat throws should fall just short, steep ones should drop in.
  If every angle works it's too easy; if you keep missing it's too wide.
- Does the mid-air jump feel like a rescue or like a chore?
- Firing her line back for him — did that land as *her* saving *him*?

**The gate and the mash-off**
- Did the secret-answer moment create any tension?
- Was the mash-off funny? Did losing it sting in a good way or a bad way?
- Five seconds — too long, too short?

**The sword**
- Does planting it feel satisfying, or fussy? (You have to be facing the wall and close enough.)
- Is the step in a useful place, or does it land somewhere awkward?
- Did calling it back mid-use produce a laugh or an argument? Be honest about which.
- Should he be able to plant it in mid-air (jump + throw) for a higher step? Right now it
  goes in at whatever height he's at, so jumping while throwing already works — try it.

**The tutorial (ask her, not yourself)**
- Was any step confusing? Which one?
- Did she ever feel talked down to, or rushed?
- Was there a moment she felt like she "got it"? Where?

**And the honest one:** at any point, were you bored? Where exactly?

---

## Tuning it yourself

Every number worth arguing about sits at the top of two files, clearly marked:

- `scripts/player.gd` → `SPEED`, `JUMP_VELOCITY_P1/P2`, `GRAVITY`, `LAUNCH_SPEED`,
  `AIR_JUMP_FACTOR`, `BOW_RANGE`
- `scripts/game.gd` → `CONJURE_RANGE`, `CHARGE_TIME`, `MASH_WINDOW`,
  `AIM_MIN_DEG`, `AIM_MAX_DEG`, `AIM_SWEEP_SPEED`

Change a value, press F5, feel the difference. That loop *is* M1.

---

## What's deliberately not here

No art, no sound, no story, no questionnaire/casting engine, no bosses, no HD-2D sprites,
no chapters. All of that comes after we know the loop is fun.

One note on the **anger + love** mismatch: it has a placeholder reaction. Per the story bible
that combination is the emotional signature of a couple fighting, and it's being held back
deliberately until it means something in Chapter 4.

---

## Project layout

```
project.godot          engine config
scenes/main.tscn       entry point (just a root node + game.gd)
scripts/game.gd        level construction, emotion sync, gate, mash-off, HUD
scripts/player.gd      one adventurer — movement, carry, feeling
scripts/emotions.gd    the three verbs and the mismatch results
scripts/tutorial.gd    the beginner tutorial — steps, checks, on-screen prompts
scripts/input_setup.gd all key/gamepad bindings, in one readable place
```

The level is built in code on purpose — every tuning number lives in one place while we're
still finding the feel. Editor-authored scenes arrive at M2.

Movement is already locked to a plane inside a 3D scene, which *is* the HD-2D architecture.
Swapping the boxes for pixel sprites later changes nothing about how any of this works.
