class_name MapConfig
extends Resource
## v0.8.4 Living Dungeons (docs/v083-map-spec.md). Defaults here and in data/map/map_config.tres;
## every value is overridable from config/tuning.csv as map.<key>.

const DEFAULTS := {
	# Look
	"decals_min": 0, "decals_max": 12,
	"small_props_max": 3, "props_max": 3, "ornaments_max": 2,
	"torches": 4, "face_deco_chance": 0.3,
	# Lighting
	"lights_cap": 10, "light_energy": 1.1, "light_scale": 0.9, "hero_light_energy": 0.6, "hero_light_scale": 1.3,
	"dark.stone": 0.82, "dark.arcane": 0.8, "dark.forged": 0.84, "dark.root": 0.82,
	# Ambient
	"particles": 18, "fog_alpha": 0.5, "fog_speed": 6.0,
	# Destructibles
	"destructible_min": 2, "destructible_max": 6, "gold_chance": 0.25, "gold_min": 3, "gold_max": 8,
	# Gimmick counts and rules
	"gimmick_min": 2, "gimmick_max": 4, "safe_cells": 3,
	# Stone
	"crumble_delay": 0.8, "crumble_pit_time": 6.0, "crumble_player_damage": 10.0,
	"dart_telegraph": 0.4, "dart_damage": 10.0, "dart_speed": 420.0, "dart_cooldown": 2.0,
	"rune_hits": 3, "rune_radius": 120.0, "rune_bonus": 0.2, "rune_time": 8.0,
	# Arcane
	"teleport_cooldown": 2.0, "mana_attack_speed": 0.25,
	"turret_hits": 4, "turret_interval": 2.2, "turret_range": 260.0, "turret_orb_speed": 90.0, "turret_damage": 8.0,
	# Forged
	"conveyor_speed": 60.0,
	"vent_telegraph": 1.0, "vent_burst": 1.0, "vent_off": 3.0, "vent_damage": 12.0, "vent_knockback": 160.0,
	"barrel_fuse": 0.4, "barrel_radius": 90.0, "barrel_enemy_damage": 30.0, "barrel_player_damage": 15.0,
	# Root
	"grass_lose_time": 1.0, "grass_alpha": 0.5, "grass_reveal_time": 0.6, "grass_patch_min": 3, "grass_patch_max": 6,
	"mushroom_heal": 8.0,
	"spore_radius": 70.0, "spore_slow": 0.4, "spore_time": 2.0,
	# Boss arenas
	"arena_zoom": 0.92, "arena_zoom_time": 0.5, "arena_torch_step": 0.15, "arena_centre_scale": 0.75, "arena_decal_alpha": 0.85,
}

