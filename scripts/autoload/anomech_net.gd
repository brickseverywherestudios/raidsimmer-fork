# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Joins an AnoMech multiplayer session as a peer in one seat: the AnoMech host stays in charge
## of the fight, and this client sends its player's pose and shows the other seats where the host
## has them. Mirrors the peer side of AnoMech/Multiplayer (MultiplayerManager, SessionStream).
extends Node

signal status_changed(text: String)
signal lobby_changed()
signal run_entered()
signal run_started(clock: Dictionary)
signal run_ended(returned_to_inn: bool, reason: String)
signal seat_killed(role_key: String, cause: String)
signal message_received(type: String, message: Dictionary)
# A cast or effect the host's packets show: kind "cast" or "effect", where its caster stood and
# faced (FRU-Sim space), its targets as seats, and the packet itself.
signal host_action(kind: String, action_id: int, position: Vector3, facing: Vector3, targets: Array, packet: Dictionary)
# The host moved this client's own character: kind "carry" or "teleport", to `position` (FRU-Sim space).
signal forced_move(kind: String, position: Vector3)
# The host pushed this client's own character: a knockback away from `from` (FRU-Sim space), or a
# push along `direction` when `from` is null; `distance` FRU-Sim units over `seconds`.
signal pushed(from: Variant, direction: Vector3, distance: float, seconds: float)

# RECONNECTING: the connection dropped after joining, and it's being made again. The seat, the
# stream and the arena are kept meanwhile, as AnoMech's own peers keep theirs.
enum State { OFFLINE, CONNECTING, GREETING, JOINED, RECONNECTING }

const CLIENT_VERSION := "ffxiv-raidsimmer-0.1"
const DEFAULT_NAME := "ffxiv-raidsimmer player"
const MAX_NAME_LENGTH := 32
# A peer can't vouch for AnoMech's build checksum; "unknown" is what the host lets through.
const CHECKSUM := "unknown"
const POSE_INTERVAL := 1.0 / 30.0
const POSE_REFRESH := 1.0
const GAP_RETRY_MS := 1000
const MAX_LOGGED := 5000
const SECRET_SECTION := "anomech"
# After a dropped connection, the waits before each try to make it again (the last repeats), as
# AnoMech's own reconnect loop, a little quicker to start; given up after RECONNECT_GIVE_UP_MS.
const RECONNECT_BACKOFF_MS := [1000, 2000, 4000, 8000, 15000]
const RECONNECT_GIVE_UP_MS := 3 * 60 * 1000
# The host pings every 2s; a connection the relay has sent nothing on for this long is dead,
# even if the socket hasn't noticed (a half-open TCP connection after a network change).
const SILENT_TIMEOUT_MS := 10000
# The Knockback sheet's rows FRU's mechanics use (KnockbackId in AnoMech's FruConstants), as
# [distance in yalms, speed in yalms/s]. AnoMech's knockback message names a row and a point to
# be pushed away from (for a row that pushes along the caster's facing, a point behind you).
const KNOCKBACK_ROWS := {
	108: [20.0, 40.0],  # Hallowed Wings
	139: [30.0, 60.0],  # Dark Aero
	156: [12.0, 20.0],  # Heavenly Strike
	173: [40.0, 80.0],  # Spirit Taker
	201: [21.0, 40.0],  # Darkest Dance
}

var state := State.OFFLINE
var relay_url := ""
var session_code := ""
var display_name := DEFAULT_NAME
var wanted_seat := ""
var my_peer_id := ""
var host_id := ""
var capabilities: Array = []
var status_text := "Not connected"

# The lobby as the host last sent it.
var claimed_by := {}      # role key -> peer id
var names := {}           # peer id -> display name
var scenario_index := -1
var selected_ai := -1
var scenario_settings_json := ""   # the host's settings for its scenario (ScenarioSettingsJson)
var _host_setup := ""              # the lobby choices FRU-Sim's arena was last set up for
var _own_settings := {}            # your settings as they were before the host's (AnoMechHostSetup)
var started := false

var entered := false
var running := false
var run_clock := {}

# Where the host has each seat: role key -> {position, velocity, facing, jumping, at}, all in
# FRU-Sim space. Players' seats come from roles snapshots, bots' from the host's move packets.
var seat_poses := {}

# Returns {position: Vector3, facing: Vector3, velocity: Vector3, jumping: bool} for this client's
# player in FRU-Sim space, or {} when there's nobody to send.
var pose_provider: Callable

var _socket: AnoMechSocket
var _greeted := false
# Sockets closing, kept until their threads end.
var _closing_sockets: Array = []
var reconnect_attempt := 0
var _reconnect_due_ms := -1
var _reconnect_since_ms := -1
var _epoch := 0
var _sent := 0
var _log: Array = []      # [seq, message] this client numbered, until the host has them
var _host_started := false
var _host_received := 0
var _gap_from := -1
var _gap_asked_ms := -GAP_RETRY_MS
var _pose_timer := 0.0
var _last_pose := {}
var _last_pose_ms := 0
var _last_pose_moving := false
var _logged_types := {}
var debug_log := false


