class_name Interactable
extends LootContainer
## Qualcosa che si usa col pulsante contestuale e non è un contenitore: pietra runica, focolare, porta del tumulo, pira,
## fuocherello da riaccendere… Il PG si gira, si china (stesso gesto dei bauli) e poi arriva `used`.
## Come si usa: figlio (chiamato «Loot» da solo) del corpo dell'oggetto; il corpo entra nel gruppo `containers` da qui.
##   var use := Interactable.new(); use.icon = preload(…); body.add_child(use); use.used.connect(_on_used)
## `active` spento = il pulsante non lo offre più.

signal used(player: Node3D)

@export var icon: Texture2D                ## icona del pulsante contestuale (null = la mano)
@export var verb := ""                     ## una parola sotto il pulsante, dove l'icona non basta («Scendi»)
@export var direct := false                ## niente gesto di chi si china: il movimento lo fa chi risponde a `used` (sgabello)
@export var push := false                  ## mani avanti sul legno invece di chinarsi (porte)
@export var active := true:
	set(value):
		active = value
		_offer()


func _ready() -> void:
	_offer()


func _offer() -> void:
	if not is_inside_tree():
		return
	if active:
		get_parent().add_to_group(GROUP)
	else:
		get_parent().remove_from_group(GROUP)


## Lo chiama l'HUD quando il gesto è arrivato.
func use(player: Node3D) -> void:
	if active:
		used.emit(player)
