extends ScreenPanel
## Dopo la morte (docs/progression.md, docs/balance.md → «Morte»): un verso di Ásta, cosa è rimasto nel sacco e dove, cosa si ha
## ancora addosso. Si apre a schermo quasi nero mentre la base si carica sotto; «Torna al focolare» (o Esc, o indietro) la chiude e si
## riprende a giocare. Finché è aperta il PG non si tocca (main).

const SHOWN := 8                        ## oggetti del sacco che si vedono; gli altri come «+N»
const SLOT := 72
## Uno a caso, mai due volte di fila. Voce di Ásta (docs/progression.md → «La storia»).
const VERSES: Array[String] = [
	"La neve prende chi si ferma.\nTu ti sei rialzato.",
	"Chi non ha nome non può morire.\nPuò solo ricominciare.",
	"Ho cantato molti caduti.\nPer te tengo ancora il fiato.",
	"La terra ti ha assaggiato\ne ti ha sputato via.",
	"Il fuoco è acceso.\nQualcuno ti stava aspettando.",
	"Anche i lupi cadono.\nPoi tornano, più magri e più attenti.",
	"I morti camminano perché nessuno li chiama.\nTu sai ancora la strada di casa.",
	"Una ferita è una riga nella saga.\nAdesso scrivi la prossima.",
]

const FIRE_VERSE := 4                  ## parla del fuoco acceso: a focolare spento non si dice
const NAMELESS_VERSE := 1              ## vale finché non si ha un nome; poi c'è NAMED
const NAMED := "Da casa ti hanno chiamato per nome.\nHai sentito."

var _verse := -1


## Da chiamare dopo l'apertura. `lost` = voci del sacco ([path, quantità, usura]), `power` = Forza del PG.
func tell(fell: PlaceData, lost: Array, power: int) -> void:
	var next := randi() % (VERSES.size() - 1)
	_verse = next if next < _verse else next + 1
	if _verse == FIRE_VERSE and not Hearth.is_lit():
		_verse += 1
	%Verse.text = NAMED if _verse == NAMELESS_VERSE and Saga.hero_name else VERSES[_verse]
	%Where.text = fell.title
	for child in %Items.get_children():
		child.queue_free()
	for i in mini(lost.size(), SHOWN):
		var entry := LootContainer.read_slot(lost[i])
		if entry:
			var slot := ItemSlot.new()
			slot.custom_minimum_size = Vector2(SLOT, SLOT)
			%Items.add_child(slot)
			slot.show_item(entry.item, entry.quantity, false, entry.condition())
	if lost.size() > SHOWN:
		var more := Label.new()
		more.theme_type_variation = &"NameLabel"
		more.text = "+%d" % (lost.size() - SHOWN)
		more.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		%Items.add_child(more)
	%Items.visible = not lost.is_empty()
	if lost.is_empty():
		%Sack.text = "Lo zaino era vuoto: non hai lasciato niente."
	elif fell.kind == PlaceData.Kind.BASE:
		%Sack.text = "Il tuo sacco è rimasto dove sei caduto. Lo trovi segnato sulla minimappa."
	else:
		%Sack.text = "Il tuo sacco è rimasto qui e ti aspetta. Tornaci: lo trovi segnato sulla minimappa."
	if Hearth.oaths.broken >= 0:
		%Sack.text += "\nIl giuramento è spezzato" + (": hai perso i %d di Fama in più." % Hearth.oaths.broken if Hearth.oaths.broken > 0 else ".")
	%Advice.visible = fell.power > power
	%Advice.text = "Forza consigliata %d, la tua è %d: un pezzo d'equipaggiamento in più farebbe la differenza." % [fell.power, power]
