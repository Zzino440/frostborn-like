extends SceneTree
## Rifà le animazioni cotte del personaggio dalle ricette di tools/animations.json, lanciando per ognuna lo script di
## cottura che c'era già (bake_locomotion, bake_idle, bake_pose, bake_work_clip, bake_pickup…) con i valori della ricetta.
## Prima controlla le sorgenti .glb (fuori da git): quelle che mancano le rigenera dal .fbx del pacchetto in HUMAN PACK/
## (tools/blender/fbx_anim_to_glb.py in Blender, poi import di Godot). Stampa le misure di ogni cottura.
## Il file .tres riscritto tiene lo stesso uid di prima (gli script di cottura lo perdono).
##
## Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/bake_all.gd -- [nome…] [--rigenera]
##   nome…       solo queste cotture (campo "nome" della ricetta); senza, tutte quelle non disattivate
##   --rigenera  rifà dal .fbx anche le sorgenti che ci sono già (quelle delle cotture scelte)
const RECIPES := "res://tools/animations.json"
const SOURCES := "res://playground/sandbox/anim_candidates/"
const FBX_TO_GLB := "res://tools/blender/fbx_anim_to_glb.py"
const BONE_MAP := "res://assets/characters/human/animations/humanpack_bone_map.tres"


func _init() -> void:
	var recipes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RECIPES))
	var args := Array(OS.get_cmdline_user_args())
	var regenerate := args.has("--rigenera")
	var names := args.filter(func(a: String) -> bool: return not a.begins_with("--"))
	var bakes: Array = recipes.cotture.filter(func(b: Dictionary) -> bool: return names.is_empty() or names.has(b.nome))
	if bakes.is_empty():
		printerr("Nessuna cottura con questo nome: ", names)
		quit(1)
		return

	# Sorgenti: rigenera quelle che mancano (o tutte con --rigenera), poi un solo import di Godot.
	var made := 0
	for bake: Dictionary in bakes:
		if bake.has("disattiva"):
			continue
		for source: String in bake.sorgenti:
			var path := SOURCES + source
			if FileAccess.file_exists(path) and not regenerate:
				continue
			var info: Dictionary = recipes.sorgenti.get(path, {})
			if info.has("a_mano"):
				if not FileAccess.file_exists(path):
					printerr("Manca %s e non si rigenera da sola: %s" % [path, info.a_mano])
					quit(1)
					return
				continue
			if not info.has("fbx"):
				printerr("Manca %s e non ha la ricetta in %s" % [path, RECIPES])
				quit(1)
				return
			if not _make_glb(recipes, path, info):
				quit(1)
				return
			made += 1
	if made > 0 and _run(["--import"], "IMPORT") != 0:
		quit(1)
		return

	for bake: Dictionary in bakes:
		if bake.has("disattiva"):
			print("SALTO %s: %s" % [bake.nome, bake.disattiva])
			continue
		var outputs: Array = bake.get("uscite", [bake.get("uscita", "")])
		var uids := outputs.map(func(p: String) -> int: return ResourceLoader.get_resource_uid(p))
		print("== %s (%s)" % [bake.nome, bake.script])
		if _run(["--script", "res://tools/godot/" + bake.script, "--"] + _script_args(bake), "") != 0:
			printerr("Cottura %s fallita" % bake.nome)
			quit(1)
			return
		for i in outputs.size():
			if uids[i] != ResourceUID.INVALID_ID:
				ResourceSaver.set_uid(outputs[i], uids[i])
	quit()


