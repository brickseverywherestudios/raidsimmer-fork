# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Headless check of Crystallize Time on an AnoMech host's rolls: who the host hits with each debuff,
## Quietus and Spirit Taker against FRU-Sim's slots, its hourglasses and Tidal Light against
## FRU-Sim's, its dragon heads where FRU-Sim flies them, its puddles, the rewind carrying the player
## back, and its times.
##   godot --headless --path . res://tools/anomech_ct_test.tscn -- --test-relay=ws://127.0.0.1:7891
##       --test-code-file=<file> [--test-seconds=76]
extends "res://tools/anomech_host_test.gd"

const DARK_AERO := 40280
const DARK_ERUPTION := 40274
const DARK_BLIZZARD := 40279
const DARK_WATER := 40271
const UNHOLY_DARKNESS := 40277
const QUIETUS := 40281
const MAELSTROM := 40299
const HALLOWED_WINGS_KNOCKBACK := 40332
const AKH_MORN_USURPER := 40248
const AKH_MORN_ORACLE := 40303
const ACTION_EFFECT_OFFSET := 0.3
const NA_WE_PRIO := ["h2", "h1", "t2", "t1", "m1", "m2", "r1", "r2"]
# p4_ct_main.tscn's hourglasses, and the pair each wave sets off in crystal_time_seq.
const HOURGLASSES := {"n": Vector2(26.4, 0), "ne": Vector2(13.2, 22.863), "se": Vector2(-13.2, 22.863),
	"s": Vector2(-26.4, 0), "sw": Vector2(-13.2, -22.863), "nw": Vector2(13.2, -22.863)}
const HG_CUES := ["hg_1_hit", "hg_2_hit", "hg_3_hit"]
const FRU_TIMELINE := {"start_ct_cast": [1.0], "assign_debuffs": [6.5], "show_tethers": [10.0], "hg_1_telegraph": [16.3],
	"hg_1_hit": [17.7], "water_hit": [18.7], "fireworks": [20.6], "aero_knockback": [21.1], "hg_2_tele": [21.6], "hg_2_hit": [23.0],
	"ud_hit": [23.6], "ew_exa_spawn": [24.3], "hg_3_telegraph": [26.8], "hg_3_hit": [28.2], "hide_usurper": [29.6, 41.0, 47.5, 52.5],
	"move_usurper_ns": [29.8, 53.1], "ns_exa_spawn": [30.6], "snapshot_rewinds": [39.6], "clone_cast_spirit": [39.9],
	"tele_usurper_mid": [41.4], "wings_out_anim": [41.6], "scan_rewind_ns": [42.0], "clone_cast_wings": [42.7],
	"usurper_jump": [43.4], "jump_hit": [44.0], "stun_players": [46.6], "slide_to_rewind": [48.0],
	"play_usurper_short": [49.3, 53.9], "knockback_1_hit": [49.9], "knockback_2_hit": [54.5], "unfreeze_player": [55.5],
	"hide_bosses": [56.8], "move_bosses_final": [57.6], "cast_akh_morn": [58.4], "akh_morn_hit": [61.9, 62.5, 63.1, 63.7]}

var s := {}
var lives := []


func _init() -> void:
	seconds = 80.0


func on_rolls(m: Dictionary) -> void:
	s = AnoMechCrystallize.state(m, NA_WE_PRIO)
	draw_host_actions(AnoMechCrystallize.action_shapes())


func _on_message(type: String, m: Dictionary) -> void:
	super(type, m)
	if type == AnoMechCrystallize.LIVE_MESSAGE:
		lives.append({"at": AnoMechNet.host_clock(), "live": AnoMechCrystallize.live(m)})


# Stands still until after the Returns are saved, then walks off, so the rewind carries it back.
func player_spot(t: float) -> Vector3:
	return (Vector3(-4, 0, 1) if t < 47.0 else Vector3(3, 0, -3)) * AnoMechWire.SCALE


