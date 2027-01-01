# Scontro: schivata, urli, rune, peso dei colpi

Come si combatte, oltre alle basi di `gameplay.md` («Combattimento: basi», «Bersaglio agganciato»: valgono ancora, si attacca sempre il bersaglio agganciato). Numeri della crescita: [progression.md](progression.md) → «Urli» e «Rune».
**Stato: costruito da Claude in autonomia il 2026-12-22; prove headless passate (`test_dodge`, `test_galdr`, `test_battle_runes`), da provare con F5 e sul telefono.**

## Il Guerriero: cosa si costruisce

(Grill con l'utente del 2026-12-22. Le sue parole: il combattimento è «il lato un po' più debole», «mi fa veramente molto brutto il colpo base, per esempio della lancia»; lo vuole semplice ma soddisfacente, col colpo base bello da vedere più due abilità. Si fa solo il Guerriero, lo si prova con F5 e sul telefono, il Cacciatore viene dopo il suo ok. Classi e quando arrivano le mosse: [progression.md](progression.md) → «Le due classi».)

| Cosa | Scelta dell'utente | Stato |
|---|---|---|
| Colpo base | tre colpi diversi in fila, da soli tenendo premuto → «Catena di tre colpi» | fatto, da provare |
| Lancia | a due mani **solo mentre colpisce**: affondo, colpo dall'alto, spazzata larga. Camminando si tiene come prima | fatta, da provare |
| Armi a due mani | si portano **davanti al petto con due mani**, non più in spalla (2026-12-25): da lì partono e lì tornano tutti i gesti → [character.md](character.md) → «Armi a due mani davanti al corpo» | fatto, da provare |
| **Giro** | gira su sé stesso e prende tutti quelli attorno → «Giro e Balzo» | fatto, da provare |
| **Balzo** | salta addosso al bersaglio: lo stordisce e gli interrompe il colpo (i re no) | fatto, da provare |
| Pulsanti | disposizione classica del genere, con Giro e Balzo in più → [ui.md](ui.md) → «Pulsanti dello scontro» | fatti, da provare |
| Effetti | i primi due colpi realistici; il terzo, il Giro e il Balzo **d'oro**. La runa a terra solo per Giro e Balzo (dal 2026-12-24). L'azzurro e il rosso a terra restano gli avvisi dei nemici | fatti, da provare |
| Nemici | stesso numero, ma **in gruppetti** → [gameplay.md](gameplay.md) → «Nemici in gruppetti» | fatto, da provare |

Scelte di Claude, da dire se non piacciono:

- Il danno al secondo di una catena resta quello di prima (spada da 60: 50, 50, 74). Giro e Balzo insieme circa un quarto del danno di uno scontro, mai oltre il 30%: danno in percentuale dell'arma, niente mana, solo ricariche.
- La mira resta sul bersaglio agganciato. Dopo una mossa o una schivata l'attacco riparte da solo se Attacco è premuto.
- Il terzo colpo spinge al massimo di 0,7 m; solo l'ascia interrompe i nemici comuni, come adesso.
- Coi re il Giro e il Balzo contano: il Balzo li ferma per metà tempo, senza interromperli.
- Rune e vie si sommano senza regole nuove: Tiwaz sul terzo colpo; la Falce accorcia anche di 1 s le ricariche; Ingwaz vale pure per le mosse.

## Colpire senza sprechi

(2026-12-22, richiesta dell'utente: il combattimento era «legnoso e macchinoso». Da provare con F5 e sul telefono.)

Il difetto più grosso: toccando Attacco col joystick mosso e il bersaglio fuori portata si colpiva l'aria. Con due pollici, contro un draugr che gira attorno, andavano a segno 43 colpi su 100 con la lancia, 19 con la spada, 9 con l'ascia.

- **Si va dal bersaglio, non si colpisce l'aria.** Finché un nemico vivo è entro 7 m il colpo parte solo se ci arriva. Un tocco lo raggiunge e colpisce nel tick in cui arriva, comunque fosse il joystick in quel momento: fermo, verso di lui o di lato (segnalato dall'utente dal telefono: «se sono lontano e attacco, il primo colpo va a vuoto»). Lo annulla solo un movimento fatto **dopo** che non va verso il nemico: girarlo via, o lasciarlo e spingerlo altrove. Un tocco solo insegue al massimo 4 s.
- **Più lontano di 7 m** il tocco cerca fino a 10 m, solo chi si vede: dentro lo schermo, non dietro un muro, non chi dorme. Senza nessuno, un colpo solo per tocco, dove guarda.
- Primo colpo a segno correndo verso un lupo, da 3 a 8,5 m, fermo, che passa o che dà la caccia: **da 3 su 36 a 36 su 36** (`test_first_blow.gd`).
- **Lo segue fino all'impatto**: mentre il colpo parte si gira (16 rad/s) e gli va incontro fino a 0,7 m (`AttackData.lunge`), fermandosi a `stop_distance` dal suo corpo. È velocità, non uno spostamento: corpi e muri lo fermano.
- **Conta il bordo del corpo, non il centro** (`Melee.gap`), per portata, passo e ventaglio: un orso o un lupo sono lunghi. All'impatto il bersaglio agganciato ha 0,35 m di tolleranza (`Melee.SLACK`) se era a portata alla partenza; chi si è tolto davvero non viene preso. Passo e tolleranza non scavalcano un muro; entro la portata normale si colpisce anche attraverso, come fanno i nemici con lui (se un giorno i muri fermeranno i loro morsi, fermino anche la sua lama: `Melee.walled` c'è già).
- **Quale nemico**: resta quello agganciato, sempre quello scelto col tocco. Altrimenti il joystick indica fra chi è a tiro; a joystick fermo si cambia solo se quello agganciato è lontano e un altro è già addosso. L'anello segue la scelta.
- **Niente tempi morti**: il primo colpo salta la carica (`chain_from`), nel gesto si entra camminando e se ne esce già lanciati, se il bersaglio scappa dopo l'impatto lo si insegue subito. Un tocco a metà colpo aggancia il prossimo.
- **Chi ti passa accanto di slancio si aspetta** (2026-12-31): contro una carica o un tuffo che lo sta superando il colpo non parte (`Enemy.runs_past`), all'impatto il nemico sarebbe tre metri più in là. Il PG aspetta che si fermi, gli va dietro e colpisce: così il colpo d'oro dopo una schivata non finisce nell'aria. Visto coi tuffi nuovi di draugr e lupo, che lasciavano a vuoto qualche colpo. Lo **scarto di lato** di predoni e Senza Nome invece resta fuori: lo fanno apposta per farti andare a vuoto (annullato anche quello, il Senza Nome si vinceva 24 volte su 24 invece di 19).
- **Joystick prima dell'impatto** (da confermare): se era fermo e si muove nei primi 0,15 s il colpo si annulla; dopo, arriva. Dopo l'impatto si obbedisce subito, ma il colpo seguente aspetta il ritmo dell'arma: muoversi fra un colpo e l'altro è gratis, non fa picchiare di più.

| Arma | Tocco → impatto | Un colpo ogni | A segno coi pollici, draugr che gira | Joystick → passo |
|---|---|---|---|---|
| Lancia | 0,40 → **0,30 s** | 0,55 → **0,56 s** | 43 → **100%** | 0,10 → **0,07 s** |
| Spada | 0,45 → **0,30 s** | 1,04 → **0,63 s** | 19 → **100%** | 0,10 → **0,07 s** |
| Ascia da guerra | 0,78 → **0,47 s** | 1,35 → **0,85 s** | 9 → **100%** | 0,10 → **0,07 s** |

Tempi misurati a 60 fotogrammi; «un colpo ogni» è la media della catena, senza il fermo immagine. Il danno per colpo scende insieme al ritmo e gli usi salgono: danno al secondo uguale, stessa durata in scontri ([balance.md](balance.md) → «Armi»). Prova e misure: `tools/godot/test_combat_flow.gd` (`-- --measure` = solo i numeri).

- **Velocità della clip**: `ActionData.speed` (spada 1,1, ascia 1,2, lancia 1,15). I tempi del `.tres` restano secondi della clip com'è cotta; in codice si usano `seconds(da, a)` e `cycle()`.

## Catena di tre colpi

