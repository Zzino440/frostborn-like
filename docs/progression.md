# Progressione del giocatore

Come cresce chi gioca, dal primo ramo raccolto al proprio nome inciso nella pietra. Tumuli e re nel dettaglio: [dungeon.md](dungeon.md). Costi e tempi: [balance.md](balance.md).
**Stato: scritto e costruito da Claude in autonomia il 2026-12-22 su richiesta dell'utente («è importante soprattutto la progressione in sé, non la cosa dell'inverno»); ogni scelta è da confermare in gioco.**

## In breve

- **L'aggancio in una frase:** «Ti sei svegliato senza nome. Fattene uno.»
- **Perché tira:** quattro re si sono fatti seppellire vivi e hanno preso i nomi degli altri per non essere dimenticati. Chi perde il nome non muore: cammina (i draugr). Ogni re che abbatti apre una terra nuova, ti lascia la sua forza e aggiunge una strofa alla tua saga.
- **La domanda che fa andare avanti:** sulla mappa c'è dal primo giorno un tumulo senza segni sulla porta. Di chi è?
- **Si vede:** il soprannome sotto il livello cambia, l'equipaggiamento cambia aspetto a ogni gradino, il focolare cresce, sul plastico le terre dei re abbattuti si riaprono.
- **Il grind ha sempre uno scopo**: un obiettivo a pochi minuti, uno a una sessione, uno a molte ore, tutti e tre sullo schermo. Quante uscite ci vogliono, e perché: [balance.md](balance.md) → «Economia severa», «La curva».

## Le cinque scale (una per ogni gusto)

| Scala | Cosa dà | Si sale con | Codice |
|---|---|---|---|
| **Fama** (livello 1–25 e oltre) | vita, ricette nuove, una runa ogni due livelli, soprannomi | tutto quello che si fa, soprattutto le prime volte | `Progress`, `RecipeData.level` |
| **Equipaggiamento** (4 gradini) | quanto reggi e quanto fai male, letto in un numero solo: la **Forza** | materiali di una terra nuova + le stazioni | `ItemData.power`, `Player.power()` |
| **Focolare** (7 gradini) | stazioni, bauli, cucina, mercante | materiali, poi i re | `Hearth`, `data/hearth/` |
| **Terre e re** (3 anelli + il tumulo senza nome) | posti, nemici, materiali nuovi | sigilli → tumulo → re | `Progress.kings`, `PlaceData.kings_needed` |
| **Rune e urli** | come giochi: 24 segni passivi, tre vie, 6 urli attivi da una a tre parole | livelli, pietre del canto, i primi due re (le parole) | `data/runes/`, `data/galdr/` |

## Il giro

| Giro | Dura | Si apre con | Si chiude con |
|---|---|---|---|
| **Uscita** | 7–10 min | scegli un luogo: risorse, Forza consigliata, chi porta il sigillo | esci dalla nebbia col bottino e forse un sigillo |
| **Sessione** | 15–20 min | ritiri ciò che le stazioni hanno fatto a gioco chiuso | un pezzo nuovo addosso, nella base o una runa; stazioni cariche |
| **Anello** | un'ora e mezza il primo, poi 3–4 h | una terra nuova | il re abbattuto: dono, terra dopo, scheda del focolare |
| **Storia** | ~12 h, 60–66 uscite: una decina di sere da un'ora | «di chi è il tumulo senza segni?» | il tuo nome; poi il tumulo senza fondo |

## Tabella di marcia

