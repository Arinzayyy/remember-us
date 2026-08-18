class_name Emotions
extends RefCounted
## The three verbs. In this world, emotion is a physical force.
##   ANGER   burns
##   SADNESS makes water
##   LOVE    moves the immovable

enum { ANGER, SADNESS, LOVE }

const NAMES := ["ANGER", "SADNESS", "LOVE"]


static func color(e: int) -> Color:
	match e:
		ANGER:   return Color(0.90, 0.29, 0.20)
		SADNESS: return Color(0.30, 0.55, 0.90)
		LOVE:    return Color(0.95, 0.45, 0.70)
	return Color(1, 1, 1)


static func name_of(e: int) -> String:
	if e < 0 or e >= NAMES.size():
		return "—"
	return NAMES[e]


## What happens when the two of you do NOT agree on how to feel.
## Returns [title, subtitle] for the on-screen gag.
static func mismatch_result(a: int, b: int) -> Array:
	var pair := [a, b]
	pair.sort()
	if pair == [ANGER, SADNESS]:
		return ["PFFFFT.", "Steam. Just steam. You both look ridiculous."]
	if pair == [SADNESS, LOVE]:
		return ["Almost.", "It lifts an inch, thinks better of it, and settles back down."]
	if pair == [ANGER, LOVE]:
		# CANON NOTE: anger + love is the emotional signature of a couple
		# fighting, and it is what happened in the sensitive region.
		# Deliberately held back in the story — this is a placeholder reaction.
		return ["Something goes wrong.", "The air cracks. You are both thrown back. Neither of you says anything."]
	return ["Nothing.", "Nothing happens at all."]
