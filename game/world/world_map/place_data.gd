class_name PlaceData
extends Resource
## Un luogo della mappa del mondo (la base o una zona): cosa mostra la modale e quale mappa si carica entrando.
## La posizione sul plastico e il modellino stanno nella scena della mappa del mondo (luoghi fissi, messi a mano).

@export var id: StringName
@export var title := ""
@export_multiline var description := ""
@export var map_scene: PackedScene
@export var preview: Texture2D            ## anteprima nella modale (null = niente immagine)
@export var resources: Array[ItemData] = []   ## cosa ci si trova, come icone nella modale
@export var unlock := ""                  ## condizione di sblocco futura: vuota = aperto (per ora tutti aperti)
