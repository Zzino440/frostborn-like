class_name AttackData
extends Resource
## Un attacco di un'arma (ItemData.attack): quanto fa male e dove arriva. Tempi e clip stanno nel gesto (ItemData.action), con la
## catena dei colpi che lo seguono: ognuno può cambiare ventaglio e portata (`shaped`).

@export var damage := 10.0
@export var reach := 1.6               ## metri dal centro del PG al bordo del bersaglio entro cui il colpo arriva
@export_range(0.0, 360.0) var arc_deg := 70.0  ## ampiezza del ventaglio davanti al PG
@export var lunge := 0.7               ## passo massimo verso il bersaglio mentre il colpo parte (m)
@export var stop_distance := 0.55      ## il passo si ferma a questa distanza dal bordo del bersaglio
@export var hitstop := 0.05            ## fermo immagine all'impatto, secondi reali (0 = niente)
@export var embers := 0.0                ## danno di ogni bruciatura delle braci che il terzo colpo lascia a terra (EmberPatch; 0 = niente)

var _shapes: Dictionary[ActionData, AttackData] = {}


## Questo attacco come lo dà un colpo della catena o una mossa: ventaglio, portata e passo suoi. Una copia per colpo, sempre la stessa.
func shaped(step: ActionData) -> AttackData:
	if step.arc_deg == 0.0 and step.more_reach == 0.0 and step.leap == 0.0:
		return self
	if not _shapes.has(step):
		var copy := duplicate() as AttackData
		copy.reach += step.more_reach
		if step.arc_deg > 0.0:
			copy.arc_deg = step.arc_deg
		if step.leap > 0.0:
			copy.lunge = step.leap
		_shapes[step] = copy
	return _shapes[step]
