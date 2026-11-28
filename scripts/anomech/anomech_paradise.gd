# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Paradise Regained, and the Polarizing Strikes AnoMech runs on after it, on an AnoMech host's
## rolls and times; from FruP5ParadiseRegainedState and its Scenario in AnoMech. FRU-Sim plays
## them as two sequences, p5_pr_seq and p5_ps_seq.
class_name AnoMechParadise
extends RefCounted

const MESSAGE := "fruP5ParadiseRegainedAiReplayState"
const SCENE := "res://scenes/p5/p5_main.tscn"
const P5_SEQUENCE := 1
const PR_ANIMATION := "p5_pr_seq"
const PS_ANIMATION := "p5_ps_seq"

# FRU-Sim's Paradise Regained timeline at the host's times; both start at 0. The wings' cleaves
# and busters are drawn as the host casts them (below), so tower_N_hit is only the towers.
const PR_CUES := {
	"cast_paradise": [1.3],
	"spawn_tower_1": [6.0],
	"cast_wings": [8.3],
	"spawn_tower_2": [9.5],
	"spawn_tower_3": [13.0],
	"boss_face_t1": [15.5],
	"tower_1_hit": [15.7],
	"tower_2_hit": [19.2],
	"boss_face_t2": [19.4],
	"tower_3_hit": [22.7],
}

# Polarizing Strikes: four rounds 4.6s apart, from AnoMech's LinesAt (36.9); each round's lines
# are 0.2s casts, decided as their bars end. FRU-Sim's own sequence starts its first strike 10.3s
# in, so it is played from host time 26.6; its later "Polarizing Paths" casts are cast_polarizing
# calls.
const PS_OFFSET := 36.9 - 10.3
const PS_CUES := {
	"cast_polarizing": [30.35, 43.55, 48.15],
	"oracle_swing": [36.6, 41.2, 45.8, 50.4],
	"strike_hit": [37.1, 41.7, 46.3, 50.9],
	"cast_paths": [38.95],
	"echo_hit": [39.5, 44.1, 48.7, 53.3],
}

# Drawn as the host casts them: the wings' cleave on its tank and buster on the nearest (dark) or
# furthest (light) player, and Polarizing Strikes' light and dark lines on the two nearest Pandora
# (from their casts, so they show as the host aims them), each with its echo.
const WINGS_CLEAVE_LIGHT := 40314
const WINGS_CLEAVE_DARK := 40315
const WINGS_BUSTER_LIGHT := 39879
const WINGS_BUSTER_DARK := 39880
const CRUEL_PATH_OF_LIGHT := 40317
const CRUEL_PATH_OF_DARKNESS := 40318
const CRUEL_PATH_OF_LIGHT_ECHO := 40119
const CRUEL_PATH_OF_DARKNESS_ECHO := 40120
# Each round's line stays until its echo.
const LINE_LIFETIME := 2.6


static func action_shapes() -> Dictionary:
	var cleave := {"shape": "cone", "angle": 120.0, "length": 60.0, "lifetime": 0.5,
		"fail": [1, 1, "Wings of Dark and Light (Cleave)"], "fail_on_targets": true}
	var buster := {"shape": "circle_on_target", "radius": 13.0, "lifetime": 0.3, "color": Color.WEB_PURPLE,
		"fail": [1, 1, "Wings of Dark and Light (Tank Buster)"]}
	var line := {"shape": "line", "width": 12.0, "length": 50.0}
	var out := {}
	for pair in [[WINGS_CLEAVE_LIGHT, Color.GOLD], [WINGS_CLEAVE_DARK, Color.DARK_VIOLET]]:
		out[pair[0]] = cleave.merged({"color": pair[1]})
	out[WINGS_BUSTER_LIGHT] = buster
	out[WINGS_BUSTER_DARK] = buster
	out[CRUEL_PATH_OF_LIGHT] = line.merged({"lifetime": LINE_LIFETIME, "color": Color.GOLD, "fail": [4, 4, "Path of Light"], "on_cast": true})
	out[CRUEL_PATH_OF_DARKNESS] = line.merged({"lifetime": LINE_LIFETIME, "color": Color.DARK_VIOLET, "fail": [4, 4, "Path of Darkness"], "on_cast": true})
	out[CRUEL_PATH_OF_LIGHT_ECHO] = line.merged({"lifetime": 0.3, "color": Color.GOLD, "fail": [0, 0, "Path of Light (Echo)"]})
	out[CRUEL_PATH_OF_DARKNESS_ECHO] = line.merged({"lifetime": 0.3, "color": Color.DARK_VIOLET, "fail": [0, 0, "Path of Darkness (Echo)"]})
	return out


## The FRU-Sim state the host's rolls make: {arena_rotation_deg, ne_tower, dark_first}. AnoMech's
## towers start south and turn clockwise by thirds; the east one second is FRU-Sim's ne_tower.
static func state(m: Dictionary) -> Dictionary:
	var rotation := int(m.get("Rotation", -1))
	if rotation < 0 or rotation > 2:
		return {}
	return {"arena_rotation_deg": 120.0 * rotation, "ne_tower": bool(m.get("EastSecond", false)),
		"dark_first": bool(m.get("DarkFirst", false))}


## Puts FRU-Sim's Paradise Regained (p5_pr_seq) on the host's rolls; {} if they aren't a run.
static func apply(seq, m: Dictionary) -> Dictionary:
	var s := state(m)
	if s.is_empty():
		push_warning("[AnoMech] The host's Paradise Regained rolls don't make a run: %s" % m)
		return {}
	seq.arena_rotation_deg = s["arena_rotation_deg"]
	seq.ne_tower = s["ne_tower"]
	seq.dark_first = s["dark_first"]
	print("[AnoMech] Paradise Regained on the host's rolls: ", s)
	return s


## FRU-Sim's tower centres for its towers in order, in FRU-Sim space, as p5_pr_seq places them.
static func tower_positions(s: Dictionary, tower_pos: Dictionary) -> Array:
	var second := "ne" if s["ne_tower"] else "nw"
	var third := "nw" if s["ne_tower"] else "ne"
	return ["s", second, third].map(func(key): return tower_pos[key].rotated(deg_to_rad(s["arena_rotation_deg"])))
