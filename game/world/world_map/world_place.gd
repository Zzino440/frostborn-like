class_name WorldPlace
extends Node3D
## Un luogo sul plastico della mappa del mondo: posizione e modellino messi a mano nella scena, dati in `place`.
## Il nome galleggia sopra il modellino, nel colore della difficoltà; le zone hanno uno stendardo dello stesso colore,
## quelle non ancora costruite «In arrivo» sotto il nome.

@export var place: PlaceData
@export var label_height := 2.4
@export var banner_offset := Vector3(1.8, 0, 0.8)   ## dove sta lo stendardo rispetto al centro del luogo


func _ready() -> void:
	var label := _label(place.title, 34, place.color())
	label.position.y = label_height
	add_child(label)
	if not place.is_open():
		var soon := _label("In arrivo", 22, Color(0.66, 0.71, 0.72))
		soon.position.y = label_height
		soon.offset.y = -34   # sotto il nome (pixel, con fixed_size)
		add_child(soon)
	if place.difficulty != PlaceData.Difficulty.NONE:
		_make_banner()


func _label(text: String, size: int, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = 0.0012
	label.font_size = size
	label.outline_size = 10
	label.modulate = color
	label.outline_modulate = Color(0.03, 0.035, 0.045, 0.85)
	return label


## Stendardo: palo di legno scuro con drappo del colore della difficoltà e una punta.
func _make_banner() -> void:
	var banner := Node3D.new()
	banner.position = banner_offset
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.22, 0.16, 0.11)
	var pole := MeshInstance3D.new()
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.07
	pole_mesh.bottom_radius = 0.08
	pole_mesh.height = 3.2
	pole_mesh.material = wood
	pole.mesh = pole_mesh
	pole.position.y = 1.6
	banner.add_child(pole)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = place.color()
	cloth.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED   # il colore si legge uguale con ogni luce
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var flag := MeshInstance3D.new()
	var flag_mesh := PrismMesh.new()   # drappo a coda di rondine semplice: un triangolo che pende dal palo
	flag_mesh.size = Vector3(1.1, 1.5, 0.05)
	flag_mesh.left_to_right = 0.0
	flag_mesh.material = cloth
	flag.mesh = flag_mesh
	flag.rotation_degrees.z = -90.0
	flag.position = Vector3(0.75, 2.6, 0)
	banner.add_child(flag)
	add_child(banner)
