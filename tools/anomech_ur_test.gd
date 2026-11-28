# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Headless check of Ultimate Relativity on an AnoMech host's rolls: FRU-Sim's debuff slots, its
## hourglasses' turn and sweeps, and its timeline's times, held against what the host's packets
## show it doing; the host's lasers drawn; and the host's rewind carrying the player back.
##   godot --headless --path . res://tools/anomech_ur_test.tscn -- --test-relay=ws://127.0.0.1:7891
##       --test-code-file=<file> [--test-seconds=70]
extends "res://tools/anomech_host_test.gd"

const DARK_FIRE := 40276
const DARK_BLIZZARD := 40279
const UNHOLY_DARKNESS := 40277
const DARK_ERUPTION := 40274
const DARK_WATER := 40271
const SHADOWEYE := 40278
const SINBOUND_MELTDOWN_CAST := 40291
const SHELL_CRUSHER_CAST := 40286
const SHELL_CRUSHER := 40287
const FIRE_CUES := ["first_fire_hit", "second_fire_hit", "third_fires_hit"]
const ROTATE_CUES := ["first_rotate", "second_rotate", "third_rotate"]
# ult_relativity_seq: the hourglasses each wave turns, and where p3_ur_main.tscn has each (x, z).
const WAVE_KEYS := [["nw", "ne", "s"], ["sw", "se", "n"], ["e", "w"]]
const HOURGLASS_AT := {"n": Vector2(23, 0), "s": Vector2(-23, 0), "e": Vector2(0, 23), "w": Vector2(0, -23),
	"ne": Vector2(16.26, 16.26), "se": Vector2(-16.26, 16.26), "nw": Vector2(16.26, -16.26), "sw": Vector2(-16.26, -16.26)}
# ult_relativity_seq's timeline as p3_ur_main.tscn has it: method -> its times.
const FRU_TIMELINE := {"start_ur_cast": [1.0], "assign_debuffs": [11.8], "hide_tethers": [20.3],
	"first_fire_hit": [22.9], "first_rotate": [23.9], "first_rewind_snapshot": [27.7], "second_fire_hit": [32.8],
	"second_rotate": [34.0], "second_rewind_snapshot": [37.7], "third_fires_hit": [42.8], "third_rotate": [45.0],
	"stun_players": [51.9], "slide_players": [53.3], "final_hit": [54.8], "cast_shell_crusher": [55.8],
	"shell_crusher_hit": [58.6]}
const NA_DPS := ["r2", "r1", "m1", "m2"]
const NA_SUP := ["h2", "h1", "t1", "t2"]

var s := {}


func _init() -> void:
	seconds = 66.0


func on_rolls(m: Dictionary) -> void:
	s = AnoMechRelativity.state(m, NA_DPS, NA_SUP)
	draw_host_actions(AnoMechRelativity.action_shapes())


# Stands still while the Returns are saved, then walks off, so the rewind has somewhere to carry it.
func player_spot(t: float) -> Vector3:
	return (Vector3(-4, 0, 1) if t < 45.0 else Vector3(3, 0, -3)) * AnoMechWire.SCALE


