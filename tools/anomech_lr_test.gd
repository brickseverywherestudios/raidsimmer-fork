# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Headless check of Light Rampant on an AnoMech host's rolls: who the host hits with its hammers,
## Powerful Light and Banish against FRU-Sim's picks, its towers and orbs against FRU-Sim's, and
## its times against FRU-Sim's moved timeline.
##   godot --headless --path . res://tools/anomech_lr_test.tscn -- --test-relay=ws://127.0.0.1:7891
##       --test-code-file=<file> [--test-seconds=52]
extends "res://tools/anomech_host_test.gd"

const LUMINOUS_HAMMER := 40218
const BRIGHT_HUNGER := 40213
const POWERFUL_LIGHT := 40217
const BURST := 40219
const BANISH_PAIRS := 40222
const BANISH_SPREAD := 40223
const HOUSE_OF_LIGHT_CAST := 40189
const HOUSE_OF_LIGHT := 40188
const PUDDLE_CUES := ["first_puddle_snapshot", "second_puddle_snapshot", "third_puddle_snapshot",
	"forth_puddle_snapshot", "fifth_puddle_snapshot"]
const SNAPSHOT_BEFORE_HIT := 0.35
# light_ramp_seq's towers, and p2_lr_main.tscn's orbs (north pattern first, then south).
const TOWERS := [Vector2(19, -32.8), Vector2(37.7, 0), Vector2(19, 32.8), Vector2(-19, -32.8), Vector2(-37.7, 0), Vector2(-19, 32.8)]
const NORTH_ORBS := [Vector2(37.7, 0), Vector2(-19, 32.8), Vector2(-19, -32.8)]
const SOUTH_ORBS := [Vector2(19, 32.8), Vector2(-37.7, 0), Vector2(19, -32.8)]
const FRU_TIMELINE := {"cast_lr": [3.0], "assing_debuffs": [8.75], "spawn_solo_towers": [11.0],
	"first_puddle_snapshot": [15.6], "second_puddle_snapshot": [17.2], "third_puddle_snapshot": [18.8],
	"towers_snapshot": [19.0], "move_post_tower": [20.0], "forth_puddle_snapshot": [20.4], "fifth_puddle_snapshot": [22.0],
	"second_orbs_spawn": [23.0], "group_soak_hit": [25.0], "first_orbs_hit": [26.7], "second_orbs_hit": [29.6],
	"show_halo_orbs": [32.0], "middle_tower_snapshot": [33.7], "spread_pairs_hit": [37.1], "start_house_cast": [40.0],
	"protean_wave_hits": [45.0]}

var s := {}


func _init() -> void:
	seconds = 52.0


func on_rolls(m: Dictionary) -> void:
	s = AnoMechLightRampant.state(m)


func check() -> void:
	expect(not s.is_empty(), "the host's rolls make a run")
	if s.is_empty():
		return
	print("[test] FRU-Sim state ", s)
	check_timeline(FRU_TIMELINE, AnoMechLightRampant.CUES)
	var cues := AnoMechLightRampant.CUES
	var role_of := func(key): return s["lr_party"][key]

	var hammers := host([LUMINOUS_HAMMER])
	expect(hammers.size() == 10, "10 hammers: %d" % hammers.size())
	for wave in 5:
		var cue: float = cues[PUDDLE_CUES[wave]][0]
		var these := hammers.filter(func(a): return absf(a["at"] - SNAPSHOT_BEFORE_HIT - cue) < 0.8)
		expect(same_set(holders(these), s["spread_keys"]), "hammer wave %d on %s, FRU-Sim %s" % [wave + 1, holders(these), s["spread_keys"]])
		for a in these:
			expect_time(a["at"] - SNAPSHOT_BEFORE_HIT, cue, "hammer wave %d snapshot" % (wave + 1))

	var hungers := host([BRIGHT_HUNGER])
	var solo := hungers.filter(func(a): return a["at"] < 25.0)
	var centre := hungers.filter(func(a): return a["at"] >= 25.0)
	expect(solo.size() == 6 and centre.size() == 1, "towers: %d solo, %d centre" % [solo.size(), centre.size()])
	expect_at(solo, TOWERS, "tower")
	expect_at(centre, [Vector2.ZERO], "centre tower")
	for a in solo:
		expect_time(a["at"], cues["towers_snapshot"][0], "towers")
	for a in centre:
		expect_time(a["at"], cues["middle_tower_snapshot"][0], "centre tower")

	var light := host([POWERFUL_LIGHT])
	var weights: Array = s["orb_keys"].map(role_of)
	expect(same_set(holders(light), weights), "Powerful Light on %s, FRU-Sim %s" % [holders(light), weights])
	for a in light:
		expect_time(a["at"], cues["group_soak_hit"][0], "Powerful Light")

	var bursts := host([BURST], "cast")
	expect(bursts.size() == 6, "6 orb bursts: %d" % bursts.size())
	var first_orbs: Array = NORTH_ORBS if s["n_orb_pattern"] else SOUTH_ORBS
	var second_orbs: Array = SOUTH_ORBS if s["n_orb_pattern"] else NORTH_ORBS
	for a in bursts:
		var first: bool = a["at"] < 24.0
		expect_at([a], first_orbs if first else second_orbs, "%s orb" % ("first" if first else "second"))
		expect_time(a["at"] + a["cast_time"], cues["first_orbs_hit" if first else "second_orbs_hit"][0], "orb burst")

	var banish := host([BANISH_PAIRS, BANISH_SPREAD])
	var pairs: bool = not s["halo_spread_pattern"]
	expect(banish.all(func(a): return a["id"] == (BANISH_PAIRS if pairs else BANISH_SPREAD)), "Banish is %s" % ("pairs" if pairs else "spread"))
	var banished: Array = s["pair_keys"] if pairs else AnoMechWire.ROLE_KEYS
	expect(same_set(holders(banish), banished), "Banish on %s, FRU-Sim %s" % [holders(banish), banished])
	for a in banish:
		expect_time(a["at"], cues["spread_pairs_hit"][0], "Banish")
	for a in host([HOUSE_OF_LIGHT_CAST], "cast"):
		expect_time(a["at"], cues["start_house_cast"][0], "House of Light cast")
	var house := host([HOUSE_OF_LIGHT])
	expect(house.size() == 8, "8 House of Light proteans: %d" % house.size())
	for a in house:
		expect_time(a["at"], cues["protean_wave_hits"][0], "House of Light")
