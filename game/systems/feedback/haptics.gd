class_name Haptics
## Vibrazione del telefono, un solo ingresso per tutto il gioco: `Haptics.tap(0.4)` per i colpi (0 = appena, 1 = forte),
## `Haptics.buzz(20)` per i tocchi dell'interfaccia (millisecondi). Tace se il giocatore l'ha spenta (`on`, o
## `Settings.vibration`) e dove non c'è niente da far vibrare. Funzioni statiche, nessun autoload nominato: la usano classi che gli
## script di prova compilano prima degli autoload.

const SHORT_MS := 12.0
const LONG_MS := 46.0

static var on := true


static func tap(strength: float) -> void:
	strength = clampf(strength, 0.0, 1.0)
	buzz(roundi(lerpf(SHORT_MS, LONG_MS, strength)), maxf(strength, 0.15))


## `strength` 0–1; -1 = quella del telefono.
static func buzz(ms: int, strength := -1.0) -> void:
	if on and OS.has_feature("mobile") and wanted(&"vibration"):
		Input.vibrate_handheld(ms, strength)


## Un interruttore delle Impostazioni: acceso finché il giocatore non lo spegne (o l'interruttore non c'è).
static func wanted(switch: StringName) -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var settings := tree.root.get_node_or_null(^"Settings") if tree else null
	return settings == null or settings.get(switch) != false
