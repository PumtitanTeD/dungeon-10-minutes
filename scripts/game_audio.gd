class_name GameAudio
extends Node

const SFX := ["button", "sword", "bow", "staff", "damage", "dash", "door", "victory", "defeat"]
## v0.8.1: sounds made in code (no audio file).
const GENERATED := ["level_up", "divine"]
const ROOT := "res://assets/audio/"
const PLAYER_COUNT := 6

static var volume := 0.65
static var _instance: GameAudio
var _players: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}
var _last_play_ms: Dictionary = {}
var _next_player := 0
var _ambience: AudioStreamPlayer
## v0.8.2 Heart Frenzy heartbeat loop (made in code). heartbeat_on is the requested state
## (also true in headless runs, where no sound plays).
static var heartbeat_on := false
var _heartbeat: AudioStreamPlayer


static func _service() -> GameAudio:
	if DisplayServer.get_name() == "headless":
		return null
	if is_instance_valid(_instance):
		return _instance
	var tree := Engine.get_main_loop() as SceneTree
	var service := tree.root.get_node_or_null("GameAudio") as GameAudio
	if service == null:
		service = GameAudio.new()
		service.name = "GameAudio"
		tree.root.add_child.call_deferred(service)
	_instance = service
	return service


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for _index in range(PLAYER_COUNT):
		var player := AudioStreamPlayer.new()
		player.name = "Sfx%d" % _index
		add_child(player)
		_players.append(player)
	_ambience = AudioStreamPlayer.new()
	_ambience.name = "QuietAmbience"
	_ambience.stream = load(ROOT + "ambience.wav") as AudioStream
	if _ambience.stream is AudioStreamWAV:
		(_ambience.stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	add_child(_ambience)
	_apply_volume()
	_ambience.play()


static func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	var service := _service()
	if service != null:
		service._apply_volume()


func _apply_volume() -> void:
	var decibels := -80.0 if volume <= 0.001 else linear_to_db(volume)
	for player in _players:
		player.volume_db = decibels - 7.0
	if _ambience != null:
		_ambience.volume_db = decibels - 29.0


## Starts or stops the Frenzy heartbeat loop (volume in dB from DifficultyConfig).
static func set_heartbeat(on: bool, volume_db := -8.0) -> void:
	if heartbeat_on == on:
		return
	heartbeat_on = on
	var service := _service()
	if service != null:
		service.call_deferred("_apply_heartbeat", on, volume_db)


func _apply_heartbeat(on: bool, volume_db: float) -> void:
	if _heartbeat == null:
		_heartbeat = AudioStreamPlayer.new()
		_heartbeat.name = "Heartbeat"
		_heartbeat.stream = heartbeat()
		add_child(_heartbeat)
	_heartbeat.volume_db = volume_db + linear_to_db(maxf(volume, 0.001))
	if on and volume > 0.001:
		if not _heartbeat.playing:
			_heartbeat.play()
	else:
		_heartbeat.stop()


## Two low thumps (lub-dub) every 0.8 s, looping. 16-bit mono.
static func heartbeat() -> AudioStreamWAV:
	var rate := 22050
	var total := int(rate * 0.8)
	var data := PackedByteArray()
	data.resize(total * 2)
	for index in range(total):
		var t := float(index) / float(rate)
		var sample := 0.0
		for beat in [[0.0, 58.0, 0.9], [0.22, 52.0, 0.65]]:
			var local: float = t - float(beat[0])
			if local >= 0.0:
				sample += sin(TAU * float(beat[1]) * local) * exp(-local * 18.0) * minf(1.0, local * 300.0) * float(beat[2])
		data.encode_s16(index * 2, int(clampf(sample * 0.7, -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = total
	return stream


static func play_sfx(kind: String) -> void:
	if volume <= 0.001 or (kind not in SFX and kind not in GENERATED):
		return
	var service := _service()
	if service != null:
		if service._players.is_empty():
			service.call_deferred("_play_sfx", kind)
		else:
			service._play_sfx(kind)


func _play_sfx(kind: String) -> void:
	if volume <= 0.001 or (kind not in SFX and kind not in GENERATED) or _players.is_empty():
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_play_ms.get(kind, -1000)) < 45:
		return
	_last_play_ms[kind] = now
	if not _cache.has(kind):
		if kind == "divine":
			_cache[kind] = chime([1568.0, 2093.0, 2637.0, 3136.0], 0.07, 0.3)
		else:
			_cache[kind] = chime() if kind in GENERATED else load(ROOT + kind + ".wav") as AudioStream
	var chosen := _players[_next_player]
	for player in _players:
		if not player.playing:
			chosen = player
			break
	_next_player = (_next_player + 1) % _players.size()
	chosen.stop()
	chosen.stream = _cache[kind]
	chosen.play()


## v0.8.1 level-up chime: three quick rising notes (C6, E6, G6), 16-bit mono, 0.42 s.
## v0.8.2b Divine reveal: four higher, quicker notes (G6 C7 E7 G7) with a longer ring.
static func chime(notes: Array = [1046.5, 1318.5, 1568.0], step := 0.09, ring := 0.15) -> AudioStreamWAV:
	var rate := 22050
	var note_length := int(rate * step)
	var total := note_length * notes.size() + int(rate * ring)
	var data := PackedByteArray()
	data.resize(total * 2)
	for index in range(total):
		var sample := 0.0
		for note_index in range(notes.size()):
			var start := note_index * note_length
			if index < start:
				continue
			var t := float(index - start) / float(rate)
			var envelope := exp(-t * 9.0) * minf(1.0, t * 400.0)
			sample += sin(TAU * float(notes[note_index]) * t) * envelope * 0.32
		data.encode_s16(index * 2, int(clampf(sample, -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = data
	return stream
