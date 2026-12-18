extends SceneTree

var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS ", label)
	else:
		failed += 1
		printerr("FAIL ", label)


func _run() -> void:
	var sheet := load("res://assets/pixel/m57/spore_puff_walk.png") as Texture2D
	var frames := load("res://assets/pixel/m57/spore_puff_walk.tres") as SpriteFrames
	_check(sheet != null and sheet.get_size() == Vector2(512, 256), "Spore Puff source has exact 8x4 64px cells")
	_check(frames != null, "Spore Puff Godot SpriteFrames resource loads")
	if sheet == null or frames == null:
		quit(1)
		return
	var image := sheet.get_image()
	var different_directions: Dictionary = {}
	for row in range(4):
		var direction: String = ["down", "up", "left", "right"][row]
		var animation := "walk_" + direction
		var valid := frames.has_animation(animation) and frames.get_frame_count(animation) == 8
		var variants: Dictionary = {}
		for column in range(8):
			var atlas := frames.get_frame_texture(animation, column) as AtlasTexture
			valid = valid and atlas != null and atlas.region == Rect2(column * 64, row * 64, 64, 64)
			var cell := image.get_region(Rect2i(column * 64, row * 64, 64, 64))
			valid = valid and cell.get_pixel(0, 0).a == 0.0 and cell.get_used_rect().size.x > 8
			variants[hash(cell.get_data())] = true
			if column == 0:
				different_directions[hash(cell.get_data())] = true
		_check(valid and variants.size() == 8, "Spore Puff %s walk has eight transparent, distinct frames" % direction)
	_check(different_directions.size() == 4, "Spore Puff four facings are visually distinct")
	var actor := AnimatedSprite2D.new()
	root.add_child(actor)
	actor.sprite_frames = frames
	actor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var playback_ok := true
	for direction in ["down", "up", "left", "right"]:
		actor.play("walk_" + direction)
		await create_timer(0.17).timeout
		playback_ok = playback_ok and actor.is_playing() and actor.frame > 0
	_check(playback_ok, "Godot advances all four 8 FPS walk animations")
	actor.queue_free()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