## Argomenti di ogni script, nell'ordine in cui li legge.
func _script_args(bake: Dictionary) -> Array:
	match bake.script:
		"bake_locomotion.gd", "bake_gait.gd", "bake_carry_two_handed.gd", "bake_carry_weapon.gd", "bake_staff.gd":
			return [bake.profilo]
		"bake_idle.gd", "bake_bow.gd", "bake_staff_clips.gd":
			return []
		"bake_pose.gd":
			return [bake.sorgente, bake.uscita] + bake.ossa
		"bake_work_clip.gd":
			var cycle: String = bake.ciclo
			if bake.has("ciclo_fuso_con"):
				cycle = "%s~%s~%s" % [bake.ciclo, bake.ciclo_fuso_con, bake.fusione]
			return [bake.uscita, bake.attrezzo, bake.inizio, cycle, bake.fine,
				str(bake.get("rotazione_gradi", 0)), str(bake.get("velocita_estremi", 1)), str(bake.get("velocita_ciclo", 1))]
		"bake_clip.gd":
			return [bake.uscita] + bake.sorgenti
		"bake_attack_clip.gd":
			return [bake.uscita, bake.arma] + bake.sorgenti + (["sul_manico"] if bake.get("sul_manico", false) else [])
		"bake_two_handed_gesture.gd":
			return [bake.profilo, bake.gesto, bake.uscita]
		"bake_shouts.gd":
			return [bake.profilo] + bake.sorgenti + bake.uscite
		"bake_pickup.gd":
			return [bake.uscita, str(bake.durata_s)] + (["sinistra"] if bake.get("sinistra", false) else [])
	push_error("Script senza argomenti noti: " + bake.script)
	return []


## Estrae il .fbx dallo zip del pacchetto, lo converte in .glb con Blender e, se manca, scrive il .import col retarget.
func _make_glb(recipes: Dictionary, path: String, info: Dictionary) -> bool:
	var zip := ZIPReader.new()
	if zip.open(ProjectSettings.globalize_path(recipes.pacchetti + info.zip)) != OK or not zip.file_exists(info.fbx):
		printerr("Non trovo %s in %s" % [info.fbx, info.zip])
		return false
	DirAccess.make_dir_recursive_absolute("user://bake_fbx")
	var fbx := ProjectSettings.globalize_path("user://bake_fbx/" + path.get_file().get_basename() + ".fbx")
	FileAccess.open(fbx, FileAccess.WRITE).store_buffer(zip.read_file(info.fbx))
	zip.close()
	var blender_args := ["--background", "--factory-startup", "--python", ProjectSettings.globalize_path(FBX_TO_GLB), "--",
		fbx, ProjectSettings.globalize_path(path), path.get_file().get_basename()]
	if info.has("sinistra_max_m"):
		blender_args.append(str(info.sinistra_max_m))
	var output := []
	var code := OS.execute(recipes.blender, blender_args, output, true)
	DirAccess.remove_absolute(fbx)
	for line: String in "\n".join(output).split("\n"):
		if line.begins_with("FBX_GLB") or line.begins_with("LEFT_HAND") or line.contains("Error"):
			print("  ", line)
	if code != 0 or not FileAccess.file_exists(path):
		printerr("Blender non ha creato ", path)
		return false
	if not FileAccess.file_exists(path + ".import"):
		var settings := FileAccess.open(path + ".import", FileAccess.WRITE)
		settings.store_string("""[remap]

importer="animation_library"
importer_version=1
type="AnimationLibrary"

[deps]

source_file="%s"

[params]

animation/import=true
animation/fps=%d
animation/trimming=false
animation/remove_immutable_tracks=%s
_subresources={
"nodes": {
"PATH:%s/Skeleton3D": {
"retarget/bone_map": Resource("%s")
}
}
}
""" % [path, info.get("fps", 30), "false" if info.get("tracce_ferme", false) else "true", info.get("scheletro", "Armature"), BONE_MAP])
	return true


## Lancia un'altra istanza di Godot sul progetto e ne stampa le righe utili (non il rumore di Terrain3D).
func _run(godot_args: Array, tag: String) -> int:
	var output := []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://")] + godot_args, output, true)
	for line: String in "\n".join(output).split("\n"):
		if line.strip_edges().is_empty() or line.begins_with("Godot Engine") or line.contains("Terrain3D") or line.begins_with("   at:") \
				or line.contains("at exit") or line.contains("Leaked instance") or (tag != "" and not line.contains("ERROR")):
			continue   # rumore: Terrain3D, oggetti non liberati a fine cottura, avanzamento dell'import
		print("  ", line)
	if code != 0:
		printerr("%s: Godot è uscito con codice %d" % [tag, code])
	return code
