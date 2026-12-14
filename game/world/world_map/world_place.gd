class_name WorldPlace
extends Node3D
## Un luogo sul plastico della mappa del mondo: posizione e modellino messi a mano nella scena, dati in `place`.
## Il nome galleggia sopra il modellino.

@export var place: PlaceData
@export var label_height := 2.4


func _ready() -> void:
	var label := Label3D.new()
	label.text = place.title
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = 0.0012
	label.font_size = 34
	label.outline_size = 10
	label.modulate = Color(0.95, 0.93, 0.89)
	label.outline_modulate = Color(0.03, 0.035, 0.045, 0.85)
	label.position.y = label_height
	add_child(label)
