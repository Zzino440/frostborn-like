class_name Haptics
## Vibrazione del telefono, un solo ingresso per tutto il gioco: `Haptics.tap(0.4)` nei colpi (0 = appena, 1 = forte),
## `Haptics.buzz(40)` nell'interfaccia (millisecondi). «Vibrazione» nelle Impostazioni le spegne insieme (Settings.vibration).
## Funzioni statiche, nessun autoload nominato: la usano classi che gli script di prova compilano prima degli autoload.

const SHORT_MS := 12.0
const LONG_MS := 46.0

static var on := true          ## la tiene aggiornata Settings


static func tap(strength: float) -> void:
	if not on or not OS.has_feature("mobile"):
		return
	strength = clampf(strength, 0.0, 1.0)
	Input.vibrate_handheld(roundi(lerpf(SHORT_MS, LONG_MS, strength)), maxf(strength, 0.15))


static func buzz(ms: int) -> void:
	if on:
		Input.vibrate_handheld(ms)


## Un altro interruttore delle Impostazioni (gli scossoni della camera): acceso finché il giocatore non lo spegne.
static func wanted(switch: StringName) -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var settings := tree.root.get_node_or_null(^"Settings") if tree else null
	return settings == null or settings.get(switch) != false
