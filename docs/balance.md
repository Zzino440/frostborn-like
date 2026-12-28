# Economia: tempi, quantità, costi, durabilità

Decisioni dell'utente del 2026-12-18. Un solo metodo da cui escono costi, rese, tempi delle stazioni e durabilità: i contenuti nuovi (rame, acciaio, zone, attrezzi, armature) si tarano con le stesse regole e si controllano con `tools/godot/balance_report.gd`.

## Principio: grind onesto (scelta dell'utente del 2026-12-18) — vale per ogni contenuto

Il gioco sarà gratuito con acquisti solo estetici (`TODO.md` → «Aggancio del gioco»). Il grind **non si toglie**: in un survival senza scorciatoie a pagamento è il contenuto stesso e ciò che fa tornare per mesi. Ma **non si ottiene alzando le quantità**: i costi restano quelli del ritmo medio qui sotto (prova del 2026-12-18: costi ×3–5 «decisamente esagerato», anche +30% «troppo»; spada, baule e il resto restano come sono). Il grind in più arriverà **dai contenuti che si aggiungono** (livelli, zone, armature, l'inverno) e da modi di rendere più impegnativo costruire che non siano «più materiali» (es. banco e fucina: come renderli più impegnativi è da decidere). Regole:

- **Mai un muro.** Nessun punto in cui si sta fermi senza poter fare niente di utile, nessuna energia, nessun timer che blocca il gioco. Non c'è niente in vendita che lo accorci, e nessun numero va tarato «perché qualcuno paghi».
- **Sempre un obiettivo vicino e uno lontano.** A ogni momento: una cosa raggiungibile entro una sessione (15–20 min) e una grande a più sessioni di distanza. Se manca quella vicina, il grind diventa noia.
- **Dove sta il grind:** contenuti nuovi in fila (ogni livello chiede una zona nuova, regola 2), stazioni lunghe, scarsità per zona, consumi (durabilità, sacco della morte, e poi cibo e rimedi per le uscite lunghe). **Non** in più colpi per lo stesso nodo né in quantità gonfiate delle ricette che ci sono.
- **Il grind ha uno scopo.** Si raccoglie per qualcosa che si vede (la base che cresce, un livello nuovo, un re da affrontare), mai per far salire un numero e basta.
- **Profondità, non difficoltà** (precisazione dell'utente del 2026-12-19): il gioco si fa più ricco con **più tipi di materiale, catene di prodotti intermedi, strade alternative e scelte** (da capire), mai togliendo risorse dal mondo o alzando le quantità. Un materiale nuovo entra al posto di una parte di quelli che ci sono, così il costo attivo resta quasi uguale. Proposta di partenza: `docs/research/materiali-stratificati.md`.
- **Inizio veloce.** La prima mezz'ora resta rapida (attrezzi di pietra, casetta, primo baule): il giocatore deve agganciarsi.
- **L'equipaggiamento migliore si deve volere** (scelta dell'utente del 2026-12-27): «necessario impegnarsi», «passare da un item all'altro sia un vero salto», anche solo per girare nelle zone. La difficoltà viene da quanto fanno male i nemici e da quanto spesso colpiscono, **non dalla vita**: niente spugne, con l'arma giusta un nemico comune cade in 2–4 s, uno forte in 4–8, un re in circa un minuto.
- **Prima si consolida, poi si aggiunge** (stesso giorno): si bilancia e si rende più complesso quello che c'è. In sospeso per scelta sua: tempra, grandi opere, unguenti per le armi, creature nuove.

Le stazioni lavorano **anche a gioco chiuso** (deciso il 2026-12-21, → «Stazioni a gioco chiuso»).

## Decisioni

| Decisione | Scelta | Perché | Da rivedere quando |
|---|---|---|---|
| Ritmo | **Medio**, confermato il 2026-12-18 dopo la prova del «grind onesto» (tempo di gioco cumulativo): attrezzi di pietra ~3 min, stanza e baule ~15 min, banco e fucina ~30–40 min, primo attrezzo di ferro ~1 h, set di ferro ~2–3 h | sessioni da telefono di 15–20 min: ogni sessione porta a qualcosa | prova F5 cronometrata, contenuti nuovi |
| Dove sta la lentezza | **Stazioni lunghe** (lavorano anche da lontano) e **scarsità per zona**; non più colpi per nodo | aspettare senza fare nulla non annoia, ripetere lo stesso colpo sì | — |
| Durabilità | **Si rompe e si rifà**: barra che scende a ogni uso, avviso al 20%, a zero l'oggetto sparisce. Ogni attrezzo rende ~10 volte il suo costo prima di rompersi | consumo continuo di risorse, nessuna schermata in più | se rifarli diventa noioso: riparazione al banco |
| Consumo dei vestiti e riparazione (2026-12-25, richiesta dell'utente di dare una durabilità anche ai vestiti; regole e numeri di Claude, da confermare) | I vestiti si consumano coi colpi presi, **non spariscono mai**: a zero danno la metà. Vestiti, armi e attrezzi **si riparano a casa**, un materiale solo per oggetto (→ «I vestiti si consumano», «Riparare») | chi schiva spende meno; un pezzo della crescita non si perde per un colpo sfortunato; riparare conviene sempre rispetto a rifare | prova F5: se si nota poco o se pesa |
| Varietà | **Materiali stratificati** (2026-12-19): fibre, fune, ossa, materiali solo dai bauli, chiodi, tessuto sostituiscono parte di legna e pietra nelle ricette; la fucina chiede minerale grezzo | profondità, non difficoltà (`docs/gameplay.md` → «Materiali stratificati, fase A») | dopo la fase A in gioco |
| Morte | **Sacco da recuperare**: lo zaino resta in un sacco dove sei morto; ~~in una zona finché non esci~~ dal 2026-12-22 aspetta anche le visite dopo (di Claude, da confermare), nella base finché non lo svuoti. Vestiti e arma in mano restano come oggi | sfidante ma non frustrante: torni a prenderlo rischiando | — |

Durabilità costruita (`ItemData.durability`, barra sulle caselle, avviso al 20%, a zero armi e attrezzi spariscono; regola 4 e tabelle qui sotto).

## Prezzi delle risorse grezze

Secondi di lavoro attivo per un pezzo (colpi ~1,2 s, spostamento tra i nodi, quota del viaggio in zona e del rischio). Stanno in `PRICES` di `balance_report.gd`.

| Risorsa | Prezzo | Da cosa |
|---|---|---|
| Legna, pietra | 4,5 s | nodi da 1 pezzo a colpo (pino base 4 colpi, secco 3, spezzato 2; calcare 4), vicini tra loro |
| Semi di bacche e di fibra | 6 s | uno ogni quattro prese; uguale in `Worth.RAW` |
| Ramo, sasso a terra | ~4 s | solo spostamento (stessi oggetti: legna e pietra) |
| Minerale di ferro | 40 s | 1–2 giacimenti a visita in Pietraia (4 minerale l'uno: 4 colpi × 1, scelta dell'utente del 2026-12-18; erano 8 a 20 s), lupi |
| Minerale di rame | 50 s (2026-12-22, era 25 provvisorio) | Gola rocciosa, col piccone di ferro: pochi giacimenti, orsi e predoni attorno |
| Legno duro | 12 s (2026-12-22) | pini neri del Bosco cupo e della Foresta morta, solo con l'accetta di ferro |
| Pelliccia d'orso | 70 s (2026-12-22) | un orso delle terre arancioni |
| Argento dei tumuli | 60 s (2026-12-22) | re e urne dei tumuli: il motivo per tornarci |
| Cristallo di gelo | 60 s (2026-12-22) | vene di gelo delle terre rosse |
| Scheggia runica | 90 s (2026-12-22) | guardie dei tumuli nelle terre rosse |
| Pelle di lupo | 45 s | un lupo (dal 2026-12-21 pelle al 40%, ma i lupi sono 3–4 nel bosco e 2–3 nella Pietraia a ogni ingresso: le pelli per visita restano ~quelle di prima, prezzo invariato) |
| Fibre, bacche | 3 s | ciuffi e cespugli a mano, 2 pezzi a tocco (2026-12-19). **Regola (2026-12-22): ogni terra verde basta a sé per le prime cure** (almeno 6 unguenti a visita, d'inverno la metà) |
| Porcini · cappelli rossi | 3 s · 12 s (2026-12-25) | ai piedi degli alberi, 2 pezzi a tocco: i porcini come le bacche; i rossi pochi e solo dopo il primo re, come il legno duro. Piatti: zuppa 16,5 s, infuso 40,5 s |
| Ossa | 20 s | 1 a lupo (dal 2026-12-21; erano 2), con carne, pelle al 40% e fune al 20%; 2 a draugr, con fune al 40%, tessuto al 30% e un rottame di ferro al 10% (~47 s di bottino, 2026-12-21) |
| Resina, rottami di ferro | 20 s | resina e rottami dai bauli delle rovine (bosco; Pietraia): metà di un minerale, un premio e non una scorciatoia. Dal 2026-12-21 un rottame raro anche dai draugr della Pietraia (10%, scelta dell'utente: il ferro resta del minerale) |
| Anelli di ferro | 60 s (2026-12-28) | **solo trovati**: 2 dal morto col nome di ogni cripta arancione o rossa, 1 ogni tanto nei bauli buoni e sorvegliati di quelle terre, finché lo zaino da viaggio non è fatto. Il prezzo è quello di un cristallo di gelo: due cripte fanno uno zaino |
| Strisce di pelle | 15 s | bauli della Pietraia; stesso prezzo della strada del banco (1 cuoio, 45 s → 3) |

## Regole

1. **Costo attivo** di un oggetto = somma dei prezzi dei materiali (anche attraverso i lavorati: un asse costa 2 legna = 9 s).
2. **Livelli**: ogni livello costa ~2,5–3× il precedente e chiede un materiale di una zona nuova.
3. **Stazioni**: un prodotto richiede **~3×** il prezzo attivo dei suoi ingredienti, arrotondato (assi 30 s, cuoio 2 min 15, lingotto 4 min 15; dal 2026-12-21, prima 1–1,5×): si carica la stazione e intanto si va in zona o si chiude il gioco. Il Crafting a mano (pannello C) resta di pochi secondi.
4. **Durabilità**: usi = 10 × costo attivo dell'attrezzo ÷ valore di un colpo (prezzo di quello che rende). Attrezzi di pietra 100 colpi, di ferro 400, rinforzati 800. Armi, colpi a segno: lancia 200, lancia d'osso 260, grado 3 520 e grado 4 800 (oggi nessuna da creare); spada e ascia di più perché colpiscono più spesso (sotto, «Armi»). ~~I vestiti non si rompono: sono il punto fermo della crescita~~ Dal 2026-12-25 anche i vestiti si consumano, ma restano: → «I vestiti si consumano».
5. **Zone**: un ingresso dà ~1/3 di zaino del materiale tipico della zona. Bosco di pini: pini fitti, 6 rocce, 15 raccoglibili. Pietraia: 1–2 giacimenti di ferro (decisione dell'altra sessione, `docs/world.md` → «Pietraia, cosa la distingue»).
6. **Traguardi**: il lavoro attivo è circa metà del tempo di gioco (il resto è camminare, esplorare, combattere, aspettare); le fasce in `balance_report.gd` sono quindi la metà del ritmo.
7. **Aiuti** (orto, taglialegna; 2026-12-22, → «Aiuti: quanto coprono»). Si automatizza solo il materiale dell'**anello prima**: mai minerali, argento, cristalli, schegge, pelli, ossa. Un aiuto copre **al massimo il 90%** del bisogno nell'atto in cui si completa, si riempie in **4–10 ore** e poi aspetta, si ripaga in **1–5 carichi**. Un tocco ritira tutto, il cibo non è mai obbligatorio (parole dell'utente: «non deve diventare un peso»), quello che fanno gli altri non dà Fama. Li controlla la sezione AIUTI di `balance_report.gd`.

## Numeri (2026-12-18, materiali stratificati dal 2026-12-19)

| Cosa | Costo | Tempo | Attivo |
|---|---|---|---|
| Piccone di pietra | 4 legna + 6 pietra | 2,5 s | 45 s |
| Accetta di pietra | 5 legna + 3 pietra | 2,5 s | 36 s |
| Lancia | 6 legna + 2 pietra | 2,5 s | 36 s |
| Pavimento / muro di legno (anche porta e finestra) | 4 / 6 legna | — | 18 / 27 s |
| Pavimento di assi / muro di assi (livello 2; muro anche porta e finestra) | 4 assi / 4 assi + 1 chiodo (era 6 assi) | — | 36 / 58 s (era 54) |
| Baule | 10 legna + 4 fibre + 1 fune (era 15 legna) | 3 s | 66 s (era 68) |
| Banco del falegname (gradino 1) | 20 legna + 8 pietra + 4 fune (era 25 + 10) | 4 s | 162 s (era 158) |
| Fucina (gradino 2) | 4 assi + 16 pietra + 2 minerale di ferro (era 8 legna, 2026-12-21): dopo la prima Pietraia | 4 s | 188 s |
| Rastrelliera da concia (gradino 3, 2026-12-21) | 6 assi + 2 lingotti + 4 funi + 4 ossa | 4 s | 339 s |
| Telaio (gradino 4) | 10 assi + 3 lingotti + 2 resina + 4 ossa + 4 rottami (resina 4 fino al 2026-12-22: con ~0,45 a visita erano 9 uscite solo per lei, un muro) | 4 s | 544 s |
| Paiolo (gradino 3) / incudine (5) / pietra delle rune (6), 2026-12-22 | 3 lingotti + 4 legna + 6 pietra / 8 lingotti + 4 assi dure + 12 pietra / 24 pietra + 4 lingotti di rame + 3 argento | 4–5 s | 298 / 826 / 706 s |
| **Zaino da viaggio** (raro, livello 15, 2026-12-28): da 20 a **25 caselle**, due volte lo zaino base (+10 sulle 15 di partenza, al posto delle 5 del primo). Ricetta dal riferimento dell'utente (20 tessuto spesso, 15 pelle, 4 strisce, 4 viti ad anello) riportata alla nostra scala | 8 tessuto spesso + 6 cuoio + 4 strisce + 4 anelli di ferro | 4 s | 666 s |
| Zaini dopo il primo: **tolti il 2026-12-28** (di cuoio 25 caselle, del guardiano 30, del custode 35), scelta dell'utente: confermato solo il primo, gli altri si rifanno. I numeri di allora: livelli 10 / 15 / 20 | 4 cuoio + 4 strisce + 2 funi + 4 chiodi / 2 pelli d'orso + 4 cuoio + 2 rame + 2 funi / 6 cuoio + 2 acciaio + 3 cristalli di gelo + 2 argento | 4 s | 347 / 547 / 979 s |
| Fune (a mano) | 3 fibre → 1 | 2,5 s | 9 s |
| Unguento / bende (a mano) | 2 fibre + 2 bacche / 2 tessuto + 1 fune | 2,5 s | 12 / 21 s |
| Tessuto (telaio) | 2 fibre → 1 | 20 s | 6 s |
| Tessuto spesso (telaio, livello 15) | 2 tessuti → 1 | 40 s | 12 s |
| Strisce di pelle (conceria) | 1 cuoio → 3 | 2 min 15 | 15 s |
| Chiodi (fucina) | 1 lingotto + 1 legna → 4 | 4 min 30 | 22 s |
| Lingotto dai rottami (fucina) | 4 rottami + 1 legna → 1 (seconda strada) | 4 min 15 | 85 s |
| Assi (banco del falegname) | 2 legna → 1 | 30 s | 9 s |
| Cuoio (conceria) | 1 pelle → 1 | 2 min 15 | 45 s |
| Lingotto (fucina) | 2 minerale + 1 legna → 1 (erano 3 fino al 2026-12-18: con 4 minerale a roccia il piccone di ferro usciva di fascia) | 4 min 15 | 85 s |
| Piccone / accetta di ferro | 4 lingotti + 2 assi + 4 chiodi + 4 strisce di pelle (era 5 lingotti + 3 legna + 2 cuoio) | 4 s | 505 s (era 526) |
| Spada di ferro | 5 lingotti + 1 asse + 4 chiodi + 4 strisce di pelle (era 6 lingotti + 2 cuoio) | 5 s | 581 s (era 597) |

Traguardi dal 2026-12-21 (progressione delle stazioni): conceria e piccone di ferro 14,1 min (fascia 10–18), telaio e bende 9,8 min (fascia 8–15, telaio da metà gioco), primo zaino 7,7 min (conceria + zaino; il tessuto prima del telaio viene dai draugr); gli altri invariati, `BALANCE ok`.

Traguardi (lavoro attivo, `balance_report.gd` → `BALANCE ok`): attrezzi di pietra 2 min, stanza 2×2 e baule 5,9 min, banco e fucina 5,8 min (la fucina dopo la prima Pietraia), piccone di ferro 8,4 min (+ fucina), telaio e 2 bende 9,8 min (fascia 8–15), set di ferro 18,1 min (2026-12-19; costi attivi tutti entro ±10% di prima). Nel conto la seconda strada del lingotto (rottami) non sostituisce la prima: stesso costo, 85 s. (Il 2026-12-18 provati costi ×3–5 e +30%: troppo, tornati a questi.)

## Cure (2026-12-27)

Richieste dell'utente: «da una cura all'altra» dev'esserci un vero salto; sistemare quelle che ci sono «senza aggiungerne troppe», le prime meno efficaci, le bende nettamente meglio. Una sola cura nuova, l'ultima. Numeri di Claude, da provare con F5.

| Cura | Vita (secondi) | Prima | Prezzo | Da quando |
|---|---|---|---|---|
| Carne cruda | 15 (3) | 25 | — | primo lupo |
| Unguento | 12 (2) | 15 | 12 s | subito |
| Carne arrosto · brodo d'ossa | 25 (4) | 35 · 30 | 5 s e 1 carne · 65 s | focolare · paiolo |
| Carne affumicata · zuppa di porcini | 30 (4 · 5) | 40 · 40 | 34 s e 2 carni · 17 s | paiolo |
| Stufato del cacciatore | 45 (6) | 60 | 5 s e 2 carni | paiolo |
| **Bende** | **65 (5)** | 50 | 21 s | telaio (livello 12); prima si trovano |
| **Pozione di gelo** (nuova, epica) | **100, subito** | — | 89 s: 1 idromele + 1 cristallo di gelo | livello 18, terre rosse |

- **Conta quale si porta, non quante**: nello scontro una cura ogni 6 s (`Player.CURE_EVERY`, [combat.md](combat.md) → «Mangiare e curarsi»). In 6 s un unguento rende 12, una benda 65: con le bende uno scontro lungo si regge, con gli unguenti no. L'unguento resta la rete di sicurezza dopo lo scontro.
- **I piatti curano meno delle bende e danno un effetto**: si mangiano prima, non durante.
- **Regola per una cura nuova**: rende almeno una volta e mezza quella del gradino prima, o fa un'altra cosa; mai una via di mezzo in più.
- Prove: `test_battle_runes.gd` (attesa fra due cure, pozione subito), `test_cooking.gd`.

**Coi re**: le cure nuove li lasciavano facili (sei vittorie su sei col grado giusto), quindi lo stesso giorno i re sono diventati più duri → «I re misurati». Lì ogni scontro costa 4–6 cure a chi vince: si parte con le bende, non con gli unguenti.

## Quattro gradi di equipaggiamento (2026-12-22)

La spina dorsale della progressione (`docs/progression.md`): ogni anello di terre dà i materiali del grado che serve per l'anello dopo. **Dal secondo grado il pezzo vecchio è un ingrediente**: un pezzo non si butta mai, diventa quello nuovo. Se è addosso o in mano lo si migliora lì (`Crafting.craft_for`), senza passare dallo zaino.

| Grado | Vestiti | Armi | Stazione | Livelli | Forza | Difesa / riduzione | Vestiti, attivo | Arma, attivo |
|---|---|---|---|---|---|---|---|---|
| 1 cacciatore | pelle, ossa, fune, tessuto | lancia d'osso | a mano | 2–5 | 20 | 8 / **15%** | 6,2 min | 2,1 min |
| 2 battitore o veterano | + lingotti, chiodi, cuoio | spada di ferro, seax, ascia da guerra | fucina | 8–11 | 40 | 12 / **30%** | 16,2 min | 9,7–11,2 min |
| 3 esploratore o corvo | + rame, argento, pelliccia d'orso (corvo: ferro al suo posto) | spada e arco del corvo (lancia e ascia: buco, sotto) | incudine; stivali e guanti alla fucina | 13–17 | 60 | 16 / **45%** | 41,6 min | 14,5–28,5 min |
| 4 signore dei lupi o jarl (armi: solo il martello di Ketill) | + acciaio, schegge runiche, argento (lupo: anche pelli di lupo; jarl: rame) | nessuna da creare | pietra delle rune; stivali e bracciali all'incudine | 19–22 | 80 | 20 / **60%** | 110 min | 43–74 min |

**Guardiano e custode delle rune sono stati tolti** (2026-12-28, scelta dell'utente: roba fatta col metodo vecchio, si rifà la scala un passo alla volta). Via i capi e le armi `warden` e `runekeeper` e gli zaini dopo il primo. **Buchi lasciati apposta**, da riempire con le cose nuove: dal 2026-12-28 il grado 3 ha di nuovo una spada, quella del corvo; mancano lancia e ascia del grado 3 e ogni arma da creare del grado 4 (130 danni al secondo), dove c'è solo il martello di Ketill dal Fabbro; la lancia d'osso e l'ascia da guerra non diventano niente; ~~lo Zaino si ferma a 20 caselle~~ (zaino da viaggio, 25, dal 2026-12-28); il livello 24 non apre niente. Premi dei re provvisori: Skarde il cappuccio del lupo, il Senza Nome elmo e braghe dello jarl. I numeri qui sotto misurati «col grado 3» o «col grado 4» sono di prima, con le armi tolte → «I re misurati», `TODO.md` → «Scala di progressione da rifare».

- **Ogni grado toglie 15 punti in più ai colpi** (2026-12-27, l'utente: «passare da un item all'altro sia un vero salto»; prima 15 · 22 · 30 · 37%, e a chi schivava bene l'abito non serviva) e i nemici picchiano in proporzione. Col grado giusto si sente poco più di prima, con uno in meno si perde quasi il doppio, con due circa il triplo → «Quanto costa uno scontro». In percentuale e non in punti di difesa: tanta difesa fissa renderebbe innocui i nemici delle terre verdi che tornano più avanti. Divisa fra i capi: elmo e bracciali 4 · 6 · 8%, giacca 10 · 15 · 20%, braghe e stivali 6 · 9 · 12%. Tetto con rune e doni 75% (`Health.MAX_REDUCTION`).
- **Due vestiti del grado 2** (2026-12-24, serie del guerriero): il veterano (`bulwark`) sta accanto al battitore, stessi livelli, stazione, difesa, Forza e segni. Finché la serie non è finita è una scelta d'aspetto; poi «Armature per tipo», qui sotto. Costa più ferro e meno cuoio: oltre ai pezzi da cacciatore, 13 minerali di ferro contro 9 e una pelle contro quasi 5. Lavoro attivo 16,3 min contro 16,2. I bauli danno i pezzi pronti di tutti e due e quanto spesso non cambia.
- **Vestiti del grado 3** (scelta dell'utente del 2026-12-23): dell'esploratore (`explorer`) al posto del guardiano, con gli stessi costi, livelli, difesa e Forza. Dal 2026-12-28 il guardiano non c'è più: chi lo portava (predoni, guardie, tre abitanti) ha capi del cacciatore, del battitore, del veterano, del corvo.
- **Due vestiti del grado 3** (2026-12-24, il raro della serie del guerriero): il corvo (`raven`) sta accanto all'esploratore, stessi livelli, stazioni, difesa, Forza e segni. Parte dai pezzi del veterano. Stesso rame (9 lingotti) e stesso argento (2); al posto di 4 pellicce d'orso e 4 cuoi, 2 lingotti di ferro e 13 chiodi (una decina di minerali). Lavoro attivo 41,6 min per tutti e due. Chi va di ferro non ha bisogno degli orsi per vestirsi: gli serve ancora il legno duro per gli attrezzi. I bauli danno i pezzi pronti di tutti e due e quanto spesso non cambia. Dai pezzi del corvo si sale allo jarl, da quelli dell'esploratore al signore dei lupi.
- **Due vestiti del grado 4** (dal 2026-12-28, senza il custode; il testo che segue è di quando erano tre, coi costi misurati su di lui) (scelta dell'utente del 2026-12-24: «accanto al custode», livelli, costi e difesa uguali): il signore dei lupi (`wolf`) sta accanto al custode, stessi livelli, stazioni, difesa, Forza e segni. È una scelta d'aspetto, non di forza. Nei capi col pelo le pelli di lupo prendono il posto di una scheggia runica (cappuccio, guanti, stivali) o della pelliccia d'orso (giacca); le braghe costano uguale. Lavoro attivo 109,9 min contro 110,0. Dal 2026-12-25 c'è anche lo jarl (`jarl`, l'epico della serie del guerriero), stessi numeri, ma dai pezzi del corvo: stesso acciaio (15 lingotti) e argento (3); 2 lingotti di rame, l'oro di corazza ed elmo, al posto di una scheggia runica e di 2 pellicce d'orso: chi va di ferro continua a non aver bisogno degli orsi per vestirsi. Lavoro attivo 109,7 min. I bauli danno i pezzi pronti di tutti e tre e quanto spesso non cambia. Un altro epico si aggiunge a `TIER_WEAR` (`chest_loot.gd`) e ai traguardi di `balance_report.gd`.
- **Forza**: la somma di `ItemData.power` di vestiti e arma è la stessa con ogni arma del grado (elmo 2/4/6/8, giaco 5/9/13/17, bracciali 2/4/6/8, braghe 3/5/7/9, stivali 2/4/6/8; armi 6/14/22/30, lancia di legno 3); a questa si aggiunge il livello di Fama. È il numero da confrontare con la Forza consigliata di una zona.
- **Costo**: ogni grado costa ~2,6 volte il precedente (regola 2) e chiede un materiale dell'anello nuovo. Il grado si finisce dentro il suo anello: nessun livello di Fama tiene chiuso un pezzo quando i materiali ci sono già tutti da un pezzo.
- **Il grado comincia alla stazione di prima** (2026-12-22): stivali e guanti dell'esploratore e del corvo si fanno alla fucina, stivali e bracciali del grado 4 all'incudine. Col primo rame e la prima pelliccia d'orso ci si veste nella stessa sessione, prima della stazione nuova; costi, livelli e Forza sono quelli di prima. (Prima i cinque capi del guardiano aspettavano l'incudine e uscivano tutti insieme: nella partita del giocatore automatico, in mezzo minuto.)
- **Un segno per grado**, oltre ai numeri: stivali da cacciatore +3% di passo, bracciali del battitore o guanti del veterano −10% di consumo, giacca dell'esploratore o corazza del corvo +15 vita, giacca del lupo o corazza dello jarl +25 vita, cappuccio del lupo o elmo dello jarl urli e mosse un po' più pronti.
- **Armature per tipo** (2026-12-25): a parità di grado, costi, Forza e segni sono uguali; difesa, passo e bonus cambiano col tipo → «Armature per tipo», qui sotto.
- Lingotto di rame 2 minerale + 1 legna (5 min 15); acciaio 1 lingotto di ferro + 2 cristalli di gelo, che nella fucina vanno al posto della legna (10 min); asse dura 2 legni duri (1 min 12).

### Armature per tipo

(Grill con l'utente del 2026-12-25, costruite lo stesso giorno, **da provare con F5**. La classe resta l'arma in mano e non dà numeri: progression.md → «Le due classi».)

| Decisione | Scelta | Perché | Da rivedere quando |
|---|---|---|---|
| Arma | il bonus vale con qualsiasi arma | l'arma dice come colpisci, l'armatura come resisti | arriva l'arco |
| Attivazione | a 3 e a 5 capi dello stesso tipo, anche di gradi diversi | si può mescolare 3+2; un traguardo vicino e uno lontano | — |
| Che cosa dà | un numero a 3, un'abilità a 5 | il completo cambia come si gioca | — |
| Peso del guerriero | difesa 16 · 22 · 28 contro 12 · 16 · 20 (dal 2026-12-27; prima +25% tondo: coi colpi più pesanti contava meno), −6% passo coi cinque capi | si sente nello scontro senza rendere noioso girare | prova con F5 |
| 3 capi | guerriero +15 vita; cacciatore +5% danno delle armi | la pelle rende in attacco quello che non ha in difesa; i prezzi delle risorse non cambiano | — |
| 5 capi, guerriero | **Muro di ferro**: ogni 12 s il primo colpo preso è parato (ne passa metà, suono di ferro) e chi ha colpito barcolla e resta scoperto 1 s; i re no. Deciso «quasi niente danni», portato a metà dopo le misure qui sotto, confermato dall'utente il 2026-12-25 | premia chi sta in mezzo | `fight_cost.gd` esce dalle fasce |
| 5 capi, cacciatore | **Passo di lupo**: schivato davvero un colpo, la schivata torna pronta subito e per 3 s si corre il 20% più veloce | l'opposto del guerriero: non farsi prendere | `fight_cost.gd` esce dalle fasce |
| Custode delle rune | tolto il 2026-12-28: l'epico del mago si fa nuovo, con la sua serie | metodo vecchio | si fa la serie del mago |

Tipi: cacciatore = `hunter`, `studded`, `explorer`, `wolf`; guerriero = `bulwark`, `raven`, `jarl`.

**Misure** (`fight_cost.gd`, media dei gruppetti, vita persa in %: solo Attacco · normale · brava; vestiti con `--gear=`):

| | Arancioni | Rosse |
|---|---|---|
| Cacciatore, 2026-12-25 | 52 · 17 · 12 | 82 · 31 · 15 |
| Guerriero, 2026-12-25 | 55 · 15 · 8 | 64 · 27 · 10 |
| **Cacciatore, dal 2026-12-27** | 105 · 34 · 14 | 113 · 41 · 21 |
| **Guerriero, dal 2026-12-27** | 82 · 22 · 11 | 87 · 33 · 18 |

Lettura: la difesa da sola compensa il danno e il passo in meno; il di più lo fa il Muro di ferro. Il guerriero perde un quinto in meno (nelle arancioni un terzo): è il suo vantaggio, tenuto apposta, e lo paga andando più piano. Se con F5 è troppo facile si tocca `WALL_TIME`. Nel misurarlo sono usciti due difetti di `fight_cost.gd`, corretti: l'arma non cambiava se un colpo era in corso, e i vestiti si logoravano durante la misura.

- **Codice**: `ItemData.armor` dice il tipo; nomi, soglie e parole in `game/items/armor_kind.gd`, effetti in `game/systems/combat/armor_set.gd` (`ArmorSet`, figlio del Player; i numeri sono costanti in cima). Un vestito nuovo vuole `armor`; un tipo nuovo una voce in `ItemData.Armor`, `NAMES`, `GIVES` e `SKILLS`, e la sua abilità in `ArmorSet`.
- Il muro para solo i colpi di qualcuno: trappole e braci passano. Mentre deve tornare si vede fra gli effetti sotto la vita. Un colpo parato non consuma la Scorza di Hagall.
- Prova: `test_armor_kinds.gd` → `ARMOR KINDS ok`.

Dati per scontati da Claude, da dire se non vanno: i segni per grado restano e si sommano; Forza, costi e calore non cambiano; 3 e 5 si sommano; un capo consumato a zero conta ancora per il tipo; i bonus non crescono col grado; il giuramento senza armatura spegne anche i bonus di tipo; lo Zaino mostra il tipo e quanti capi mancano.

### Armi

**Regola**: tenendo premuto, ogni arma dello stesso grado fa lo stesso danno al secondo (±7%), e ogni grado ne fa il 30% in più di quello prima. Così salire di grado si sente sempre, e scegliere un'arma è questione di gusto: la lancia è svelta ma stretta (70°), la spada spazza (110°), l'ascia è lenta, larga (120°, 2,1 m) e scuote chi colpisce. `balance_report.gd` stampa la scala («ARMI») e fallisce se un'arma ne esce.

| Grado | Danno al secondo | Lancia (0,56 s) | Spada (0,63 s) | Ascia (0,85 s) |
|---|---|---|---|---|
| legno | 45 | 25 | — | — |
| 1 cacciatore | 59 | 32 | — | — |
| 2 battitore | 77 | — | 47 | 71 |
| 3 (spada del corvo; lancia e ascia da fare, numeri pronti) | 100 | 54 | 60 | 91 |
| 4 (oggi solo il martello; numeri pronti per le armi nuove) | 130 | 70 | 80 | 118 |

(2026-12-23, catene: la tabella dà il danno dell'arma; i primi due colpi ne fanno 0,8–0,87, il terzo 1,2–1,31 (`ActionData.power`), il danno al secondo resta questo.)

(2026-12-25, **seax di ferro** `weapon_seax_iron`, grado 2 accanto a spada e ascia: danno 40 ogni ~0,53 s, 75 al secondo come la spada; più svelto ma più corto, 1,45 m, ventaglio 100°. 780 usi: dura gli stessi scontri. 4 lingotti, 1 asse, 6 chiodi, 6 strisce: 9,5 min di lavoro contro 9,7; si ripara con 3 lingotti (44%). Dal 2026-12-28 diventa la spada del corvo. Numeri di Claude.)

(2026-12-28, **spada del corvo** `weapon_sword_raven`, grado 3, prima arma corpo a corpo nuova dopo quelle del guardiano; stessi numeri della sua spada: danno 60 ogni 0,63 s (95 al secondo, la spada di ferro 75), ventaglio 110°, Forza 22, 930 usi. Dalla spada di ferro **o dal seax** (due ricette, stesso prezzo) con 7 rame, 1 asse dura, 2 strisce, 2 argento, incudine, livello 16: 24,8 min di lavoro; si ripara con 7 rame (49%). Scontri delle terre rosse rimisurati: 39% di vita persa a mano normale (12 prove a gruppetto), 21% a mano brava (6 prove), dentro le fasce; Skarde → «I re misurati». Anche nei bauli del grado 3 e in mano ai viandanti delle terre rosse.)

(2026-12-25, **martello di Ketill** `weapon_hammer_smith`, grado 4, non si crea: solo dallo scrigno del Fabbro, una discesa su cinque e sicuro entro la quinta. Danno 106 con i tempi dell'ascia (~117 al secondo) più le braci del terzo colpo, 3 bruciature da 12 (~14 al secondo): 130 come le altre armi del grado, se chi le prende ci resta sopra; di più contro un gruppo. Forza 30, 1.250 usi, si ripara con 10 acciai. Dal 2026-12-28 è l'unica arma del grado 4: è il premio di chi torna da Ketill. `balance_report.gd` conta le braci e lo controlla (`UNIQUES`). Numeri di Claude.)

(2026-12-26, **archi**, numeri di Claude: l'85% del danno al secondo del loro grado (`FROM_AFAR` in `balance_report.gd`), perché chi tira sta al sicuro. Un colpo ogni 1,18 s, portata 7,5 m. **Di tasso** `weapon_bow_base`, grado 1: danno 59 (50 al secondo), 145 usi, 10 legna, 2 funi, 3 ossa, livello 4, a mano: 2,0 min; si ripara con 6 funi (44%). **Di corno** `weapon_bow_horn`, grado 2: danno 76 (64 al secondo), 415 usi, dall'arco di tasso con 6 ossa, 6 strisce, 3 resine, 2 lingotti, fucina, livello 9: 9,4 min; si ripara con 3 lingotti (45%). **Del corvo** `weapon_bow_raven`, grado 3: danno 100 (85 al secondo), freccia più svelta (30 m/s), 560 usi, dall'arco di corno con 5 rame, 2 lingotti di ferro, 3 assi dure, 4 strisce, 2 argento, incudine, livello 15: 25,1 min; si ripara con 7 rame (49%). Tutti e tre anche nei bauli del loro grado. Le frecce sono gratis finché sono infinite.) **Con le due mosse** (stesso giorno), terre arancioni, arco di corno contro spada d'acciaio, 4 semi (`fight_cost.gd -- arancioni --weapon=weapon_bow_horn`): scontri lunghi uguali (6–15 s contro 7–16); con una mano normale si perde un po' meno vita (4–33% contro 7–34%), tenendo solo premuto Attacco in mezzo a un gruppo di più (tre lupi neri 134% contro 80%). Premia chi si muove, e va bene così.

(2026-12-22, combattimento più fluido: spada e ascia colpiscono più spesso e ogni colpo fa in proporzione meno danno, il danno al secondo è lo stesso. Gli usi salgono altrettanto, così un'arma dura gli stessi scontri: spada 660/930/1410, ascia 590/830/1250. [combat.md](combat.md) → «Colpire senza sprechi».)

(2026-12-22: spada d'acciaio 45 e ascia da guerra 70 erano provvisorie, «da bilanciare coi mostri»: facevano 43 e 52 al secondo, meno della lancia d'osso di un grado sotto. Il giocatore automatico, che sceglie l'arma migliore, non le usava mai.)

### Attrezzi

| Attrezzo | Costo | Attivo | Colpi | Apre | Un pino da 4 colpi |
|---|---|---|---|---|---|
| di pietra | legna e pietra | 36–45 s | 100 | calcare, ferro, pini | 4 gesti |
| di ferro (livelli 7–8) | 4 lingotti + 2 assi + 4 chiodi + 4 strisce | 505 s | 400 | rame, legno duro | 3 gesti |
| rinforzato (livelli 14–15) | attrezzo di ferro + 5 rame + 4 assi dure + 4 strisce + 4 chiodi | 1272 s | 800 | cristallo di gelo | 2 gesti |

**Regola unica** (`Player.tool_for`): si usa sempre l'attrezzo migliore che si ha. Ogni livello in più di quello che il nodo chiede aggiunge mezzo colpo a ogni gesto (`ResourceNode.blows`): stesso materiale, meno fatica. La durata si paga a colpo del nodo, non a gesto, quindi il migliore non si spreca sulla roba facile. I prezzi delle risorse restano quelli con l'attrezzo giusto: il tempo guadagnato è il premio.

**Colpo pieno** (2026-12-24, di Claude, da confermare): uno ogni 14–26 alberi (o giacimenti) ancora intatti viene giù al primo gesto, con un tonfo e un avviso suoi; uno ogni 4–8 con l'oro dell'impresa di quell'attrezzo. Dà gli stessi pezzi e consuma l'attrezzo come i colpi che risparmia: si guadagna solo tempo (dal 2 al 4% dei gesti su un pino, dall'8 al 13% con l'oro), quindi prezzi e costi non cambiano. Si contano i nodi, non si tira a sorte: né due di fila né mai (`Player._full_blow_due`, prova in `test_feats.gd`).

### Cosa apre ogni livello di Fama

Dal 2 al 25 ogni livello apre qualcosa: ricette, una runa ai livelli dispari, o tutte e due (`balance_report.gd` stampa l'elenco e fallisce se un livello resta vuoto o se un grado esce dal suo anello). Una ricetta chiusa si vede già nel Crafting, col livello.

| Livello | Ricette | Livello | Ricette |
|---|---|---|---|
| 1 | attrezzi di pietra, lancia, fune, unguento, baule, banco, assi; cucina e altri arredi, che aspettano il focolare | 14 | piccone rinforzato, braghe dell'esploratore e del corvo |
| 2 | bende, guanti da cacciatore | 15 | zaino da viaggio, tessuto spesso, accetta rinforzata, arco del corvo, cappello dell'esploratore, elmo del corvo |
| 3 | lancia d'osso, stivali e berretto da cacciatore | 16 | spada del corvo, giacca dell'esploratore, corazza del corvo |
| 4 | fucina, lingotti, braghe da cacciatore | 17 | (runa) |
| 5 | chiodi, casacca da cacciatore | 18 | lingotto d'acciaio, pozione di gelo |
| 6 | zaino, conceria, cuoio, strisce | 19 | stivali e guanti del lupo e dello jarl |
| 7 | piccone di ferro | 20 | braghe del lupo e dello jarl |
| 8 | accetta di ferro, stivali e bracciali del battitore, stivali e guanti del veterano | 21 | cappuccio del lupo, elmo dello jarl |
| 9 | spada di ferro, cappuccio del battitore, elmo del veterano | 22 | giacca del lupo, corazza dello jarl |
| 10 | ascia da guerra, braghe del battitore e del veterano | 23 | (runa) |
| 11 | asse dura, corpetto del battitore, cotta del veterano | 24 | niente: buco noto (`OPEN_HOLES` in `balance_report.gd`), era l'ascia del custode |
| 12 | telaio, tessuto, lingotto di rame | 25 | (runa) |
| 13 | stivali e guanti dell'esploratore e del corvo | | |

## Bottino delle rovine (2026-12-18, rifatto il 2026-12-22)

Prima c'erano 0,3–0,5 bauli a visita nelle terre verdi (due visite su tre senza) e 1,2–1,7 nelle altre, quasi solo materiali comuni. Richiesta dell'utente del 2026-12-22: tararli sulla progressione, perché dia più soddisfazione. Ora **almeno un baule a ogni visita, anche la prima**, di tre tipi (dove stanno e come si riconoscono: `docs/world.md` → «Bauli»):

| Tipo | Verdi | Arancioni | Rosse | Dentro |
|---|---|---|---|---|
| Semplice | 1 (2 nelle prime due visite al Bosco di pini) | 1–2 | 1–2 | materiale della terra (`chest_*`) |
| Sorvegliato | 70% delle visite | 1, nel luogo unico | 1, nel luogo unico | già lavorato, cure, argento (`rich_*`); 35% un materiale che serve adesso; 3% un pezzo pronto |
| Buono | 20–25% | 30% | 40% | `rich_*` + sempre un materiale che serve adesso + un pezzo pronto (35%) o argento (1 nelle verdi, 1–2, 2–3) |
| Sacco dimenticato | 0–2 | 0–2 | 0–2 | fibre, bacche, a volte fune o unguento: ~10 s |

- **Il contenuto segue chi gioca** (`ChestLoot`, `game/world/zones/chests/chest_loot.gd`). *Materiale che serve adesso*: uno di quelli chiesti dalle ricette a mano già aperte e non ancora fatte, le più recenti di più; solo tra quelli che quella terra dà (sotto).
- **Pezzo pronto**: un'arma, un attrezzo o un capo che il gioco ha già, di solito (80%) **un grado sotto** quello a portata. Armi e attrezzi hanno già il 55–80% dei colpi consumati. Mai la casacca (traguardo della saga), mai una ricetta non ancora aperta, mai un capo già fatto o peggiore di quello addosso. Uno ogni 6–11 visite: un colpo di fortuna, non un'altra strada. **Nelle terre rosse lo dà anche la cripta**, una volta su quattro (2026-12-27, `CryptData.gear_odds`): chi ci scende ogni volta che la trova (circa 6 visite su 10) ne ha uno ogni 3 visite invece di 6. Più di così supererebbe la fucina.
- **Il ritmo non si sposta**: per avere più bauli, quantità e probabilità dentro sono state abbassate. `balance_report.gd` simula 6.000 visite per terra e fallisce se i bauli passano il 28% della visita o se la visita intera rende oltre il 9% più di prima.

| Terra | Bauli e sacchi, prima → ora | Visita intera | Quota | La visita rende | Un pezzo pronto ogni |
|---|---|---|---|---|---|
| Bosco di pini | 24 → 89 s | 910 s | 10% | +8% | 10 visite |
| Pietraia | 43 → 135 s | 1.298 s | 10% | +8% | 9 visite |
| Bosco cupo | 340 → 397 s | 1.551 s | 26% | +4% | 7 visite |
| Gola delle rocce | 580 → 711 s | 3.116 s | 23% | +4% | 8 visite |
| Foresta morta | 513 → 696 s | 2.703 s | 26% | +7% | 6 visite |
| Picchi di ferro | 766 → 1.038 s | 4.148 s | 25% | +7% | 6 visite |

Secondi di lavoro attivo. La visita intera conta giacimenti, alberi pregiati, piante, bottino medio dei nemici e una pila di legna e una di pietra. Un pezzo trovato consumato conta intero, perché si può ancora migliorare: la stima è per eccesso.

**Ogni terra le sue cose** (2026-12-24, richiesta dell'utente: «meno materiali rari nella prima zona (assi ecc.)», «ogni zona deve avere senso da esplorare, senza trovare tutto ovunque»). Le assi piovevano nel Bosco di pini prima ancora di avere il banco, e il materiale «che serve adesso» poteva essere qualunque cosa ovunque. Ora ogni terra ha la sua lista (`ZoneProps.needed_items`) e le tabelle non si ripetono; il valore in secondi è rimasto quello, quindi il ritmo non cambia: cambia dove si va a prendere cosa.

| Terra | I bauli di una visita, in media: prima | Ora | Che posto è |
|---|---|---|---|
| Bosco di pini | **4 assi**, 0,8 fune, 0,7 resina, 0,5 unguenti | 3 fibre, 1,7 fune, 1,7 unguenti, **0,6 assi**, 0,5 resina, 0,3 carne arrosto (nelle prime due visite niente assi) | provviste di viandante |
| Pietraia | 2,3 assi, 1,8 rottami, 1 striscia, 0,5 chiodi | 2,9 rottami, 1,3 strisce, 0,8 chiodi, 0,5 bende | ferro vecchio |
| Bosco cupo | legno duro, assi dure, 1,7 tessuto, 1,3 lingotti di ferro, 0,9 rottami, 0,3 cuoio | legno duro, assi dure, 2,8 tessuto, 2,2 cuoio, 0,9 strisce | legno duro e pelli |
| Gola delle rocce | rame, lingotti di rame e di ferro, bende, rottami | uguale | rame e metallo |
| Foresta morta | legno duro, 2,4 schegge, 1,8 argento, 1,1 ossa, 0,5 acciaio, 0,4 rame | legno duro, 2,8 schegge, 2,7 argento, 2,4 ossa | rune e argento |
| Picchi di ferro | 2,4 cristalli, 2,3 lingotti di ferro, 1,6 acciaio, 0,6 schegge, 0,5 rame | 3,8 cristalli, 2,3 lingotti di ferro, 1,8 acciaio | gelo e acciaio |

La **Fama** di un baule scende da 25 a 15 e le tre richieste dei corvi sui bauli ne chiedono 5, 6 e 6 (erano 2, 3 e 3): con più bauli in giro si chiudono comunque in due o tre visite, e i livelli vanno al passo di prima.

Giocatore automatico, primo atto (4 partite prima, 6 dopo; minuti di gioco): fucina a 15,5 → 14,8, livello 8 a 16,7 → 15,2 (−9%); il livello 9 solo in 2 partite, 20,7 → 18,3 (−12%). Le partite variano molto tra loro: è un'indicazione, non una misura. Ferro, set e re non misurati così: da rivedere giocando.

## Camerette dei tumuli (2026-12-22)

Le porte di lato (`docs/dungeon.md` → «Le camerette») **spostano** bottino, non lo aggiungono: un baule di cameretta contiene il 34% di una pila di materiali e il 20% dell'argento minimo del baule in fondo (re o morto della cripta), e quel baule ne ha altrettanto in meno. Nei piani senza re del tumulo senza fondo prende il contenuto del baule della stanza, che resta con le bende. Chi non apre rinuncia a quella parte, chi apre rischia. I nemici di un agguato escono dalle nicchie della stanza quando ce ne sono almeno quattro; dove non ci sono sono in più (due al massimo) con il bottino solito del cadavere: è l'unica aggiunta. La lastra che cura ridà il 30% della vita: sta nell'8% delle camerette, mai più di una per discesa.

## Aiuti: quanto coprono (2026-12-22)

Conti di `balance_report.gd`, non misure: uscite per atto, cure usate e carne trovata sono ipotesi (`ACTS`), e gli aiuti ci sono dal primo minuto dell'atto. A sessione di due uscite; il primo numero è senza cibo, il secondo con la ciotola mai vuota.

| Pezzo | Costo attivo | Rende | Tetto | Pieno in (senza cibo) | Si ripaga in |
|---|---|---|---|---|---|
| Orto | 72 s | 4 l'ora | 16 | 4 h | 1,5 carichi |
| Capanno | 313 s | 1 legno ogni 20 min (30) | 20 | 6,7 h (10) | 3,5 |
| Ceppo grande | 110 s | ogni 16 min (24) | — | 5,3 h (8) | 4,9 |
| Tettoia | 197 s | — | +12 | 8,5 h (12,8) | 3,6 |

| Atto | Legna, 1 visita al giorno | 2 visite | 4 visite | Bacche e fibre | Carne cruda che mangerebbe / che avanza |
|---|---|---|---|---|---|
| I (capanno, un orto) | 58–63% | 58–63% | 39–53% | 82% | 4,5 / 2 |
| II (tutto, due orti) | 81–87% | 73–87% | 44–64% | 76% | 6,8 / 6 |
| III | oltre 100% | oltre 100% | 81–117% | 75% | 6,8 / 5 |
| dopo la storia | oltre 100% | oltre 100% | oltre 100% | 77% | 6,8 / 5 |

- **Il cibo conta poco per chi torna una o due volte al giorno** (la catasta si riempie lo stesso) e di più per chi entra spesso: un premio, non un compito.
- La carne non basta sempre a tenerlo a passo pieno: il valore vero sta fra i due numeri. Ne restano comunque 5 nei bauli.
- Senza cibo la catasta alta passa le 10 ore: la regola si guarda a passo pieno.
- Dal terzo atto la legna avanza: è il materiale di due anelli prima. **Se in prova abbonda già nel secondo, si abbassa il tetto (32 → 26), non la velocità.**

## Quanto costa uno scontro (2026-12-24)

L'utente: «col nuovo sistema di combattimento sembra tutto molto semplice». Misurato prima di toccare: `tools/godot/fight_cost.gd` fa combattere i gruppetti veri di ogni terra con chi ci arriva col gradino giusto, senza cure, con tre mani. La difficoltà non era bassa ovunque: **non saliva**. Le terre arancioni erano le più facili di tutte (due predoni toglievano meno di un draugr), i lupi non contavano mai.

**Fasce scelte** (rifatte il 2026-12-27 coi vestiti che tolgono 15 · 30 · 45 · 60%), vita persa in un gruppetto tipico senza curarsi. Sono scelte di Claude, da confermare giocando:

| Terre | Solo Attacco | Mano normale (schiva metà dei colpi) | Mano brava (nove su dieci) | Un grado sotto: normale · brava |
|---|---|---|---|---|
| Verdi | 45–70% | 15–22% | 3–9% | — |
| Arancioni | 90–115% | 27–35% | 11–17% | 52–62 · 22–32% |
| Rosse | 95–120% | 38–45% | 18–25% | 70–80 · 38–48% |

Due gradi sotto, nelle rosse: oltre il 110% a una mano normale, cioè non se ne esce. Chi porta il sigillo costa di più: senza schivare, nelle terre arancioni e rosse si perde.

**Misurate** (`fight_cost.gd`, 12 prove a riga; prima: 6). Vita persa, normale · brava:

| Gruppetto | Solo Attacco: prima → ora | Grado giusto: prima → ora | Un grado sotto: prima → ora |
|---|---|---|---|
| 2 draugr | 40 → 46% | 11 · 2 → 12 · 5% | — |
| 3 draugr | 63 → 76% | 21 · 5 → 22 · 7% | — |
| 3 lupi | 39 → 51% | 10 · 3 → 14 · 3% | — |
| Capobranco e lupo | 56 → 66% | 12 · 6 → 30 · 10% | — |
| Draugr con l'ascia e draugr | 69 → 97% | 34 · 13 → 44 · 15% | — |
| **Verdi, media** | 44 → 55% | **14 · 5 → 19 · 7%** | — |
| Orso | 55 → 78% | 26 · 15 → 34 · 20% | 31 · 18 → 47 · 27% |
| 3 lupi neri | 74 → 114% | 21 · 11 → 28 · 6% | 51 · 19 → 72 · 23% |
| 2 predoni | 52 → 70% | 5 · 7 → 11 · 8% | 27 · 0 → 24 · 6% |
| 2 predoni e arciere | 86 → 121% | 25 · 20 → 44 · 23% | 55 · 21 → 54 · 46% |
| Capo dei predoni e predone | 103 → 179% | 47 · 12 → 73 · 24% | 79 · 31 → 109 · 60% |
| **Arancioni, media** | 70 → 105% | **23 · 12 → 34 · 14%** | **45 · 18 → 56 · 29%** |
| 3 lupi del gelo | 88 → 135% | 29 · 15 → 36 · 21% | 48 · 19 → 68 · 43% |
| 3 draugr di brina | 91 → 106% | 29 · 5 → 30 · 19% | 43 · 17 → 67 · 27% |
| 2 guardiani e draugr di brina | 76 → 98% | 46 · 28 → 46 · 16% | 65 · 39 → 75 · 55% |
| Capitano e 2 guardiani | 152 → 176% | 71 · 24 → 73 · 37% | 88 · 32 → 129 · 62% |
| **Rosse, media** | 89 → 113% | **38 · 17 → 41 · 21%** | **56 · 26 → 76 · 44%** |
| Rosse, due gradi sotto | — | — | 96 · 50 → 133 · 67% |

- **Il 2026-12-27 il salto si sente** (l'utente: «voler chiaramente avere equipaggiamento migliore anche solo nelle zone»): col grado giusto si perde poco più di prima; con uno in meno una mano normale perde il 65–85% in più e una brava il doppio (prima la metà in più: a chi schivava bene il vestito serviva poco); con due in meno più del triplo. Vita dei nemici +10%, colpi +8% nelle terre verdi e circa +25% nelle altre. Niente spugne: col grado giusto un gruppetto cade in 5–21 s.
- **Il ritmo che cambia e le serie di colpi** ([combat.md](combat.md) → «Nemici meno a memoria») pesano 2–3 punti a chi guarda il lampo, di più a chi conta i secondi.
- **Le prime uscite non cambiano**: nemici più forti, quindi più bassa la quota delle prime quattro visite (`Seasons.FIRST_VISITS`) e dei primi due lupi (`FirstWolves.YOUNG`), così che vita e danni veri siano quelli di sempre; lì nessuno trattiene i colpi. Dalla quinta (o dal primo re) interi.
- **La Forza consigliata dice il vero**: Bosco cupo da 38 a 44, Gola delle rocce da 48 a 52, cioè il secondo grado quasi intero. Coi soli livelli e l'abito da cacciatore si arrivava a 36, sembrava quasi abbastanza e si moriva lì. Le rosse (76 e 84) erano già giuste.
- **Partite intere col giocatore automatico** (90 minuti, abilità 0,6). *Da capo*: il primo re cade al primo tentativo quattro volte su quattro, dopo 37–63 minuti (prima 33–52), e una partita arriva a battere Ketill; da 0 a 4 morti, quasi tutte nel Bosco cupo col secondo grado a metà (prima 2 o 3, nello stesso posto). *Dall'atto III*: Skarde al primo tentativo dopo 36–47 minuti; il Senza Nome respinge due volte su tre chi ci scende a Forza 85 e cade a chi torna a 93. Prima cadevano tutti e due al primo colpo, in 45–58 minuti. Nessun blocco, assalti tutti vinti.
- **Il giocatore automatico fa come una persona** (`play_bot.gd`): non torna ferito, né con la stessa roba, dove è appena morto (`STRONGER`), e in un tumulo da cui è uscito sconfitto torna con le scorte rifatte. Senza, girava a vuoto nel Bosco cupo anche 28 volte, e le partite non dicevano niente.
- **2026-12-24, il primo giro**: il lupo delle terre arancioni è diventato il **lupo nero** ([gameplay.md](gameplay.md) → «Nemici: gradini») e la vita persa in quelle terre è raddoppiata.
- **La vita si riprende solo mangiando o con le cure** (scelta dell'utente del 2026-12-22): coi nemici più forti la scorta conta di più. La rete di sicurezza è l'unguento, due fibre e due bacche, che si fa ovunque: una visita al Bosco di pini ne dà 3–5.
- **Rotolare di continuo non conviene più** (2026-12-27): la schivata costa vigore. Chi rotolava senza guardare perdeva lo 0–6% di vita a scontro, ora il 30–50% (oltre il 100% contro i capi); le altre mani non cambiano → [combat.md](combat.md) → «Il vigore».
- **La differenza la fa la mano**: chi schiva perde da un terzo a un quinto di chi non schiva. È quello che si voleva col lampo e col contrattacco ([combat.md](combat.md) → «Quando schivare, e cosa si guadagna»).

## Quanto pesa un giuramento (2026-12-24)

Vita persa in media nei cinque gruppetti delle terre rosse da chi ci arriva col gradino giusto (rimisurato il 2026-12-27, `fight_cost.gd`, 8 prove a riga; `--bare`, `--life` e `--hurt`). I giuramenti stanno in [progression.md](progression.md) → «I giuramenti».

| | Solo Attacco | Mano normale | Mano brava | Fama |
|---|---|---|---|---|
| Senza | 113% | 41% | 21% | — |
| Sangue, nemici ×1,3 | 190% | 72% (×1,75) | 41% | +35% |
| Petto nudo | 276% | 102% (×2,5) | 69% | +40% |

- **Petto nudo pesa più di prima** (era ×2,3): il vestito adesso toglie il 45% dei colpi e non il 30%. La Fama resta +40%: è il giuramento di chi schiva tutto.
- Scartato Sangue ×1,4: raddoppiava la vita persa già coi numeri vecchi.
- **La terra è il cursore**: con l'equipaggiamento delle rosse, due predoni e un arciere costano a una mano normale 11%, 25% a petto nudo, 35% col Sangue, 72% con tutti e due. Tre giuramenti insieme si provano prima nelle terre di prima, dove la Fama è la metà; nelle rosse sono la prova più dura fuori dai tumuli.
- **Gli altri sono stime** da confermare giocando: Digiuno = due o tre gruppetti in tutto prima di dover uscire; Preda = 150–180 s prima del branco, quindi si va dritti al sigillo; Notte fonda dà già più Fama da sola (un terzo di nemici in più), quindi +25% e non +30%.
- Il di più è solo Fama e, con tre insieme, un sigillo: nessun materiale, così l'economia delle risorse non cambia.

## Tacche e presagi (2026-12-25)

Contati da `balance_report.gd` (sezioni «PRESAGI» e «TACCHE»): fuori fascia non danno `BALANCE ok`. Regole in [progression.md](progression.md) → «Le terre conosciute» e «I presagi».

- **Un presagio cambia quello che rende la visita fra −35% e +35%**, bauli compresi. Misurato: Fuochi sui tumuli +21–31%, La frana +12–33%, Stagione piena +17–24%, Il vento ha tagliato +8–14%, La carovana perduta +4–12% (più bauli già pronti da aprire), Luna dei lupi −12/+10%, Il gelo è sceso −8/0% (lì si guadagna tempo: niente branco). Il primo giro dava alla Frana +56% nella Gola e ai Fuochi +40% nella Foresta morta: minerale da ×2 a ×1,6, morti da ×1,5 a ×1,3.
- **Il materiale di una tacca si prende in 4–8 visite** facendo quello che si farebbe comunque: 6 il legno (chi viene per quello ne porta via due pile), 5 il ferro, 4–4,5 legno duro, rame, schegge e cristalli, contando anche quello che c'è nei bauli. Le schegge erano 14: il giocatore automatico le aveva in due visite.
- **Nessun materiale regalato**: le tacche danno Fama, tempo e uno stendardo.
- **I cinquanta** ([progression.md](progression.md)): 15 di Fama a nome più i gradini dell'impresa, 1.330 in tutto in almeno 16 uscite, quanto le tacche di sei terre (1.440). Non tolgono e non danno materiali: i draugr sono quelli di sempre.
- **Tempi morti, prima e dopo** (giocatore automatico, 45 minuti, stesso seme): nel secondo atto 15 novità in più, buchi oltre i 4 minuti da 7,8 · 7,7 · 7,0 a 7,7 · 4,7 · 4,7; nel terzo 12 in più, il più lungo da 5,3 a 4,6. Stesso passo della storia.

## Viandanti (2026-12-25)

Regole in [gameplay.md](gameplay.md) → «Viandanti». Contati da `balance_report.gd` (sezione «VIANDANTI»): fuori fascia non danno `BALANCE ok`.

- **La borsa** è un baule semplice di quella terra, a volte (4 su 10) con un unguento o una benda e di rado (1 su 10) con un pezzo di scorta, più quello che ha raccolto lì (24 pezzi al massimo; nella tabella metà, perché di solito lo si incontra a metà giro).

| | Bosco di pini | Pietraia | Bosco cupo | Gola delle rocce | Foresta morta | Picchi di ferro |
|---|---|---|---|---|---|---|
| Una borsa, in secondi di lavoro | 85 | 109 | 158 | 255 | 240 | 328 |
| Ammazzandoli tutti, sulla visita | 7,6% | 7,1% | 4,0% | 3,6% | 3,0% | 2,8% |
| Solo chi attacca | 0,6% | 0,6% | 1,2% | 1,1% | 1,3% | 1,3% |

- **Regola**: chi li ammazza tutti non passa mai il 12% di una visita. Fare il brigante è un modo di giocare, non una via più corta: costa anche la Fama, che per tre giornate non arriva da nessuno di loro.
- **Quello che tolgono**: 24 pezzi di roba comune su una terra che ne ha da 80 (Picchi di ferro) a 240 (Bosco cupo); niente minerali, legno duro e bauli.
- **Un nuovo tipo di viandante** prende arma, attrezzi e vestiti dal grado della terra (`Wanderers.WEAPONS`, `TOOLS`, `OUTFITS`) e i colpi dal genere dell'arma (`Wanderer.BLOWS`), così danno e vita restano quelli di un predone di quell'anello. Dal 2026-12-27, coi vestiti e i predoni nuovi, la sua forza (`LANDS.might`) è 0,58 nelle terre verdi e 1,3 nelle rosse (erano 0,62 e 1,2).

## I vestiti si consumano (2026-12-25)

Richiesta dell'utente: durabilità anche ai vestiti, tenendo tutto bilanciato. Le regole e i numeri sono di Claude, da confermare giocando.

- **Ogni colpo che ferisce consuma un pezzo solo**, un uso alla volta: su sei colpi due vanno al torso e uno a testa, mani, gambe e piedi, in un giro mescolato (`Equipment.HITS`), così non capita la serie sfortunata sullo stesso capo. Dove non c'è niente addosso non si consuma niente. Contano nemici e trappole, non il gelo. **Schivare salva anche i vestiti.**
- **A zero il pezzo resta addosso e dà la metà** (difesa, riduzione, effetti e Forza, `Equipment.WORN_OUT`) finché non lo si ripara. Scartato farlo sparire come le armi: un capo del grado 4 costa fino a 42 minuti di lavoro ed è la crescita del personaggio, perderlo per tre lupi sarebbe un muro. Scartato anche il calo graduale: la difesa che cambia a ogni colpo non si capisce.
- **Quanto regge**: un set intero 108 colpi il cacciatore, 144 il battitore e il veterano, 180 l'esploratore e il corvo, 216 i tre epici; il torso il doppio degli altri pezzi. A mano normale (~0,9 colpi presi a nemico) sono dalle 10 visite del cacciatore alle 23 degli epici.
- **I segni valgono anche qui**: i bracciali del battitore e del veterano, le rune e i doni che fanno durare di più armi e attrezzi valgono per i vestiti (`WEAR_SAVING`).
- **Un pezzo migliorato torna nuovo**; quelli pronti trovati nei bauli sono già consumati come le armi (al 55–80%).

| Vestiti | Usi (torso) | Si ripara con | Set da logoro a nuovo | Quota del costo |
|---|---|---|---|---|
| cacciatore | 18 (36) | 3 Fune a pezzo (6) | 162 s | 44% |
| battitore | 24 (48) | 3 Strisce di pelle (6) | 270 s | 28% |
| veterano | 24 (48) | 2 Chiodi (4) | 267 s | 28% |
| esploratore | 30 (60) | 3 Cuoio (6) | 810 s | 32% |
| corvo | 30 (60) | 6 Chiodi (12) | 801 s | 32% |
| jarl | 36 (72) | 3 Lingotti di ferro (6) | 1.521 s | 23% |
| signore dei lupi | 36 (72) | 6 Cuoio (12) | 1.620 s | 25% |

## Riparare (2026-12-25)

È la strada che la decisione del 2026-12-18 lasciava aperta («se rifarli diventa noioso: riparazione al banco»), senza il banco: **si ripara a casa, dallo Zaino**, coi materiali di zaino e bauli e nessuna stazione né attesa. Chi ha il materiale lo sa già lavorare, e una stazione in più davanti a cui stare fermi non aggiunge scelte.

- **Un materiale per oggetto** (`ItemData.mend_with`, `mend_count` = quanto ne serve da zero a nuovo), sempre uno che chi ha quel pezzo fa già. Si paga quanto è consumato.
- **Il conto si fa sul totale**, non pezzo per pezzo: tre capi consumati a metà chiedono la fune di uno e mezzo, arrotondata una volta. «Ripara tutto» rimette quindi a nuovo davvero, e riparare spesso o di rado costa uguale. Sotto mezza unità di materiale aspetta.
- **Se il materiale non basta** si mette quello che c'è, cominciando dal pezzo messo peggio.
- **«Ripara tutto» guarda quello che si usa**: i vestiti addosso, le armi forti come la migliore, l'attrezzo migliore di ogni tipo. Una lancia di legno tenuta per ricordo non si mangia niente; volendo, si ripara dalla sua scheda.
- **Armi e attrezzi a zero si rompono ancora** (decisione dell'utente del 2026-12-18, resta): ripararli prima costa **circa la metà** che rifarli. Regola: **40–60%** per armi e attrezzi, **20–50%** per i vestiti, che non si perdono e quindi non hanno bisogno dello sconto; la parte cara di un pezzo (cristalli, argento, schegge) non si paga due volte.

| Oggetto | Si ripara con | Quota |
|---|---|---|
| Lancia di legno; piccone e accetta di pietra | 4 Legno; 4 Pietra | 40–50% |
| Lancia d'osso | 3 Ossa | 48% |
| Spada e seax di ferro, ascia da guerra; piccone e accetta di ferro | 3, 3, 4; 3 Lingotti di ferro | 44–50% |
| Spada e arco del corvo; attrezzi rinforzati | 7; 6 Lingotti di rame | 48–49% |

**Quanto pesa** (sezioni «RIPARARE» e «MANUTENZIONE» di `balance_report.gd`: nemici, nodi e bottino veri di ogni terra; colpi presi per nemico misurati con `fight_cost.gd`). Vestiti, arma e attrezzi insieme, in secondi di lavoro su quello che rende una visita:

| Terra | Solo Attacco | Mano normale | Mano brava |
|---|---|---|---|
| Bosco di pini | 61 (7%) | 35 (4%) | 26 (3%) |
| Pietraia | 110 (8%) | 71 (5%) | 57 (4%) |
| Bosco cupo | 186 (11%) | 125 (8%) | 103 (6%) |
| Gola rocciosa | 180 (6%) | 119 (4%) | 97 (3%) |
| Foresta morta | 274 (10%) | 163 (6%) | 122 (5%) |
| Picchi | 278 (7%) | 166 (4%) | 124 (3%) |

- **Regola**: con la mano normale la manutenzione sta fra il **2 e il 10%** di una visita. Si nota, non decide mai dove andare. I soli vestiti sono fra l'1 e il 3%: la differenza fra chi schiva e chi no è più che altro nelle cure e nel sangue perso, qui se ne sente l'eco.
- **Prima** armi e attrezzi si rifacevano da capo: il 4–11% di una visita. Riparandoli in tempo quella spesa si dimezza e i vestiti ne riprendono una parte: il totale resta poco sotto a prima.
- **Confronto con Frostborn** (`Repair_Table`, copia locale del wiki): un tavolo apposta, 3 secondi, gratis ma con −10% di durata massima per sempre, oppure coi materiali e torna intero; le armature reggono 147–189 colpi. Da noi niente durata che scende per sempre: sarebbe un modo lento di far sparire il pezzo.

## Come si tara un contenuto nuovo

1. Risorsa grezza nuova → prezzo in `PRICES` (da colpi, scarsità della zona, rischio).
2. Ricetta o pezzo → costo scelto con le regole 1–3, `craft_time` con la regola 3 se è di stazione.
3. Attrezzo o arma → durabilità con la regola 4. Vestito o arma di un grado → `power` secondo la tabella dei gradi e livello dentro il suo anello (`TIERS` di `balance_report.gd`). **Vestiti, armi e attrezzi** → `mend_with` e `mend_count` nelle quote di «Riparare», e per i vestiti gli usi del loro grado: chi li dimentica fa fallire «RIPARARE».
4. Lanciare `Godot --headless --path . --script tools/godot/balance_report.gd`: se serve, un traguardo nuovo in `MILESTONES`.
5. Nemico nuovo → dentro le fasce di «Quanto costa uno scontro», misurato con `tools/godot/fight_cost.gd -- --group=<scena>,<scena>` e con almeno 5 semi.
6. Aiuto nuovo → regola 7 e una riga in `_aids()`; se cambia cosa si costruisce in un atto, si aggiorna `ACTS`.
7. Dopo la prova F5 si ritocca prima il prezzo di base (o la fascia), non i costi uno per uno.

Confronto con Frostborn: prima la copia locale del suo wiki (`docs/research/frostborn-wiki.md`), il sito solo se la pagina manca o è vecchia; è un termine di paragone, non una tabella da copiare. Il numero usato come confronto si annota qui con pagina e data.

### Gli strumenti che misurano

`G` = eseguibile di Godot 4.7.2 (`Godot_Game_Engine_4.7.2_console.exe`).

```bash
# Quanto costa uno scontro: terre in parallelo, almeno 5 prove a riga (con meno i numeri ballano di un terzo)
timeout 590 $G --headless --fixed-fps 60 --path . --script tools/godot/fight_cost.gd -- arancioni --runs=5
#   --gear=hunter,hunter,hunter --weapon=weapon_spear_bone  (un grado sotto)   --hands=normale,brava   --group=bear
#   --life=1.1 --hurt=1.15  (prova senza toccare i file)   --tireless  (senza vigore)

# Un re, un seme per lancio: si giudica su 12 semi, meglio 24
timeout 400 $G --headless --fixed-fps 30 --path . --script tools/godot/king_arena.gd -- --king=smith --gear=studded \
    --level=14 --weapon=sword_steel --cures=bandage_base:6,stew_hunter:3,salve_base:4 --skill=0.6 --seed=1
#   --dead=orm --land=dark_wood  (al posto di --king: il morto col nome di una cripta di quella terra)

# Una partita intera (90 minuti di gioco, 10–15 veri); --from=2..4 parte da un atto avanti
timeout 1500 $G --headless --fixed-fps 30 --path . --script tools/godot/play_bot.gd -- --new-game --minutes=90 --seed=2
```

- **Prima si prova coi moltiplicatori** (`--life`, `--hurt`), poi si scrivono i file e si rimisura: prima i gruppetti, poi i re, poi due o tre partite intere.
- Lanciate insieme: su Linux ognuna con la sua `HOME` e `XDG_DATA_HOME`, se no scrivono nello stesso salvataggio.
- Su Linux Godot ogni tanto si chiude da solo («Aborted», segnale 11): si rilancia prima di cercare un guasto. Il giocatore automatico col seme 1 lo fa sempre: usare 2 e 3.
- `fight_cost.gd` spegne il 3D: lì si guarda `_can_dodge()`, `can_dodge()` è sempre falso.
- **Senza il PC dell'utente** (Linux, nel cloud): il progetto arriva coi puntatori di Git LFS. Si scarica Godot per Linux dalle release su GitHub, si fa una **copia** del progetto, lì `git lfs pull` e `$G --headless --path . --import`, e si prova sempre nella copia. L'errore «DoubleSlider» durante l'import è dell'addon del terreno.

## Stazioni a gioco chiuso (grill con l'utente del 2026-12-21)

| Decisione | Scelta | Perché | Da rivedere quando |
|---|---|---|---|
| Gioco chiuso | Le stazioni lavorano **col tempo vero**, anche a gioco chiuso (già così nel codice: ora d'inizio salvata, `CraftingStation.now()`, `docs/gameplay.md` → «Stazioni e metallo») | il grind più gentile per un gioco da telefono: carichi, chiudi, torni a lavoro fatto | — |
| Tempi | **~3×** il prezzo attivo degli ingredienti (regola 3); il Crafting a mano resta di pochi secondi | aspettare diventa organizzarsi; il lingotto viene ~4 min come in Frostborn (confronto sotto) | prova F5 dei tempi nuovi |
| Limite | **20 pezzi** nella casella del materiale (`slot_cap`); **banco e telaio 40 dal focolare 4** (`big_cap`, sì dell'utente del 2026-12-22: si ricaricano meno spesso, costi e tempi uguali): un carico pieno finisce in qualche ora, tornare dopo un giorno non vale più che tornare la sera | niente accumulo senza fatica | arrivano i livelli della base (più caselle o stazioni doppie) |
| Avviso | **Nessuna notifica** sul telefono per ora; in gioco il suono «pronto» | le notifiche Android chiedono un permesso e un plugin | il ciclo carica-chiudi-torna è provato |
| Orologio spostato | **Si lascia fare**: un giocatore solo, niente in vendita che accorci i tempi, chi bara toglie solo a sé. Solo: l'orologio che torna indietro non deve far perdere il lavoro già fatto | nessun danno ad altri, nessun controllo da costruire | arriva qualcosa di condiviso (classifiche, scambi) |

Tempi nuovi (regola 3, ~3× e arrotondati; nei `craft_time` di `data/recipes/` dal 2026-12-21):

| Prodotto | Stazione | Attivo | Prima | Ora | Carico pieno (20) |
|---|---|---|---|---|---|
| Asse (2 legna) | banco del falegname | 9 s | 15 s | 30 s | 10 min |
| Cuoio (1 pelle) | conceria | 45 s | 60 s | 2 min 15 | 45 min |
| Strisce di pelle (1 cuoio → 3) | conceria | 45 s | 45 s | 2 min 15 | 45 min |
| Lingotto (2 minerale + 1 legna; o 4 rottami + 1 legna) | fucina | 85 s | 90 s | 4 min 15 | 1 h 25 |
| Chiodi (1 lingotto + 1 legna → 4) | fucina | 90 s | 90 s | 4 min 30 | 1 h 30 |
| Tessuto (2 fibre) | telaio | 6 s | 10 s | 20 s | 7 min |

Progressione delle stazioni (falegname → fucina → conceria → telaio, a gradini come Frostborn): `docs/gameplay.md` → «Progressione delle stazioni sul modello di Frostborn» (2026-12-21); dopo il cambio, i tempi della tabella seguono la stazione nuova (cuoio e strisce alla conceria).

Cosa cambia nel ritmo: i traguardi di `balance_report.gd` contano solo il lavoro attivo e non si muovono. Il primo attrezzo di ferro chiede 5 lingotti (4 + 1 per i chiodi): ~21 min di fucina più 4 min 30 di chiodi, da riempire con una visita in zona o una pausa.

## Confronto con Frostborn (2026-12-21)

Dal wiki (pagine omonime; date tra parentesi = ultima modifica). Rese di Frostborn: pino 4 colpi → 3 tronchi, calcare e ferro 5 colpi → 3 (9 nelle zone del nord) (`Pine_Tree`, `Limestone_Deposit`, `Iron_Deposit`, 2026-09); da noi ~1 pezzo a colpo, ferro 4 a giacimento. Per confrontare i costi conviene contare i **colpi** (nodi), non i pezzi: un tronco loro vale ~1,3 legna nostre.

| Cosa | Noi | Frostborn | Lettura |
|---|---|---|---|
| Piccone di pietra | 4 legna + 6 pietra | 3 tronchi + 4 calcare (2026-09) | uguale in colpi (~10) |
| Accetta di pietra | 5 legna + 3 pietra | 4 tronchi + 3 calcare (2026-09) | noi ~20% meno |
| Lancia | 6 legna + 2 pietra | 2 tronchi + 2 calcare (2026-09) | noi ~30% di più |
| Durabilità attrezzi base | ~100 colpi | 50 colpi (~12 pini) (2026-09) | noi il doppio |
| Riparare | a casa, col materiale del pezzo, torna nuovo | al tavolo, 3 s: gratis perdendo il 10% di durata massima, o coi materiali | noi una strada sola, senza perdite |
| Baule | 10 legna + 4 fibre + 1 fune (3 fibre), 20 caselle | 5 tronchi + 5 fibre + 2 funi (4 fibre), 15 caselle (2021) | noi più legna, più caselle |
| Banco | 20 legna + 8 pietra + 4 funi | 10 tronchi + 3 minerale di ferro (2026-09) | loro meno legna ma ferro subito |
| Fucina | 4 assi + 16 pietra + 2 minerale | 6 assi + 10 calcare + 6 minerale, livello 7 (2024) | loro 3× il ferro |
| Telaio | 10 assi + 3 lingotti + 2 resina + 4 ossa + 4 rottami, livello 12 | 20 assi + 12 lingotti + 8 resina + 10 fermagli d'osso + 15 rottami, livello 28 (2021) | loro da fine gioco, noi da metà |
| Assi | 2 legna → 1, 30 s | 1 tronco → 1, 4 min (2021) | loro 8× il tempo |
| Lingotto | 2 minerale + 1 legna, 4 min 15 | 2 minerale, 4 min; 4 rottami, 2 min 40 (2021) | uguale |
| Cuoio | 1 pelle, 2 min 15 | 1 pelle, 4 min (2021) | loro ~2× il tempo |
| Fune | 3 fibre a mano, 2,5 s | 2 fibre, rastrelliera da concia, 4 min (2021) | noi più fibre, nessuna attesa |
| Tessuto | 2 fibre, 20 s | 2 fibre, 2 min (2021) | stesso costo |
| Chiodi | 1 lingotto + 1 legna → 4, 4 min 30 | 1 lingotto, 4 min (resa non scritta) (2021) | uguale |
| Strisce di pelle | 1 cuoio → 3, 2 min 15 | 2 pelli gelate, 2 h 24 (2021) | loro materiale raro e lunghissimo |
| Piccone di ferro | 4 lingotti + 2 assi + 4 chiodi + 4 strisce | 4 lingotti + 6 assi + 2 chiodi + 5 strisce, livello 24 (2021) | quasi uguale |
| Accetta di ferro | come il piccone | 5 lingotti + 6 assi + 3 chiodi + 5 strisce (2021) | loro un po' di più |
| Bende / unguento | 2 tessuto + 1 fune / 2 fibre + 2 bacche | 4 tessuto + 2 funi / 2 fibre + 2 bacche (2021 / 2025) | bende metà; unguento uguale |
| Pavimento / muro livello 1 | 4 / 6 legna | 1 tronco / 1 tronco (2026-02) | noi 4–6× |
| Pavimento / muro livello 2 | 4 assi / 4 assi + 1 chiodo | 5 assi + 5 calcare / 20 assi + 10 calcare (2026-02) | loro 1,5× / 4× |

Lettura d'insieme: **i costi in materiali sono quasi gli stessi** (attrezzi di pietra e di ferro, lingotto, tessuto, unguento); le differenze vere sono tre. 1) **Tempi delle stazioni**: loro 4 min come base (fino a ore), noi da 20 s a 10 min (dal 2026-12-21 lavorano anche a gioco chiuso). 2) **Muri**: il loro livello 1 costa quasi niente e il livello 2 molto, noi l'opposto. 3) **Ferro presto**: loro chiedono minerale di ferro già per il banco e 6 per la fornace.

## Da fare
- ~~Prova F5 cronometrata con una partita nuova~~ (provata su PC e telefono, detto dall'utente il 2026-12-18).
- ~~Decidere come rendere banco e fucina più impegnativi senza alzare le quantità~~ (2026-12-21: tempi ~3× a gioco chiuso, → «Stazioni a gioco chiuso»; si riapre dopo la prova F5 se non basta).
- Prova F5 dei gradi 3 e 4: quante uscite servono davvero per rame, pelliccia, cristalli e schegge.

## I re misurati (2026-12-27)

L'utente: «boss più sfidanti», «necessario impegnarsi». Numeri di Claude, da provare con F5.

**Duravano la metà di quello che si credeva.** `tools/godot/king_arena.gd` (solo la sala del re, giocatore automatico, abilità 0,6, bende, stufato, unguenti o pozione di gelo) contava anche il risveglio dal sarcofago e il bottino, una quarantina di secondi. Contando solo lo scontro, dal primo passo del re alla caduta, e coi livelli a cui ci si arriva giocando:

| Re (livello) | Vestiti e arma | Prima: vinti, durata | Ora: vinti, durata |
|---|---|---|---|
| Vemund (8) | cacciatore, lancia d'osso | 8 su 8, 20 s | **17 su 20, 47 s** |
| | lo stesso, col tumulo intero prima (livello 10, Forza 30) | 12 su 12, 24 s | **16 su 24, 56 s** |
| Vemund (11) | grado 2 | 8 su 8, 15 s | 12 su 12, 28 s |
| Ketill (15) | grado 2 | 8 su 8, 50 s | **16 su 20, 64 s** |
| | un grado sotto | 7 su 8, 63 s | 0 su 8 |
| Skarde (22) | grado 3 | 8 su 8, 55 s | **9 su 12, 66 s** |
| | un grado sotto | 8 su 8, 72 s | 0 su 12 |
| Senza Nome (25) | grado 4 | 8 su 8, 37 s | **15 su 20, 64 s** |
| | un grado sotto | 8 su 8, 50 s | 0 su 8 |

- **Traguardi**: col grado giusto 60–80% di vittorie in 50–70 s; con uno in meno quasi mai, nemmeno a mano brava (abilità 0,9: 1 su 18). Sono i 15 punti a grado che lo vogliono: un re giusto per un vestito toglie 1,7 volte tanto a chi ha quello prima. Non è un muro: i pezzi si cambiano uno alla volta e i materiali stanno nelle terre di prima. Vemund è il primo e perdona: con l'abito da cacciatore si vince al primo tentativo due volte su tre, e chi perde lo lascia quasi sempre a un soffio. Più duro (vita 1450, colpi 35 e 49) era metà e metà, e nelle partite intere si perdeva anche cinque volte di fila: scartato.
- **Com'è fatto**: più vita, perché le fasi abbiano il tempo di farsi vedere (Vemund da 800 a 1350, Ketill da 2150 a 2700, Skarde da 2850 a 3000, Senza Nome da 4300 a 6700), colpi più pesanti (+4%, +23%, ×2,1, ×2,5: il vestito epico adesso ne toglie il 60%) e pause più corte (Ketill 2,7 s, Skarde 2,5, Senza Nome 1,9).
- **Nessun colpo solo ammazza**: il più forte toglie il 22, 30, 44 e 39% della vita col grado giusto, al massimo due terzi con uno in meno.
- **Il giocatore automatico guarda il lampo**: i colpi trattenuti e il ritmo che cambia ([combat.md](combat.md) → «Nemici meno a memoria») a lui non costano niente, a una persona sì. Per questo si sta dalla parte facile dei traguardi.
- **Coi gesti nuovi non cambia** (2026-12-28, un gesto per mossa e un passo nel colpo): Vemund 15 su 20 in 45 s (grado 2: 12 su 12, 31 s), Ketill 16 su 20 in 56 s, Skarde 16 su 20 in 57 s, Senza Nome 16 su 20 in 66 s. Nessun numero toccato.
- **Senza le armi del custode** (2026-12-28, 8 semi a riga: indicativo): Skarde con esploratore e spada di ferro 1 su 8 in circa 66 s, col martello di Ketill 6 su 8 in 43 s; Senza Nome con lo jarl e la spada di ferro 4 su 8 in 95 s, col signore dei lupi e il martello 7 su 8 in 50 s. Finché non ci sono le armi nuove il martello è la strada giusta: è un buco noto, i re non si toccano.
- **Con la spada del corvo** (2026-12-28, 24 semi): Skarde con l'esploratore, livello 22, 17 su 24 in 52 s: di nuovo nei traguardi, senza toccare il re. Resta il buco del grado 4 contro il Senza Nome.
- **Più semi insieme: una cartella di salvataggio per uno.** `king_arena.gd` scrive sempre nella stessa e due lanci in parallelo si cancellano il file (alcuni si chiudono senza riga `RE`). Su Linux basta `XDG_DATA_HOME=<cartella diversa>` a ogni lancio.
- **Per giudicare un re servono almeno 12 semi, meglio 24**: con 12 il caso sposta il risultato di 15 punti. Il primo re si misura anche con `--whole`: davanti alla sala si arriva con parte delle cure già usate.
- **La settima discesa bloccata** della misura del 2026-12-22 era un difetto di `king_arena.gd`, non del gioco: portava il giocatore oltre la porta ad anelli senza aprirla, e sulla soglia la sala si spegneva col re dentro. Corretto.
- **Cura man mano** (2026-12-24): scelti circa 10 punti al secondo; a 7 il primo re diventava un muro (0 su 3).
- **Livelli dell'atto III**: dal 17 al 24 in circa 30 minuti, uno ogni 4–5 minuti contro gli 8–9 dell'atto II.

### I morti delle cripte (2026-12-28)

Rifacendo le figure si è visto che i morti col nome cadevano in **5–10 secondi** col grado giusto, sempre, con una o due mosse: vita e colpi erano di prima dei quattro gradi. Numeri di Claude, da provare con F5. `king_arena.gd --dead=<nome> --land=<terra>`, abilità 0,6, tutti e dodici i morti (due per modo di combattere), quattro semi a riga.

| Anello (vestiti, livello) | Vita · colpo prima | Ora | Vinti | Durata | Cure a chi vince |
|---|---|---|---|---|---|
| Verde (cacciatore, 6) | 380 · 26 | **900 · 30** | 40 su 40 | 18–25 s | 1–2 |
| Arancione (grado 2, 13) | 830 · 48 | **1950 · 58** | 39 su 40 | 24–34 s | 1–3 |
| Rosso (grado 3, 20) | 920 · 63 | **2900 · 98** | 24 su 24 | 26–34 s | 1–3 |
| Un grado sotto, arancione (11) | | | 17 su 24 | 36–58 s | 3–7 |
| Un grado sotto, rosso (17) | | | 19 su 24 | 32–52 s | 3–7 |

- **Il posto giusto**: più di un capo, meno di un re (45–65 s). Col grado giusto si vince quasi sempre, perché la cripta è una deviazione e i sigilli delle terre rosse la prima volta passano da lì; il conto si paga in cure, dopo tre o quattro stanze di morti.
- **Un grado sotto** si passa tre volte su quattro, a caro prezzo: il più duro è chi beve, che si riprende quello che toglie.
- **Il Veglio** con le mosse sue (Thordis, Hrolf, Brand, Asgerd; quattro semi a testa e per anello): 46 vinti su 48 col grado giusto, 26–31 s nelle verdi, 31–45 nelle arancioni, 30–41 nelle rosse, 1–3 cure; un grado sotto 36 su 40, 46–56 s e 2–5 cure. Coi primi numeri si vinceva sempre e quasi senza cure: colpi alzati due volte di circa un decimo, pausa fra gli attacchi da 2,4 a 2,1 s.
- **I Legati** (60% di quella vita a testa, chi cade si rialza): 24 vinti su 24 col grado giusto, 20–40 s e una o due cure; un grado sotto 15 su 16, 34–55 s e 2–4 cure. Colpi alzati di un decimo dopo la prima misura (30 su 32 un grado sotto).
- **Il Portachiusa** con la porta legata alla vita (`PIECE_TAKES`): 24 su 24, 21–40 s e 1–3 cure; un grado sotto 15 su 16, 40–57 s e 4–5 cure. La porta regge 12–19 secondi (Bersi, che l'ha già a metà, 7); contando i colpi scoppiava dopo 2.
- Una figura nuova si misura così, su tutti e tre gli anelli.

### Con Giro e Balzo (2026-12-23)

Stessa arena, davanti al re, abilità 0,6, 12 cibi, tre semi con le mosse e tre senza (`--moves=0`). Vinti tutti e 24. Le durate di questa sezione contano ancora risveglio e bottino: lo scontro vero è circa 40 s più corto.

| Re (Forza) | Durata con · senza | Danni presi con · senza | Danno dato dalle mosse |
|---|---|---|---|
| Vemund (34) | 48 · 73 s | 146 · 231 | 25% |
| Ketill (52) | 75 · 83 s | 248 · 348 | 26% |
| Skarde (78) | 117 · 122 s | 428 · 385 | 19% |
| Senza Nome (104) | 66 · 81 s | 142 · 237 | 22% |

- Tetto delle mosse: **30% del danno**. I primi numeri (Balzo ×2 ogni 12 s, Giro ×1,5 ogni 8 s) ne facevano il 36–39%: abbassati a ×1,5 ogni 14 s e ×1,4 ogni 10 s.
- I re restano facili come prima, un po' più corti: la ritaratura è ancora da fare, alla fine.
- **Con dentro anche la catena** (quella scelta) e gli urli la difficoltà cambia poco. Vemund e Ketill con dodici semi, con e senza mosse: 41 vinti su 48, contro 40 su 48 coi colpi di prima, e durate simili (57 e 79 s con le mosse, prima 51 e 81). Contro il gioco di develop, con sessanta semi per re: 108 vinti su 120 contro 98, e circa un quinto di danni presi in meno. Circa un duello su sei va perso per caso: per giudicare un re tre semi non bastano, dodici sì.

Partite intere col giocatore automatico (70 minuti ciascuna, catena compresa, medie per partita):

| | Partite | Morti | Fughe | Uccisi | Vita persa per nemico |
|---|---|---|---|---|---|
| Mosse e gruppetti | 5 | 1,6 | 20 | 136 | 21,3 |
| Mosse, nemici sparsi | 5 | 0,0 | 7 | 153 | 20,7 |
| Né mosse né gruppetti (com'era) | 4 | 1,2 | 24 | 126 | 22,0 |

- Lettura: i gruppetti si riprendono il vantaggio che danno le mosse, e la difficoltà resta più o meno quella di prima. Niente ritocchi. Campioni piccoli: una partita sola può avere tre morti, un'altra nessuna.