func _ready() -> void:
	var args := _user_args()
	debug_log = args.has("anomech-debug")
	if DisplayServer.get_name() != "headless":
		add_child(AnoMechPanel.new())
	if args.has("anomech-code"):
		join(args.get("anomech-relay", "wss://starchild.astral.net"), args["anomech-code"],
			args.get("anomech-name", display_name), args.get("anomech-seat", ""))


func _user_args() -> Dictionary:
	var out := {}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--"):
			var pair: PackedStringArray = arg.substr(2).split("=", true, 1)
			out[pair[0]] = pair[1] if pair.size() > 1 else ""
	return out


## seat: a FRU-Sim role key (t1..r2); empty takes the seat FRU-Sim's role select has chosen.
func join(url: String, code: String, name: String, seat: String = "") -> void:
	leave()
	relay_url = url.strip_edges()
	session_code = code.strip_edges().to_upper()
	display_name = clean_name(name) if clean_name(name) != "" else display_name
	wanted_seat = seat if seat in AnoMechWire.ROLE_KEYS else _selected_seat()
	_epoch = (randi() << 20) ^ randi()
	_epoch = absi(_epoch) % (1 << 50) + 1
	_sent = 0
	_log.clear()
	_host_started = false
	_host_received = 0
	reconnect_attempt = 0
	_reconnect_due_ms = -1
	_reconnect_since_ms = -1
	state = State.CONNECTING
	_set_status("Connecting to %s..." % relay_url)
	_open_socket()


# The same identity every time (the relay derives it from the install's secret), so a reconnect
# comes back as the same peer, and the host gives it back its seat.
func _open_socket() -> void:
	var secret := AnoMechWire.relay_credential(_install_secret(), relay_url)
	_socket = AnoMechSocket.new()
	_greeted = false
	_socket.set_stream(my_peer_id, _epoch, _sent, _host_started, _host_received)
	_socket.start("%s/session/%s" % [AnoMechWire.socket_base(relay_url), session_code], PackedStringArray([
		"X-AnoMech-Peer-Secret: " + secret,
		"X-AnoMech-Protocol: %d" % AnoMechWire.PROTOCOL_VERSION,
	]))


func _close_socket() -> void:
	if _socket == null:
		return
	_socket.close()
	_closing_sockets.append(_socket)
	_socket = null


func leave() -> void:
	if _socket != null:
		if state == State.JOINED and my_peer_id != "":
			_send({"t": "sessionEnded", "PeerId": my_peer_id})
		_close_socket()
	state = State.OFFLINE
	reconnect_attempt = 0
	_reconnect_due_ms = -1
	_reconnect_since_ms = -1
	claimed_by.clear()
	names.clear()
	seat_poses.clear()
	entered = false
	running = false
	started = false
	_set_status("Not connected")
	_forget_host_setup()


## Your name as the AnoMech players see it (the host's party list, its lobby). Can change while
## seated: a hello again tells the host, which shows it to everyone. AnoMech's own hello handling
## takes the same stream back as a resume, so nothing else changes.
func set_display_name(name: String) -> void:
	var cleaned := clean_name(name)
	if cleaned == "" or cleaned == display_name:
		return
	display_name = cleaned
	if state == State.JOINED and my_peer_id != "":
		_send_hello()
		_set_status("Display name is now %s" % display_name)


## A name as the host keeps it: no control characters, at most MAX_NAME_LENGTH long.
static func clean_name(name: String) -> String:
	var out := ""
	for c in name.strip_edges():
		if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127:
			out += c
	return out.strip_edges().substr(0, MAX_NAME_LENGTH)


func is_joined() -> bool:
	return state == State.JOINED


## Joined, or making a dropped connection again: the seat is still this client's.
func in_session() -> bool:
	return state == State.JOINED or state == State.RECONNECTING


func my_seat() -> String:
	for key in claimed_by:
		if claimed_by[key] == my_peer_id:
			return key
	return ""


func claim(seat: String) -> void:
	wanted_seat = seat
	if state == State.JOINED and seat in AnoMechWire.ROLE_KEYS:
		_send({"t": "claim", "PeerId": my_peer_id, "Role": AnoMechWire.party_role(seat)})


## The seats other players hold here: their poses replace FRU-Sim's bots.
func remote_player_seats() -> Array:
	var out := []
	for key in claimed_by:
		if claimed_by[key] != my_peer_id:
			out.append(key)
	return out


func _selected_seat() -> String:
	var index: int = Global.selected_role_index
	return AnoMechWire.ROLE_KEYS[index] if index >= 0 and index < 8 else "m1"


func _install_secret() -> String:
	var config := ConfigFile.new()
	var path := "user://anomech.cfg"
	config.load(path)
	var secret: String = config.get_value(SECRET_SECTION, "install_secret", "")
	if secret.length() != 64:
		secret = AnoMechWire.new_secret()
		config.set_value(SECRET_SECTION, "install_secret", secret)
		config.save(path)
	return secret


