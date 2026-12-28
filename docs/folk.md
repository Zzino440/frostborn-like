# Gente al focolare

Le cinque persone che vengono a vivere accanto al fuoco. Codice: `game/systems/folk/` (autoload `Folk`), corpi in `game/world/folk/`, schede in `game/ui/folk/`, `game/ui/homestead/` e `game/ui/trader/`, dati in `data/folk/`.

## In breve

All'inizio si è soli vicino a un cerchio di pietre fredde. Poi arriva una persona alla volta, al ritorno da un viaggio, e ognuna fa una cosa utile. Non si danno ordini e non si perdono: niente gestione. Una sola mangia, Bersi, e anche lui senza cibo non si ferma.

| Chi | Quando arriva | Cosa fa |
|---|---|---|
| **Bersi**, il taglialegna | focolare 3 | spacca legna al suo capanno anche mentre sei via; se mangia va più svelto |
| **Yrsa**, la girovaga | focolare 4 | vende cinque cose e ne cerca tre, in argento dei tumuli |
| **Hallbera**, la cacciatrice | cade il primo re | un cesto con carne, pelli o ossa (al massimo 5 pezzi) |
| **Odd**, il fabbro | cade il secondo re | affila l'arma (+15% di danno per un viaggio, un lingotto di ferro); la fucina lavora il 25% più in fretta |
| **Ingunn**, l'erborista | cade il terzo re | due bende a viaggio; ripensa le rune |

## Regole

- **Mai una scadenza.** Cesto e rimedi vanno a viaggi e si riempiono solo se sono vuoti; la catasta di Bersi cresce col tempo e, piena, aspetta. Niente si perde e niente marcisce.
- **Yrsa**: vende al prezzo del lavoro (`Worth`, stessi numeri di `balance_report.gd`: lo controlla `test_trader.gd`), compra al 35%. Comprare e rivendere ci perde sempre. Niente si trova solo da lei. Mette prima quello che serve al pezzo segnato e al prossimo gradino del focolare. L'occasione è un materiale di una terra più avanti.
- **Nessuno blocca.** I corpi non hanno collisione, scelgono una casella libera lontana da stazioni, bauli e porte, e si spostano se ci si costruisce sopra (`FolkCamp`).
- A ogni ritorno uno di loro dice una riga, mai la stessa due volte di fila. Finita la saga chiamano il giocatore col nome scelto.

- **I racconti** (2026-12-25, testi di Claude, da confermare): **parlandoci**, una volta a viaggio, ognuno dice un pezzo di quello che si ricorda dei tempi della canzone (`PersonData.tales`, tre a testa, in ordine, una volta sola; `Folk.talk`). È la storia di Ásta da chi in quel verso non ci stava: «Il capobranco l'ho preso io, quell'inverno. La canzone dice Vemund.» Restano nel Diario. Bersi comincia quando gli torna il nome. Odd aspetta un amico, Grim (`missed`, `thanks`): trovato, ringrazia una volta sola ([progression.md](progression.md) → «I cinquanta»).

## Bersi

- **Il nome.** Arriva senza: è «Il taglialegna» e lo dice («Non so come mi chiamo. So da che parte cade un albero.»), e finché il capanno manca lo chiede, una volta sì e una no (`PersonData.asks`). Al primo ritorno dopo la caduta di re Vemund gli torna, e lo dice **una volta sola**; da lì ovunque è «Bersi, il taglialegna». Chi lo accoglie a re già caduto lo sente presentarsi col nome. In `PersonData`: `named_by`, `unnamed`, `unnamed_lines`, `found_name`, `news_text_named`; in codice sempre `Folk.name_of` / `Folk.full_name`, mai `display_name`.
- **Al lavoro.** Sta accanto al capanno (`build_woodcutter`) e ci va da solo appena lo si costruisce; senza, al focolare. Dal focolare 5 i capanni possono essere due (2026-12-28): lui sta accanto a uno, le cataste crescono tutte e due e la ciotola resta una. Finché la catasta ha posto spacca ciocchi (`WoodcutterPerson`, colpo e suono solo da vedere: la legna la conta `Woodcutter`), più adagio se non ha mangiato. Catasta piena, niente capanno o assalto: si siede sul ceppo e l'accetta sparisce.
- **La scheda** (`WoodcutterCard`, dal capanno o parlandogli): catasta (due affiancate con due capanni) e «Prendi la legna»; il cibo, un tocco = uno; «Può prendere la carne cruda dai bauli (ne lascia 5)»; ceppo grande e tettoia, fatti o col focolare che li apre. **Mai un avviso per il cibo**: senza, la scheda dice solo che lavora lo stesso. Senza capanno: materiali e «Segna», o «Mettilo nella base» se è già nello zaino.
- Le regole (ritmo, cibo, tetti) stanno in [gameplay.md](gameplay.md) → «La casa che lavora».

## Per aggiungere una persona

`PersonData` in `data/folk/`, scena in `game/world/folk/people/`, ritratto 420×480 con `tools/godot/make_folk_portraits.gd -- <id>`, la cosa che fa in `folk.gd`. Il viso si fa con `tools/blender/face_variant.py`, capelli e barba con `hair_styles.py` (skill `asset-hair`). Chi cambia mestiere secondo la casa estende `Person` (`_settle`, `look_around`), come `WoodcutterPerson`. Prove: `test_folk.gd`, `test_trader.gd`, `test_homestead_ui.gd`.

## Decisioni (di Claude, 2026-12-22, da confermare)

- Il 2026-12-18 il villaggio che cresce era stato **scartato per ora perché caro da fare da soli**. Questa è una versione piccola: cinque persone, corpi e vestiti che il gioco aveva già, niente lavori da assegnare (Bersi ne fa uno solo, il suo). Se non piace si toglie il nodo `Folk` dalla base e nessun altro sistema ne risente.
- Scartati: incarichi e turni, fame degli abitanti, reclutamento a pagamento.

## Da fare

- Visi, capelli e ritratti da approvare (rifatti il 2026-12-25).

Viso, capelli e barba: ognuno i suoi dal 2026-12-25 (`char_body_folk_<nome>_model_v01.glb`), prima erano cinque copie del PG ricolorate → `docs/character.md` → «Capelli, barbe e visi».
