# AnoMech multiplayer: what's left

State as of 2026-11-28. See `ANOMECH.md` for how it works and how to run it.

## Where things stand

- **FRU-Sim** (this repo, local branch `anomech-multiplayer`, six commits on top of v1.7.0):
  joins AnoMech sessions as a peer; plays all seven of FRU-Sim's mechanics on the host's rolls and
  clock; runs from source on Godot 4.7 with the 1.8.0 release's art (`fru-sim-art.pck`, built
  locally beside the release in Downloads); lists the host's deaths. Every headless check passes;
  Ultimate Relativity has been played windowed against the test host.
- **mekfork** (`c:\Users\patricia\repos\mekfork`, local branch `fru-sim-harness`, four commits):
  the test host (`ExternalPeerHost`).
- **Nothing is pushed.** The fork `trysha/ffxiv-raidsimmer` exists on GitHub (remote `fork` here)
  but holds only upstream FRU-Sim.

## Next

- [ ] **Keep the test tools.** The driver that runs the test host and a check together
      (`run_fb.sh`) and the window capture (`capture_window.ps1`) live only in the session's
      scratch folder, which can be cleared. Move them into `tools/`.
- [ ] **Play every mechanic in the game** against the test host, as Ultimate Relativity was:
      Light Rampant, Apocalypse, Darklit Dragonsong, Crystallize Time, Fulgent Blade, Paradise
      Regained and Polarizing Strikes. Look for drawing, timing and layout problems that headless
      checks can't see; actually move the character through each.
- [ ] **Play with a real AnoMech host**: someone hosting in the game, over
      `wss://starchild.astral.net`, with real latency; two or more humans; joining and leaving
      mid-run; the host changing mechanic between runs.

## Gaps in the client

- [ ] **The host's knockbacks.** FRU-Sim ignores the host's `knockback`, `push` and `follow`
      messages for its own character and does its own (Crystallize Time's aero and Hallowed Wings,
      Apocalypse's Darkest Dance). Check how far apart they land; take the host's where they differ.
- [ ] **Death in the scene.** The host's deaths are listed, but the character doesn't die or show
      it.
- [ ] **FRU-Sim's checks about yourself.** On the host's runs all of FRU-Sim's fail checks are
      off. The ones that only concern the player's own character could come back as a guide.
- [ ] **Light Rampant's Lightsteeped stacks** from the host (`fruP2LightRampantSteepedUpdate`) aren't
      used; FRU-Sim counts its own.
- [ ] **First run after joining** starts up to ~2.3s late while the scenes are still loading
      (later runs are on time). Could load the host's selected mechanic first, if its
      `ScenarioIndex` can be told from the lobby reliably.
- [ ] **Known small differences:** Darklit's Hallowed Wings drawn 0.15s after the host decides it
      (drawn with the Dark Waters); a Crystallize Time head's second catch shows ~1 yalm off
      (probably packet arrival, unproven).
- [ ] **Joining.** The F9 panel is minimal: no view of who holds which seat, little feedback when
      something fails. FRU-Sim's role select and strat settings sit beside it unexplained.

## Engine and art

- [ ] **Decide on Godot 4.7.** The project runs on 4.7 but is still a 4.3 project; 4.7's `.uid`
      files are kept out of git locally (`.git/info/exclude`). Either upgrade it properly or keep
      4.3 and run on 4.7 only for the art.
- [ ] **Follow FRU-Sim 1.8.0.** The release moved its scenes and art (`scenes/fru/`,
      `assets/fru/`) and replaced the player models; its source isn't public. Rebase onto it if the
      author publishes it; until then the art pack's aliases bridge the gap.
- [ ] **Two pieces of art 1.8.0 lacks:** the boot splash, and one Wind-up Ryne texture (Darklit).

## Shipping

- [ ] **Ask FRU-Sim's author** about the art, the 1.8.0 source, and whether they'd take this
      upstream or prefer a fork.
- [ ] **Licence.** File headers say GPL-3.0 but there's no LICENSE file, and some also say "All
      rights reserved". Clear it with the author before distributing; the art is game-derived.
- [ ] **Build a release**: Godot 4.7 export templates, an export with the art (only once the above
      is clear).
- [ ] **Version check.** FRU-Sim sends the host a build checksum of "unknown", which AnoMech lets
      through today; a future AnoMech could refuse it, or change the protocol.
- [ ] **Push to `trysha/ffxiv-raidsimmer`.** Decide first whether the commits keep the Gmail address
      or get the GitHub no-reply one (they're local, so rewriting is safe now).
- [ ] **The test host** (mekfork `fru-sim-harness`): keep it local, or offer it to mekfork.

## Not covered

- AnoMech's Diamond Dust (FRU-Sim has no Diamond Dust), and every non-FRU scenario: FRU-Sim only
  shows positions there.

## Elsewhere (mekfork)

- [ ] Upstream PRs #82 and #83 (from brickseverywherestudios to anomek/AnoMech) are open; their
      descriptions render lists as code blocks.
- [ ] `origin/sync-upstream` still lists a stale `peerDispelled` in `RelayWire.cs` and the
      `ProtocolTests.cs` peer types; remove it.