func _set_status(text: String) -> void:
	status_text = text
	print("[AnoMech] ", text)
	status_changed.emit(text)


func _now_ms() -> int:
	return Time.get_ticks_msec()


# ---- Socket -------------------------------------------------------------------

func _process(delta: float) -> void:
	_reap_sockets()
	if state == State.RECONNECTING and _socket == null and _reconnect_due_ms >= 0 and _now_ms() >= _reconnect_due_ms:
		_reconnect_due_ms = -1
		_set_status("Reconnecting to %s (attempt %d)..." % [relay_url, reconnect_attempt + 1])
		_open_socket()
	if _socket != null:
		_drain_socket()
	if _socket != null and _greeted and _now_ms() - _socket.last_heard_ms() > SILENT_TIMEOUT_MS:
		_set_status("No word from %s for %ds" % [relay_url, SILENT_TIMEOUT_MS / 1000])
		_close_socket()
		_on_socket_closed(-1, "nothing heard for %ds" % (SILENT_TIMEOUT_MS / 1000), true)
	if in_session():
		_attach_party_sync()
		_preload_run_scenes()
		_open_lobby_scene()
	if state == State.JOINED:
		_tick_pose(delta)
	if _socket != null:
		_socket.set_stream(my_peer_id, _epoch, _sent, _host_started, _host_received)


func _drain_socket() -> void:
	var items := _socket.take()
	for i in items.size():
		var item: Dictionary = items[i]
		match item["kind"]:
			"open":
				if state == State.CONNECTING:
					state = State.GREETING
					_set_status("Connected, waiting for the relay's greeting...")
			"greeting":
				_greeted = true
				_on_greeting(item["text"])
			"frame":
				# Poses only say where everyone is now: of several that queued up, the last will do.
				if _is_roles(item) and i + 1 < items.size() and _is_roles(items[i + 1]):
					continue
				_on_frame(item)
			"closed":
				_close_socket()
				_on_socket_closed(int(item["code"]), String(item["reason"]), bool(item["opened"]))
		if _socket == null:
			return


static func _is_roles(item: Dictionary) -> bool:
	return item.get("kind") == "frame" and item["message"] is Dictionary and item["message"].get("t") == "rolesSnapshot"


func _reap_sockets() -> void:
	for socket in _closing_sockets.duplicate():
		if socket.finished():
			socket.wait()
			_closing_sockets.erase(socket)


# Quitting: the host hears this client has gone, and the socket's thread is waited for. Not
# leave(), which would open the main menu on the way out.
func _exit_tree() -> void:
	if _socket != null and state == State.JOINED and my_peer_id != "":
		_send({"t": "sessionEnded", "PeerId": my_peer_id})
	_close_socket()
	for socket in _closing_sockets:
		socket.wait()
	_closing_sockets.clear()


# Once joined, a dropped connection is made again, keeping the seat, the stream and the arena;
# before that (a wrong code, a relay that's down), it's reported and left.
func _on_socket_closed(code: int, reason: String, opened: bool) -> void:
	var why := (": " + reason) if reason != "" else ""
	if state == State.JOINED or state == State.RECONNECTING:
		if state == State.JOINED:
			_reconnect_since_ms = _now_ms()
			reconnect_attempt = 0
			print("[AnoMech] connection lost (code %d%s)" % [code, why])
		else:
			reconnect_attempt += 1
		if _now_ms() - _reconnect_since_ms > RECONNECT_GIVE_UP_MS:
			_give_up("Disconnected, and couldn't reconnect" + why)
			return
		state = State.RECONNECTING
		var wait: int = RECONNECT_BACKOFF_MS[mini(reconnect_attempt, RECONNECT_BACKOFF_MS.size() - 1)]
		_reconnect_due_ms = _now_ms() + wait
		_set_status("Connection lost%s; reconnecting in %ds..." % [why, ceili(wait / 1000.0)])
		return
	var was := state
	_give_up("Disconnected" + why if was != State.CONNECTING and opened
		else "Couldn't connect to %s%s" % [relay_url, why])


func _give_up(text: String) -> void:
	_close_socket()
	state = State.OFFLINE
	entered = false
	running = false
	reconnect_attempt = 0
	_reconnect_due_ms = -1
	_reconnect_since_ms = -1
	_set_status(text)
	_forget_host_setup()


var _synced_scene: Node


# Each arena scene FRU-Sim loads gets its own: the party is rebuilt with the scene.
func _attach_party_sync() -> void:
	var scene := get_tree().current_scene
	if scene == null or (is_instance_valid(_synced_scene) and scene == _synced_scene) \
			or get_tree().get_first_node_in_group("characters_layer") == null:
		return
	_synced_scene = scene
	# Loaded here, not named: it needs FRU-Sim's character classes, which only arena scenes bring.
	var sync: Node = load("res://scripts/anomech/anomech_party_sync.gd").new()
	sync.name = "AnoMechPartySync"
	scene.add_child(sync)


