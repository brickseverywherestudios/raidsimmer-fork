# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## How AnoMech's relay frames messages, names players and places them, mirrored from
## AnoMech.Relay/Network/RelayWire.cs and AnoMech/Multiplayer/Protocol.cs.
class_name AnoMechWire
extends RefCounted

const PROTOCOL_VERSION := 1
const PREFIX_BYTES := 22
const MAX_HOST_MESSAGE_BYTES := 8 * 1024 * 1024

# AnoMech's PartyRole, in its numeric order, and FRU-Sim's key for the same seat.
const ROLE_NAMES := ["MainTank", "OffTank", "RegenHealer", "ShieldHealer", "MeleeDpsA", "MeleeDpsB", "PhysRangedDps", "CasterDps"]
const ROLE_KEYS := ["t1", "t2", "h1", "h2", "m1", "m2", "r1", "r2"]

# A packet's actor 1..8 is a party seat (PacketActor in GamePackets.cs).
const FIRST_SEAT_ACTOR := 1

# FFXIV: x east, z south, yalms, FRU's arena centred on (100, 0, 100).
# FRU-Sim: x north, z east, centred on the origin; its 14.3 run speed is FFXIV's 6 yalms/s.
const ARENA_CENTER := Vector3(100, 0, 100)
const SCALE := 14.3 / 6.0


static func role_key(role: int) -> String:
	return ROLE_KEYS[role] if role >= 0 and role < ROLE_KEYS.size() else ""


static func party_role(key: String) -> int:
	return ROLE_KEYS.find(key)


# A game packet's actor as a seat: 1-8 are the seats, 9 the receiving client's own.
const SELF_ACTOR := FIRST_SEAT_ACTOR + 8


static func actor_key(actor: int, my_seat: String) -> String:
	return my_seat if actor == SELF_ACTOR else role_key(actor - FIRST_SEAT_ACTOR)


# An enum sent by name or by number.
static func parse_enum(value: Variant, names: Array) -> int:
	if value is String:
		var by_name := names.find(value)
		if by_name >= 0:
			return by_name
		return int(value) if value.is_valid_int() else -1
	return int(value)


# A role as a dictionary key or value: System.Text.Json writes enum keys by name.
static func parse_role(value: Variant) -> int:
	return parse_enum(value, ROLE_NAMES)


# Players' poses (pose, rolesSnapshot) are scenario-local: relative to the arena's centre, as
# AnoMech's SimCharacter.Position is. Game packets (move, setPos) are world space.
static func local_to_sim(local: Vector3) -> Vector3:
	return Vector3(-local.z, local.y, local.x) * SCALE


static func sim_to_local(sim: Vector3) -> Vector3:
	return Vector3(sim.z, sim.y, -sim.x) / SCALE


static func to_sim(world: Vector3) -> Vector3:
	return local_to_sim(world - ARENA_CENTER)


static func to_world(sim: Vector3) -> Vector3:
	return ARENA_CENTER + sim_to_local(sim)


static func velocity_to_sim(world_velocity: Vector3) -> Vector3:
	return Vector3(-world_velocity.z, world_velocity.y, world_velocity.x) * SCALE


static func velocity_to_world(sim_velocity: Vector3) -> Vector3:
	return Vector3(sim_velocity.z, sim_velocity.y, -sim_velocity.x) / SCALE


# FFXIV faces atan2(dx, dz): 0 looks south.
static func facing_to_sim(rotation: float) -> Vector3:
	return Vector3(-cos(rotation), 0, sin(rotation))


static func facing_to_world(sim_forward: Vector3) -> float:
	return atan2(sim_forward.z, -sim_forward.x)


# Each install keeps one secret; a relay is only ever shown one derived from it for that relay's
# origin (RelayWire.RelayCredential), so its operator can't use it on another relay.
static func new_secret() -> String:
	return Crypto.new().generate_random_bytes(32).hex_encode().to_upper()


static func relay_credential(install_secret: String, relay_url: String) -> String:
	var key := install_secret.hex_decode()
	var digest := Crypto.new().hmac_digest(HashingContext.HASH_SHA256, key, origin(relay_url).to_utf8_buffer())
	return digest.hex_encode().to_upper()


# A bare address means wss://, as in RelayWire.Origin.
static func origin(address: String) -> String:
	var text := address.strip_edges()
	if not text.contains("://"):
		text = "wss://" + text
	var scheme := text.get_slice("://", 0).to_lower()
	scheme = "wss" if scheme in ["wss", "https"] else "ws"
	var rest := text.get_slice("://", 1).get_slice("/", 0)
	var host := rest
	var port := 443 if scheme == "wss" else 80
	if rest.contains(":"):
		host = rest.get_slice(":", 0)
		port = int(rest.get_slice(":", 1))
	return "%s://%s:%d" % [scheme, host.to_lower(), port]


# ws(s)://host[:port] for a relay address, as players type it.
static func socket_base(address: String) -> String:
	var text := address.strip_edges().trim_suffix("/")
	if text.begins_with("https://"):
		return "wss://" + text.substr(8)
	if text.begins_with("http://"):
		return "ws://" + text.substr(7)
	if text.contains("://"):
		return text
	return "wss://" + text


# .NET writes a Guid's first three groups little-endian.
static func guid_from_bytes(b: PackedByteArray) -> String:
	if b.size() != 16:
		return ""
	var order := [3, 2, 1, 0, 5, 4, 7, 6, 8, 9, 10, 11, 12, 13, 14, 15]
	var hex := ""
	for i in order.size():
		hex += "%02x" % b[order[i]]
		if i in [3, 5, 7, 9]:
			hex += "-"
	return hex


## {from_host, connection, sender, json} for one relay frame, or {} if it isn't one.
static func open_envelope(frame: PackedByteArray) -> Dictionary:
	if frame.size() < PREFIX_BYTES:
		return {}
	var body := frame.slice(PREFIX_BYTES)
	if frame[21] == 1:
		body = body.decompress_dynamic(MAX_HOST_MESSAGE_BYTES, FileAccess.COMPRESSION_BROTLI)
		if body.is_empty():
			return {}
	return {
		"from_host": frame[0] == 1,
		"connection": frame.decode_u32(1),
		"sender": guid_from_bytes(frame.slice(5, 21)),
		"json": body.get_string_from_utf8(),
	}


# The discriminator has to come first for .NET's polymorphic reader, so keys keep their order.
static func encode(message: Dictionary) -> String:
	return JSON.stringify(message, "", false, true)
