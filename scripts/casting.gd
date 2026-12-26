extends Node
## The casting engine.
##
## The backstory's EVENTS are fixed. Who did them is decided here, by the
## couple's own answers to a party game they played before anything started.
##
## Two things get cast:
##   1. THE DYNAMIC — which character is the Performative Knight and which is
##      the Emotional Purist.
##   2. THE BLAME — who said the thing that detonated.
##
## Nothing is announced. The couple finds out what they decided when the story
## tells them, in Chapter 4, and realises they chose it themselves.

const HE := 0
const SHE := 1

## question id -> HE or SHE
var answers: Dictionary = {}
## question id -> true if it was WON in a mash-off rather than agreed on.
## Canon: forced canon is not the same as agreed canon, and the game knows.
var contested: Dictionary = {}

var dog_name: String = ""
## Cast BEFORE the questionnaire runs, so the game is playable from any scene.
##
## These start as HE-knight / SHE-purist rather than -1 because pressing F6 on a
## level scene skips the select and questionnaire screens entirely — which is how
## you actually iterate on level design, twenty times an hour. With -1 every
## dialogue line was attributed to "SHE", including his. The questionnaire
## overwrites both of these the moment it finishes, so a real playthrough is
## unaffected; this only decides who speaks when nobody has answered anything.
var knight: int = HE        ## who is the Performative Knight
var purist: int = SHE       ## the other one
var blamed: int = -1        ## who said the hurtful thing
var completed: bool = false

## Questions. `axis` is how the answer scores the Knight/Purist dynamic:
##   +1  choosing this person makes them MORE the Knight
##   -1  choosing this person makes them the PURIST
##    0  flavour — recorded for later use, no bearing on the dynamic
const QUESTIONS := [
	{"id": "right_thing", "axis": 1,
		"text": "Who always knows exactly what to say?"},
	{"id": "joke_heavy", "axis": 1,
		"text": "Most likely to tell jokes in serious situations?"},
	{"id": "has_plan", "axis": 1,
		"text": "Who can't just stop making plans?"},
	{"id": "charm", "axis": 1,
		"text": "Who is better with people?"},
	{"id": "wont_pretend", "axis": -1,
		"text": "Who needs to make sure the other KNOWS they are upset after a fight?"},
	{"id": "needs_heard", "axis": -1,
		"text": "Who HAS to say their piece before an argument gets resolved?"},
	{"id": "grand_gesture", "axis": 1,
		"text": "Who is more likely to make a big romantic gesture?"},
	{"id": "sits_with_it", "axis": -1,
		"text": "Who needs to be left alone when they get pissed off?"},
	# --- the blame keystone. Plays as a party question. Isn't one. ---
	{"id": "says_unmeant", "axis": 0,
		"text": "Who is more likely to say something they don't mean when they're angry?"},
	# --- flavour, recorded for later ---
	{"id": "apologises", "axis": 0, "text": "Who apologises first?"},
	{"id": "remembers", "axis": 0, "text": "Who remembers the small details?"},
	# Deliberately does NOT presuppose a pet. "Who wanted the dog more?" would
	# announce that a dog exists one question before the naming prompt is
	# supposed to look like nothing. See the disguise rule in the story bible.
	{"id": "pet_person", "axis": 0, "text": "Who is more of a pet person?"},
]


func reset() -> void:
	answers.clear()
	contested.clear()
	dog_name = ""
	knight = -1
	purist = -1
	blamed = -1
	completed = false


func record(id: String, choice: int, was_contested: bool) -> void:
	answers[id] = choice
	contested[id] = was_contested


## Work out who they just decided they are.
func finalize() -> void:
	var score := [0, 0]
	for q in QUESTIONS:
		var axis: int = int(q["axis"])
		if axis == 0 or not answers.has(q["id"]):
			continue
		var who: int = int(answers[q["id"]])
		if axis > 0:
			score[who] += 1
		else:
			# Naming someone as the one who won't pretend makes them the Purist,
			# which is the same as making the OTHER one the Knight.
			score[1 - who] += 1

	if score[HE] > score[SHE]:
		knight = HE
	elif score[SHE] > score[HE]:
		knight = SHE
	else:
		# Dead tie: fall back to the sharpest single question.
		knight = int(answers.get("right_thing", HE))
	purist = 1 - knight

	blamed = int(answers.get("says_unmeant", knight))
	completed = true

	print("[casting] Knight=%s  Purist=%s  blamed=%s  dog=%s  (contested: %d of %d)" % [
		name_of(knight), name_of(purist), name_of(blamed), dog_name,
		_contested_count(), answers.size()])


func name_of(who: int) -> String:
	if who == HE:
		return "HE"
	if who == SHE:
		return "SHE"
	return "—"


func _contested_count() -> int:
	var n := 0
	for k in contested:
		if contested[k]:
			n += 1
	return n
