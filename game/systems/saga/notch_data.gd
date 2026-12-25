class_name NotchData
extends Resource
## Una tacca (docs/progression.md → «Le terre conosciute»): una cosa da fare almeno una volta in ogni terra. Un .tres in
## data/notches/, letti tutti da Notches, che sa quando è fatta.

@export var id: StringName
@export var order := 0
@export var title := ""                  ## «La cripta»; quella del luogo unico ha il nome che dice la terra (PlaceData.landmark)
@export var text := ""                   ## come si prende, detto al giocatore
@export var icon: Texture2D
