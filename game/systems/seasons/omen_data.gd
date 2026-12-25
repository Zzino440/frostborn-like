class_name OmenData
extends Resource
## Un presagio (docs/progression.md → «I presagi»): per qualche giornata una terra è diversa, e la mappa del mondo lo dice prima di
## partire. Sempre uno scambio: più di una cosa, meno di un'altra. Un .tres in data/omens/; qui solo i numeri, li fa valere Omens.

@export var id: StringName
@export var order := 0
@export var title := ""                       ## «Luna dei lupi»
@export var words := ""                       ## una riga entrando
@export var text := ""                        ## cosa cambia, sulla mappa del mondo
@export var icon: Texture2D
@export var lands: Array[StringName] = []     ## dove può cadere (vuoto = in ogni terra)
@export var in_snow := true                   ## anche nelle giornate di neve
@export var sky: StringName                   ## tempo in data/world/light/ (vuoto = quello della giornata)
@export_range(0.0, 1.0) var cold := 0.0       ## freddo come `PlaceData.cold`: porta con sé neve, cielo, gelo e il vecchio fuoco
@export var hunt_time := 1.0                  ## dopo quanto arriva il branco (Hunt); 0 = non arriva
@export_group("Nemici, quanti in più o in meno")
@export var wolves := 1.0
@export var dead := 1.0                       ## draugr e guardie dei tumuli
@export var others := 1.0                     ## orsi e predoni
@export var enemy_might := 1.0                ## vita e danni, di tutti
@export_group("Terra")
@export var ores := 1.0
@export var trees := 1.0
@export var plants := 1.0
@export var branches := 0                     ## rami a terra in più
@export var sacks := 0                        ## sacchi in più
@export var guarded_chest := false            ## di sicuro
@export var good_chest := false
