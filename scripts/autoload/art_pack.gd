# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Fills in FRU-Sim's art from a release build's .pck when running from source, whose repository
## doesn't carry assets/. The pack only adds files the project lacks: its own scripts and scenes
## always win. Give the pack once with --art-pack=<path to fru-sim.pck> (or FRU_SIM_ART_PACK); it is
## remembered in user://art_pack.cfg. A release build takes RELEASE_PACK beside its executable
## first. The first autoload, so the art is there before anything loads.
extends Node

const SETTINGS := "user://art_pack.cfg"
# What tools/release_build.sh names the art pack it puts beside ffxiv-raidsimmer.exe.
const RELEASE_PACK := "ffxiv-raidsimmer-art.pck"


func _init() -> void:
	var path := _pack_path()
	if path == "":
		return
	if not FileAccess.file_exists(path):
		push_warning("[ArtPack] No pack at %s." % path)
		return
	if ProjectSettings.load_resource_pack(path, false):
		print("[ArtPack] Art from ", path)
	else:
		push_warning("[ArtPack] Couldn't load %s." % path)


func _pack_path() -> String:
	var settings := ConfigFile.new()
	settings.load(SETTINGS)
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with("--art-pack="):
			var given := arg.trim_prefix("--art-pack=")
			settings.set_value("art", "pack", given)
			settings.save(SETTINGS)
			return given
	if OS.has_environment("FRU_SIM_ART_PACK"):
		return OS.get_environment("FRU_SIM_ART_PACK")
	if OS.has_feature("template"):
		var beside := OS.get_executable_path().get_base_dir().path_join(RELEASE_PACK)
		if FileAccess.file_exists(beside):
			return beside
	return settings.get_value("art", "pack", "")
