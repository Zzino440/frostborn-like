extends SceneTree
## Le texture dei modelli devono stare compresse nella memoria della scheda grafica: Godot lo fa da sé solo quando l'editor le vede
## in 3D, un import da riga di comando mai, e non avvisa (docs/optimization.md → «Texture dei vestiti compresse»). Quelle estratte
## da un .glb si riconoscono dalle mipmap.
##   timeout 60 godot --headless --path . --script tools/godot/test_textures.gd      → TEXTURES ok
## Si corregge nel suo .import: compress/mode=2 e detect_3d/compress_to=0 (una normale anche compress/normal_map=1), poi --import.

const FINE := ["res://assets/ui/", "res://assets/items/wear/seidr/",                    ## interfaccia, archivio…
	"res://assets/environment/props/runestone/prop_runestone_home_scrape_v01.png"]      ## …e una maschera piccola

var _whole := 0


func _initialize() -> void:
	_look("res://assets/")
	print("TEXTURES ok" if _whole == 0 else "TEXTURES: %d intere in memoria" % _whole)
	quit(1 if _whole else 0)


func _look(dir: String) -> void:
	for file in DirAccess.get_files_at(dir):
		var path := dir + file.trim_suffix(".import")
		var import := ConfigFile.new()
		if not file.ends_with(".import") or FINE.any(path.begins_with) or import.load(dir + file) != OK:
			continue
		if import.get_value("remap", "importer") == "texture" and import.get_value("params", "compress/mode") == 0 \
				and import.get_value("params", "mipmaps/generate") and import.get_value("params", "detect_3d/compress_to") != 0:
			_whole += 1
			print("NO  intera: ", path)
	for sub in DirAccess.get_directories_at(dir):
		_look(dir + sub + "/")