(2026-12-23. Catene scelte dall'utente fra due per arma, riprese dalla camera di gioco; da provare con F5 e sul telefono.)

| Arma (gesto) | 1 | 2 | 3, d'oro |
|---|---|---|---|
| Spada (`action_sword_slash`) | fendente, `Attack1H04` | dal basso, `Attack1H05` | affondo largo, `Attack1H03`, 140° |
| Seax (`action_seax_slash`) | gli stessi della spada, a velocità 1,3 invece di 1,1 | | |
| Ascia e martello (`action_axe_war`) | larga, `Attack2H01`, 150° | diagonale, `AttackPolearm02` | schianto, `Attack2H02` |
| Lancia (`action_spear_thrust`) | affondo, `AttackPolearm01` | dall'alto, `AttackPolearm03` | spazzata, `AttackPolearm02`, 160° |

- **Tre gesti per arma, come dati.** `ItemData.action` è il primo colpo, `ActionData.then` quelli dopo. Ognuno ha clip, tempi, peso, fruscio e i numeri suoi: `power` (quanto fa rispetto al danno dell'arma), `arc_deg` e `more_reach` (ventaglio e portata, 0 = quelli dell'arma). `then` vuoto = si ripete il primo: attrezzi e armi senza catena vanno come prima. Dei nemici lo usa solo il Senza Nome, che copia l'arma del PG (il primo colpo); i capi con l'ascia hanno la clip nelle loro mosse, Bersi `action_axe_smash`.
- **Va da sola**, tenendo premuto o toccando. A che colpo si è lo dice `BattleRunes.streak`, lo stesso contatore di Tiwaz e della Falce: il terzo colpo delle rune è sempre il terzo gesto. Va avanti anche a vuoto, camminando, schivando, cambiando nemico; dopo 3 s senza colpire si ricomincia. Un colpo annullato prima dell'impatto non conta.
- **Un tocco in ritardo continua la catena.** Arrivato quando il gesto sta già finendo, passa al colpo dopo da dov'è il braccio (`Player._strike_loop`). Prima tornava di scatto alla posa di partenza (15–85 cm in un fotogramma) e rientrava nel gesto.
- **Passare da un colpo all'altro**: si lascia il gesto a `chain_at`, si entra nel prossimo da `chain_from`, dissolvenza di 0,2 s. La regola, misurata: **uscire presto (0,17–0,2 s dopo l'impatto) ed entrare presto**, con la carica del colpo dopo che si vede. A parità di ritmo, nel passaggio la punta fa 28–52 cm a fotogramma invece di 96–203. Aspettare la fine del gesto e saltare la carica fa scattare il braccio.
- **`impact_time`** è il fotogramma in cui la punta passa davanti al PG, non quello in cui parte: 0,02 s prima la lama è ancora di lato di 25–30° e il danno arriva prima del colpo.
- **Distanza dal bersaglio** (`AttackData.stop_distance`): col passo finiva a 0,55–0,8 m dal suo corpo, cioè addosso, e il gesto non si vedeva. Ora spada 0,95, ascia 1,35, lancia 1,2.
- **Il terzo colpo è d'oro** (`golden`): fa una volta e mezzo gli altri, scia d'oro, fruscio e colpo più gravi, fermo immagine più lungo (×1,4) e, quando va a segno, il numero grande d'oro e scintille. Fino al 2026-12-24 accendeva anche una runa a terra, quella di Týr (ᛏ): l'utente vedeva «un cerchio con una freccia» comparire ogni tanto senza capire perché, dato che era l'unica runa accesa senza aver premuto niente. A terra ora ci sono solo quelle di Giro e Balzo, le stesse dei loro pulsanti.
- **Danno al secondo**: `ActionData.blows_per_second()`, la media dei tre colpi; lo usa `balance_report.gd`.
- **Vedere una catena**: `tools/godot/godot_bg.sh --path . --resolution 1920x1080 --script tools/godot/chain_preview.gd -- --out=<cartella> --weapon=<id> --action=<gesto.tres>` salva un'immagine a fotogramma dalla camera di gioco; `chain_try.gd` apre una partita di prova con tre manichini (F5 spada, F6 ascia, F7 lancia; F8 un draugr, F9 tre; R Giro, F Balzo, Q urlo).
- Prova: `test_chain.gd` → `CHAIN ok`.

## Giro e Balzo

(Costruiti il 2026-12-23, da provare con F5 e sul telefono. I numeri sono di Claude.)

| | Balzo | Giro |
|---|---|---|
| Si impara | dopo la prima uscita | dopo la seconda uscita |
| Tasto su PC | F | R |
| Cosa fa | salta fino a 6 m addosso al bersaglio, anche sopra chi sta in mezzo | la lama fa un giro intero e prende ognuno quando gli arriva addosso |
| Danno dell'arma | ×1,5 al bersaglio, quasi metà ai vicini | ×1,4 al bersaglio, metà agli altri |
| In più | stordisce 1,4 s e interrompe | 0,7 m di portata oltre quella dell'arma |
| Torna in | 14 s | 10 s |

- **Una mossa è un colpo dell'arma con i suoi dati** (`WeaponMoveData` in `data/moves/`: nome, icona, runa, ricarica, dopo quante uscite; il gesto è un `ActionData` come quelli della catena). Passa dalla stessa strada di un attacco: portata, passo, scia, rune, usura, e nella catena entra ed esce senza scatti. Scartato: un sistema di abilità a parte, con stati suoi; avrebbe voluto dire rifare quello che un colpo fa già e avere due modi di interrompersi.
- **Quali armi**: `ActionData.moves` sul gesto dell'arma. Con l'arco gli stessi pulsanti danno Ventaglio e Balzo indietro («L'arco»). Senza un'arma il pulsante è spento e, toccato, lo dice.
- **Quando parte**: chiesta a metà di un colpo, subito se il colpo è lontano dall'impatto, se no appena ha colpito. Senza nemici a tiro non parte e non si spende. A vuoto non si ricarica. Il terzo colpo della catena resta il terzo: le mosse non contano.
- **Il Balzo**: se il bersaglio è più lontano gli va prima incontro. In volo non si schiva; una schivata chiesta in volo parte appena a terra. Il salto finisce sul nemico verso cui è partito, anche toccandone un altro; se quello cade prima si scende lì dove si è, e la mossa non si consuma. **I re** restano fermi metà tempo e mai mentre annunciano un colpo: non si interrompe il loro cerchio a terra. Preso appena ha colpito, un re resta scoperto 0,7 s in più. Gli altri, fermati in quel momento (Balzo, ascia pesante, Boato), tengono la pausa che avevano: fermarli non li fa riattaccare prima.
- **Il Giro** prende quasi tutto un branco che attacca: 2,9 su 3 draugr, 3,7 su 4 predoni, uguale con le tre armi (`_whirl`: un fermo immagine breve a testa).
- **Ricariche per mossa, non per arma**: cambiare arma non dà mosse in più. La Falce le accorcia di 1 s se il terzo colpo va a segno, Ingwaz di un quarto. Rinascendo sono pronte.
- **Effetti**: scia d'oro, runa a terra (`RuneFlash`: Thurisaz per il Balzo, Raidho per il Giro), polvere all'atterraggio e terra spaccata d'oro (`GroundCrack`, 2026-12-24; 1,6 m anche sotto il terzo colpo dell'ascia), anello d'oro ai piedi di chi è stordito, vibrazione più forte. Tutto riscaldato in `LoadingScreen._warm_fight`, nessuna luce vera.
- **Quanto pesano**: 19–26% del danno ai quattro re col giocatore automatico (12 scontri con, 12 senza); lo scontro dura dal 5 al 35% in meno. Con i primi numeri (×2 e ×1,5, 12 e 8 s) erano il 36–39%.
- Prova: `test_weapon_moves.gd` → `MOVES ok`. Per guardarle: `chain_try.gd` (R e F).

## Schivata

- Pulsante tondo a sinistra di Attacco, **Alt** su PC (fino al 2026-12-24 Maiusc, che ora fa correre). Rotola di 3,3 m in mezzo secondo verso il joystick; a joystick fermo esce dal colpo che sta arrivando (via da chi lo dà, **di lato** se è una carica, una freccia o una striscia a terra), se no si allontana dal bersaglio agganciato, senza bersaglio va dove guarda.
- **0,35 s senza danni** dall'inizio, torna in 1,2 s (Ehwaz: 0,8) e **costa una tacca di vigore** → «Il vigore». Muri e massi la fermano.
- Interrompe un colpo d'arma o d'attrezzo prima dell'impatto, un urlo, un boccone. La raccolta da terra solo dopo la presa.
- **Comandi che tornano subito** (2026-12-22, da provare): finito lo spostamento (0,5 s), se il joystick è mosso o Attacco è premuto la coda della capriola si lascia; altrimenti la clip finisce (~0,65 s).
- **Tocco in anticipo**: chiesta quando non si può (ricarica, raccolta in corso) resta valida 0,25 s (`DODGE_MEMORY`) e parte appena può. Si dimentica con la morte, i comandi fermi, un pannello aperto o i comandi lasciati.
- Numeri: costanti `DODGE_*` in `player.gd`. Clip: `tools/godot/bake_roll.gd`.

### Il vigore

