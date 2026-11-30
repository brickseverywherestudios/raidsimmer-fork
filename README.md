# ffxiv-raidsimmer

For FFXIV players on console, who can't run plugins: practise FRU's mechanics together with friends
who run the in-game sim, [AnoMech](https://github.com/anomek/AnoMech), on PC. One of them hosts a
multiplayer session in AnoMech; you join it here, take a seat in their party, and play the same
pulls at the same time: the same debuffs, towers and hits, decided by the host, with everyone where
they really are. ffxiv-raidsimmer runs on a computer beside your console, not on the console.

It's a fork of [FRU-Sim](https://github.com/WCGH/FRU-Sim) by WCGH, a solo sim of the same
mechanics, gone its own way: it plays FRU-Sim's mechanics on the AnoMech host's rolls and clock
(see [ANOMECH.md](ANOMECH.md)). It's a separate tool, not meant to be merged back into FRU-Sim;
questions about this fork belong here, not with FRU-Sim's author.
It keeps its settings apart from FRU-Sim's (in `%APPDATA%\ffxiv-raidsimmer`), so both can be
installed side by side.

### Getting it

It runs on Windows. Download the latest zip from this repository's
[releases](https://github.com/trysha/ffxiv-raidsimmer/releases), unzip it anywhere, and run
`ffxiv-raidsimmer.exe`. Keep the three files together: `ffxiv-raidsimmer-art.pck` holds the art.

### Simming with your group

1. Someone on PC hosts a multiplayer session in AnoMech and tells you its code.
2. In ffxiv-raidsimmer, click **Multiplayer** at the top of the screen (or press F9). Enter that
   code, a display name (what the AnoMech players will see for you) and the role you're
   playing, then **Join**. You can change your display name later, even while seated. Leave the server as it is unless
   your host uses another.
3. Under the button you'll see your role, the server and the session. Wait there: when the host
   starts a mechanic, it opens here too, in your role, and you play it with them.

To run it from source, see "Running from source with a release's art" in ANOMECH.md.

FRU-Sim's own readme follows.

---

## FRU-Sim

This is a solo/offline sim for FRU. It is currently in development and has modules for Light Rampant, Ultimate Relativity, Sextuple Apocalypse, Darklit Dragonsong, Crystallize Time and Phase 5.

If you have any questions, feel free to join us on [Discord](https://discord.gg/P9adFHADrX).


### Instructions
To download the sim, head to the ⁠[releases](https://github.com/WCGH/FRU-Sim/releases) page and download the latest zip file. Unzip and run fru_sim.exe.


### Known Issues:
- The sim may not run on some laptop or Intel GPU's. Let me know if this is the case for you and I can send you a version that may work.
- Characters sometimes get stuck running in place.
- Crystallize Time: bots will sometimes get hit by waves or fail to find their soaks.
- UI Elements can get pushed off screen when changing window sizes/resolutions (Use Reset UI button).
