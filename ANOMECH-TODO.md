# AnoMech multiplayer: what's left

State as of 2026-11-28. See `ANOMECH.md` for how it works and how to run it.

## Where things stand

- **ffxiv-raidsimmer** (this repo, a fork of FRU-Sim, branch `master`, on top of
  FRU-Sim v1.7.0; not meant to go back upstream). Named so in `project.godot`,
  the Windows export's product name, the version it gives the host and its default player name;
  its settings are in `%APPDATA%\ffxiv-raidsimmer` (FRU-Sim's were in `FRU Sim Beta`, copied over
  once). The checkout folder is still `repos\fru-sim`. It
  joins AnoMech sessions as a peer; plays all seven of FRU-Sim's mechanics on the host's rolls and
  clock; runs from source on Godot 4.7 with the 1.8.0 release's art (`fru-sim-art.pck`, built
  locally beside the release in Downloads); lists the host's deaths; takes the host's knockbacks. Every headless check passes (one
  is flaky, below);
  Ultimate Relativity has been played windowed against the test host.
- **mekfork** (`c:\Users\patricia\repos\mekfork`, local branch `fru-sim-harness`, four commits):
  the test host (`ExternalPeerHost`).
- **Pushed** to the fork `trysha/ffxiv-raidsimmer` (remote `fork` here) as `master`, its
  default branch (`anomech-multiplayer` there is where it was developed). Its commits are authored with the GitHub no-reply address, which this repo now commits with;
  the local branch `backup/anomech-gmail` keeps the Gmail-authored originals (not to be pushed;
  delete once happy). The fork's `main` is upstream FRU-Sim v1.7.0, kept as it was. mekfork's
  `fru-sim-harness` is still local only.

## Next

- [x] **Keep the test tools.** The driver that runs the test host and a check together and the
      window capture are in `tools/` (`anomech_host_check.sh`, `anomech_capture_window.ps1`).
- [ ] **Play every mechanic in the game** against the test host, as Ultimate Relativity was:
      Light Rampant, Apocalypse, Darklit Dragonsong, Crystallize Time, Fulgent Blade, Paradise
      Regained and Polarizing Strikes. Look for drawing, timing and layout problems that headless
      checks can't see; actually move the character through each.
- [ ] **Play with a real AnoMech host**: someone hosting in the game, over
      `wss://starchild.astral.net`, with real latency; two or more humans; joining and leaving
      mid-run; the host changing mechanic between runs.

## Gaps in the client

- [x] **The host's knockbacks.** FRU-Sim takes the host's `knockback` and `push` for its own
      character, and its own are off on the host's runs (see ANOMECH.md for how they differed).
      The Knockback sheet rows are copied into `AnoMechNet.KNOCKBACK_ROWS`; a row not there isn't
      applied (logged with `--anomech-debug`).
- [ ] **The host's `follow`** (a forced chase, such as Confusion's), for when this goes beyond the
      seven FRU mechanics: none of them sends it, so it's ignored today. The message names a
      `TargetRole` (a seat) or a `TargetEnemy` (the host's actor id, which FRU-Sim would need to map
      to its own boss nodes) and a `Speed` in yalms/s; a null target releases the chase. While it
      holds, walk the player toward the target at that speed with input held, as AnoMech's
      `ForceFollow` does. Testing it needs a host scenario that sends one.
- [ ] **A flaky check:** `anomech_pr_test` seed 11 shows the first of its two Paradise Regained
      casts (40319) at 1.44–1.45s in every run, against FRU-Sim's 1.30 with a 0.15 tolerance, so
      it fails about half the time on rounding. The second shows at 1.34: the run clock seems
      ~0.1s ahead before the first ping corrects it. Look at the clock's start, not the tolerance.
- [ ] **Death in the scene.** The host's deaths are listed, but the character doesn't die or show
      it.
- [ ] **FRU-Sim's checks about yourself.** On the host's runs all of FRU-Sim's fail checks are
      off. The ones that only concern the player's own character could come back as a guide.
- [ ] **Light Rampant's Lightsteeped stacks** from the host (`fruP2LightRampantSteepedUpdate`) aren't
      used; FRU-Sim counts its own.
