class_name BuildPieceData
extends Resource
## Un pezzo da costruire nel recinto della base (docs/gameplay.md → "Costruzione della base"): pavimento sulle
## caselle, muro sui bordi di un pavimento, baule su una casella con pavimento. Un pezzo nuovo = un .tres in data/build/
## più la sua scena. Si costruisce sempre il pezzo della colonna (livello 1); i livelli sopra sono una catena
## (`upgrade`) e non stanno nella colonna.

## STATION: banco, fucina… (CraftingStation), uno per tipo (di più con `more_at`) su una casella libera, anche senza pavimento.
## DECOR: arredo di casa (tavolo, pelliccia, trofeo…), quanti se ne vuole; con `passable` ci si cammina sopra.
## HEARTH: il focolare, che c'è sempre e si può solo spostare (BasePlot).
enum Kind { FLOOR, WALL, CHEST, STATION, DECOR, HEARTH }
enum Made { WOOD, STONE, IRON, BANNER, FUR, EARTH }

@export var id := &""                  ## es. build_floor_wood: è anche la chiave nel salvataggio
@export var display_name := ""
@export var icon: Texture2D
@export var kind := Kind.FLOOR
@export var passable := false          ## porta o pelliccia: il PG ci passa (BasePlot: «Ti chiuderesti dentro»)
@export var outdoors := false          ## orto, capanno, legnaia: da solo si mette sul prato, non dentro casa (PlotSnap)
@export var scene: PackedScene         ## StaticBody3D; muro lungo l'asse X, centrato sul bordo, poggiato a y 0
## Smantellando torna tutto. Arredi (CHEST, STATION, DECOR): il loro oggetto ×1, creato dal Crafting (data/items/build/),
## che piazzandolo esce dallo zaino e smantellandolo ci torna (docs/gameplay.md → «Arredi dal Crafting»).
@export var cost: Dictionary[ItemData, int] = {}
@export var level := 1                  ## livello del pezzo (docs/gameplay.md → «Livelli di pavimenti e muri»)
@export var upgrade: BuildPieceData     ## livello successivo (Potenzia lo mette al posto di questo); null = ultimo
## Stazioni: gradino della progressione (1 falegname, 2 fucina, 3 conceria, 4 telaio; docs/gameplay.md →
## «Progressione delle stazioni»): il livello del focolare che serve per costruirlo (Hearth.allows). 0 = nessuno.
@export var unlock_tier := 0
## Stazioni di cui se ne può avere più d'una: i gradini del focolare che ne danno una ([2, 5] = la seconda al 5). Vuoto = una sola.
@export var more_at: Array[int] = []
@export var toughness := 0.0            ## vita di un muro o di una porta, solo durante un assalto (RaidWalls): poi torna su da solo
@export var made_of := Made.WOOD         ## di che cosa è: il suono con cui si posa, e le schegge quando si smantella
@export var comfort := 0                ## punti di comodità della casa: più ce n'è, più dura «Riposato» (docs/progression.md → «Il focolare»)
