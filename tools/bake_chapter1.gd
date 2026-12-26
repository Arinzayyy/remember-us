extends Node
## Runs once, writes scenes/chapter1.tscn as a real editable scene tree.
## After baking, edit the SCENE in the editor — not the builder script.
const Builder := preload("res://scripts/chapter1_build.gd")

func _ready() -> void:
	var root := Node3D.new()
	root.name = "Chapter1"
	root.set_script(Builder)
	root.bake_owner = root      # BEFORE add_child, or _ready() builds a whole
	add_child(root)             # second copy and every group gets a "2" suffix
	root.build()

	# Swap the BUILDER script for the PLAY script. Setting a script on a node
	# already in the tree does not re-run _ready, so nothing spawns during a bake
	# — and the baked scene comes out with the right script already attached
	# instead of needing a hand-edit afterwards.
	root.set_script(load("res://scripts/chapter1_play.gd"))

	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		push_error("pack failed: %d" % err); get_tree().quit(1); return
	err = ResourceSaver.save(packed, "res://scenes/chapter1.tscn")
	print("BAKE ", "OK" if err == OK else "FAIL %d" % err,
		"  nodes=", _count(root))
	get_tree().quit()

func _count(n: Node) -> int:
	var c := 1
	for ch in n.get_children(): c += _count(ch)
	return c
