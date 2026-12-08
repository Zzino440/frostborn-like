extends RefCounted
## Volume del corpo per le cotture e i controlli delle animazioni: per bacino, busto, collo e testa un ellissoide
## inscritto nei vertici della mesh legati a quell'osso (peso maggiore), nello spazio dell'osso.
## Serve a tenere mani e braccia fuori dal corpo senza fisica: si misura una volta sul modello, poi si interroga per posa.
const BONES := ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"]
const SHRINK := 0.85                 # l'ellissoide inscritto è più piccolo della scatola dei vertici

## osso → AABB dei suoi vertici, nello spazio dell'osso.
static func measure(model: Node3D, sk: Skeleton3D) -> Dictionary:
	var boxes := {}
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not mesh.skin:
			continue
		var bind_bone := {}
		for i in mesh.skin.get_bind_count():
			var name := mesh.skin.get_bind_name(i)
			bind_bone[i] = sk.find_bone(name) if name != &"" else mesh.skin.get_bind_bone(i)
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / verts.size()
			for v in verts.size():
				var best := 0
				for k in per:
					if weights[v * per + k] > weights[v * per + best]:
						best = k
				var bind := bones[v * per + best]
				var bone: int = bind_bone[bind]
				if String(sk.get_bone_name(bone)) in BONES:
					var p := mesh.skin.get_bind_pose(bind) * verts[v]
					boxes[bone] = (boxes[bone] as AABB).expand(p) if boxes.has(bone) else AABB(p, Vector3.ZERO)
	return boxes

## Quanto una sfera di quel raggio entra nel corpo nella posa attuale (m, ≤ 0 = fuori), la direzione per uscirne
## e l'osso toccato; punto e direzione nello spazio dello scheletro.
static func depth(sk: Skeleton3D, boxes: Dictionary, point: Vector3, radius: float) -> Array:
	var deepest := -INF
	var out := Vector3.ZERO
	var hit := -1
	for bone: int in boxes:
		var box: AABB = boxes[bone]
		var pose := sk.get_bone_global_pose(bone)
		var q := pose.affine_inverse() * point - box.get_center()
		var h := box.size / 2 * SHRINK
		var d := (1.0 - (q / h).length()) * minf(h.x, h.z) + radius
		if d > deepest:
			deepest = d
			out = (pose.basis * (q / (h * h))).normalized()
			hit = bone
	return [deepest, out, hit]
