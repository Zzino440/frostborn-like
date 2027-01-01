class_name EnemyMoveData
extends Resource
## Una mossa di un nemico (EnemyData.moves, docs/gameplay.md → «Nemici: gradini»): il gesto, il colpo con la sua forma,
## l'avviso a terra e quando la usa. La esegue EnemyMoves.
## Una mossa pesante ha `warning` > 0: la forma si disegna a terra (Telegraph), chi colpisce non si gira più e all'istante
## del colpo prende solo chi ci sta dentro. Senza avviso il colpo si legge dal gesto (il vecchio morso).

## MELEE ventaglio davanti · CIRCLE cerchio attorno a sé o sotto il PG · LINE striscia · CONE ventaglio lungo · PROJECTILE
## freccia lungo la linea di mira · CHARGE si butta lungo la striscia · SUMMON chiama compagni · RALLY sprona i vicini ·
## STEP scarto di lato · LEAP salta e cade sul cerchio (con `at_player` sotto il PG) · SWEEP qualcosa che gira o corre attorno per `every`
## secondi, nel cerchio o nella striscia dell'avviso: prende chi incontra, dov'è lo sa chi la fa (Enemy.sweep). In coda: i .tres
## salvano il numero.
enum Shape { MELEE, CIRCLE, LINE, CONE, PROJECTILE, CHARGE, SUMMON, RALLY, STEP, LEAP, SWEEP }

## Per chi ha un'arma in mano come il PG (HumanoidModel): gli stessi gesti che ci fa lui, qualunque arma sia.
## OWN niente, vale `clip` · FIRST, SECOND, THIRD un colpo della catena · CHAIN la catena, un colpo dopo l'altro · LEAP il Balzo: sul
## posto, o lungo la carica · ROLL la schivata, girato da quella parte · SHOUT l'urlo. In coda: i .tres salvano il numero.
enum Blow { OWN, FIRST, SECOND, THIRD, CHAIN, LEAP, ROLL, SHOUT }

const READ := 0.6                      ## secondi per leggere un colpo: in mischia ci mette almeno tanto (chi ha il gesto più svelto lo carica di più), e da qui si accende il lampo (BlowSign)

@export var id := &""
@export var shape := Shape.MELEE
@export_group("Gesto")
@export var blow := Blow.OWN
@export var clip: Animation            ## clip del gesto; null = quella col nome qui sotto
@export var clip_b: Animation          ## lo stesso colpo dall'altra mano: a turno
@export var clip_name := &"enemy/attack"   ## clip che il modello ha già (`wolf_idle1`: l'ululato)
## Secondi della clip all'impatto: con un avviso si carica più piano e ci arriva insieme. Con `blow` lo sa l'arma, e questo è quanto
## ci mette senza avviso.
@export var windup := 0.4
@export var dash_clip: Animation       ## CHARGE: la corsa, o il tuffo: se non gira dura quanto la strada. null = `Enemy.clip_dash`, o la corsa di sempre
@export var brake_clip: Animation      ## CHARGE: come si ferma. null = torna nel fermo
@export var one_gesture := false       ## i colpi di `count` stanno tutti nella stessa clip (pugno destro e sinistro): non riparte
@export var trail := true              ## la scia dietro l'arma; no se colpisce con altro (una spallata, una porta)
@export var recover := 0.7             ## secondi in cui resta scoperto dopo l'ultimo colpo: è il momento per colpirlo
@export_group("Colpo")
@export var damage := 10.0
@export var reach := 1.8               ## metri: ventaglio e cono, raggio del cerchio, lunghezza di striscia, carica e volo della freccia, scarto
@export var lunge := 0.0               ## MELEE: passo avanti massimo prima dell'impatto (m), quanto basta ad arrivarci con la punta. Con un avviso `reach` lo comprende già
@export var width := 1.4               ## metri: larghezza di striscia e carica (SWEEP: 0 = spazza un cerchio)
@export var arc_deg := 90.0            ## gradi: ventaglio e cono
@export var warning := 0.0             ## secondi di avviso a terra (0 = nessuno; almeno 0,7 se si evita solo muovendosi)
@export var ahead := 0.0               ## CIRCLE: metri davanti a chi colpisce (schiacciata) invece che attorno
@export var at_player := false         ## CIRCLE: sotto i piedi del PG invece che attorno a chi colpisce
@export var scatter := 0.0             ## CIRCLE sotto il PG: metri di scarto a caso (braci lanciate attorno)
@export var thrown := false            ## CIRCLE sotto il PG: la lancia lui, e si vede volare dalla sua mano fin lì (ThrownEmber)
@export var count := 1                 ## quanti di fila: fendenti, cariche, cerchi, compagni chiamati
@export var every := 0.7               ## secondi tra l'inizio di uno e del successivo (SWEEP: quanto dura)
@export var stays := 0.0               ## secondi in cui la forma resta a terra dopo il colpo (braci, ghiaccio)
@export var stay_damage := 0.0         ## danno ogni mezzo secondo a chi ci sta dentro
@export_range(0.0, 0.8) var slow := 0.0   ## quanto toglie al passo di chi prende
@export var slow_time := 1.5
@export var icy := false               ## azzurro invece che rosso: ghiaccio e gelo
@export var speed := 13.0              ## m/s della carica, dello scarto e della freccia
@export var projectile: PackedScene    ## PROJECTILE: modello della freccia (punta verso −Z)
@export var fx: PackedScene            ## particelle all'impatto, nel centro della forma
@export_group("Quando")
@export var distance := Vector2(0.0, 1.8)   ## la usa col PG fra questi metri
@export var recharge := 0.0            ## secondi prima di rifarla
@export var uses := 0                  ## volte a scontro (0 = senza limite)
@export var phase := 1                 ## dalla fase in poi (EnemyData.phases)
@export var last_phase := 9            ## e fino a questa
@export var weight := 1.0              ## quanto spesso la sceglie fra quelle pronte
@export var song := &""                ## solo se il PG ha questo galdr sul pulsante: il Senza Nome lo grida contro di lui (senza `fx` si vede come quell'urlo)
@export var on_threat := false         ## solo quando il PG gli sta tirando un colpo (scarto, parata)
@export_group("Seguito")               ## docs/combat.md → «Nemici meno a memoria»
@export var then: Array[StringName] = []   ## mosse (id) con cui può continuare subito, senza scoprirsi: una pronta e adatta alla distanza
@export_range(0.0, 1.0) var then_chance := 0.35   ## quante volte ci prova
@export_group("Compagni")
@export var summon: PackedScene        ## SUMMON: chi arriva
@export var summon_max := 2            ## vivi insieme al massimo
@export var haste := 1.35              ## RALLY: passo dei vicini per `slow_time` secondi
@export_group("Suoni")                 ## bus SFX
@export var sound: AudioStream         ## all'inizio (avviso a orecchio del colpo pesante)
@export var impact_sound: AudioStream  ## quando il colpo arriva a terra o prende


## Quanto dura l'avvicinamento al colpo: l'avviso, o il gesto se non c'è avviso.
func lead() -> float:
	if warning > 0.0:
		return warning
	return maxf(windup, READ) if shape == Shape.MELEE else windup


## Un colpo pesante, di quelli annunciati a terra: se passa sposta il PG e gli spezza la catena (Player._reel). Una freccia no.
func shoves() -> bool:
	return warning > 0.0 and shape != Shape.PROJECTILE
