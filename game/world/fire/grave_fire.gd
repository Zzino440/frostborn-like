class_name GraveFire
extends Fire
## Il fuoco azzurro che nelle saghe arde di notte sopra i tesori sepolti (docs/world.md → «Il fuoco»): sul nascondiglio e sul baule
## buono. Si alza quando fa buio, anche se il buio lo porta il branco, e muore quando qualcuno apre. Non scalda e non scotta.

const DARK := Vector2(0.62, 0.9)       ## `Ambience.dark` da cui si vede, e da cui è pieno
const LOOK_EVERY := 0.7
const SECONDS := 2.5                   ## per alzarsi o spegnersi
const GLOW := 0.8

var _level := 0.0
var _goal := 0.0
var _light := OmniLight3D.new()


func _init() -> void:
	super()
	wide = false
	size = Vector2(0.5, 1.15)
	color = Color(0.2, 0.55, 1.0)
	halo = 0.5
	sparks = 4


func _ready() -> void:
	super()
	_light.light_color = Color(0.42, 0.7, 1.0)
	_light.omni_range = 4.0
	_light.position.y = 0.7
	add_child(_light)
	_show(0.0)
	var clock := Timer.new()
	clock.wait_time = LOOK_EVERY
	clock.autostart = true
	clock.timeout.connect(_look)
	add_child(clock)


func _look() -> void:
	var sky := get_tree().get_first_node_in_group(&"ambience")
	var loot := LootContainer.of(get_parent())
	var goal := smoothstep(DARK.x, DARK.y, sky.dark) if sky and loot and not loot.opened else 0.0
	if not is_equal_approx(goal, _goal):
		_goal = goal
		create_tween().tween_method(_show, _level, goal, SECONDS).set_trans(Tween.TRANS_SINE)


func _show(level: float) -> void:
	_level = level
	burn(level)
	_light.visible = level > 0.01
	_light.light_energy = GLOW * level
