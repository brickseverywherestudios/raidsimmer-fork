# AnoMech multiplayer

FRU-Sim can join an [AnoMech](https://github.com/anomek/AnoMech) multiplayer session as a player in
one seat. The AnoMech host runs the fight and decides hits and deaths; FRU-Sim sends its player's
position and shows the other seats where the host has them: other players from their poses, the
host's bots from its movement packets. When the host moves your character (a rewind, a teleport),
FRU-Sim moves it too.

When the host starts a mechanic FRU-Sim knows, FRU-Sim opens that mechanic in your seat and plays
it on the host's rolls and clock. So far those are **P3 Ultimate Relativity**, **P5 Fulgent
Blade** and **P5 Paradise Regained** (with the Polarizing Strikes AnoMech runs on after it); for
anything else FRU-Sim only shows positions. While seated in a session, FRU-Sim's own arena waits
for the host instead of starting a run of its own.

Throughout, FRU-Sim's hits land when the host decides who each one hits, not when its damage shows
(a little later, in AnoMech as in the game). The host decides; FRU-Sim's own fail checks still
show, as a guide. What FRU-Sim can work out from the host's rolls (who holds which debuff, where
the towers are) it draws itself; what the host aims at whoever is nearest or furthest at that
moment (hourglass lasers, the wings, Polarizing Strikes' lines) it draws from the host's own casts
as they arrive, so it never picks a different player.

## Ultimate Relativity

- **Debuffs.** Each seat gets FRU-Sim's debuff slot for the host's debuff: the two short-fire DPS
  and the two long-fire supports split between their two spots by FRU-Sim's strat priority, as it
  does itself. Dark Blizzard, the Unholy Darkness holders and Shell Crusher's target are the host's.
- **Hourglasses.** The layout turns as the host's does (FRU-Sim's eighth-turns), and each hourglass
  turns the host's way. Their lasers are drawn as the host fires them.
- **Timing.** The fires, the Sinbound Meltdown casts, the Returns, the stun, the rewind, the debuffs
  resolving and Shell Crusher are moved onto the host's times (within 0.6s of FRU-Sim's own).
- **Rewind.** The host carries everyone back to their Return; FRU-Sim slides your character to
  where the host saved it.

## Paradise Regained and Polarizing Strikes

- **Towers** go where the host's do (its turn by thirds, and whether the east one is second), at the
  host's times.
- **Wings** come in the host's order; each cleave and buster is drawn as the host casts it, on its
  own target. The host's buster lands a moment after its cleave, where FRU-Sim's own lands with it.
- **Polarizing Strikes** follows on the host's clock, four rounds 4.6s apart (FRU-Sim's own are
  4.7s). Each round's lines show from the host's casts, aimed where the host aims them, until their
  echoes.

## Fulgent Blade

- **Layout.** AnoMech rolls the exalines' pocket, turn, mirror and which way each seam's light
  strip rolls. FRU-Sim's ExawaveController is placed to draw the same lines: every placement it can
  take, mirrored too (FRU-Sim's own three exalines only come one way round), is tried against the
  host's seams, and a seam whose light and dark run the wrong way is turned round. The exalines are
  scaled from FRU-Sim's 11.855-unit roll to AnoMech's 5 yalms.
- **Timing.** The timeline starts 5.35s into the host's run, so each exaline starts with the host's
  strips; each exaline's hit cues are moved onto the host's hits (the first after its 6.7s cast,
  the rest 2.05s apart), and get the eighth roll AnoMech has.
- **Akh Morn** lands on the host's targets, picked as the host does (of the four furthest to
  Pandora's left and right, by bearing off her facing on the tank), at the host's times. FRU-Sim's
  run then ends there instead of going on into Paradise Regained.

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
- `scripts/anomech/anomech_timeline.gd`: moves a FRU-Sim timeline's calls onto the host's times.
- `scripts/anomech/anomech_actions.gd`: draws the host's own casts of chosen actions as they arrive.
- `scripts/anomech/anomech_relativity.gd`, `anomech_fulgent_blade.gd`, `anomech_paradise.gd`: each
  mechanic on the host's rolls; hooked into `scenes/p3/sequences/ult_relativity_seq.gd` and
  `scenes/p5/sequences/p5_fb_seq.gd`, `p5_pr_seq.gd`, `p5_ps_seq.gd`.
- `tools/`: the headless checks below.

## Coordinates

FFXIV's FRU arena is centred on (100, 0, 100) with x east and z south. FRU-Sim's is centred on
the origin with x north and z east, at 14.3 / 6 units per yalm (its run speed against FFXIV's
6 yalms/s). Players' poses (`pose`, `rolesSnapshot`) are relative to the arena centre; game
packets (`move`, `setPos`) are world space. FFXIV facing is `atan2(dx, dz)`.

## Testing headless

Against an AnoMech host (for a host without the game, see `ExternalPeerHost` on the mekfork
`fru-sim-harness` branch; `ANOMECH_HARNESS_SCENARIO` names the scenario it runs, by class:
`FruP5FulgentBladeScenario`, `FruP3UltimateRelativityScenario`, `FruP5ParadiseRegainedScenario`):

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

`tools/anomech_ur_test.tscn` and `tools/anomech_pr_test.tscn` (same arguments, `--test-code-file`
for the code; the host running that mechanic) hold FRU-Sim's state on the host's rolls against what
the host's packets show it doing: in Ultimate Relativity who it hits with each fire, darkness, ice,
eruption, water, gaze and Shell Crusher against FRU-Sim's slots, its hourglasses against FRU-Sim's
(place, wave, and each 15° sweep step's way), and the rewind carrying the player back to its Return;
in Paradise Regained its towers against FRU-Sim's (within 0.1 yalms), its wing order, and its
casts. Both check FRU-Sim's moved timelines against the host's times (within 0.15s, which includes
the relay's latency) and that every host cast FRU-Sim takes from its packets gets drawn.
