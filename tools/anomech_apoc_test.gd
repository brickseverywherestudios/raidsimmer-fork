# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Headless check of Apocalypse on an AnoMech host's rolls: who the host hits with each Dark Water
## and Spirit Taker against FRU-Sim's, its Apocalypse waves against FRU-Sim's rings, its Darkest
## Dance drawn, and its times against FRU-Sim's moved timelines.
##   godot --headless --path . res://tools/anomech_apoc_test.tscn -- --test-relay=ws://127.0.0.1:7891
##       --test-code-file=<file> [--test-seconds=56]
extends "res://tools/anomech_host_test.gd"

const DARK_WATER := 40271
const DARK_ERUPTION := 40274
const APOCALYPSE := 40297
const DARKEST_DANCE_KNOCKBACK := 40183
const WATER_CUES := ["", "short_water_hit", "med_water_hit", "long_water_hit"]
# p3_apoc_main.tscn's rings, and ApocLights' hits by wave.
const RINGS := {"n": Vector2(33.12, -0.07), "ne": Vector2(23.49, 23.72), "e": Vector2(0, 33.59), "se": Vector2(-23.53, 23.82),
	"s": Vector2(-33.26, -0.04), "sw": Vector2(-23.61, -23.75), "w": Vector2(-0.07, -33.55), "nw": Vector2(23.37, -23.85),
	"center": Vector2.ZERO}
const HITS_CW := [["n", "center", "s"], ["n", "center", "s", "ne", "sw"], ["n", "s", "ne", "sw", "e", "w"],
	["ne", "sw", "e", "w", "nw", "se"], ["e", "w", "nw", "se", "n", "s"], ["nw", "se", "n", "s", "ne", "sw"]]
const HITS_CCW := [["n", "center", "s"], ["n", "center", "s", "nw", "se"], ["n", "s", "nw", "se", "e", "w"],
	["nw", "se", "e", "w", "ne", "sw"], ["e", "w", "ne", "sw", "n", "s"], ["ne", "sw", "n", "s", "nw", "se"]]
const FRU_TIMELINE := {"cast_refrain": [2.1], "cast_dark_water": [7.2], "hide_stack_markers": [12.1], "add_water_debuffs": [12.8],
	"cast_apoc": [15.3], "short_lock_cd": [18.0], "cast_spirit": [21.5], "start_apoc": [22.0], "short_water_hit": [23.1],
	"spirit_taker_hit": [25.5], "cast_eruption": [30.9], "eruption_hit": [35.7], "med_lock_cd": [36.8], "cast_dance": [38.5],
	"med_water_hit": [41.9], "snapshot_jump": [43.2], "start_jump": [44.2], "long_lock_cd": [45.8], "kb_hit": [47.6],
	"long_water_hit": [50.9], "cast_shockwave": [51.2]}
const FRU_LIGHTS := {"pulse_rings": [0.0, 2.0, 4.0, 6.0, 8.0, 10.0], "hit_rings": [11.3, 13.3, 15.3, 17.3, 19.3, 21.3]}

var s := {}


func _init() -> void:
	seconds = 56.0


func on_rolls(m: Dictionary) -> void:
	s = AnoMechApocalypse.state(m)
	draw_host_actions(AnoMechApocalypse.action_shapes())


func check() -> void:
	expect(not s.is_empty(), "the host's rolls make a run")
	if s.is_empty():
		return
	print("[test] FRU-Sim state ", s)
	var cues := AnoMechApocalypse.CUES
	check_timeline(FRU_TIMELINE, cues)
	check_timeline(FRU_LIGHTS, AnoMechApocalypse.LIGHT_CUES, cues["start_apoc"][0])

	var waters := host([DARK_WATER])
	for duration in [1, 2, 3]:
		var cue: float = cues[WATER_CUES[duration]][0]
		var these := waters.filter(func(a): return absf(a["at"] - cue) < 1.0)
		var fru: Array = s["water_order"].slice(duration * 2, duration * 2 + 2)
		expect(same_set(holders(these), fru), "%s on %s, FRU-Sim %s" % [WATER_CUES[duration], holders(these), fru])
		for a in these:
			expect_time(a["at"], cue, WATER_CUES[duration])

	var spirit := host([AnoMechApocalypse.SPIRIT_TAKER])
	expect(holders(spirit) == [s["spirit_target"]], "Spirit Taker on %s, FRU-Sim %s" % [holders(spirit), s["spirit_target"]])
	for a in spirit:
		expect_time(a["at"], cues["spirit_taker_hit"][0], "Spirit Taker")
	var eruptions := host([DARK_ERUPTION])
	expect(eruptions.size() == 8, "8 eruptions: %d" % eruptions.size())
	for a in eruptions:
		expect_time(a["at"], cues["eruption_hit"][0], "Dark Eruption")

	# Each wave goes off on the rings FRU-Sim's lights hit that wave, turned as the host's.
	var turn := deg_to_rad(s["arena_rotation_deg"])
	var hits: Array = HITS_CW if s["cw_light"] else HITS_CCW
	var apocalypse := host([APOCALYPSE])
	expect(apocalypse.size() == 34, "host Apocalypse explosions: %d" % apocalypse.size())
	for wave in 6:
		var cue: float = AnoMechApocalypse.LIGHT_CUES["hit_rings"][wave]
		var these := apocalypse.filter(func(a): return absf(a["at"] - cue) < 0.9)
		var rings: Array = hits[wave].map(func(k): return RINGS[k].rotated(turn))
		expect(these.size() > 0, "wave %d went off" % (wave + 1))
		expect_at(these, rings, "wave %d explosion" % (wave + 1))
		for ring in rings:
			expect(these.any(func(a): return Vector2(a["position"].x, a["position"].z).distance_to(ring) / AnoMechWire.SCALE < 0.3),
				"wave %d hits FRU-Sim's ring at %s" % [wave + 1, ring])
		for a in these:
			expect_time(a["at"], cue, "wave %d" % (wave + 1))

	var dance := host([AnoMechApocalypse.DARKEST_DANCE])
	expect(dance.size() == 1, "one Darkest Dance: %d" % dance.size())
	for a in dance:
		expect_time(a["at"], cues["snapshot_jump"][0], "Darkest Dance")
	var dance_drawn := drawn.filter(func(d): return d["id"] == AnoMechApocalypse.DARKEST_DANCE).size()
	expect(dance.size() == 1 and dance_drawn == dance[0]["targets"].size(), "Darkest Dance drawn on %d" % dance_drawn)
	expect(landings > 0, "the host said where Darkest Dance lands")
	var wanted := spirit_taker_pushes(spirit, s["spirit_target"])
	for a in host([DARKEST_DANCE_KNOCKBACK]):
		expect_time(a["at"], cues["kb_hit"][0], "Darkest Dance knockback")
		# It pushes everyone 21 yalms away from the Oracle, 0.82s after its hit.
		wanted.append({"at": a["at"] + 0.82, "yalms": 21.0, "what": "Darkest Dance", "from": a["position"]})
	check_pushes(wanted)
	for p in pushes.filter(func(p): return absf(p["yalms"] - 21.0) < 0.05):
		var oracle: Vector3 = wanted.back()["from"]
		expect(Vector2(oracle.x, oracle.z).distance_to(Vector2(p["from"].x, p["from"].z)) / AnoMechWire.SCALE < 0.3,
			"Darkest Dance pushes away from the Oracle")


var landings := 0


func _on_message(type: String, m: Dictionary) -> void:
	super(type, m)
	if type == AnoMechApocalypse.LANDING_MESSAGE:
		landings += 1
