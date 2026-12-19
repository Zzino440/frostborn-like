# Economia: tempi, quantità, costi, durabilità

Decisioni dell'utente del 2026-12-18. Un solo metodo da cui escono costi, rese, tempi delle stazioni e durabilità: i contenuti nuovi (rame, acciaio, zone, attrezzi, armature) si tarano con le stesse regole e si controllano con `tools/godot/balance_report.gd`.

## Principio: grind onesto (scelta dell'utente del 2026-12-18) — vale per ogni contenuto

Il gioco sarà gratuito con acquisti solo estetici (`TODO.md` → «Aggancio del gioco»). Il grind **non si toglie**: in un survival senza scorciatoie a pagamento è il contenuto stesso e ciò che fa tornare per mesi. Ma **non si ottiene alzando le quantità**: i costi restano quelli del ritmo medio qui sotto (prova del 2026-12-18: costi ×3–5 «decisamente esagerato», anche +30% «troppo»; spada, baule e il resto restano come sono). Il grind in più arriverà **dai contenuti che si aggiungono** (livelli, zone, armature, l'inverno) e da modi di rendere più impegnativo costruire che non siano «più materiali» (es. banco e fucina: come renderli più impegnativi è da decidere). Regole:

- **Mai un muro.** Nessun punto in cui si sta fermi senza poter fare niente di utile, nessuna energia, nessun timer che blocca il gioco. Non c'è niente in vendita che lo accorci, e nessun numero va tarato «perché qualcuno paghi».
- **Sempre un obiettivo vicino e uno lontano.** A ogni momento: una cosa raggiungibile entro una sessione (15–20 min) e una grande a più sessioni di distanza. Se manca quella vicina, il grind diventa noia.
- **Dove sta il grind:** contenuti nuovi in fila (ogni livello chiede una zona nuova, regola 2), stazioni lunghe, scarsità per zona, consumi (durabilità, sacco della morte, e poi la legna del focolare d'inverno). **Non** in più colpi per lo stesso nodo né in quantità gonfiate delle ricette che ci sono.
- **Il grind ha uno scopo.** Si raccoglie per qualcosa che si vede (la base che cresce, un livello nuovo, prepararsi all'inverno), mai per far salire un numero e basta.
- **Profondità, non difficoltà** (precisazione dell'utente del 2026-12-19): il gioco si fa più ricco con **più tipi di materiale, catene di prodotti intermedi, strade alternative e scelte** (da capire), mai togliendo risorse dal mondo o alzando le quantità. Un materiale nuovo entra al posto di una parte di quelli che ci sono, così il costo attivo resta quasi uguale. Proposta di partenza: `docs/research/materiali-stratificati.md`.
- **Inizio veloce.** La prima mezz'ora resta rapida (attrezzi di pietra, casetta, primo baule): il giocatore deve agganciarsi.

Da decidere: se le stazioni lavorano anche a gioco chiuso (tornare e trovare il lavoro fatto è il grind più gentile per un gioco da telefono).

## Decisioni

| Decisione | Scelta | Perché | Da rivedere quando |
|---|---|---|---|
| Ritmo | **Medio**, confermato il 2026-12-18 dopo la prova del «grind onesto» (tempo di gioco cumulativo): attrezzi di pietra ~3 min, stanza e baule ~15 min, banco e fucina ~30–40 min, primo attrezzo di ferro ~1 h, set di ferro ~2–3 h | sessioni da telefono di 15–20 min: ogni sessione porta a qualcosa | prova F5 cronometrata, contenuti nuovi |
| Dove sta la lentezza | **Stazioni lunghe** (lavorano anche da lontano) e **scarsità per zona**; non più colpi per nodo | aspettare senza fare nulla non annoia, ripetere lo stesso colpo sì | — |
| Durabilità | **Si rompe e si rifà**: barra che scende a ogni uso, avviso al 20%, a zero l'oggetto sparisce. Ogni attrezzo rende ~10 volte il suo costo prima di rompersi | consumo continuo di risorse, nessuna schermata in più | se rifarli diventa noioso: riparazione al banco |
| Varietà | **Materiali stratificati** (2026-12-19): fibre, fune, ossa, materiali solo dai bauli, chiodi, tessuto sostituiscono parte di legna e pietra nelle ricette; la fucina chiede minerale grezzo | profondità, non difficoltà (`docs/gameplay.md` → «Materiali stratificati, fase A») | dopo la fase A in gioco |
| Morte | **Sacco da recuperare**: lo zaino resta in un sacco dove sei morto; in una zona finché non esci, nella base finché non lo svuoti. Vestiti e arma in mano restano come oggi | sfidante ma non frustrante: torni a prenderlo rischiando | — |

Durabilità e sacco sono **da costruire** (`TODO.md`): qui ci sono già le regole e i numeri.

## Prezzi delle risorse grezze

Secondi di lavoro attivo per un pezzo (colpi ~1,2 s, spostamento tra i nodi, quota del viaggio in zona e del rischio). Stanno in `PRICES` di `balance_report.gd`.

| Risorsa | Prezzo | Da cosa |
|---|---|---|
| Legna, pietra | 4,5 s | nodi da 1 pezzo a colpo (pino base 4 colpi, secco 3, spezzato 2; calcare 4), vicini tra loro |
| Ramo, sasso a terra | ~4 s | solo spostamento (stessi oggetti: legna e pietra) |
| Minerale di ferro | 40 s | 1–2 giacimenti a visita in Pietraia (4 minerale l'uno: 4 colpi × 1, scelta dell'utente del 2026-12-18; erano 8 a 20 s), lupi |
| Minerale di rame | 25 s (provvisorio) | zone arancioni |
| Pelle di lupo | 45 s | un lupo |

## Regole

1. **Costo attivo** di un oggetto = somma dei prezzi dei materiali (anche attraverso i lavorati: un asse costa 2 legna = 9 s).
2. **Livelli**: ogni livello costa ~2,5–3× il precedente e chiede un materiale di una zona nuova.
3. **Stazioni**: un prodotto richiede ~1–1,5× il prezzo attivo dei suoi ingredienti (assi 15 s, cuoio 60 s, lingotto 90 s): la stazione non è il collo di bottiglia, ma si aspetta.
4. **Durabilità**: usi = 10 × costo attivo dell'attrezzo ÷ valore di un colpo (prezzo di quello che rende). Piccone di pietra ~100 colpi, di ferro ~400; armi: colpi a segno, stesso conto (lancia ~100, spada ~400).
5. **Zone**: un ingresso dà ~1/3 di zaino del materiale tipico della zona. Bosco di pini: pini fitti, 6 rocce, 15 raccoglibili. Pietraia: 1–2 giacimenti di ferro (decisione dell'altra sessione, `docs/world.md` → «Pietraia, cosa la distingue»).
6. **Traguardi**: il lavoro attivo è circa metà del tempo di gioco (il resto è camminare, esplorare, combattere, aspettare); le fasce in `balance_report.gd` sono quindi la metà del ritmo.

## Numeri (2026-12-18)

| Cosa | Costo | Tempo | Attivo |
|---|---|---|---|
| Piccone di pietra | 4 legna + 6 pietra | 2,5 s | 45 s |
| Accetta di pietra | 5 legna + 3 pietra | 2,5 s | 36 s |
| Lancia | 6 legna + 2 pietra | 2,5 s | 36 s |
| Pavimento / muro di legno (anche porta e finestra) | 4 / 6 legna | — | 18 / 27 s |
| Pavimento / muro di assi (livello 2) | 4 / 6 assi | — | 36 / 54 s |
| Baule | 15 legna | 3 s | 68 s |
| Banco | 25 legna + 10 pietra | 4 s | 158 s |
| Fucina | 10 legna + 30 pietra | 4 s | 180 s |
| Assi (banco) | 2 legna → 1 | 15 s | 9 s |
| Cuoio (banco) | 1 pelle → 1 | 60 s | 45 s |
| Lingotto (fucina) | 2 minerale + 1 legna → 1 (erano 3 fino al 2026-12-18: con 4 minerale a roccia il piccone di ferro usciva di fascia) | 90 s | 85 s |
| Piccone / accetta di ferro | 5 lingotti + 3 legna + 2 cuoio | 4 s | 526 s |
| Spada di ferro | 6 lingotti + 2 cuoio | 5 s | 597 s |

Traguardi (lavoro attivo, `balance_report.gd` → `BALANCE ok`): attrezzi di pietra 2 min, stanza 2×2 e baule 5,9 min, banco e fucina 5,6 min, piccone di ferro 8,8 min (+ 7,5 min di fucina), set di ferro 18,7 min (dal 2026-12-18, ferro a 4 per roccia e lingotto a 2 minerale). (Il 2026-12-18 provati costi ×3–5 e +30%: troppo, tornati a questi.)

## Bottino delle rovine (2026-12-18)

Baule nel 35% delle rovine (1–2 a visita, `docs/world.md` → «Mappe più vive»): ~0,5 bauli a visita. Solo risorse lavorate (il valore è il lavoro attivo più l'attesa alla stazione risparmiata), e solo di materiali della zona (regola 2: niente ferro né cuoio prima della Pietraia).

| Zona | Dentro | Valore medio di un baule | A visita |
|---|---|---|---|
| Bosco di pini | 2–4 assi | 27 s attivi (+45 s di banco) | ~14 s |
| Pietraia | 2–4 assi; cuoio 1 al 40%; lingotto 1 al 15% | 55 s attivi (+~90 s di stazioni), al massimo 146 s | ~29 s |

Una visita rende diversi minuti di lavoro attivo nel materiale della zona: il baule ne è pochi punti percentuali, un premio per la deviazione e non una scorciatoia. Tabelle in `ZoneProps` delle scene delle zone.

## Come si tara un contenuto nuovo

1. Risorsa grezza nuova → prezzo in `PRICES` (da colpi, scarsità della zona, rischio).
2. Ricetta o pezzo → costo scelto con le regole 1–3, `craft_time` con la regola 3 se è di stazione.
3. Attrezzo o arma → durabilità con la regola 4.
4. Lanciare `Godot --headless --path . --script tools/godot/balance_report.gd`: se serve, un traguardo nuovo in `MILESTONES`.
5. Dopo la prova F5 si ritocca prima il prezzo di base (o la fascia), non i costi uno per uno.

## Da fare
- ~~Prova F5 cronometrata con una partita nuova~~ (provata su PC e telefono, detto dall'utente il 2026-12-18).
- Decidere come rendere banco e fucina più impegnativi senza alzare le quantità (vedi «Principio: grind onesto»).
- Durabilità e sacco della morte (`TODO.md`).
