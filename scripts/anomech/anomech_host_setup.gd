# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## What the AnoMech host has chosen in its lobby (scenario, AI strat, settings) and your seat, as
## FRU-Sim's own settings, so its arena and the dropdowns along the top match the host's: the
## mechanic, its strat, your debuff where the host sets one, Pandora's part, and your role.
## Written to SavedVariables in memory only (its file is written only through
## GameEvents.variable_saved), and put back as they were with restore().
class_name AnoMechHostSetup

# AnoMech's scenario list (ScenarioCatalog: the same order upstream and in mekfork) by index, as
# FRU-Sim's: seq is its selected_seq (scenes/menus/main.gd); strat its setting for the mechanic,
# with FRU-Sim's strat for each of the host's AIs in AiStrats order (-1: FRU-Sim has none like
# it, so yours stays); debuff the message whose Debuffs names yours; p5 Pandora's part.
# 9 is Diamond Dust, which FRU-Sim doesn't have.
const SCENARIOS := {
	10: {"seq": 0, "strat": "p2_lr_strat", "ai": [0, 3]},     # NA Conga, JP Mana
	11: {"seq": 1, "strat": "p3_ur_strat", "ai": [0, -1], "debuff": "ur"},  # NA, JP Mana
	12: {"seq": 2, "strat": "p3_sa_strat", "ai": [0, 3]},     # NA, JP Mana
	13: {"seq": 3, "strat": "p4_dd_strat", "ai": [0, 0, 3]},  # NA, NA (you take Somber Dance), JP Mana
	14: {"seq": 4, "strat": "p4_ct_strat", "ai": [0, -1], "debuff": "ct"},  # NA, JP Mana
	15: {"seq": 5, "p5": 0},  # Fulgent Blade
	16: {"seq": 5, "p5": 1},  # Paradise Regained
}
const SCENES := ["res://scenes/p2/p2_lr_main.tscn", "res://scenes/p3/p3_ur_main.tscn",
	"res://scenes/p3/p3_apoc_main.tscn", "res://scenes/p4/p4_dd_main.tscn",
	"res://scenes/p4/p4_ct_main.tscn", "res://scenes/p5/p5_main.tscn"]
# The host's debuffs (RelativityDebuff, CrystallizeDebuff) as FRU-Sim's debuff dropdowns' items.
const UR_DEBUFFS := ["ShortDps", "ShortSupport", "MediumDps", "MediumSupport", "LongSupport", "LongDps"]
const UR_ITEMS := [1, 1, 2, 2, 3, 3]   # Short Fire, Med Fire, Long Fire
const CT_DEBUFFS := ["RedAero", "RedIce", "BlueEruption", "BlueIce", "BlueDarkness", "BlueWater"]
const CT_ITEMS := [1, 2, 3, 4, 5, 6]   # Aero/Red .. Water/Blue
const RANDOM := 0

## FRU-Sim's arena for the host's scenario `index`, or "" if FRU-Sim has none.
static func scene(index: int) -> String:
	return SCENES[SCENARIOS[index]["seq"]] if SCENARIOS.has(index) else ""


## Sets FRU-Sim's settings to the host's lobby choices and `seat`, keeping in `own` (once) what
## they were. Returns the arena for the host's scenario, or "" if FRU-Sim has none.
static func apply(index: int, ai: int, settings_json: String, seat: String, own: Dictionary) -> String:
	var role := AnoMechWire.party_role(seat)
	if role >= 0:
		_set_setting("player_role", role, own)
		_set_global("selected_role_index", role, own)
	if not SCENARIOS.has(index):
		return ""
	var s: Dictionary = SCENARIOS[index]
	_set_setting("selected_seq", s["seq"], own)
	if s.has("p5"):
		_set_global("p5_selected_seq", s["p5"], own)
	if s.has("strat") and ai >= 0 and ai < s["ai"].size() and s["ai"][ai] >= 0:
		_set_setting(s["strat"], s["ai"][ai], own)
	if s.has("debuff"):
		_set_debuff(s["debuff"], _settings_debuff(s["debuff"], settings_json, role), own)
	return SCENES[s["seq"]]


## Pandora's part the host's run is (Fulgent Blade or Paradise Regained).
static func apply_p5_sequence(p5: int, own: Dictionary) -> void:
	_set_global("p5_selected_seq", p5, own)


## Your debuff from a run's rolls, once the host has rolled it.
static func apply_run(type: String, m: Dictionary, seat: String, own: Dictionary) -> void:
	var which := "ur" if type == AnoMechRelativity.MESSAGE else "ct" if type == AnoMechCrystallize.MESSAGE else ""
	if which == "":
		return
	var debuffs = m.get("Debuffs", {})
	if debuffs is Dictionary:
		for role in debuffs:
			if AnoMechWire.role_key(AnoMechWire.parse_role(role)) == seat:
				_set_debuff(which, _item(which, debuffs[role]), own)


## Puts back what apply() and apply_run() changed.
static func restore(own: Dictionary) -> void:
	for key in own:
		var at: Array = key.split(":")
		if at[0] == "setting" and SavedVariables.save_data.has("settings"):
			SavedVariables.save_data["settings"][at[1]] = own[key]
		elif at[0] == "global":
			Global.set(at[1], own[key])
	own.clear()


# The debuff the host's settings give `role` before any roll: the seat's own pin (Debuffs, then
# Crystallize Time's SeatDebuffs), else Random, which is what the host rolls from.
static func _settings_debuff(which: String, settings_json: String, role: int) -> int:
	var settings = JSON.parse_string(settings_json) if settings_json != "" else null
	if not (settings is Dictionary) or role < 0:
		return RANDOM
	var forced = settings.get("Debuffs")
	if forced is Dictionary and forced.has(AnoMechWire.ROLE_NAMES[role]):
		return _item(which, forced[AnoMechWire.ROLE_NAMES[role]])
	var seats = settings.get("SeatDebuffs")
	if which == "ct" and seats is Dictionary and seats.get("Seats") is Array and role < seats["Seats"].size():
		var pinned = seats["Seats"][role]
		if pinned != null:
			return _item(which, pinned)
	return RANDOM


static func _item(which: String, value: Variant) -> int:
	var names: Array = UR_DEBUFFS if which == "ur" else CT_DEBUFFS
	var items: Array = UR_ITEMS if which == "ur" else CT_ITEMS
	var i := AnoMechWire.parse_enum(value, names)
	return items[i] if i >= 0 and i < items.size() else RANDOM


static func _set_debuff(which: String, item: int, own: Dictionary) -> void:
	_set_global("p3_selected_debuff" if which == "ur" else "p4_ct_selected_debuff", item, own)


static func _set_setting(key: String, value: Variant, own: Dictionary) -> void:
	if not SavedVariables.save_data.has("settings"):
		return
	if not own.has("setting:" + key):
		own["setting:" + key] = SavedVariables.save_data["settings"].get(key)
	SavedVariables.save_data["settings"][key] = value


static func _set_global(name: String, value: Variant, own: Dictionary) -> void:
	if not own.has("global:" + name):
		own["global:" + name] = Global.get(name)
	Global.set(name, value)
