class_name BarrowData
extends Resource
## Cosa cambia da un tumulo all'altro (docs/dungeon.md → «I re»): chi lo abita, quali stanze pesca, cosa c'è nel baule del re.
## Uno per tumulo in `data/barrows/`; la mappa (`game/world/barrow/barrow_<nome>.tscn`) porta il suo.

@export var place := &""                       ## id del luogo (PlaceData.id): sigilli, porta aperta, re
@export var king: PackedScene
@export_group("Stanze")
@export var deck: Array[PackedScene] = []      ## da qui se ne pescano `rooms`, mai due uguali
@export var rooms := 4
@export_group("Aspetto")
@export var stone_dark := Color(0.4, 0.42, 0.44)      ## i due estremi fra cui sta la tinta di ogni blocco
@export var stone_light := Color(0.57, 0.55, 0.52)
@export var fire := Color(1.0, 0.56, 0.24)     ## torce, bracieri, segni accesi: ogni re ha il suo fuoco (le trappole restano arancioni)
@export_group("Chi ci abita")
@export var sleepers: Array[PackedScene] = []  ## nelle nicchie
@export var guards: Array[PackedScene] = []
@export var archer: PackedScene
@export var champion: PackedScene              ## chi porta l'ascia: uno per sala dei pilastri
@export_range(0.2, 1.0, 0.05) var dwellers := 1.0   ## quota di nicchie e posti di guardia abitati (il primo tumulo è più vuoto)
@export var awake := 3                         ## quanti morti delle nicchie si svegliano insieme al più
@export var strength := 1.0                    ## moltiplica vita e colpi di tutti tranne il re, che ha già i numeri del suo anello
@export_group("Bottino")
@export var silver := Vector2i(8, 12)          ## argento nel baule del re (minimo, massimo)
@export var king_loot: Dictionary[ItemData, int] = {}    ## materiali del gradino dopo, sempre nel baule del re
@export var side_loot: Dictionary[ItemData, int] = {}    ## quello che si trova nei bauli delle stanze (uno per volta)
@export var side_silver := Vector2i(1, 3)      ## e l'argento che ci sta accanto (minimo, massimo)
@export var uniques: Array[ItemData] = []      ## oggetti unici di questo re: uno garantito entro cinque discese
@export var trophy: ItemData                   ## la sua pietra da mettere in casa: solo la prima volta che cade
