class_name BarrowData
extends Resource
## Cosa cambia da un tumulo all'altro (docs/dungeon.md → «I re»): chi lo abita, quali stanze pesca, cosa c'è nel baule del re.
## Uno per tumulo in `data/barrows/`; la mappa (`game/world/barrow/barrow_<nome>.tscn`) porta il suo.

@export var place := &""                       ## id del luogo (PlaceData.id): sigilli, porta aperta, re
@export var king: PackedScene
@export_group("Stanze")
@export var deck: Array[PackedScene] = []      ## da qui se ne pescano `rooms`, mai due uguali
@export var rooms := 4
@export_group("Chi ci abita")
@export var sleepers: Array[PackedScene] = []  ## nelle nicchie
@export var guards: Array[PackedScene] = []
@export var archer: PackedScene
@export var champion: PackedScene              ## chi porta l'ascia: uno per sala dei pilastri
@export var strength := 1.0                    ## moltiplica vita e colpi di tutti, re compreso
@export_group("Bottino")
@export var silver := Vector2i(8, 12)          ## argento nel baule del re (minimo, massimo)
@export var king_loot: Dictionary[ItemData, int] = {}    ## materiali del gradino dopo, sempre nel baule del re
@export var side_loot: Dictionary[ItemData, int] = {}    ## quello che si trova nei bauli delle stanze (uno per volta)
@export var uniques: Array[ItemData] = []      ## oggetti unici di questo re: uno garantito entro cinque discese
@export var trophy: ItemData                   ## la sua pietra da mettere in casa: solo la prima volta che cade
