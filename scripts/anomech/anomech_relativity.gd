# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Ultimate Relativity on an AnoMech host's rolls: who holds which debuffs, the hourglasses' turn
## and sweeps, and the host's times; from FruP3UltimateRelativityState and its Scenario in AnoMech.
class_name AnoMechRelativity
extends RefCounted

const MESSAGE := "fruP3UltimateRelativityAiReplayState"
const SCENE := "res://scenes/p3/p3_ur_main.tscn"
const ANIMATION := "ult_relativity"

# AnoMech's RelativityDebuff.
const DEBUFFS := ["ShortDps", "ShortSupport", "MediumDps", "MediumSupport", "LongSupport", "LongDps"]
# AnoMech's hourglass clocks (0 north before the layout turns, then clockwise) as FRU-Sim's keys.
const CLOCK_KEYS := ["n", "ne", "e", "se", "s", "sw", "w", "nw"]

# FRU-Sim's timeline calls at the host's run times, when the host decides each: its fires and
# Unholy Darkness, the Returns saved, the hourglasses' Sinbound Meltdown casts, the stun and rewind,
# the debuffs resolving and Shell Crusher. The rest keep FRU-Sim's own times; both start at 0.
const CUES := {
	"hide_tethers": [20.65],
	"first_fire_hit": [22.8],
	"first_rotate": [23.9],
	"first_rewind_snapshot": [27.8],
	"second_fire_hit": [32.8],
	"second_rotate": [34.0],
	"second_rewind_snapshot": [37.8],
	"third_fires_hit": [42.8],
	"third_rotate": [44.95],
	"stun_players": [51.75],
	"slide_players": [52.83],
	"final_hit": [54.8],
	"cast_shell_crusher": [55.7],
	"shell_crusher_hit": [59.2],
}

# The hourglasses' lasers go at whoever stands nearest each when it fires, then sweep: drawn as
# the host fires them. FRU-Sim's Hourglass draws them alike.
const SINBOUND_MELTDOWN_FIRST := 40235
const SINBOUND_MELTDOWN_REST := 40292
const LASER := {"shape": "line", "width": 8.0, "length": 100.0, "lifetime": 0.3, "color": Color.ORANGE}


static func action_shapes() -> Dictionary:
	var first := LASER.duplicate()
	first["fail"] = [1, 1, "Sinbound Meltdown (Laser)"]
	first["fail_on_targets"] = true
	var rest := LASER.duplicate()
	rest["fail"] = [0, 0, "Sinbound Meltdown (Laser)"]
	return {SINBOUND_MELTDOWN_FIRST: first, SINBOUND_MELTDOWN_REST: rest}


## FRU-Sim's debuff slots (party_keys_ur) filled from the host's debuffs: each slot's seat. The two
## short DPS and two long supports split by the strat's priority, as FRU-Sim's party_setup does.
## {} if the host's debuffs aren't a possible run.
static func slots(m: Dictionary, dps_prio: Array, sup_prio: Array) -> Dictionary:
	var by_debuff := {}
	for debuff in DEBUFFS:
		by_debuff[debuff] = []
	var debuffs = m.get("Debuffs", {})
	if not (debuffs is Dictionary):
		return {}
	for role in debuffs:
		var key := AnoMechWire.role_key(AnoMechWire.parse_role(role))
		var debuff := AnoMechWire.parse_enum(debuffs[role], DEBUFFS)
		if key == "" or debuff < 0:
			return {}
		by_debuff[DEBUFFS[debuff]].append(key)
	var counts := {"ShortDps": 2, "ShortSupport": 1, "MediumDps": 1, "MediumSupport": 1, "LongSupport": 2, "LongDps": 1}
	for debuff in counts:
		if by_debuff[debuff].size() != counts[debuff]:
			return {}
	var short_dps: Array = by_debuff["ShortDps"]
	short_dps.sort_custom(func(a, b): return dps_prio.find(a) < dps_prio.find(b))
	var long_supports: Array = by_debuff["LongSupport"]
	long_supports.sort_custom(func(a, b): return sup_prio.find(a) < sup_prio.find(b))
	return {
		"f1_dps_sw": short_dps[0], "f1_dps_se": short_dps[1], "f1_sup": by_debuff["ShortSupport"][0],
		"f2_dps": by_debuff["MediumDps"][0], "f2_sup": by_debuff["MediumSupport"][0],
		"f3_sup_nw": long_supports[0], "f3_sup_ne": long_supports[1], "f3_dps": by_debuff["LongDps"][0],
	}


## The FRU-Sim state the host's rolls make: {party_keys_ur, dps_ice, ud_keys, arena_rotation_deg,
## hourglass_rotations (0 clockwise, 1 not), shell_crusher_target (a seat)}; {} if they aren't a
## possible run.
static func state(m: Dictionary, dps_prio: Array, sup_prio: Array) -> Dictionary:
	var keys := slots(m, dps_prio, sup_prio)
	var darkness = m.get("Darkness", [])
	if keys.is_empty() or not (darkness is Array) or darkness.size() != 3:
		return {}
	var slot_of := {}
	for slot in keys:
		slot_of[keys[slot]] = slot
	var ud_keys := []
	for role in darkness:
		var key := AnoMechWire.role_key(AnoMechWire.parse_role(role))
		if not slot_of.has(key):
			return {}
		ud_keys.append(slot_of[key])
	var mask := int(m.get("ClockwiseMask", 0))
	var rotations := {}
	for clock in CLOCK_KEYS.size():
		rotations[CLOCK_KEYS[clock]] = 0 if (mask >> clock) & 1 else 1
	return {
		"party_keys_ur": keys, "dps_ice": bool(m.get("DpsIce", false)), "ud_keys": ud_keys,
		"arena_rotation_deg": 45 * posmod(int(m.get("North", 0)), 8), "hourglass_rotations": rotations,
		"shell_crusher_target": AnoMechWire.role_key(AnoMechWire.parse_role(m.get("ShellCrusherTarget", -1))),
	}


## Puts FRU-Sim's Ultimate Relativity (ult_relativity_seq, after its instantiate_party) on the
## host's rolls. Returns the host's state, or {} if its rolls aren't a possible run.
static func apply(seq, m: Dictionary) -> Dictionary:
	var prios: Array = [[seq.na_dps_prio, seq.na_sup_prio], [seq.eu_dps_prio, seq.eu_sup_prio],
		[seq.grey_dps_prio, seq.grey_sup_prio]][clampi(seq.selected_strat, 0, 2)]
	var s := state(m, prios[0], prios[1])
	if s.is_empty():
		push_warning("[AnoMech] The host's Ultimate Relativity rolls don't make a run: %s" % m)
		return {}
	seq.party_keys_ur = s["party_keys_ur"]
	seq.dps_ice = s["dps_ice"]
	seq.ud_keys = s["ud_keys"]
	seq.arena_rotation_deg = s["arena_rotation_deg"]
	seq.special_markers.rotation.y = deg_to_rad(-s["arena_rotation_deg"])
	seq.hourglass_rotations = s["hourglass_rotations"]
	print("[AnoMech] Ultimate Relativity on the host's rolls: ", s)
	return s
