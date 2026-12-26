extends Node
## Writes the chapter out as a numbered recording script.
##
## The point of this file is that the IDs in it are the SAME strings the game
## looks for at runtime. Hand art/vo-script.md to whoever is recording, get
## back a folder of takes named ch1_fire_04.ogg and so on, drop them in
## res://audio/vo/, and every one of them starts playing with no code change —
## and each line then holds on screen until its take finishes instead of for a
## fixed reading time.

func _ready() -> void:
	var lvl: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(lvl)
	await get_tree().process_frame

	var out := PackedStringArray()
	out.append("# REMEMBER US — CHAPTER 1: RECORDING SCRIPT\n")
	out.append("Every line the player can hear in Chapter 1, in the order they meet it.\n")
	out.append("**File each take as `<ID>.ogg` and put it in `res://audio/vo/`.** The game")
	out.append("looks for exactly that name; nothing else has to change.\n")
	out.append("Two speakers. Which body says a given line is decided by the couple's own")
	out.append("questionnaire answers at the start of the game, so **record every line for")
	out.append("both voices** unless a line is marked WORLD.\n")
	out.append("| | |")
	out.append("|---|---|")
	out.append("| KNIGHT | the Performative Knight — deflects, jokes, fills silence |")
	out.append("| PURIST | the Emotional Purist — says the true thing, flatly |")
	out.append("| WORLD  | narration. No body, no bubble. |\n")

	var total := 0
	var blocks: Array = [["ch1_open", lvl.call("_opening_lines"), "THE WAKE — before anything is solved"]]
	for b in lvl.get("beats"):
		blocks.append([str(b["id"]), b["lines"], "at x %.1f" % float(b["x"])])
	# the three solve beats are only armed at runtime, so read them off the
	# obstacle table instead of waiting for someone to solve them
	for o in lvl.get("obstacles"):
		if o.has("beat"):
			blocks.append([str(o.get("beat_id", "?")), o["beat"],
				"when %s is answered" % Emotions.name_of(int(o["emotion"]))])

	for blk in blocks:
		var id: String = blk[0]
		var lines: Array = blk[1]
		out.append("\n---\n")
		out.append("## %s  *(%s)*\n" % [id.to_upper().replace("_", " "), blk[2]])
		out.append("| ID | speaker | line |")
		out.append("|---|---|---|")
		for i in lines.size():
			var role: int = int(lines[i][0])
			var who: String = ["KNIGHT", "PURIST", "WORLD"][role]
			var text: String = str(lines[i][1]).replace("|", "\\|")
			out.append("| `%s_%02d` | %s | %s |" % [id, i, who, text])
			total += 1

	out.append("\n---\n")
	out.append("**%d lines.**" % total)

	var f := FileAccess.open("res://art/vo-script.md", FileAccess.WRITE)
	f.store_string("\n".join(out) + "\n")
	f.close()
	print("VO SCRIPT: %d lines across %d beats -> art/vo-script.md" % [total, blocks.size()])
	get_tree().quit()
