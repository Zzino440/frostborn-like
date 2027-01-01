class_name BodyProfile
extends Resource
## Un corpo e la sua taratura: tutto ciò che cambia da un corpo all'altro sta qui, un .tres accanto al modello del corpo.
## Le regole che usano questi numeri sono in CharacterModel, la spiegazione in docs/character.md → "Taratura del corpo".

@export var scene: PackedScene         ## modello importato col retarget sul profilo umanoide di Godot
@export var female := false            ## quale mesh dei vestiti indossa (ItemData.wear_male / wear_female)
@export var underwear: ItemData        ## cosa porta quando nel suo slot non c'è niente (brache di lino): il PG non è mai nudo
## Testa più grande o più piccola del modello: scala dell'osso Head, così capelli, barba, elmi e barba dipinta la seguono.
@export var head_scale := 1.0

@export_group("Animazioni di base")
## Fermo, camminata e corsa (tools/godot/bake_locomotion.gd) e variazioni del fermo, suonate ogni tanto sopra `idle`
## (tools/godot/bake_idle.gd). Stanno qui perché un altro corpo (femminile, NPC) ha le sue.
@export var idle: Animation
@export var walk: Animation
@export var run: Animation
@export var idle_fidgets: Array[Animation] = []
@export var grip_hands: Animation      ## dita chiuse sul manico (tools/godot/bake_pose.gd)
## Colpo subito (suonato su busto, testa e braccia) e morte (resta sull'ultimo fotogramma): tools/godot/bake_clip.gd.
## null = il corpo non reagisce.
@export var hit: Animation
@export var death: Animation
## Un colpo pesante che lo sposta (tools/godot/bake_king_clips.gd → `human`): preso da davanti scivola indietro, da dietro inciampa in
## avanti. Suonati su bacino, gambe, busto e testa: le braccia restano sull'arma, qualunque sia.
@export var reel: Animation
@export var reel_on: Animation

@export_group("Passi")
@export var walk_speed := 2.0          ## m/s a cui la camminata non scivola (tools/godot/bake_gait.gd)
@export var jog_speed := 3.4           ## m/s a cui la corsa non scivola (tools/godot/bake_gait.gd)

@export_group("Presa")
## Osso a cui si aggancia l'oggetto in mano. I corpi sullo scheletro dei pacchetti "Human …" hanno l'osso B-handProp.R,
## animato dalle clip di lavoro (l'attrezzo scorre nella mano): lì grip_center è zero e grip_tilt_deg 90
## (manico lungo +Y dell'osso, lato che colpisce verso le dita).
@export var hand_bone := &"RightHand"
## Centro del pugno chiuso nello spazio dell'osso RightHand (+Y dita, +X dal mignolo all'indice, +Z palmo):
## si misura dalle articolazioni delle dita nella posa di presa (centro dell'anello che formano).
@export var grip_center := Vector3.ZERO
## Inclinazione della linea mignolo→indice verso le dita (gradi): il manico segue questa linea.
@export var grip_tilt_deg := 0.0
@export var grip_closed_diameter := 0.04   ## manico (m) che il pugno chiuso stringe esattamente
@export var grip_open_diameter := 0.10     ## manico (m) per cui la mano resta del tutto aperta
## Mano diversa da quella delle clip (tools/blender/fit_body_to_humanpack.py → proportions_from_body): le posizioni
## di B-handProp nelle clip si scalano di questo valore (scala della mano / scala del bacino, perché Godot le moltiplica
## già per motion_scale), così l'attrezzo resta nel pugno.
@export var hand_scale := 1.0

@export_group("Due mani")
## Fermo, camminata e corsa con un'arma a due mani: davanti al corpo, con le due mani sul manico, da dove partono e tornano i
## colpi (tools/godot/bake_carry_weapon.gd). Stesse gambe e durate di quelle qui sopra. null = la porta come gli attrezzi.
@export var weapon_idle: Animation
@export var weapon_walk: Animation
@export var weapon_run: Animation
## Come porta gli attrezzi a due mani mentre si muove: in spalla con la destra (posa di spalla e braccio destro, sopra la
## locomozione). Non si disegna a mano: la cuoce tools/godot/bake_carry_two_handed.gd con l'IK, una volta per corpo.
@export var carry_two_handed: Animation
## Come porta l'arco: spalla, braccio e mano sinistri fermi accanto al fianco (tools/godot/bake_bow.gd).
@export var carry_bow: Animation
## Fermo, camminata e corsa col bastone del mago nella destra: il puntale a terra da fermo e a ogni passo, sollevato in corsa
## (tools/godot/bake_staff.gd). Cambia solo il braccio destro. null = lo porta come le altre armi a una mano.
@export var staff_idle: Animation
@export var staff_walk: Animation
@export var staff_run: Animation


## Punto di presa della mano destra nello spazio dell'osso RightHand: +Y lungo il manico verso la testa (linea mignolo→indice),
## +X verso il lato che colpisce (la direzione delle dita). Gli oggetti vi allineano il loro punto "Grip".
func hand_socket() -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, deg_to_rad(grip_tilt_deg)) * Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)),
		grip_center)
