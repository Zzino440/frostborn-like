class_name MapIconData
extends Resource
## Come si vede una cosa sulla minimappa (docs/ui.md → «Minimappa»): un .tres in data/map_icons/ per categoria.
## Le sagome (assets/ui/map/) sono bianche col contorno scuro: `color` tinge il bianco, il contorno resta scuro.
## Un colore, un significato: rosso nemici, oro bottino mai aperto, bianco luoghi e gente, ghiaccio pietre e sigilli, arancio fuoco, il
## suo colore per ogni minerale, spenti alberi e rocce, puntini chiari quello che si coglie a mano.

@export var icon: Texture2D
@export var color := Color.WHITE
@export var size_px := 12.0       ## lato sulla minimappa…
@export var big_px := 12.0        ## …e sulla mappa grande
@export var layer := 0            ## più alto = sopra: alberi 0, rocce e raccolta 1, minerali 2, luoghi 3, bottino e gente 4, nemici 5, ciò che si cerca 6
@export var dot := false          ## sulla minimappa è un puntino: la sagoma solo sulla mappa grande
@export var title := ""           ## nome sotto il segno, sulla mappa grande
@export var sought := false       ## cosa che si va a cercare (bauli, giacimenti, pietre): con la runa Ansuz resta sul bordo anche da lontano
@export var always := false       ## fuori dal cerchio resta sul bordo, verso dov'è: cose da ritrovare (il proprio sacco)
