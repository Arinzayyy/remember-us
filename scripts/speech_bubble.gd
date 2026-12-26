class_name SpeechBubble
extends Node3D
## A speech bubble that lives IN THE WORLD, above whoever is talking.
##
## Why a SubViewport and not a Label3D: a Label3D gives you floating text with
## no panel behind it, and at night over a dark forest floating text is close to
## unreadable. This renders a real Control — rounded panel, soft fill, a tail —
## into an offscreen viewport, then shows that texture on a billboarded Sprite3D.
## You get proper word wrap, a background you can tune, and it always faces the
## camera without any code.
##
## THREE THINGS THAT ARE DELIBERATE:
##
##   shaded = false      The scene is a moonlit wood. A bubble that took the
##                       scene lighting would be a grey smudge. Dialogue is UI
##                       wearing a costume; it does not get lit.
##   opaque prepass      THE SHARPNESS FIX, and it is not obvious. The camera
##                       runs depth of field on the far plane. A transparent
##                       sprite writes no depth, so the post-process read the
##                       depth of whatever was BEHIND the bubble and blurred the
##                       bubble by it — which is why half a line came out crisp
##                       (over the tent) and half came out soft (over the far
##                       treeline) in the same frame. An alpha PREPASS makes the
##                       sprite write its own depth while keeping soft edges, so
##                       depth of field sees it at arm's length and leaves it
##                       alone. The level keeps its depth of field; the words
##                       stop paying for it.
##   it follows, damped  Hard-parenting it to the body made it jitter with every
##                       step of the walk cycle. It chases the head instead.
##
##
## WHY IT IS RENDERED AT THREE TIMES THE SIZE IT IS SHOWN AT.
##
## The first version drew a 640x360 viewport and pinned it at roughly six world
## units across. On screen that bubble is often WIDER than 640 pixels — so the
## texture was being magnified, and magnified text with a linear filter is soft
## text. It looked blurry next to the HUD because it WAS blurry: the HUD draws
## at the window's real resolution and the bubble was being blown up from a
## smaller image.
##
## The fix is supersampling. Everything below is authored in viewport pixels and
## multiplied by SS; the world size is held constant by dividing the sprite's
## pixel size by the same number. Triple the texture density, identical layout,
## and the sprite now almost always MINIFIES — which with mipmaps and anisotropy
## is the clean direction to scale in.
##
## SS is the one dial. 1 is the old soft version, 3 is crisp on a 1440p window.
## Cost is memory only: about 8 MB per bubble at SS 3, and there are two.
const SS := 3

const VIEW_W := 640 * SS
const VIEW_H := 360 * SS
const TEXT_W := 470 * SS         ## wrap width in viewport pixels
const FONT_SIZE := 34 * SS
const PAD_X := 26 * SS
const PAD_Y := 16 * SS
const RADIUS := 22 * SS
const BORDER := 3 * SS
const SHADOW := 10 * SS
const FLOOR_GAP := 26 * SS       ## viewport pixels between panel and tail tip
## THE BUBBLE IS NOT AT THE SPEAKER. It is on the line between the camera and
## the speaker's head, a fixed short distance from the camera — so it lands in
## exactly the same place on screen as if it were over their head, but nothing
## in the world can ever get in front of it.
##
## That is the second half of the sharpness fix, and it also solves a problem
## the first half created. Writing depth (see the prepass note above) is what
## stops depth of field blurring the words — but a sprite that writes depth can
## be hidden BY geometry, and the first build of it put her whole line behind a
## rock on the counting shelf. Pinning it near the camera gives both: it writes
## depth, so it stays sharp, and it is closer than anything that could cover it.
##
## A pleasant side effect is that dialogue now has a constant size on screen no
## matter how far the follow-cam has pulled back. Which is how UI should behave.
const BUBBLE_DIST := 4.2         ## metres in front of the camera
const BUBBLE_WORLD_W := 2.72     ## how wide it is AT that distance
const PIXEL_SIZE := BUBBLE_WORLD_W / float(VIEW_W)

var target: Node3D                     ## the body this bubble belongs to
var cam: Camera3D                      ## needed to place it on the camera ray
var head_offset := Vector3(0, 1.08, 0)
var follow_speed := 14.0

var _vp: SubViewport
var _sprite: Sprite3D
var _label: Label
var _panel: PanelContainer
var _tail: Polygon2D
var _tail_edge: Polygon2D
var _shown := 0.0
var _full := ""