# The relay writes its own JSON camelCase; the plugin's messages are PascalCase.
func _on_greeting(json: String) -> void:
	var parsed = JSON.parse_string(json)
	var greeting := {}
	if parsed is Dictionary:
		for key in parsed:
			greeting[String(key).to_lower()] = parsed[key]
	if int(greeting.get("relayversion", 0)) != AnoMechWire.PROTOCOL_VERSION or greeting.get("peerid") == null:
		_set_status("This relay doesn't speak AnoMech protocol %d: %s" % [AnoMechWire.PROTOCOL_VERSION, json.substr(0, 200)])
		leave()
		return
	capabilities = greeting.get("capabilities", [])
	my_peer_id = String(greeting["peerid"]).to_lower()
	var rejoined := state == State.RECONNECTING
	state = State.JOINED
	reconnect_attempt = 0
	_reconnect_since_ms = -1
	_set_status(("Reconnected to session %s, saying hello..." if rejoined else "Joined session %s, saying hello...") % session_code)
	# The hello carries this client's stream as it stands, so the host resends what it missed
	# and asks for what it did.
	_send_hello()
	if rejoined:
		lobby_changed.emit()


func _send_hello() -> void:
	_send({
		"t": "hello", "PeerId": my_peer_id, "DisplayName": display_name, "Version": CLIENT_VERSION,
		"Checksum": CHECKSUM, "ClassJob": 0, "StreamEpoch": _epoch, "StreamSent": _sent,
		"StreamReceived": _host_received if _host_started else -1, "DebugBot": false,
	})


# A frame AnoMechSocket has opened and parsed: {envelope, message, at, ponged}.
func _on_frame(item: Dictionary) -> void:
	var envelope: Dictionary = item["envelope"]
	var message = item["message"]
	if not (message is Dictionary):
		return
	_frame_at_ms = int(item["at"])
	_frame_ponged = bool(item["ponged"])
	var type: String = message.get("t", "")
	if type == "relayNotice":
		_set_status("Relay: %s" % message.get("Text", message.get("Message", envelope["json"])))
		return
	if not envelope["from_host"]:
		return
	if debug_log and not _logged_types.has(type):
		_logged_types[type] = true
		print("[AnoMech] first %s: %s" % [type, envelope["json"].substr(0, 600)])
	host_id = envelope["sender"]
	var seq := int(message.get("Seq", 0))
	if seq != 0 and not _take(seq):
		return
	_dispatch(type, message)
	message_received.emit(type, message)


# When the frame being handled arrived, by Time.get_ticks_msec(), and whether AnoMechSocket has
# already answered it (a ping). Clocks and poses are stamped with its arrival, not with when the
# main thread got to it, so a stalled frame doesn't put the host's clock or a seat behind.
var _frame_at_ms := 0
var _frame_ponged := false


# A numbered host message is taken only as the next one; a later one asks for the gap.
func _take(seq: int) -> bool:
	if not _host_started or seq <= _host_received:
		return false
	if seq == _host_received + 1:
		_host_received = seq
		return true
	_ask_gap()
	return false


func _ask_gap() -> void:
	var from := _host_received + 1
	if from == _gap_from and _now_ms() - _gap_asked_ms < GAP_RETRY_MS:
		return
	_gap_from = from
	_gap_asked_ms = _now_ms()
	_transmit({"t": "streamGap", "PeerId": my_peer_id, "From": from})


# Numbered and kept until the host has it, as SessionStream.Number does.
func _send(message: Dictionary) -> void:
	if message["t"] not in ["hello", "pose", "pong", "streamGap", "streamLost"]:
		_sent += 1
		message["Seq"] = _sent
		message["Epoch"] = _epoch
		_log.append([_sent, message])
		if _log.size() > MAX_LOGGED:
			_log.pop_front()
	_transmit(message)


func _transmit(message: Dictionary) -> void:
	if _socket != null and _socket.is_open():
		_socket.send_text(AnoMechWire.encode(message))


func _acknowledge(through: int) -> void:
	while not _log.is_empty() and _log[0][0] <= through:
		_log.pop_front()


func _resend(from: int) -> void:
	if from > _sent:
		return
	if _log.is_empty() or _log[0][0] > from:
		var next: int = _log[0][0] if not _log.is_empty() else _sent + 1
		_transmit({"t": "streamLost", "PeerId": my_peer_id, "Next": next, "Epoch": _epoch})
		return
	for entry in _log:
		if entry[0] >= from:
			_transmit(entry[1])


# ---- Messages -----------------------------------------------------------------

