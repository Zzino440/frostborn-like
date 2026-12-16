class_name DepositData
extends Resource
## Un tipo di giacimento (calcare, ferro, rame…): un .tres in data/deposits/. Un minerale nuovo = un file nuovo,
## stessa roccia (rock.tscn) con un altro materiale e altri grumi. docs/gameplay.md → "Rocce = giacimenti".

@export var id := &""                        ## es. deposit_iron
@export var rock_material: ShaderMaterial    ## deposit_rock.gdshader con l'alone del minerale
@export var ore_material: Material           ## colore dei grumi; null = roccia nuda, niente grumi né alone
@export var ore_min := 5                     ## punti Ore occupati (consecutivi lungo la vena)
@export var ore_max := 8
@export var drop: ItemData                   ## cosa dà a ogni colpo
@export var drop_per_hit := 2
@export var extra_drop: ItemData             ## in più a ogni colpo (la pietra dei giacimenti di minerale)
@export var extra_per_hit := 0
@export var hits := 4
@export var map_icon: MapIconData            ## sulla minimappa; null = la roccia nuda di rock.tscn