## key: [min, max, English, Thai]
const INFO := {
	"decals_min": [0, 50, "Fewest floor decals per room", "รอยตกแต่งพื้นต่ำสุดต่อห้อง"],
	"decals_max": [0, 50, "Most floor decals per room", "รอยตกแต่งพื้นสูงสุดต่อห้อง"],
	"small_props_max": [0, 30, "Most small 1-cell props per room", "ของตกแต่งเล็ก (1 ช่อง) สูงสุดต่อห้อง"],
	"props_max": [0, 10, "Most large props per room (they block movement)", "ของตกแต่งใหญ่สูงสุดต่อห้อง (ขวางทางเดิน)"],
	"ornaments_max": [0, 10, "Most 2x2 floor ornaments per room", "ลายพื้น 2x2 สูงสุดต่อห้อง"],
	"torches": [0, 10, "Wall torches per room", "คบเพลิงบนผนังต่อห้อง"],
	"face_deco_chance": [0, 1, "Chance a wall face is decorated (0.3 = 30%)", "โอกาสที่หน้าผนังมีลวดลาย (0.3 = 30%)"],
	"lights_cap": [1, 32, "Most lights per room (hero light included)", "แสงสูงสุดต่อห้อง (รวมแสงของฮีโร่)"],
	"light_energy": [0, 4, "Torch and prop light strength", "ความสว่างของคบเพลิงและของตกแต่ง"],
	"light_scale": [0.1, 4, "Torch and prop light size", "ขนาดแสงของคบเพลิงและของตกแต่ง"],
	"hero_light_energy": [0, 4, "Hero light strength", "ความสว่างแสงรอบฮีโร่"],
	"hero_light_scale": [0.1, 4, "Hero light size", "ขนาดแสงรอบฮีโร่"],
	"dark.stone": [0, 1, "Stone room brightness with lighting on (1 = no darkening)", "ความสว่างห้องหินเมื่อเปิดแสง (1 = ไม่มืดลง)"],
	"dark.arcane": [0, 1, "Arcane room brightness with lighting on", "ความสว่างห้องเวทเมื่อเปิดแสง"],
	"dark.forged": [0, 1, "Forged room brightness with lighting on", "ความสว่างห้องโรงหลอมเมื่อเปิดแสง"],
	"dark.root": [0, 1, "Root room brightness with lighting on", "ความสว่างห้องรากไม้เมื่อเปิดแสง"],
	"particles": [0, 100, "Ambient particles per room", "อนุภาคบรรยากาศต่อห้อง"],
	"fog_alpha": [0, 1, "Fog strength (0 = off)", "ความเข้มหมอก (0 = ปิด)"],
	"fog_speed": [0, 100, "Fog drift speed (px/s)", "หมอกเลื่อนเร็วแค่ไหน (px/วินาที)"],
	"destructible_min": [0, 20, "Fewest breakable props per combat room", "ของทำลายได้ต่ำสุดต่อห้องต่อสู้"],
	"destructible_max": [0, 20, "Most breakable props per combat room", "ของทำลายได้สูงสุดต่อห้องต่อสู้"],
	"gold_chance": [0, 1, "Breakable prop gold chance (0.25 = 25%)", "โอกาสได้ทองจากของทำลายได้ (0.25 = 25%)"],
	"gold_min": [0, 1000, "Breakable prop gold, lowest", "ทองจากของทำลายได้ ต่ำสุด"],
	"gold_max": [0, 1000, "Breakable prop gold, highest", "ทองจากของทำลายได้ สูงสุด"],
	"gimmick_min": [0, 20, "Fewest gimmicks per combat room", "กลไกต่ำสุดต่อห้องต่อสู้"],
	"gimmick_max": [0, 20, "Most gimmicks per combat room", "กลไกสูงสุดต่อห้องต่อสู้"],
	"safe_cells": [0, 10, "No hazard within N cells of the hero start", "ไม่มีกับดักภายในกี่ช่องจากจุดเริ่มของฮีโร่"],
	"crumble_delay": [0.05, 10, "Crumbling floor: seconds before it falls", "พื้นถล่ม: กี่วินาทีก่อนพัง"],
	"crumble_pit_time": [0.5, 60, "Crumbling floor: seconds it stays a pit", "พื้นถล่ม: เป็นหลุมกี่วินาที"],
	"crumble_player_damage": [0, 1000, "Crumbling floor: damage to a hero still on it (then moved to safe floor)", "พื้นถล่ม: ดาเมจต่อฮีโร่ที่ยังยืนอยู่ (แล้วย้ายไปพื้นปลอดภัย)"],
	"dart_telegraph": [0.05, 5, "Dart plate: warning before darts fire (s)", "แผ่นลูกดอก: เตือนก่อนยิง (วินาที)"],
	"dart_damage": [0, 1000, "Dart damage (hero and enemies)", "ดาเมจลูกดอก (ฮีโร่และศัตรู)"],
	"dart_speed": [10, 3000, "Dart speed (px/s)", "ความเร็วลูกดอก (px/วินาที)"],
	"dart_cooldown": [0, 30, "Dart plate: seconds before it can fire again", "แผ่นลูกดอก: ยิงซ้ำได้ทุกกี่วินาที"],
	"rune_hits": [1, 50, "Rune statue: hits to break", "รูปปั้นรูน: ตีกี่ครั้งถึงแตก"],
	"rune_radius": [10, 1000, "Rune statue: buff radius (px)", "รูปปั้นรูน: รัศมีบัฟ (px)"],
	"rune_bonus": [0, 5, "Rune statue: hero damage bonus (0.2 = +20%)", "รูปปั้นรูน: โบนัสดาเมจฮีโร่ (0.2 = +20%)"],
	"rune_time": [0, 120, "Rune statue: buff time (s)", "รูปปั้นรูน: บัฟนานกี่วินาที"],
	"teleport_cooldown": [0, 30, "Teleport pad cooldown (s)", "แท่นวาร์ป: คูลดาวน์ (วินาที)"],
	"mana_attack_speed": [0, 5, "Mana pool attack speed bonus (0.25 = +25%)", "บ่อมานา: โบนัสความเร็วโจมตี (0.25 = +25%)"],
	"turret_hits": [1, 50, "Crystal turret: hits to break", "ป้อมคริสตัล: ตีกี่ครั้งถึงแตก"],
	"turret_interval": [0.2, 30, "Crystal turret: seconds between orbs", "ป้อมคริสตัล: ยิงทุกกี่วินาที"],
	"turret_range": [10, 2000, "Crystal turret: range (px)", "ป้อมคริสตัล: ระยะยิง (px)"],
	"turret_orb_speed": [10, 2000, "Crystal turret: orb speed (px/s)", "ป้อมคริสตัล: ความเร็วลูกแก้ว (px/วินาที)"],
	"turret_damage": [0, 1000, "Crystal turret: orb damage", "ป้อมคริสตัล: ดาเมจลูกแก้ว"],
	"conveyor_speed": [0, 1000, "Conveyor push speed (px/s)", "สายพาน: ความเร็วดัน (px/วินาที)"],
	"vent_telegraph": [0.1, 10, "Steam vent: warning time (s)", "ช่องไอน้ำ: เตือนก่อนพ่น (วินาที)"],
	"vent_burst": [0.1, 10, "Steam vent: burst time (s)", "ช่องไอน้ำ: พ่นนานกี่วินาที"],
	"vent_off": [0.1, 30, "Steam vent: off time (s)", "ช่องไอน้ำ: หยุดนานกี่วินาที"],
	"vent_damage": [0, 1000, "Steam vent damage", "ช่องไอน้ำ: ดาเมจ"],
	"vent_knockback": [0, 2000, "Steam vent knock-back speed (px/s)", "ช่องไอน้ำ: แรงกระเด็น (px/วินาที)"],
	"barrel_fuse": [0, 10, "Explosive barrel fuse (s)", "ถังระเบิด: ดีเลย์ก่อนระเบิด (วินาที)"],
	"barrel_radius": [10, 1000, "Explosive barrel radius (px)", "ถังระเบิด: รัศมี (px)"],
	"barrel_enemy_damage": [0, 10000, "Explosive barrel damage to enemies", "ถังระเบิด: ดาเมจต่อศัตรู"],
	"barrel_player_damage": [0, 1000, "Explosive barrel damage to the hero", "ถังระเบิด: ดาเมจต่อฮีโร่"],
	"grass_lose_time": [0, 10, "Tall grass: seconds before enemies lose the hero", "หญ้าสูง: ศัตรูหาฮีโร่ไม่เจอหลังกี่วินาที"],
	"grass_alpha": [0.1, 1, "Tall grass: hero opacity while hidden", "หญ้าสูง: ความทึบของฮีโร่ขณะซ่อน"],
	"grass_reveal_time": [0, 10, "Tall grass: an attack reveals the hero for N s", "หญ้าสูง: โจมตีแล้วถูกเห็นกี่วินาที"],
	"grass_patch_min": [1, 20, "Tall grass: fewest cells per patch", "หญ้าสูง: ช่องต่อกอ ต่ำสุด"],
	"grass_patch_max": [1, 30, "Tall grass: most cells per patch", "หญ้าสูง: ช่องต่อกอ สูงสุด"],
	"mushroom_heal": [0, 1000, "Healing mushroom HP (once per room)", "เห็ดฟื้นฟู: HP (ครั้งเดียวต่อห้อง)"],
	"spore_radius": [10, 1000, "Spore pod radius (px)", "ฝักสปอร์: รัศมี (px)"],
	"spore_slow": [0, 0.95, "Spore pod slow (0.4 = 40% slower)", "ฝักสปอร์: ช้าลง (0.4 = 40%)"],
	"spore_time": [0, 30, "Spore pod slow time (s)", "ฝักสปอร์: ช้านานกี่วินาที"],
	"arena_zoom": [0.5, 1, "Boss arena entry: camera zoom-out (0.92 = 8% wider)", "เข้าห้องบอส: กล้องซูมออก (0.92 = กว้างขึ้น 8%)"],
	"arena_zoom_time": [0, 5, "Boss arena entry: zoom pulse time (s)", "เข้าห้องบอส: เวลาซูม (วินาที)"],
	"arena_torch_step": [0, 2, "Boss arena entry: seconds between torches lighting", "เข้าห้องบอส: คบเพลิงติดทีละกี่วินาที"],
	"arena_centre_scale": [0.25, 1, "Boss arena centrepiece draw scale", "ห้องบอส: ขนาดวาดของรูปปั้นกลาง"],
	"arena_decal_alpha": [0, 1, "Boss arena floor decal opacity", "ห้องบอส: ความทึบลายพื้น"],
}

@export var values: Dictionary = {}
var _filled := false


## Copies every default into `values` once, so the tuning registry can read and restore them.
func fill_defaults() -> MapConfig:
	if not _filled:
		_filled = true
		for key in DEFAULTS:
			if not values.has(key):
				values[key] = DEFAULTS[key]
	return self


func value(key: String) -> float:
	if values.has(key):
		return float(values[key])
	return float(DEFAULTS.get(key, 0.0))


func int_value(key: String) -> int:
	return roundi(value(key))


static func info(key: String) -> Array:
	return INFO.get(key, [0, 100000, key, key])
