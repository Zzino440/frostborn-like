---
name: asset-sfx
description: Crea gli effetti sonori di un'azione del gioco (colpo del piccone, accetta sul tronco, detriti, roccia che si spacca, albero che cade, passi, raccolta…) da registrazioni vere CC0 di Freesound - suggerisce le parole chiave, taglia la registrazione in eventi numerati da scegliere a orecchio, monta gli eventi lunghi a tempo con l'animazione, esporta OGG e AudioStreamRandomizer e li collega ai nodi Godot. Usala quando l'utente dice "suono del colpo di …", "effetto sonoro di …", "rumore quando …", "metti i suoni a …", "taglia questa registrazione", "ho scaricato dei suoni", "i detriti si sentono troppo", anche senza nominare la skill. Per la musica usa asset-music.
---

# asset-sfx

Flusso provato sulle rocce (piccone, detriti, rottura: commit `a5b8570`, 2026-12-10) e sugli alberi (accetta, schegge, caduta).
Dettagli e ricette di ogni suono già fatto: `docs/gameplay.md` → "Suono del colpo".
Approccio scelto: **registrazioni vere CC0 tagliate**, non suoni sintetici o generati (generazione locale: provata con Stable Audio sui versi del lupo e bocciata, vedi "Problemi noti"; da riprovare semmai su ambienti e loop, `TODO.md`).

## 1. Capire l'evento
- Dividilo in parti: **colpo** (ogni colpo), **detriti** (sotto il colpo, sfumati), **evento finale** (rottura, caduta), eventualmente altro.
- Leggi nel codice durata e tempi dell'animazione legata (es. `_fall` in `game/systems/harvest/resource_node.gd`, i pezzi di `shatter_fx.gd`): servono per montare l'evento finale a tempo.