func _dispatch(type: String, m: Dictionary) -> void:
	match type:
		"streamState":
			if String(m.get("PeerId", "")).to_lower() != my_peer_id or int(m.get("StreamEpoch", 0)) != _epoch:
				return
			if not _host_started:
				_host_started = true
				_host_received = int(m.get("Sent", 0))
			var received := int(m.get("Received", 0))
			_acknowledge(received)
			if received < _sent:
				_resend(received + 1)
		"streamGap":
			if String(m.get("PeerId", "")).to_lower() == my_peer_id:
				_resend(int(m.get("From", 0)))
		"streamLost":
			if String(m.get("PeerId", "")).to_lower() == my_peer_id:
				_host_started = true
				_host_received = maxi(_host_received, int(m.get("Next", 0)) - 1)
		"ping":
			if not _frame_ponged:
				_transmit({"t": "pong", "PeerId": my_peer_id, "SentAtMs": int(m.get("SentAtMs", 0)),
					"StreamEpoch": _epoch, "StreamSent": _sent, "StreamReceived": _host_received if _host_started else -1})
			for cursor in m.get("StreamReceived", []):
				if cursor is Dictionary and String(cursor.get("PeerId", "")).to_lower() == my_peer_id \
						and int(cursor.get("Epoch", 0)) == _epoch:
					_acknowledge(int(cursor.get("Received", 0)))
			if _host_started and int(m.get("StreamSent", 0)) > _host_received:
				_ask_gap()
			if running and m.get("Clock") is Dictionary:
				run_clock = m["Clock"]
				_run_clock_ms = _frame_at_ms
		"lobby":
			_on_lobby(m)
		"startCheck":
			var seated := my_seat() != ""
			_send({"t": "startCheckResponse", "PeerId": my_peer_id, "Ready": seated,
				"Reason": null if seated else "FRU-Sim isn't seated"})
		"enter":
			if my_seat() == "":
				return
			entered = true
			seat_poses.clear()
			_send({"t": "entered", "PeerId": my_peer_id})
			run_entered.emit()
		"start":
			running = true
			run_clock = m.get("Clock", {}) if m.get("Clock") is Dictionary else {}
			_run_clock_ms = _frame_at_ms
			_pending_run = {}
			run_started.emit(run_clock)
		"end":
			running = false
			var returned: bool = m.get("ReturnedToInn", false)
			if returned:
				entered = false
				seat_poses.clear()
			run_ended.emit(returned, String(m.get("Reason", "")) if m.get("Reason") != null else "")
			_on_run_ended()
		"rolesSnapshot":
			_on_roles(m.get("Roles", []))
		"packets":
			_on_packets(m.get("Packets", []))
		"carry", "teleport":
			if running and AnoMechWire.role_key(AnoMechWire.parse_role(m.get("Role", -1))) == my_seat():
				forced_move.emit(type, AnoMechWire.local_to_sim(Vector3(float(m.get("X", 0)), 0, float(m.get("Z", 0)))))
		"knockback", "push":
			if running and AnoMechWire.role_key(AnoMechWire.parse_role(m.get("Role", -1))) == my_seat():
				_on_pushed(type, m)
		"killed":
			var killed := AnoMechWire.role_key(AnoMechWire.parse_role(m.get("Role", -1)))
			var cause := String(m.get("Cause", ""))
			seat_killed.emit(killed, cause)
			_list_kill(killed, cause)
		"kick":
			if String(m.get("PeerId", "")).to_lower() == my_peer_id:
				leave()
				_set_status("Removed from the session by the host.")
		_:
			if RUNS.has(type):
				_on_run_rolls(type, m)


func _on_pushed(type: String, m: Dictionary) -> void:
	if type == "knockback":
		var row: Array = KNOCKBACK_ROWS.get(int(m.get("Row", 0)), [])
		if row.is_empty():
			if debug_log:
				print("[AnoMech] knockback row %s isn't known; not moved" % m.get("Row"))
			return
		var from := AnoMechWire.local_to_sim(Vector3(float(m.get("SourceX", 0)), 0, float(m.get("SourceZ", 0))))
		pushed.emit(from, Vector3.ZERO, row[0] * AnoMechWire.SCALE, row[0] / row[1])
		return
	# A push takes DurationSeconds when it has one, else Distance / Speed.
	var distance := clampf(float(m.get("Distance", 0)), 0.0, 200.0)
	var seconds := float(m.get("DurationSeconds", 0))
	if seconds <= 0.0:
		var speed := float(m.get("Speed", 0))
		if speed <= 0.0:
			return
		seconds = distance / speed
	pushed.emit(null, AnoMechWire.facing_to_sim(float(m.get("Heading", 0))), distance * AnoMechWire.SCALE, seconds)


