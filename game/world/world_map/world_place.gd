class_name WorldPlace
extends Node3D
## Un luogo sul plastico della mappa del mondo: posizione e modellino messi a mano nella scena, dati in `place`.
## Nome, tipo e difficoltà li mostra il suo segnalino nella UI (PlaceBadge, creato da world_map.gd) sopra il modellino.

@export var place: PlaceData
@export var label_height := 2.4   ## m sopra il luogo dove poggia il segnalino (sopra il modellino)
@export var door := Vector3.ZERO  ## tumuli dei re: dov'è la porta del modellino, dal suo centro; entrando la camera ci scende dentro (WorldMap.step_in)
