# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Builds an art-only pack from a FRU-Sim release build's .pck, for running this source with
## ArtPack. A release pack can't be used as it is: what it holds takes priority over files on disk,
## so its own (older or newer) scripts and scenes would replace these. This one holds only res://
## assets/ and the imported files those load, plus, where a scene or resource here still refers to
## art at a path the release has since moved (1.8.0 moved FRU's art under assets/fru/), the pointer
## the release loads it through, at the old path.
##   godot --headless --path . res://tools/art_pack_build.tscn -- --release-pack=<fru-sim.pck>
##       [--out=<art pack, default fru-sim-art.pck beside the release>]
## Needs the Godot version the release was built with (or later): 1.8.0 is Godot 4.7.
extends Node

var release := ""
var out_path := ""
var by_name := {}   # file name -> [res:// paths of resources]
var files := {}     # res:// path in the art pack -> its bytes' source (res:// path, or a scratch file)


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--release-pack="):
			release = arg.trim_prefix("--release-pack=")
		elif arg.begins_with("--out="):
			out_path = arg.trim_prefix("--out=")
	if out_path == "" and release != "":
		out_path = release.get_base_dir().path_join("fru-sim-art.pck")
	if release == "" or not ProjectSettings.load_resource_pack(release, false):
		push_error("[art pack] Give --release-pack=<fru-sim.pck> from a release this Godot can read.")
		release = ""


func _ready() -> void:
	if release == "":
		get_tree().quit(1)
		return
	_take("res://assets/")
	_index("res://assets/")
	var models := _replace_models()
	var wanted := {}
	_references("res://scenes/", wanted)
	var aliases := 0
	var unfound := []
	for path in wanted:
		if not path.begins_with("res://assets/") or _resolves(path):
			continue
		var from := _match(path)
		if from == "":
			unfound.append(path)
		elif _alias(path, from):
			aliases += 1
	var packer := PCKPacker.new()
	if packer.pck_start(out_path) != OK:
		push_error("[art pack] Can't write %s." % out_path)
		get_tree().quit(1)
		return
	var scratch := OS.get_cache_dir().path_join("fru-sim-art-pack")
	DirAccess.make_dir_recursive_absolute(scratch)
	var n := 0
	for path in files:
		# PCKPacker reads from disk, and the release's files are only in its pack.
		var source := scratch.path_join("%d" % n)
		var f := FileAccess.open(source, FileAccess.WRITE)
		f.store_buffer(files[path] if files[path] is PackedByteArray else FileAccess.get_file_as_bytes(files[path]))
		f.close()
		packer.add_file(path, source)
		n += 1
	packer.flush()
	for i in n:
		DirAccess.remove_absolute(scratch.path_join("%d" % i))
	DirAccess.remove_absolute(scratch)
	print("[art pack] %s: %d files, %d of them pointers for moved art." % [out_path, n, aliases])
	for role in models:
		print("[art pack]   %s model: %s" % [role, models[role]])
	for path in unfound:
		print("[art pack]   not in the release: ", path)
	get_tree().quit(0)


# Everything under `dir` in the release, and the imported files its pointers name.
func _take(dir: String) -> void:
	for sub in DirAccess.get_directories_at(dir):
		_take(dir + sub + "/")
	for file in DirAccess.get_files_at(dir):
		var path := dir + file
		files[path] = path
		if file.ends_with(".import") or file.ends_with(".remap"):
			for target in _named_paths(FileAccess.get_file_as_string(path)):
				if target.begins_with("res://.godot/") and FileAccess.file_exists(target):
					files[target] = target


static func _named_paths(text: String) -> Array:
	var out := []
	var at := 0
	while true:
		at = text.find("\"res://", at)
		if at < 0:
			return out
		var end := text.find("\"", at + 1)
		out.append(text.substr(at + 1, end - at - 1))
		at = end + 1
	return out


func _resolves(path: String) -> bool:
	return files.has(path) or files.has(path + ".import") or files.has(path + ".remap") or FileAccess.file_exists(path)


