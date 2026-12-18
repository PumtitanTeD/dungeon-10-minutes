class_name BossFightLog
extends RefCounted
## v0.8.5b per-fight boss log (owner phone test of 0.8.5-alpha.1): every cast with its skill id,
## phase and boss HP %, every phase change, and the cast count per skill, appended to
## user://boss_fights.log when the fight ends. Settings > Copy boss log puts the file on the
## clipboard. Both only while boss.rules.fight_log = 1 (alpha builds; 0 for testers).

const PATH := "user://boss_fights.log"
## Test runs (--script) write here instead, wiped on first use in each process.
const TEST_PATH := "user://test_boss_fights.log"
## The file is trimmed to its newest half above this size (bytes).
const MAX_BYTES := 200000

static var _test_reset := false


static func enabled() -> bool:
	return GameData.boss_skills().value("rules.fight_log") >= 0.5


static func path() -> String:
	return TEST_PATH if MetaProgress.is_test_run() else PATH


## One fight as text. entries: [{"t", "kind": "cast"/"phase", "skill", "phase", "hp"}].
static func format_fight(boss_id: String, boss_kind: String, mode_id: String, max_hp: float, result: String, seconds: float, entries: Array) -> String:
	var lines: Array[String] = []
	lines.append("== %s %s mode=%s boss=%s (%s) hp=%d result=%s time=%.1fs" % [Time.get_datetime_string_from_system(), GameData.GAME_VERSION, mode_id, boss_id, boss_kind, roundi(max_hp), result, seconds])
	var counts := {}
	var order: Array = BossSkillConfig.skills_for(boss_id).duplicate()
	var ultimate := BossSkillConfig.ultimate_for(boss_id)
	if ultimate != "":
		order.append(ultimate)
	for skill in order:
		counts[skill] = 0
	for entry: Dictionary in entries:
		if String(entry.get("kind", "")) == "phase":
			lines.append("  %6.1fs  PHASE %d at %d%%" % [float(entry.t), int(entry.phase), roundi(float(entry.hp) * 100.0)])
			continue
		var skill := String(entry.get("skill", ""))
		counts[skill] = int(counts.get(skill, 0)) + 1
		lines.append("  %6.1fs  P%d %3d%%  %s" % [float(entry.t), int(entry.phase), roundi(float(entry.hp) * 100.0), skill])
	var parts: Array[String] = []
	for skill in counts:
		parts.append("%s %d" % [skill, int(counts[skill])])
	lines.append("  casts: " + ", ".join(parts))
	return "\n".join(lines) + "\n"


static func append(text: String) -> void:
	if not enabled():
		return
	var file_path := path()
	if file_path == TEST_PATH and not _test_reset:
		_test_reset = true
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	var old := read_all()
	if old.length() + text.length() > MAX_BYTES:
		old = old.substr(old.length() / 2)
		var cut := old.find("\n== ")
		old = old.substr(cut + 1) if cut >= 0 else ""
	var file := FileAccess.open(file_path, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(old + text)
	file.close()


static func read_all() -> String:
	var file_path := path()
	if not FileAccess.file_exists(file_path):
		return ""
	return FileAccess.get_file_as_string(file_path)


## Settings > Copy boss log. Returns the number of characters copied.
static func copy_to_clipboard() -> int:
	var text := read_all()
	DisplayServer.clipboard_set(text)
	return text.length()
