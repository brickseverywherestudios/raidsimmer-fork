# AnoMech multiplayer

ffxiv-raidsimmer, a fork of FRU-Sim, can join an [AnoMech](https://github.com/anomek/AnoMech)
multiplayer session as a player in one seat. It's meant for console players, who can't run
AnoMech (a plugin of the PC game), so they can sim with PC players who do. Below, "FRU-Sim" means the sim's own behaviour, as
upstream FRU-Sim has it, against what the AnoMech host does. The AnoMech host runs the fight and decides hits and deaths; FRU-Sim sends its player's
position and shows the other seats where the host has them: other players from their poses, the
host's bots from its movement packets. When the host moves your character (a rewind, a teleport),
FRU-Sim moves it too.

Knockbacks are the host's too. On its runs FRU-Sim's own knockbacks (Apocalypse's Darkest Dance,
Crystallize Time's Dark Aero and Hallowed Wings) are off, and when the host knocks your character
back (by a row of the game's Knockback sheet, away from a point) or pushes it (along a heading),
FRU-Sim slides it there as AnoMech does: as far, as fast, easing out, your walk held meanwhile.
That also brings in the one FRU-Sim never had, Spirit Taker's 40-yalm push of whoever stands by
its target. The host decides who's knocked back, so a knockback immunity FRU-Sim shows doesn't
stop it. Each lands on the host's time, a little after the hit decides it, where FRU-Sim's own
moved with the hit; their sizes differed too:

| Knockback | FRU-Sim's own | The host's |
| --- | --- | --- |
| Darkest Dance | 20.6y over 0.7s, with the hit | 21y over 0.53s, 0.82s after it |
| Dark Aero | 29.0y over 1.0s | 30y over 0.5s, 0.81s after it |
| Hallowed Wings | 19.7y over 1.0s, with the hit | 20y over 0.5s, 1.36s after it's decided |
| Spirit Taker | none | 40y over 0.5s, 0.88s after it |

When the host starts a mechanic FRU-Sim knows, FRU-Sim opens that mechanic in your seat and plays
it on the host's rolls and clock: every mechanic FRU-Sim has, which are **P2 Light Rampant**, **P3
Ultimate Relativity**, **P3 Apocalypse**, **P4 Darklit Dragonsong**, **P4 Crystallize Time**,
**P5 Fulgent Blade** and **P5 Paradise Regained** (with the Polarizing Strikes AnoMech runs on
after it). For anything else (Diamond Dust, which FRU-Sim doesn't have) FRU-Sim only shows
positions. Once you're seated, FRU-Sim follows the host's lobby: its arena reloads to wait for the
host instead of running on its own (at once, even if it was mid-run), and switches to the
mechanic the host has selected; the dropdowns along the top show the host's choices and are
locked (see Joining). Every mechanic's scene loads in the background, so FRU-Sim can switch to the
host's as soon as it starts. If it starts late (a scene still loading), it catches up to the host's
clock, making at once the calls it skipped.

Throughout, FRU-Sim's hits land when the host decides who each one hits, not when its damage shows
(a little later, in AnoMech as in the game). The host decides who fails: on its runs FRU-Sim's own
fail checks are off (they'd judge the host's bots by FRU-Sim's strat), and the fail list shows the
host's deaths instead ("You died: …"). What FRU-Sim can work out from the host's rolls (who holds which debuff, where
the towers are) it draws itself; what the host aims at whoever is nearest or furthest at that
moment (hourglass lasers, the wings, Polarizing Strikes' lines, Path of Light, the Oracle's jumps,
Tidal Light) it draws from the host's own casts as they arrive, so it never picks a different
player. A cast with a bar is drawn from its start, with FRU-Sim's fail check as the bar ends.

## Light Rampant

- **Rolls.** The host's chained loop is FRU-Sim's (n0-n1-n2-s0-s1-s2, chained in the same order),
  and so are its hammer baiters, its Powerful Light pair (two neighbours on the loop), its four
  first Lightsteeped stacks, which orbs go first, and Banish as pairs (on its supports or DPS) or
  spreads.
- **Timing.** Each hammer puddle drops where the host snapshots it (0.35s before its hit), and the
  towers, Powerful Light, the orbs' bursts (4.7s casts), the centre tower, Banish and the House of
  Light go off on the host's times.

## Apocalypse

- **Rolls.** The host deals Dark Water; FRU-Sim's own swaps are worked out from it as usual. The
  lights start on the host's spoke (FRU-Sim turns by eighths, as the host does) and run its way;
  Spirit Taker is on the host's target.
- **Timing.** The rings pulse and go off with the host's light beats and waves, on FRU-Sim's own
  light timeline moved onto the host's clock; the Dark Waters, Spirit Taker, Dark Eruption, Darkest
  Dance and its knockback land on the host's times.
- **Darkest Dance** is drawn on the host's target as it casts it, and the Oracle lands where the
  host says.

## Darklit Dragonsong

- **Rolls.** The chained four and their loop (bowtie, box or hourglass), both Dark Waters, Spirit
  Taker's target and the wing's side are the host's. The others stand in the host's NA lineup;
  FRU-Sim's bots go where the host moves them anyway.
- **From the host's casts:** Path of Light's four cones (whoever stands nearest the centre),
  Spirit Taker and Somber Dance's far and near jumps; the Oracle lands where the host says.
- **Timing.** Akh Rhai (its first hit a 2.2s cast, then 0.59s apart), the towers, Dark Water and
  Akh Morn on the host's times. FRU-Sim draws Hallowed Wings with the Dark Waters, 0.15s after the
  host decides it.

## Crystallize Time

- **Rolls.** Each seat's debuff, which hourglass pair goes last, the Tidal Light corner, the
  Quietus holders and Spirit Taker's target are the host's; the two red aeros and two red ices split
  west and east by FRU-Sim's strat priority.
- **Dragon heads** fly the host's path (half a circle each side, from the north), and each catch is
  drawn as the host makes it; FRU-Sim's own catches are off. The host's puddles appear where it
  drops them, and Wyrmclaw and Wyrmfang come off whoever the host cleanses.
- **Tidal Light** strips are drawn from the host's casts; FRU-Sim's exalines only show.
- **Timing.** FRU-Sim's own Crystallize Time runs about 5.2s ahead of the host's; every cue is
  moved onto the host's time. The rewind moves your character back as in Ultimate Relativity.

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

Click **Multiplayer** at the top of the screen (beside the role select), or press **F9**, enter
the host's session code, a display name, your seat and the server (default
`wss://starchild.astral.net`), then **Join**. The seat offered is the role you're playing. The
display name (up to 32 characters, remembered between runs) is what the AnoMech players see for
you in the host's party list and lobby. It can be changed while seated: press Enter or click away,
and it's sent to the host again in a `hello`, which AnoMech takes as a resume of the same stream.

While you hold a seat, the dropdowns along the top are the host's and locked: the role is your
seat; the mechanic (and Pandora's part) the host's selected scenario; the strat its AI (NA as
FRU-Sim's NAUR, JP Mana as Mana where FRU-Sim has Mana; for Ultimate Relativity and Crystallize
Time, which have no Mana strat, yours stays); the debuff the one the host's settings pin to your
seat, else Random, and once a run starts the one it rolled you. AnoMech names the scenario by
its place in its list (`AnoMechHostSetup.SCENARIOS`: indexes 10-16, the same upstream and in
mekfork). These are kept in memory only, and your own settings come back, with your own arena,
when you leave. Under the button a status shows the seat you hold (or the one you asked
for), the server, the session code and whether you're waiting or in a run, coloured grey
(offline), yellow (connecting, no seat, or why it disconnected) or green (seated). Or start the
game with:

```
ffxiv-raidsimmer.exe -- --anomech-relay=wss://starchild.astral.net --anomech-code=ABC234 --anomech-name=Me --anomech-seat=r2
```

Add `--anomech-debug` to print the first message of each type.

### Connection

The connection to the relay runs on a thread of its own: it's read, and the host's pings answered,
even while the game's main thread is held up (a mechanic's scene loading cold takes seconds), so
the host doesn't see your ping jump and the relay doesn't give up sending to you. If the connection
drops once you've joined, it's made again by itself (after 1s, then 2, 4, 8 and every 15s, for up
to three minutes), as the same player: your seat, the arena and any run under way are kept, and
the host resends what you missed. The status under the button says "reconnecting" meanwhile. A
connection the relay has sent nothing on for 10s (the host pings every 2s) counts as dropped.
Others' characters walk smoothly toward where their updates put them instead of jumping to each
one, and are put there at once if more than 15 yalms off (a teleport, a rewind).

## Running from source with a release's art

This repository has no `assets/`; a release build's `.pck` has them. A release pack can't be
loaded as it is (what it holds takes priority over files on disk, so its own scripts and scenes
would replace these), so an art-only pack is built from it once, with the Godot the release was
built with (1.8.0: Godot 4.7, which also runs this project):

```
godot --headless --path . res://tools/art_pack_build.tscn -- --release-pack=<fru-sim-1.8.0/fru-sim.pck>
```

That writes `fru-sim-art.pck` beside the release: its `assets/` and the imported files they load;
pointers for art 1.8.0 moved (FRU's under `assets/fru/`); and the release's player models in
place of the ones this source names, whose art 1.8.0 no longer has. Then run once with
`--art-pack=<fru-sim-art.pck>` (or set `FRU_SIM_ART_PACK`); `scripts/autoload/art_pack.gd` loads it
before anything else, and remembers it. Godot 4.4 and later add `.uid` files beside scripts;
they're not part of this source. Still missing from 1.8.0: the boot splash (loaded before any
script) and one Wind-up Ryne texture.

## Building a release

The art stays out of this repository (it's game-derived, as FRU-Sim's is); a release carries it,
as FRU-Sim's do. With Godot 4.7's export templates installed (Editor > Manage Export Templates,
or the official `Godot_v4.7.1-stable_export_templates.tpz` unpacked into
`%APPDATA%\Godot\export_templates\4.7.1.stable`):

```
GODOT=<Godot 4.7 console exe> ART_PACK=<fru-sim-art.pck> tools/release_build.sh 0.1.0
```

That exports the "ffxiv-raidsimmer Windows" preset to `build/ffxiv-raidsimmer-0.1.0/`
(`ffxiv-raidsimmer.exe` and `.pck`), puts the art pack beside them as `ffxiv-raidsimmer-art.pck`,
and zips the three flat, as FRU-Sim's releases are, into `build/ffxiv-raidsimmer-0.1.0.zip` with
its SHA-256. A release build loads the art pack beside its executable before any other. Scenes
are exported as text (`editor/export/convert_text_resources_to_binary=false`): converting them
loads them, and with no art on disk every texture and material they name would be saved empty,
leaving the models white. The export may only fail to load the boot splash; anything else stops
the build. Before publishing, run the exe against a host (or the test host) and look.

## Files

- `scripts/anomech/anomech_wire.gd`: the relay's framing, identity, roles and the coordinate
  mapping between FFXIV and FRU-Sim.
- `scripts/autoload/anomech_net.gd` (autoload `AnoMechNet`): the session, its numbered message
  stream, lobby, start sequence, and seat poses.
- `scripts/anomech/anomech_party_sync.gd`: added to arena scenes; places seats, reports the
  player's pose, and locks the dropdowns the host sets.
- `scripts/anomech/anomech_host_setup.gd`: the host's lobby (scenario, AI, settings) and your seat
  as FRU-Sim's settings, and your own put back.
- `scripts/anomech/anomech_panel.gd`: the Multiplayer button, its status, and the join panel
  (F9). `tools/anomech_panel_preview.tscn` screenshots them in each state, over an arena.
- `scripts/anomech/anomech_timeline.gd`: moves a FRU-Sim timeline's calls onto the host's times.
- `scripts/anomech/anomech_actions.gd`: draws the host's own casts of chosen actions as they arrive.
- `scripts/anomech/anomech_light_rampant.gd`, `anomech_relativity.gd`, `anomech_apocalypse.gd`,
  `anomech_darklit.gd`, `anomech_crystallize.gd`, `anomech_fulgent_blade.gd`, `anomech_paradise.gd`:
  each mechanic on the host's rolls; hooked into its sequence under `scenes/p2`, `p3`, `p4` and
  `p5` (`*_seq.gd`).
- `tools/`: the headless checks below.

## Coordinates

FFXIV's FRU arena is centred on (100, 0, 100) with x east and z south. FRU-Sim's is centred on
the origin with x north and z east, at 14.3 / 6 units per yalm (its run speed against FFXIV's
6 yalms/s). Players' poses (`pose`, `rolesSnapshot`) are relative to the arena centre; game
packets (`move`, `setPos`) are world space. FFXIV facing is `atan2(dx, dz)`.

## Testing headless

Against an AnoMech host (for a host without the game, see `ExternalPeerHost` on the mekfork
`fru-sim-harness` branch; `ANOMECH_HARNESS_SCENARIO` names the scenario it runs, by class, such
as `FruP3UltimateRelativityScenario`; the default is `FruP5FulgentBladeScenario`. It's immortal
unless `ANOMECH_HARNESS_MORTAL=1`, and only a mortal host tells its peers about deaths):

```
godot --headless --path . res://tools/anomech_net_test.tscn -- --test-relay=ws://127.0.0.1:7891 \
    --test-code=ABC234 --test-seat=r2 --test-seconds=45 [--test-arena] [--test-kills]
```

It exits 0 once it has been seated, entered a run and seen the host's seats move, with FRU-Sim's
own fail checks off exactly while the host runs. `--test-arena` also builds stand-in characters,
so party sync places them and reports the player's pose. `--test-kills` (against a mortal host)
also expects each of the host's deaths on the fail list.

To play against the test host, run the game itself with the `--anomech-*` arguments above.

`tools/anomech_host_check.sh SEED PORT CHECK SECONDS` starts a test host on its own port and runs
one check against it (several can run at once on different ports); its header lists the settings,
such as `SCENARIO`, `MORTAL`, `GODOT` and `MEKFORK`. For example:

```
GODOT=<Godot 4.7 console exe> SCENARIO=FruP3UltimateRelativityScenario tools/anomech_host_check.sh 77 7894 anomech_ur_test 66
```

`tools/anomech_capture_window.ps1 -OutDir <folder>` saves the game's window every few seconds
while it runs, to look at a windowed run afterwards.

`tools/anomech_fb_test.tscn` (same arguments; the host must be running Fulgent Blade) plays
FRU-Sim's real ExawaveController on the host's rolls and clock, and holds every exaline hit it fires
against the host's own strip hits from its packets: same strip within 0.15 yalms, same time within
0.1s. It also checks Akh Morn's targets.

`tools/anomech_lr_test.tscn`, `anomech_ur_test.tscn`, `anomech_apoc_test.tscn`,
`anomech_dd_test.tscn`, `anomech_ct_test.tscn` and `anomech_pr_test.tscn` (same arguments,
`--test-code-file` for the code; the host running that mechanic) each hold FRU-Sim's state on the
host's rolls against what the host's packets show it doing: who it hits with each targeted action
against FRU-Sim's slots, where its towers, hourglasses, rings, strips and heads go off against
FRU-Sim's, and, where it has one, the rewind carrying the player back to its Return. Each also
checks FRU-Sim's moved timeline against the host's times (within 0.15s, which includes the relay's
latency) and that every host cast FRU-Sim takes from its packets gets drawn. All share
`tools/anomech_host_test.gd`.
