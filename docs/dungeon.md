# Tumuli — i dungeon

Le cripte dei re: dove si va a prendere la terra dopo. Posto nella progressione: [progression.md](progression.md) → «Le terre», «I re».
**Stato: scritto e costruito da Claude in autonomia il 2026-12-22; indicazione dell'utente dello stesso giorno: basarsi sull'approccio ai dungeon delle cripte nordiche dei giochi di ruolo in prima persona e su quello dei survival del genere (struttura e ritmo; nomi, simboli, aspetto e testi sono nostri).**

## In breve

- Quattro tumuli, uno per re, ognuno con la sua pietra e il suo fuoco: arancione il Cacciatore, brace rossa il Fabbro, azzurro il Gelido, verde pallido il Senza Nome (le trappole restano arancioni, così si riconoscono). Si vedono sulla mappa del mondo dal primo giorno; la porta chiede i **sigilli** presi ai nemici forti delle terre attorno.
- Dentro si scende: nicchie coi morti che si svegliano, trappole, un enigma, una stanza nascosta, la **porta ad anelli**, il re che si alza dal sarcofago. In fondo lo scrigno, la **pietra del canto** e una scorciatoia per uscire.
- 6–8 minuti, 6–7 stanze, ogni volta in un ordine diverso. Un re la prima volta si combatte in 60–90 s.
- Dopo la storia il quarto tumulo diventa **senza fondo**: piani sempre più duri, un aiuto a scelta fra tre a ogni piano, il record di profondità.

## Il giro di un tumulo

1. **La porta** (mappa del mondo): «Sigilli 2/3». Con quelli giusti il pulsante dice «Apri ed entra»; la porta resta aperta finché il re è in piedi (si può morire, uscire, tornare), poi ne chiede uno solo.
2. **La discesa**: una scala, la luce di fuori alle spalle, i primi loculi.
3. **Tre o quattro stanze** pescate dal mazzo del tumulo, mai due uguali nella stessa discesa e spesso specchiate:
   - *catacomba*: nicchie lungo i muri; chi corre li sveglia da 3 m, chi va piano da 1,5; svegliato uno, gli altri lo seguono uno alla volta, mai più di tre insieme;
   - *galleria*: stretta e a gomito, coi morti dietro l'angolo;
   - *sala dei pilastri*: guardie, un arciere in fondo (dal secondo tumulo), chi porta l'ascia, posto per ripararsi;
   - *corridoio delle trappole*: lastre che cedono, dardi dal muro, asce a pendolo; *corridoio del fuoco*: griglie che avvampano a turno. Tutto si vede prima di scattare, toglie il 17% della vita e colpisce anche i nemici, pure quelli che arrivano dalla stanza prima: attirarli lì conviene;
   - *sala dell'enigma*: tre pilastri con lupo, corvo, serpente da girare; la risposta è incisa sui muri; la grata si apre;
   - *stanza dei vasi*: urne che si rompono passandoci contro, un baule;
   - *stanza nascosta* (nella catacomba e nella stanza dei vasi): un muro crepato da sfondare, dietro un braciere e un baule (sulla minimappa compare solo a muro caduto).
4. **La porta ad anelli**: tre anelli con lupo, corvo, serpente; da vicino si tocca un anello e gira. La risposta sta su tre lastre viste lungo la strada, quelle lette restano segnate in basso; dopo tre giri a vuoto i segni si accendono da soli.
5. **La sala del re**: rotonda, quattro pilastri. A metà sala i bracieri prendono uno a uno, il cerchio a terra si accende, il coperchio cade, il re si alza. La grata si chiude alle spalle.
6. **Dopo**: dal pavimento sale lo scrigno del re e, la prima volta, la pietra del canto; il muro in fondo si abbassa e la scala riporta fuori. Si riapre anche la grata alle spalle: si può tornare a prendere quello che si è lasciato.

