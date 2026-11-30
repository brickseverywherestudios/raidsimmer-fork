# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Joining an AnoMech session: a Multiplayer button on screen at all times (F9 too) opens the join
## panel, and under it a status of the role you hold, the server and the session. Relay and name
## are remembered between runs.
class_name AnoMechPanel
extends CanvasLayer

const CONFIG_PATH := "user://anomech.cfg"
const TOGGLE_KEY := KEY_F9
# Just right of FRU-Sim's role select, in the gap its arena scenes leave along the top.
const HUD_POSITION := Vector2(345, 18)
const OFFLINE_COLOR := Color(0.75, 0.75, 0.75)
const WAITING_COLOR := Color(1.0, 0.85, 0.4)
const SEATED_COLOR := Color(0.55, 1.0, 0.6)

var _panel: PanelContainer
var _relay: LineEdit
var _code: LineEdit
var _name: LineEdit
var _seat: OptionButton
var _button: Button
var _status: Label
var _toggle: Button
var _summary: Label
var _hud: VBoxContainer
var _refresh_timer := 0.0


func _ready() -> void:
	layer = 100
	_build_hud()
	_panel = PanelContainer.new()
	_panel.position = HUD_POSITION + Vector2(0, 100)
	_panel.visible = false
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.12, 0.12, 0.14, 0.92)
	panel_style.set_corner_radius_all(4)
	panel_style.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", panel_style)
	add_child(_panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(380, 0)
	_panel.add_child(box)
	var title := Label.new()
	title.text = "Join a session someone hosts in AnoMech"
	box.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	var config := ConfigFile.new()
	config.load(CONFIG_PATH)
	_code = _field(grid, "Session code", "", "The code your host gives you")
	_name = _field(grid, "Display name", config.get_value("anomech", "name", ""),
		"The name the AnoMech players see for you")
	_name.max_length = AnoMechNet.MAX_NAME_LENGTH
	# Can be changed while seated too: Enter, or clicking away, sends it.
	_name.text_submitted.connect(func(_text): _apply_name(); _name.release_focus())
	_name.focus_exited.connect(_apply_name)
	_seat = OptionButton.new()
	for key in AnoMechWire.ROLE_KEYS:
		_seat.add_item(Global.ROLE_NAMES[key])
	_seat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(grid, "Your role")
	grid.add_child(_seat)
	_relay = _field(grid, "Server", config.get_value("anomech", "relay", "wss://starchild.astral.net"),
		"Leave as it is unless your host uses another")
	_button = Button.new()
	_button.pressed.connect(_on_button)
	box.add_child(_button)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(380, 0)
	box.add_child(_status)
	AnoMechNet.status_changed.connect(func(_text): _refresh())
	AnoMechNet.lobby_changed.connect(_refresh)
	_refresh()


# The Multiplayer button and the status under it.
func _build_hud() -> void:
	var hud := VBoxContainer.new()
	_hud = hud
	hud.position = HUD_POSITION
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	_toggle = Button.new()
	_toggle.text = "Multiplayer"
	_toggle.tooltip_text = "Join a session someone hosts in AnoMech (F9)"
	_toggle.custom_minimum_size = Vector2(120, 40)
	_toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	# Never takes keyboard focus: movement and Space mustn't press it.
	_toggle.focus_mode = Control.FOCUS_NONE
	_toggle.pressed.connect(_toggle_panel)
	hud.add_child(_toggle)
	# A dark backing, so the status reads over the bright sky.
	var backing := PanelContainer.new()
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backing.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.55)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(6)
	backing.add_theme_stylebox_override("panel", style)
	hud.add_child(backing)
	_summary = Label.new()
	_summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_summary.add_theme_font_size_override("font_size", 15)
	backing.add_child(_summary)


func _field(grid: GridContainer, label: String, value: String, hint: String) -> LineEdit:
	_label(grid, label)
	var edit := LineEdit.new()
	edit.placeholder_text = hint
	edit.tooltip_text = hint
	edit.text = value
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(edit)
	return edit


func _label(grid: GridContainer, text: String) -> void:
	var label := Label.new()
	label.text = text
	grid.add_child(label)


# Clicking anywhere outside the panel hands the keyboard back to the game; otherwise a field
# you'd typed in would keep taking your movement keys.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and _panel != null:
		var focus := get_viewport().gui_get_focus_owner()
		if focus != null and _panel.is_ancestor_of(focus) \
				and not (_panel.visible and _panel.get_global_rect().has_point(event.position)):
			focus.release_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == TOGGLE_KEY:
		_toggle_panel()
		get_viewport().set_input_as_handled()


func _toggle_panel() -> void:
	_panel.visible = not _panel.visible
	_panel.position = Vector2(HUD_POSITION.x, _hud.get_global_rect().end.y + 6)
	if _panel.visible and AnoMechNet.state == AnoMechNet.State.OFFLINE:
		# Offer the role you're playing now.
		var player := get_tree().get_first_node_in_group("player")
		var index := AnoMechWire.ROLE_KEYS.find(player.get_role()) if player != null and player.has_method("get_role") else -1
		_seat.selected = index if index >= 0 else clampi(Global.selected_role_index, 0, 7)
		if _code.text == "":
			_code.grab_focus()


