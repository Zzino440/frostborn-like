class_name Ground
## Posare le cose sul terreno di Terrain3D (zone, base, nemici, ingressi): altezza della superficie vera, inclinazione sui
## pendii e quanto affondare un oggetto perché il bordo della base non resti sollevato. Mai `Terrain3DData.get_height`
## per posare: tra un vertice e l'altro interpola diverso dalla mesh e sbaglia fino a 0,6 m (docs/world.md → «Oggetti a
## terra sui dislivelli»). Prova: tools/godot/test_ground.gd → GROUND ok.

const MAX_SINK := 0.12            ## oggetti bassi: punti scartati se il terreno sotto è così curvo da doverli affondare di più
const MAX_SINK_UPRIGHT := 0.25    ## oggetti dritti (pini, rocce, ceppi): idem, sui punti più ripidi
const MAX_AIR := 0.14             ## tronchi stesi: punti scartati se sotto resta più aria di così (di meno la copre la lettiera)
const SOFT := 0.03                ## …e quanto premono nel suolo dove poggiano


## Altezza della superficie vera del terreno (quella disegnata e della collisione): ogni quadrato da 1 m è diviso in due
## triangoli lungo la diagonale (0,0)–(1,1) (provato col raycast sulla collisione). Passo dei vertici 1 m. NaN fuori dal terreno.
static func height(data: Terrain3DData, p: Vector3) -> float:
	var x0 := floorf(p.x)
	var z0 := floorf(p.z)
	var fx := p.x - x0
	var fz := p.z - z0
	var a := data.get_height(Vector3(x0, 0, z0))
	var e := data.get_height(Vector3(x0 + 1, 0, z0 + 1))
	if fx >= fz:
		var b := data.get_height(Vector3(x0 + 1, 0, z0))
		return a + (b - a) * fx + (e - b) * fz
	var c := data.get_height(Vector3(x0, 0, z0 + 1))
	return a + (c - a) * fz + (e - c) * fx


## Normale del terreno attorno a `p`, mediata su `span` m (così non salta tra un triangolo e l'altro).
static func normal(data: Terrain3DData, p: Vector3, span := 0.5) -> Vector3:
	var h := span * 0.5
	var dx := height(data, p + Vector3(h, 0, 0)) - height(data, p - Vector3(h, 0, 0))
	var dz := height(data, p + Vector3(0, 0, h)) - height(data, p - Vector3(0, 0, h))
	return Vector3(-dx, span, -dz).normalized()


## Rotazione di un oggetto basso posato sul terreno: girato di `yaw` e inclinato come la pendenza attorno a `p`.
static func lie(data: Terrain3DData, p: Vector3, yaw: float) -> Basis:
	return Basis(Quaternion(Vector3.UP, normal(data, p))) * Basis(Vector3.UP, yaw)


## Mette `node` a terra in `p` girato di `yaw` e scalato di `size`: basso (`flat`) inclinato come il terreno, altrimenti
## dritto; affondato di quanto sporge il bordo della base. False (e niente cambiato) se il punto è così ripido da doverlo
## affondare oltre `MAX_SINK`/`MAX_SINK_UPRIGHT`, a meno di `force` (oggetti già messi a mano, come nella base).
static func settle(node: Node3D, data: Terrain3DData, p: Vector3, yaw: float, size: float, flat: bool, force := false) -> bool:
	if &"under" in node:
		var laid := rest(data, p, yaw, size, node.under)
		if not force and laid[1] > MAX_AIR:
			return false
		node.transform = laid[0]
		return true
	var tilt := (lie(data, p, yaw) if flat else Basis(Vector3.UP, yaw)).scaled(Vector3.ONE * size)
	var sink := overhang_box(data, p, tilt, node) if flat else overhang(data, p, Vector3.UP, base_radius(node))
	if not force and sink > (MAX_SINK if flat else MAX_SINK_UPRIGHT):
		return false
	node.basis = tilt
	node.position = Vector3(p.x, height(data, p) - sink, p.z)
	return true


