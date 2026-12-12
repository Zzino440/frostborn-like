# Interfaccia (HUD, inventario, crafting)

## In breve

- Landscape 1280×720 (stretch `canvas_items`/`expand`), solo touch sul telefono.
- Canvas di lavoro (nell'account attuale): https://claude.ai/artifact/VDis2HfnVbG8ZcedQuNrYr — riga 1 wireframe in grigio (HUD, inventario, crafting, cliccabili), riga 2 i quattro kit, riga 3 le bozze a colori nel kit D (HUD di esplorazione, inventario, crafting, impostazioni). Originale dei wireframe (altro account): https://claude.ai/artifact/XzJ7kDGRks8oqULpgkrkLW.
- Dagli esempi di riferimento prendiamo le **convenzioni del genere** (dove stanno i comandi); cornici, icone, palette e font sono nostri e verranno dal kit UI in `art/style-guide.md`.

## Decisioni

- **Single player** (per ora): niente chat né nomi di altri giocatori nell'HUD. Se un giorno arriva il multiplayer, la chat va in basso al centro, sopra i menu rapidi.
- **HUD**:
  - in alto a sinistra: ritratto, vita, stamina (barra sottile), fame, sete, freddo, carico. In Godot per ora solo la **barra della vita** (2026-12-11): «Vita» e «69 / 100» sopra una barra rossa `#d45a4a` alta 12 px (variante `HealthBar` del tema), aggiornata dal segnale `Health.health_changed`;
  - in alto al centro: barra del nemico agganciato, solo quando c'è;
  - in alto a destra: Missioni, Eroe, Opzioni e minimappa (tocco = mappa grande);
  - sotto la minimappa: **Crafting sempre visibile**. Le ricette base si fanno ovunque, quelle avanzate chiedono una stazione (banco da lavoro, incudine…);
  - a sinistra: tracker obiettivi riducibile;
  - in basso a sinistra: joystick (`VirtualJoystick`), Corsa, Emote;
  - in basso al centro: Zaino, Costruisci e la barra dell'esperienza col livello;
  - in basso a destra, ad arco attorno al pollice: Attacco (pulsante grande, **solo armi**: con un'arma in mano mostra solo l'icona dell'arma, grande e senza testo; senza arma è un cerchio vuoto e spento; piccone e accetta si usano dal pulsante contestuale), **2 abilità** con ricarica e pulsante **contestuale** temporaneo.
- **Pulsante contestuale**: compare solo vicino a qualcosa e cambia nome (Accetta per un albero, Piccone per una roccia, Raccogli per un oggetto). Usa l'attrezzo giusto **anche se non è in mano**: lo prende dallo zaino, fa l'azione e torna all'arma. Perché: niente cambi manuali per raccogliere. Quindi gli attrezzi **non si impugnano mai a mano** (niente Impugna nello zaino, niente slot rapidi): basta averli nello zaino (decisione 2026-12-09).
- **5 slot rapidi** in basso a destra: tocco = impugna un'arma o usa (il cibo si mangia), pressione lunga = assegna. Lo slot in mano è evidenziato. Niente pulsante cibo separato: il cibo sta negli slot, per non avere doppioni.
- **Inventario**: griglia 6×5 a sinistra, personaggio 3D ruotabile al centro con gli slot d'equipaggiamento di [character.md](character.md) (testa, torso, mani, gambe, piedi, schiena) più **un solo slot «Arma»** (2026-12-11, al posto di mano destra e sinistra: anche spada e scudo stanno lì, [gameplay.md](gameplay.md) → "Slot arma unico"), statistiche sotto. Il personaggio 3D va a figura intera, senza zoom sul viso: da vicino le carte di pelo (collo di pelliccia, capelli, barba) si vedono piatte. Se serve lo zoom, nel suo riquadro MSAA 4× e alpha-to-coverage sui materiali a ritaglio (decisione 2026-12-11). Gli oggetti si spostano **trascinandoli** (dito o mouse) su un'altra casella: stesso oggetto = le pile si uniscono, altrimenti si scambiano (decisione 2026-12-09). **Doppio tocco/clic** su un oggetto equipaggiabile = Impugna, senza passare dal pulsante. L'oggetto equipaggiato **esce dallo zaino** e sta solo nel suo slot d'equipaggiamento; doppio tocco/clic sullo slot = torna nello zaino (se è pieno resta in mano). Impugnarne un altro scambia i due (decisione 2026-12-09). **Vestiti** (2026-12-11): stessa regola negli slot Testa, Torso, Mani, Gambe, Piedi (Schiena resta spenta): pulsante «Indossa» (al posto di «Impugna») o doppio tocco nella griglia, doppio tocco sullo slot pieno per toglierlo. **Trascinare** (dito o mouse) un oggetto dalla griglia al suo slot d'equipaggiamento = Impugna / Indossa; gli slot che non vanno bene (arma su Testa, stivali su Torso…) non accettano il rilascio; mentre si trascina si accende con un bordo bianco leggero solo lo slot giusto (variante `SlotDropTarget`). Al contrario, trascinare uno slot d'equipaggiamento pieno su una casella dello zaino = l'oggetto torna nello zaino in quella casella (se è occupata, quello che c'era si sposta); zaino pieno = resta equipaggiato (decisione 2026-12-12). Sotto il personaggio le pillole **«Difesa N»** e **«Riduzione N%»** (variante `Pill` del tema); le altre del canvas (Attacco, Res. freddo, Velocità) arriveranno con le loro statistiche.
- **Crafting**: categorie a sinistra, griglia ricette, scheda di dettaglio con icona grande (render 3D), materiali posseduti/richiesti, quantità, pulsante Crea (spento se mancano materiali o la ricetta è bloccata).
- **Kit grafico: direzione D «Moderna, vetro scuro»** (pannelli scuri semitrasparenti, bordi sottili, colore solo sulle azioni, accento ambra, font Barlow). Regole e colori in `art/style-guide.md` → "Interfaccia". Perché: le direzioni a tema materiale (legno, cuoio, pietra) sembravano vecchie.
- Pulsanti di menu solo icona, senza fondo; vetro scuro solo su pannelli, joystick, pulsanti d'azione e slot (`art/style-guide.md` → "Interfaccia").
- **Impostazioni** (bozza 2026-12-11, dall'ingranaggio in alto a destra dell'HUD): pannello centrale con due colonne. «Gioco e grafica»: lingua, qualità grafica (Bassa/Media/Alta), risoluzione (75 %/Nativa), limite FPS (30/60), mostra FPS. «Audio»: un volume per bus (Generale, Musica, Effetti, Ambiente) con −/+ a passi del 10 %. In fondo versione, Ripristina predefinite, Torna al gioco. Niente social, account, server, codici promo, assistenza: non abbiamo quei sistemi. Volume con −/+ e non slider: su touch sono bersagli da 44 px sicuri; da rivedere quando si fa in Godot (`HSlider` col tema).
- Pulsanti touch di almeno 56–64 px a 720p; i comandi restano dentro la safe area (notch).

## Da decidere

- Icone dei pulsanti dell'HUD (Attacco, Corsa, Zaino, Crafting…): stile e come farle.
- Auto-attacco / raccolta automatica (il pulsante "Auto" degli esempi): serve?
- Indicatori di sopravvivenza definitivi (dipende da [gameplay.md](gameplay.md)).
- Schermate ancora da disegnare: creazione del personaggio, mappa del mondo, costruzione, menu principale.

## Piano

1. ~~Wireframe di HUD, inventario e crafting.~~
2. ~~Kit UI nella style guide.~~ Font Barlow in `assets/fonts/barlow/` (importati). Prossimo: `Theme` di Godot con `StyleBoxFlat`.
2b. Schermate vere nel kit D sul canvas: bozze di HUD di esplorazione, inventario e crafting e impostazioni fatte (riga 3, collegate tra loro in Play; da approvare).
3. In Godot (`game/ui/`, grafica in `assets/ui/`): un solo `Theme` condiviso, Container per l'impaginazione, HUD su `CanvasLayer`, aggiornato con segnali dallo stato del giocatore.
   Fatto (2026-12-09): `Theme` kit D in `game/ui/theme/ui_theme.tres` (varianti GlassPanel, DetailPanel, HudSlot, SlotSelected, AccentButton, RoundAction, IconButton, TitleLabel…); HUD con joystick, Zaino, Attacco e 5 slot rapidi; schermata Zaino (griglia 6×5, scheda con Impugna/Riponi, slot d'equipaggiamento; dal 2026-12-11 attivi «Arma» e i 5 slot dei vestiti con «Indossa» e le pillole Difesa/Riduzione). Barra della vita in alto a sinistra (2026-12-11). Icone in `assets/ui/icons/`. Slot rapidi provvisori: i primi 5 oggetti da impugnare dello zaino (assegnazione con pressione lunga: da fare). Pulsante contestuale (`Gather`, tasto E) con l'icona dell'attrezzo, a sinistra di Attacco: tocco = un colpo, tenuto premuto = colpi di fila senza pause fino a quando l'albero o la roccia sparisce; lo stesso vale per Attacco (decisione 2026-12-09: il gesto continua finché si tiene premuto, il colpo riparte prima che il corpo torni in posa). Mancano: altri indicatori (stamina, fame, sete, freddo, carico), ritratto, minimappa, obiettivi, abilità, Crafting. Personaggio 3D nello Zaino fatto (2026-12-11): copia del `CharacterModel` del PG in un `SubViewport` con mondo proprio (camera fissa, luce senza ombre, niente nebbia), stessi vestiti e oggetto in mano, trascinando si gira; a Zaino chiuso non si disegna né anima (misura: +12 draw call e +23k primitive solo a Zaino aperto).
4. Prova su un telefono vero (leggibilità, pollici sopra i pulsanti).
