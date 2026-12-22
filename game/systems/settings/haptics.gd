class_name Haptics
## Vibrazione del telefono: tutti i colpetti dell'interfaccia e del gioco passano da qui, così «Vibrazione» nelle
## Impostazioni li spegne insieme (Settings.vibration). Classe statica e non un metodo di Settings: la usa anche ItemSlot,
## che le prove compilano prima degli autoload.

static var on := true


static func buzz(ms: int) -> void:
	if on:
		Input.vibrate_handheld(ms)