func _on_lobby(m: Dictionary) -> void:
	host_id = String(m.get("HostId", host_id)).to_lower()
	claimed_by.clear()
	var claims: Dictionary = m.get("ClaimedBy", {})
	for role in claims:
		var key := AnoMechWire.role_key(AnoMechWire.parse_role(role))
		if key != "":
			claimed_by[key] = String(claims[role]).to_lower()
	names = {}
	var named: Dictionary = m.get("Names", {})
	for id in named:
		names[String(id).to_lower()] = named[id]
	scenario_index = int(m.get("ScenarioIndex", -1))
	selected_ai = int(m.get("SelectedAi", -1))
	scenario_settings_json = String(m.get("ScenarioSettingsJson")) if m.get("ScenarioSettingsJson") != null else ""
	started = m.get("Started", false)
	var seat := my_seat()
	if seat == "" and wanted_seat != "" and not claimed_by.has(wanted_seat):
		claim(wanted_seat)
	_set_status("In session %s as %s%s" % [session_code, display_name,
		(", seat " + Global.ROLE_NAMES.get(seat, seat)) if seat != "" else ", waiting for a seat"])
	lobby_changed.emit()
	_follow_host_setup()


func _on_roles(roles: Array) -> void:
	var now := _frame_at_ms
	for r in roles:
		if not (r is Dictionary):
			continue
		var key := AnoMechWire.role_key(AnoMechWire.parse_role(r.get("Role", -1)))
		if key == "" or key == my_seat():
			continue
		seat_poses[key] = {
			"position": AnoMechWire.local_to_sim(Vector3(r.get("X", 0), r.get("Y", 0), r.get("Z", 0))),
			"velocity": AnoMechWire.velocity_to_sim(Vector3(r.get("VX", 0), 0, r.get("VZ", 0))),
			"facing": AnoMechWire.facing_to_sim(float(r.get("Rotation", 0))),
			"jumping": r.get("Jumping", false), "at": now, "player": true,
		}


# Moves closer together than this came in together.
const MIN_MOVE_GAP := 0.02


# The host's bots go out as movement packets for their seat's actor.
func _on_packets(packets: Array) -> void:
	var now := _frame_at_ms
	for p in packets:
		if p is Dictionary and p.get("k", "") in ["cast", "effect"]:
			_on_action(p)
		if not (p is Dictionary) or p.get("k", "") not in ["move", "setPos"]:
			continue
		var actor := int(p.get("Actor", 0))
		var key := AnoMechWire.role_key(actor - AnoMechWire.FIRST_SEAT_ACTOR)
		if key == "" or key == my_seat() or claimed_by.has(key):
			continue
		var previous: Dictionary = seat_poses.get(key, {})
		var position := AnoMechWire.to_sim(Vector3(p.get("X", 0), p.get("Y", 0), p.get("Z", 0)))
		# Its velocity from the last two moves; moves that arrived together (a burst after a stall)
		# say nothing about how fast it goes, so they keep the one it had.
		var velocity := Vector3.ZERO
		if p.get("k") == "move" and not previous.is_empty():
			var seconds := (now - int(previous["at"])) / 1000.0
			if seconds >= MIN_MOVE_GAP:
				velocity = ((position - previous["position"]) / seconds).limit_length(AnoMechWire.SCALE * 20.0)
			elif position.is_equal_approx(previous["position"]):
				velocity = Vector3.ZERO
			else:
				velocity = previous["velocity"]
		seat_poses[key] = {
			"position": position, "velocity": velocity,
			"facing": AnoMechWire.facing_to_sim(float(p.get("Rotation", 0))),
			"jumping": false, "at": now, "player": false,
		}


func _on_action(p: Dictionary) -> void:
	var targets := []
	if p.get("k") == "cast":
		targets.append(AnoMechWire.actor_key(int(p.get("Target", 0)), my_seat()))
	elif p.get("Targets") is Array:
		for t in p["Targets"]:
			if t is Dictionary:
				targets.append(AnoMechWire.actor_key(int(t.get("Target", 0)), my_seat()))
	host_action.emit(p["k"], int(p.get("ActionId", 0)),
		AnoMechWire.to_sim(Vector3(float(p.get("X", 0)), 0, float(p.get("Z", 0)))),
		AnoMechWire.facing_to_sim(float(p.get("Rotation", 0))), targets, p)


# ---- This client's pose ----------------------------------------------------------

func _tick_pose(delta: float) -> void:
	if my_seat() == "" or not pose_provider.is_valid():
		return
	# Kept as a remainder, not reset, so it really is 30 a second at any frame rate (reset, 60fps
	# sent every third frame: 20 a second).
	_pose_timer = minf(_pose_timer + delta, POSE_INTERVAL * 2.0)
	var pose: Dictionary = pose_provider.call()
	if pose.is_empty():
		return
	# Starting or stopping goes out at once: it's what the others notice late.
	var moving: bool = pose.get("velocity", Vector3.ZERO).length() > 0.01
	if _pose_timer < POSE_INTERVAL and moving == _last_pose_moving:
		return
	_pose_timer = maxf(_pose_timer - POSE_INTERVAL, 0.0)
	_last_pose_moving = moving
	var local := AnoMechWire.sim_to_local(pose["position"])
	var velocity := AnoMechWire.velocity_to_world(pose.get("velocity", Vector3.ZERO))
	var message := {
		"t": "pose", "PeerId": my_peer_id, "X": local.x, "Y": maxf(local.y, 0.0), "Z": local.z,
		"Rotation": AnoMechWire.facing_to_world(pose["facing"]), "VX": velocity.x, "VZ": velocity.z,
		"Jumping": pose.get("jumping", false),
	}
	var same := _last_pose.size() > 0 and is_equal_approx(_last_pose["X"], message["X"]) \
		and is_equal_approx(_last_pose["Z"], message["Z"]) and is_equal_approx(_last_pose["Rotation"], message["Rotation"])
	if same and _now_ms() - _last_pose_ms < int(POSE_REFRESH * 1000):
		return
	_last_pose = message
	_last_pose_ms = _now_ms()
	_transmit(message)


