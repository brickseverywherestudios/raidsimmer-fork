# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Light Rampant on an AnoMech host's rolls: the chained loop, the hammer baiters, the Powerful
## Light pair, the first Lightsteeped stacks, the orbs' order and Banish; and the host's times.
## From FruP2LightRampantState and its Scenario in AnoMech.
class_name AnoMechLightRampant
extends RefCounted

const MESSAGE := "fruP2LightRampantAiReplayState"
const SCENE := "res://scenes/p2/p2_lr_main.tscn"
const ANIMATION := "light_ramp"

# The host's loop (its slots 0-5) as FRU-Sim's: both chain each to the next and the last to the
# first, so n0-n1-n2-s0-s1-s2 is the host's loop in order.
const CHAIN_KEYS := ["n0", "n1", "n2", "s0", "s1", "s2"]
const SUPPORTS := ["t1", "t2", "h1", "h2"]
const DPS := ["m1", "m2", "r1", "r2"]

# FRU-Sim's timeline calls at the host's run times, when the host decides each: where each hammer
# puddle drops (0.35s before its hit), the towers, Powerful Light, the orbs' bursts (4.7s casts
# from 22.43 and 25.4), the centre tower, Banish and the House of Light. Both start at 0.
const CUES := {
	"first_puddle_snapshot": [15.5],
	"second_puddle_snapshot": [17.08],
	"third_puddle_snapshot": [18.66],
	"towers_snapshot": [19.0],
	"move_post_tower": [19.6],
	"forth_puddle_snapshot": [20.24],
	"fifth_puddle_snapshot": [21.82],
	"second_orbs_spawn": [22.43],
	"group_soak_hit": [25.0],
	"first_orbs_hit": [27.13],
	"second_orbs_hit": [30.1],
	"show_halo_orbs": [32.0],
	"middle_tower_snapshot": [33.8],
	"spread_pairs_hit": [37.1],
	"start_house_cast": [40.23],
	"protean_wave_hits": [45.95],
}


## The FRU-Sim state the host's rolls make: {lr_party, spread_keys, orb_keys, lightsteeped_keys,
## n_orb_pattern, halo_spread_pattern, pair_keys}; {} if they aren't a possible run.
static func state(m: Dictionary) -> Dictionary:
	var slots := _roles(m.get("Slots", []))
	var steeped := _roles(m.get("InitiallySteeped", []))
	var weight := int(m.get("WeightSlot", -1))
	if slots.size() != 8 or _distinct(slots) != 8 or steeped.size() != 4 or _distinct(steeped) != 4 or weight < 0 or weight > 5:
		return {}
	var lr_party := {"n_puddle": slots[6], "s_puddle": slots[7]}
	for i in CHAIN_KEYS.size():
		lr_party[CHAIN_KEYS[i]] = slots[i]
	var lightsteeped := steeped.duplicate()
	for key in AnoMechWire.ROLE_KEYS:
		if not key in lightsteeped:
			lightsteeped.append(key)
	return {
		"lr_party": lr_party, "spread_keys": [slots[6], slots[7]],
		"orb_keys": [CHAIN_KEYS[weight], CHAIN_KEYS[(weight + 1) % 6]],
		"lightsteeped_keys": lightsteeped,
		"north_lineup": slots.slice(0, 3), "south_lineup": slots.slice(3, 6),
		"n_orb_pattern": bool(m.get("NorthOrbsFirst", false)),
		"halo_spread_pattern": not bool(m.get("Pairs", false)),
		"pair_keys": SUPPORTS if bool(m.get("SupportPairs", false)) else DPS,
	}


## Puts FRU-Sim's Light Rampant (light_ramp_seq, after its instantiate_party) on the host's rolls.
static func apply(seq, m: Dictionary) -> Dictionary:
	var s := state(m)
	if s.is_empty():
		push_warning("[AnoMech] The host's Light Rampant rolls don't make a run: %s" % m)
		return {}
	seq.lr_party = s["lr_party"]
	seq.spread_keys = s["spread_keys"]
	seq.orb_keys = s["orb_keys"]
	seq.lightsteeped_keys = s["lightsteeped_keys"]
	seq.lr_north_lineup = s["north_lineup"]
	seq.lr_south_lineup = s["south_lineup"]
	seq.n_orb_pattern = s["n_orb_pattern"]
	seq.halo_spread_pattern = s["halo_spread_pattern"]
	print("[AnoMech] Light Rampant on the host's rolls: ", s)
	return s


static func _roles(values) -> Array:
	var out := []
	if values is Array:
		for value in values:
			out.append(AnoMechWire.role_key(AnoMechWire.parse_role(value)))
	return out.filter(func(k): return k != "")


static func _distinct(keys: Array) -> int:
	var seen := {}
	for key in keys:
		seen[key] = true
	return seen.size()
