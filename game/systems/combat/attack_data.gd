class_name AttackData
extends Resource
## Un attacco di un'arma (ItemData.attack): quanto fa male e dove arriva. Il tempo dell'impatto e la ripresa
## dei colpi di fila stanno sull'ItemData, insieme alla clip. Risorsa a parte per avere più avanti più attacchi per arma (combo).

@export var damage := 10.0
@export var reach := 1.6               ## metri dal centro del PG entro cui il colpo arriva (e l'auto-mira cerca il bersaglio)
@export_range(0.0, 360.0) var arc_deg := 70.0  ## ampiezza del ventaglio davanti al PG
@export var lunge := 0.3               ## passo massimo verso il bersaglio prima del colpo (m)
@export var stop_distance := 0.9       ## il passo si ferma a questa distanza dal bersaglio
@export var hitstop := 0.05            ## fermo immagine all'impatto, secondi reali (0 = niente)
