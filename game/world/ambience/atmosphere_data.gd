class_name AtmosphereData
extends Resource
## Un'ora del giorno o un tempo (data/world/light/, docs/world.md → «Atmosfere»): solo luce e aria, le texture restano neutre.
## Ambience ne mostra una e sfuma verso un'altra. Fuori il caldo lo portano fuochi, torce e il PG: qui l'ombra è sempre fredda.
## La direzione del sole in pianta è la stessa in tutte: sfumando, le ombre si allungano ma non girano.

@export_range(5.0, 90.0) var sun_elevation := 34.0
@export var sun_color := Color(1.0, 0.93, 0.84)
@export var sun_energy := 1.25
@export var shadow_blur := 2.0
@export_range(0.0, 1.0) var shadow_opacity := 1.0   ## 0 = ombre spente, non si disegnano
@export var ambient_color := Color(0.42, 0.52, 0.66)
@export var ambient_energy := 0.9
@export var saturation := 0.95
@export var contrast := 1.1
@export_group("Aria")
@export var air_tint := Color.WHITE          ## moltiplica il colore della nebbia di ogni terra, in fondo e ai bordi
@export var fog_reach := 1.0                 ## moltiplica le distanze della nebbia (meno = più vicina)
@export var fog_thickness := 1.0
@export_range(0.0, 1.0) var snowfall := 0.0  ## fiocchi
@export_range(0.0, 1.0) var rainfall := 0.0  ## pioggia: gocce, tutto bagnato, pozze
@export_range(0.0, 1.0) var thunder := 0.0   ## lampi e tuoni
@export var wind := 1.0                      ## moltiplica il vento di fondo della mappa
@export_range(0.0, 1.0) var shafts := 0.0    ## fasci di luce fra gli alberi (SunShafts): solo col sole basso, col coperto sembrano un velo
@export_group("Luci calde")
@export var player_glow := 0.4               ## chiarore attorno al PG: di notte si deve leggere
@export var fire := 1.0                      ## moltiplica focolare e fucina


## Diventa la via di mezzo fra `a` e `b`.
func blend(a: AtmosphereData, b: AtmosphereData, t: float) -> void:
	for p in get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.usage & PROPERTY_USAGE_STORAGE:
			set(p.name, lerp(a.get(p.name), b.get(p.name), t))