Fra una stanza e l'altra c'è una **grata**: si apre quando non si muove più niente (o quando l'enigma è risolto); i corridoi non ce l'hanno.

Morire dentro: si torna a casa, la porta resta aperta (niente sigillo nuovo). Chiudere il gioco dentro: la discesa non si salva, ci si ritrova davanti alla porta con lo zaino com'era; lo dice la modale prima di entrare. Lì davanti «Torna» non c'è: riporterebbe dentro una discesa nuova senza passare dalla porta.

## I re

| Re | Tumulo | Cosa insegna la battaglia | La sua forza (una fra tre, per sempre) |
|---|---|---|---|
| **Vemund il Cacciatore** | verde | schivare una carica in linea; chiama due cani | più danno al primo colpo · passo più svelto · un pezzo in più da ogni bestia |
| **Ketill il Fabbro** | arancione | uscire dai cerchi: martello che scoppia, braci che restano a terra | armi che durano di più · più danno con ogni arma · stazioni più svelte |
| **Skarde il Gelido** | rosso | muoversi sempre: strisce di ghiaccio, scudo da rompere | più vita · meno danni subiti · vita a ogni nemico abbattuto |
| **Il Senza Nome** | senza segni | te stesso: usa le tue armi, la tua schivata, i tuoi canti | il nome |

Regola: ogni attacco pericoloso si annuncia a terra (cerchio, linea, cono) almeno 0,7 s prima. A fasi, non a spugna: a metà vita cambia il ritmo, non i numeri.

## Ricompense

- Ogni stanza ha al massimo un contenitore; lo scrigno del re dà sempre **argento del tumulo** e materiali dell'anello dopo.
- Pezzo raro del re (arma o vestito col suo nome): garantito entro la quinta volta, la probabilità sale a ogni giro a vuoto. Si decide quando il re cade: entrare e morire non fa avanzare né perdere la garanzia.
- **Prove**: battuto il re, davanti alla porta si accendono da zero a tre bracieri fra quattro: *Sangue* (nemici +40%), *Ritorno* (chi cade si rialza una volta con metà vita), *Digiuno* (cibo, bende e unguenti non curano), *Buio* (torce a meno di metà). Ognuno dà +35% di argento. Valgono per una discesa sola, mai un obbligo.

## Il tumulo senza fondo

Dopo il finale, dalla modale del tumulo del Senza Nome: «Scendi oltre la sala del re», senza sigilli. A ogni piano 2–3 stanze e una scala; i nemici crescono del 12% a piano, l'argento del 10%; ogni cinque piani un re già visto e da lì in poi una regola delle prove in più. Tra un piano e l'altro **un aiuto fra tre** (dodici in tutto, si sommano, valgono fino all'uscita) o l'uscita col bottino. Si esce anche risalendo la scala. Il record sta nella modale (parte di salvataggio `depths`); ogni piano finito manda `GameEvents.happened(&"floor")`.

## Sulla mappa

I quattro tumuli stanno fra una terra e l'altra con la loro porta. Segnalino: «Sigilli 1/3» (verde quando bastano), «Porta aperta», «Chiuso». Un tumulo tenuto da un altro re dice chi deve cadere, per nome («Si apre quando cade Vemund il Cacciatore»: `Progress.why_closed`); il quarto dice solo «Nessun segno sulla porta». Caduto un re, la prima volta che si rivede la mappa la camera va sulle terre nuove, l'anello si accende e un avviso lo dice.

## Come è fatto (per chi ci lavora)

- **Una stanza è un testo**: `game/world/barrow/rooms/room_*.tscn` porta solo `plan`, un carattere = 2 m, nord in alto (legenda in testa a `barrow_room.gd`). `build` cuce i pezzi del kit in due mesh, mette collisioni, torce e segnaposti; `barrow.gd` li riempie. Stanza nuova: un file nuovo, poi nel mazzo di `data/barrows/barrow_*.tres`; `test_barrow.gd` controlla che si arrivi dappertutto.
- **Tutto viene da un numero** (`Barrow.seed_value`): lo stesso numero rifà la stessa discesa.
- **Il kit** (`assets/environment/barrow/barrow_kit_model_v01.glb`, 48 pezzi, 22.678 tris) nasce da `tools/blender/make_barrow_kit.py`; segni e fregi da `tools/barrow_signs.py`; suoni da `tools/audio/barrow_sounds.py`. Nei colori dei vertici: luce nella fessura, tinta del blocco, terra, e come si comporta davanti al PG.
- **La luce** sta nello shader della pietra (`barrow_stone.gdshader`): otto torce passate dalla mappa, un alone attorno al PG, e i muri fra la camera e il PG che si abbassano da soli. Preset «E · tumulo» in `ambience.gd`.
- **Aspetto di un tumulo** (`BarrowData` → Aspetto): due tinte di pietra e il colore del fuoco; `BarrowKit.dress` le mette nei materiali prima di montare le stanze.
- **Ossa**: fino a tre mucchi per stanza lungo i muri (il modello delle rovine, un `MultiMesh`), mai accanto a trappole e porte (`KEEP_CLEAR`).
- **Luci vere**: due che seguono il PG e il fuoco più vicino, più una nella sala quando sale il baule del re (`BarrowKit.lamp`, senza ombre).
- **Tornare indietro**: si può fino alla scala; restano accese la stanza in cui si è, quella prima e quella dopo se è aperta (le altre non hanno nemmeno il pavimento).
- **Nessuno fuori portata**: la grata aspetta che cadano tutti, quindi chi dorme in una nicchia esce solo verso la stanza (mai verso la porta) e chi finisce oltre i muri torna al suo posto (`Barrow._call_back_strays`, `BarrowRoom.holds`).
- **Minimappa**: la pianta delle stanze viste (`Barrow.floor_plan`), niente ripresa dall'alto.
- **Trappole**: `BarrowTrap` e figli; **porta ad anelli**: `RingDoor` + `game/ui/barrow/ring_door_view.tscn`; **senza fondo**: `BarrowDepths`; **sigilli e porte aperte**: `BarrowLog`; **prove**: `BarrowTrials`.
- Si vedono e vivono solo la stanza in cui si è, quella prima e quella dopo se è aperta: 70–105 draw call con l'HUD, 80–310 mila primitive.

## Cripte (2026-12-22)

Una discesa corta dentro una terra: 3–4 stanze dei tumuli e in fondo un morto che ha ancora il suo nome. Codice `game/world/crypt/`, dati `data/crypts/`.

- **Dove**: la scala è un luogo unico della terra (`CryptEntrance`, scelta da `CryptLog`): mai alla prima visita, sempre alla seconda, poi circa 6 volte su 10. Sotto, la cripta si costruisce a 400 m nella stessa mappa: morire, uscire e salvare seguono le regole della terra, e risalendo fuori non è cambiato niente.
- **Chi c'è**: dodici morti con un nome e un modo loro di combattere (`data/crypts/dead/`, mosse in `moves/`), pescati senza ripetersi subito. Chi si avvicina alla bara lo sveglia e la grata si chiude; caduto lui sale il corredo e si apre la scala.
- **Premio**: un sigillo (la prima volta per terra), poi argento quando ce ne sono abbastanza; ogni tanto una cosa per la casa.
- Dentro la nebbia è spenta (`ambience`): attorno alle stanze è nero. Prova: `test_crypts.gd`.

## Decisioni (di Claude, 2026-12-22, da confermare)

| Decisione | Scelta | Perché | Scartato |
|---|---|---|---|
| Pianta | stanze fatte a mano, montate a caso | ogni stanza è curata, il giro cambia | tutto generato (stanze anonime), pianta fissa (la seconda volta annoia) |
| Chiave | sigilli dai nemici forti, tre poi uno | ogni uscita ha un bersaglio, nessuna attesa | chiave a tempo, moneta |
| Enigmi | uno a tumulo, 20–40 s, risposta sempre visibile | respiro fra due combattimenti, giocabile col pollice | enigmi lunghi o a tempo |
| Uscita | scorciatoia dalla sala del re | non si rifà la strada a vuoto | tornare indietro a piedi |
| Luce | torce e bracieri dentro gli shader, due luci vere che seguono il PG, una sul baule del re | il telefono | luci vere per ogni torcia |

## Da decidere con l'utente

- Aspetto delle stanze (kit fatto in autonomia, da approvare) e musica del tumulo (manca: serve un brano; per ora letto cupo, gocce e braci).
- Oggetti unici dei re: il posto nello scrigno e la garanzia entro cinque discese ci sono (`BarrowData.uniques`). Per ora il Cacciatore dà la spada d'acciaio e il Fabbro l'ascia da guerra; il Gelido e il Senza Nome aspettano le loro armi.