- [ ] **First run after joining** can still start late while the scenes are loading (~9s cold),
      when the host starts sooner than that after you're seated (the test host waits only 2s).
      FRU-Sim now opens the host's selected mechanic from the lobby as soon as it's loaded, so a
      host that takes its time is met on time; loading that scene before the others would help.
- [ ] **Strats FRU-Sim lacks:** the host's JP (Mana) AI in Ultimate Relativity and Crystallize
      Time has no FRU-Sim strat, so the dropdown keeps yours there; their fire and aero/ice
      splits then follow FRU-Sim's strat priority, not Mana's.
- [ ] **Known small differences:** Darklit's Hallowed Wings drawn 0.15s after the host decides it
      (drawn with the Dark Waters); a Crystallize Time head's second catch shows ~1 yalm off
      (probably packet arrival, unproven).
- [ ] **Joining.** There's a Multiplayer button and a status (your seat, server, session, waiting
      or in a run, and why it disconnected), and the panel's fields are labelled. Still missing:
      who holds the other seats, a seat that's taken being told apart from one not yet given,
      and FRU-Sim's strat settings sitting beside it unexplained.

## Engine and art

- [ ] **Decide on Godot 4.7.** The project runs on 4.7 but is still a 4.3 project; 4.7's `.uid`
      files are kept out of git locally (`.git/info/exclude`). Either upgrade it properly or keep
      4.3 and run on 4.7 only for the art.
- [ ] **Follow FRU-Sim 1.8.0.** The release moved its scenes and art (`scenes/fru/`,
      `assets/fru/`) and replaced the player models; its source isn't public. Rebase onto it if the
      author publishes it; until then the art pack's aliases bridge the gap.
- [ ] **Two pieces of art 1.8.0 lacks:** the boot splash, and one Wind-up Ryne texture (Darklit).

## Shipping

- [x] **Fork or upstream:** a fork, ffxiv-raidsimmer, a different though related tool.
- [ ] **Ask FRU-Sim's author** about the art and the 1.8.0 source, and tell them of the fork.
- [ ] **Licence.** File headers say GPL-3.0 but there's no LICENSE file, and some also say "All
      rights reserved". A fork that's distributed depends on it, so clear it with the author
      first; the art is game-derived.
- [ ] **Who it's for:** console players who can't run plugins, simming with PC players in AnoMech.
      Many won't have a Windows PC: a web build (FRU-Sim has a Web export preset; the relay is
      `wss://`, which a browser can open) or a Mac build would reach more of them. Check what the
      web export needs (the art pack, threads, the relay's origin check) before promising it.
      The join panel is their first sight of this, so the **Joining** gap above matters more.
- [x] **Build a release:** `tools/release_build.sh` (see ANOMECH.md), with the "ffxiv-raidsimmer
      Windows" preset; FRU-Sim's own three presets are left as they were. 0.1.0 built and run
      against the test host (Ultimate Relativity, textured as from source).
- [x] **Publish releases** on `trysha/ffxiv-raidsimmer`'s releases page, as FRU-Sim does:
      v0.1.0 is out as a pre-release. The zip carries the art, so the licence question above
      applies to every one.
- [ ] **Release size:** the zip is ~390 MB, the `.pck` 533 MB, mostly FRU-Sim's arena scenes
      (~36 MB each of embedded data, kept as text). Exporting them as binary needs the art on
      disk at export time (unpack the art pack into a scratch copy of the project first).
- [ ] **Version check.** FRU-Sim sends the host a build checksum of "unknown", which AnoMech lets
      through today; a future AnoMech could refuse it, or change the protocol.
- [x] **Push to `trysha/ffxiv-raidsimmer`**, with the GitHub no-reply address.
- [x] **The fork's front page:** `master` is its default branch, so visitors see this readme.
- [ ] **The test host** (mekfork `fru-sim-harness`): keep it local, or offer it to mekfork.

## Not covered

- AnoMech's Diamond Dust (FRU-Sim has no Diamond Dust), and every non-FRU scenario: FRU-Sim only
  shows positions there.

## Elsewhere (mekfork)

- [ ] Upstream PRs #82 and #83 (from brickseverywherestudios to anomek/AnoMech) are open; their
      descriptions render lists as code blocks.
- [ ] `origin/sync-upstream` still lists a stale `peerDispelled` in `RelayWire.cs` and the
      `ProtocolTests.cs` peer types; remove it.
