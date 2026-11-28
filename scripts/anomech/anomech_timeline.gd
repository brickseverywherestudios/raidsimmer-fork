# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## FRU-Sim's mechanic timelines moved onto an AnoMech host's run clock.
class_name AnoMechTimeline
extends RefCounted


## A copy of `source` whose method calls happen at the host's times. `cues` maps a method name to
## the host clock times of its calls in the order the timeline makes them, across all its tracks;
## `offset` is the host time the animation's 0 is played at. Calls not in `cues` keep their time.
static func retime(source: Animation, cues: Dictionary, offset := 0.0) -> Animation:
	var timed: Animation = source.duplicate(true)
	var calls := []   # [time, track, value]
	for track in timed.get_track_count():
		if timed.track_get_type(track) != Animation.TYPE_METHOD:
			continue
		for key in timed.track_get_key_count(track):
			calls.append([timed.track_get_key_time(track, key), track, timed.track_get_key_value(track, key)])
		for key in range(timed.track_get_key_count(track) - 1, -1, -1):
			timed.track_remove_key(track, key)
	calls.sort_custom(func(a, b): return a[0] < b[0])
	var made := {}
	for call in calls:
		var method := String(call[2].get("method", ""))
		var n: int = made.get(method, 0)
		made[method] = n + 1
		var at: float = call[0]
		if cues.has(method) and n < cues[method].size():
			at = maxf(float(cues[method][n]) - offset, 0.0)
		# A key already there would be replaced: two calls the host makes at once go a moment apart.
		while timed.track_find_key(call[1], at, Animation.FIND_MODE_APPROX) != -1:
			at += 0.002
		timed.track_insert_key(call[1], at, call[2])
		timed.length = maxf(timed.length, at + 0.1)
	return timed


## A copy of `source` without its calls to `method`.
static func without(source: Animation, method: String) -> Animation:
	var out: Animation = source.duplicate(true)
	for track in out.get_track_count():
		if out.track_get_type(track) != Animation.TYPE_METHOD:
			continue
		for key in range(out.track_get_key_count(track) - 1, -1, -1):
			if String(out.track_get_key_value(track, key).get("method", "")) == method:
				out.track_remove_key(track, key)
	return out


## Swaps `player`'s animation `name` for `animation`.
static func use(player: AnimationPlayer, name: String, animation: Animation) -> void:
	var library: AnimationLibrary = player.get_animation_library("").duplicate()
	library.remove_animation(name)
	library.add_animation(name, animation)
	player.remove_animation_library("")
	player.add_animation_library("", library)


## Retimes `player`'s `name` on the host's cues and plays it on the host's clock.
static func play(player: AnimationPlayer, name: String, cues: Dictionary, offset := 0.0) -> void:
	use(player, name, retime(player.get_animation(name), cues, offset))
	AnoMechNet.play_on_host_clock(player, name, offset)


## The time each method in `animation` is first called, for checks: method -> [times].
static func call_times(animation: Animation) -> Dictionary:
	var out := {}
	for track in animation.get_track_count():
		if animation.track_get_type(track) != Animation.TYPE_METHOD:
			continue
		for key in animation.track_get_key_count(track):
			var method := String(animation.track_get_key_value(track, key).get("method", ""))
			if not out.has(method):
				out[method] = []
			out[method].append(animation.track_get_key_time(track, key))
	for method in out:
		out[method].sort()
	return out
