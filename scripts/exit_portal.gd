class_name ExitPortal
extends Area2D

signal player_entered

var unlocked := false
var theme_id := "stone_ruins"
var _time := 0.0
var _frame := -1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body_entered.connect(_on_body_entered)
	queue_redraw()


func set_unlocked(value: bool) -> void:
	if unlocked != value and is_inside_tree():
		GameAudio.play_sfx("door")
	unlocked = value
	set_deferred("monitoring", value)
	queue_redraw()


func set_theme(value: String) -> void:
	theme_id = value if RoomTheme.ATLASES.has(value) else "stone_ruins"
	queue_redraw()


func _on_body_entered(body: Node) -> void:
	if unlocked and body.is_in_group("player"):
		player_entered.emit()


## v0.8.4: the Batch M3 exit gate (96x96, bottom on the E cell's bottom). Locked: still and dim;
## open: the glow loop. The old atlas door stays as a fallback when the art is missing.
func _process(delta: float) -> void:
	if unlocked and not UiAnim.reduce_motion:
		_time += delta
		var frame := int(_time * 8.0)
		if frame != _frame:
			_frame = frame
			queue_redraw()


func _draw() -> void:
	var frames := MapKit.exit_gate(theme_id)
	if not frames.is_empty():
		var texture: Texture2D = frames[(_frame if unlocked and _frame >= 0 else 0) % frames.size()]
		var tint := Color.WHITE if unlocked else Color(0.55, 0.55, 0.6)
		draw_texture(texture, Vector2(-48, 16 - 96), tint)
		return
	var source := Rect2((7 if unlocked else 6) * 32, 0, 32, 32)
	for row in range(3):
		draw_texture_rect_region(RoomTheme.atlas(theme_id), Rect2(-24, -48 + row * 32, 48, 32), source)
	var light := RoomTheme.light(theme_id) if unlocked else RoomTheme.light(theme_id).darkened(0.55)
	draw_rect(Rect2(-25, -49, 50, 98), light, false, 2.0)
