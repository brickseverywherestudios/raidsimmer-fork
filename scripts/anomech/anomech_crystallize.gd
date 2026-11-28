# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Crystallize Time on an AnoMech host's rolls: who holds which debuff, which hourglasses go last,
## the Tidal Light corner, Quietus and Spirit Taker; the dragon heads on the host's path, its
## puddles and cleanses; and the host's times. From FruP4CrystallizeTimeState and its Scenario in
## AnoMech.
class_name AnoMechCrystallize
extends RefCounted

const MESSAGE := "fruP4CrystallizeTimeAiReplayState"
const LIVE_MESSAGE := "fruP4CrystallizeTimeLiveUpdate"
const SCENE := "res://scenes/p4/p4_ct_main.tscn"
const ANIMATION := "crystal_time"

# AnoMech's CrystallizeDebuff and CrystallizeCorner (the corner is FRU-Sim's exaline_spawns,
# whose Intercards run in the same order).
const DEBUFFS := ["RedAero", "RedIce", "BlueEruption", "BlueIce", "BlueDarkness", "BlueWater"]
const CORNERS := ["NW", "NE", "SE", "SW"]
const SINGLE_SLOTS := {"BlueEruption": "b_erupt", "BlueIce": "b_ice", "BlueDarkness": "b_ud", "BlueWater": "b_water"}

# FRU-Sim's timeline calls at the host's run times, when the host decides each; both start at 0.
# FRU-Sim's own runs about 5.2s ahead of the host's. The hourglasses' Maelstroms are 1.2s casts and
# Hallowed Wings 0.2s ones, decided as their bars end.
const CUES := {
	"start_ct_cast": [1.0],
	"assign_debuffs": [11.8],
	"show_tethers": [15.1],
	"hg_1_telegraph": [21.5],
	"hg_1_hit": [22.7],
	"water_hit": [23.9],
	"fireworks": [25.9],
	"aero_knockback": [26.4],
	"hg_2_tele": [27.0],
	"hg_2_hit": [28.2],
	"ud_hit": [28.8],
	"ew_exa_spawn": [29.3],
	"hg_3_telegraph": [31.95],
	"hg_3_hit": [33.15],
	"hide_usurper": [34.4, 46.2, 52.7, 57.6],
	"move_usurper_ns": [35.1, 58.1],
	"ns_exa_spawn": [35.7],
	"snapshot_rewinds": [44.8],
	"clone_cast_spirit": [45.1],
	"tele_usurper_mid": [46.9],
	"wings_out_anim": [47.0],
	"scan_rewind_ns": [47.2],
	"clone_cast_wings": [47.5],
	"usurper_jump": [48.5],
	"jump_hit": [48.5],
	"stun_players": [51.8],
	"slide_to_rewind": [52.8],
	"play_usurper_short": [53.7, 58.3],
	"knockback_1_hit": [53.9],
	"knockback_2_hit": [58.5],
	"unfreeze_player": [60.8],
	"hide_bosses": [62.5],
	"move_bosses_final": [63.3],
	"cast_akh_morn": [64.0],
	"akh_morn_hit": [69.0, 70.05, 71.1, 72.15],
}

# The heads' path (FruP4CrystallizeTimeState.DragonPosition): half a circle from the north to the
# south, one each side, 12.6 yalms out. The host's heads chase a point half a second along it, and
# run about HEAD_LEAD ahead of it.
const HEAD_LEAD := 0.6
const DRAGONS_MOVE_AT := 20.2
const DRAGON_START_ANGLE := 0.1526
const DRAGON_ANGULAR_SPEED := 0.237

# Drawn as the host casts them: each head's catch, and the Tidal Light strips (casts, decided as their
# bars end).
const LONGING_OF_THE_LOST := 40241
const TIDAL_LIGHT_FIRST := 40252
const TIDAL_LIGHT_REST := 40253


static func action_shapes() -> Dictionary:
	var strip := {"shape": "line", "width": 97.0, "length": 23.74, "lifetime": 0.7, "color": Color(1, 0.647059, 0, 0.5), "on_cast": true,
		"fail": [0, 0, "Tidal Light (Exawave)"]}
	return {
		LONGING_OF_THE_LOST: {"shape": "circle", "radius": 27.2, "lifetime": 0.3, "color": Color(0.886, 0.871, 0.287, 0.5)},
		TIDAL_LIGHT_FIRST: strip, TIDAL_LIGHT_REST: strip,
	}


