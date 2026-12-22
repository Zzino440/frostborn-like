extends Control
## Conferma prima di distruggere oggetti dello Zaino (docs/ui.md → «Distruggere oggetti nello Zaino»).
## Una casella: icona grande e, se è una pila, quanti distruggerne (parte da tutti). Più caselle: icone e totale, pile intere.
## Avviso se dentro c'è un oggetto non comune o migliore.

signal confirmed(quantity: int)          ## una casella: quanti pezzi; più caselle: 0 (pile intere)

const RARITY_NAMES := { ItemData.Rarity.UNCOMMON: "non comune", ItemData.Rarity.RARE: "raro", ItemData.Rarity.EPIC: "epico" }
const LIST_SLOT := 72

var _single := false


func _ready() -> void:
	%Cancel.pressed.connect(hide)
	%Confirm.pressed.connect(_on_confirm)
	%Minus.pressed.connect(func(): %Amount.value -= 1)
	%Plus.pressed.connect(func(): %Amount.value += 1)
	%All.pressed.connect(func(): %Amount.value = %Amount.max_value)
	%Amount.value_changed.connect(_show_amount.unbind(1))


## Apre la conferma per le caselle date (Inventory.Slot, non vuote).
func ask(entries: Array) -> void:
	_single = entries.size() == 1
	%Single.visible = _single
	%Multi.visible = not _single
	if _single:
		var slot: Inventory.Slot = entries[0]
		%Title.text = "Distruggere questo oggetto?"
		%BigSlot.show_item(slot.item, slot.quantity, false, slot.condition())
		%ItemName.text = slot.item.display_name
		%Owned.text = "Ne hai %d" % slot.quantity if slot.quantity > 1 else slot.item.description
		%Stack.visible = slot.quantity > 1
		%Amount.max_value = slot.quantity
		%Amount.value = slot.quantity
	else:
		%Title.text = "Distruggere %d oggetti?" % entries.size()
		for child in %List.get_children():
			child.free()
		var total := 0
		for slot: Inventory.Slot in entries:
			var shown := ItemSlot.new()
			shown.custom_minimum_size = Vector2(LIST_SLOT, LIST_SLOT)
			shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
			%List.add_child(shown)
			shown.show_item(slot.item, slot.quantity, false, slot.condition())
			total += slot.quantity
		%Summary.text = "%d oggetti · %d pezzi in tutto" % [entries.size(), total]
	var valuable: Array[String] = []
	for slot: Inventory.Slot in entries:
		if slot.item.rarity != ItemData.Rarity.COMMON:
			valuable.append("%s (%s)" % [slot.item.display_name, RARITY_NAMES[slot.item.rarity]])
	%Warn.visible = not valuable.is_empty()
	%WarnText.text = "Oggetti di valore: " + ", ".join(valuable)
	_show_amount()
	show()


func _show_amount() -> void:
	var stack: bool = _single and %Stack.visible
	%Value.text = str(int(%Amount.value))
	%Minus.disabled = %Amount.value <= %Amount.min_value
	%Plus.disabled = %Amount.value >= %Amount.max_value
	%All.disabled = %Amount.value >= %Amount.max_value
	%Confirm.text = ("Distruggi %d" % int(%Amount.value) if stack else "Distruggi") if _single else "Distruggi tutto"


func _on_confirm() -> void:
	hide()
	confirmed.emit(int(%Amount.value) if _single else 0)
