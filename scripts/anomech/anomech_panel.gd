# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## F9: join an AnoMech session. Relay and name are remembered between runs.
class_name AnoMechPanel
extends CanvasLayer

const CONFIG_PATH := "user://anomech.cfg"
const TOGGLE_KEY := KEY_F9

var _panel: PanelContainer
var _relay: LineEdit
var _code: LineEdit
var _name: LineEdit
var _seat: OptionButton
var _button: Button
var _status: Label


func _ready() -> void:
	layer = 100
	_panel = PanelContainer.new()
	_panel.position = Vector2(20, 20)
	_panel.visible = false
	add_child(_panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(320, 0)
	_panel.add_child(box)
	var title := Label.new()
	title.text = "AnoMech multiplayer (F9)"
	box.add_child(title)
	var config := ConfigFile.new()
	config.load(CONFIG_PATH)
	_relay = _field(box, "Relay", config.get_value("anomech", "relay", "wss://starchild.astral.net"))
	_code = _field(box, "Session code", "")
	_name = _field(box, "Name", config.get_value("anomech", "name", "ffxiv-raidsimmer player"))
	_seat = OptionButton.new()
	for key in AnoMechWire.ROLE_KEYS:
		_seat.add_item(Global.ROLE_NAMES[key])
	_seat.selected = clampi(Global.selected_role_index, 0, 7)
	box.add_child(_seat)
	_button = Button.new()
	_button.pressed.connect(_on_button)
	box.add_child(_button)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)
	AnoMechNet.status_changed.connect(func(_text): _refresh())
	_refresh()


func _field(box: VBoxContainer, label: String, value: String) -> LineEdit:
	var edit := LineEdit.new()
	edit.placeholder_text = label
	edit.text = value
	box.add_child(edit)
	return edit


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == TOGGLE_KEY:
		_panel.visible = not _panel.visible
		get_viewport().set_input_as_handled()


func _on_button() -> void:
	if AnoMechNet.state != AnoMechNet.State.OFFLINE:
		AnoMechNet.leave()
		return
	var config := ConfigFile.new()
	config.load(CONFIG_PATH)
	config.set_value("anomech", "relay", _relay.text.strip_edges())
	config.set_value("anomech", "name", _name.text.strip_edges())
	config.save(CONFIG_PATH)
	AnoMechNet.join(_relay.text, _code.text, _name.text, AnoMechWire.ROLE_KEYS[_seat.selected])


func _refresh() -> void:
	_button.text = "Join" if AnoMechNet.state == AnoMechNet.State.OFFLINE else "Leave"
	_status.text = AnoMechNet.status_text