func check() -> void:
	expect(not s.is_empty(), "the host's rolls make a run")
	if s.is_empty():
		return
	print("[test] FRU-Sim state ", s)
	var slots: Dictionary = s["party_keys_ur"]
	var ice: bool = s["dps_ice"]
	_check_timeline()

	# Who the host hits with what, against the slots FRU-Sim gives them.
	var fires := [
		[slots["f1_dps_sw"], slots["f1_dps_se"]] + ([slots["f1_sup"]] if ice else []),
		[slots["f2_dps"], slots["f2_sup"]],
		[slots["f3_sup_nw"], slots["f3_sup_ne"]] + ([] if ice else [slots["f3_dps"]]),
	]
	for wave in 3:
		var cue: float = AnoMechRelativity.CUES[FIRE_CUES[wave]][0]
		var hit := _holders(host([DARK_FIRE]).filter(func(a): return absf(a["at"] - cue) < 1.0))
		expect(_same(hit, fires[wave]), "wave %d fires: host %s, FRU-Sim %s" % [wave, hit, fires[wave]])
		var darkness := _holders(host([UNHOLY_DARKNESS]).filter(func(a): return absf(a["at"] - cue) < 1.0))
		expect(darkness == [slots[s["ud_keys"][wave]]], "wave %d darkness: host %s, FRU-Sim %s" % [wave, darkness, slots[s["ud_keys"][wave]]])
		for a in host([DARK_FIRE, UNHOLY_DARKNESS]).filter(func(a): return absf(a["at"] - cue) < 1.0):
			expect_time(a["at"], cue, "wave %d %d" % [wave, a["id"]])
	var blizzard := _holders(host([DARK_BLIZZARD]))
	expect(blizzard == [slots["f3_dps" if ice else "f1_sup"]], "ice: host %s, FRU-Sim %s" % [blizzard, slots["f3_dps" if ice else "f1_sup"]])
	var eruptions := _holders(host([DARK_ERUPTION]))
	var fru_eruptions := ["f1_dps_se", "f1_dps_sw", "f1_sup", "f2_sup"].map(func(k): return slots[k])
	expect(_same(eruptions, fru_eruptions), "eruptions: host %s, FRU-Sim %s" % [eruptions, fru_eruptions])
	var water := _holders(host([DARK_WATER]))
	expect(water == [slots["f2_dps"]], "water: host %s, FRU-Sim %s" % [water, slots["f2_dps"]])
	var eyes := host([SHADOWEYE]).map(func(a): return a["holder"])
	var fru_eyes := ["f3_dps", "f3_sup_ne", "f3_sup_nw"].map(func(k): return slots[k])
	expect(_same(eyes, fru_eyes), "shadoweyes: host %s, FRU-Sim %s" % [eyes, fru_eyes])
	for a in host([DARK_ERUPTION, DARK_WATER, SHADOWEYE]):
		expect_time(a["at"], AnoMechRelativity.CUES["final_hit"][0], "final %d" % a["id"])
	var crusher := host([SHELL_CRUSHER])
	expect(crusher.size() == 1, "one Shell Crusher")
	if crusher.size() == 1:
		expect(_holders(crusher) == [s["shell_crusher_target"]], "Shell Crusher: host %s, FRU-Sim %s" % [_holders(crusher), s["shell_crusher_target"]])
		expect_time(crusher[0]["at"], AnoMechRelativity.CUES["shell_crusher_hit"][0], "Shell Crusher")
	for a in host([SHELL_CRUSHER_CAST], "cast"):
		expect_time(a["at"], AnoMechRelativity.CUES["cast_shell_crusher"][0], "Shell Crusher cast")

	_check_hourglasses()
	_check_rewind()


func _check_timeline() -> void:
	var animation := Animation.new()
	var track := animation.add_track(Animation.TYPE_METHOD)
	for method in FRU_TIMELINE:
		for at in FRU_TIMELINE[method]:
			animation.track_insert_key(track, at, {"method": StringName(method), "args": []})
	var times := AnoMechTimeline.call_times(AnoMechTimeline.retime(animation, AnoMechRelativity.CUES))
	for method in FRU_TIMELINE:
		var want: Array = AnoMechRelativity.CUES.get(method, FRU_TIMELINE[method])
		var got: Array = times.get(method, [])
		var same := got.size() == want.size()
		for i in mini(got.size(), want.size()):
			same = same and absf(got[i] - want[i]) < 0.001
		expect(same, "retimed %s: %s, wanted %s" % [method, got, want])