func _on_button() -> void:
	if AnoMechNet.state != AnoMechNet.State.OFFLINE:
		AnoMechNet.leave()
		return
	var config := ConfigFile.new()
	config.load(CONFIG_PATH)
	config.set_value("anomech", "relay", _relay.text.strip_edges())
	config.set_value("anomech", "name", AnoMechNet.clean_name(_name.text))
	config.save(CONFIG_PATH)
	AnoMechNet.join(_relay.text, _code.text, _name.text, AnoMechWire.ROLE_KEYS[_seat.selected])
	_button.release_focus()


# A new display name, remembered, and sent to the host if you're in its session.
func _apply_name() -> void:
	var name := AnoMechNet.clean_name(_name.text)
	if name == "":
		return
	var config := ConfigFile.new()
	config.load(CONFIG_PATH)
	config.set_value("anomech", "name", name)
	config.save(CONFIG_PATH)
	if AnoMechNet.state != AnoMechNet.State.OFFLINE:
		AnoMechNet.set_display_name(name)


# What the run is doing changes without a status message (a run starting or ending), so the
# summary is also redrawn a few times a second.
func _process(delta: float) -> void:
	_refresh_timer -= delta
	if _refresh_timer <= 0.0:
		_refresh_timer = 0.25
		_refresh()


func _refresh() -> void:
	if _button == null:
		return
	_button.text = "Join" if AnoMechNet.state == AnoMechNet.State.OFFLINE else "Leave"
	# What you joined with can only change by leaving first, and is shown as it is (a join from
	# the command line never went through these fields); the display name can change any time.
	var offline := AnoMechNet.state == AnoMechNet.State.OFFLINE
	for edit in [_code, _relay]:
		edit.editable = offline
	_seat.disabled = not offline
	if not offline:
		_code.text = AnoMechNet.session_code
		if not _name.has_focus():
			_name.text = AnoMechNet.display_name
		_relay.text = AnoMechNet.relay_url
		var seat := AnoMechNet.my_seat()
		var index := AnoMechWire.ROLE_KEYS.find(seat if seat != "" else AnoMechNet.wanted_seat)
		if index >= 0:
			_seat.selected = index
	_status.text = AnoMechNet.status_text
	var lines := summary_lines()
	_summary.text = "\n".join(lines["lines"])
	_summary.add_theme_color_override("font_color", lines["color"])
	_toggle.text = "Multiplayer" if AnoMechNet.state == AnoMechNet.State.OFFLINE else "Multiplayer •"
	if _panel.visible:
		_panel.position = Vector2(HUD_POSITION.x, _hud.get_global_rect().end.y + 6)


## The status under the button: role, server and session, and what's happening in it.
static func summary_lines() -> Dictionary:
	var server := server_name(AnoMechNet.relay_url)
	match AnoMechNet.state:
		AnoMechNet.State.OFFLINE:
			var why: String = AnoMechNet.status_text
			if why == "" or why == "Not connected":
				return {"lines": ["Not in a session"], "color": OFFLINE_COLOR}
			return {"lines": ["Not in a session", why], "color": WAITING_COLOR}
		AnoMechNet.State.CONNECTING, AnoMechNet.State.GREETING:
			return {"lines": ["Connecting to %s..." % server, "Session: %s" % AnoMechNet.session_code],
				"color": WAITING_COLOR}
		AnoMechNet.State.RECONNECTING:
			var held := AnoMechNet.my_seat()
			return {"lines": ["Role: %s (kept)" % Global.ROLE_NAMES.get(held, "none yet"),
				"Connection lost, reconnecting to %s..." % server,
				"Session: %s" % AnoMechNet.session_code], "color": WAITING_COLOR}
	var seat := AnoMechNet.my_seat()
	var role := "Role: %s" % Global.ROLE_NAMES[seat] if seat != "" \
		else "Role: none yet (asked for %s)" % Global.ROLE_NAMES.get(AnoMechNet.wanted_seat, "?")
	var doing := "waiting for the host"
	if AnoMechNet.running:
		doing = "in a run"
	elif AnoMechNet.entered:
		doing = "in the arena, waiting for the host"
	return {"lines": [role, "Server: %s" % server, "Session: %s, %s" % [AnoMechNet.session_code, doing]],
		"color": SEATED_COLOR if seat != "" else WAITING_COLOR}


## The relay's host name, without its scheme or path.
static func server_name(url: String) -> String:
	var name := url.strip_edges()
	for scheme in ["wss://", "ws://", "https://", "http://"]:
		name = name.trim_prefix(scheme)
	return name.get_slice("/", 0) if name != "" else "?"