(2026-12-27, idea dell'utente: «aggiungere la stamina in modo che uno non possa lanciare la schivata tutte le volte che vuole ma rimanga senza se esagera». Numeri di Claude, da provare con F5.)

- **Tre tacche** (`Player.VIGOR`), una a capriola. Ne torna una ogni **3 s** (`VIGOR_BACK`; con Ehwaz 2), non mentre si rotola.
- **Un colpo schivato davvero rende la tacca**: chi schiva guardando il nemico non resta mai senza, chi rotola a caso dopo tre capriole aspetta. È la differenza che si voleva.
- **Solo la schivata**: correre, colpire, raccogliere e le mosse non ne chiedono. Niente cibo o vestito che la dà, per ora.
- **Si vede sul pulsante**, non in una barra in più: l'anello è a tre tacche; senza, il pulsante è spento e toccarlo lo fa rosso con una vibrazione. La prima volta che finisce una riga dice come torna. Aspetto in [ui.md](ui.md) → «Pulsanti dello scontro».
- **Misurato** (`fight_cost.gd --hands=normale,raffica`, con e senza `--tireless`; vita persa per gruppetto, quattro prove a riga: qualche punto è caso). «Rotola sempre» = una capriola appena può, senza guardare i colpi:

  | Gruppetto | Mano normale, senza vigore → con | Rotola sempre, senza vigore → con |
  |---|---|---|
  | Orso | 26 → 27% | **6 → 41%** |
  | 2 lupi neri | 10 → 13% | **0 → 32%** |
  | 3 lupi neri | 16 → 10% | **0 → 51%** |
  | 3 lupi del gelo | 29 → 33% | **0 → 48%** |
  | 3 draugr di brina | 19 → 22% | **4 → 29%** |
  | Capo dei predoni e predone | — → 24% | — → 111% |
  | Capitano e 2 guardiani | — → 58% | — → 151% |

  Prima rotolare di continuo era il modo più sicuro di combattere; adesso costa sempre più che guardare i colpi, fino a cinque volte tanto, e chi gioca bene non se ne accorge. **Consiglio di Claude: tenerlo.** Per provare senza: `VIGOR_BACK = 0.01`.
- Prova: `test_dodge.gd` → `DODGE ok`.

### Quando schivare, e cosa si guadagna

(2026-12-24, l'utente: «si deve capire quando farla e deve servire davvero». Scelte e numeri di Claude, da confermare con F5 e sul telefono.)

**Cosa non andava**, misurato con duelli di 30 s e riflessi da persona (0,42 s da quando il colpo si vede): lupi, draugr e predoni colpivano 0,38–0,43 s dopo l'inizio del gesto, quindi prima che uno potesse reagire; a dirlo c'era solo il ringhio; chi rotolava dava fra il 28 e il 75% dei danni di chi picchiava e basta, ne prendeva ancora fino al 78%, e non riceveva niente in cambio. Uscire di portata rotolando non valeva nemmeno come schivata.

- **Ogni colpo si legge**: in mischia passano almeno 0,6 s dall'inizio all'impatto (`EnemyMoveData.READ`). Chi ha il gesto più svelto carica piano e dà gli ultimi 0,2 s alla sua velocità (`Enemy.SNAP`), così il colpo resta secco. Il tempo fra un attacco e l'altro non cambia; il ringhio parte più tardi, lo schiocco resta sull'impatto.
- **Un segno solo per tutti** (`game/world/enemies/blow_sign.gd`): negli ultimi 0,6 s una stella rossa davanti a chi colpisce, con un anello che le si stringe addosso; chiuso l'anello, arriva il colpo. Vale per il morso di un lupo come per l'ascia di un re, anche dove c'è già l'avviso a terra; per cariche e frecce si chiude quando arrivano, non quando partono. Non c'è per evocazioni, sproni, scarti e cerchi disegnati sotto i piedi. Se il colpo è annullato sparisce.
- **Il pulsante si accende insieme**, con lo stesso anello, ma solo se il colpo prenderebbe davvero il personaggio e la schivata è pronta (`Enemy.next_striker`).
- **Vale anche togliersi**: un colpo che arriva dove si era fino a 0,65 s prima è schivato, come se avesse attraversato la capriola (`Player.rolled_from`). Chi è svelto non ci perde. Una freccia schivata passa oltre, anche se chi rotola è ancora sulla sua strada.
- **Quello che resta a terra non conta** (braci del Fabbro e delle cripte): rotolandoci sopra non scotta, ma non è un colpo schivato.
- **Schivare conviene**: «Schivato!» in oro, un attimo di rallentatore, e
  - **contrattacco**: il primo colpo entro 3 s fa la metà in più, coi segni dei colpi speciali (`BattleRunes.COUNTER`; si somma a Laguz e al Marchio);
  - **chi ha colpito resta scoperto 2,4 s** (`Enemy.WINDOW`), con l'anello d'oro ai piedi che si consuma: non comincia altri colpi, quelli che mancavano allo stesso gesto non arrivano, lo scudo gli resta giù. **I re no**: contro di loro resta il contrattacco.
  - **e barcolla** (2026-12-31, da provare con F5): il colpo a vuoto se lo porta avanti di mezzo metro. Chi sta in piedi fa due passi per non cadere (`Enemy.stumble`, una clip per corpo), una bestia derapa col posteriore, chi caricava sbanda dove finisce la corsa. Prima si fermava di colpo e restava una statua per tutti i 2,4 s; ora dopo 1,25 s (`ROOTED`) si rimette in guardia e ti gira attorno, ma ancora non colpisce. Chi pianta l'arma a terra o tira da lontano resta dov'è; re e figure delle cripte no.
- **Primi passi**: la riga «Schiva quando vedi il lampo rosso» esce dopo il primo colpo preso e resta finché non ne riesce una (prima spariva con la prima capriola). Esce una volta anche a chi aveva già una partita.
- Un nemico nuovo non chiede niente: il lampo guarda `blow_left`.

Duelli di 30 s con la spada d'acciaio, riflessi da persona; dati e presi in % di chi tiene premuto Attacco e basta:

| Nemico | Schivando, prima: dati · presi | Schivando, adesso: dati · presi |
|---|---|---|
| Lupo | 58% · 56% | 79% · 0% |
| Capobranco | 63% · 58% | 69% · 0% |
| Lupo del gelo | 42% · 73% | 61% · 0% |
| Draugr | 41% · 24% | 67% · 0% |
| Draugr di brina | 42% · 8% | 69% · 0% |
| Predone | 75% · 43% | 78% · 0% |
| Guardiano caduto | 28% · 78% | 70% · 0% |
| Orso | 61% · 0% | 63% · 0% |
| Capo dei predoni | 60% · 0% | 67% · 0% |

Lettura: è chi schiva **sempre e bene**, a quel lampo; chi gioca ne sbaglia qualcuna. Picchiare e basta resta il modo più svelto, e si paga in vita.

- Prova: `test_dodge.gd` → `DODGE ok`.

## Urli

(Dal 2026-12-22 al posto dei canti. Dell'utente: fino a tre parole tenendo premuto, un pulsante solo, si cambia al fuoco. Numeri e aspetto di Claude, 2026-12-22, da confermare con F5 e sul telefono.)

- **Un pulsante** a sinistra di Attacco (**Q**), nascosto finché non si conosce un urlo; anello che si riempie e secondi che mancano. Spento se l'urlo vuole un bersaglio e a tiro non c'è nessuno.
- **Toccare = una parola**: esce dopo 0,38 s, come prima. **Tenere premuto** ne dice un'altra ogni ~0,38 s, finché se ne sanno (`Progress.words_known`: una, più una per ognuno dei primi due re). All'ultima parte da solo; lasciando prima parte subito, con le parole dette fino in fondo.
- Si grida **camminando piano**. Una schivata prima che esca lo annulla senza consumare la ricarica, anche a due parole già dette; lo stesso uscendo nella nebbia col pulsante premuto. Premuto troppo presto (si rotola, si mangia, si raccoglie, manca poco alla ricarica, il nemico non è ancora a tiro) parte appena può, finché il dito resta giù: un urlo solo per pressione.
- Il bersaglio è quello agganciato se è a tiro, altrimenti il più vicino; se cade mentre si grida si va sul più vicino. +25% di danno per ogni re abbattuto.
- **Cosa fanno le parole**: più portata; chi dura (Boato, Radici, Pelle di pietra, Fratello lupo) dura di più e non fa più male, Vampa e Folgore fanno più danno; la ricarica si allunga. Così una parola sola resta utile: esce prima e torna prima. Non cambiano mai la distanza a cui si aggancia e il 60% di Pelle di pietra.

| | 1 parola | 2 parole | 3 parole |
|---|---|---|---|
| Portata · durata · danno · ricarica | ×1 | ×1,2 · ×1,35 · ×1,4 · ×1,35 | ×1,4 · ×1,75 · ×1,9 · ×1,7 |
| Vampa | 45 danni, 3,5 m · 25 s | 63, 4,2 m · 34 s | 86, 4,9 m · 43 s |
| Boato | ferma 2,5 s, 7 m · 30 s | 3,4 s, 8,4 m · 41 s | 4,4 s, 9,8 m · 51 s |
| Radici (8 danni al secondo) | 4 s, 4 m · 30 s | 5,4 s, 4,8 m · 41 s | 7 s, 5,6 m · 51 s |
| Pelle di pietra | 6 s · 40 s | 8,1 s · 54 s | 10,5 s · 68 s |
| Fratello lupo | 20 s · 60 s | 27 s · 81 s | 35 s · 102 s |
| Folgore | 160 danni, 3 m · 35 s | 224, 3,6 m · 47 s | 304, 4,2 m · 60 s |

L'ultimo numero di ogni casella è la ricarica. I moltiplicatori stanno in cima a `galdr_effect.gd`; l'effetto lavora su una copia del `.tres`.

- **Come si vede e si sente**: le parole compaiono una dopo l'altra sopra la testa e volano via quando l'urlo esce; con un bersaglio la riga va dalla parte opposta, per non coprirgli il nome e la vita. A ogni parola dalla bocca esce uno sbuffo di fiato più lungo (`GaldrCaster._breathe`, sbuffi di `Flurry`), la voce è più bassa e più forte, vibrazione e camera spingono un po' di più. **Il gesto dice quanto è forte l'urlo** (2026-12-24, prima era uno solo, col braccio avanti, fermo anche a tre parole): stesso ruggito, tre misure, raccolta e poi apertura a ogni parola. Una: si apre la sinistra e il petto esce appena. Due: si aprono tutte e due le braccia. Tre: braccia larghe, schiena inarcata, testa al cielo; da fermi la posa resta un attimo dopo l'uscita (`ActionData.linger`), ma si è già liberi. Solo busto e braccia: le gambe camminano. Con due e tre parole crescono anche il suono e la scossa dell'urlo, le schegge di Pelle di pietra e il lupo. Attorno all'anello un segno per ogni parola che si sa, che si riempie mentre la si dice; con una sola, niente segni.
- **Codice**: `GaldrCaster` (`press` quando il dito scende, `let_go` quando si alza; `sing()` = una parola, senza pulsante). Il gesto è `Player.play_action`: finché il suo ultimo parametro risponde vero, l'impatto aspetta. I tre gesti sono la catena di `action_galdr_cast.tres` (`then`), cotti da `bake_shouts.gd` (ricetta `urli` di `tools/animations.json`): misure e tempi in cima allo script. Un urlo che interrompe un colpo, o un colpo sulla coda di un urlo, si raccordano in 0,14 s (`PoseBlend`): prima le mani saltavano di quasi un metro in un fotogramma.
- **Un urlo nuovo** = un `.tres` in `data/galdr/` (danno, raggio, durata, ricarica, tre parole, versi, suono) più uno script in `game/systems/galdr/` che estende `GaldrEffect` e riscrive `_begin` (e `_process` se dura). `GaldrEffect` offre chi colpire (`foes`, `strike`), l'onda dipinta a terra (`wave`, `glide`), luce, suono, scossa. Vale anche per un nemico che grida: i suoi bersagli sono il PG. Il Senza Nome usa l'urlo che hai sul pulsante, con una parola (Pelle di pietra no: non ne ha la mossa).
- **Pietra del canto** (`song_stone.tscn`): si legge col pulsante contestuale, i due versi salgono dalla pietra e, svaniti, arriva il nome dell'urlo; va da solo sul pulsante se è vuoto. Una per terra (`GaldrData.place`): alla prima visita metà delle volte e con una guardia sola, dalla seconda sempre e con due (nel Bosco cupo un orso solo); imparato l'urlo, mai più. Nei tumuli la mette il tumulo, con `galdr` già scelto.

## Rune nello scontro

Tutte in `game/systems/combat/battle_runes.gd` (figlio del PG): il colpo dato chiede `against` e `weapon_factor`, quello subito passa da `guard`, `last_stand` e `hurt`, poi schivata, cure e ricariche. Quelle a tempo (Isa, Algiz) si vedono fra gli effetti sotto la vita.

## Peso dei colpi

- `ActionData.weight` (0–1: lancia 0,2, spada 0,4, ascia da guerra 1) decide quanto si sposta chi prende il colpo e quanto si muove la camera. Con un'arma pesante un nemico comune resta fermo 0,22 s (il suo colpo va a vuoto; a chi è tenuto fermo cade anche lo scudo); uno forte si sposta la metà, un re mai.
- Colpi speciali delle rune (da ×1,5): numero grande e dorato, tonfo, fermo immagine più lungo. Un nemico forte o un re che cade: un attimo di rallentatore.
- **Un fermo più corto non tronca quello in corso** (`Melee.hitstop`, 2026-12-22): prima il fermo dell'arma arrivava subito dopo il rallentatore del nemico forte e lo spegneva dopo 0,05 s.
- Colpiti: camera spinta dalla parte opposta, vibrazione, freccia rossa sul bordo se chi ha colpito è fuori dallo schermo. Sotto un quarto di vita il bordo dello schermo pulsa di rosso (`fight_feedback.gd`: una cornice, niente disegni a tutto schermo).
- Le scosse e la vibrazione tacciono se il giocatore le spegne (`Settings.camera_shake`, `Settings.vibration`).
- **Attrezzi** (2026-12-22, da provare sul telefono): vibrazione leggera a ogni colpo (0,2), appena sentita prendendo da terra (0,08), forte all'ultimo colpo di un albero o di una roccia (0,6) con una spinta leggera della camera e un fermo immagine di 0,03 s. Il permesso Android lo accende `tools/godot/export_android.sh`.

## Il colpo preso

(2026-12-31, l'utente: «mostrare a schermo i danni subiti e migliorare suoni e sensazione del colpo», e fra le proposte ha scelto che solo i colpi pesanti spostino. Numeri di Claude, da provare con F5 e **ascoltare**.)

Prima un colpo preso toglieva vita e basta: una spinta della camera e un lampo rosso al bordo. Adesso ce ne sono di due pesi, e si distinguono senza guardare la barra.

- **Tutti**: numero rosso sopra la testa (`DamageNumber.hurt`; due colpi insieme: quello di prima sale di una riga, se no «−15» e «−14» si leggono «−115»), sulla barra della vita quella persa resta chiara 0,45 s e poi rincorre la punta (come sulla barra dei nemici), fermo immagine di 0,03–0,06 s. Sotto il 4% della vita (braci, trappole di poco conto) il tempo non si ferma.
- **Pesanti**: quelli **annunciati a terra**, tranne le frecce (`EnemyMoveData.shoves` → `Health.heavy`). Numero più grande, fermo immagine di 0,11 s, un tonfo più grave sotto l'impatto (`struck_heavy`), e il PG **scivola via di 0,9–1,4 m** da chi l'ha dato in 0,28 s: indietro se lo prende di fronte, inciampando in avanti se lo prende da dietro (`Player._reel`, clip `reel` e `reel_on` del `BodyProfile`: solo gambe e busto, le mani restano sull'arma). Il colpo che stava dando si perde e **la catena riparte dal primo**.
- **Regola da ricordare giocando**: se la terra si crepa, quel colpo sposta. Pugni, morsi, fendenti e frecce si sentono ma non fermano niente.
- **Quanto si perde il comando**: 0,14 s in cui non si può fare niente, poi schivata, mosse, urli e cure lo rimettono in piedi subito; per camminare e colpire si aspetta la fine (0,28 s). Una schivata chiesta prima parte appena può.
- **Cosa lo tiene in piedi**: Muro di ferro, se para quel colpo; Pelle di pietra; una mossa dell'arma già partita (Giro, Balzo, Ventaglio…). Urli e cure non si interrompono: la spinta lo porta via mentre li finisce. Un muro lo ferma, non lo si spinge oltre.
- Le braci e il ghiaccio che restano a terra scottano ma non spostano; le trappole dei tumuli nemmeno.
- **Una mossa nuova** con `warning` sposta da sola: non c'è niente da segnare.
- Prova: `test_struck.gd` → `STRUCK ok`.

Scelto: spinta decisa dalla forma del colpo, così quello che si vede a terra dice già cosa fa; scartati una probabilità di essere spostati (non si impara) e uno stordimento con la barra (il PG fermo a guardare). Chi gioca col pollice deve poter schivare subito dopo, se no due nemici insieme lo tengono in ostaggio.

## Come suona un colpo

(2026-12-25: suoni scelti a orecchio dall'utente uno per uno; da provare con F5. Non li ha ancora sentiti: impatti del seax, strati del corpo, artigli, gelo e dardi dei nemici.)

Prima suonava solo il lamento di chi prendeva il colpo, più un tonfo sul terzo. Ora sono strati, ognuno da chi lo conosce, tutti nello stesso istante:

| Strato | Da dove | Quando | dB |
|---|---|---|---|
| Fruscio | `ActionData.swing_sound` | sempre, anche a vuoto | -8, +2 nel terzo colpo e nelle mosse |
| Arma | `Player.IMPACTS`, uno per genere (`hit_sword`, `hit_seax`, `hit_spear`, `hit_axe`, `hit_hammer`) | una volta a fendente, quanti che ne prenda | -1,5 |
| Fuoco del bastone | `Player.IMPACTS[&"staff"]`, `FIRE_BLAST` | dove il dardo scoppia, non dove sta chi tira | -1,5 |
| Corpo | `EnemyData.body_sound`: carne, osso, ferro, ghiaccio | uno per nemico preso | -8,5 |
| Schianto | `crit`, secco e pesante; su alberi e rocce `crit_dry` | terzo colpo, mosse, colpi speciali; più grave quando cade un nemico forte o un re | 0 |
| Peso sul PG | `Player.STRUCK_HARD` (`struck_heavy`: petto pieno e terra che trema, montato coi suoni già scelti) | solo i colpi che lo spostano, sotto l'impatto di chi colpisce | -2 |
| Lamento | `EnemyVoice`, comincia 0,05 s dopo il colpo | ogni tanto ([gameplay.md](gameplay.md) → «Le voci dei nemici») | -6 |

- Fermato da uno scudo suona solo lo scudo (`Enemy.shielded`). Manichino e vasi hanno il loro suono, più lo schianto.
- **I nemici**: lo sforzo parte con la mossa; se contiene il gesto che colpisce (lama, denti, artigli) la banca dice a che secondo cade (`metadata/lands`) e `EnemyMoves._call_out` lo fa partire in tempo, a ogni colpo di una serie. Chi viene preso sente `blow_fist`, `blow_blade`, `blow_claw`, `blow_ice`, `bolt` o la freccia; a terra `slam_heavy`, sulla pietra dei tumuli `slam_stone`. Una carica suona solo se prende.
- **A tempo** (misurato registrando il gioco, un bus per strato): le armi si sentono 0–10 ms dopo che il colpo entra, i nemici entro 30; il fruscio ha il massimo 40–70 ms prima, nel Giro mentre la lama gira. Tre cose da non perdere:
  - un `AudioStreamPlayer3D` parte solo al passo di fisica dopo `play()` (17 ms, 33 sul telefono a 30 FPS): chi suona un colpo lo fa partire subito con `notification(NOTIFICATION_INTERNAL_PHYSICS_PROCESS)`. Tutti o nessuno: uno strato in ritardo sembra un doppio colpo;
  - un impatto è forte dal primo istante: `save(..., quiet=SHARP)` in `sound_kit.py` gli taglia la testa;
  - il fermo immagine rallenta i timer ma non i suoni: un ritardo dopo il colpo sta nel file, non nel codice.
- **Un genere d'arma nuovo** vuole la sua banca in `Player.IMPACTS`; **un gesto nuovo** `swing_sound` e `swing_at`; **un nemico nuovo** `body_sound`, e `lands` sullo sforzo se ha dentro il colpo. Poi `python tools/audio/check_sync.py` (`SYNC ok`: legge file e dati, senza Godot) e `run_tests.sh voices audio`.
- Ricette e registrazioni CC0: `tools/audio/build_blow_sounds.py`, `assets/third_party/freesound/blows/LICENSE.txt`.

## Fruscio e scia dell'arma

(2026-12-22, di Claude: scia da approvare con F5.)

- **Fruscio** (`ActionData.swing_sound`, `swing_at`): spada, seax e lancia `swing_blade`, ascia e martello `swing_heavy`, nel terzo colpo la versione `_strong`, nel Giro `swing_whirl`. `swing_at` è il secondo della clip in cui parte, scelto perché il **massimo del file** (non l'inizio) cada ~0,04 s prima dell'impatto: fino al 2026-12-25 il terzo colpo di spada, seax e lancia usava quello dell'ascia e arrivava 0,1 s dopo. Una schivata prima lo annulla.
- **Scia** (`game/systems/combat/weapon_trail.gd`): nastro fra impugnatura e punta del modello, da 0,15 s prima a 0,08 s dopo l'impatto, sfuma in 0,12 s. Acciaio chiaro con un po' del colore della rarità, d'oro col colpo speciale delle rune. La lancia (`ActionData.thrust`) lascia una striscia corta e dritta. Un disegno solo, senza luci né ombre; col fermo immagine si ferma; niente scia agli attrezzi.
- La punta è l'estremo del modello più lontano dal `Grip` lungo il suo asse lungo: **un'arma nuova non chiede niente**, basta che il suo gesto abbia `impact_time`, `swing_sound` e `swing_at`.
- **Anche i nemici** (2026-12-24, da provare con F5): la stessa scia, ambra rossiccia (azzurra per i colpi di gelo), mai bianca come quella del PG. La accende `game/world/enemies/blow_trail.gd` 0,15 s prima di ogni colpo guardando `blow_left`, come il lampo d'avviso: dietro l'arma se ne ha una in mano (`HandR`), se no tre graffi dietro la zampa o un soffio dietro il pugno che corre di più, tutti e due se picchia a due mani. Un nemico nuovo non chiede niente se ha le ossa `LeftHand`/`RightHand` o `frontToe.L`/`.R`. Niente scia a cariche e tiri; la freccia ha la sua → «La freccia».
- `WeaponTrail.warm(parent, at)` disegna una scia ferma: la chiama la schermata di caricamento (`LoadingScreen._warm_fight`), così lo shader non si prepara al primo colpo di uno scontro.

## La freccia

(2026-12-26, richiesta dell'utente: «facciamolo al meglio»; scelte di Claude, da provare con F5 e misurare sul telefono.) Una per tutti, l'arciere nemico e l'arco del PG («L'arco», qui sotto): `game/systems/combat/projectile.gd`, `shoot(modello, chi tira, punto, attacco, …)`. Un modello nuovo deve solo avere la punta verso −Z: il resto lo ricava dalle misure.

- **Volo**: un filo ad arco (passa dal punto mirato, poi scende a terra), gira su sé stessa. È disegnata una volta e mezzo più grossa del vero, perché dalla camera l'asta sarebbe un pixel. Dietro le penne una scia sottile (`WeaponTrail.tail`): acciaio per il PG, ambra rossiccia per i nemici.
- **Resta dove arriva** e vibra per mezzo secondo: nel legno e a terra 8 s (un muro che cade nell'assalto e il manichino che si piega se la portano dietro); in un nemico finché c'è lui, e si sgretola col suo corpo; nel PG 3 s, ma se rotola se la toglie subito. Ferme al massimo 12 insieme, poi sparisce la più vecchia. In lupi e orsi entra dall'alto nella schiena: dritta, a chi corre incontro passerebbe dentro la testa.
- **Sulla pietra rimbalza**: scintilla, cade girando e resta stesa; di striscio scivola oltre. È di pietra quello che lo dichiara (`metadata/surface` = `stone` o `rock`, lo stesso dei passi) o che si rompe col piccone; il resto è legno. **Una roccia o una rovina nuova vuole quel metadato**, sennò la freccia ci si pianta.
- **Suoni** (versione «Morbida», scelta a orecchio dall'utente il 2026-12-26 fra tre versioni intere del tiro; da provare con F5): un gesto solo, non pezzi in fila. Ricetta e regole: `tools/audio/build_bow_sounds.py`, registrazioni in `assets/third_party/freesound/bow/LICENSE.txt`.
  - La freccia porta con sé i suoi: `arrow_fly` in volo, che si scioglie sotto l'impatto, poi `arrow_body`, `arrow_wood`, `arrow_ground` o `arrow_stone` secondo cosa trova. Chi tira mette solo la corda (`bow_draw`, `lands` 0,87 = quando parte la freccia) e lo scocco (`arrow_shot`): l'arciere come `sound` e `impact_sound` della mossa, il PG da `Bow`.
  - I volumi fra un pezzo e l'altro stanno nei file: nel gioco tutti a 0 dB.
  - Per un tiro l'avviso è la corda che si tende: il fruscio degli altri colpi annunciati la copriva e si troncava (`Telegraph.line(…, silent)`). La striscia a terra resta.
- Chi la schiva la vede passare oltre anche mentre rotola. Danno, velocità e tempi sono quelli di prima. Prove: `run_tests.sh dodge enemies audio raid`.

## L'arco

(2026-12-26, richiesta dell'utente: flusso semplice, frecce infinite, tutto in un punto solo; numeri e posa di Claude, da provare con F5.) Si equipaggia come ogni arma, la faretra compare sulla schiena, tenendo premuto Attacco si tira.

- **Il punto unico**: `BowData` (`ItemData.bow`: freccia, faretra, velocità, quanto la freccia segue il bersaglio) e `Bow` (`game/systems/combat/bow.gd`: arco nella sinistra, corda sulle dita, freccia incoccata, suoni, tiro). **Frecce contate o scelte dallo zaino si aggiungono in `Bow.loose`.** Danno, portata e tempi stanno dove li hanno le altre armi (`attack`, `action`). Il `Player` chiede solo `draw` e `loose`, e all'arrivo (`_arrow_hit`) dà rune, spinta e usura come un colpo in mischia.
- **Un arco nuovo**: modello con `Nock`, `NockFull` e chiave `draw`, un `.tres` con `bow`, ricetta. Niente codice.
- **Tiro**: 1,18 s fra una freccia e l'altra, la prima dopo 0,84 s; schivando a corda tesa non parte. Portata 7,5 m: di più, di lato, uno schermo 16:9 non inquadra il bersaglio. Alberi, massi e muri la fermano: se il bersaglio è coperto il PG si avvicina finché lo vede (`Bow.clear`); gli altri nemici sulla linea la prendono loro.
- **Mira da sola**: parte un po' avanti a chi si muove e in volo lo segue poco (`steer`).
- **Due mosse** (2026-12-26, approvate dall'utente come idea; numeri di Claude, da provare con F5 e misurare sul telefono), sugli stessi pulsanti di Giro e Balzo, che cambiano icona con l'arma in mano. Stesse ricariche, in comune: passare all'arco non ne dà in più. Si imparano dopo le stesse uscite.

| | Balzo indietro (F) | Ventaglio (R) |
|---|---|---|
| Cosa fa | salta via dal bersaglio, 4,5 m, e tira appena atterra | tre frecce insieme, a tre nemici diversi |
| Danno dell'arma | ×1,5 | ×1,4 al bersaglio, ×0,84 agli altri due |
| In più | stordisce 1 s; in volo non si schiva | ogni freccia laterale cerca chi le sta più vicino (24°), se no va dritta |
| Torna in | 14 s | 10 s |

  - Il Balzo indietro salta di lato se dietro c'è un muro, e meno se il bersaglio è già lontano (minimo 2,5 m): atterrando resta a tiro. Se il bersaglio cade in volo il salto si finisce e la mossa non si consuma.
  - Del Ventaglio ognuno prende una freccia sola: addosso a uno solo non vale il triplo. Le tre contano come un colpo (`Player._loose`), l'arco si consuma a freccia a segno.
  - Una mossa per un'altra arma: un `.tres` in `data/moves/` con lo **stesso `id`** del pulsante, messo in `ActionData.moves` del gesto dell'arma (`WeaponMoves.now`). Per l'arco i campi sono `arrows`, `leap` negativo e `airborne`.
- **Non ancora**: freccia caricata tenendo premuto (cambierebbe l'attacco normale), un'impresa sua, viandanti con l'arco (oggi non ne hanno).
- Prova: `run_tests.sh bow` → `BOW ok`.

## Il Veggente

(2026-12-28, la terza classe. L'utente ha chiesto il mago «come abbiamo fatto per l'arciere», poi «hai fatto l'attacco e gli effetti del bastone?». Regole e numeri di Claude, **da provare con F5** e da misurare sul telefono.)

- **In che cosa è diverso**: il Guerriero sta in mezzo, il Cacciatore sceglie un bersaglio e lo tiene lontano, il Veggente **decide dove si può stare**. Fuoco del focolare, a zone: poco di più a uno solo, molto a un gruppo stretto. L'azzurro resta dei morti.
- **Il punto unico**: `StaffData` (`ItemData.staff`: velocità del dardo, quanto segue, scottatura, scoppio, bruciatura) e `Staff` (`game/systems/combat/staff.gd`: brace, fiamma, luce, faville, dardo che parte). Il dardo è `Firebolt`, la stessa freccia dei nemici (`projectile.gd`) che però scoppia. Danno, portata e tempi stanno dove li hanno le altre armi. Scartato: una strada tutta sua per i colpi di magia; così rune, urli, vestiti e usura valgono da soli.
- **Un bastone nuovo**: modello con `Grip` ed `Ember` (il centro della brace), un `.tres` con `staff`, ricetta. Niente codice.
- **Colpo**: tenendo premuto, un dardo dalla brace ogni 0,6 s, 6,5 m di portata (l'arco 7,5), 14 m/s: più lento di una freccia, si vede arrivare. Chi è preso **arde** (tre vampate, un dardo nuovo le fa ripartire e non si sommano), chi gli sta a 1,5 m si scotta con un terzo del danno.
- **La brace si scalda** con la catena, e si vede: più accesa dopo ogni dardo, il **terzo scoppia** a 2,3 m, fa ardere tutti e scuote. Fermandosi si raffredda. Una schivata prima che parta lo annulla.
- La catena vale com'era quando il dardo è **partito** (`Player._as_was`): intanto chi tira è già al colpo dopo.
- **Due mosse**, sugli stessi pulsanti, con le ricariche in comune e dopo le stesse uscite delle altre classi:

| | Passo di cenere (F) | Cerchio di braci (R) |
|---|---|---|
| Cosa fa | sparisce in una nuvola di cenere e ricompare 5 m più in là, via dal bersaglio | pianta il bastone: un anello di fuoco di 3 m attorno a sé per 4,5 s |
| Danno dell'arma | ×1,2 a chi sta entro 2,3 m da dove era | ×0,8 subito a chi c'è dentro |
| In più | sparito (0,2 s) niente lo prende | chi c'è dentro o ci entra arde e va a poco più di metà passo |
| Torna in | 14 s | 14 s |

  - Tutte e due si spendono anche senza nessuno davanti: servono a stare al sicuro, non solo a colpire.
  - Il cerchio non segue chi lo fa: si combatte da dentro, o ci si tira dietro il branco.
- **Portamento e gesti** → [character.md](character.md) → «Il bastone in mano». **Armatura del veggente** (urli più pronti, «Vede prima») → [balance.md](balance.md) → «Armature per tipo».
- **Suoni** (`tools/audio/build_staff_sounds.py`, montati da registrazioni già nel progetto, **da ascoltare**): lancio, volo, dardo addosso, scoppio, cenere, cerchio.
  - **A tempo col colpo** (2026-12-28, richiesta dell'utente: «che gli hit si sentano correttamente e coerentemente»): le fiammate restavano piatte per 0,2 s e l'orecchio non capiva quando il dardo prendeva. Ora il lancio cala appena il fuoco si stacca, il dardo in volo sventola piano, e dove scoppia lancio e volo si spengono in 0,05 s (`Firebolt.HUSH`) sotto un colpo secco, sempre allo stesso volume, col corpo di chi lo prende come per ogni arma. Misurato nel gioco: il massimo cade 17–42 ms dopo l'impatto.
  - Chi arde non si lamenta a ogni vampata (`Burning.ticking`): sembravano colpi in più.
- **Lo scoppio** (`FireBlast`, `game/systems/combat/fire_blast.gd`; aspetto approvato dall'utente il 2026-12-31, da misurare sul telefono): lampo, fiammata a fotogrammi, scintille, fumo e braci in **una draw call**, più una luce senza ombre. Solo aspetto: danni e suoni stanno in `Player`.
  - **Coerente con gli altri colpi** (richiesta dell'utente): il colpo forte è lo stesso scoppio, più grande di 1,45 volte come la scintilla d'oro delle altre armi (`HitSpark`, 1,9 contro 1,3), mai un effetto in più.
  - **Terra quasi pulita** (scelta dell'utente): solo un velo di polvere chiara. Provati e tolti il fuoco a terra (`Blaze`) e un'onda di polvere più densa: «eccessivo». I 2,3 m si capiscono da chi viene preso e arde.
  - Il nemico e gli avvisi a terra si devono sempre leggere. Foto accanto ai colpi di lama: `tools/godot/blast_shot.gd`.
- **Peso**: una luce sola per il bastone e una per dardo, senza ombre; fiamme e faville del bastone sono quelle del focolare e dei tumuli. Tre dardi in volo al massimo.
- **Bastone del cervo, il terzo colpo** (2026-12-29, richiesta dell'utente: «effetti dedicati», poi «non cambiare le abilità sulla base del bastone, magari il terzo colpo ci sta»): cambia **solo come si vede**. Le stesse mosse, lo stesso scoppio e la stessa portata degli altri bastoni.
  - Mentre si carica, due fuochi si accendono in punta ai palchi (punti `Tip*` del modello). Poi un **cervo di fuoco** salta fuori dalla brace, galoppa fino a chi prende, lo attraversa e si sfalda (`FireStag`); a terra restano i **palchi bruciati**, roventi un attimo e scuri finché svaniscono (`HornMark`, 3,4 s).
  - A colpire è sempre il dardo: il cervo gli corre sotto. Un altro bastone può avere la sua bestia dai dati (`StaffData.stag` e `mark`); senza, resta la palla di fuoco.
  - Peso: 1.000 triangoli, un disegno per il cervo e uno per il segno, niente luci né ossa (il galoppo lo fa lo shader). Forma e segno: `tools/sculpt/fire_stag.py`, `horn_mark.py`.
- **Bastone del drago, il terzo colpo** (2026-12-30, l'epico): stessa regola, cambia solo come si vede. I due fuochi si accendono in punta alle corna, poi dalla brace esce un **drago di fuoco ad ali aperte** che vola alla quota del dardo battendo le ali (`StaffData.flies`: la bestia vola invece di galoppare), e a terra resta un **drago acciambellato** bruciato. 1.400 triangoli; `tools/sculpt/fire_drake.py`, `drake_mark.py`.
- **Un colpo non si perde più quando il gioco va a scatti** (2026-12-29): se il suono del lancio era già finito, il dardo non partiva.
- **Non ancora**: un'impresa sua, viandanti col bastone.
- Prova: `run_tests.sh staff` → `STAFF ok`.

## I colpi dei nemici

Rifatti il 2026-12-22 (l'utente: scontro «legnoso e macchinoso»), da provare con F5. Vita, danni e intervalli non cambiano. Codice `enemy.gd` (`wind_up`, `reaches`, `strike_prey`); non passano da `Melee.hit`.

- **Prende chi si vede preso.** `reach` è fin dove arriva la punta (muso, pugno, lama) più 0,15 m, misurata sul modello con `tools/godot/measure_reach.gd`: dal centro del nemico al **bordo** del PG (0,3 m). Prima l'orso prendeva a 1 m dalla zampa e i lupi a 0,7 m dal muso.
- **Passo avanti** (`lunge`): la portata tolta è diventata un passo visibile negli ultimi 0,35 s, solo quanto serve ad arrivarci. Portata + passo = la distanza di prima, quindi si scappa come prima. Con l'avviso a terra vale la forma disegnata; i re fanno lo stesso il passo, per arrivarci con la mano (2026-12-28).
- **Un motore solo** (2026-12-31): anche il pugno del draugr e il morso del lupo sono mosse (`EnemyData.moves`), portate avanti da `EnemyMoves` come quelle dei re. Prima avevano una strada loro nel codice, senza seguiti né attacchi da lontano. Un nemico senza mosse usa `EnemyData.attack`, detto come mossa da `all_moves()`: è anche il numero da cui le cripte ricavano i loro, quindi `attack.damage` resta uguale al colpo di base.
- **Il secondo colpo ti segue** (2026-12-31, l'utente: «se il primo manca il secondo sembra non prendere mai»; era vero: 0 su 66). I colpi dopo il primo di una serie hanno almeno 1,2 m di passo avanti (`EnemyMoves.FOLLOW`): scostarsi di un passo non basta più, si schiva o si va via davvero. Se il PG è già fuori mano non lo tira a vuoto (`TOO_FAR`): smette, gli va dietro o attacca una mossa che da lì arriva.
- **Un attacco da media distanza anche nelle terre verdi** (2026-12-31): il draugr si tuffa da 2,2–4,4 m, il lupo balza da 2,4–5 m, annunciati a terra come le cariche dei più forti. Girare attorno a un nemico a tre passi non è più un posto sicuro. Un tuffo nuovo vuole `dash_clip` (la corsa) e `brake_clip` (la frenata: il corpo scivola a 3,2 m/s, `Enemy.BRAKES`).
- **Il gesto non si stira** (2026-12-28): di un colpo annunciato si allunga solo il carico, piano e poi tremando; lo scatto va sempre alla sua velocità (`Enemy.load_up`). Chi ha un'arma usa la catena, il balzo, la capriola e l'urlo di quell'arma (`EnemyMoveData.blow`) → [dungeon.md](dungeon.md) → «I gesti dei re».
- **Almeno 0,6 s prima dell'impatto** (2026-12-24), col lampo di chi sta per colpire → «Quando schivare, e cosa si guadagna».
- **Gli ultimi 0,16 s non si gira più**: chi si sposta o schiva adesso è fuori. Prima segue il PG, mai oltre 8° a fotogramma, e coi passi se deve voltarsi da fermo.
- **Niente tempi morti**: finito il colpo, se il PG se n'è andato riparte dopo 0,3 s; in attesa del prossimo gli gira attorno al passo e si volta 0,3 s prima (chi ha lo scudo resta di fronte). Entra addosso a una distanza ed esce 0,45 m più in là, così non trema sul bordo. Ogni gesto sfuma nel successivo.
- **In gruppo**: due alla volta come prima (`CROWD`); correndo si scostano fra loro, e chi è spalla a spalla fa un passo di lato prima di colpire.
- **Ostacoli bassi** (focolare spento, legna): li aggirano. Prima ne scambiavano i fianchi inclinati per terreno e restavano fermi.
- Un nemico nuovo: misurare la punta, `reach` = punta + 0,15, `windup` sul fotogramma più lungo, poi una riga in `TIPS` di `test_blows.gd`.
- **Difficoltà uguale**: danno al secondo a chi sta fermo come prima; giocatore automatico (atto 3, 12 partite da 14 minuti contro 11) 17,7 di vita persa per nemico abbattuto, prima 17,5. Chi gira attorno a un'ascia adesso viene preso, e quattro lupi insieme fanno 24–27,5 danni al secondo a chi sta fermo (prima 23,3).
- Prova: `test_blows.gd` → `BLOWS ok` (fermo 100%, schivata e fuga in tempo 0%, nessun fotogramma perso, niente mucchi); con `--measure` stampa solo i numeri.

## Nemici meno a memoria

(2026-12-27, l'utente: «rendere magari meno prevedibili e un po' più complessi sia nemici che boss». Regole e numeri di Claude, da provare con F5.)

Prima ogni nemico colpiva a ritmo fisso: contata la pausa, si schivava senza guardare. Creature e animazioni sono le stesse, cambia come le mettono insieme. Vale per tutti, anche per chi si aggiungerà:

- **La pausa cambia ogni volta**: fra metà e 1,4 volte quella dei dati (`Enemy.PACE`), in media la stessa.
- **Colpo trattenuto**: in mischia, tre volte su dieci, il colpo resta caricato da 0,25 a 0,5 s in più (`HELD_ODDS`, `HELD_FOR`). Chi rotola appena vede partire il gesto lo prende, chi aspetta il lampo rosso no. Gli avvisi a terra durano fino al 15% in più o in meno, mai sotto 0,7 s (`EnemyMoves.OFF_BEAT`).
- **Colpi in serie**: `then` dice con quali mosse può continuare, `then_chance` quante volte ci prova (`EnemyMoveData`, gruppo «Seguito»). Una mossa in più nella prima fase, due nella seconda, tre nella terza, a 0,3 s l'una dall'altra; alla fine resta scoperto più a lungo (35% per ogni mossa in più). **Schivato un colpo la serie finisce lì; quella di un re no.** Chi continua con cosa: [gameplay.md](gameplay.md) → «Nemici: gradini».
- **Non si ripete**: la mossa appena fatta pesa meno della metà nella scelta della prossima.
- **Un re non lascia curarsi in pace**: chi usa una cura mentre lui è libero se lo trova addosso subito (`POUNCE`). Il momento buono è dopo un suo colpo, quando è scoperto.
- **Il lupo del gelo balza** come il capobranco: era l'unico delle terre rosse con un morso solo.

Dal 2026-12-31 lupo e draugr delle terre verdi hanno anche loro un secondo attacco, da media distanza («I colpi dei nemici»); nelle prime uscite (`might` sotto 1) nessuno trattiene il colpo: lì si impara a schivare. Contro i muri della base il ritmo resta fisso, così i conti dell'assalto non cambiano. Scelto: le serie come dati della mossa, scelte da `EnemyMoves`; scartato un copione per nemico (macchina a stati o albero di comportamento), più codice per ognuno e la stessa cosa da vedere. Un nemico nuovo non chiede niente; per una serie basta riempire `then`.

- Prova: `test_moves.gd` → `MOVES ok`.

## Schianti

**L'avviso: la terra che si apre** (2026-12-31, aspetto scelto dall'utente fra tre, «Crepe», al posto di cerchi e strisce rosse che «a livello estetico stonano»; da provare con F5 e **misurare sul telefono**). Un colpo pesante si annuncia con la terra che si crepa in tutta la forma (cerchio, striscia, ventaglio): il bordo si accende subito, dentro il suolo si scurisce con le crepe ancora chiuse, e dal punto del colpo le crepe si aprono e si accendono fino al bordo, dove arrivano **nell'istante del colpo**. Brace per il danno, ghiaccio per chi ha il gelo.

- Si legge come prima: si guarda fin dove è arrivato il fuoco. Il bordo rotto sta fra quello vero e 12 cm più in fuori (`RAGGED`), mai più dentro: chi si vede fuori è fuori. Chi è preso lo dice sempre `covers`.
- La mira di un arco è una crepa sola, sottile e dritta: si vede tutta dal primo istante e si accende verso di te.
- Quello che resta a terra (braci, ghiaccio) sono le stesse crepe tutte aperte, che respirano.
- `game/systems/combat/telegraph.gd` e `.gdshader`, trama `ground_cracks_v01.png` disegnata da `tools/crack_tex.py` (6 m che si ripetono: distanza dalla crepa, fessure, grana). Ogni taglio ha la sua larghezza, da una bocca a un filo (`SHUT`): tutti uguali facevano un nido d'ape. Una lettura di texture e niente cicli; il cono disegna solo dalla parte dove si apre. Due avvisi vicini prendono pezzi diversi della trama.

(2026-12-24, di Claude, da provare con F5.) Dove arriva a terra un colpo annunciato resta il segno di quanto pesava. Ingresso unico `EnemyMoves.impact`, scelto da `EnemyMoveData.fx`:

- **Botta** (`burst_fx_stone`): polvere bassa che corre in fuori dal punto del colpo, o dietro la crepa se è una striscia (`Passing.ring`, `Passing.streak`; 2026-12-28, al posto delle palle bianche), e la terra che si spacca (`game/systems/combat/ground_crack.gd`): crepe dal punto del colpo al bordo della forma annunciata, accese un attimo, poi scure per 3,6 s. Tutto attorno, a ventaglio o lungo la striscia; azzurre se il colpo è di gelo.
- **Gelo** (`burst_fx_ice`): punte di ghiaccio (`game/world/enemies/ice_burst.gd`) a gruppetti di tre, dal centro verso il bordo; rientrano dopo mezzo secondo, o restano finché resta il ghiaccio a terra.
- **Fuoco** (`burst_fx_fire`): `Blaze`, come prima.
- **Urli del Senza Nome** (mossa con `song` e senza `fx`): Folgore, Radici e Boato si vedono come quelli del PG (`GaldrEffect.look`, solo da vedere: danni e bersaglio restano del colpo). Prima uscivano punte di ghiaccio e sassi.
- L'avviso a terra sfuma quasi tutto nei primi 0,05 s: sotto si deve vedere cosa ha fatto il colpo.
- **Difetto corretto**: schegge e polvere partivano dal centro della mappa, perché la posizione arrivava dopo l'ingresso in scena e le particelle partono subito. **Regola**: un effetto si posiziona prima di `add_child`. Controllo in `test_enemies.gd` («schianti»).
- Peso: un disegno solo per le crepe e uno per le punte, senza luci, ombre né `Decal`; al massimo sei crepe insieme. Gli shader si preparano nella schermata di caricamento.

- **Braci di un'arma** (`EmberPatch`, 2026-12-25, da provare con F5): con `AttackData.embers` il terzo colpo della catena (non le mosse) accende la terra sotto il bersaglio, 1,7 m, tre bruciature in 2,4 s ai nemici che ci stanno sopra; il PG e i viandanti no. Fiamme senza cerchio: il cerchio vuol dire pericolo. Prova: `test_embers.gd` → `EMBERS ok`.

## Chi prende il colpo

Tutto in `enemy.gd`, **solo aspetto**: non ferma, non ritarda e non annulla un attacco (quello lo fa solo il peso ≥ 0,8 su un comune, sopra). Costruito il 2026-12-22, da provare con F5.

- **Contraccolpo**: il modello si piega via da chi colpisce di 12° (comune), 6° (forte), 2° (re), va in 0,04 s e torna in 0,16. Si somma alla pendenza del terreno (`_pose_model`): chi tocca la rotazione del modello passa di lì.
- **Punto d'impatto** (2026-12-24, da provare con F5): dove il colpo entra, un lampo di traverso alla sua direzione e cinque raggi, per 0,16 s (`game/systems/combat/hit_spark.gd`): chiaro se colpisce il PG (anche il manichino), d'oro e più grande se è un colpo forte, rosso addosso al PG quando lo prende lui. Un disegno solo, niente luci.
- **Lampo** per 0,05 s, poi sfuma in 0,16: accende i bordi e schiarisce appena il resto (`hit_glow.gdshader`), prima copriva tutta la figura di bianco. Il materiale sopra c'è solo mentre si vede.
- **Effetto di colpo** (`hit_fx`, al massimo 17 particelle e quattro effetti vivi insieme; niente sangue): pelo per lupi e orso, schegge d'osso e polvere `hit_fx_bone` per draugr, guardie e il Senza Nome, faville e fili `hit_fx_cloth` per i predoni, ghiaccio per chi è di brina. Cacciatore e Fabbro senza, di proposito.
- **Comune abbattuto**: polvere quando il corpo tocca terra (0,5 s) e, se l'ha ucciso il PG, fermo immagine di 0,03 s se non ne corre già uno più lungo. In pratica si nota con gli urli: con un'arma vale il suo, più lungo.
- **Voce** `EnemyData.voice_pitch`: avviso, lamento, morte e verso da fermo più grossi o più acuti (capobranco 0,85, lupo di brina 1,08, capo dei predoni 0,9, arciere 1,06; Cacciatore 0,92, Fabbro 0,85, Gelido 1,0, Senza Nome 1,1). Mai i suoni dei colpi, montati a tempo col gesto.
- **Botte a terra**: `slam_heavy.tres` (quattro varianti) per forti e re; il tonfo semplice resta all'orso.
- Il primo scontro non scatta: la schermata di caricamento prepara prima questi effetti (`docs/optimization.md` → «Riscaldamento degli shader»).
- Prova: `test_hits.gd` → `HITS ok`. Voci ed effetti sonori **da ascoltare**.

## Mangiare e curarsi

Cibo, unguento e bende si usano anche nello scontro, camminando piano: il pezzo si consuma dopo **mezzo secondo**, una schivata prima lo annulla e il pezzo resta. Se non serve, un avviso dice perché. Ingresso unico: `Player.use_item`.

**La vita torna man mano** (richiesta dell'utente, 2026-12-24; da provare con F5): non più tutta insieme, circa **10 punti al secondo** (`ItemData.heal_time`, i secondi che ci mette). Così ci si cura prima di essere all'ultimo colpo, e un colpo può arrivare a metà.
- **Una cura ogni 6 s nello scontro** (2026-12-27, `Player.CURE_EVERY`): finché qualcuno gli dà la caccia, dopo una cura la prossima aspetta; negli slot rapidi le cure si scuriscono coi secondi che mancano. Così conta **quale** cura si porta, non quante: prima se ne mettevano in fila quante se ne avevano. Fuori dagli scontri niente attesa; finito lo scontro sparisce.
- **Ogni gradino rende molto di più**: unguento 12, bende 65, pozione di gelo 100 e subito → [balance.md](balance.md) → «Cure».
- **In fila**: finché una cura è in corso non se ne usa un'altra se la vita in arrivo basta già a riempire la barra («Ti stai già curando»); se non basta, la seconda parte quando finisce la prima. Il tempo corre anche a vita piena: niente scorta da tenere pronta.
- **Si vede**: sulla linea della vita un tratto verde dopo il rosso, fin dove arriverà (`game/ui/hud/vitals.gd`); un numero verde ogni secondo sopra il PG. Nelle schede: «Cura 25 in 4 s».
- **Subito** restano le rune che rendono vita a colpo o uccisione, il salto di livello e il risveglio. `heal_time = 0` cura subito: la pozione di gelo, l'ultima (idea dell'utente: tenerlo per le cure migliori).
- Morire la ferma; il salvataggio conta anche quella in arrivo.
- Codice: `Health.mend(punti, secondi)`, segnale `mended`. Prove: `test_battle_runes.gd`, `test_cooking.gd`, `test_wolf.gd`.
- **Taratura**: provati 7 e 10 punti al secondo col giocatore automatico (`docs/balance.md` → «I re misurati»); a 7 il primo re diventava un muro.

## Barra del re

`GameEvents.boss_started(nemico)` la apre, `boss_ended(nemico, vinto)` la chiude: nome, vita larga in alto al centro, una tacca dove cambia fase (`EnemyData.phases`). La barretta sopra la testa sparisce finché c'è.

## Decisioni (di Claude, 2026-12-22, da confermare)

| Scelta | Perché | Scartato |
|---|---|---|
| Si grida e si mangia camminando | fermarsi davanti a un nemico col pollice su un altro pulsante vuol dire prenderle sempre | urlo da fermi |
| L'urlo annullato non costa, nemmeno a due parole dette | punire chi legge bene il colpo del nemico è il contrario di quello che si vuole | ricarica consumata |
| Una parola conta quando è detta fino in fondo | lasciando a metà si esce subito con quelle già dette, senza regalarne una | contarla appena comincia |
| Il vigore è sul pulsante Schivata | si guarda dove si tocca, e una barra in più accanto alla vita non la legge nessuno | barra gialla sotto la vita |
| L'attesa fra due cure c'è solo mentre qualcuno dà la caccia | a casa o dopo lo scontro aspettare è solo noia | attesa sempre |
| Fratello lupo attraversa corpi e muri | è nebbia, e un alleato incastrato dietro un masso è peggio di uno che passa attraverso | alleato con collisione |
| Il lupo non sveglia chi non ti ha visto | un aiuto non deve portarti addosso mezza zona | attacca il più vicino comunque |
| Solo un colpo annunciato a terra sposta il PG e gli spezza la catena (scelta dell'utente, 2026-12-31) | si vede arrivare almeno 0,7 s prima: chi lo prende se lo aspetta. Un pugno qualunque che interrompe di continuo toglie il comando dalle mani | tutti i colpi, o nessuno |
| Lo scontro costa la stessa vita di prima, con più colpi da leggere e più leggeri (scelta dell'utente, 2026-12-31) | più da fare con le mani, non più morti | nemici che fanno più male e basta |
| Contro chi carica il lampo si accende 0,6 s prima che **arrivi**, non che parta | si schiva allo stesso modo da qualunque cosa: si guarda il lampo e basta | lampo alla partenza, da ricordare a parte per le cariche |