## Un tronco steso (fallen_log.gd) è rigido: poggia sulle due gobbe più alte ai lati del suo mezzo e scavalca gli avvallamenti.
## `under` = il suo profilo di sotto: x lungo il tronco, y quanto lì sta sopra il piano del modello. Torna la posa e l'aria
## che resta sotto nel punto peggiore.
static func rest(data: Terrain3DData, p: Vector3, yaw: float, size: float, under: PackedVector2Array) -> Array:
	var turn := Basis(Vector3.UP, yaw)
	var at := PackedVector3Array()       # lungo il tronco, il suolo lì, e quanto lì il tronco sta su da solo
	for i in under.size() - 1:
		var n := maxi(ceili((under[i + 1].x - under[i].x) / 0.2), 1)
		for k in n + int(i == under.size() - 2):
			var q := under[i].lerp(under[i + 1], float(k) / n) * size
			at.append(Vector3(q.x, height(data, p + turn.x * q.x), q.y))
	var y := -INF
	var slope := 0.0
	for a in at:
		for b in at:
			if a.x < 0.0 and b.x >= 0.0:
				var k := (b.y - b.z - a.y + a.z) / (b.x - a.x)
				if a.y - a.z - k * a.x > y:
					y = a.y - a.z - k * a.x
					slope = k
	var air := 0.0
	for q in at:
		air = maxf(air, y + slope * q.x - q.y)
	return [Transform3D((turn * Basis(Vector3.BACK, atan(slope))).scaled(Vector3.ONE * size), Vector3(p.x, y - SOFT, p.z)), air]


## Raggio della base di un oggetto dritto: la collisione a cilindro (tronco, roccia, ceppo), o `metadata/radius`.
static func base_radius(node: Node3D) -> float:
	var shape := node.get_node_or_null(^"Collision") as CollisionShape3D
	if shape and shape.shape is CylinderShape3D:
		return (shape.shape as CylinderShape3D).radius
	return node.get_meta(&"radius", 0.3)


## Di quanto il piano di base (normale `n`) di un oggetto largo `r` m sta sopra il terreno nel punto peggiore del bordo:
## sui terreni curvi l'inclinazione non basta, e lo si affonda di tanto.
static func overhang(data: Terrain3DData, p: Vector3, n: Vector3, r: float) -> float:
	var y0 := height(data, p)
	var out := 0.0
	for i in 8:
		var d := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0)) * r
		out = maxf(out, y0 - (n.x * d.x + n.z * d.z) / n.y - height(data, p + d))
	return out


## Come `overhang`, sull'impronta vera del modello (riquadro dei suoi mesh, girato con `basis`): per gli oggetti bassi,
## che non sono tondi (ossa, assi, rametti).
static func overhang_box(data: Terrain3DData, p: Vector3, basis: Basis, node: Node3D) -> float:
	var box := model_box(node)
	var y0 := height(data, p)
	var n := basis.y.normalized()
	var out := 0.0
	var nx := maxi(ceili(box.size.x / 0.2), 1)   # un punto ogni 0,2 m: ogni 0,5 m saltava gli avvallamenti (fino a 7 cm d'aria sotto)
	var nz := maxi(ceili(box.size.z / 0.2), 1)
	for i in nx + 1:
		for j in nz + 1:
			var d := basis * Vector3(lerpf(box.position.x, box.end.x, float(i) / nx), 0, lerpf(box.position.z, box.end.z, float(j) / nz))
			d.y = 0.0
			out = maxf(out, y0 - (n.x * d.x + n.z * d.z) / n.y - height(data, p + d))
	return out


## Riquadro dei mesh di `node` nello spazio di `node` (anche prima che sia nell'albero).
static func model_box(node: Node, xf := Transform3D.IDENTITY) -> AABB:
	var box := AABB()
	for c in node.get_children():
		if not c is Node3D:
			continue
		var cx: Transform3D = xf * (c as Node3D).transform
		var b := cx * (c as VisualInstance3D).get_aabb() if c is VisualInstance3D else AABB()
		var sub := model_box(c, cx)
		for part in [b, sub]:
			if part.size != Vector3.ZERO:
				box = part if box.size == Vector3.ZERO else box.merge(part)
	return box


## Rimette a terra le istanze salvate nei dati del terreno (felci). Va chiamata da chi cambia le altezze e poi salva
## (tools/godot/bake_*.gd): Terrain3D non le sposta da solo e restavano alle quote vecchie, sollevate o affondate.
static func settle_instances(terrain: Terrain3D) -> void:
	var saved := {}
	for region in terrain.data.get_regions_active():
		for mesh_id in region.instances:
			for cell in region.instances[mesh_id]:
				var list: Array = saved.get_or_add(mesh_id, [])
				for t: Transform3D in region.instances[mesh_id][cell][0]:
					t.origin += Vector3(region.location.x, 0, region.location.y) * region.region_size * terrain.vertex_spacing   # salvate relative alla regione
					t.origin.y = height(terrain.data, t.origin)
					list.append(t)
	for mesh_id in saved:
		var transforms: Array[Transform3D] = []
		transforms.assign(saved[mesh_id])
		terrain.instancer.clear_by_mesh(mesh_id)
		terrain.instancer.add_transforms(mesh_id, transforms, PackedColorArray(), true)
