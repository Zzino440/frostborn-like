class_name PersonData
extends Resource
## Una persona che viene a vivere accanto al fuoco (docs/folk.md): chi è, quando arriva, dove sta, cosa dice, cosa fa per te.
## Ognuna è un .tres in data/folk/; il corpo, i vestiti e le sue cose stanno nella scena (`scene`, radice Person).

@export var id := &""                        ## es. folk_yrsa
@export var order := 0                       ## posto nella «Casa»
@export var display_name := ""               ## finché non arriva non si legge: il nome non se lo ricorda
@export var role := ""                       ## con l'articolo: «la girovaga»
@export var portrait: Texture2D              ## ritratto (tools/godot/make_folk_portraits.gd); scurito è la sua sagoma
@export var scene: PackedScene

@export_group("Quando arriva")
@export var king := &""                      ## il re che aveva il suo nome: arriva quando cade
@export var hearth := 1                      ## e il focolare è almeno a questo gradino
@export var waits := ""                      ## finché non c'è, nella «Casa»: «Quando cade Ketill»
@export var news := ""                       ## annuncio del suo arrivo
@export var news_text := ""
## Chi arriva prima di ricordarsi il nome (Bersi): finché `named_by` è in piedi si legge `unnamed`, poi il nome (Folk.name_of).
@export var named_by := &""                  ## il re che ha il suo nome; vuoto = ce l'ha già
@export var unnamed := ""                    ## «Il taglialegna»
@export var news_text_named := ""            ## annuncio se arriva quando il re è già caduto
@export_multiline var found_name := ""       ## quello che dice una volta sola, quando il nome gli torna
@export_multiline var unnamed_lines: Array[String] = []   ## righe che valgono solo prima

@export_group("Dove sta")
@export var beside := &""                    ## pezzo della base accanto a cui sta, se c'è (build_forge); vuoto = il focolare
@export_multiline var asks := ""             ## quello che dice finché `beside` non c'è: chiede il capanno
@export var place := Vector2i(2, 0)          ## la casella che preferisce, contata da lì (x = est, y = sud)

@export_group("Cosa fa e cosa dice")
@export var does: Array[String] = []         ## righe della «Casa»: cosa fa per te
@export var service_icon: Texture2D          ## sopra la testa quando ha qualcosa per te
@export_multiline var lines: Array[String] = []
## Quello che si ricorda dei tempi della canzone: parlandoci, una a viaggio, in ordine, ognuna una volta sola (Folk.talk).
@export_multiline var tales: Array[String] = []
@export var missed := &""                    ## chi aspetta: un fabbro di Fifty (Saga.tally(&"smith", …))
@export_multiline var thanks := ""           ## quello che dice una volta sola, quando gli hai ridato il nome
## Dopo la fine della saga, col nome scelto al posto di %s.
@export_multiline var named_lines: Array[String] = []
