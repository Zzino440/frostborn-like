class_name BlowTrail
extends Node
## La scia dei colpi di un nemico (docs/combat.md → «Fruscio e scia dell'arma»): dietro l'arma se ne ha una in mano, se no tre
## graffi dietro la zampa o un soffio dietro il pugno, quello che corre di più (tutti e due se picchia a due mani). Come BlowSign
## guarda quanto manca al colpo: comincia WeaponTrail.BEFORE secondi prima, e un colpo annullato non la accende.

const WARM := Color(1.0, 0.63, 0.46)   ## mai il bianco dell'arma del PG: si vede di chi è il colpo
const CALM := Color(0.5, 0.5, 0.48)    ## si battono fra loro: non è un colpo per il PG
const HANDS: Array[StringName] = [&"LeftHand", &"RightHand"]
const PAWS: Array[StringName] = [&"frontToe.L", &"frontToe.R"]
const FIST := 0.34                     ## metri, su un nemico alto come un uomo
const CLAWS := 0.5
const BOTH := 0.6                      ## la seconda mano si vede se ha corso almeno tanto della prima

var _me: Enemy
var _skeleton: Skeleton3D
var _weapon: WeaponTrail
var _limbs: Array[WeaponTrail] = []
var _bones: Array[Node3D] = []
var _on := false


func _init(me: Enemy) -> void:
	_me = me
	_skeleton = me.find_children("*", "Skeleton3D", true, false)[0]
	me.add_child(self)


func _ready() -> void:
	set_process(false)


func watch() -> void:
	set_process(true)


func _process(_delta: float) -> void:
	var left := _me.blow_left()
	if left > WeaponTrail.BEFORE:
		_on = false
		if _me.state != Enemy.State.ATTACK:
			set_process(false)
	elif not _on:
		_on = true
		var move := _me.move_now()
		if not _me.data.ranged and (not move or (move.trail and not move.shape in [EnemyMoveData.Shape.PROJECTILE, EnemyMoveData.Shape.CHARGE])):
			strike(left)
	if _limbs.size() == 2:
		var roads := [_limbs[0].road(), _limbs[1].road()]
		_limbs[0].visible = roads[0] > roads[1] * BOTH
		_limbs[1].visible = roads[1] > roads[0] * BOTH


## L'arma, o la mano, arriva fra `left` secondi: per una carica lo dice Enemy, se finisce con un colpo (il Balzo).
func strike(left: float) -> void:
	var move := _me.move_now()
	var tint := CALM if not _me.after_player() else Telegraph.FROST if move and move.icy else WARM
	var hand := _skeleton.get_node_or_null(^"HandR")
	if hand and hand.get_child_count() > 0:
		if not _weapon:
			_weapon = WeaponTrail.new()
			add_child(_weapon)
		_weapon.follow(_skeleton, hand.get_child(0), left, tint)
		return
	if _limbs.is_empty():
		_reach_out()
	for i in _limbs.size():
		_limbs[i].follow(_skeleton, _bones[i], left, tint)


## Le due mani, o le due zampe davanti.
func _reach_out() -> void:
	var paws := _skeleton.find_bone(PAWS[0]) >= 0
	for bone in PAWS if paws else HANDS:
		var spot := BoneAttachment3D.new()
		spot.bone_name = bone
		_skeleton.add_child(spot)
		_bones.append(spot)
		var trail := WeaponTrail.new()
		trail.claws = paws or _me.claws
		trail.limb = (CLAWS if trail.claws else FIST) * maxf(_me.data.bar_height / BlowSign.MAN, 0.7)
		add_child(trail)
		_limbs.append(trail)
