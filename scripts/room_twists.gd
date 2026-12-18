class_name RoomTwists
extends RefCounted
## v0.8.2b Room Twists (spec F): ids, rolls, card text and placeholder icons.
## Effects are applied by M3RunState (rewards), DungeonGenerator (counts) and the combat
## controller (goblin, bounty, darkness, time trial, cursed flasks).
## Icon art: assets/ui/icons/twist_<id>.png (64x64, Batch 9 style). Until it arrives a
## code-drawn placeholder is used; dropping the PNG in replaces it.

const ICON_DIR := "res://assets/ui/icons/"
const COLORS := {
	"swarm": Color("e0a050"), "bounty": Color("ffd35e"), "goblin": Color("f2c94c"), "timed": Color("7cc4ff"),
	"dark": Color("9d8cff"), "cursed": Color("c77dff"), "escort": Color("ff7a5c"), "shrine": Color("7fe0a8"),
}

static var _icons: Dictionary = {}


static func ids() -> Array:
	return FeedbackConfig.TWIST_IDS


static func color(twist_id: String) -> Color:
	return COLORS.get(twist_id, Color.WHITE)


static func name_key(twist_id: String) -> String:
	return "twist.%s.name" % twist_id


static func effect_key(twist_id: String) -> String:
	return "twist.%s.effect" % twist_id


## Effect line with the tuned numbers filled in.
static func effect_text(twist_id: String) -> String:
	var config := GameData.feedback()
	var params := {
		"count": _percent_more(config.swarm_count_mult), "hp": roundi(config.swarm_hp_mult * 100.0), "gold": _percent_more(config.swarm_gold_mult),
		"coins": config.bounty_coins, "bounty_hp": _num(config.bounty_hp_mult),
		"min": config.goblin_gold_min, "max": config.goblin_gold_max, "escape": roundi(config.goblin_escape_time),
		"limit": roundi(config.timed_limit), "mult": _num(config.timed_gold_mult),
		"exp": _percent_more(config.dark_exp_mult),
		"bonus": roundi(config.shrine_bonus * 100.0), "rooms": config.shrine_rooms,
	}
	return Loc.t(effect_key(twist_id), params)


static func _percent_more(mult: float) -> int:
	return roundi((mult - 1.0) * 100.0)


static func _num(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else String.num(value, 1)


## Picks a twist id by weight among the enabled ones ("" when none is enabled).
static func roll(rng: RandomNumberGenerator) -> String:
	var config := GameData.feedback()
	var total := 0
	for twist_id in ids():
		if config.twist_on(twist_id):
			total += int(config.twist_weight.get(twist_id, 0))
	if total <= 0:
		return ""
	var ticket := rng.randi_range(1, total)
	for twist_id in ids():
		if not config.twist_on(twist_id):
			continue
		ticket -= int(config.twist_weight.get(twist_id, 0))
		if ticket <= 0:
			return twist_id
	return ""


static func icon(twist_id: String) -> Texture2D:
	if _icons.has(twist_id):
		return _icons[twist_id]
	var path := ICON_DIR + "twist_%s.png" % twist_id
	var texture: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else _placeholder(twist_id)
	_icons[twist_id] = texture
	return texture


static func is_placeholder(twist_id: String) -> bool:
	return not ResourceLoader.exists(ICON_DIR + "twist_%s.png" % twist_id)


## 64x64 code-drawn placeholder: a dark round plate in the twist colour with a simple glyph.
static func _placeholder(twist_id: String) -> Texture2D:
	var size := 64
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var tint := color(twist_id)
	var center := Vector2(31.5, 31.5)
	for y in range(size):
		for x in range(size):
			var d := Vector2(x, y).distance_to(center)
			if d <= 30.0:
				image.set_pixel(x, y, tint if d > 27.0 else Color("1a2230"))
	var ink := tint.lightened(0.25)
	match twist_id:
		"swarm":
			for p in [Vector2(22, 24), Vector2(40, 22), Vector2(31, 36), Vector2(20, 42), Vector2(43, 41)]:
				_disc(image, p, 5.0, ink)
		"bounty":
			_ring(image, center, 15.0, 3.0, ink)
			_ring(image, center, 6.0, 3.0, ink)
			_box(image, Rect2i(30, 10, 4, 12), ink)
			_box(image, Rect2i(30, 42, 4, 12), ink)
			_box(image, Rect2i(10, 30, 12, 4), ink)
			_box(image, Rect2i(42, 30, 12, 4), ink)
		"goblin":
			_disc(image, Vector2(31, 37), 13.0, Color("e8b93a"))
			_box(image, Rect2i(27, 18, 10, 8), Color("e8b93a"))
			_box(image, Rect2i(24, 25, 16, 3), Color("8a5a1e"))
		"timed":
			_ring(image, center, 18.0, 3.0, ink)
			_box(image, Rect2i(30, 18, 4, 15), ink)
			_box(image, Rect2i(30, 30, 12, 4), ink)
		"dark":
			_disc(image, center, 17.0, ink)
			_disc(image, center + Vector2(8, -6), 15.0, Color("1a2230"))
		"cursed":
			_disc(image, Vector2(31, 36), 12.0, ink)
			_box(image, Rect2i(27, 18, 10, 8), ink)
			for i in range(-14, 15):
				for t in range(-2, 3):
					_plot(image, Vector2(31 + i, 32 + i + t), Color("ff4d6d"))
		"escort":
			for i in range(0, 16):
				_box(image, Rect2i(16 + i, 44 - i * 2, 4, 4), ink)
				_box(image, Rect2i(44 - i, 44 - i * 2, 4, 4), ink)
			_box(image, Rect2i(18, 44, 28, 5), ink)
		"shrine":
			_box(image, Rect2i(20, 42, 24, 6), ink)
			_box(image, Rect2i(25, 22, 14, 20), ink)
			_disc(image, Vector2(31.5, 16), 5.0, Color("fff2b0"))
	return ImageTexture.create_from_image(image)


static func _plot(image: Image, p: Vector2, c: Color) -> void:
	var x := int(p.x)
	var y := int(p.y)
	if x >= 0 and y >= 0 and x < image.get_width() and y < image.get_height():
		image.set_pixel(x, y, c)


static func _disc(image: Image, c: Vector2, r: float, col: Color) -> void:
	for y in range(int(c.y - r), int(c.y + r) + 1):
		for x in range(int(c.x - r), int(c.x + r) + 1):
			if Vector2(x, y).distance_to(c) <= r:
				_plot(image, Vector2(x, y), col)


static func _ring(image: Image, c: Vector2, r: float, width: float, col: Color) -> void:
	for y in range(int(c.y - r - width), int(c.y + r + width) + 1):
		for x in range(int(c.x - r - width), int(c.x + r + width) + 1):
			if absf(Vector2(x, y).distance_to(c) - r) <= width * 0.5:
				_plot(image, Vector2(x, y), col)


static func _box(image: Image, rect: Rect2i, col: Color) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			_plot(image, Vector2(x, y), col)
