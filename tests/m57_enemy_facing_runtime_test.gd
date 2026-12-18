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
	var facing := Vector2.LEFT
	for x in [-5.0, 4.0, -8.0, 7.0, -10.0, 10.0]:
		facing = PixelAnimator.stable_enemy_facing(Vector2(x, 0), facing)
		_check(facing == Vector2.LEFT, "enemy keeps left facing inside centre dead zone")
	facing = PixelAnimator.stable_enemy_facing(Vector2(24, 0), facing)
	_check(facing == Vector2.RIGHT, "enemy turns right when target crosses clearly")
	_check(PixelAnimator.stable_enemy_facing(Vector2(15, 14), facing) == Vector2.RIGHT, "diagonal aim does not flicker between axes")
	_check(PixelAnimator.stable_enemy_facing(Vector2(15, -30), facing) == Vector2.UP, "clear vertical aim still turns up")

	var scene := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await physics_frame
	scene.start_new_run(57102)
	scene.clear_enemies()
	scene.player.position = Vector2(400, 270)
	scene.player.basic_sword.enabled = false
	var normal := (load("res://scenes/enemies/melee_enemy.tscn") as PackedScene).instantiate()
	normal.visual_type = "arcane_caster"
	normal.position = scene.player.position + Vector2(6, 0)
	scene.add_child(normal)
	normal.set_physics_process(false)
	normal._facing = Vector2.LEFT
	normal._attack_cooldown_remaining = 10.0
	normal._physics_process(0.016)
	_check(normal.pixel_animator.animation == "idle_left", "normal enemy idle keeps side at close range")
	scene.player.position = normal.position + Vector2(30, 0)
	normal._physics_process(0.016)
	_check(normal.pixel_animator.animation == "idle_right", "normal enemy idle turns toward clear side")
	scene.player.position = normal.position + Vector2(-110, 0)
	normal._physics_process(0.016)
	_check(normal.pixel_animator.animation == "walk_left", "normal enemy walk faces travel side")
	normal.queue_free()

	var boss := (load("res://scenes/enemies/boss_enemy.tscn") as PackedScene).instantiate() as BossEnemy
	boss.boss_kind = "final"
	boss.theme_id = "arcane_ruins"
	boss.position = scene.player.position + Vector2(6, 0)
	scene.add_child(boss)
	boss.set_physics_process(false)
	boss._facing = Vector2.LEFT
	boss._attack_timer = 10.0
	scene.player.position = boss.position + Vector2(6, 0)
	boss._physics_process(0.016)
	_check(boss.pixel_animator.actor_id == "astral_nexus" and boss.pixel_animator.animation == "idle_left", "Astral Leviathan idle does not reverse near centre")
	scene.player.position = boss.position + Vector2(40, 0)
	boss._physics_process(0.016)
	_check(boss.pixel_animator.animation == "idle_right", "Astral Leviathan idle turns toward clear side")
	scene.player.position = boss.position + Vector2(-140, 0)
	boss._physics_process(0.016)
	_check(boss.pixel_animator.animation == "walk_left", "Astral Leviathan walk faces travel side")
	boss.pixel_animator.trigger("attack", Vector2.RIGHT, 0.3)
	_check(boss.pixel_animator.animation == "attack_left" and boss.pixel_animator.flip_h, "Astral Leviathan right attack uses correctly directed real frames")
	boss.pixel_animator.trigger("hurt", Vector2.LEFT, 0.1)
	_check(not boss.pixel_animator.flip_h, "Astral Leviathan resets flip after attack")
	boss.queue_free()

	var archer := (load("res://scenes/enemies/melee_enemy.tscn") as PackedScene).instantiate()
	archer.visual_type = "fungus_archer"
	scene.add_child(archer)
	archer.pixel_animator.trigger("attack", Vector2.LEFT, 0.3)
	_check(archer.pixel_animator.animation == "attack_right" and archer.pixel_animator.flip_h, "Mushroom Ranger left attack uses correctly directed real frames")
	archer.queue_free()

	var paladin := (load("res://scenes/enemies/boss_enemy.tscn") as PackedScene).instantiate() as BossEnemy
	paladin.boss_kind = "mini"
	paladin.theme_id = "rootbound"
	scene.add_child(paladin)
	paladin.pixel_animator.trigger("attack", Vector2.LEFT, 0.3)
	paladin.pixel_animator.frame = 1
	_check(paladin.pixel_animator.flip_h, "Verdant Paladin left attack frame follows its facing")
	paladin.pixel_animator.frame = 2
	_check(not paladin.pixel_animator.flip_h, "Verdant Paladin left attack returns to normal frame orientation")
	paladin.pixel_animator.trigger("attack", Vector2.RIGHT, 0.3)
	paladin.pixel_animator.frame = 2
	_check(paladin.pixel_animator.flip_h, "Verdant Paladin right attack contact frame follows its facing")
	paladin.queue_free()
	scene.queue_free()
	print("Enemy facing runtime: ", passed, " passed, ", failed, " failed")
	quit(0 if failed == 0 else 1)