(Rifatta il 2026-12-28 con l'economia severa: stima su giocatori simulati che giocano un'ora a sera, attese delle stazioni comprese; da confrontare con F5. Ogni tratto è un po' più lento di quello prima: basi, cose intermedie, cose avanzate.)

| Ore | Si fa | Si apre | Livello | Lontano |
|---|---|---|---|---|
| 0–0:10 | rami e sassi, focolare acceso, attrezzi di pietra, due lupi | la base, la domanda | 1–2 | «Quattro tumuli sulla mappa» |
| 0:10–0:30 | prima uscita nel bosco, banco, baule | prima runa, richieste dei corvi | 2–4 | la fucina |
| 0:30–1:00 | Pietraia, fucina, abiti da cacciatore, primo urlo | primo sigillo | 4–6 | primo ferro |
| 1:00–1:30 (9–10 uscite) | focolare 3, tre sigilli | conceria, **banco delle riparazioni**, seconda fucina e secondo banco; **Tumulo del Cacciatore** | 6–9 | Vemund, il primo re |
| 1:30–5:00 (17–21 uscite) | conceria, ferro: attrezzi, spada, abito del battitore o del veterano; Bosco cupo e Gola: primi legno duro e rame, orsi, predoni | telaio, mercante, seconda parola degli urli | 9–15 | Ketill |
| 5:00–9:00 (19–24 uscite) | focolare 5: abito dell'esploratore, del corvo o del cervo, arma del corvo o bastone del cervo, attrezzi rinforzati; Foresta morta e Picchi | incudine, secondo orto e secondo capanno, terza parola | 15–21 | Skarde |
| 9:00–12:30 (15–16 uscite) | focolare 6: acciaio, abito del signore dei lupi, dello jarl o della brace, bastone del drago | pietra delle rune, giuramenti, il tumulo senza nome | 21–25 | il finale, il nome |
| dopo | tumulo senza fondo, prove più dure, **giuramenti** nelle terre (dal gradino 6 del focolare), trofei | rune mancanti, record | 25+ | quanto in fondo arrivi, tre anelli per ogni terra, le sei terre tue |

**La saga va con la tabella** (passi riordinati il 2026-12-28, prova in `test_saga.gd`): ogni atto finisce col re, e le cose del grado nuovo si chiedono subito dopo, coi materiali appena trovati. Conceria, banco delle riparazioni, ferro e abito di grado 2 dopo Vemund; incudine e grado 3 dopo Ketill; pietra delle rune, acciaio e abito epico dopo Skarde; il settimo gradino del focolare dopo il finale. Perché: [balance.md](balance.md) → «La curva», regola 9.

## Fama: i livelli

- Per passare dal livello *n* al successivo servono **100 × n** punti fino al 3 e **250 × n** dal 4 (dal 2026-12-28; prima 100 × n fino in fondo): **74.100** fino al 25, ~12 h. I primi tre si fanno in un'uscita o due, come prima; poi un'uscita vale da due terzi di livello nel primo atto a un terzo nel finale. 3 di vita a livello. Oltre il 25 ogni livello costa 6.250 e dà una runa, finché ce ne sono.
- **Perché più cari**: con l'economia severa i materiali chiedono più del doppio delle uscite; coi livelli di prima si sarebbe arrivati al 25 a metà storia, e da lì in poi nessun livello avrebbe aperto più niente.
- **Ogni livello apre qualcosa di visibile**: ricette nuove (`RecipeData.level`, prima si vedono col lucchetto) o una runa (3, 5, 7…). È l'aggancio che l'utente aveva già previsto («quando arrivano i livelli basta agganciarli», `gameplay.md` → «Progressione delle stazioni»).
- **Mai un muro**: il livello di una ricetta sta sotto quello a cui si arriva giocando quando se ne hanno i materiali (controllo in `balance.md`).
- Il livello non chiude mai un luogo: la Forza consigliata è un consiglio.

| Punti per | Quanti |
|---|---|
| colpo che dà legna o pietra · ramo o sasso · ciuffo o cespuglio · colpo su ferro · su rame · su cristallo | 2 · 2 · 3 · 10 · 13 · 14 |
| lupo · draugr · nemico arancione · nemico rosso | 20 · 25 · 50 · 100 |
| nemico forte (porta il sigillo) · re | ×3 · 400 / 700 / 1.000 / 1.500 |
| baule · uscita in zona | 15 (25 fino al 2026-12-22: ora i bauli sono di più) · 30 |
| **prime volte**: luogo · oggetto creato (gradino 1–4) · pezzo costruito · pietra letta | 100 · 30/60/120/200 · 15 · 80 |
| obiettivo della saga · richiesta di un corvo | 50–300 · 60–150 |

Regola: circa 45% combattere, 25% raccogliere e costruire, 30% prime volte e obiettivi. Smontare e rimontare, riprendere dal proprio baule, picchiare i manichini: niente punti.

**Soprannomi** (sotto il livello, nella schermata Eroe): 1 Senza nome · 3 Mano nuda · 5 Spaccalegna · 8 Cacciatore di lupi · 11 Lama di ferro · 14 Terrore dei tumuli · 17 Spezza-anelli · 20 Guardiano · 23 Flagello dei re · 25 il nome che si è scelto.

## Equipaggiamento: quattro gradini e la Forza

Ogni gradino costa da due volte e mezza a tre volte e mezza il precedente e chiede un materiale della terra nuova; dal secondo in su **il pezzo vecchio è un ingrediente del nuovo**: niente si butta.

| Gradino | Vestiti (difesa / riduzione, set intero) | Armi: danno | Da dove |
|---|---|---|---|
| 1 comune | **da cacciatore** 8 / 15% | lancia 25, lancia d'osso 32 | ossa, fune, tessuto, pelli |
| 2 non comune | **del battitore** (`studded`) o, dal 2026-12-24, **del veterano** (`bulwark`) 12 / 30% | spada di ferro 47, seax 40, ascia da guerra 71 | ferro, cuoio, chiodi |
| 3 raro | **dell'esploratore** (`explorer`, dal 2026-12-23) o, dal 2026-12-24, **del corvo** (`raven`) o, dal 2026-12-29, **del cervo** (`stag`, il mago) 16 / 45% | spada e arco del corvo, bastone del cervo; lancia e ascia da rifare (`TODO.md` → «Scala di progressione da rifare») | rame, legno duro, pelliccia d'orso (corvo: ferro; cervo: tessuto e ossa), argento del tumulo |
| 4 epico | **del signore dei lupi** (`wolf`, 2026-12-24) o **dello jarl** (`jarl`, 2026-12-25) o **della brace** (`cinder`, il mago, 2026-12-29) 20 / 60% (il custode `runekeeper` è stato tolto il 2026-12-28) | bastone del drago (2026-12-30) e il martello di Ketill, che si trova; le altre da rifare | acciaio, cristalli di gelo, schegge runiche, argento |

- **Il vestito è il salto più grosso** (2026-12-27): ogni gradino toglie 15 punti in più ai colpi, e i nemici della terra dopo picchiano in proporzione. La serie del guerriero ha più difesa (16 · 22 · 28) → [balance.md](balance.md) → «Quattro gradi di equipaggiamento».
- **Forza** = livello + quello che dà ogni pezzo (`ItemData.power`): circa 20 a gradino pieno. Verde, ambra o rossa accanto a quella consigliata dal luogo.
- Attrezzi: il ferro apre rame e legno duro, quello rinforzato i cristalli. Quanto durano e come si riparano: `balance.md` → «Quanto durano le cose», «Riparare».
- Nemici: vita ×1,7 e un gesto nuovo a ogni anello. Con l'arma del gradino un nemico comune cade in 2–4 secondi di colpi, uno forte in 4–8 (chi porta il sigillo fino a 12), un re in 50–70 s di scontro vero.

## Le terre

Tre anelli sul plastico, ognuno con una terra boscosa, una rocciosa e un tumulo. Ogni terra ha un materiale suo, un nemico suo e un gesto da imparare.

| Anello | Terre | Materiali | Nemici |
|---|---|---|---|
| verde | Bosco di pini, Pietraia | pelli, ossa, fibre, ferro, resina | lupi, draugr; forti: capobranco, draugr con l'ascia |
| arancione (1 re) | Bosco cupo, Gola delle rocce | legno duro, rame, pellicce | orsi, predoni, arcieri; forte: capo dei predoni |
| rosso (2 re) | Foresta morta, Picchi di ferro | acciaio, cristalli di gelo, schegge runiche | lupi e draugr di brina, guardie dei tumuli; forte: capitano |
| — (3 re) | Tumulo senza nome | tutto | te stesso |

**Il portasigillo**: a ogni uscita (dalla seconda) un nemico forte tiene un pezzo di sigillo del tumulo di quell'anello, segnato sulla minimappa. Tre sigilli aprono il tumulo la prima volta, uno le volte dopo. Così ogni uscita ha un bersaglio, e lo si affronta quando si vuole.

**Le ultime due porte** (2026-12-27, il finale non si salta; da provare con F5). Il giocatore automatico arrivava in fondo senza aver mai visto i Picchi di ferro e col focolare 5. Quindi, solo la prima volta:

| Porta | Oltre ai re e ai tre sigilli vuole | Perché non è un muro |
|---|---|---|
| Tumulo del Gelo | almeno un sigillo dalla Foresta morta e uno dai Picchi di ferro (vale anche quello di una cripta di lì) | sono due uscite che la saga chiede già |
| Tumulo senza nome | il focolare al gradino 6, Fuoco delle rune | chiede Ketill e materiali che a quel punto si hanno; il 7 vuole Skarde e resta facoltativo |

I sigilli in più della stessa terra non si perdono: restano per le porte dopo. Caduto Skarde, i sigilli rossi si contano per la quarta porta, e le cripte rosse li danno finché servono. Chi giocava prima e aveva già tre sigilli rossi apre come allora. Regole in `Progress` (`SEALS_FROM`, `lands_missing`, `seals_counted`, `can_open`) e `PlaceData.hearth_needed`; una terra o una porta nuova si aggiunge lì.

Il gioco dice cosa manca ovunque compaiano i sigilli, con le stesse parole (`SealBearer.needs`: «Un sigillo a uscita dal nemico più forte: Bosco di pini o Pietraia.», «Ne manca uno dai Picchi di ferro: ce l'ha il nemico più forte.», «La porta vuole il focolare al gradino 6.»): segnatore, scheda e finestra del tumulo, scheda del re; sulla mappa è segnata la terra da cui manca. Il sigillo che apre un tumulo per la prima volta si annuncia in grande («Si apre il Tumulo del Cacciatore») e la mappa del mondo, alla prima apertura, ci porta sopra la camera come per le terre nuove.

## Le terre conosciute (2026-12-25, scelte di Claude da confermare giocando)

**Il problema**: misurando le partite automatiche (`play_bot.gd`), nel secondo e terzo atto passavano 7–10 minuti fra una novità e l'altra, e una terra già vista non chiedeva più niente. Allungare i costi l'avrebbe peggiorato («grind onesto»). Quindi ogni terra ha **otto tacche**: otto cose da farci almeno una volta, tutte con quello che nel gioco c'era già.

| Tacca | Come si fa |
|---|---|
| il suo luogo unico | arrivarci davanti: c'è a ogni visita, mai nello stesso punto |
| Le pietre di Ásta | leggerle tutte e due |
| Il baule nascosto | trovarlo e aprirlo: non c'è sempre |
| Chi porta il sigillo | abbatterlo lì |
| La cripta | trovare la porta, scendere e mettere a riposo chi ci sta |
| Quello che dà | prendere lì una certa quantità del materiale della terra (5–6 visite, tabella sotto; dal 2026-12-28 quantità più basse, perché le vene sono poche) |
| La notte del branco | restare finché arrivano i lupi, poi uscire vivi dalla nebbia |
| La parola data | mantenere lì un giuramento (dal gradino 6 del focolare) |

| Terra | Luogo unico | Quello che dà |
|---|---|---|
| Bosco di pini | Il pino caduto | 240 Legno |
| Pietraia | Il colosso spezzato | 30 Minerale di ferro |
| Bosco cupo | Il campo dei predoni | 30 Legno duro |
| Gola delle rocce | Le ossa del gigante | 28 Minerale di rame |
| Foresta morta | Il cerchio di pietre | 14 Scheggia runica |
| Picchi di ferro | La nave nella neve | 60 Cristallo di gelo |

- **Ogni tacca** dà Fama: 20, 30 o 40 secondo l'anello (1.440 in tutto, mezzo livello a metà gioco).
- **A quattro tacche «Terra conosciuta»**: il branco ci mette un minuto in più ad arrivare.
- **A otto «Terra tua»**: due minuti in più, il vecchio fuoco lo si trova già acceso e segnato sulla minimappa («Riposato» per quattro minuti), e lo **stendardo della terra** da appendere in casa (comodità +2).
- **Perché questi premi**: tempo e sicurezza in un posto che si conosce, mai materiali o forza. Chi le salta non resta indietro.
- **Dove si vedono**: otto trattini sotto il nome della terra sulla mappa del mondo, otto segni nella scheda e nella finestra del viaggio (tenuti premuti dicono cosa manca), la scheda del ritorno ([ui.md](ui.md) → «Mappa del mondo»).
- **Le partite di prima** si ritrovano le tacche già meritate (pietre lette, giuramenti mantenuti), dette in una riga sola.
- Scartati: liste giornaliere, materiali più cari, livelli in più, «bauli e giacimenti sulla minimappa» come premio (è già la runa Ansuz).
- Codice: `Saga.notches` (`game/systems/saga/notches.gd`), dati in `data/notches/` e, per terra, in `PlaceData` («Tacche»); prova `test_notches.gd` → `NOTCHES ok`. Una terra nuova vuole `landmark`, `landmark_path`, `harvest`, `harvest_count` e il suo `build_banner_<terra>` (`tools/land_banners.py`).

## I presagi (2026-12-25, scelte di Claude da confermare giocando)

Ogni tanto una terra già conosciuta cambia per una visita: è l'appunto dell'utente sugli «eventi sulle mappe». Dal secondo gradino del focolare, tornando a casa può cadere un presagio su una terra aperta; resta finché non ci si va, tre giornate al massimo. **Sempre uno scambio**: qualcosa di più e qualcosa di peggio, mai solo un regalo. Chi non ci va non perde niente.

| Presagio | Dove | Cosa cambia |
|---|---|---|
| Luna dei lupi | ovunque | è notte, lupi il doppio, gli altri la metà |
| Fuochi sui tumuli | Bosco di pini, Pietraia, Foresta morta, Picchi | è notte, un quarto di morti in più, il baule nascosto c'è di sicuro |
| La frana | Pietraia, Gola, Picchi | minerale +60%, meno alberi, il branco arriva prima (×0,7) |
| Il vento ha tagliato | Bosco di pini, Bosco cupo | rami a terra ovunque, 40% di alberi in piedi in meno |
| Stagione piena | Bosco di pini, Pietraia, Bosco cupo (non d'inverno) | piove, piante il doppio, lupi la metà, gli altri un terzo in più |
| La carovana perduta | ovunque | tre sacchi in più e un baule sorvegliato di sicuro, nemici più forti del 15% |
| Il gelo è sceso | tutte tranne i Picchi | il freddo morde e nevica, il branco non caccia, metà delle piante |

- **Quando**: a ogni giornata 6 volte su 10 se c'è posto (il primo di sicuro), uno solo per volta, due da tre terre aperte in su. Mai sulla terra da cui si esce, mai su una terra verde nelle prime due visite finché nessun re è caduto, mai lo stesso di fila; solo nell'anello più avanti e in quello prima. Usato, finisce con la giornata.
- **Dove si vedono**: targhetta viola sul medaglione della terra, annuncio sotto il titolo della mappa del mondo la prima volta, riga nella scheda e nella finestra del viaggio, annuncio grande all'ingresso.
- **Quanto pesano**: la visita rende dal −11% al +34% → [balance.md](balance.md) → «Tacche e presagi».
- **I giuramenti vincono**: con «Notte fonda» è notte comunque; con «Preda» il branco arriva anche col gelo.
- Scartati: la «nebbia fitta» (sul telefono si vede già poco lontano), presagi che chiudono una terra (sarebbe un muro), conti alla rovescia in ore vere.
- Codice: `Seasons.omens` (`game/systems/seasons/omens.gd`), dati in `data/omens/`; prova `test_omens.gd` → `OMENS ok`. Per vederli subito: menu Cheat → Mappa → «Fai cadere un presagio…».

## Il focolare

Il livello della base (`BuildPieceData.unlock_tier` = gradino che serve). Si accende nei primi minuti ed è il centro della casa.

| Gradino | Apre | Chiede |
|---|---|---|
| 1 Brace | banco del falegname, riposo (+10% Fama, +50% cure) | legna, pietra |
| 2 Fiamma | fucina, orto, richieste dei corvi | legna, pietra, ossa |
| 3 Fuoco vivo | conceria, paiolo, **banco delle riparazioni** (dal 2026-12-28: prima di lui non si ripara niente), **una seconda stazione di ogni tipo** (banco, fucina, conceria, paiolo; dal 2026-12-28) e 40 posti a casella, capanno del taglialegna, +1 baule; da riposati +10 di vita | assi, pietra, lingotti di ferro |
| 4 Gran fuoco | telaio, mercante, ceppo grande, +1 baule | **re Cacciatore** + assi, lingotti di ferro, cuoio, argento |
| 5 Fuoco del fabbro | incudine (gradino 3; stivali e bracciali si fanno già alla fucina), tettoia della legna, un secondo orto e un secondo capanno, +1 baule; da riposati armi e attrezzi si consumano il 20% in meno | assi dure, lingotti di rame e di ferro, argento |
| 6 Fuoco delle rune | pietra delle rune (gradino 4; stivali e bracciali già all'incudine), +1 baule; da riposati urli e mosse tornano il 15% prima; **un giuramento**; **la porta del Tumulo senza nome** («Le ultime due porte») | **re Fabbro** + assi dure, lingotti di rame, pellicce d'orso, argento |
| 7 Fuoco che non si spegne | +2 bauli; da riposati altro +10% di Fama; **tre giuramenti insieme** | **re del Gelo** + acciaio, cristalli, schegge, argento |

Quanto chiede ogni gradino: [balance.md](balance.md) → «Numeri». Dal 2026-12-28 è lui a dare il passo agli atti: per il gradino dopo servono da due a cinque uscite, non più mezza.

**Riposato**: stare accanto al fuoco dà un bonus a tempo per l'uscita dopo; più la casa è comoda (`BuildPieceData.comfort`), più dura. La base serve a qualcosa oltre che a contenere. Dal 2026-12-24 **un fuoco più grande riposa di più** (`HearthLevelData.rest`, scelte di Claude da confermare): prima ogni gradino dava lo stesso riposo, e i due più cari erano quelli che davano meno («la casa di chi ha un nome» del settimo non apriva niente).

## I giuramenti (2026-12-24, scelte di Claude da confermare giocando)

Per le fasi avanzate: le terre già note tornano a contare, più dure e meglio pagate, e la difficoltà la sceglie chi gioca. Prima di partire si giura al fuoco una regola per il prossimo viaggio; tornando **vivi e con un sigillo** la parola è mantenuta e arriva la Fama messa da parte. Si apre un giuramento alla volta col gradino 6 del focolare, tre insieme col 7, un quarto con l'oro dell'impresa «La parola data».

| Giuramento | Regola | Fama |
|---|---|---|
| Silenzio | niente urli | +20% |
| Preda | il branco arriva in metà tempo | +25% |
| Notte fonda | si parte col buio, nemici un terzo di più | +25% |
| Digiuno | cibo, bende e unguenti non curano | +35% |
| Sangue | nemici più forti del 30% (vita e danni) | +35% |
| Petto nudo | difesa, riduzione e bonus di tipo dei vestiti non contano | +40% |

- **Dove**: nelle sei terre e nelle loro cripte. Non nella base e non nei tumuli, che hanno i loro bracieri ([dungeon.md](dungeon.md) → «Ricompense»). Il viaggio può toccare più terre: basta un sigillo, e il segno resta su quella dove lo si è preso (se lì non lo porta nessuno, basta tornare vivi).
- **Cosa rende**: la parte in più conta su tutta la Fama presa nelle terre e si vede crescere nel segnatore («Digiuno, Preda +240»); arriva a casa, una volta sola. Con **tre insieme il sigillo vale due**. Chi cade o torna senza sigillo perde solo il di più: quello che aveva preso resta.
- **Obiettivo lontano**: per ogni terra resta segnato quanti se ne sono mantenuti insieme (tre anelli per terra, nella linguetta e nella finestra del viaggio).
- **Sempre una scelta**: si sciolgono finché si è a casa, valgono un viaggio solo, niente nel gioco li chiede. Un giuramento non dà mai oggetti che non si trovano senza.
- **Taratura**: [balance.md](balance.md) → «Quanto pesa un giuramento». Codice: `Hearth.oaths` (`game/systems/hearth/oaths.gd`), dati in `data/oaths/`; prova `test_oaths.gd` → `OATHS ok`.

## Rune: 24 segni, tre famiglie

Le 24 rune antiche sono divise per tradizione in tre *ættir* da otto. A ogni runa guadagnata se ne sceglie **una fra tre**: la prossima di ogni famiglia. A fine storia se ne hanno 16 su 24: due giocatori non sono uguali. Si rincidono al focolare, gratis. Ogni runa cambia un gesto o una regola, non solo un numero. Si incide **tenendo premuto** (dal 2026-12-25, [ui.md](ui.md) → «Incidere una runa»).

| # | **Freyr — la terra** | **Hagall — la tempra** | **Týr — la guerra** |
|---|---|---|---|
| 1 | Fehu: ogni nemico lascia un pezzo in più | Hagalaz: chi ti colpisce rallenta per 2 s | Tiwaz: ogni terzo colpo di fila fa +60% |
| 2 | Uruz: +25 di vita | Naudiz: sotto il 35% di vita subisci il 30% in meno | Berkano: le cure rendono il 35% in più |
| 3 | Thurisaz: ogni quarto colpo del piccone stacca un pezzo in più | Isa: ogni colpo subito indurisce la pelle, fino a −32% per 6 s | Ehwaz: la schivata e il vigore tornano in due terzi del tempo |
| 4 | Ansuz: bauli, giacimenti e pietre si vedono sulla minimappa | Jera: fibre, bacche e funghi doppi | Mannaz: +20% contro chi cammina su due piedi |
| 5 | Raidho: +10% di passo quando non combatti | Eihwaz: attrezzi e armi durano la metà in più | Laguz: il colpo dopo una schivata fa +60% |
| 6 | Kenaz: le stazioni lavorano un quarto più in fretta | Perthro: una volta a uscita il colpo mortale ti lascia in piedi | Ingwaz: urli, Giro e Balzo tornano un quarto più in fretta |
| 7 | Gebo: ogni consumabile creato ne dà uno in più | Algiz: per 2 s dopo una schivata subisci il 40% in meno | Dagaz: il primo colpo a chi non ti ha visto fa il triplo |
| 8 | Wunjo: l'albero che cade ne trascina un altro vicino | Sowilo: ogni nemico abbattuto ridà 6 di vita | Othala: +15% di danno con ogni arma |

### Vie: chi insiste su una famiglia

Tre passi per famiglia, a 3, 5 e 8 rune (`data/ways/`, `Progress.has_step`). Mescolare resta buono, insistere cambia come si gioca.

| Rune | Via di Freyr, chi coltiva e cerca | Via di Hagall, chi resiste | Via di Týr, chi combatte |
|---|---|---|---|
| 3 | Mano larga: un pezzo in più da bauli e piante | Scorza: dopo 10 s senza danni il primo colpo fa la metà | Furia: ogni abbattuto +4% di danno per 10 s, fino a +20% |
| 5 | Colpo giusto: alberi e giacimenti cedono un colpo prima | Fiato: ogni urlo ridà 8 di vita | Marchio: schivando attraversi e segni, il colpo dopo +40% |
| 8 | La terra parla: un cibo in più da riposati, sigillo e cripta già sulla mappa | Roccia: sotto un quarto di vita la pelle di pietra viene da sola, una volta a uscita | Falce: il terzo colpo di fila prende anche attorno e, se va a segno, Giro e Balzo tornano 1 s prima |

## Le classi: Guerriero, Cacciatore e Veggente (il mago)

(Grill con l'utente del 2026-12-22. Fatte le mosse del Guerriero; la scelta con la prima arma arriva con l'arco. Prima il Guerriero, completo; il Cacciatore dopo il suo ok; il Veggente si decide giocando. Come si combatte: [combat.md](combat.md) → «Il Guerriero: cosa si costruisce».)

- **La classe è l'arma che hai in mano.** Nessuna schermata di scelta: la prima arma che ti fabbrichi dice da dove cominci (lancia = Guerriero, arco = Cacciatore). L'altra si apre abbattendo il primo re. Finché l'arco non c'è, tutti sono Guerrieri, e chi ha già una partita lo diventa senza perdere niente.
- **Si cambia cambiando arma**, anche fuori casa. Le ricariche delle mosse sono in comune: cambiare arma non dà mosse in più.
- **Ogni classe ha due mosse**, attive solo con le sue armi. Guerriero (lancia, spada, ascia): Giro e Balzo. Cacciatore (arco): Ventaglio e Balzo indietro, sugli stessi pulsanti (2026-12-26). Veggente (bastone): Cerchio di braci e Passo di cenere (2026-12-28).
- **Una mossa alla volta**, ognuna con una riga che la spiega: la schivata c'è subito, il Balzo dopo la prima uscita, il Giro dopo la seconda, in tempo per i primi nemici in gruppo (dalla terza visita alla stessa terra). Vale anche se l'uscita finisce male.
- **La terza, il Veggente** (2026-12-28, l'utente: «manca solo il mago per le tre classi principali»; prima era «si decide giocando»): la sua arma è il **bastone**, con le stesse regole e due mosse sugli stessi pulsanti, Passo di cenere e Cerchio di braci. Bastone di brace dal livello 4, del veggente dal 9, del cervo dal 15, del drago dal 24, coi vestiti non comuni accanto a battitore e veterano. Come combatte → [combat.md](combat.md) → «Il Veggente»; vestiti → [character.md](character.md) → «Outfit mago: la veste lunga». Da provare con F5.
- La classe non dà numeri suoi (niente «+10% di danno del Guerriero»). Come cresce si decide dopo aver giocato il Guerriero.

## Imprese

Ventidue liste di cose fatte tante volte (`data/feats/`, `Saga.feats`), con tre gradini: bronzo, argento e oro danno 60, 150 e 400 di Fama. Contano dall'inizio della partita, non scadono, e quelle non cominciate non si vedono: si scoprono facendole. Niente liste giornaliere. Prova: `test_feats.gd`.

**Manca poco** (2026-12-24): quando al gradino dopo manca un decimo, un avviso piccolo lo dice, una volta per gradino («Manca poco all'argento», «Spaccalegna · 271/300»). Aprendo una partita, di quello che era già vicino non si dice niente.

**L'oro lascia sempre qualcosa** (2026-12-24, scelte di Claude da confermare giocando): una runa, un trofeo o una regola che cambia, mai un «+1%». Si legge sulla scheda dell'impresa dal primo gradino («Oro · …») e resta scritto quando è preso. Dati: `FeatData.gives` (solo il testo); chi lo fa valere chiede `Saga.feats.golden(id)`.

| Impresa | Oro a | Lascia |
|---|---|---|
| Di nuovo sottoterra · Corone per terra · Quello che scriveva Ásta | 180 morti · 10 re · 14 pietre | una runa ciascuna |
| Branco dopo branco | 120 lupi | il trofeo del lupo |
| I cinquanta | 50 cacciatori col loro nome (10 · 25 · 50) | la pietra dei cinquanta |
| Spaccalegna · Le vene della terra | 1000 di legno · 220 di minerale (era 400) | colpo pieno uno ogni 4–8 invece di 14–26 ([balance.md](balance.md) → «Attrezzi») |
| Filo dritto · Mano pesante · Punta ferma | 180 nemici con quell'arma | spade (anche il seax), asce da guerra o lance si consumano la metà |
| Il fuoco non si spegne | 10 assalti | in un assalto le armi non si consumano |
| Un soffio | 200 schivate | ogni colpo schivato ridà 4 di vita |
| La voce | 250 urli | ogni quinto urlo torna subito |
| Il paiolo sul fuoco | 80 piatti | i piatti durano il doppio |
| Un'altra alba | 100 giorni | «Riposato» dura 5 minuti in più |
| Quattro mura | 140 pezzi | un baule in più nella base |
| Mani che sanno | 250 oggetti | quello che si fa a mano è pronto in metà tempo |
| Fin dove si arriva | 10 luoghi | sulla mappa del mondo si viaggia in metà tempo |
| Dove finiscono i gradini | 20 cripte | dalla seconda visita ogni terra ha la sua cripta |
| A chi li porta | 25 sigilli | chi porta il sigillo è sempre sulla minimappa |
| Più giù | piano 15 | nel tumulo senza fondo si parte con un aiuto |
| La parola data | 30 giuramenti mantenuti (3 · 12 · 30) | un giuramento in più insieme |

## Urli: la voce che si impara

(Dal 2026-12-22 i canti sono urli. Scelte dell'utente: urli che vengono dal potere della voce, fino a tre parole tenendo premuto, tutti e sei, un pulsante solo che si cambia al fuoco. Le parole, i numeri e i re che le ridanno sono di Claude, 2026-12-22, da confermare. In codice, dati e salvataggi il nome resta `galdr`.)

Ogni urlo è fatto di tre parole antiche e si impara da una **pietra del canto**: una per terra (sempre trovabile entro la seconda visita, custodita) e una in fondo a ogni tumulo. Sul pulsante ne sta uno solo: il primo imparato ci va da sé, poi si cambia al focolare (Eroe → «Urli»).

**Le parole tornano coi re.** La pietra ne insegna una; i primi due re abbattuti ne ridanno una ciascuno, a tutti gli urli insieme (`Progress.words_known`). È il dono che prende il posto della seconda casella. Come si dicono e quanto valgono due e tre parole: [combat.md](combat.md) → «Urli».

| Urlo | Parole | Dove | Cosa fa con una parola | Torna in |
|---|---|---|---|---|
| **Vampa** | Eld, Brenn, Bál (fuoco, brucia, rogo) | Bosco di pini | fiammata attorno: 45 danni entro 3,5 m, spinge | 25 s |
| **Boato** (prima «Urlo») | Rödd, Gnýr, Thruma (voce, fragore, tuono) | Tumulo del Cacciatore | chi è entro 7 m resta fermo 2,5 s | 30 s |
| **Radici** | Rót, Band, Hald (radice, legame, tieni) | Bosco cupo | blocca per 4 s il bersaglio e chi gli sta entro 4 m, 8 danni al secondo | 30 s |
| **Pelle di pietra** | Stein, Húd, Bjarg (pietra, pelle, rupe) | Tumulo del Fabbro | per 6 s subisci il 60% in meno e non vieni spinto | 40 s |
| **Fratello lupo** | Úlf, Bródir, Kom (lupo, fratello, vieni) | Foresta morta | un lupo di nebbia combatte con te per 20 s | 60 s |
| **Folgore** | Hamar, Slá, Elding (martello, colpisci, lampo) | Tumulo del Gelo | 160 danni al bersaglio, 60 a chi gli sta entro 3 m | 35 s |

I danni crescono del 25% per ogni re abbattuto, così non invecchiano.

## Sempre un obiettivo vicino, uno medio, uno lontano

Quattro righe a sinistra, riducibili:
1. **Saga** — il passo adesso, col contatore («Assi 3/6»). Un obiettivo già fatto si chiude da solo. Sotto il titolo dice sempre **cosa fare e dove**; dal primo atto, se è una cosa da creare o un gradino, il materiale che manca e dove si prende («Ti manca: Assi 0/6 · Banco del falegname»), poi «C'è tutto», poi «posalo in casa» (`Saga.hint`). Le terre del passo e dei materiali che mancano sono segnate sulla mappa del mondo (`Saga.places_to_mark`).
2. **Segnato da te** — «Segna» su una ricetta, un pezzo o un gradino: il gioco conta zaino e bauli e dice cosa manca e **dove si trova** («Minerale 4/10 · Pietraia»).
3. **La richiesta dei corvi** (dal 2026-12-24) — una sola delle tre, col conto e la terra dove si fa: l'ultima che ha fatto un passo avanti, poi una che si fa dove si è, poi la più vicina a finire (`Ravens.now`). A saga finita prende la prima riga.
4. **Il re** — «Tumulo del Cacciatore 2/3» e sotto cosa fare: chi ha i sigilli e in quali terre; in una terra dove qualcuno lo porta, chi è («Un sigillo è qui: Capobranco, col chiarore azzurro ai piedi»); coi tre sigilli «toccalo sulla mappa del mondo e apri la porta»; a porta aperta chi aspetta in fondo. Quando il passo della saga è già andare da lui, la riga non c'è.

**Richieste dei corvi** (dal gradino 2): tre alla volta (raccogli, abbatti, crea, scopri) da 5–15 min; se ne cambia una a uscita, non scadono, nessun tetto. Pagano fama e materiali utili al passo dopo. Dal 2026-12-24 si vedono anche mentre si sceglie dove andare: sulla mappa del mondo il corvo col numero sta sul segnalino delle terre dove se ne fanno, e scheda e modale le elencano (`Ravens.by_place`).

**Tornando a casa** la scheda del ritorno chiude con quello a cui manca meno e dove si prende («Lancia: ti manca / Legno ×1 · Pini»); un tocco lo segna ([ui.md](ui.md) → «Scheda del ritorno»).

## La storia

(Riscritta il 2026-12-25 su richiesta dell'utente, «storia meno scontata e con dettagli raccontati meglio». Trama e testi di Claude, **da confermare**: stanno in un commit solo, `git revert` rimette quelli di prima.)

Voce unica: **Ásta**, che incide le pietre. Secca, precisa, un po' colpevole. Due righe a pietra.
- **Quello che si canta**: quattro re si chiusero vivi nei tumuli coi nomi degli altri. Chi resta senza nome non muore: cammina.
- **Quello che è successo**: erano eroi. **Vemund** salvò la valle dai lupi con cinquanta cacciatori, **Ketill** fece un aratro per ogni casa con cento fabbri, **Skarde** portò giù i bambini nella notte bianca. Ásta li cantò, e in un verso ci stava un nome solo. La canzone venne bella, loro ci presero gusto; chi ne era rimasto fuori nessuno lo nominò più, e si alzò. **I nomi li ha persi lei, non i re.**
- **Il quarto** ascoltò la sua fino in fondo e chiese: «E gli altri?». Non ci stavano. «Allora togli il mio». Lo grattò via lei, dalla pietra davanti a casa. **Eri tu**, e la pietra delle orme lo dice prima della fine, di passaggio: «L'avevi già capito, vero? Non è questa la parte che non ti ho detto».
- **Il Senza Nome** non è un uomo: è la canzone che lei aveva già scritto per te, venuta così bene che camminava da sola.
- **La parte che non ha detto**: da quando ti sei svegliato ha ricominciato a cantarti. Le strofe degli atti sono quelle, e una era già di Vemund (`stone_dark_1`: «Due lupi lo videro. Due lupi tacquero.»). Stavolta le chiedi di fermarsi: il nome lo legge solo chi viene a cena.
- **Alla fine** la saga si canta intera e finisce con chi sta attorno al fuoco: «E di Bersi, di Yrsa, di Hallbera… Ci stavano tutti. Bastava andare a capo.»
- **Tema**: un nome non è quello che cantano di te, è quello con cui ti chiamano a cena. È il focolare contro il freddo ([ARCHITECTURE.md](ARCHITECTURE.md)), detto con le parole.

Dove si racconta, un pezzo alla volta e quasi mai fermando il gioco:

| Dove | Cosa dice |
|---|---|
| 14 pietre (`data/stones/`) | i fatti, nell'ordine; le ultime dopo i re |
| Sussurri (`Whispers`) | una riga nei momenti che contano; dal 2026-12-25 anche davanti ai sei luoghi unici: chi li ha fatti e perché |
| La gente al fuoco (`PersonData.tales`) | la stessa storia da chi in quel verso non ci stava: [folk.md](folk.md) → «I racconti» |
| I draugr | «I cinquanta», qui sotto |
| Prologo, caduta, saga cantata (`StoryStage`) | l'inizio che tutti cantano, la fine vera |

**Prima e dopo**: prima i re rubavano i nomi, il quarto li restituiva posando il suo, e la sorpresa era solo «eri tu», detta sull'ultimo cartello. Adesso quello si capisce a tre quarti, e la sorpresa riguarda chi racconta.

### I cinquanta

(2026-12-25, `game/systems/saga/fifty.gd`, `Saga.fifty`; nomi, righe e numeri di Claude, da provare con F5. Prova: `test_fifty.gd`.)

Caduto Vemund, i suoi cacciatori si ricordano come si chiamano. Due sono vivi e sono già in casa: Bersi e Hallbera. Gli altri quarantotto sono draugr.
- A ogni uscita **tre draugr portano un nome**, scritto in azzurro sopra la testa al posto di «Draugr». Vale dove i draugr camminano: Bosco di pini, Pietraia, terre rosse, e chi fa la guardia a un baule.
- Quando ne cade uno, Ásta dice chi era: «Geir. Aveva paura dei cavalli.» +15 Fama. Chi si lascia in piedi si ritrova la volta dopo. L'ultima, Eldrid, arriva quando gli altri ci sono tutti.
- Li conta l'impresa **I cinquanta** (10 · 25 · 50). L'oro è la **Pietra dei cinquanta**, un arredo (comodità +3). I nomi si rileggono sulla lastra, nella linguetta Pietre.
- Un fabbro solo, **Grim**, dopo Ketill nella Foresta morta: ne parla Odd, che poi ringrazia.
- È un obiettivo lontano e facoltativo: 16 uscite almeno, in terre dove si va comunque; niente lo chiede per andare avanti.
- Pattern: un nodo figlio di Saga che ascolta i segnali e i conti che ci sono già (`Saga.tally(&"named", …)`), come tacche e corvi. Scartati un nemico nuovo «draugr col nome» (stessa cosa con altri dati) e quarantotto `.tres` di una riga.

### Come si presenta

(2026-12-25) Cartelli che si scrivono da soli, pietre scolpite, un segno per atto (`ChapterData.mark`): [ui.md](ui.md) → «Le parole della storia». Il prologo intero sta sotto i 12 secondi (`test_saga.gd`).

## Le stagioni, contorno

Ogni tanto nevica per tre uscite (`Seasons`): cambia l'aspetto delle terre, due lupi in più, meno fibre e bacche. Niente si blocca, niente scade, nessuna scorta da fare. Il gelo che morde c'è solo in alto, sui Picchi di ferro (`PlaceData.cold`), e i vestiti caldi lo tengono fuori.

## Decisioni (di Claude, 2026-12-22, da confermare)

| Decisione | Scelta | Perché | Scartato |
|---|---|---|---|
| Aggancio | il nome da farsi e i re da abbattere | è la crescita stessa a tirare, si racconta in una frase, si vede | l'inverno che avanza come spina (scelta del 2026-12-18): l'utente il 2026-12-22 lo vuole contorno |
| Cosa apre le terre | i re dei tumuli | un traguardo grande, con un posto e una faccia, per ogni anello | livello, monete, tempo |
| Livello | apre ricette, mai luoghi | ogni livello promette qualcosa, come nei giochi del genere, senza muri | livello minimo per zona |
| Stazioni | le apre il gradino del focolare | era il piano dell'utente (`unlock_tier`) | livello del personaggio |
| Rami di crescita | 24 rune, una fra tre | si legge sul telefono, cambia un gesto | albero con gradi «+1%». Le classi, scartate qui, le ha volute l'utente lo stesso giorno → «Le due classi» |
| Prime due uscite | nemici al 45% e 70% del pieno nel Bosco di pini | chi inizia muore il doppio nelle prime ore; dalla terza vale la scelta dell'utente del 2026-12-21 | abbassare il pieno |
| Partita nuova | mani vuote | il corredo di prova saltava l'ora più bella; ora sta nel menu cheat | corredo iniziale |
| Storia (2026-12-25) | la verità nuova riguarda chi racconta: i nomi li ha persi la cantastorie, il re che cammina è la sua canzone | «il re eri tu» si indovina presto, quindi si dice prima e di passaggio; quello che resta non si aspetta e spiega draugr, re e strofe insieme | un tradimento di uno della gente (romperebbe la casa), un dio dietro a tutto (il più scontato), lasciarla com'era |
| Ritmo (2026-12-28, scelta dell'utente) | economia severa in quattro tratti, ognuno un po' più lento del precedente | «basta sempre un'uscita per fare tutto»; crescita uniforme, il tempo di imparare, un po' di grind ma senza stancare | la proposta più morbida (il 40% in meno), e la prima versione severa col focolare 6 più caro: lasciava otto uscite senza niente di nuovo |
| Tempi morti a metà gioco (2026-12-25) | tacche e presagi: le stesse terre chiedono e danno cose diverse | riempie i 7–10 minuti senza novità con quello che c'è già; obiettivi vicini (una tacca) e lontani (la terra tua) | costi più alti, liste giornaliere, terre nuove (mesi di lavoro) |
| Fasi avanzate (2026-12-24) | giuramenti: la stessa terra con una regola in più, scelta da chi gioca | riusa terre, nemici, caccia e sigilli che ci sono già; più difficile e meglio pagato, non più lungo | materiali più cari e livelli in più (grind), offerte di materiali per Fama, un quinto gradino di equipaggiamento (toglierebbe valore al quarto) |
| Parole degli urli | una dalla pietra, una in più per ognuno dei primi due re | la voce cresce con la storia, e dopo un re si combatte subito in un modo nuovo | la seconda casella col primo re: l'utente vuole un pulsante solo |

## Da decidere con l'utente

- La storia riscritta il 2026-12-25 (→ «La storia»): trama, testi e finale.
- I menu aperti in zona non fermano il gioco (scelta attuale): nelle recensioni del genere è una lamentela tipica.
- Vestiti di gradino 1: fatto il 2026-12-26, `hunter` rifatto da capo (cacciatore povero).

## Da dove vengono le scelte

Due confronti del 2026-12-22: struttura della progressione (copia locale del wiki, `docs/research/frostborn-wiki.md`) e 13.557 recensioni di 23 giochi del genere. Cosa ne è rimasto:
- gradini fitti all'inizio e nessun riempitivo; tempo per abbattere un nemico costante, niente «spugne»; danno ×1,5 a gradino;
- ciò che fa tornare: progresso visibile, una storia che fa domande, una base che cambia, sblocchi che danno verbi e luoghi;
- ciò che fa smettere: salvataggi persi, morte che toglie tutto, attese, durabilità corta (la nostra dal 2026-12-28 dura la metà di prima, ma si ripara al banco apposta e pesa il 5–13% di una visita, `balance.md` → «Riparare»), «non so cosa fare».