# ---- The host's runs -------------------------------------------------------------

# A host run FRU-Sim can play, by the rolls message that follows its start.
const RUNS := {
	AnoMechFulgentBlade.MESSAGE: {"scene": AnoMechFulgentBlade.SCENE, "p5_sequence": AnoMechFulgentBlade.P5_SEQUENCE},
	AnoMechLightRampant.MESSAGE: {"scene": AnoMechLightRampant.SCENE},
	AnoMechRelativity.MESSAGE: {"scene": AnoMechRelativity.SCENE},
	AnoMechApocalypse.MESSAGE: {"scene": AnoMechApocalypse.SCENE},
	AnoMechDarklit.MESSAGE: {"scene": AnoMechDarklit.SCENE},
	AnoMechCrystallize.MESSAGE: {"scene": AnoMechCrystallize.SCENE},
	AnoMechParadise.MESSAGE: {"scene": AnoMechParadise.SCENE, "p5_sequence": AnoMechParadise.P5_SEQUENCE},
}
# How long a finished run stays on screen before the arena goes back to waiting.
const RUN_END_LINGER := 2.0

# Off in headless tests, which have no arena scenes to load.
var load_run_scenes := true
var _run_clock_ms := 0
var _pending_run := {}
var _run_scene := ""


func holds_seat() -> bool:
	return in_session() and my_seat() != ""


## The host's run clock now, or NAN outside a run. Its Clock already includes the host's frame.
func host_clock() -> float:
	if not running or not run_clock.has("EventClock"):
		return NAN
	return float(run_clock["EventClock"]) + float(run_clock.get("FrameSeconds", 0.0)) \
		+ (_now_ms() - _run_clock_ms) / 1000.0


## The host's current run if it is `type` and nobody has taken it yet: {type, message}.
func take_run(type: String) -> Dictionary:
	if _pending_run.get("type", "") != type or _pending_run.get("taken", false):
		return {}
	_pending_run["taken"] = true
	return _pending_run


## The host's current run if it is `type`, taken or not: its rolls message, or {}. For the later
## parts of a run that FRU-Sim plays as several sequences.
func active_run(type: String) -> Dictionary:
	if not running or _pending_run.get("type", "") != type:
		return {}
	return _pending_run["message"]


## Plays `animation` so that its 0 falls at host clock `offset`; started late, it skips ahead.
func play_on_host_clock(player: AnimationPlayer, animation: String, offset: float) -> void:
	var at := host_clock() - offset
	if not is_nan(at) and at < 0.0:
		await get_tree().create_timer(-at).timeout
		at = host_clock() - offset
	if is_nan(at) or at <= 0.0:
		player.play(animation)
		return
	if at > 0.25:
		push_warning("[AnoMech] Started %.2fs behind the host." % at)
	# Starting partway makes none of the calls before that point: they're made now, late, instead.
	# (A seek would make the last of them a second time.)
	_call_skipped(player, player.get_animation(animation), at)
	player.play_section(animation, at)


func _call_skipped(player: AnimationPlayer, animation: Animation, before: float) -> void:
	var root := player.get_node(player.root_node)
	var calls := []
	for track in animation.get_track_count():
		if animation.track_get_type(track) != Animation.TYPE_METHOD:
			continue
		var target := root.get_node_or_null(animation.track_get_path(track))
		for key in animation.track_get_key_count(track):
			if animation.track_get_key_time(track, key) < before and target != null:
				calls.append([animation.track_get_key_time(track, key), target, animation.track_get_key_value(track, key)])
	calls.sort_custom(func(a, b): return a[0] < b[0])
	for call in calls:
		call[1].callv(call[2]["method"], call[2].get("args", []))


func _on_run_rolls(type: String, m: Dictionary) -> void:
	if not running or my_seat() == "":
		return
	var run: Dictionary = RUNS[type]
	if debug_log:
		print("[AnoMech] %s arrived at host time %.2f" % [type, host_clock()])
	_pending_run = {"type": type, "message": m}
	_run_scene = run["scene"]
	_set_status("Host started %s" % type.trim_prefix("fru").trim_suffix("AiReplayState"))
	# The dropdowns along the top show the host's run: its mechanic, strat, your role and debuff.
	AnoMechHostSetup.apply(scenario_index, selected_ai, scenario_settings_json, my_seat(), _own_settings)
	if run.has("p5_sequence"):
		AnoMechHostSetup.apply_p5_sequence(run["p5_sequence"], _own_settings)
	AnoMechHostSetup.apply_run(type, m, my_seat(), _own_settings)
	if load_run_scenes:
		_open_scene(_run_scene)