# Each wave's hourglasses: the host's lasers start from FRU-Sim's hourglass of that wave, and sweep
# the way FRU-Sim turns it. Every laser is drawn.
func _check_hourglasses() -> void:
	var turn := deg_to_rad(s["arena_rotation_deg"])
	var firsts := host([AnoMechRelativity.SINBOUND_MELTDOWN_FIRST])
	expect(firsts.size() == 8, "8 hourglasses fired: %d" % firsts.size())
	for first in firsts:
		var at := Vector2(first["position"].x, first["position"].z)
		var key := ""
		for k in HOURGLASS_AT:
			if key == "" or HOURGLASS_AT[k].rotated(turn).distance_to(at) < HOURGLASS_AT[key].rotated(turn).distance_to(at):
				key = k
		var off: float = HOURGLASS_AT[key].rotated(turn).distance_to(at) / AnoMechWire.SCALE
		expect(off < 0.3, "hourglass %s %.2f yalms from the host's" % [key, off])
		var wave := -1
		for w in 3:
			if key in WAVE_KEYS[w]:
				wave = w
		var cue: float = AnoMechRelativity.CUES[ROTATE_CUES[wave]][0]
		expect(first["at"] > cue and first["at"] < cue + 5.0, "hourglass %s fired in its wave (%d) at %.2f" % [key, wave, first["at"]])
		var sweep := host([AnoMechRelativity.SINBOUND_MELTDOWN_REST]).filter(func(a):
			return Vector2(a["position"].x, a["position"].z).distance_to(at) < 0.5 and a["at"] > first["at"] and a["at"] < first["at"] + 12.0)
		expect(sweep.size() == 9, "hourglass %s swept 9 more: %d" % [key, sweep.size()])
		var previous := Vector2(first["facing"].x, first["facing"].z)
		var clockwise: bool = s["hourglass_rotations"][key] == 0
		for a in sweep:
			var toward := Vector2(a["facing"].x, a["facing"].z)
			var step := previous.angle_to(toward)
			expect(absf(absf(step) - PI / 12.0) < 0.01 and (step > 0) == clockwise,
				"hourglass %s (%s) stepped %.1f degrees" % [key, "cw" if clockwise else "ccw", rad_to_deg(step)])
			previous = toward
	var lasers := host([AnoMechRelativity.SINBOUND_MELTDOWN_FIRST, AnoMechRelativity.SINBOUND_MELTDOWN_REST]).size()
	var drawn_lasers := drawn.filter(func(d): return d["shape"] == "line").size()
	expect(lasers == drawn_lasers, "lasers drawn: %d of the host's %d" % [drawn_lasers, lasers])
	for cast in host([SINBOUND_MELTDOWN_CAST], "cast"):
		var nearest := 0
		for w in 3:
			if absf(cast["at"] - AnoMechRelativity.CUES[ROTATE_CUES[w]][0]) < absf(cast["at"] - AnoMechRelativity.CUES[ROTATE_CUES[nearest]][0]):
				nearest = w
		expect_time(cast["at"], AnoMechRelativity.CUES[ROTATE_CUES[nearest]][0], "Sinbound Meltdown cast")


# The host carries the player back to where it stood when its Return was saved.
func _check_rewind() -> void:
	var carries := forced_moves.filter(func(f): return f["kind"] == "carry")
	expect(carries.size() == 1, "one carry: %d" % carries.size())
	if carries.size() != 1:
		return
	var back := player_spot(0.0)
	expect_time(carries[0]["at"], AnoMechRelativity.CUES["slide_players"][0], "rewind")
	var off: float = carries[0]["position"].distance_to(back) / AnoMechWire.SCALE
	expect(off < 0.1, "carried to %.2f yalms from where its Return was saved" % off)
	expect(rewound_to.distance_to(back) / AnoMechWire.SCALE < 0.1,
		"the player ended %.2f yalms from its Return" % (rewound_to.distance_to(back) / AnoMechWire.SCALE))


var rewound_to := Vector3.INF


func _process(delta: float) -> void:
	super(delta)
	var t := AnoMechNet.host_clock()
	if not is_nan(t) and t > 54.5 and rewound_to == Vector3.INF and player != null:
		rewound_to = player.global_position
	# Shadoweye is cast from its holder's spot: who stood there.
	for a in actions:
		if a["id"] == SHADOWEYE and not a.has("holder"):
			a["holder"] = nearest_seat(a["position"])


# The seat each hit was aimed at.
func _holders(hits: Array) -> Array:
	return hits.map(func(a): return a["animation_target"] if a["animation_target"] != "" else (a["targets"][0] if not a["targets"].is_empty() else ""))


func _same(a: Array, b: Array) -> bool:
	var x := a.duplicate()
	var y := b.duplicate()
	x.sort()
	y.sort()
	return x == y
