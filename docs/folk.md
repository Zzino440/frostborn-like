# Gente al focolare

Le quattro persone che vengono a vivere accanto al fuoco. Codice: `game/systems/folk/` (autoload `Folk`), corpi in `game/world/folk/`, schede in `game/ui/folk/` e `game/ui/trader/`, dati in `data/folk/`.

## In breve

All'inizio si è soli vicino a un cerchio di pietre fredde. Poi arriva una persona alla volta, al ritorno da un viaggio, e ognuna fa una cosa utile. Non si danno ordini, non mangiano, non si perdono: niente gestione.

| Chi | Quando arriva | Cosa fa |
|---|---|---|
| **Yrsa**, la girovaga | focolare 4 | vende cinque cose e ne cerca tre, in argento dei tumuli |
| **Hallbera**, la cacciatrice | cade il primo re | un cesto con carne, pelli o ossa (al massimo 5 pezzi) |
| **Odd**, il fabbro | cade il secondo re | affila l'arma (+15% di danno per un viaggio, un lingotto di ferro); la fucina lavora il 25% più in fretta |
| **Ingunn**, l'erborista | cade il terzo re | due bende a viaggio; ripensa le rune |

## Regole

- **Tutto va a viaggi, mai a orologio.** Cesto e rimedi si riempiono solo se sono vuoti: niente si perde e niente si accumula.
- **Yrsa**: vende al prezzo del lavoro (`Worth`, stessi numeri di `balance_report.gd`: lo controlla `test_trader.gd`), compra al 35%. Comprare e rivendere ci perde sempre. Niente si trova solo da lei. Mette prima quello che serve al pezzo segnato e al prossimo gradino del focolare. L'occasione è un materiale di una terra più avanti.
- **Nessuno blocca.** I corpi non hanno collisione, scelgono una casella libera lontana da stazioni, bauli e porte, e si spostano se ci si costruisce sopra (`FolkCamp`).
- A ogni ritorno uno di loro dice una riga, mai la stessa due volte di fila. Finita la saga chiamano il giocatore col nome scelto.

## Per aggiungere una persona

`PersonData` in `data/folk/`, scena in `game/world/folk/people/`, ritratto 420×480 con `tools/godot/make_folk_portraits.gd`, la cosa che fa in `folk.gd`. Prove: `test_folk.gd`, `test_trader.gd`.

## Decisioni (di Claude, 2026-12-22, da confermare)

- Il 2026-12-18 il villaggio che cresce era stato **scartato per ora perché caro da fare da soli**. Questa è una versione piccola: quattro persone, corpi e vestiti che il gioco aveva già, niente lavori da assegnare. Se non piace si toglie il nodo `Folk` dalla base e nessun altro sistema ne risente.
- Scartati: incarichi e turni, fame degli abitanti, reclutamento a pagamento.

## Da fare

- Orto (previsto, non cominciato). Ritratti e corpi da approvare.
