# AnoMech multiplayer (Phase 0)

FRU-Sim can join an [AnoMech](https://github.com/anomek/AnoMech) multiplayer session as a player in
one seat. The AnoMech host runs the fight and decides hits and deaths; FRU-Sim sends its player's
position and shows the other seats where the host has them: other players from their poses, the
host's bots from its movement packets.

Phase 0 covers the connection and positions only. FRU-Sim still plays its own mechanic timeline;
driving it from the host's rolls is Phase 1.

## Joining

Press **F9** in game, enter the relay (default `wss://starchild.astral.net`), the host's session
code, a name and your seat, then **Join**. Pick the same seat in FRU-Sim's role select. Or start the
game with:

```
fru_sim.exe -- --anomech-relay=wss://starchild.astral.net --anomech-code=ABC234 --anomech-name=Me --anomech-seat=r2
```

Add `--anomech-debug` to print the first message of each type.

## Files

- `scripts/anomech/anomech_wire.gd`: the relay's framing, identity, roles and the coordinate
  mapping between FFXIV and FRU-Sim.
- `scripts/autoload/anomech_net.gd` (autoload `AnoMechNet`): the session, its numbered message
  stream, lobby, start sequence, and seat poses.
- `scripts/anomech/anomech_party_sync.gd`: added to arena scenes; places seats and reports the
  player's pose.
- `scripts/anomech/anomech_panel.gd`: the F9 join panel.
- `tools/anomech_net_test.tscn`: headless check against a live host.

## Coordinates

FFXIV's FRU arena is centred on (100, 0, 100) with x east and z south. FRU-Sim's is centred on
the origin with x north and z east, at 14.3 / 6 units per yalm (its run speed against FFXIV's
6 yalms/s). Players' poses (`pose`, `rolesSnapshot`) are relative to the arena centre; game
packets (`move`, `setPos`) are world space. FFXIV facing is `atan2(dx, dz)`.

## Testing headless

Against an AnoMech host (for a host without the game, see `ExternalPeerHost` on the mekfork
`fru-sim-harness` branch):

```
godot --headless --path . res://tools/anomech_net_test.tscn -- --test-relay=ws://127.0.0.1:7891 \
    --test-code=ABC234 --test-seat=r2 --test-seconds=45 [--test-arena]
```

It exits 0 once it has been seated, entered a run and seen the host's seats move. `--test-arena`
also builds stand-in characters, so party sync places them and reports the player's pose.
