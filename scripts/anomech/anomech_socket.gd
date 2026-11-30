# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## One connection to an AnoMech relay, run on a thread of its own. The game's main thread stalls
## now and then (a scene loading cold takes seconds); polled from there, the socket stopped being
## read meanwhile, so the host saw this client's ping climb, its pongs and poses stopped, and a long
## enough stall let the relay's send to it time out (5s), dropping the connection. Here the socket
## is read all the time, frames are opened and parsed off the main thread, and the host's pings are
## answered the moment they arrive. AnoMechNet drains what arrived with take().
class_name AnoMechSocket
extends RefCounted

const POLL_MS := 2
# How long a close may take to send what's still queued (a sessionEnded) before giving up.
const CLOSE_FLUSH_MS := 500

var _thread := Thread.new()
var _mutex := Mutex.new()
var _url := ""
var _headers := PackedStringArray()
var _inbox: Array = []
var _outbox: Array = []
var _closing := false
var _open := false
var _finished := false
var _last_heard_ms := 0

# For answering the host's pings here: this client's stream as AnoMechNet last told it, and how
# far the host's own numbered messages have come in since (queued for AnoMechNet, not yet taken).
var _peer_id := ""
var _epoch := 0
var _sent := 0
var _host_started := false
var _host_received := 0


## Starts connecting; what happens arrives through take().
func start(url: String, headers: PackedStringArray) -> void:
	_url = url
	_headers = headers
	_last_heard_ms = Time.get_ticks_msec()
	_thread.start(_run)


## Everything that has arrived since the last call, oldest first. Each is a Dictionary with
## "kind": "open"; "greeting" (with "text"); "frame" (with "envelope", "message" (parsed, or
## null), "at" (Time.get_ticks_msec() when it arrived) and "ponged"); or "closed" (with "code",
## "reason", "opened").
func take() -> Array:
	_mutex.lock()
	var items := _inbox
	_inbox = []
	_mutex.unlock()
	return items


func send_text(text: String) -> void:
	_mutex.lock()
	if not _closing:
		_outbox.append(text)
	_mutex.unlock()


func is_open() -> bool:
	_mutex.lock()
	var open := _open and not _closing
	_mutex.unlock()
	return open


## When the relay last sent anything, by Time.get_ticks_msec().
func last_heard_ms() -> int:
	_mutex.lock()
	var at := _last_heard_ms
	_mutex.unlock()
	return at


## What a pong says about this client's stream.
func set_stream(peer_id: String, epoch: int, sent: int, host_started: bool, host_received: int) -> void:
	_mutex.lock()
	_peer_id = peer_id
	_epoch = epoch
	_sent = sent
	if host_started and (not _host_started or host_received > _host_received):
		_host_received = host_received
	_host_started = _host_started or host_started
	_mutex.unlock()


## Sends what's queued, closes and ends the thread. Doesn't wait for it: see finished().
func close() -> void:
	_mutex.lock()
	_closing = true
	_mutex.unlock()


## Whether the thread has ended; then wait() returns at once.
func finished() -> bool:
	_mutex.lock()
	var done := _finished
	_mutex.unlock()
	return done or not _thread.is_started()


func wait() -> void:
	close()
	if _thread.is_started():
		_thread.wait_to_finish()


func _push(item: Dictionary) -> void:
	_mutex.lock()
	_inbox.append(item)
	_mutex.unlock()


func _run() -> void:
	var socket := WebSocketPeer.new()
	socket.inbound_buffer_size = 4 * 1024 * 1024
	socket.outbound_buffer_size = 1024 * 1024
	socket.max_queued_packets = 16384
	socket.handshake_headers = _headers
	# Resolving the relay's name and the TLS handshake happen here too, off the main thread.
	var err := socket.connect_to_url(_url)
	if err != OK:
		_push({"kind": "closed", "code": -1, "reason": "error %d" % err, "opened": false})
		_end()
		return
	var opened := false
	var greeted := false
	var close_started_ms := -1
	while true:
		socket.poll()
		var socket_state := socket.get_ready_state()
		if socket_state == WebSocketPeer.STATE_OPEN and not opened:
			opened = true
			_mutex.lock()
			_open = true
			_mutex.unlock()
			_push({"kind": "open"})
		if socket_state == WebSocketPeer.STATE_CLOSED:
			_push({"kind": "closed", "code": socket.get_close_code(), "reason": socket.get_close_reason(), "opened": opened})
			break
		while socket.get_available_packet_count() > 0:
			var packet := socket.get_packet()
			var at := Time.get_ticks_msec()
			_mutex.lock()
			_last_heard_ms = at
			_mutex.unlock()
			# The relay's greeting comes first, as plain JSON.
			if not greeted:
				greeted = true
				_push({"kind": "greeting", "text": packet.get_string_from_utf8(), "at": at})
			else:
				_on_packet(socket, packet, at)
		_mutex.lock()
		var out := _outbox
		_outbox = []
		var closing := _closing
		_mutex.unlock()
		if socket_state == WebSocketPeer.STATE_OPEN:
			for text in out:
				socket.send_text(text)
		if closing:
			if close_started_ms < 0:
				close_started_ms = Time.get_ticks_msec()
				if socket_state == WebSocketPeer.STATE_OPEN:
					socket.poll()
					socket.close(1000, "left")
				else:
					break
			elif Time.get_ticks_msec() - close_started_ms > CLOSE_FLUSH_MS:
				break
		OS.delay_msec(POLL_MS)
	_end()


func _end() -> void:
	_mutex.lock()
	_open = false
	_finished = true
	_mutex.unlock()


func _on_packet(socket: WebSocketPeer, packet: PackedByteArray, at: int) -> void:
	var envelope := AnoMechWire.open_envelope(packet)
	if envelope.is_empty():
		return
	var json := JSON.new()
	var message = json.data if json.parse(envelope["json"]) == OK else null
	var ponged := false
	if message is Dictionary and envelope["from_host"]:
		_mutex.lock()
		# The host's numbered messages count as received once queued for AnoMechNet, which takes
		# them in order; a pong may say so before AnoMechNet has got to them.
		var seq := int(message.get("Seq", 0))
		if _host_started and seq == _host_received + 1:
			_host_received = seq
		if message.get("t", "") == "ping" and _peer_id != "":
			ponged = true
			socket.send_text(AnoMechWire.encode({
				"t": "pong", "PeerId": _peer_id, "SentAtMs": int(message.get("SentAtMs", 0)),
				"StreamEpoch": _epoch, "StreamSent": _sent,
				"StreamReceived": _host_received if _host_started else -1,
			}))
		_mutex.unlock()
	_push({"kind": "frame", "envelope": envelope, "message": message, "at": at, "ponged": ponged})