## 2. Le registrazioni le sceglie l'utente
- Con la chiave API dell'utente in `FREESOUND_API_KEY` cerca e scarica tu le anteprime CC0 con `tools/audio/freesound.py` (`search`, `preview`), come nella skill `asset-ambience` → passo 2: l'utente sceglie solo a orecchio.
- Suggerisci parole chiave in inglese per Freesound con filtro licenza **Creative Commons 0**, dicendo cosa evitare (es. per l'accetta: tronco in piedi, non ciocco su ceppo; niente vento o uccelli di fondo; meglio una registrazione lunga con tanti eventi separati).
- L'utente scarica in `C:\Users\Zzino\Downloads\Game Dev\free sounds\<area>\` (fuori dal progetto). Ricordagli di verificare la licenza CC0 sulla pagina del suono; le NC non si usano.

## 3. Tagliare in eventi numerati
- `ffprobe` per durata e formato; poi inviluppo RMS a finestre (50 ms per la panoramica, 5 ms per l'attacco) con numpy, da un raw `f32le` mono fatto con ffmpeg.
- Inizio di ogni evento: primo punto entro 25 dB dal picco del tratto (o salto di +8 dB in 5 ms), meno 10 ms.
- Esporta ogni evento in `C:\Users\Zzino\Downloads\Game Dev\prova_<area>\<lettera>_<nome>\<nome>_NN.ogg`: mono 44,1 kHz, fade-in 5 ms, fade-out 0,25 s, `loudnorm` tutti allo stesso livello per il confronto, OGG q6.
- Finestre: colpi ~0,72 s (devono contenere la coda di detriti), detriti/schegge ~1 s.
- Passi: `tools/audio/export_steps.py` (passi di una camminata, finestra fino al passo dopo, max 0,5 s, -18 LUFS; scarta da solo quelli col colpo oltre 0,12 s o sopra un altro suono). Prima di tagliare, controlla che la registrazione abbia passi separati (autocorrelazione dell'inviluppo: un picco netto a 0,5–0,8 s). Se è uno scricchiolio continuo (foglie, ghiaia fine) fai i passi **a strati**: passo d'erba sotto + scricchiolio corto del materiale a -5 dB (`build_footsteps_forest.py`); il nodo `Footsteps` li suona da solo quando il piede tocca terra (`docs/gameplay.md` → "Passi").
- Passi di un terreno nuovo (Pietraia, 2026-12-18, `build_footsteps_stone_field.py`): fai scegliere all'utente la **registrazione**, non i singoli passi: per ogni candidata un'anteprima di 10 passi in fila a 0,45 s (più l'erba attuale per confronto). Materiali vicini (ghiaia e roccia) dallo stesso autore e dalle stesse scarpe. Poi il materiale va in `terrain_surfaces` (id della texture) e `sounds` del nodo `Footsteps`, gli oggetti calpestabili prendono il meta `surface`; prova `tools/godot/test_footsteps_surfaces.gd`.
- Script di partenza: `tools/audio/export_hits.py` (tutti i colpi utilizzabili numerati) e `tools/audio/build_pickaxe_hits.py` (build finale con i numeri scelti).

## 4. L'utente sceglie a orecchio
- Mandagli la cartella e fatti dire i **numeri**. Non scegliere tu con le metriche (centroide, flatness…): sulle rocce davano colpi "legnosi".
- Chiedi anche quali hanno qualcosa di strano o un attacco troppo forte.
- Se l'utente ti lascia scegliere ("decidi tu"): un solo colpo per clip, picco originale nella fascia media, timbro vicino alla mediana; scarta doppi, estremi e i tratti a ritmo diverso (es. passi di corsa). Scrivi i criteri nello script di build.

## 5. Montare gli eventi lunghi a tempo
- Evento finale: prendi solo i pezzi utili (es. burst + assestamento) e mettili ai tempi dell'animazione con `adelay` + `amix` + `afade`; accorcia e abbassa (rottura roccia: 1,1 s, -8 dB). Una sola variante basta.
- Il clip parte già allineato: ritardo in Godot 0.

- Suoni a strati (versi, magie, porte che macinano) e famiglie intere: `tools/audio/sound_kit.py`, usato dagli script `build_*_sounds.py` del 2026-12-22. Una registrazione si indica col numero di Freesound (`rec("621361", inizio, durata, semitoni)`), la scarica da solo se la pagina dice CC0, e scrive `LICENSE.txt` e i randomizer. `AUDIO_SRC=<cartella> python3 tools/audio/build_draugr_sounds.py idle` rifà solo un gruppo.
- **Premi da registrazioni vere** (2026-12-26, `build_reward_sounds.py`, scelti a orecchio): colpo di tamburo + materia del premio (scudo, lama, pietra, ceralacca) + corni in RE per quelli grandi. Mai note ricostruite sommando onde pure, né campanelle di Kenney: l'utente le sente «da gioco anni 90». Misure da copiare dai suoni approvati: medie (300–4000 Hz) sopra -5 dB del totale (`out()` toglie bassi finché ci arriva), poco sopra i 4 kHz. Controllo dell'intonazione: i picchi dello spettro devono cadere su RE e LA (una campana era stonata). Nella pagina d'ascolto un sottofondo di gioco da accendere (musica e vento coi volumi dei bus) per sentire se si amalgama.
- **Niente canto di gola** (732443) negli effetti: sotto dodici suoni e più, l'utente lo sentiva come «versi strani» (2026-12-26). Per una voce: gridi e sforzi di uomo (WelvynZPorterSamples, CC0, serie «Male Grunt … WITHOUT reverb»), respiri, abbassati per i giganti; per una nota: arpa e violoncello di sgossner, corda per corda. Ricette in `build_voice_sounds.py`. Un colpo che deve cadere a un secondo preciso vuole `lead=None` in `save()`: se no il taglio del silenzio in testa lo anticipa (0,1 s sulla parola imparata).
- **Feste e premi, versione bocciata** (2026-12-24, script tolto il 2026-12-26): uno strumento diverso per evento, non gli stessi ingredienti mescolati; per vedere se si somigliano troppo, confronta lo spettro medio di ogni coppia (0,69 di media quelli bocciati, ~0,4 i nuovi). Una sorgente CC0 che non è più sul disco si può riprendere da una musica del progetto dove suona da sola: la nota ripetuta si allinea (correlazione sull'attacco) e si fa la media delle copie, così il sottofondo sparisce; poi si allungano le sue armoniche. Accordi senza la terza (re la re) non stonano sopra nessuna delle nostre musiche.
- Montato senza ascolto (di notte, l'utente non c'è): si dichiara «da ascoltare» nello script e nella licenza, e si preparano due alternative dei suoni più caratteristici fuori dal progetto.

## 6. Esportare e collegare
- OGG in `assets/third_party/freesound/` (nome `<cosa>_<materiale>_NN.ogg`), sorgente e autore in `LICENSE.txt` della cartella. Git LFS li prende da `.gitattributes`.
- Livelli: colpi `loudnorm` -16 LUFS; detriti -20 LUFS e in gioco `debris_volume_db` -14 dB con 0,06 s di ritardo.
- `AudioStreamRandomizer` `.tres` in `game/systems/harvest/` (`playback_mode = 0` = a caso senza ripetere l'ultimo; 1 ripete, `random_pitch` 1,03–1,08, `random_volume_offset_db` 1,5–2).
- Collegamento: `hit_sound` / `debris_sound` di `resource_node.gd` nella scena della risorsa; suono finale con `_play(...)` (es. in `_fall`) o con `sound` di `shatter_fx.gd`. Tutto sul bus `SFX`, `AudioStreamPlayer3D` usa e getta con `unit_size` 6.
- Lascia lo script di build in `tools/audio/` con i numeri scelti, così si può rifare.
- **Suoni d'interfaccia** (schermate, pulsanti; primo caso: Crafting, `tools/audio/build_crafting_sounds.py`): `AudioStreamPlayer` senza posizione dentro la scena del pannello, bus `SFX`, OGG in `assets/third_party/freesound/<schermata>/`, randomizer accanto alla scena (in `game/ui/sounds/` se più pannelli li usano, es. la borsa di Zaino e Crafting). Apertura e chiusura distinte: apertura chiara che cresce, chiusura scura e corta (anche un semitono più bassa). Gesti ripetuti (lavoro durante una barra): pezzi corti suonati a caso dal codice a intervalli casuali, non un loop: valgono per qualsiasi durata e non si sente la giunta.
- **Tocco nei menu** (2026-12-30, `tools/audio/build_tap_sounds.py`): **un gesto intero per suono**, 0,13–0,3 s con la sua coda, solo un taglio sotto i 90 Hz e in alto; il colpo entro 60 ms, se no sembra in ritardo. Prima cercare la **materia giusta** (cinghia, ascia maneggiata, armatura che si muove), poi tagliare: ritagli da un decimo di secondo e strati sono stati bocciati («poco adatti»). Pagina d'ascolto con un finto pannello da toccare (`Downloads/Game Dev/prova_tocco/`): per i suoni d'interfaccia rende più di un elenco di onde. Un pannello nuovo non deve fare niente: ci pensa `TapSounds`.
- **Oggetti nello Zaino** (2026-12-12, `tools/audio/export_inventory_candidates.py` → `build_inventory_sounds.py`): suoni per **famiglia** di oggetto (`ItemData.Sound`) × gesto (posare / equipaggiare) + un tonfo di rifiuto, non uno per oggetto. Prima di chiedere nuove registrazioni guarda i pacchetti già scaricati in `Downloads/Game Dev` (Kenney Impact Sounds CC0, Darkworld Survival Effects: licenza commerciale senza attribuzione): bastavano. Candidati a pari RMS (-20 dB) in `prova_inventario/<lettera>_<famiglia>/`, con `_sorgenti.txt` (sorgente e inizio di ogni numero) che il build usa per ritagliare dall'originale. Le famiglie che l'utente vuole «mescolate» (armatura = vestiti + catena) si fanno a strati con `mix()`. Equipaggiare 3 dB sopra posare.

- **Colpi sui bersagli del combattimento** (manichino, 2026-12-14, `build_dummy_hits.py`): il suono sta sul bersaglio (`hit_sound` della scena, suonato su `Health.damaged`), non sull'arma. Prima guarda i pacchetti già scaricati (bastavano: Darkworld `DesignedPunch` + Kenney `impactPlank_medium`); candidati per famiglia in `prova_<bersaglio>/` con `export_dummy_candidates.py`, poi strati del materiale del bersaglio.

## 7. Verifica
- Headless: il player parte sul bus `SFX` con i volumi giusti.
- L'utente ascolta con F5; regolazioni tipiche: `debris_volume_db`, `sound_volume_db`, offset di montaggio a passi di 0,05 s.

## 8. Documenti
- `docs/gameplay.md` → "Suono del colpo": cosa, sorgenti, ricetta, varianti scartate. `TODO.md` se resta qualcosa.

- **Gesti a strati validi in ogni mappa** (raccolta a mano, 2026-12-12): nel suono dell'oggetto solo il suo materiale (`hit_sound` della scena); terreno, corpo e borsa li aggiunge il codice riusando suoni che esistono già (passi del materiale sotto, fruscio di stoffa e colpo morbido dello Zaino). Così una mappa nuova non chiede suoni nuovi per quel gesto.

- **Passi di una creatura** (lupo, 2026-12-16, `build_wolf_steps.py`): un suono solo per tutti i terreni (`EnemyData.step_sound`), suonato quando la clip di corsa o camminata supera un appoggio delle zampe (`Enemy.run_step_times` / `walk_step_times`). Al galoppo un colpo per coppia di zampe. Registrazione di zampe su foglie tagliata con `export_steps.py`; pezzi corti a crest alto: RMS -29 dB e volume nel player.
- **Coperchio di un contenitore** (baule, 2026-12-16, `build_chest_sounds.py`): bastavano i pacchetti già scaricati (Darkworld `OldDoorOpen`/`OldDoorClose`); apertura montata stretta sulla durata del tween del coperchio, chiusura abbassata di 2 semitoni per sembrare più piccola e pesante di una porta. Player usa e getta nel `open_lid` del pezzo, non nel pannello.
- **Versi di una creatura** (lupo, 2026-12-16, `export_wolf_candidates.py` → `build_wolf_sounds.py`): le registrazioni le può cercare e scaricare Claude (con l'ok dell'utente su file e peso): ricerca Freesound col filtro CC0 dal browser, licenza controllata sulla pagina, anteprima `-hq.ogg` da `cdn.freesound.org` (l'originale chiede il login; per suoni di gioco basta). Versi composti a strati: un evento per suono (avvistamento, attacco, carne solo se colpisce, colpito, morte, verso da fermo) in `EnemyData`, montato a tempo con le clip (impatto del morso, caduta nella clip di morte). Tutti gli strati nella stessa stanza (convoluzione con una coda di rumore 0,35 s a -13 dB) + compressione leggera: senza, l'utente li sentiva «staccati».
- **Stazione che lavora da sola** (fucina, 2026-12-18, `build_forge_sounds.py`): loop 3D che segue lo stato (volume col calore, `play()` da un punto a caso, `loop=true` nel `.ogg.import` e reimport), eventi a caso mentre lavora (mantice ogni 4–8 s, legato a un guizzo visivo) e un suono sul segnale del risultato (`produced`), zittito finché il pezzo non ha fatto il primo `_sync` (altrimenti suona per le fusioni finite a base scarica). Suono di lavoro diverso per stazione: `work_sounds` (uno per attrezzo, a giro) / `work_beat` sulla stazione, li suona `station_panel.gd`. Un lavoro che dura minuti va a frasi: 3–4 colpi dello stesso attrezzo, poi silenzio; un colpo dopo l'altro senza smettere stanca (l'utente, 2026-12-24). Se l'utente dice «vedi tu», criteri scritti in testa allo script di build.

- **Suoni che cadono su un colpo** (2026-12-25, `build_blow_sounds.py`; struttura e volumi in `docs/combat.md` → «Come suona un colpo»). L'utente vuole gli attacchi a tempo coi colpi:
  1. impatto salvato con `quiet=SHARP`: forte entro 4 ms, niente testa di silenzio;
  2. nel codice, dopo `play()`, `p.notification(NOTIFICATION_INTERNAL_PHYSICS_PROCESS)`, su **tutti** gli strati che cadono insieme;
  3. un suono che ha dentro il momento del colpo (ringhio col morso, sforzo con la lama, foglie strappate) prende `metadata/lands` nella banca = a che secondo cade; lo fa partire in tempo chi lo suona (`EnemyMoves._call_out`, `ResourceNode.rustle`);
  4. il ritardo dopo il colpo va nel file: il fermo immagine rallenta i timer;
  5. `python tools/audio/check_sync.py` → `SYNC ok`.
  Per misurare il gioco vero: Godot con `--write-movie` e `--fixed-fps 60` da `godot_bg.sh`, un bus con `AudioEffectCapture` per tipo di suono, e si segna il fotogramma di ogni `Health.damaged`: così si sono visti il passo di fisica perso e le teste di silenzio, che i file da soli non dicono. L'`.avi` pesa ~300 MB: si cancella.
- **Scegliere tanti suoni in una volta** (2026-12-25): pagina privata con le alternative A/B/C di ogni suono, quello di oggi accanto e un pulsante che copia le scelte; l'utente ha risposto in un messaggio solo.

- **Suoni che vengono in fila** (tiro con l'arco, 2026-12-26): l'utente ha bocciato le alternative pezzo per pezzo («molto meccanico, non amalgamato»). Si montano e si fanno ascoltare **versioni intere del gesto** (tre di fila, col vento della mappa sotto), non ogni suono da solo:
  1. partire da riprese dello stesso autore e microfono, con la loro coda; non tagliare a 0,2–0,4 s;
  2. la tensione cresce e si scioglie, senza inizio né fine netti; niente registrazioni piene di ticchettii (si vedono nello spettro come righe verticali);
  3. scatti abbassati sul corpo del suono, passa-basso morbido, stessa stanza all'aperto per tutti;
  4. un velo d'aria (vento vero filtrato che si chiude) lega scocco e impatto; un fruscio con una nota fissa si sente uguale ogni volta;
  5. volumi diversi fra i pezzi: tensione e volo ~8–10 dB sotto scocco e impatto.

## Problemi noti
- **OGG nuovi con l'editor aperto** (2026-12-30): niente `--headless --import` sul progetto. Si importano in un mini progetto fuori (solo `project.godot` e gli OGG **agli stessi percorsi `res://`**), poi si copiano qui i `.ogg.import` e i file di `.godot/imported/`: i nomi dipendono dal percorso, quindi valgono.
- `sound_kit.licence` attribuisce a un file le registrazioni caricate prima del suo `save`: caricarle una alla volta (generatore), non tutte prima.
- Freesound che risponde 403 o 429 in mezzo a uno script di montaggio (tante registrazioni di fila): `web()` di `sound_kit.py` aspetta 15 e poi 30 s e riprova (2026-12-27). Senza chiave API si cerca dal sito, col filtro `license:"Creative Commons 0"`, e la licenza si ricontrolla sulla pagina del suono come sempre.
- Un suono che si sposta mentre suona (la corsa del Cacciatore dietro ai muri): il tween che muove la voce lo crea **la voce** (`voice.create_tween()`), così finisce con lei; gli effetti a tempo (terra che cade a ogni falcata) stanno in un altro tween. Nello stesso, quando il suono finiva si fermava tutto il resto.
- Freesound, tante ricerche di fila: 60 richieste al minuto, poi HTTP 429; una sola ricerca alla volta e con una pausa. Tutte le parole devono comparire insieme: con più di due parole spesso i risultati sono zero.
- Fruscio di un colpo: conta dove cade il **picco** nel file, non l'inizio. Quello dell'ascia partiva 0,20 s prima dell'impatto ma col picco a 0,31 s: su spada, seax e lancia arrivava dopo il colpo (2026-12-25, corretto).
- Suono giusto nei file e in ritardo nel gioco: un `AudioStreamPlayer3D` parte al passo di fisica dopo `play()`, e in testa al file restava silenzio. Rimedi in «Suoni che cadono su un colpo».
- Suoni che si ripetono (trappole, macchine): l'ascoltatore è la camera, a 12,5 m dal PG, e con `unit_size` 6–7 il volume quasi non cala con la distanza. Misura la distanza dal PG e togli dB da lì, con un limite oltre cui non suona (`BarrowTrap.hush`).
- Randomizer con le barre rovesciate (`res://assets\third_party…`, «non-existent resource») se lo script gira su Windows: i percorsi vanno presi con `as_posix()`, non `str()`.
- Ricontrollo a freddo di 248 suoni montati di notte (2026-12-22), cosa era sfuggito alle misure del montaggio:
  - **coda tagliata viva** (porta di pietra, corno, risonanze): lo sfumo di `save()` è di 0,02 s; dove il suono si ferma ancora sopra -35 dB dal picco si allunga con `end=0.4…1.4`;
  - **fischio fisso** del cardine (1,5 kHz, 44% dell'energia della grata): nello spettro è una riga dritta; si toglie con `hush` sulla fondamentale e le armoniche;
  - **raffica fatta di una nota sola** (vento in un tubo): da sola è un tono da laboratorio, sotto ci vuole aria vera (`gust(..., air=...)`);
  - **passo con due tonfi** (il secondo a 0,25 s): sfuma il clip dopo 0,15 s, se no in corsa i passi si sovrappongono;
  - **picco vero**: la corda dell'arco stava a -1,5 dB sui campioni e a +0,9 dBTP fra un campione e l'altro; `save()` ora lo tiene sotto -1 dB;
  - **uno schiocco 20 dB sopra il resto dentro un letto in loop** fa riconoscere il giro: si abbassa lui, non il letto.
- Maschera: monta fuori linea il sottofondo di gioco (letto, musica, nemici, coi volumi e la distanza veri) e guarda di quanto un colpo ne esce: sotto 6 dB non si sente. L'avviso a terra sotto i tamburi del re usciva di 1,7 dB.
- `git checkout` di un OGG in un clone che salta lo scaricamento LFS lascia il segnaposto di 129 byte e l'import dopo rovina i `.import`: subito `git lfs checkout`, poi l'import. Un OGG rifatto è sempre diverso in byte (numero di serie del contenitore): confronta l'audio decodificato prima di metterlo nel commit.
- Fuoco registrato (stufa, scoppi 20 dB sopra il fondo): un tetto sull'rms mobile sale con lo scoppio stesso e non lo tocca, e `level()` col tetto del picco lascia il loop a -37 dB di media. Tetto sulla **mediana** dell'inviluppo + 12 dB con guadagno sul picco a blocchi, più `tanh` morbido su quel che sfugge (`soften_pops`): media -27 dB.
- Versi di animale troppo «impauriti» (guaiti di cane): abbassarli di 3 semitoni e mescolarli a una coda di ringhio dello stesso animale. Registrazioni con più animali insieme (zuffa di cani) anche bassissime sotto un verso fanno sentire «più lupi»: non usarle. Il «colpo morbido» di Kenney (`impactSoft`) come caduta di un corpo suona come un tamburo: serve una caduta vera (body fall). Impatti troppo violenti: attacco sfumato in 20–25 ms e passa-basso a 4,5 kHz sugli strati del colpo.
- Suoni d'interfaccia tagliati sul picco più forte del tratto: in una registrazione con più gesti (borsa maneggiata) il pezzo partiva dal secondo e durava 0,13 s. Ancora il taglio al **primo** punto entro 8 dB dal massimo (inviluppo a 5 ms).
- Livelli a pari RMS con tetto del picco: sui pezzi con crest alto (stoffa, catena ~22 dB) il tetto scattava e gli «equipaggia» uscivano 3 dB più bassi invece che più alti. Tieni l'RMS basso (-26/-23 dB) e alza il volume nel player; controlla con volumedetect.
- Colpi morbidi tutti sotto i 200 Hz (Kenney `impactSoft`): l'altoparlante del telefono quasi non li riproduce. Aggiungi un filo di fruscio chiaro (-12 dB) o scegli un materiale con medie.
- Registrazione con fruscio di fondo (intaglio del crafting, ~-57 dBFS): passa-alto 110 Hz + `afftdn=nr=15:nf=-52` sulla **registrazione intera** (su un tratto corto il profilo del rumore non fa in tempo ad adattarsi), poi gate morbido sulle code di ogni pezzo (sotto picco -36 dB scende a zero, rilascio 30 ms): i pezzi suonati uno sopra l'altro non sommano il fruscio.
- Quanto resta su un telefono: livello dopo un passa-alto a 300 Hz contro livello intero. I suoni approvati perdono 0–8 dB; un passo o un tamburo che ne perde di più lì sparisce: armoniche con `warm()` di `sound_kit.py`, non più volume.
- Note tenute più lunghe del montaggio si spegnevano di colpo (corno, focolare che sale): `place(..., end=1.5)`, lo sfumo di 0,12 s va bene solo per i rumori.
- Botto in fondo alla coda dell'eco: il filtro fatto con la FFT riporta l'attacco alla fine della risposta della stanza; l'ultimo sesto va sfumato (già in `sound_kit.py`).
- Pixabay (utente «freesound_community»): ricarica suoni di Freesound con la Pixabay Content License, usabile ma non CC0. Annotarlo nel `LICENSE.txt` e preferire l'originale CC0 se c'è.
- Versi di animali generati con Stable Audio 3.0 Medium Base (ComfyUI, 2026-12-16, morso del lupo): suonano metallici e sintetici («Transformers»), bocciati. Per versi e morsi usa registrazioni CC0.
- Sottobosco da una registrazione di foglie senza passi separati: i «passi» tagliati erano pezzi di scricchiolio, corti, sottili e col picco in ritardo. Soluzione: strati sopra il passo d'erba.
- ebur128 su clip sotto 0,4 s dà I = -70 e un picco poco affidabile (un passo uscì 13 dB più forte degli altri): per clip corti usa volumedetect (mean/max).
- Passi (e colpi) sfasati in gioco anche se il trigger è giusto: il clip parte da un fruscio e il colpo vero arriva dopo. Misura dove cade il picco nel clip e scarta (o riallinea) quelli oltre ~0,1 s.
- Controlla tu la licenza sulla pagina Freesound prima di tagliare (agente web-fetch): una registrazione proposta per il sottobosco era CC BY-NC, quindi inutilizzabile.
- Kenney `impactMining`: coda tonale di 0,39 s, suona metallico e finto. Usalo solo come ripiego.
- Aggiungere "corpo" (thump grave) ai colpi registrati non serve: l'utente l'ha bocciato.
- Percorsi Windows con `\U` in heredoc Python: errore unicodeescape. Usa `/` nei percorsi o un file script.
- `$(python -c ...)` dentro gli argomenti di ffmpeg dava valori vuoti: calcola prima i numeri.
- Il link firmato di Kenney dà 403 con curl: scaricare dal browser.
- Test headless: "resources still in use at exit" è solo un artefatto del test.
- Test headless: un player usa e getta con un clip corto (0,5 s) a volte finisce e si libera prima del controllo (coperchio del baule, 2026-12-16): conta i player subito dopo il gesto, non dopo l'attesa dell'animazione.
- Ascolto dei candidati: l'utente li vuole sentire in chat, mandali con `SendUserFile` (gli `.ogg`, display render), con una tabella «cosa senti / durata» e il consiglio.
- Test headless: la posizione di un `AudioStreamPlayer3D` non avanza (resta a ~0,003 s) e `playing` non torna falso, quindi non si contano i suoni da lì. Conta le riproduzioni nuove: ogni `play()` crea un `get_stream_playback()` con un `get_instance_id()` diverso (`test_wolf.gd`, passi del lupo).
- Tempi d'appoggio di una creatura Meshy in headless: `AnimationPlayer.seek` non muove le ossa e nemmeno le tracce applicate a mano in `_initialize`. Applica le tracce allo `Skeleton3D` in una funzione chiamata con `call_deferred`, poi `force_update_all_bone_transforms()`; l'appoggio è quando le dita (`frontToe.*`, `rearToe.*`) tornano al minimo dopo il volo.
