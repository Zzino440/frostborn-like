class_name DepositData
extends Resource
## Un tipo di giacimento (calcare, ferro, rame…): un .tres in data/deposits/. Un minerale nuovo = un file nuovo,
## stessa roccia (rock.tscn) con un altro materiale e un altro gruppo di cristalli. docs/gameplay.md → "Rocce = giacimenti".

@export var id := &""                        ## es. deposit_iron
@export var rock_material: ShaderMaterial    ## deposit_rock.gdshader con l'alone del minerale
@export var ore_model: PackedScene          ## gruppo di cristalli (.glb in assets/environment/ores/); null = roccia nuda, niente cristalli né alone
@export var ore_small_model: PackedScene    ## gruppetto attorno ai grandi (stesso gruppo ridotto, ~250 tris); null = niente
@export var ore_material: Material          ## al posto di quello dei modelli (cristalli di gelo: la forma del ferro, fatta di ghiaccio); null = il loro
@export var ore_fx: PackedScene             ## schegge e luccichii quando un gruppo sparisce (ore_burst_fx.tscn); null = niente
@export var ore_fx_colors: Gradient         ## colori delle schegge (a caso lungo il gradiente); i luccichii prendono l'ultimo
@export var ore_min := 3                     ## punti Ore occupati (consecutivi)
@export var ore_max := 4
@export var drop: ItemData                   ## cosa dà a ogni colpo
@export var drop_per_hit := 2
@export var extra_drop: ItemData             ## in più a ogni colpo (la pietra dei giacimenti di minerale)
@export var extra_per_hit := 0
@export var hits := 4
@export var tier := 1                        ## livello minimo del piccone (ResourceNode.tier)
@export var map_icon: MapIconData            ## sulla minimappa; null = la roccia nuda di rock.tscn