## The FRU-Sim state the host's rolls make: {party_ct, nw_tether, exaline_spawns, quietus_keys
## (slots), jump_target}; {} if they aren't a possible run. The two red aeros and the two red ices
## split west and east by FRU-Sim's strat priority, as its own setup does.
static func state(m: Dictionary, we_prio: Array) -> Dictionary:
	var debuffs = m.get("Debuffs", {})
	var corner := AnoMechWire.parse_enum(m.get("Corner", -1), CORNERS)
	var spirit := AnoMechWire.role_key(AnoMechWire.parse_role(m.get("SpiritTakerTarget", -1)))
	if not (debuffs is Dictionary) or debuffs.size() != 8 or corner < 0 or spirit == "":
		return {}
	var holders := {}
	for debuff in DEBUFFS:
		holders[debuff] = []
	for role in debuffs:
		var debuff := AnoMechWire.parse_enum(debuffs[role], DEBUFFS)
		var key := AnoMechWire.role_key(AnoMechWire.parse_role(role))
		if debuff < 0 or key == "":
			return {}
		holders[DEBUFFS[debuff]].append(key)
	if holders["RedAero"].size() != 2 or holders["RedIce"].size() != 2 or SINGLE_SLOTS.keys().any(func(d): return holders[d].size() != 1):
		return {}
	var by_prio := func(a, b): return we_prio.find(a) < we_prio.find(b)
	holders["RedAero"].sort_custom(by_prio)
	holders["RedIce"].sort_custom(by_prio)
	var party_ct := {"r_aero_sw": holders["RedAero"][0], "r_aero_se": holders["RedAero"][1],
		"r_ice_w": holders["RedIce"][0], "r_ice_e": holders["RedIce"][1]}
	for debuff in SINGLE_SLOTS:
		party_ct[SINGLE_SLOTS[debuff]] = holders[debuff][0]
	var quietus := []
	for role in m.get("Quietus", []):
		var key := AnoMechWire.role_key(AnoMechWire.parse_role(role))
		if party_ct.find_key(key) == null:
			return {}
		quietus.append(party_ct.find_key(key))
	if quietus.size() != 3:
		return {}
	return {"party_ct": party_ct, "nw_tether": bool(m.get("SlowNorthwest", false)), "exaline_spawns": corner,
		"quietus_keys": quietus, "jump_target": spirit}


## Puts FRU-Sim's Crystallize Time (crystal_time_seq, after its instantiate_party) on the host's
## rolls, and its dragons on the host's path.
static func apply(seq, s: Dictionary) -> void:
	seq.party_ct = s["party_ct"].duplicate()
	seq.nw_tether = s["nw_tether"]
	seq.quietus_keys = s["quietus_keys"].duplicate()
	seq.jump_target = s["jump_target"]
	seq.exaline_spawns = s["exaline_spawns"]
	seq.east_exa = s["exaline_spawns"] in [1, 2]
	seq.north_exa = s["exaline_spawns"] in [0, 1]
	for dragon in [seq.dragon_w, seq.dragon_e]:
		dragon.active = false
		dragon.set_process(false)
	# The host's strips are drawn from its casts; FRU-Sim's exalines only show.
	for exaline in [seq.exaline_ew, seq.exaline_ns]:
		var player: AnimationPlayer = exaline.animation_player
		for name in player.get_animation_list():
			AnoMechTimeline.use(player, name, AnoMechTimeline.without(player.get_animation(name), "spawn_line"))
	print("[AnoMech] Crystallize Time on the host's rolls: ", s)


## Where the head on `side` (0 west, 1 east) is at host time `t`, in FRU-Sim space, and the way it
## faces.
static func dragon_at(side: int, t: float) -> Dictionary:
	var angle := minf(PI, maxf(0.0, t + HEAD_LEAD - DRAGONS_MOVE_AT) * DRAGON_ANGULAR_SPEED + DRAGON_START_ANGLE)
	var local := Vector3((-1.0 if side == 0 else 1.0) * 12.6 * sin(angle), 0, -12.6 * cos(angle))
	return {"position": AnoMechWire.local_to_sim(local), "angle": angle * (-1.0 if side == 0 else 1.0)}


## The host's live update: {puddles: seat -> position (FRU-Sim space), wyrmclaw: [seats], wyrmfang: [seats]}.
static func live(m: Dictionary) -> Dictionary:
	var puddles := {}
	var given = m.get("Puddles", {})
	if given is Dictionary:
		for role in given:
			var p = given[role]
			if p is Array and p.size() == 3:
				puddles[AnoMechWire.role_key(AnoMechWire.parse_role(role))] = AnoMechWire.local_to_sim(Vector3(float(p[0]), 0, float(p[2])))
	var seats := func(values): return (values if values is Array else []).map(func(r): return AnoMechWire.role_key(AnoMechWire.parse_role(r)))
	return {"puddles": puddles, "wyrmclaw": seats.call(m.get("Wyrmclaw", [])), "wyrmfang": seats.call(m.get("Wyrmfang", []))}
