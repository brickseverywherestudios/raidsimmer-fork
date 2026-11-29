# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Screenshots of the Multiplayer button, its status and the join panel over an arena, in each
## state AnoMechNet can be in (faked: nothing connects). Run windowed, not headless:
##   godot --path . res://tools/anomech_panel_preview.tscn -- --out=<folder> [--size=1152x648]
extends Node

const ARENA := "res://scenes/p3/p3_ur_main.tscn"

var out := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--size="):
			var wh := arg.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(int(wh[0]), int(wh[1]))
	DirAccess.make_dir_recursive_absolute(out)
	add_child(load(ARENA).instantiate())
	await _settle(4.0)
	var panel: AnoMechPanel = null
	for child in AnoMechNet.get_children():
		if child is AnoMechPanel:
			panel = child
	await _shot("1-offline")
	panel._toggle_panel()
	await _shot("2-panel-open")
	panel._toggle_panel()
	AnoMechNet.relay_url = "wss://starchild.astral.net"
	AnoMechNet.session_code = "ABC234"
	AnoMechNet.wanted_seat = "r2"
	AnoMechNet.state = AnoMechNet.State.CONNECTING
	await _shot("3-connecting")
	AnoMechNet.state = AnoMechNet.State.JOINED
	AnoMechNet.my_peer_id = "me"
	await _shot("4-no-seat")
	AnoMechNet.claimed_by = {"r2": "me"}
	AnoMechNet.entered = true
	await _shot("5-seated")
	AnoMechNet.running = true
	panel._toggle_panel()
	await _shot("6-in-run-panel-open")
	AnoMechNet.state = AnoMechNet.State.OFFLINE
	AnoMechNet.claimed_by = {}
	AnoMechNet.entered = false
	AnoMechNet.running = false
	AnoMechNet.status_text = "Couldn't connect to wss://starchild.astral.net"
	panel._toggle_panel()
	await _shot("7-failed")
	get_tree().quit()


func _settle(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	await _settle(0.6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("[preview] ", name)