func _index(dir: String) -> void:
	for entry in ResourceLoader.list_directory(dir):
		if entry.ends_with("/"):
			_index(dir + entry)
		else:
			if not by_name.has(entry):
				by_name[entry] = []
			by_name[entry].append(dir + entry)


# The res:// paths this source's scenes and resources refer to. Read from disk, not res://: with
# the release loaded, res:// gives the release's copies.
func _references(dir: String, out: Dictionary) -> void:
	var local := ProjectSettings.globalize_path(dir)
	for sub in DirAccess.get_directories_at(local):
		_references(dir + sub + "/", out)
	for file in DirAccess.get_files_at(local):
		if file.ends_with(".tscn") or file.ends_with(".tres"):
			for path in _named_paths(FileAccess.get_file_as_string(local.path_join(file))):
				out[path] = true


# The release has new player models; this source's party controller names its own, whose art the
# release no longer has. Each role's model here is pointed at the release's for the same role, by
# the two party controllers' model settings. Returns role setting -> "old -> new".
const PARTY_CONTROLLER := "res://scenes/common/controllers/party_controller.tscn"


func _replace_models() -> Dictionary:
	var ours := {}   # model setting -> scene path, from this source's file
	var text := FileAccess.get_file_as_string(ProjectSettings.globalize_path(PARTY_CONTROLLER))
	var ids := {}
	for line in text.split("\n"):
		if line.begins_with("[ext_resource") and line.contains("type=\"PackedScene\""):
			ids[_attribute(line, "id")] = _attribute(line, "path")
		elif line.contains("_model = ExtResource(\""):
			var id := line.get_slice("ExtResource(\"", 1).get_slice("\"", 0)
			ours[line.get_slice(" = ", 0).strip_edges()] = ids.get(id, "")
	var release_scene: PackedScene = load(PARTY_CONTROLLER)
	var state := release_scene.get_state()
	var out := {}
	for i in state.get_node_property_count(0):
		var setting := String(state.get_node_property_name(0, i))
		var model = state.get_node_property_value(0, i)
		if not (model is PackedScene) or not ours.has(setting) or ours[setting] == model.resource_path:
			continue
		var old_path: String = ours[setting]
		var new_path: String = model.resource_path
		_take_resource(new_path, {})
		var pointer := new_path + ".remap" if files.has(new_path + ".remap") else ""
		if pointer == "":
			continue
		files[old_path + ".remap"] = FileAccess.get_file_as_bytes(pointer)
		out[setting] = "%s -> %s (xiv_model %s)" % [old_path.get_file(), new_path.get_file(),
			model.instantiate().get_meta("xiv_model", false)]
	return out


static func _attribute(line: String, name: String) -> String:
	return line.get_slice(" " + name + "=\"", 1).get_slice("\"", 0)


# A resource of the release and all it loads: its pointer, the file that points to, its dependencies.
func _take_resource(path: String, seen: Dictionary) -> void:
	if seen.has(path):
		return
	seen[path] = true
	for suffix in [".remap", ".import"]:
		if FileAccess.file_exists(path + suffix):
			files[path + suffix] = path + suffix
			for target in _named_paths(FileAccess.get_file_as_string(path + suffix)):
				if FileAccess.file_exists(target):
					files[target] = target
	for dependency in ResourceLoader.get_dependencies(path):
		for part in dependency.split("::"):
			if part.begins_with("res://"):
				_take_resource(part, seen)


# The release's file of the same name, nearest the old path (most trailing folders in common).
func _match(path: String) -> String:
	var best := ""
	var best_score := -1
	var a := path.split("/")
	for candidate in by_name.get(path.get_file(), []):
		var b: PackedStringArray = candidate.split("/")
		var score := 0
		while score < mini(a.size(), b.size()) and a[a.size() - 1 - score] == b[b.size() - 1 - score]:
			score += 1
		if score > best_score:
			best = candidate
			best_score = score
	return best


func _alias(path: String, from: String) -> bool:
	for suffix in [".import", ".remap", ""]:
		if files.has(from + suffix):
			files[path + suffix] = FileAccess.get_file_as_bytes(from + suffix)
			return true
	return false
