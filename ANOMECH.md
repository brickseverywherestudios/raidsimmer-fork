# AnoMech multiplayer (Phase 0)

FRU-Sim can join an [AnoMech](https://github.com/anomek/AnoMech) multiplayer session as a player in
one seat. The AnoMech host runs the fight and decides hits and deaths; FRU-Sim sends its player's
position and shows the other seats where the host has them: other players from their poses, the
host's bots from its movement packets.

When the host starts a mechanic FRU-Sim knows, FRU-Sim opens that mechanic in your seat and plays
it on the host's rolls and clock. So far that's **P5 Fulgent Blade**; for anything else FRU-Sim
only shows positions. While seated in a session, FRU-Sim's own arena waits for the host instead of
starting a run of its own.

## Fulgent Blade

- **Layout.** AnoMech rolls the exalines' pocket, turn, mirror and which way each seam's light
  strip rolls. FRU-Sim's ExawaveController is placed to draw the same lines: every placement it can
  take, mirrored too (FRU-Sim's own three exalines only come one way round), is tried against the
  host's seams, and a seam whose light and dark run the wrong way is turned round. The exalines are
  scaled from FRU-Sim's 11.855-unit roll to AnoMech's 5 yalms.
- **Timing.** The timeline starts 5.35s into the host's run, so each exaline starts with the host's
  strips; each exaline's hit cues are moved onto the host's damage times (the first after its 6.7s
  cast, the rest 2.05s apart plus 0.63s), and get the eighth roll AnoMech has.
- **Akh Morn** lands on the host's targets, picked as the host does (of the four furthest to
  Pandora's left and right, by bearing off her facing on the tank), at the host's times. FRU-Sim's
  run then ends there instead of going on into Paradise Regained.
- The host decides who is hit. FRU-Sim's own fail checks still show, as a guide.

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
- `scripts/anomech/anomech_fulgent_blade.gd`: Fulgent Blade on the host's rolls; hooked into
  `scenes/p5/sequences/p5_fb_seq.gd`.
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

`tools/anomech_fb_test.tscn` (same arguments; the host must be running Fulgent Blade) plays
FRU-Sim's real ExawaveController on the host's rolls and clock, and holds every exaline hit it fires
against the host's own strip hits from its packets: same strip within 0.15 yalms, same time within
0.1s. It also checks Akh Morn's targets.
