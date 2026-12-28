class_name CryptDeadData
extends Resource
## Un morto che ha ancora il suo nome (data/crypts/dead/*.tres): chi è, com'è fatto e il suo modo di combattere, uno solo.
## I numeri li mette l'anello in cui lo si incontra (CryptData). docs/dungeon.md → «Cripte».

## In coda: i .tres salvano il numero.
enum Attitude {
	CALLS,       ## a metà vita chiama altri due morti (Swathed)
	EMBERS,      ## lancia braci: la terra brucia (Swathed)
	LEAPS,       ## salta addosso a chi si allontana (Gaunt)
	DRINKS,      ## ogni colpo che va a segno gli ridà vita (Gaunt)
	SHIELD,      ## di fronte non passa niente, finché i colpi di fianco non gli fanno a pezzi la porta (Gatekeeper)
	TWINS,       ## sono in due: chi cade si rialza, se l'altro è ancora in piedi (Bound)
}

enum Build { BARE, ARMED, SHIELDED, GAUNT, SWATHED, BOUND }   ## quale dei corpi di CryptData.bodies

@export var id := &""
@export var title := ""                ## sulla barra e nell'annuncio
@export var line := ""                 ## quello che di lui si racconta: dice anche come affrontarlo
@export var attitude := Attitude.CALLS
@export var build := Build.BARE
@export var half := false              ## la sua porta è già rotta a metà
@export var names: Array[String] = []  ## gemelli: il nome di ognuno, sulla sua barra
@export var sisters := false           ## …e sono due donne
@export var moves: Array[EnemyMoveData] = []   ## in più delle mosse del corpo; il danno è una quota del suo colpo normale
@export var phases := PackedFloat32Array()     ## quote di vita a cui cambia (le mosse con `phase` 2)
