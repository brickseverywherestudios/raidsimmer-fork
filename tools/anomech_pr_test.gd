# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Headless check of Paradise Regained and Polarizing Strikes on an AnoMech host's rolls: FRU-Sim's
## towers where and when the host's go off, its wing order, its timelines' times against the host's
## casts, and the host's wings and lines drawn.
##   godot --headless --path . res://tools/anomech_pr_test.tscn -- --test-relay=ws://127.0.0.1:7891
##       --test-code-file=<file> [--test-seconds=60]
extends "res://tools/anomech_host_test.gd"

const PARADISE_REGAINED := 40319
const WINGS_DARK_THEN_LIGHT := 40233
const WINGS_LIGHT_THEN_DARK := 40313
const TOWER := 40320
const POLARIZING_STRIKES := 40316
const POLARIZING_PATHS := 40234
const TOWER_CUES := ["tower_1_hit", "tower_2_hit", "tower_3_hit"]
# The timelines as p5_main.tscn has them: method -> its times.
const FRU_PR_TIMELINE := {"cast_paradise": [1.3], "spawn_tower_1": [6.0], "cast_wings": [8.3], "spawn_tower_2": [9.5],
	"spawn_tower_3": [13.0], "boss_face_t1": [15.0], "tower_1_hit": [15.7], "boss_face_t2": [18.5], "tower_2_hit": [19.2],
	"tower_3_hit": [22.7], "play_ps_seq": [24.7]}
const FRU_PS_TIMELINE := {"cast_polarizing": [3.5, 16.9, 21.6], "oracle_swing": [10.0, 14.7, 19.4, 24.1],
	"strike_hit": [10.3, 15.0, 19.7, 24.4], "cast_paths": [12.2], "echo_hit": [12.4, 17.1, 21.8, 26.7]}

var s := {}


func _init() -> void:
	seconds = 60.0


func on_rolls(m: Dictionary) -> void:
	s = AnoMechParadise.state(m)
	draw_host_actions(AnoMechParadise.action_shapes())


