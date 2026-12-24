class_name MessageLog
## Gli ultimi avvisi, annunci e sussurri, da rileggere nel Diario della Saga (docs/ui.md → «Messaggi»). Gli oggetti raccolti no: si
## vedono nello zaino. Vale finché il gioco è aperto, non si salva.

const MOST := 40

static var lines: Array[Dictionary] = []   ## {icon: Texture2D o null, title, text, at (ms)}, la più nuova per prima


static func add(icon: Texture2D, title: String, text: String) -> void:
	if lines and lines[0].title == title and lines[0].text == text:
		lines[0].at = Time.get_ticks_msec()
		return
	lines.push_front({icon = icon, title = title, text = text, at = Time.get_ticks_msec()})
	if lines.size() > MOST:
		lines.pop_back()