func _process(delta: float) -> void:
	super(delta)
	for a in actions:
		if a["id"] == QUIETUS and not a.has("near"):
			a["near"] = AnoMechWire.ROLE_KEYS.filter(func(k): return _seat_at(k).distance_to(a["position"]) / AnoMechWire.SCALE < 1.0)
		if a["id"] == AnoMechCrystallize.LONGING_OF_THE_LOST and not a.has("head_off"):
			# How far from where FRU-Sim has the head that caught, as the catch arrives.
			var off := INF
			for side in 2:
				var head: Vector3 = AnoMechCrystallize.dragon_at(side, a["at"])["position"]
				off = minf(off, Vector2(a["position"].x, a["position"].z).distance_to(Vector2(head.x, head.z)) / AnoMechWire.SCALE)
			a["head_off"] = off
	var t := AnoMechNet.host_clock()
	if not is_nan(t) and t > 54.0 and rewound_to == Vector3.INF and player != null:
		rewound_to = player.global_position


var rewound_to := Vector3.INF


func _seat_at(key: String) -> Vector3:
	if key == seat and player != null:
		return player.global_position
	return AnoMechNet.seat_poses.get(key, {}).get("position", Vector3.INF)


func check() -> void:
	expect(not s.is_empty(), "the host's rolls make a run")
	if s.is_empty():
		return
	print("[test] FRU-Sim state ", s)
	var cues := AnoMechCrystallize.CUES
	check_timeline(FRU_TIMELINE, cues)
	var ct: Dictionary = s["party_ct"]
	var slots := func(keys): return keys.map(func(k): return ct[k])

	for pair in [[DARK_AERO, ["r_aero_sw", "r_aero_se"], "fireworks"], [DARK_ERUPTION, ["b_erupt"], "fireworks"],
			[DARK_BLIZZARD, ["r_ice_w", "r_ice_e", "b_ice"], "fireworks"], [DARK_WATER, ["b_water"], "water_hit"],
			[UNHOLY_DARKNESS, ["b_ud"], "ud_hit"]]:
		var hits := host([pair[0]])
		var fru: Array = slots.call(pair[1])
		expect(same_set(holders(hits), fru), "%d on %s, FRU-Sim %s" % [pair[0], holders(hits), fru])
		for a in hits:
			expect_time(a["at"], cues[pair[2]][0], "%d" % pair[0])
	# Quietus goes off where each holder stands (as the host last moved it); others may stand there too.
	var quietus := host([QUIETUS])
	var fru_quietus: Array = slots.call(s["quietus_keys"])
	expect(quietus.size() == 3, "3 Quietus: %d" % quietus.size())
	for key in fru_quietus:
		expect(quietus.any(func(a): return key in a.get("near", [])), "a Quietus where FRU-Sim's holder %s stands" % key)
	var spirit := host([AnoMechDarklit.SPIRIT_TAKER])
	expect(holders(spirit) == [s["jump_target"]], "Spirit Taker on %s, FRU-Sim %s" % [holders(spirit), s["jump_target"]])
	for a in spirit:
		expect_time(a["at"], cues["jump_hit"][0], "Spirit Taker")

	# Each wave's hourglasses are the pair FRU-Sim sets off, decided as their casts end.
	var nw: bool = s["nw_tether"]
	var pairs := [["n", "s"], ["ne", "sw"] if nw else ["nw", "se"], ["nw", "se"] if nw else ["ne", "sw"]]
	var maelstroms := host([MAELSTROM])
	expect(maelstroms.size() == 6, "6 Maelstroms: %d" % maelstroms.size())
	for wave in 3:
		var cue: float = cues[HG_CUES[wave]][0]
		var these := maelstroms.filter(func(a): return absf(a["at"] - ACTION_EFFECT_OFFSET - cue) < 1.0)
		expect(these.size() == 2, "wave %d: two hourglasses, got %d" % [wave + 1, these.size()])
		expect_at(these, pairs[wave].map(func(k): return HOURGLASSES[k]), "wave %d hourglass" % (wave + 1))
		for a in these:
			expect_time(a["at"] - ACTION_EFFECT_OFFSET, cue, "wave %d Maelstrom" % (wave + 1))

	# Tidal Light: east-west from the east when FRU-Sim's comes from there, then north-south.
	var strips := host([AnoMechCrystallize.TIDAL_LIGHT_FIRST, AnoMechCrystallize.TIDAL_LIGHT_REST])
	expect(strips.size() == 8, "8 Tidal Light strips: %d" % strips.size())
	var east: bool = s["exaline_spawns"] in [1, 2]
	var north: bool = s["exaline_spawns"] in [0, 1]
	for i in mini(strips.size(), 8):
		var a: Dictionary = strips[i]
		if i == 0:
			expect((a["position"].z > 0) == east, "first strips start %s" % ("east" if east else "west"))
		if i == 4:
			expect((a["position"].x > 0) == north, "second strips start %s" % ("north" if north else "south"))
	var drew := drawn.filter(func(d): return d["id"] in [AnoMechCrystallize.TIDAL_LIGHT_FIRST, AnoMechCrystallize.TIDAL_LIGHT_REST]).size()
	expect(drew == strips.size(), "Tidal Light drawn %d of %d" % [drew, strips.size()])

	# The heads catch where FRU-Sim flies them, and the host's puddles arrive.
	var catches := host([AnoMechCrystallize.LONGING_OF_THE_LOST])
	expect(catches.size() > 0, "the heads caught someone: %d" % catches.size())
	for a in catches:
		# Arriving late puts a catch behind where FRU-Sim has the head by then: 3 yalms a second.
		expect(a.get("head_off", INF) < 1.2, "a catch at %.2f was %.2f yalms from FRU-Sim's head" % [a["at"], a.get("head_off", INF)])
	print("[test] catches from FRU-Sim's heads: %s yalms" % [catches.map(func(a): return snappedf(a.get("head_off", INF), 0.01))])
	expect(drawn.filter(func(d): return d["id"] == AnoMechCrystallize.LONGING_OF_THE_LOST).size() == catches.size(), "catches drawn")
	var puddled := {}
	for l in lives:
		for key in l["live"]["puddles"]:
			puddled[key] = true
	expect(puddled.size() == catches.size(), "puddles from the host: %d for %d catches" % [puddled.size(), catches.size()])

	var carries := forced_moves.filter(func(f): return f["kind"] == "carry")
	expect(carries.size() == 1, "one carry: %d" % carries.size())
	for c in carries:
		expect_time(c["at"], cues["slide_to_rewind"][0], "rewind")
		expect(c["position"].distance_to(player_spot(0.0)) / AnoMechWire.SCALE < 0.1, "carried back to its Return")
	expect(rewound_to.distance_to(player_spot(0.0)) / AnoMechWire.SCALE < 0.1, "the player ended at its Return")

	var knockbacks := host([HALLOWED_WINGS_KNOCKBACK])
	expect(knockbacks.size() == 2, "two Hallowed Wings: %d" % knockbacks.size())
	for i in mini(knockbacks.size(), 2):
		expect_time(knockbacks[i]["at"] - ACTION_EFFECT_OFFSET, cues["knockback_%d_hit" % (i + 1)][0], "Hallowed Wings %d" % (i + 1))

	# The host's pushes of the player: a Dark Aero's (if it stood by one it doesn't hold) 30 yalms
	# 0.81s after its hit, Spirit Taker's, and each Hallowed Wings' 20 yalms 1.36s after it decides it.
	var wanted := []
	var my_ct := ""
	for key in s["party_ct"]:
		if s["party_ct"][key] == seat:
			my_ct = key
	for a in host([DARK_AERO]):
		if seat in a["targets"] and not my_ct.begins_with("r_aero"):
			wanted.append({"at": a["at"] + 0.81, "yalms": 30.0, "what": "Dark Aero"})
	wanted.append_array(spirit_taker_pushes(spirit, s["jump_target"]))
	for k in knockbacks:
		wanted.append({"at": k["at"] - ACTION_EFFECT_OFFSET + 1.36, "yalms": 20.0, "what": "Hallowed Wings"})
	wanted.sort_custom(func(a, b): return a["at"] < b["at"])
	check_pushes(wanted)
	for pair in [[AKH_MORN_USURPER, "t1"], [AKH_MORN_ORACLE, "t2"]]:
		var hits := host([pair[0]])
		expect(hits.size() == 4 and holders(hits).all(func(k): return k == pair[1]), "Akh Morn %d on %s" % [pair[0], pair[1]])
		for i in mini(hits.size(), 4):
			expect_time(hits[i]["at"], cues["akh_morn_hit"][i], "Akh Morn %d" % (i + 1))