func check() -> void:
	expect(not s.is_empty(), "the host's rolls make a run")
	if s.is_empty():
		return
	print("[test] FRU-Sim state ", s)
	_check_timeline(FRU_PR_TIMELINE, AnoMechParadise.PR_CUES, 0.0)
	_check_timeline(FRU_PS_TIMELINE, AnoMechParadise.PS_CUES, AnoMechParadise.PS_OFFSET)
	for a in host([PARADISE_REGAINED], "cast"):
		expect_time(a["at"], AnoMechParadise.PR_CUES["cast_paradise"][0], "Paradise Regained cast")

	# The towers: where FRU-Sim puts them, when the host's go off.
	var tower_pos: Dictionary = load("res://scenes/p5/sequences/p5_pr_seq.gd").get_script_constant_map()["TOWER_POS"]
	var fru_towers := AnoMechParadise.tower_positions(s, tower_pos)
	var towers := host([TOWER])
	expect(towers.size() == 3, "three towers went off: %d" % towers.size())
	for i in mini(towers.size(), 3):
		var at := Vector2(towers[i]["position"].x, towers[i]["position"].z)
		var off: float = at.distance_to(fru_towers[i]) / AnoMechWire.SCALE
		expect(off < 0.1, "tower %d %.2f yalms from FRU-Sim's" % [i + 1, off])
		expect_time(towers[i]["at"], AnoMechParadise.PR_CUES[TOWER_CUES[i]][0], "tower %d" % (i + 1))

	# The wings: their order, and every cleave and buster drawn.
	var wings := host([WINGS_DARK_THEN_LIGHT, WINGS_LIGHT_THEN_DARK], "cast")
	expect(wings.size() == 1, "one wings cast")
	if wings.size() == 1:
		expect((wings[0]["id"] == WINGS_DARK_THEN_LIGHT) == s["dark_first"], "wing order: host %d, FRU-Sim dark first %s" % [wings[0]["id"], s["dark_first"]])
		expect_time(wings[0]["at"], AnoMechParadise.PR_CUES["cast_wings"][0], "wings cast")
	var cleaves := host([AnoMechParadise.WINGS_CLEAVE_LIGHT, AnoMechParadise.WINGS_CLEAVE_DARK])
	expect(cleaves.size() == 2, "two cleaves: %d" % cleaves.size())
	if not cleaves.is_empty():
		expect((cleaves[0]["id"] == AnoMechParadise.WINGS_CLEAVE_DARK) == s["dark_first"], "first cleave matches the wing order")
	var busters := host([AnoMechParadise.WINGS_BUSTER_LIGHT, AnoMechParadise.WINGS_BUSTER_DARK])
	expect(busters.size() == 2, "two busters: %d" % busters.size())
	_expect_drawn([AnoMechParadise.WINGS_CLEAVE_LIGHT, AnoMechParadise.WINGS_CLEAVE_DARK], "cleaves")
	var buster_hits := 0
	for b in busters:
		buster_hits += b["targets"].size()
	var drawn_busters := drawn.filter(func(d): return d["id"] in [AnoMechParadise.WINGS_BUSTER_LIGHT, AnoMechParadise.WINGS_BUSTER_DARK]).size()
	expect(drawn_busters == buster_hits, "busters drawn on %d of the host's %d targets" % [drawn_busters, buster_hits])

	# Polarizing Strikes: its casts on FRU-Sim's times, each round's lines and echoes drawn.
	for a in host([POLARIZING_STRIKES], "cast"):
		expect_time(a["at"], AnoMechParadise.PS_CUES["cast_polarizing"][0], "Polarizing Strikes cast")
	var paths := host([POLARIZING_PATHS], "cast")
	var path_cues := [AnoMechParadise.PS_CUES["cast_paths"][0], AnoMechParadise.PS_CUES["cast_polarizing"][1], AnoMechParadise.PS_CUES["cast_polarizing"][2]]
	expect(paths.size() == 3, "three Polarizing Paths casts: %d" % paths.size())
	for i in mini(paths.size(), 3):
		expect_time(paths[i]["at"], path_cues[i], "Polarizing Paths %d" % (i + 1))
	# The lines are casts, decided as their bars end and drawn from the cast; the echoes are instant.
	for pair in [[[AnoMechParadise.CRUEL_PATH_OF_LIGHT, AnoMechParadise.CRUEL_PATH_OF_DARKNESS], "strike_hit", "cast"],
			[[AnoMechParadise.CRUEL_PATH_OF_LIGHT_ECHO, AnoMechParadise.CRUEL_PATH_OF_DARKNESS_ECHO], "echo_hit", "effect"]]:
		var hits := host(pair[0], pair[2])
		expect(hits.size() == 8, "%s: 8 lines, got %d" % [pair[1], hits.size()])
		for a in hits:
			var decided: float = a["at"] + a["cast_time"]
			var round := 0
			for r in 4:
				if absf(decided - AnoMechParadise.PS_CUES[pair[1]][r]) < absf(decided - AnoMechParadise.PS_CUES[pair[1]][round]):
					round = r
			expect_time(decided, AnoMechParadise.PS_CUES[pair[1]][round], "%s %d round %d" % [pair[1], a["id"], round + 1])
		var drew := drawn.filter(func(d): return d["id"] in pair[0]).size()
		expect(drew == hits.size(), "%s drawn: %d of the host's %d" % [pair[1], drew, hits.size()])
	# Each echo goes where its line went.
	var lines := host([AnoMechParadise.CRUEL_PATH_OF_LIGHT, AnoMechParadise.CRUEL_PATH_OF_DARKNESS], "cast")
	var echoes := host([AnoMechParadise.CRUEL_PATH_OF_LIGHT_ECHO, AnoMechParadise.CRUEL_PATH_OF_DARKNESS_ECHO])
	for echo in echoes:
		var colour_line: int = echo["id"] - AnoMechParadise.CRUEL_PATH_OF_LIGHT_ECHO + AnoMechParadise.CRUEL_PATH_OF_LIGHT
		var matching := lines.filter(func(l): return l["id"] == colour_line and absf(echo["at"] - l["at"] - 2.6) < 0.3)
		expect(matching.size() == 1 and matching[0]["facing"].distance_to(echo["facing"]) < 0.01,
			"echo at %.2f along its line" % echo["at"])


func _expect_drawn(ids: Array, what: String) -> void:
	var hosts := host(ids).size()
	var drew := drawn.filter(func(d): return d["id"] in ids).size()
	expect(hosts == drew and hosts > 0, "%s drawn: %d of the host's %d" % [what, drew, hosts])


func _check_timeline(fru: Dictionary, cues: Dictionary, offset: float) -> void:
	var animation := Animation.new()
	var track := animation.add_track(Animation.TYPE_METHOD)
	for method in fru:
		for at in fru[method]:
			animation.track_insert_key(track, at, {"method": StringName(method), "args": []})
	var times := AnoMechTimeline.call_times(AnoMechTimeline.retime(animation, cues, offset))
	for method in fru:
		var want: Array = cues.get(method, []).map(func(t): return t - offset) if cues.has(method) else fru[method]
		var got: Array = times.get(method, [])
		var same := got.size() == want.size()
		for i in mini(got.size(), want.size()):
			same = same and absf(got[i] - want[i]) < 0.001
		expect(same, "retimed %s: %s, wanted %s" % [method, got, want])
