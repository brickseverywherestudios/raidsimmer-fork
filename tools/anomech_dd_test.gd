# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Headless check of Darklit Dragonsong on an AnoMech host's rolls: who the host hits with its Dark
## Waters, Spirit Taker and Akh Morn against FRU-Sim's, its towers and wing against FRU-Sim's, the
## hits FRU-Sim takes from its packets drawn, the Oracle's landings, and its times.
##   godot --headless --path . res://tools/anomech_dd_test.tscn -- --test-relay=ws://127.0.0.1:7891
##       --test-code-file=<file> [--test-seconds=66]
extends "res://tools/anomech_host_test.gd"

const AKH_RHAI_CAST := 40237
const AKH_RHAI := 40238
const BRIGHT_HUNGER := 40213
const DARK_WATER := 40271
const HALLOWED_WINGS_LEFT := 40227
const HALLOWED_WINGS_RIGHT := 40228
const AKH_MORN_USURPER := 40248
const AKH_MORN_ORACLE := 40303
const TOWERS := [Vector2(19, 0), Vector2(-19, 0)]   # darklit_seq's TOWER_POS
const ACTION_EFFECT_OFFSET := 0.3
const FRU_TIMELINE := {"snapshot_ahk_aoe": [6.6], "ahk_hit": [9.3, 9.7, 10.1, 10.5, 10.9, 11.3, 11.7, 12.1, 12.5, 12.9, 13.3],
	"cast_darklit": [16.4], "show_cog_lockon": [21.6], "add_debuffs": [22.3], "spawn_lr_towers": [24.6],
	"activate_chains": [29.2], "towers_hit": [32.3], "cast_spirit_taker": [32.6], "snapshot_spirit": [35.5],
	"cast_hallowed": [35.7], "jump_hit": [36.7], "cast_somber": [38.8], "water_hallowed_hit": [40.5],
	"remove_chains": [43.5], "snapshot_farthest": [44.1], "fade_out_bosses": [51.9], "move_bosses_mid": [52.2],
	"cast_am": [53.2], "am_hit": [58.6, 59.2, 59.8, 60.4]}

var s := {}
var landings := []


func _init() -> void:
	seconds = 66.0


func on_rolls(m: Dictionary) -> void:
	s = AnoMechDarklit.state(m)
	draw_host_actions(AnoMechDarklit.action_shapes())


func _on_message(type: String, m: Dictionary) -> void:
	super(type, m)
	if type == AnoMechDarklit.LANDING_MESSAGE:
		landings.append(AnoMechDarklit.landing(m))


func check() -> void:
	expect(not s.is_empty(), "the host's rolls make a run")
	if s.is_empty():
		return
	print("[test] FRU-Sim state ", s)
	var cues := AnoMechDarklit.CUES
	check_timeline(FRU_TIMELINE, cues)

	var rhai_casts := host([AKH_RHAI_CAST], "cast")
	expect(rhai_casts.size() == 8, "8 Akh Rhai puddles: %d" % rhai_casts.size())
	# A cast is decided as its bar ends; its effect goes out ACTION_EFFECT_OFFSET after.
	for a in host([AKH_RHAI_CAST]):
		expect_time(a["at"] - ACTION_EFFECT_OFFSET, cues["ahk_hit"][0], "Akh Rhai first")
	var rhai := host([AKH_RHAI])
	for a in rhai:
		var nearest: float = cues["ahk_hit"].reduce(func(best, t): return t if absf(t - a["at"]) < absf(best - a["at"]) else best, cues["ahk_hit"][0])
		expect_time(a["at"], nearest, "Akh Rhai repeat")

	var hungers := host([BRIGHT_HUNGER])
	expect(hungers.size() == 2, "two towers: %d" % hungers.size())
	expect_at(hungers, TOWERS, "tower")
	for a in hungers:
		expect_time(a["at"], cues["towers_hit"][0], "towers")

	var waters := host([DARK_WATER])
	expect(same_set(holders(waters), s["water_keys"]), "Dark Water on %s, FRU-Sim %s" % [holders(waters), s["water_keys"]])
	for a in waters:
		expect_time(a["at"], cues["water_hallowed_hit"][0], "Dark Water")
	var wings := host([HALLOWED_WINGS_LEFT, HALLOWED_WINGS_RIGHT], "cast")
	expect(wings.size() == 1 and (wings[0]["id"] == HALLOWED_WINGS_RIGHT) == s["east_wing"], "Hallowed Wings on FRU-Sim's side")
	for a in wings:
		expect_time(a["at"], cues["cast_hallowed"][0], "Hallowed Wings cast")
		expect(absf(a["at"] + a["cast_time"] - cues["water_hallowed_hit"][0]) < 0.3,
			"Hallowed Wings decided at %.2f, FRU-Sim draws it at %.2f" % [a["at"] + a["cast_time"], cues["water_hallowed_hit"][0]])

	var spirit := host([AnoMechDarklit.SPIRIT_TAKER])
	expect(holders(spirit) == [s["spirit_jump_target"]], "Spirit Taker on %s, FRU-Sim %s" % [holders(spirit), s["spirit_jump_target"]])
	# Spirit Taker pushes the others it hits; nothing else in Darklit moves the player.
	check_pushes(spirit_taker_pushes(spirit, s["spirit_jump_target"]))
	for pair in [[[AnoMechDarklit.PATH_OF_LIGHT], "Path of Light", 4], [[AnoMechDarklit.SPIRIT_TAKER], "Spirit Taker", 1],
			[[AnoMechDarklit.SOMBER_DANCE_FAR], "Somber Dance (far)", 1], [[AnoMechDarklit.SOMBER_DANCE_NEAR], "Somber Dance (near)", 1]]:
		var hits := host(pair[0])
		expect(hits.size() == pair[2], "%s: %d of %d" % [pair[1], hits.size(), pair[2]])
		var want: int = hits.size() if pair[1] == "Path of Light" else hits.reduce(func(n, a): return n + a["targets"].size(), 0)
		var drew := drawn.filter(func(d): return d["id"] in pair[0]).size()
		expect(drew == want and drew > 0, "%s drawn %d, host %d" % [pair[1], drew, want])
	expect(landings.size() == 3 and landings.all(func(l): return not l.is_empty()), "three Oracle landings: %d" % landings.size())

	for pair in [[AKH_MORN_USURPER, "t1"], [AKH_MORN_ORACLE, "t2"]]:
		var hits := host([pair[0]])
		expect(hits.size() == 4 and holders(hits).all(func(k): return k == pair[1]), "Akh Morn %d on %s: %s" % [pair[0], pair[1], holders(hits)])
		for i in hits.size():
			expect_time(hits[i]["at"], cues["am_hit"][mini(i, 3)], "Akh Morn %d" % (i + 1))
