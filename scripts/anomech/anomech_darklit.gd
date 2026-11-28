# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Darklit Dragonsong on an AnoMech host's rolls: the chained four and their loop, the Dark Waters,
## Spirit Taker's target and the wing's side; the Oracle's jumps where the host lands them; and the
## host's times. From FruP4DarklitDragonsongState and its Scenario in AnoMech.
class_name AnoMechDarklit
extends RefCounted

const MESSAGE := "fruP4DarklitDragonsongAiReplayState"
const LANDING_MESSAGE := "fruP4DarklitDragonsongOracleLandingUpdate"
const SCENE := "res://scenes/p4/p4_dd_main.tscn"
const ANIMATION := "darklit"

# AnoMech's PartyRole numbers: its NA lineup's DPS order, and the free DPS's.
const LINEUP_DPS := [6, 7, 4, 5]
const BAIT_DPS := [7, 6, 4, 5]
const SLOTS := ["nw", "ne", "se", "sw"]

# FRU-Sim's timeline calls at the host's run times, when the host decides each. Both start at 0.
# Akh Rhai's first hit is a 2.2s cast from 6.6, its repeats 0.59s apart. FRU-Sim draws Hallowed
# Wings with the Dark Waters (40.15), a moment after the host decides it (40.0).
const CUES := {
	"snapshot_ahk_aoe": [6.6],
	"ahk_hit": [8.8, 9.15, 9.74, 10.33, 10.92, 11.51, 12.1, 12.69, 13.28, 13.87, 14.46],
	"cast_darklit": [16.1],
	"show_cog_lockon": [21.1],
	"add_debuffs": [21.9],
	"spawn_lr_towers": [24.1],
	"activate_chains": [28.9],
	"towers_hit": [32.2],
	"cast_spirit_taker": [32.2],
	"snapshot_spirit": [35.1],
	"cast_hallowed": [35.3],
	"cast_somber": [38.4],
	"water_hallowed_hit": [40.15],
	"remove_chains": [42.9],
	"fade_out_bosses": [51.55],
	"move_bosses_mid": [52.2],
	"cast_am": [52.9],
	"am_hit": [57.75, 58.8, 59.85, 60.9],
}

# Aimed at whoever stands nearest the centre (Path of Light) or the Oracle, or farthest from her:
# drawn as the host casts them.
const PATH_OF_LIGHT := 40190
const SPIRIT_TAKER := 40289
const SOMBER_DANCE_FAR := 40284
const SOMBER_DANCE_NEAR := 40285
# The host sets the Oracle down this long after each jump's cast: Spirit Taker's, then the dances'.
const SPIRIT_TAKER_LANDS := 0.67
const SOMBER_DANCE_LANDS := 1.1


static func action_shapes() -> Dictionary:
	var jump := {"shape": "circle_on_target", "radius": 13.0, "lifetime": 0.3, "color": Color.REBECCA_PURPLE,
		"fail": [1, 1, "Darkest Dance (Oracle Jump)"]}
	return {
		PATH_OF_LIGHT: {"shape": "cone", "angle": 90.0, "length": 150.0, "lifetime": 0.5,
			"color": Color(0.8, 0.647059, 0, 0.6), "fail": [1, 1, "House of Light (Protean)"]},
		SPIRIT_TAKER: jump, SOMBER_DANCE_FAR: jump, SOMBER_DANCE_NEAR: jump,
	}


## The FRU-Sim state the host's rolls make: {tether_links (the loop, from the healer), party_dd
## (the host's NA lineup: chained NW, NE, SE, SW, then free), water_keys [chained, free],
## spirit_jump_target, east_wing}; {} if they aren't a possible run.
static func state(m: Dictionary) -> Dictionary:
	var tank := AnoMechWire.parse_role(m.get("ChainedTank", -1))
	var healer := AnoMechWire.parse_role(m.get("ChainedHealer", -1))
	var dps := []
	for value in m.get("DpsOrder", []):
		dps.append(AnoMechWire.parse_role(value))
	var shape := int(m.get("Shape", -1))
	var tether_water := int(m.get("TetherWaterIndex", -1))
	var free_water := int(m.get("FreeWaterIndex", -1))
	var spirit := AnoMechWire.role_key(AnoMechWire.parse_role(m.get("SpiritTakerTarget", -1)))
	if not tank in [0, 1] or not healer in [2, 3] or dps.size() != 4 or not LINEUP_DPS.all(func(r): return r in dps) \
			or shape < 0 or shape > 2 or tether_water < 0 or tether_water > 3 or free_water < 0 or free_water > 3 or spirit == "":
		return {}
	var pair: Array = LINEUP_DPS.filter(func(r): return r == dps[0] or r == dps[1])
	var free: Array = BAIT_DPS.filter(func(r): return r != dps[0] and r != dps[1])
	var links: Array = [[healer, pair[1], tank, pair[0]], [healer, tank, pair[1], pair[0]], [healer, tank, pair[0], pair[1]]][shape]
	var lineup: Array = [healer, tank, pair[1], pair[0], 5 - healer, 1 - tank, free[1], free[0]]
	if shape == 1:
		lineup = [lineup[0], lineup[2], lineup[1]] + lineup.slice(3)
	elif shape == 2:
		lineup = [lineup[0], lineup[3], lineup[2], lineup[1]] + lineup.slice(4)
	var keys: Array = lineup.map(func(r): return AnoMechWire.role_key(r))
	var party_dd := {}
	for i in 4:
		party_dd[SLOTS[i] + "_tether"] = keys[i]
		party_dd[SLOTS[i] + "_bait"] = keys[4 + i]
	return {
		"tether_links": links.map(func(r): return AnoMechWire.role_key(r)), "party_dd": party_dd,
		"water_keys": [keys[tether_water], keys[4 + free_water]], "spirit_jump_target": spirit,
		"east_wing": bool(m.get("EastWing", false)),
	}


## Puts FRU-Sim's Darklit Dragonsong (darklit_seq, after its instantiate_party) on the host's rolls.
static func apply(seq, s: Dictionary) -> void:
	seq.tether_links = s["tether_links"].duplicate()
	seq.party_dd = s["party_dd"].duplicate()
	seq.pre_swap_party_dd = s["party_dd"].duplicate()
	var dd: Dictionary = s["party_dd"]
	seq.spirit_spread_dd = {
		"nw_tether": dd["nw_tether"], "ne_tether": dd["ne_tether"], "se_tether": dd["se_tether"], "sw_tether": dd["sw_tether"],
		"w_sup": dd["nw_bait"], "w_dps": dd["sw_bait"], "e_sup": dd["ne_bait"], "e_dps": dd["se_bait"],
	}
	seq.water_keys = s["water_keys"].duplicate()
	seq.spirit_jump_target = s["spirit_jump_target"]
	seq.east_wing = s["east_wing"]
	print("[AnoMech] Darklit Dragonsong on the host's rolls: ", s)


## Where and how soon the Oracle lands, from the host's landing message: {position (FRU-Sim space),
## delay}, or {}.
static func landing(m: Dictionary) -> Dictionary:
	if not m.has("X") or not m.has("Z"):
		return {}
	return {"position": AnoMechWire.local_to_sim(Vector3(float(m["X"]), 0, float(m["Z"]))),
		"delay": SPIRIT_TAKER_LANDS if int(m.get("Jumps", 0)) <= 1 else SOMBER_DANCE_LANDS}
