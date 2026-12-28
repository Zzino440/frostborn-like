extends "res://tools/godot/test_barrow.gd"
## L'altra metà di test_barrow.gd: un PG-robot fa tre discese intere (le tre ali, le lastre, la porta ad anelli, il re, l'uscita) e sente il re
## avvicinarsi a ogni lastra.
## Uso: timeout 90 godot --headless --path . --script tools/godot/test_barrow_run.gd


func _checks(world: Node3D) -> void:
	await _whole_run(world, "hunter", 7)
	await _whole_run(world, "frost", 21)
	await _whole_run(world, "smith", 8)
	await _omens(world)
