# Controllo di corpo e vestiti: il corpo sotto i capi non deve vedersi.
#   Godot_..._console.exe --headless --path . --script tools/godot/check_character.gd
# Esce con 1 e una riga `CHECK ERRORE` per problema; `CHECK ok` se è tutto a posto. Da lanciare dopo aver toccato un
# corpo, un capo o i loro .tres, e prima di ogni commit che li contiene (CLAUDE.md → "Editor Godot aperto").
#  1. ogni corpo (`*_profile.tres`) ha le 9 mesh `body_<regione>` col nome esatto (un export con `body_feet.001` non
#     viene trovato da CharacterModel.set_wear e resta visibile sotto i vestiti);
#  2. ogni capo con modello nasconde le parti del suo slot (`ItemData.hides`: l'editor, risalvando una copia vecchia,
#     le aveva tolte) e nomina solo regioni che esistono.
extends SceneTree

const BODIES := "res://assets/characters"
const WEAR := "res://data/items/wear"
const REGIONS := ["head", "torso", "upperarm", "forearm", "hands", "pelvis", "thigh", "shin", "feet"]
## Zone dei vestiti (mesh `wear_part_<zona>`, tools/blender/split_wear.py) che un capo sopra spegne.
const ZONES := ["sleeve_end", "leg_end", "waist", "hips"]
## Parti che un capo con modello deve nascondere per forza, per slot (ItemData.Slot). Testa: i capelli ("hair",
## deciso con l'utente il 2026-12-11: sotto la cuffia uscivano); mani e schiena: nessuna (viso e dita restano fuori).
## Un capo che ne copre di più le aggiunge nel suo .tres.
const MUST_HIDE := {0: ["hair"], 1: ["torso", "waist"], 2: ["sleeve_end"], 3: ["pelvis", "thigh", "shin"], 4: ["feet", "leg_end"]}

var _errors := 0


func _initialize() -> void:
	for path in _files(BODIES, "_profile.tres"):
		var profile := load(path) as BodyProfile
		var model: Node = profile.scene.instantiate() if profile and profile.scene else null
		if model == null:
			_fail("%s: corpo senza modello" % path)
			continue
		for region: String in REGIONS:
			if model.find_child("body_" + region, true, false) == null:
				var near := model.find_child("body_" + region + "*", true, false)
				_fail("%s: manca la mesh body_%s%s" % [profile.scene.resource_path.get_file(), region,
					" (c'è %s: nome sbagliato nell'export)" % near.name if near else ""])
		model.free()
	for path in _files(WEAR, ".tres"):
		var item := load(path) as ItemData
		if item == null or item.wear_male == null:
			continue
		for region in item.hides:
			if not region in REGIONS and not region in ZONES and region != "hair":
				_fail("%s: hides nomina «%s», che non è una parte del corpo né una zona dei vestiti" % [path.get_file(), region])
		for region: String in MUST_HIDE.get(item.slot, []):
			if not region in item.hides:
				_fail("%s: hides non contiene «%s» (sotto il capo si vedrebbe il corpo)" % [path.get_file(), region])
	if _errors == 0:
		print("CHECK ok: corpi e capi a posto")
	quit(1 if _errors else 0)


func _fail(text: String) -> void:
	_errors += 1
	print("CHECK ERRORE ", text)


func _files(dir: String, suffix: String) -> PackedStringArray:
	var found := PackedStringArray()
	for name in DirAccess.get_files_at(dir):
		if name.ends_with(suffix):
			found.append(dir.path_join(name))
	for sub in DirAccess.get_directories_at(dir):
		found.append_array(_files(dir.path_join(sub), suffix))
	return found