func _open_scene(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var scene = _run_scenes.get(path)
	if debug_log:
		print("[AnoMech] opening %s, %s" % [path, "preloaded" if scene is PackedScene else "still loading" if scene is bool else "not preloaded"])
	if scene is bool:
		scene = ResourceLoader.load_threaded_get(path)
		_run_scenes[path] = scene
	if scene is PackedScene:
		get_tree().change_scene_to_packed(scene)
	else:
		get_tree().change_scene_to_file(path)


# Seated and between runs: FRU-Sim's arena is set up as the host's lobby has it (its mechanic,
# strat, your role and debuff) and waits for the host, instead of running on its own. Done again
# only when what the host has chosen, or your seat, changes.
func _follow_host_setup() -> void:
	if not holds_seat() or running:
		return
	var setup := "%d|%d|%s|%s" % [scenario_index, selected_ai, my_seat(), scenario_settings_json]
	if setup == _host_setup:
		return
	_host_setup = setup
	var path := AnoMechHostSetup.apply(scenario_index, selected_ai, scenario_settings_json, my_seat(), _own_settings)
	var current := get_tree().current_scene
	if not load_run_scenes or current == null or get_tree().get_first_node_in_group("characters_layer") == null:
		return
	if debug_log:
		print("[AnoMech] following the host's lobby: scenario %d, AI %d" % [scenario_index, selected_ai])
	# A scenario FRU-Sim doesn't have: this arena again, waiting. Opened once loaded, rather than
	# holding the window still while a cold load finishes.
	_lobby_scene = path if path != "" else current.scene_file_path
	_open_lobby_scene()


var _lobby_scene := ""


# Called each frame while joined: opens the lobby's arena once it's loaded, unless a run has begun.
func _open_lobby_scene() -> void:
	if _lobby_scene == "":
		return
	if running or not holds_seat():
		_lobby_scene = ""
		return
	# The arena already open needs no load: set it up again at once, so its own run stops now.
	var current := get_tree().current_scene
	if current != null and current.scene_file_path == _lobby_scene:
		_lobby_scene = ""
		get_tree().reload_current_scene()
		return
	if not _run_scenes.has(_lobby_scene):
		_preload_run_scenes()
	var scene = _run_scenes.get(_lobby_scene)
	if scene is bool:
		if ResourceLoader.load_threaded_get_status(_lobby_scene) != ResourceLoader.THREAD_LOAD_LOADED:
			return
	var path := _lobby_scene
	_lobby_scene = ""
	_open_scene(path)


# Your own settings back, and your own arena, once out of the session.
func _forget_host_setup() -> void:
	_host_setup = ""
	_lobby_scene = ""
	if _own_settings.is_empty():
		return
	AnoMechHostSetup.restore(_own_settings)
	if load_run_scenes and get_tree() != null and get_tree().get_first_node_in_group("characters_layer") != null:
		get_tree().change_scene_to_file("res://scenes/menus/main.tscn")


## Whether the host, not FRU-Sim's own checks, says who fails: on its runs, while seated.
func judges_fails() -> bool:
	return running and my_seat() != ""


# The host's kills go on FRU-Sim's fail list, in place of FRU-Sim's own checks.
func _list_kill(key: String, cause: String) -> void:
	var fail_list := get_tree().get_first_node_in_group("fail_list")
	if fail_list == null or key == "":
		return
	var who: String = "You" if key == my_seat() \
		else names.get(claimed_by[key], key) if claimed_by.has(key) else Global.ROLE_NAMES.get(key, key)
	fail_list.add_line("%s died: %s" % [who, cause] if cause != "" else "%s died." % who)


# Every scene a host run may open, loaded in the background once seated and kept, so that
# switching to the host's mechanic as it starts takes no loading: path -> PackedScene, or true
# while it loads.
var _run_scenes := {}


func _preload_run_scenes() -> void:
	if not load_run_scenes or my_seat() == "":
		return
	for type in RUNS:
		var path: String = RUNS[type]["scene"]
		if not _run_scenes.has(path):
			if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK:
				_run_scenes[path] = true
		elif _run_scenes[path] is bool and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
			_run_scenes[path] = ResourceLoader.load_threaded_get(path)


func _on_run_ended() -> void:
	if _run_scene == "" or get_tree().current_scene == null \
			or get_tree().current_scene.scene_file_path != _run_scene:
		return
	var scene := get_tree().current_scene
	await get_tree().create_timer(RUN_END_LINGER).timeout
	if not running and get_tree().current_scene == scene:
		get_tree().reload_current_scene()


## Waits until the host's run clock reaches `at`, or its run ends.
func until_host_clock(at: float) -> void:
	while running and host_clock() < at:
		await get_tree().process_frame