func setup(tint: Color) -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(VIEW_W, VIEW_H)
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.disable_3d = true
	# 4x MSAA cleans the rounded corners and the tail's diagonals; the font has
	# its own antialiasing but the panel's edges do not.
	_vp.msaa_2d = Viewport.MSAA_4X
	# Half-pixel text placement is the other half of "blurry". Snapping the
	# transforms puts every glyph on a whole texel.
	_vp.snap_2d_transforms_to_pixel = true
	_vp.snap_2d_vertices_to_pixel = true
	add_child(_vp)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp.add_child(root)

	# NO CONTAINER ANCHORING. The first version hung the panel off a
	# VBoxContainer anchored bottom-centre, and a Container with zero anchor
	# span does not take its width from its children — so the panel stayed
	# 0 wide and the text ran straight out of the side of it. The layout is
	# three lines of arithmetic in _refresh_layout(); doing it by hand is both
	# shorter and correct.
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	# TRANSPARENT, as asked — but not so transparent that the forest shows
	# through the letters. 0.72 over a night scene still reads as see-through.
	sb.bg_color = Color(0.06, 0.07, 0.11, 0.72)
	sb.border_color = Color(tint.r, tint.g, tint.b, 0.75)
	sb.set_border_width_all(BORDER)
	sb.set_corner_radius_all(RADIUS)
	sb.content_margin_left = PAD_X
	sb.content_margin_right = PAD_X
	sb.content_margin_top = PAD_Y
	sb.content_margin_bottom = PAD_Y
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = SHADOW
	_panel.add_theme_stylebox_override("panel", sb)
	root.add_child(_panel)

	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(TEXT_W, 0)
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_label.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	_label.add_theme_constant_override("shadow_offset_y", 2 * SS)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(_label)

	# THE TAIL, drawn as two triangles: a slightly larger one in the speaker's
	# border colour with a smaller one in the panel fill on top of it. One
	# triangle in the fill colour was invisible against a dark wood — the thing
	# that makes a bubble read as a bubble is the outline, so the tail needs the
	# outline too.
	_tail_edge = Polygon2D.new()
	_tail_edge.polygon = PackedVector2Array([Vector2(-23, -2) * SS, Vector2(23, -2) * SS, Vector2(0, 32) * SS])
	_tail_edge.color = Color(tint.r, tint.g, tint.b, 0.75)
	root.add_child(_tail_edge)

	_tail = Polygon2D.new()
	_tail.polygon = PackedVector2Array([Vector2(-17, -4) * SS, Vector2(17, -4) * SS, Vector2(0, 25) * SS])
	_tail.color = Color(0.06, 0.07, 0.11, 0.98)
	root.add_child(_tail)

	_sprite = Sprite3D.new()
	_sprite.texture = _vp.get_texture()
	_sprite.pixel_size = PIXEL_SIZE
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.shaded = false
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_sprite.render_priority = 40
	_sprite.double_sided = true
	# With supersampling the sprite usually MINIFIES, so it wants mipmaps —
	# without them a shrinking bubble shimmers as it moves. Anisotropic keeps it
	# sharp when the billboard is seen at an angle.
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# Anchor the sprite by its BOTTOM edge, so this node's position is where the
	# tail tip lands — i.e. just above the speaker's head — instead of the
	# middle of a 360px viewport, which put the whole bubble across their chest.
	_sprite.offset = Vector2(0, VIEW_H * 0.5)
	add_child(_sprite)

	visible = false


## Lay the panel out by hand: size it to its own content, centre it, sit it on
## the bottom of the viewport, and put the tail under the middle of it.
func _refresh_layout() -> void:
	if _panel == null:
		return
	_panel.size = _panel.get_combined_minimum_size()
	_panel.position = Vector2((VIEW_W - _panel.size.x) * 0.5,
		VIEW_H - FLOOR_GAP - _panel.size.y)
	var tail_top := Vector2(VIEW_W * 0.5, _panel.position.y + _panel.size.y - 3.0 * SS)
	_tail.position = tail_top
	_tail_edge.position = tail_top


func say(text: String) -> void:
	_full = text
	_shown = 0.0
	_label.text = ""
	_refresh_layout()
	visible = true
	if target != null:
		global_position = _want_position()


## How many characters are revealed so far. The dialogue system owns the timing;
## this only draws it.
func set_revealed(n: int) -> void:
	_shown = n
	_label.text = _full.substr(0, n)
	_refresh_layout()


func done() -> bool:
	return _shown >= _full.length()


func finish_line() -> void:
	set_revealed(_full.length())


func hide_bubble() -> void:
	visible = false
	_label.text = ""
	_full = ""


func _process(delta: float) -> void:
	if not visible or target == null:
		return
	# Chase rather than snap. Parented hard to the body it jittered with every
	# footfall of the walk cycle; a damped follow reads as a bubble that belongs
	# to a person rather than one bolted to their skull.
	global_position = global_position.lerp(_want_position(),
		clampf(delta * follow_speed, 0, 1))


## Where the bubble actually sits: on the camera-to-head line, BUBBLE_DIST from
## the camera. Falls back to sitting on the head if there is no camera yet.
func _want_position() -> Vector3:
	var head := target.global_position + head_offset
	if cam == null:
		return head
	var eye := cam.global_position
	var dir := head - eye
	if dir.length_squared() < 0.0001:
		return head
	return eye + dir.normalized() * BUBBLE_DIST


## Keep the bubble on screen. If the speaker is near the top of the frame the
## bubble would sit off it, so it flips to hanging below them instead.
func keep_in_frame(c: Camera3D) -> void:
	if c == null or target == null:
		return
	cam = c
	var above := target.global_position + Vector3(0, 1.08, 0)
	var p := c.unproject_position(above)
	head_offset.y = 1.08
	if p.y < c.get_viewport().get_visible_rect().size.y * 0.42:
		head_offset.y = -1.0             # hang it under them instead
