class_name ChapterData
extends Resource
## Un atto della saga: il titolo e la sua strofa. Ogni verso si scrive quando si chiude il suo obiettivo (`written_by`,
## stesso ordine). Un .tres per atto in data/chapters/; `%s` nel verso = il nome che il giocatore si è scelto.

@export var number := 0
@export var title := ""
@export var opening := ""                     ## la riga che lo annuncia
@export var mark: Texture2D                   ## il segno inciso dell'atto, nella saga cantata e nella linguetta Atti
@export var lines: PackedStringArray = []
@export var written_by: Array[StringName] = []
