extends Node3D
## Effetto di un colpo su un nodo risorsa (hit_fx_*.tscn): particelle una tantum che partono appena entra
## nella scena, verso chi colpisce (-z locale, ResourceNode lo orienta), poi la scena si toglie da sola.

func _ready() -> void:
	var longest := 0.0
	for c in get_children():
		if c is CPUParticles3D:
			c.emitting = true
			longest = maxf(longest, c.lifetime)
	await get_tree().create_timer(longest + 0.2).timeout
	queue_free()
