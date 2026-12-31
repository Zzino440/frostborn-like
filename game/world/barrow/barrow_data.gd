class_name BarrowData
extends Resource
## Cosa cambia da un tumulo all'altro (docs/dungeon.md → «I re»): chi lo abita, quali stanze pesca, cosa c'è nel baule del re.
## Uno per tumulo in `data/barrows/`; la mappa (`game/world/barrow/barrow_<nome>.tscn`) porta il suo.

enum Vein { MELT, ICE, ROOT, STEPS }           ## metallo fuso, ghiaccio, radici, orme di chi è sceso prima

@export var place := &""                       ## id del luogo (PlaceData.id): sigilli, porta aperta, re
@export var king: PackedScene
@export var king_coffin := Vector3(1.3, 1.05, 1.25)   ## quante volte il sarcofago delle cripte: i signori sono alti 2,7 m e larghi più di uno, lì non ci stanno
@export var tale := &""                        ## come si chiama il re nelle scene delle stanze (`BarrowTale.TALES`: king_<nome>, court_<nome>)
@export_group("Stanze")
@export var deck: Array[PackedScene] = []      ## da qui se ne pescano `rooms`, mai due uguali
@export var rooms := 4                         ## da tre in su stanno attorno alla sala di mezzo (BarrowCross), meno sono in fila
@export var signature: PackedScene             ## la stanza che c'è solo qui, sempre: prende il posto dell'ultima pescata, in fondo all'ala lunga
@export var hall: Script                       ## la sala del re, se ne ha una sua (estende BarrowHall)
@export_group("Aspetto")
@export var stone_dark := Color(0.438, 0.435, 0.429)      ## i due estremi fra cui sta la tinta di ogni blocco
@export var stone_light := Color(0.485, 0.482, 0.476)
@export var earth := Color(0.799, 0.867, 0.942)            ## tinta della terra battuta e della ghiaia fra le lastre (moltiplica la texture)
@export var fire := Color(1.0, 0.56, 0.24)     ## torce, bracieri, segni accesi: ogni re ha il suo fuoco (le trappole restano arancioni)
@export var torch := Color(0, 0, 0, 0)          ## le torce fino alla sala del re, se bruciano diverse dal suo fuoco (alfa 0 = uguali)
@export var sconce := &"torch"                  ## che cosa regge il fuoco ai muri: una torcia di resina, o la cesta di ferro (BarrowRoom.SCONCES)
@export var glim := Color(1.0, 0.68, 0.34)     ## candele e lumini: di solito caldi, staccano dal fuoco del re
@export var ambient := Color(0.30, 0.36, 0.46)        ## il freddo che resta lontano dai fuochi: basso, ma ci si vede
@export_range(0.0, 1.0, 0.05) var mist := 0.35        ## foschia a terra, più fitta negli angoli
@export var mist_color := Color(0.5, 0.56, 0.64)
@export_range(0.0, 1.0, 0.05) var damp := 0.4         ## macchie d'umido: più scure, riflettono le torce
@export var cover_color := Color(0.28, 0.31, 0.2)     ## quello che ricopre la pietra: muschio, fuliggine, brina, melma
@export_range(0.0, 1.0, 0.05) var cover := 0.35
@export_range(0.0, 1.0, 0.05) var glitter := 0.0      ## brina che luccica
@export var shaft_color := Color(0.6, 0.74, 1.0)      ## luce che scende dalle crepe del soffitto
@export_range(0.0, 3.0, 0.1) var shafts := 1.0        ## fasci per stanza (in media)
@export_range(0.0, 1.0, 0.05) var embers := 0.35      ## braci che salgono dai fuochi
@export_range(0, 12) var drips := 3                   ## gocce che cadono, per stanza
@export_range(0, 60) var snow := 0                    ## fiocchi nell'aria, per stanza
@export_range(0.0, 1.0, 0.05) var roots := 0.16       ## muri nudi con le radici
@export_range(0.0, 8.0, 0.1) var veins := 0.0         ## linee a terra che corrono verso il re, per stanza (in media)
@export var vein := Vein.MELT                         ## di che cosa sono
@export var grows: Array[StringName] = []             ## i suoi pezzi in `dressing`: rari all'ingresso, fitti davanti alla sua porta (come vene, radici, gocce, neve, braci e quello che ricopre la pietra)
@export_range(0.0, 1.0, 0.05) var clutter := 0.5      ## quanto è arredata una stanza (BarrowDecor)
@export var dressing: Dictionary[StringName, float] = {}   ## pezzo del kit → peso: chi non c'è ancora si salta
@export_range(0.0, 1.0, 0.05) var paved := 0.55       ## quante lastre restano per terra: il resto è terra battuta
@export var floors: Dictionary[StringName, float] = {}     ## caselle con una pozza, del ghiaccio, una griglia: pezzo → quota
@export_range(0.0, 1.0, 0.05) var rough := 0.5        ## quanti muri nudi sono pietra grezza, a tratti: lastroni in piedi, roccia che affiora
@export var walls: Dictionary[StringName, float] = {}      ## muri diversi in mezzo a quelli nudi: pezzo → quota
@export var pillars: Array[StringName] = [&"pillar_stack_0", &"pillar_stack_1"]     ## i suoi pilastri
@export_group("Oltre i muri")
@export var deep_color := Color(0.19, 0.24, 0.26)     ## la nebbia sotto le stanze e oltre le porte chiuse (BarrowRift)
@export_range(0.0, 1.0, 0.05) var deep_mist := 0.75   ## quanta ce n'è
@export var deep_glow := Color(1, 0.4, 0.1, 0.0)      ## la luce che sale dal fondo (alfa = quanta)
@export var pool_color := Color(0, 0, 0, 0)           ## il fondo, se se ne vede uno: crosta sul metallo, ghiaccio, acqua nera (alfa 0 = no)
@export_range(3.0, 9.0, 0.5) var pool_deep := 6.5     ## e quanto è giù
@export var lights_color := Color(1, 0.7, 0.4, 0.0)   ## lumini nel buio (alfa = quanti)
@export var lights := Vector4(2.4, 0.1, 0.0, 0.0)     ## a che profondità, raggio, m/s verso nord, 1 = a coppie: occhi
@export var giants: Array[StringName] = [&"pillar_stack_0", &"pillar_stack_1"]      ## pezzi del kit grandi quattro volte, in piedi sul fondo
@export_group("Suoni")
@export var near: Array[AudioStream] = []             ## quello che si sente vicino ogni tanto: radici, metallo che si raffredda, gocce (vuoto = i soliti)
@export var far: Array[AudioStream] = []              ## e da lontano, oltre i muri
@export_group("Chi ci abita")
@export var sleepers: Array[PackedScene] = []  ## nelle nicchie
@export var guards: Array[PackedScene] = []
@export var archer: PackedScene
@export var champion: PackedScene              ## il guardiano: uno per sala dei pilastri
@export_range(0.2, 1.0, 0.05) var dwellers := 1.0   ## quota di nicchie e posti di guardia abitati (il primo tumulo è più vuoto)
@export var awake := 3                         ## quanti morti delle nicchie si svegliano insieme al più
@export var strength := 1.0                    ## moltiplica vita e colpi di tutti tranne il re, che ha già i numeri del suo anello
@export_group("Bottino")
@export var silver := Vector2i(8, 12)          ## argento nel baule del re (minimo, massimo)
@export var king_loot: Dictionary[ItemData, int] = {}    ## materiali del gradino dopo, sempre nel baule del re
@export var side_loot: Dictionary[ItemData, int] = {}    ## quello che si trova nei bauli delle stanze (uno per volta)
@export var side_silver := Vector2i(1, 3)      ## e l'argento che ci sta accanto (minimo, massimo)
@export var chest := &"grave"                  ## in che cosa sta il corredo del re (BarrowContainer.SHAPES)
@export var uniques: Array[ItemData] = []      ## i pezzi di questo re: uno garantito entro cinque discese, prima coi bracieri accesi (`BarrowLog.unique_due`)
@export var trophy: ItemData                   ## la sua pietra da mettere in casa: solo la prima volta che cade


## Le scene che si possono raccontare in un posto (BarrowRoom.tales): `*` = il re di questo tumulo. Una cripta ha le sue (CryptData).
func scenes_for(option: String) -> Array[StringName]:
	return [StringName(option.replace("*", tale))]
