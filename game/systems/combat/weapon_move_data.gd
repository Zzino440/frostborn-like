class_name WeaponMoveData
extends Resource
## Una mossa delle armi (docs/combat.md → «Giro e Balzo»): un .tres in data/moves/. Il colpo è un gesto come quelli della catena
## (ActionData: clip, danno, ventaglio, giro o salto); qui sta quello che serve a pulsante e ricarica. Con che armi si fa lo
## dicono loro (`ActionData.moves`).

@export var id := &""                  ## il pulsante: due mosse con lo stesso id sono la stessa con armi diverse (WeaponMoves.now)
@export var title := ""
@export_multiline var text := ""       ## una riga: cosa fa
@export var icon: Texture2D
@export var rune: Texture2D            ## si accende d'oro a terra quando va a segno
@export var action: ActionData
@export var recharge := 10.0           ## secondi
@export var outings := 1               ## si impara dopo tante uscite in zona (Seasons.days)
