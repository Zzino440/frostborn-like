# Ottimizzazione (prestazioni su telefono)

## In breve

- Telefono di prova: OPPO Reno10 5G (CPH2531), Android 15, GPU **Mali-G68 MC4**, schermo 2412×1080 (logico 1608×720).
- Obiettivo: **60 FPS stabili** in ogni zona (dal 2026-12-25; prima 30). Dove siamo, cosa è servito e cosa resta: «60 FPS», qui sotto. Le sezioni più vecchie restano come diario.
- Primo APK (2026-12-14): **8–9 FPS**, tutto per la GPU (CPU sotto 3 ms). Causa: lo **shader del terreno** di Terrain3D, che legge fino a 16 texture per pixel su 2,6 milioni di pixel.
- Fatto: shader del terreno nostro (`game/world/terrain/terrain_light.gdshader`), attivo nel gioco su PC e telefono; APK senza asset non usati (`tools/godot/export_android.sh`). Risoluzione 3D a 1440 px di larghezza: sul telefono da 22 a 40 FPS. Qualità grafica, risoluzione 3D, limite FPS e antialiasing nelle Impostazioni; scheda Grafica nel menu Cheat per le prove (vedi «Qualità grafica»).

### Cosa ha fatto guadagnare di più (telefono di prova, 2026-12-14)

| Passo | Prima → dopo | Perché |
|---|---|---|
| **Shader del terreno nostro** (`terrain_light.gdshader`) al posto di quello completo di Terrain3D | 8–9 → 20 FPS (GPU 104–133 → 45 ms) | il completo legge fino a 16 texture per pixel (4 vertici × colore, normal, più proiezione e variazione macro); il nostro una lettura per ciascuna delle 3 texture, e solo di quelle presenti attorno al pixel |
| **Risoluzione 3D a 1440 px** (scala 0,6 sul telefono) | 22 → 40 FPS | il telefono disegna a 2412×1080: il costo del terreno segue i pixel |
| **Ombre delle nuvole dentro lo shader del terreno** (non più un `Decal`) + **normal map del terreno spente** | 39 → 45–48 FPS (fotogramma 26 → 21–22 ms) | il Decal ridisegnava tutto il terreno una seconda volta (~4 ms); le normal map costavano ~1,6 ms senza differenza a vista |

La lezione: **sul telefono il terreno è il costo grosso, ed è il fragment shader per pixel**. Plugin, mesh, LOD, tassellazione, ombre proiettate dal terreno non contano. Prima di aggiungere qualcosa che si disegna sopra il terreno (decal, effetti a tutto schermo) o una texture in più, misurarlo sul telefono. Regole per chi lavora sul terreno: [world.md](world.md) → «Shader del terreno nel gioco».

## 60 FPS (2026-12-26, telefono di prova, qualità Media, 3D a 1440 px)

Richiesta dell'utente: 60 FPS stabili in ogni zona senza perdere qualità. **Raggiunti, nei punti misurati, nella base e in cinque terre su sei (57–60 al centro della foresta morta); nel bosco cupo 59–60 al centro e 56–59 al campo dei predoni.** Tutto misurato **con i nemici fermi e il branco sospeso**: quanto tengono gli scontri non si sa. Nessun taglio a vista: ogni passo confrontato con foto dello stesso fotogramma sul PC; quelli prima di nebbia e felci anche con foto dal telefono.

FPS al limite di 60, PG fermo, cielo coperto, in ogni terra all'arrivo / al centro / al luogo unico (fra parentesi la GPU nel punto peggiore):

| Zona | 0.11.0 | Dopo |
|---|---|---|
| Base (recinto / bordo) | 47 / 49 (19,1 ms) | 59 / 59 (13,5 ms) |
| Bosco di pini | 48 / 45 / 42 (21,3) | 59 / 60 / 59 (13,3) |
| Pietraia | 42 / 47 / 45 (20,9) | 60 / 59 / 60 (13,3) |
| Gola delle rocce | 42 / 49 / 43 (21,0) | 60 / 60 / 60 (13,5) |
| Foresta morta | 40 / 40 / 39 (23,4) | 60 / 60 / 60 (13,8) |
| Picchi | 38 / 46 / 43 (23,6) | 60 / 60 / 60 (13,3) |
| Bosco cupo | 42 / 39 / 35 (25,6) | 59 / 55 / 50 (16,8) |

- Il giro «dopo» è fatto prima di nebbia e felci (ultime due righe sotto) e col disegno di riferimento della sonda acceso, che costa 0,7–1,1 ms. Rimisurato dopo, come si gioca, solo il bosco cupo (fermo / in cammino): centro 59,3 / 59,8 (era 58,6 / 56,8), campo dei predoni 57,6 / 58,8 (era 56,6 / 57,3).
- «Come si gioca» = vsync acceso, limite di 60, 8 secondi di camminata attorno al punto. Nella base 59–60 con coperto, tramonto, notte, pioggia, temporale, nevicata e bufera. Prima di nebbia e felci, e non rimisurati dopo: centro della foresta morta 57–60; bosco cupo di notte al campo 53–56, con la pioggia al centro 56–57. Nelle altre quattro terre solo da fermi.

| Cosa | Guadagno misurato | Commit |
|---|---|---|
| **Terreno**: altezze, tinta e pesi delle texture preparati al caricamento (`GroundMaps`), luce ambiente sommata dallo shader (`ambient_now`) invece di leggere il cielo | fotogramma 22,1 → 16,3 ms nella base (3D 11,5 → 5,7) | `2766d1c4` |
| **Ombre del sole**: una fascia sola che segue la camera al posto di quattro fino a 60 m; sul telefono atlante a 1024 e fascia stretta a quello che si vede | passaggio delle ombre 5,7 → 3,8 → 2,2 ms (a GPU rallentata: a velocità piena meno, stesso rapporto); la seconda parte vale −2,1 ± 0,7 ms nel bosco cupo | `e039de76`, `bbfab0f5` |
| Terreno fuori dalla mappa delle ombre nelle cinque terre piatte | non misurato da solo | `57e87be4` |
| Minimappa ritagliata al suo riquadro | −0,7 ms | `a13f245b` |
| Banchi di nebbia: mesh stretta attorno alla macchia (`veil.gdshader`) | GPU −0,7 ± 0,3 ms al campo dei predoni, −0,4 ± 0,3 al centro | `9479a46f` |
| Felci a riquadri da 8 m (`TerrainPlants`) invece dei blocchi da 32 di Terrain3D | −0,3 ± 0,5 ms: poco, nel rumore | `f99eee36` |

Per tornare indietro su una cosa sola: `git revert <commit>` (controllato sullo stato unito: nessun conflitto). Due hanno un passo prima: il terreno `2766d1c4` vuole tolte prima le felci `f99eee36`, la fascia unica delle ombre `e039de76` vuole tolto prima `bbfab0f5`. Tutto in un colpo: `git revert -m 2 61a96346`, con conflitti solo in questo documento e nella skill del telefono.

**Perché.** Il telefono è fermo sulla memoria, non sui calcoli. I tre passaggi a risoluzione piena (resa ~1,9 ms, interfaccia ~2,5, copia finale ~2,0) valgono ~6,5 ms e in Godot non si evitano: al resto ne restano ~10. L'interfaccia non disegna niente di grande, il suo costo è rileggere e riscrivere lo schermo. MSAA 2× è gratis. Il regolatore del telefono va a gradini (60, 45, 30): se un punto pesante lo fa scendere, resta giù per un po'.

**Provato e scartato** (non rifarlo senza un motivo nuovo): 3D in un viewport suo (quello che guadagna la resa lo perde l'interfaccia); finestra a risoluzione minore (la copia finale di Godot non sfuma, verrebbe a blocchi); terreno disegnato per primo o per ultimo, a pezzi più piccoli, senza anisotropia; soglia dei livelli di dettaglio più alta; riflessi del cielo tolti da piante e rocce; secondo passaggio di neve e fango sul PG. Personaggi a un livello di dettaglio più basso: −0,4 ms, ma si vede (grembiule dei draugr, cute fra i capelli).

**Resta:**
- **Mai misurati a 60**: scontri (nemici che si muovono), caccia del branco, tumuli e cripte, partite lunghe col telefono caldo.
- **Bosco cupo**: le limature invisibili sono finite. L'unica leva è la risoluzione 3D: 0,55 invece di 0,60 vale −0,5 ± 0,3 ms al campo dei predoni, a vista quasi uguale. Decide l'utente (foto `campo_060`, `campo_055`, `campo_050`).
- Limite FPS di base: oggi 30 (`Settings.get_fps_cap`); con questi numeri può diventare 60. Decide l'utente.
- Prove, registri e foto: `../frostborn-like-builds/android/prove-60fps-20261226/` (fuori da git, `LEGGIMI.md` dentro).

**Per chi aggiunge:**
- Una terra nuova con pareti alte riaccende `cast_shadows` del suo Terrain3D (acceso solo in gola delle rocce e picchi).
- Una texture del suolo sostituita: il suo colore medio lineare sta nelle chiamate `lay(…)` di `terrain_light.gdshader` e in `GROUND_MEAN` di `ground_cover.gd`.
- Cambiata la texture dei banchi di nebbia (`puff_v01`), si rimisurano gli ovali di `veil.gdshader`.
- Piante e sassi ripetuti: MultiMesh a riquadri piccoli (8 m), mai uno grande quanto la mappa. Il contatore dei triangoli di Godot non moltiplica per le istanze quando il modello ha livelli di dettaglio: un MultiMesh pesante non si vede nei numeri.

## Come si misura

- `tools/godot/export_android.sh` → APK di debug in `../frostborn-like-builds/android/` (esclude playground e asset che il gioco non cita).
- Sonda `game/systems/debug/perf_probe.gd` (autoload `PerfProbe`, solo build di debug), lanciata da `bash tools/godot/probe_android.sh [vk|gl]` (skill `prestazioni-telefono`): parte se sul telefono esiste `user://perf_probe` (`adb shell run-as com.example.frostbornlike touch files/perf_probe`; toglierlo con `rm`). Aspetta 8 s, spegne il **vsync**, poi per ogni prova della lista `steps` misura 6 s (dopo 2 s di assestamento) e scrive nel log righe `PERF <prova> fps … gpu … ms`; con un terzo campo nella prova chiede uno screenshot (`PERF screenshot <nome>`). Leggere con `adb logcat -s godot`. Il PG deve stare fermo.
- **Vsync e Swappy spenti nelle misure**: `probe_android.sh` esporta l'APK di misura con `vsync_mode=0` (poi rimette `project.godot`); Swappy dal 2026-12-14 è spento nel progetto. Con Swappy acceso (allora default del progetto) i FPS restano agganciati a 60/30/20 e la GPU rallenta per riempire l'attesa: prove diverse danno tutte 20 FPS e 45 ms. Spegnere il vsync dalla sonda non basta. **Le misure prima di questa correzione (sezioni sotto, salvo l'ultima) sono inaffidabili** nei confronti fra prove vicine.
- **Calore**: lo stesso riferimento passa da 104 a 124 ms nel giro di due minuti; ripetere la prova di riferimento in fondo e misurare a telefono freddo.
- **adb si scollega dopo ogni export**: l'export headless di Godot spegne `adb` quando si chiude (impostazione editor `export/android/shutdown_adb_on_exit`). Dopo l'export: `adb kill-server`, `adb start-server`, `adb wait-for-device`, poi installare.

## Misure (2026-12-14, vsync spento salvo dove detto)

| Prova | Vulkan (Mobile) | OpenGL (Compatibility) |
|---|---|---|
| Com'era (shader completo di Terrain3D) | 9 FPS, GPU 104 ms | 10 FPS |
| Shader `lightweight` di Terrain3D | 21 FPS, GPU 43 ms | 25 FPS |
| `lightweight` + risoluzione 3D 0,85 | 26 FPS | 32 FPS |
| `lightweight` + risoluzione 3D 0,75 | 28 FPS | 32 FPS |
| Senza terreno (riferimento) | 43 FPS, GPU 18 ms | 33 FPS |

Col vsync, spegnendo una cosa alla volta (shader completo): ombre, nebbia, correzione colore, tonemap, particelle, alberi e rocce, PG e HUD pesano poco o nulla; ombre delle nuvole (decal) fino a −20 ms ma misura instabile; opzioni del materiale di Terrain3D (auto shader, dual scaling, macro variation, projection: già spente), tassellazione, `mesh_size`, `mesh_lods`, `vertex_spacing`, ombre proiettate dal terreno: nessun effetto. Terreno grigio (senza texture): 104 → 77 ms in Vulkan, 99 → 39 ms in OpenGL.

## Decisioni

- **Terrain3D resta**: il costo è lo shader, non il plugin; toglierlo vorrebbe dire rifare strumenti di pittura, felci e collisioni senza guadagno.
- **Shader del terreno nostro** `game/world/terrain/terrain_light.gdshader` (dal `lightweight` di Terrain3D): vertex uguale, fragment per le nostre texture (dal 2026-12-18 cinque) con una lettura ciascuna, niente normal map, variazione macro, AO, proiezione; dal 2026-12-26 legge altezze, tinta e pesi da `GroundMaps` e non dalle regioni di Terrain3D. Lo mette `GameMap._ready` sul materiale del terreno di ogni mappa, **su PC e telefono** (l'utente vuole vedere sul PC il gioco come sul telefono); nell'editor resta lo shader completo, che serve per dipingere.
- **Risoluzione 3D a 1440 pixel di larghezza, ingrandita bilineare** (2026-12-14; FSR1 c'è solo nel renderer Forward+: nel Mobile Godot avvisa e torna al bilineare, quindi le misure «con FSR» erano bilineari): `Settings` → `QUALITY_WIDTH` (era `main.gd`), scala = 1440 / larghezza della finestra (fra 0,5 e 1), ricalcolata se la finestra cambia; l'interfaccia resta nativa. Telefono 2412 → 0,6 (da 22 a 40 FPS, tetto del vsync), PC 1920 → 0,75. Su PC e telefono, per lo stesso aspetto. Poi: opzione Qualità/Prestazioni nelle Impostazioni.
- **Swappy spento nel progetto** (2026-12-14, `display/window/frame_pacing/android/enable_frame_pacing=false`): Swappy legge `Engine.max_fps` solo all'avvio, quindi il Limite FPS cambiato a gioco aperto restava a 30 fino al riavvio (provato: 30 → riavvio → 52 FPS). Senza Swappy il limitatore di Godot cambia subito; a 120 Hz 30 e 60 sono multipli esatti del refresh. Si perde l'adattamento automatico (con 60 scelto Swappy scendeva da solo a 30 quando non ce la faceva).
- **Lo shader del terreno legge solo le texture presenti** sui 4 vertici attorno al pixel (−2 ms).
- **APK snello**: si esporta tutto tranne playground e modelli, suoni e icone di `assets/` che nessun file del gioco cita (le esclusioni si ricalcolano a ogni export); 143 → 99 MB. La selezione per dipendenze di Godot è stata scartata: perde in silenzio i `preload` degli script e altre dipendenze (capelli, barba).
- **`.tres` e `.tscn` esportati come testo** (2026-12-16, `editor/export/convert_text_resources_to_binary=false` in `project.godot`): con la conversione in binario di Godot 4.7.2 gli `ItemData` dei vestiti perdevano in silenzio `hides` (`PackedStringArray`; tutte le altre proprietà restavano), quindi sul telefono il corpo si vedeva sotto i capi (petto nudo dal corpetto raider). Verificato caricando il `.res` dall'APK: `hides=[]`, sorgente `["torso", "upperarm"]`. `Array[String]` non è una via: i `.tres` esistenti non si caricano più. Costo: circa 2,8 MB di testo da leggere al caricamento.
- Lo shader `lightweight` così com'è mostrava solo terra: considera sempre acceso l'auto-shader, e nella base il control map ha il bit «auto» ma `auto_shader_enabled` è spento (lo shader completo allora lo ignora); su terreno piano l'auto-shader dà tutta la seconda texture (terra). Nel nostro shader: uniform `auto_shader = false`. Con la correzione lo shader nuovo è uguale a vista al completo (screenshot dal telefono, 2026-12-14).

## Misure shader nuovo (2026-12-14, Vulkan)

- Shader nuovo **45 ms di GPU** contro 118–133 dello shader completo (stesso fotogramma, stessa scena): 20 FPS contro 7–8.
- Normal map spente, luce Lambert senza speculare, terreno che non riceve ombre: nessun guadagno misurabile. Le letture delle texture non sono più il collo di bottiglia.
- Risoluzione 3D: nella prima serie 0,85 → 36 ms (24 FPS); nella seconda, col telefono già caldo da 40 minuti di prove, tutte le risoluzioni (fino a 0,6) restano a 42–45 ms e 20 FPS esatti, e lo stesso riferimento a fine serie sale a 82 ms. Causa trovata: Swappy (vedi «Come si misura»), più il calore.

## Misure senza Swappy (2026-12-14, Vulkan, shader nuovo)

| Prova | GPU | FPS |
|---|---|---|
| Shader nuovo | 44 ms | 20 |
| Senza terreno (né felci) | 20 ms | 41 |
| Terreno a colore fisso | 31 ms | 28 |
| Senza felci | 45 ms | 20 |
| Terreno non fa ombra | 44 ms | 20 |
| Risoluzione 3D 0,75 | 30 ms | 28 |
| Shader completo | 127 ms | 7,5 |
| Shader nuovo ripetuto, dopo il completo | 82 ms | 11 (calore) |

- Il terreno costa ~24 ms: ~13 ms le texture (nuovo contro colore fisso), ~11 ms il resto (luce, ombre ricevute, nebbia per pixel, griglia).
- Il costo segue i pixel: risoluzione 0,75 → −14 ms. Felci e ombre proiettate dal terreno: niente.
- **Senza terreno la scena costa già 20 ms**: per i 60 FPS (16,7 ms) va alleggerito anche il resto, non solo il terreno.
- Lo shader completo scalda il telefono: metterlo per ultimo o non provarlo.

Seconda serie senza Swappy (stessa giornata, riferimento 44 → 45 ms a fine serie):

| Prova | GPU | Risparmio |
|---|---|---|
| Terreno luce Lambert | 43,5 ms | −0,5 |
| Terreno senza normal map | 41,5 ms | −2,5 |
| Terreno senza ombre ricevute | 42,4 ms | −1,6 (ma spariscono le ombre degli alberi sul terreno: no) |
| Terreno con tutte e 3 | 39,2 ms | −5 |
| Ombre del sole spente | 40,9 ms | −3 |
| Nebbia spenta | 43,8 ms | 0 |
| Decal delle nuvole spento | 40,6 ms | −3,4 |

- Nessuna leva sola vale quanto la risoluzione (0,75 → −14 ms). Nel terreno pesa la lettura delle texture (~13 ms): prossimo passo leggere solo le 2 texture che servono al pixel invece di tutte e 3, texture a 512, normal map spente.
- Shader che salta le texture assenti sui 4 vertici (`continue` nel ciclo, nel gioco): 44,6 → 42,8 ms. Senza normal map 41,1; senza normal a risoluzione 0,85 → 33,4 ms (26 FPS), a 0,8 → 30,4 ms (28 FPS). Il fotogramma dura sempre ~5 ms più della GPU misurata. Texture a 512 non fatte: a questa distanza la GPU usa già il mip da 512 o meno.
- Il telefono disegna a 2412×1080 (la finestra di Godot è nativa; 1608×720 è solo la misura logica della UI): ogni passaggio 3D lavora su 2,6 milioni di pixel. È la causa di fondo: il costo segue i pixel.
- Confermato: finestra 2412×1080. Risoluzione 3D (shader nuovo, normal map accese): 1,0 → 22 FPS (41 ms); **0,6 → 41 FPS** (20,5 ms), uguale con FSR; 0,53 → 40 FPS, nessun guadagno in più. A 40 FPS si tocca il tetto del vsync: questo telefono in Vulkan non accetta il vsync spento (avviso «V-Sync mode Disabled is not available») e lo schermo a 120 Hz aggancia a 120/n (60, 40, 30…). Sotto 0,6 il costo vero non si vede. A vista 0,6 è appena più morbido (screenshot `probe/vk-r060*.png`; la differenza con «FSR» era solo impressione: FSR non c'è nel Mobile).

## Verso i 60 FPS (2026-12-14, scala 0,6, senza Swappy)

Tutti i tagli insieme (ombre del sole, ombre su 1 fascia, decal delle nuvole, normal map del terreno, UI nascosta) e poi uno alla volta riacceso. Si guarda il fotogramma: per i 60 serve ≤ 16,7 ms.

| Prova | Fotogramma | FPS |
|---|---|---|
| Gioco com'è | 25,9 ms | 39 |
| Tutto tagliato | 17,5 | 57 |
| Tutto tagliato, scala 0,5 | 16,7 | 60 |
| …tranne ombre del sole | 21,0 (+3,5) | 48 |
| …tranne ombre su 1 fascia | 18,0 (+0,5) | 56 |
| …tranne decal delle nuvole | 21,5 (+4) | 47 |
| …tranne normal map | 19,1 (+1,6) | 52 |
| …tranne UI nascosta | 18,3 (+0,8) | 55 |

- Le due voci grosse: **decal delle nuvole (~4 ms)** e **ombre del sole (~3,5 ms)**. Il fotogramma resta ~5 ms sopra il tempo GPU misurato anche senza UI (causa da capire).
- Prove lente: un passo durava minuti invece di 12 s (timer della sonda rallentati, forse `Engine.time_scale` del fermo immagine; ora i timer della sonda lo ignorano). Il PG era stato spostato durante la serie: valori indicativi.

Dopo i primi tagli (2026-12-14): **ombre delle nuvole disegnate dallo shader del terreno** invece del Decal (`cloud_shadows.gd` passa texture e scorrimento al materiale del terreno; ora scuriscono solo il terreno, non alberi e PG) e **normal map del terreno spente** di default. Gioco 39 → 45–48 FPS (fotogramma 26 → 21–22 ms).

| Prova | Fotogramma | FPS |
|---|---|---|
| Ombre del sole su 1 / 2 / 4 fasce, portata 35 m | 22,1 / 22,2 / 22,3 ms | 45 |
| Ombre del sole spente | 19,8 | 50 |

- Fasce e portata delle ombre non cambiano nulla: costa il passaggio delle ombre in sé (~2,5 ms). Restano come sono (4 fasce, 60 m). **Superato il 2026-12-26**: con meno rumore nelle misure una fascia sola rende (→ «60 FPS»).
- Il fotogramma resta ~5 ms sopra la GPU misurata: sospetto il passaggio finale a risoluzione piena (tonemap **AgX**, il più pesante, più regolazioni di colore) su 2,6 milioni di pixel. Da misurare.
- Le prove lente erano lo **schermo bloccato**: l'export dura ~5 minuti, il telefono si blocca, il gioco parte dietro il blocco e resta in pausa finché lo si sblocca.

Resa colore (2026-12-14, scala 0,6; luce A: tonemap AgX + regolazioni saturazione/contrasto):

| Prova | Fotogramma | GPU | FPS |
|---|---|---|---|
| Gioco (AgX + regolazioni) | 22,6 ms | 17,6 | 44 |
| Filmic | 21,5 | 16,5 | 47 |
| ACES | 21,9 | 16,9 | 46 |
| Lineare | 20,9 | 16,0 | 48 |
| Regolazioni spente | 20,7 | 16,4 | 48 |
| Lineare + regolazioni spente | 19,3 | 14,9 | 52 |
| Ombre del sole spente + scala 0,5 | 17,6 | 12,4 | 57 |

- Il fotogramma è ~5 ms sopra la GPU perché col vsync obbligato (120 Hz) ogni fotogramma aspetta lo scatto successivo: con la GPU a 15–17 ms alcuni fotogrammi prendono 16,7 ms, altri 25. **Per 60 FPS fermi la GPU deve stare intorno ai 12 ms** (oggi 17,6).
- Filmic al posto di AgX: a vista più chiaro e saturo (esposizione e bianco tarati per AgX, da ritarare).
- Restano da capire i ~20 ms della scena senza terreno (alberi, PG, post-processing, particelle): servono per i 60 FPS.

## Qualità grafica (2026-12-14)

Deciso con l'utente (skill `miglioramento-ux-ui`, prototipo di confronto): pochi comandi chiari per il giocatore, gli interruttori fini solo nel debug.
- **Impostazioni → Gioco e grafica** (`Settings`, salvate in `user://settings.cfg`):
  - **Qualità** Bassa / Media / Alta (predefinita Alta). Alta = come oggi (AgX con regolazioni, ombre del sole, 3D a 1440 px). Media = resa colore Filmic, esposizione × `Ambience.FAST_EXPOSURE` per restare vicina ad AgX (misura: −2,7 ms senza regolazioni); **dal 2026-12-21 Media tiene le regolazioni colore** (scelta dell'utente: la luce unica «coperto diffuso» ha bisogno della saturazione bassa anche sul telefono; costo stimato ~1–2 ms dalla tabella sopra, da rimisurare sul telefono). Bassa = come Media, senza ombre del sole (−3,5 ms) e 3D a 1200 px. Le applica `Ambience.apply` (si riapplica a ogni `Settings.changed`).
  - **Risoluzione 3D** 50–100 % a passi del 5 %: spostarla rende la qualità «Personalizzata» (nessun pulsante acceso); scegliere una qualità la riporta al suo valore.
  - **Limite FPS** 30 / 60 (predefinito 30: con Alta il telefono di prova sta fra 40 e 48 e il vsync lo farebbe saltare fra 40 e 60; fermo a 30 è più regolare e scalda meno). `Engine.max_fps`; cambia subito, a gioco aperto.
  - **Antialiasing** sì/no (predefinito sì, chiesto dall'utente per lo sfarfallio dei rami): MSAA 2× sul 3D, che smussa i contorni pieni, e **sul PC anche FXAA** (2026-12-30), che smussa aghi, foglie ed erba: sono ritagli di texture e l'MSAA lì non arriva. La stessa voce li accende e li spegne insieme. Servono tutti e due: distanza da un'immagine perfetta (16 foto a risoluzione doppia, quattro abeti a 1920×1057) 9,4 senza niente, 8,8 col solo MSAA 2×, 8,4 con MSAA 4×, 7,6 col solo FXAA, **6,9 insieme** (SMAA al posto di FXAA: uguale, costa di più); in millisecondi di GPU sul PC 0,07 l'MSAA, 0,04 l'FXAA, 0,12 insieme. Sul telefono resta il solo MSAA, che lì è gratis: FXAA lavora a schermo pieno, dove non c'è margine, e prima si misura (passo «FXAA acceso» di `PerfProbe`). I rametti più sottili di un pixel li allarga lo shader del legno. **Alpha-to-coverage provato e scartato**: porta le fronde nel passaggio dei trasparenti e la sagoma azzurra del PG sparisce dietro la chioma.
  - **Mostra FPS** (predefinito sì nelle build di debug, no in quelle di rilascio, dove si vede solo la riga degli FPS; F3 lo cambia).
- **Menu Cheat → Grafica** (solo debug, non salvato): tempi del fotogramma e della GPU in diretta e un interruttore per ombre del sole, ombre di nuvole, resa colore, regolazioni colore, nebbia e normal map del terreno (chiavi `Ambience.debug_off`). Serve per provare sul telefono senza riesportare.
- Valutato e lasciato fuori: **risoluzione di tutto lo schermo** (interfaccia compresa: < 1 ms di guadagno, scritte sfocate); **preset di debug nel pannello del giocatore** (sostituiti dagli interruttori nel Cheat); ombre su meno fasce (nessun guadagno misurato).

## Riscaldamento degli shader (2026-12-14)

- **Problema**: il primo colpo su un albero, solo la prima volta, dava sul telefono un fotogramma da 121 ms con 7 pipeline preparate al volo, poi ~1,7 s a 52–73 ms (GPU 41–54 ms invece di ~18), e qualche secondo dopo un altro picco da 129 ms con 5 pipeline (la caduta). Godot 4.7 prepara la pipeline di un materiale la prima volta che lo disegna e, finché non è pronta, usa una versione generica più lenta. Sul PC le stesse 7 pipeline arrivano al primo colpo (picco da 57 ms): particelle degli aghi e, solo al colpo vero sul tronco (luce e ombre del posto), altre 5; le particelle create a mano in un punto qualsiasi non le preparano tutte.
- **Correzione**: schermata di caricamento `game/ui/loading/loading_screen.tscn` (`LoadingScreen.cover`, chiamata da `main.gd` all'avvio e a ogni ingresso in una mappa, con `PlayerCamera.snap` prima). Sotto la copertura colpisce copie temporanee di ogni albero e roccia della mappa davanti al PG, una con un colpo normale e una col colpo finale (particelle, caduta, ceppo, rottura), col bus SFX muto e il PG fermo; finisce quando per 1 s non si prepara più nessuna pipeline (massimo 4 s), poi resta finché il gioco non gira fluido (15 fotogrammi di fila sotto i 40 ms, massimo 8 s): sul telefono, dopo l'ultima pipeline richiesta, la GPU restava ~3 s a 45–55 ms mentre Godot le preparava in sottofondo (log del 2026-12-14; dopo, nessun picco in partita). Le copie sono `duplicate` **senza segnali**: con i segnali il colpo finale segnava come tagliato l'albero vero nel salvataggio.
- **Avvio più corto e una barra sola** (2026-12-22, segnalato dall'utente dal telefono): i vestiti si provano addosso a giri, uno per parte del corpo alla volta (`CharacterModel.warm_wear`: 20 capi in quattro giri invece che uno per uno; **tutti, sempre**: serve a non far scattare il primo cambio di vestito, e ogni giro resta visibile finché il riquadro dello Zaino si è ridisegnato due volte); durante il caricamento non c'è il limite di FPS (`Settings.set_hurry`: si contano fotogrammi, e a 30 al secondo si aspettava per niente); dal tocco sul titolo si vede subito la schermata di caricamento, e la sua barra continua nel gioco (`LoadingScreen.carried`) invece di ripartire da zero. Senza grafica, dalla scena pronta al gioco: da 4,1 a 0,4 s. Da misurare sul telefono.
- **Verifica**: nelle build di debug ogni fotogramma oltre 50 ms finisce nel log (`PICCO … ms: pipeline preparate al volo +N, script, fisica, GPU`, da `debug_overlay.gd`; sul telefono `adb logcat -d | grep PICCO`). Sul PC, dopo il riscaldamento, raccolta di albero e roccia senza pipeline nuove; copertura ~2 s all'avvio su PC.
- **Primo scontro** (2026-12-22, `LoadingScreen._warm_fight`): insieme ad alberi e rocce si disegnano avvisi a terra (cerchio, linea, cono), sbuffi normali e luminosi, lo scoppio del bastone (`FireBlast`, dal 2026-12-31), numeri del danno, giro di lama, runa d'oro dei colpi forti e anello di chi è stordito (dal 2026-12-23), armi che il PG ha con sé, gli effetti di colpo dei nemici della mappa (nei tumuli anche di quelli che arrivano dopo: `GameMap.foes_to_come`) e come si vedono colpiti e abbattuti. Una volta per sessione, tranne quello che riguarda i nemici. I pannelli (`HUD.warm_up`) si scaldano prima: aperti spengono il 3D, e gli effetti sotto non si disegnerebbero. Costa 3–5 ms di CPU, poi 1–2; quanto aggiungano le pipeline sulla GPU **è da misurare sul telefono**: partono con le altre, quindi l'attesa fissa (1 s senza pipeline nuove, massimo 4 s) non cambia.
- **Quello che c'è più avanti** (2026-12-24, `GameMap.show_ahead`): nei tumuli e nelle cripte, sotto la schermata, una camera dall'alto prende per tre fotogrammi tutta la discesa: stanze, sala del re, metallo. Coi colpi dei nemici che arrivano dopo ci pensa il primo scontro, come prima. Pipeline preparate mentre si gioca (contate sul disegno, girando tutto il tumulo): Fabbro da 15 a 1, Cacciatore da 9 a 1.
- **Primo colpo e prima morte** (2026-12-25, `Passing.warm`): lampo, corpo che si sgretola e mucchietto si preparavano **sul nemico vero**, che sotto la schermata la camera non vede (chiuso in una stanza, o lontano): la grafica arrivava lo stesso al primo colpo. Ora sono due copie del modello, una per modo, davanti alla camera e via con le altre. Pipeline preparate al volo colpendo e abbattendo un nemico per tipo, contate sul PC: tumulo del Fabbro da 7 a 0, bosco di pini da 14 a 1, bosco cupo da 18 a 6. **Regola**: quello che si riscalda deve stare davanti alla camera; su una cosa nascosta o fuori vista non serve a niente.
- **Anche nelle terre** (2026-12-25, `GameMap.show_ahead`): sotto la schermata un oggetto per ogni aspetto (stessi materiali, stesso formato: 40–80 per terra) si disegna per tre fotogrammi come se fosse già in vista (`extra_cull_margin` al massimo). Serve per quello che sta lontano dall'ingresso: luoghi unici, bauli, fuochi, stendardi, ossa. Pipeline preparate sul disegno girando tutta la mappa, sul PC: bosco cupo da 5–7 a 0, pini da 6 a 0, rupi del ferro da 4 a 0, le altre tre da 1–6 a 0. Il caricamento dura uguale (tre giri alternati prima e dopo: 3,0–3,4 s, bosco cupo 4,8 e 5,0 s).
- **Restano**, sul PC: nel tumulo del Fabbro 2 camminando e 1 quando il re si alza. Da guardare sul telefono con `FRESCO=1` prima di toccarli.
- **Dove si è già stati l'attesa è più corta** (2026-12-24): 250 ms senza pipeline nuove invece di 1 s (`QUIET_AGAIN_MS`), perché di solito sono già tutte pronte.
- Una cosa nuova che compare in gioco (nemico, effetto, oggetto in mano con materiale nuovo) va aggiunta al riscaldamento se il log mostra pipeline al primo uso.

## Scatto al cambio arma (2026-12-16)

- **Problema**: ogni cambio arma dagli slot rapidi dava uno scatto sul telefono (picchi da ~100 ms con GPU a 16 ms: costo di CPU). Sul PC `hold_item` costava 22–47 ms a ogni cambio.
- **Cause**: 1) un cambio emette 3 volte `inventory.changed`/`held_changed` e Zaino, Bottino e Crafting si ridisegnavano anche chiusi (~9 ms a volta); 2) `CharacterModel._add_xray` duplicava i materiali per lo stencil a ogni cambio: quando l'arma di prima spariva, Godot liberava lo shader e lo ricompilava (ascia da guerra e piccone: 22 ms e 7 pipeline a ogni cambio).
- **Correzione**: i tre pannelli si aggiornano solo se visibili e all'apertura; una copia con stencil per materiale, tenuta in `_stencil_copies`. Ora ~2,3 ms a cambio sul PC, nessuna pipeline dopo il primo uso; provato sul telefono dall'utente, niente scatto.
- Resta: 5 pipeline al primo uso dell'ascia da guerra (~25 ms sul PC), da mettere nel riscaldamento se si nota.

## Mappa del mondo (2026-12-17, Vulkan, scala 0,6, vsync spento)
Sonda: `bash tools/godot/probe_android.sh vk world_map` (apre la mappa dopo la schermata di caricamento, misura a tre distanze e da lontano spegne una cosa alla volta; `perf_probe.gd` → `_world_map_steps`).

| Prova (GPU ms) | prima | dopo |
|---|---|---|
| vicina (14 m) | 22,8 | 16,5 |
| media (30 m) | 26,5 | 19,5 |
| lontana (42 m) | 32,4 (27 FPS) | 23,3 (36 FPS) |
| lontana, terreno a colore fisso | 16,3 | 16,3 |
| lontana, pini e rocce spenti (677 → 73 draw call) | 28,4 | 17,7 |
| lontana, nuvole spente | 28,6 | 19,4 |
| lontana, ombre del sole spente | 26,1 | 17,2 |

- **Causa**: lo shader del plastico (`diorama_terrain.gdshader`) leggeva ~22 texture a pixel, sempre tutte e quattro le superfici, con filtro anisotropico: metà del tempo della GPU.
- **Correzione**: legge solo le superfici con peso > 0,01 nel punto (rami con `textureGrad`, derivate calcolate fuori) e filtro `linear_mipmap` senza anisotropico. A vista uguale (confronto sul PC). Da lontano da 27 a 36 FPS, sopra il limite di 30.
- Le draw call (fino a 677) pesano poco sul telefono: `MultiMesh` per pini e rocce non serve per ora. Resto diviso in parti simili (pini e rocce ~5 ms, nuvole ~4, ombre ~6).

### Mappa del mondo cotta (2026-12-25, su PC, **da misurare sul telefono**)
Plastico rifatto (`docs/world.md` → *Plastico*): luce, ombre e colori in una texture sola, boschi in una draw call, niente ombre in gioco. PC, 3216×1440, senza UI:

| Vista | GPU ms prima → dopo | Draw call | Triangoli |
|---|---|---|---|
| vicina (18 m) | 0,84 → 0,26 | 184 → 26 | 318k → 92k |
| media (38 m) | 0,95 → 0,31 | 460 → 59 | 532k → 121k |
| lontana (60 m) | 1,02 → 0,34 | 645 → 61 | 575k → 118k |
| angoli | 0,87–0,94 → 0,28–0,31 | 187–417 → 23–40 | 199–467k → 91–102k |

- Apertura (nascosta dal velo di nebbia): da 186 a ~105 ms.
- Il suolo legge tre texture a pixel (quattro nelle giornate di neve), senza luce né ombre: il tetto che si era misurato sul telefono a «terreno a colore fisso» era −7 ms, le ombre −6. Attesi da lontano 10–12 ms al posto di 23, stima di Claude.
- **Tumuli dei re** (2026-12-27): da 5.480 triangoli l'uno, tutti uguali, a 5,8–8,4 mila, tre draw call l'uno (pietra, arredi, quello che si muove). Accampamento a 38 m: 59 draw call e 131 mila triangoli (prima 59 e 121); da vicino a 14 m 12–17 e 84–100 mila. Le parti trasparenti (nebbia, faville, neve) sono poche e piccole.
- Da guardare sul telefono: la trasparenza sovrapposta dei boschi (~3.900 rettangoli). Se pesa: meno alberi oltre i monti, o sagome più strette nell'atlante.
- Sonda: `world_map` in `perf_probe.gd`, coi passi nuovi (mare di nebbia, boschi, modellini, terreno semplice).

## Base e bosco di pini, una cosa alla volta (2026-12-17, Vulkan, vsync e limite FPS spenti)
Sonda: `bash tools/godot/probe_android.sh vk` (base) o `… vk place_pine_forest` (ci va dalla mappa del mondo); misura dopo la schermata di caricamento, le tre qualità e poi, a qualità Media, una cosa spenta alla volta (`_map_steps`). Rumore ±1 ms, il telefono si scalda (riferimento ripetuto in fondo +1,3 ms).

| Prova (GPU ms, FPS) | Base | Bosco di pini |
|---|---|---|
| Alta | 19,9 (41) | — |
| Media | 17,3 (47) | ~18,5 (~43) |
| Bassa | 12,4 (58) | 13,5 (55) |
| Media, terreno a colore fisso | −3,3 | −5 |
| Media, UI di gioco nascosta | −2,5 | −3,5 |
| Media, ombre del sole spente | −2,3 | −2,4 |
| Media, PG nascosto | −1,1 | ~0 |
| Media, MSAA, nebbia, felci, alberi e rocce, particelle, bordo | nel rumore | nel rumore |
| Media, Zaino aperto | +5,3 (35 FPS) | +4,7 (34 FPS) |
| Media, Crafting / Impostazioni aperti | +5,9 / +4,4 | +4,3 / +2,4 |
| Zaino, anteprima del PG senza MSAA | fotogramma −2 ms | −4 ms |

- Le voci che contano: **terreno**, **interfaccia di gioco** (la minimappa ritaglia in tondo con `clip_children`: passata in più fuori schermo), **ombre del sole**, e i **pannelli aperti**: coprono quasi tutto lo schermo ma sotto si disegnano ancora mondo 3D e HUD, più l'anteprima del PG (SubViewport a risoluzione nativa, MSAA 4×).

## Pannelli aperti e interfaccia (2026-12-17)
- **Pannelli a tutto schermo** (Zaino, Crafting, Impostazioni, Bottino; `hud.gd` → `_update_freeze`): all'apertura una foto dell'ultimo fotogramma va dietro il pannello e il 3D del viewport principale si spegne (`disable_3d`) finché uno resta aperto; il gioco continua. Dal 2026-12-30 la foto è piccola e sfocata e l'HUD sotto non si disegna (→ «HUD Intaglio»). Telefono, qualità Media: Zaino GPU 22,6 → 9,6 ms, Crafting 23,2 → 14,0, Impostazioni 21,7 → 13,7; tutti a 60 FPS (prima 34–36). A vista uguale.
- **Minimappa**: il ritaglio tondo era `clip_children` (passata in più fuori schermo); ora `minimap_mask.gdshader` sul contenuto (centro e raggio in pixel dello schermo). UI nascosta: −2,5 → −1,5 ms. Il disegno coi segni di tutto ciò che si usa (2026-12-24, ~90 segni) costa 0,05–0,13 ms su PC, 15 volte al secondo; le icone uguali si disegnano di fila. Da rimisurare sul telefono.
- **Anteprima del PG nello Zaino**: il SubViewport si ridisegna al massimo 30 volte al secondo (`PREVIEW_HZ`), non a ogni fotogramma.
- Dopo questi passi, base a qualità Media: **54 FPS, GPU 16,8 ms** (Alta 50, Bassa 60). Per i 60 fissi serve GPU ≲ 15 ms: voci rimaste terreno 2,4 ms, ombre del sole 2,2, PG 1,7, interfaccia 1,5.

## HUD Intaglio (2026-12-30, su PC, **da misurare sul telefono**)

Aspetto nuovo di HUD e pannelli (`art/style-guide.md` → «Interfaccia»), con la regola dell'utente: non deve pesare di più. Pesa meno.

Chiamate di disegno della UI, 1608×720 (`tools/godot/ui_look.gd --what=cost,panels`; pannelli con zaino pieno, `--items --fx --wear=raven`; rimisurate il 2026-12-31):

| | Prima | Ora |
|---|---|---|
| HUD nella base | 141 | **34** (GPU 0,013 → 0,008 ms) |
| HUD nello scontro, cinque effetti, un nemico, due raccolte | – | 37 (0,008 ms) |
| Zaino | 225 | 124 |
| Crafting | 307 | 163 |
| Impostazioni | 215 | 70 |
| Eroe | 278 | 117 |
| Saga | 197 | 54 |
| Cheat | 253 | 87 |
| Costruzione | 37 | 36 |

**Perché prima erano tante.** Godot disegna in un colpo le cose di fila che usano la stessa texture e lo stesso materiale. La HUD vecchia cambiava di continuo: ogni icona il suo SVG, ogni riquadro uno `StyleBoxFlat`, un `draw_arc` per anello, il contorno del testo con una texture sua, un materiale per il filo di luce.

**Cosa la tiene leggera** (vale per ogni pezzo nuovo):
- **Un atlante solo** per icone, segni della mappa e pezzi dell'HUD (`ui_icons_atlas.png`, `tools/ui/bake_ui_atlas.gd`), con un punto bianco dentro: anche archi, barre e losanghe pescano da lì.
- **`Ink`**: ogni pezzo raccoglie i suoi tratti e li disegna in un colpo; costa una chiamata, più una per il testo.
- **Testo**: ombra fatta con le stesse lettere (`Ink.write`), non col contorno di Godot, che usa un'altra texture.
- **Mai a ogni fotogramma se non cambia niente**: un pezzo si ridisegna quando cambia il suo valore; minimappa 15 volte al secondo.
- **Pannelli**: cornici da un disegno solo (`ui_kit.svg`, `StyleBoxTexture`); dietro, una foto di 200×90 pixel sfocata **una volta** all'apertura (`frozen_world.gdshader`) e ingrandita, non una sfocatura a ogni fotogramma; l'HUD coperto non si disegna.
- **Terreno della minimappa** scurito e smorzato nello shader che c'era già (`minimap_ground.gdshader`): nessuna passata in più.

**Personaggio dietro gli ostacoli** (velo e contorno al posto della sagoma piena): 0,508–0,519 ms di GPU contro 0,500–0,512 senza niente, a 2412×1080 sul PC. La passata in più è solo il contorno; niente copia della profondità, come prima.

**Resta**: misura sul telefono (prima l'interfaccia valeva 1,5–2,5 ms di GPU, quasi tutti per rileggere e riscrivere lo schermo: lì il guadagno atteso è sulla CPU).

## Sagoma del PG senza copia della profondità (2026-12-17)
- `xray_silhouette.gdshader` leggeva la profondità della scena (`hint_depth_texture`): nel renderer Mobile vuol dire copiare il depth buffer a ogni fotogramma. Ora test di profondità invertito (`depth_test_inverted`) con i vertici avvicinati alla camera di `min_gap` lungo il raggio di vista: stessa forma sullo schermo, piedi nel terreno ancora esclusi. Telefono, Media: GPU 16,1 → 15,2 ms (uguale a sagoma spenta). Confronto a vista sul PC (PG dietro un pino) e dal telefono: uguale.
- Provati e scartati: terreno senza filtro anisotropico (0 ms), luce Lambert sul terreno (0 ms, nel rumore).

## Dove siamo (2026-12-17, sera)
- Base, Media: ~59–60 FPS (GPU 14,7–15,4 ms). Pannelli aperti: 60.
- Bosco di pini, Media: 52–56 FPS (GPU 16,1–17,4). Voci: terreno −3,0 ms, bordo nebbia −2,4, ombre del sole −2,0, UI −2,2.
- Terreno scomposto (base): senza color map, controllo da 1 vertice, 1 texture sola, senza luce: tutto nel rumore (≤0,5 ms). Nessuno spreco da togliere nello shader; il costo è il pixel stesso.
- Ombre scomposte (base): alberi, rocce/oggetti o PG che non proiettano: nel rumore ciascuno. UI scomposta: minimappa, joystick, pulsanti, riquadro debug: ognuno ≤0,5 ms.
- Leva rimasta per il bosco: la nebbia del bordo (5 strati trasparenti sovrapposti, `map_edge.gd`); ridurla cambia un po' l'aspetto → decide l'utente.

## Nebbia del bordo a 2 strati (2026-12-17)
- `map_edge.gd`: strati da 5 (0,4/1,4/2,8/4,8/7,5 m, alfa 0,45) a 2 (0,4 e 4,8 m, alfa 0,65); scelta dell'utente («conta poco, basta che resti l'atmosfera»). Confronto dal telefono: quasi uguale; 1 strato e sfumatura senza texture scartati (si vedono troppo).
- Bosco di pini all'ingresso (PG sul bordo, nebbia su mezzo schermo), Media: 5 strati GPU 17,1 ms (52,6 FPS), 2 strati 15,3 (59), spenta 14,7. Al centro del bosco già 59 FPS anche con 5 strati.
- Serie completa dopo il cambio, bosco all'ingresso: Alta 53,5, Media 55–57, Bassa 60 FPS. Il telefono scalda: tra una serie e l'altra ±1 ms.

## Nebbia ai bordi: un banco solo (2026-12-25)

Al posto dei due strati piani trasparenti: un margine trasparente di 8 m e, oltre, nebbia **opaca** con `render_priority` −1, disegnata prima del terreno (`docs/world.md` → «Nebbia ai bordi»). Il terreno sotto la nebbia piena non arriva allo shader: mezzo schermo di nebbia costa meno del suolo che copre.

GPU del PC, Bosco di pini, PG a 32,5 m, 3216×1440 (mediana di 3 × 150 fotogrammi, stessa scena; `spenta` = si vede il terreno):

| Lato | 2 strati (prima) | Banco | Banco disegnato dopo il terreno | Spenta |
|---|---|---|---|---|
| nord | 0,82 ms | 0,77 | 0,82 | 0,79 |
| est | 0,81 ms | 0,69 | 0,78 | 0,76 |
| sud | 0,84 ms | 0,79 | 0,79 | 0,76 |

- Sul telefono i due strati costavano 0,6–1,2 ms più che spenta: **da rimisurare** con la sonda (`PerfProbe`, righe «bordo»).
- 8 mesh (4 lati × margine e pieno, ~2.000 triangoli per lato), escluse dalla vista quando si è al centro; quote del terreno lette una volta all'ingresso.

## Ombre del sole: niente da guadagnare (2026-12-17)
**Superato il 2026-12-26** (→ «60 FPS»): una fascia sola e atlante a 1024 più che dimezzano il passaggio.
- Bosco all'ingresso, Media: ombre di oggi (60 m, 4 fasce, atlante 4096) 15,5 ms; 40 m 15,9; 40 m e 2 fasce 16,8; atlante 2048 15,7. Nessuna variante aiuta: restano come sono.
- La stessa misura ripetuta a fine serie è salita a 19,0 ms: il telefono scalda e rallenta. Sotto ~1 ms le differenze tra prove non sono affidabili; confrontare solo prove vicine nel tempo e col telefono freddo.

## Scatti: pannelli, primo capo, camminata (2026-12-17)
Misura con la sonda `scatti` (`FRESCO=1 bash tools/godot/probe_android.sh vk scatti`: cancella `shader_cache` e `vulkan` sul telefono, come dopo un'installazione nuova; i salvataggi restano). Conta il fotogramma peggiore e quelli oltre 20 ms dopo ogni azione, con FPS a 60 come nel gioco, e finestre «fermo» di controllo.
- **Foto dei pannelli** (`hud.gd` → `_snapshot`): era `get_image()`, che ferma la GPU per copiare 2412×1080 nella CPU: 36 ms di scatto a ogni apertura (introdotto con la foto dei pannelli). Ora copia GPU→GPU (`RenderingDevice.texture_copy` in un `Texture2DRD`): stessa immagine (confronto pixel per pixel sul PC), apertura 18 ms, nessun fotogramma lento. Senza la foto (3D acceso sotto il pannello) ~55 fotogrammi lenti su 90.
- **Prima apertura dello Zaino** 1079 ms (18 pipeline preparate al volo: pannello e anteprima del PG con MSAA 4×) e **primo capo indossato** 270–311 ms: ora `HUD.warm_up`, una volta per sessione sotto la schermata di caricamento, apre Zaino, Crafting e Impostazioni e prova tutti i capi di `data/items/wear/` sul PG e sulla copia nello Zaino (`CharacterModel.warm_wear`). Dopo: pipeline +0 ovunque, prima apertura 18 ms, capi 18–37 ms.
- **Camminata e chiusura dei pannelli**: nessuna pipeline nuova; 3–11 fotogrammi lenti ogni 2,5 s, come nel controllo da fermi (3–6). È margine di GPU (14,7–15,8 ms su 16,7 di budget, e a 120 Hz un fotogramma in ritardo dura 25 ms), non uno scatto da togliere.
- **Bordo della base** (PG a 26 m): 52,7 FPS, GPU 17,1 ms; nebbia del bordo spenta 15,9 (≈1,2 ms di nebbia su mezzo schermo). Al centro 58,7.

## Scatti: pannelli che leggevano dal disco (2026-12-25, su PC, **da misurare sul telefono**)

| Il gioco resta fermo | Prima | Dopo |
|---|---|---|
| Focolare, a ogni ridisegno | 170–240 ms | circa 6 ms |
| Mappa del mondo, tocco su un tumulo | 771 ms la prima volta, poi circa 90 | 0,7 ms |
| «La forza di…» | 50 ms | 0,1 ms |
| Avvio della partita, senza grafica (media di 4) | 10,6 s | 9,8 s |

- **Causa**: per scrivere un nome o quattro icone si caricava dal disco tutto un re (`EnemyData`: modello, suoni, mosse) o tutto un tumulo (`BarrowData`: stanze e nemici). Nessuno lo teneva, quindi si ricominciava ogni volta.
- **Correzione**: il nome da `Saga.king_name`, i luoghi dal `Catalog`, i materiali del re da `PlaceData.king_loot`. Che dicano le stesse cose dei dati veri lo controlla `test_progression`.
- **Regola**: un pannello non carica nemici, tumuli o mappe per leggerne una riga. Il dato leggero si ripete dove serve e una prova lo tiene uguale.
- **Il resto**: nei primi tre atti giocati dal bot (circa 75 minuti di gioco) nessun caricamento oltre 12 ms fuori dalle schermate; la mappa del mondo si apre in 29–40 ms.
- **Effetti nuovi al primo uso** (finestra, pipeline preparate al volo): capriola, raccolta, livello, neve, passi nella neve e nebbia ai bordi nessuna; arrivo del branco 3–4, primo baule posato 8, mappa del mondo circa 86 la prima volta (130–166 ms, mentre la nebbia copre lo schermo).

## Nebbia del bordo: il costo non è nella texture (2026-12-17)
- Bordo della base (PG a 26 m), Media: nebbia di oggi 16,4–17,2 ms; rumore con mipmap 16,9; rumore 128 px 17,1; entrambi 17,0; nebbia spenta 15,9. Nessuna variante della texture aiuta: il costo è la trasparenza su mezzo schermo, non la lettura del rumore.
- Anche senza nebbia il bordo resta più caro del centro (15,9 contro 15,3): si vede più terreno e più roba.
- Leve rimaste, tutte visibili → decide l'utente: nebbia del bordo diversa (dentro lo shader del terreno, senza strati trasparenti), risoluzione 3D della qualità Media un filo più bassa.

## Tumuli (2026-12-22, su PC, **mai misurati sul telefono**)
Obiettivo per fotogramma, senza HUD: ≤ 110 draw call e ≤ 260.000 primitive nella stanza peggiore. Stesse stanze, stesso seme, kit v02:

| Stanza | Prima (draw / primitive) | Dopo |
|---|---|---|
| Gelido, sala dei pilastri | 181 / 415.180 | 73 / 139.219 |
| Gelido, galleria | 97 / 344.480 | 38 / 130.690 |
| Gelido, corridoio di fuoco | 104 / 163.540 | 36 / 75.924 |
| Gelido, sala del re | 51 / 190.284 | 31 / 111.978 |
| Cacciatore, urne | 128 / 300.438 | 66 / 148.444 |
| Senza Nome, sala dei pilastri (la peggiore di oggi) | non misurata | 77 / 149.320 |

- **CPU per fotogramma col renderer software** (il disegno lo fa la CPU: dice se costa meno, non quanti FPS): Gelido, pilastri 1.798 → 1.294 ms, corridoio di fuoco 1.210 → 878, anticamera (tolta il 2026-12-28) 1.609 → 1.131 (circa -28%).
- **Cosa ha fatto guadagnare**: via le ombre del sole (nei tumuli non si vedevano, ridisegnavano tutto); luce cotta; aria e fasce in un MultiMesh.
- **Vale per tutto il gioco**: ogni nemico portava sempre addosso il lampo del colpo, trasparente, e si disegnava due volte. Ora `enemy.gd` lo mette solo mentre si vede: sala dei pilastri del Senza Nome da 119 a 77 draw call.
- **60 FPS nei tumuli** (Impostazioni, acceso di base): sottoterra il limite passa a 60 e torna quello scelto quando si esce (`Settings.set_underground`). Che il telefono li tenga è da misurare.
- **Forme naturali, fonderia e sala del Fabbro** (2026-12-24, kit v04; 39 stanze di quattro tumuli e tre cripte, senza HUD): 13–63 draw call, 82–168 mila primitive. Più pietre non costano draw call (i pezzi si cuciono in una mesh), solo primitive.
- **Spaccatura, porte sul giorno e ingressi** (2026-12-27, senza HUD). La roccia oltre i muri è una mesh opaca per stanza: 8–35 mila primitive e una o due draw call in più dove prima era nero.

  | Dove | Prima (draw / primitive) | Dopo |
  |---|---|---|
  | Ingresso | 18–19 / 87 mila | 26 / 97–108 mila |
  | Corridoi | 22 / 92 mila | 24–26 / 108–122 mila |
  | Galleria | 29 / 119 mila | 24–28 / 132–146 mila |
  | Catacomba | — | 37 / 167 mila |
  | Sale dei re | — | 16–20 / 118–130 mila |
  | Sala di mezzo, appena scesi (2026-12-28) | — | 56–70 / 167–195 mila |
  | Sala di mezzo, tutte le ali aperte e nessuno ancora caduto (giocando non succede) | — | 59–99 / 217–321 mila |

  La pietra di una stanza è cucita a riquadri (`BarrowRoom._put`, 12 m da nord a sud, nella sala di mezzo anche 20 da ovest a est): il motore salta quelli fuori dall'inquadratura. In una mesh sola la sala arrivava a 460 mila.

  Montare un tumulo costa 37–55 ms in più (`BarrowRift.dig`), sotto la schermata di caricamento. Da misurare sul telefono: la nebbia della spaccatura la fa lo shader, su tutto quello che non è stanza.
  Ingressi delle cripte, visti da fuori: Bosco di pini da 117 / 176 a 98 / 155 mila, Pietraia da 82 / 161 a 93 / 187, Bosco cupo da 135 / 188 a 137 / 185, Gola da 124 / 217 a 98 / 222, Foresta morta da 114 / 191 a 91–105 / 157–170, Picchi da 136 / 220 a 97 / 201; di notte coi fuochi accesi il peggiore è il Bosco cupo, 162 / 221.
- **Il metallo fuso è opaco** (una draw call per stanza, una texture letta tre volte): niente strati trasparenti sovrapposti, la cosa che al telefono costa di più.
- **Grana negli scuri**: due righe in fondo a `barrow_lit` e `barrow_melt`, col rumore che la dissolvenza calcolava già.
- **Camminare lungo i muri** (`player.gd`, `_along`): al massimo sei prove di spostamento ogni 0,12 s, e solo mentre si è contro qualcosa.

## Tumuli: la luce rifatta (2026-12-31, richiesta dell'utente: 60 FPS anche nei dungeon; **da misurare sul telefono**)

**Perché andavano peggio di fuori**, in ordine di peso:
1. uno shader solo e caro per tutto: pietra, terra, ferro, arredi, torce e veli leggevano anche i conti degli altri;
2. disegnato circa due volte per punto: il `discard` dei muri davanti al PG spegneva lo scarto dei pixel coperti, e il pavimento si disegnava prima delle cose che lo coprono;
3. sottoterra il limite passa da 30 a 60 FPS: lo stesso ritardo che fuori non si vede, lì è uno scatto. Per confrontarli davvero, «Limite FPS» a 60 anche fuori;
4. piccole cose rifatte a ogni fotogramma senza motivo: 24 scritture nei materiali, vento, ombre ai piedi, segni del re.

**Cicli a pixel sulla Mali-G68** (malioc, il più alto fra calcolo, varying e texture; un ciclo su tutto lo schermo è circa 0,25 ms):

| Che cosa | Prima | Dopo |
|---|---|---|
| Terra e lastre | 18–19 | 3,0–3,6 |
| Pietra, ferro | 18–19 | 3,5 |
| Arredi, torce, baule | 14–19 | 2,8–3,5 |
| Pozza, ghiaccio (piccole, poche per stanza) | circa 20 | 5,4 |
| Spaccatura | 11,0 | 9,0 (4,7 dove non ci sono lumini né fondo) |
| Cerchio del re e segni scolpiti | 9–10 (luci vere) | circa 2 |

Stima della pietra: da circa 7,7 a 1–1,5 ms, quindi un fotogramma da 10–12 ms contro i 13,3–13,8 di fuori. La mappa delle luci costa solo mentre un fuoco cambia. Conferma: le tre serie qui sotto.

- **Sul filo principale**: i materiali si scrivono solo se cambia qualcosa, la mappa si ricuce su un altro filo (otto bracieri che prendono mentre il re si alza), il vento sotto terra sta fermo (`Wind.hold_still`).
- **Chi cammina** è illuminato da tre luci vere, che la pietra non legge, e stende a terra la sua figura: costa i triangoli del corpo una volta in più, e solo a chi ha un fuoco vicino (`BarrowLight.DIM`). Il PG sono 17 mila triangoli disegnati cinque volte (corpo, neve e fango addosso, sagoma dietro i muri, bordo, ombra): circa 75 mila in ogni stanza. Una guardia 16 mila, un draugr 7 mila, il doppio con l'ombra.
- **Sotto una cripta la terra di sopra è spenta**: Bosco di pini da 161 draw call e 187 mila primitive a 23 e 74 mila, Picchi da 126 e 160 mila a 24 e 72 mila; i nodi che lavorano a ogni fotogramma da 53 a 2.
- **Regola**: chi aggiunge un effetto alla pietra lo pesa prima; sopra i 4 cicli o i 32 registri si cerca un'altra strada (vertice, mappa, texture).

**Quanto pesa ogni stanza** (1447×648, le proporzioni del telefono, senza interfaccia, PG e nemici dentro; il peggiore di tre punti; più combinazioni di tumulo e seme):

| Stanza | Draw call | Primitive (migliaia) |
|---|---|---|
| Sala di mezzo | 46–54 | 173–224 |
| Imboscata, sala delle guardie | 50–82 | 213–266 |
| Enigma, offerte, giare | 50–73 | 147–218 |
| Catacomba, galleria | 37–58 | 181–213 |
| Fonderia | 56 | 211–234 |
| Corridoi (fuoco, trappole, asce) | 34–46 | 157–171 |
| Sala dei pilastri: Cacciatore, Fabbro | 46–67 | 189–283 |
| **Sala dei pilastri: Gelido, Senza Nome** | 62–91 | 237–**339** |
| Sale dei re, accese | 29–40 | 150–169 |
| Cripte: ingresso, stanze, tombe | 24–48 | 120–182 |

- **La più pesante** è la sala dei pilastri degli ultimi due tumuli: da lì si vede davvero anche la sala di mezzo (75–79 mila primitive), e in mezzo ci sono due guardie e un arciere. Lasciata così: i vertici costano poco (stima 0,2 ms per 75 mila) e tagliare toglierebbe la vista. È la **prima da misurare** (`"barrow frost"`); se pesa, si comincia dalle rocce giganti della spaccatura del Gelido (48 mila, `BarrowRift._giants`), non dalle stanze.
- **Tetto da tenere** per una stanza nuova: 110 draw call e 260 mila primitive senza interfaccia.

## Nemici: meno lavoro per il processore (2026-12-31, su PC, **da misurare sul telefono**)

Uno scontro a 60 FPS non è mai stato misurato sul telefono. Quello che si poteva togliere senza che si veda:

- **Chi non è inquadrato si muove a scatti**: oltre 5 m dal bordo dello schermo la clip avanza una volta ogni 10 passi (`Enemy.GLANCE_EVERY`, `UNSEEN`); torna intera un attimo prima di rientrare, quando colpisce, quando cade. In 25 s di giro, scheletri calcolati al secondo: Pietraia 480 → 227, Bosco di pini 360 → 157.
- **La gobba dei draugr è cotta nelle clip** (`bake_enemy_clips.gd`, clip v02): prima un `SkeletonModifier3D` la rifaceva per ognuno a ogni fotogramma. `HunchModifier` resta ai soli signori.
- **Chi fa spazio agli altri** lo ricalcola ogni 6 passi e non guarda chi sta in una stanza che dorme; chi gira attorno a un muro cerca la strada ogni 4 passi, con una prova d'urto riusata invece di una nuova ogni volta.
- **Regola**: quello che un nemico fa a ogni passo si moltiplica per otto. Se il risultato cambia piano, si tiene per qualche passo.

## Tumuli sul telefono (sonda pronta il 2026-12-25, **misure da fare**)
Tre serie, sempre con le stesse stanze (seme 8), da un personaggio nuovo che non tocca il salvataggio. Una terra al posto di un re (`dark_wood`) = la sua cripta.

| Comando (`bash tools/godot/probe_android.sh vk …`) | Cosa dice |
|---|---|
| `"barrow smith nameless"` | quanto dura il caricamento e quanto sta ferma la barra; poi, stanza per stanza, costo vero e foto dal telefono |
| `"barrow_off smith foundry hall catacomb pillar_hall"` | in quelle stanze, una cosa spenta alla volta: qualità, risoluzione, pietra (texture e `discard`), mappa delle luci ridisegnata sempre, aria, metallo, PG e nemici, luci, colori, interfaccia |
| `"barrow frost"` | la stanza più pesante di tutte (la sala dei pilastri del Gelido) insieme alle altre del suo tumulo |
| `"barrow_play smith"` | la discesa come la si gioca, al limite di 60 FPS: cammino, porte che si aprono, segno del re, scontri, re che si alza. Con `FRESCO=1` si vedono gli scatti della prima volta |

- Dopo la prima serie `PRONTO=1` davanti salta l'export (l'APK è lo stesso); lo script scrive la temperatura della batteria all'inizio e alla fine.
- **Obiettivo**: ogni stanza sotto i 15 ms di GPU (60 FPS); nella discesa nessun fotogramma oltre 50 ms.
- **Contate sul PC con l'interfaccia** (1608×720): Fabbro 96–139 draw call e 122–168 mila primitive, la fonderia è la peggiore; cripta del bosco cupo 88–124 e 95–151 mila. **Più di metà delle draw call è l'interfaccia** (82 su 139 nella fonderia), non il tumulo.
- **Da verificare per prima cosa**: dal 2026-12-31 il pavimento non ha più `discard` (materiale suo) e muri e arredi si disegnano dal più vicino. Se «pietra senza discard» guadagna ancora più di 1 ms, si danno due materiali anche ai muri: quello che si dirada solo ai pezzi accanto al PG.

## Terre e pannelli sul telefono (sonda pronta il 2026-12-25, **misure da fare**)
Anche qui da un personaggio nuovo che non tocca il salvataggio, con gli stessi comandi dei tumuli (`PRONTO=1` salta l'export, `FRESCO=1` mostra la prima volta):

| Comando (`bash tools/godot/probe_android.sh vk …`) | Cosa dice |
|---|---|
| `place_dark_wood` (o un'altra terra) | costo vero della terra, una cosa spenta alla volta; per prime pioggia, temporale, nemici e un viandante accanto |
| `"moments dark_wood"` | quello che può scattare, al limite di 60 FPS: pannelli di focolare, Saga ed Eroe, mappa del mondo, tocco sui tumuli, caricamento della terra, cammino, pioggia, temporale, viandante, arrivo del branco |
| `world_map` | la mappa del mondo, una cosa spenta alla volta |

- **Obiettivo**: nessun fotogramma oltre 50 ms nei momenti; nella terra sotto i 15 ms di GPU anche quando piove.
- **Sul PC** (1608×720, il solo limite di FPS dà punte di 31 ms): pannelli, mappa del mondo e tocco sui tumuli 30–31 ms; caricamento del bosco cupo 2,7–3,1 s con la barra ferma al più 0,8 s; pioggia, temporale e viandante 30–42 ms; branco 17 ms.

## Atmosfere, neve e terreno nuovo (2026-12-22, su PC, **mai misurati sul telefono**)
Confronto relativo a qualità Media, 1608×720, mediana GPU di 240 fotogrammi (su PC i numeri assoluti non dicono niente del telefono):

| Prova | Base | Bosco di pini |
|---|---|---|
| Giorno, terreno nuovo / vecchio | 0,276 / 0,271 (+2%) | 0,256 / 0,252 (+2%) |
| Giorno, chiarore del PG acceso / spento | 0,276 / 0,256 (+8%) | 0,256 / 0,240 (+7%) |
| Nevicata, terreno nuovo / vecchio | 0,281 / 0,277 (+1%) | 0,265 / 0,258 (+3%) |
| Bufera (ombre spente) | 0,175 (−36%) | 0,173 (−32%) |

- Per questo il chiarore del PG è **spento di giorno e nella nevicata**: resta di notte.
- Dove la neve copre, lo shader salta le texture del suolo.
- `SnowLay` al caricamento: 41 ms nel bosco, 96 ms nella base.
- Da misurare sul telefono prima di unire a `main`: il bosco è già a 52–56 FPS, il margine è quasi nullo.

## Mondo che reagisce e ambientazione (2026-12-23, su PC, **mai misurati sul telefono**)
Tutto il nuovo acceso / tutto spento, stessa scena, qualità Media, 1608×720, mediana GPU di 160 fotogrammi per 8 giri alternati (`docs/world.md` → «Il mondo che reagisce e l'ambientazione»):

| Terra | Nuovo / prima (ms) | |
|---|---|---|
| Base, coperto | 0,286 / 0,264 | +8% |
| Bosco di pini, coperto | 0,282 / 0,256 | +10% |
| Pietraia, tramonto | 0,296 / 0,268 | +10% |
| Bosco cupo, notte | 0,292 / 0,270 | +8% |
| Gola, tramonto | 0,313 / 0,303 | +3% |
| Foresta morta, nevicata | 0,266 / 0,236 | +13% |
| Picchi, nevicata | 0,255 / 0,238 | +7% |
| Picchi, bufera (ombre spente) | 0,206 / 0,177 | +16% |

- **Dove va**: manto a terra 6–7% (quasi tutto l'erba comune; erica, fiori, sassi e rametti niente), lame di luce 2%, banchi di nebbia 2–3% (la quota del suolo si legge nei vertici, mai la profondità; la mappa delle altezze costa 5,5 ms di letture al caricamento; diradarli attorno ai tronchi è una lettura in più per pixel di nebbia: +0,003 ms sul PC, dentro lo scarto, e 1,4 ms al caricamento), terreno 0–3% (una lettura in più per le impronte, solo con la neve). Rupi nuove appena meno care delle vecchie, luoghi 0–4% quando sono inquadrati. Circa 45 draw call in più.
- **Che cosa ha fatto guadagnare**: metà dei fili d'erba, più larghi (a vista uguale). Provati e inutili: luce per vertice sull'erba, erba senza ombre ricevute.
- **Qualità Bassa**: metà erba, niente lame di luce né banchi di nebbia. Il totale è meno della metà di Media (Bosco di pini 0,131 ms).
- **Se il telefono non regge**, in quest'ordine: `GroundCover` a metà anche a Media (`_thin`), `shafts = 0` nelle zone boscose, `mist = 0`.
- Da misurare sul telefono prima di unire a `main`: il bosco era già a 52–56 FPS.

## Texture dei vestiti compresse (2026-12-25, su PC, **telefono da misurare**)

Esploratore, signore dei lupi e veterano avevano 45 texture intere nella memoria della scheda grafica: quattro volte lo spazio di quelle compresse.

- **Causa**: Godot comprime da sé la texture di un modello solo quando l'editor la vede in 3D (`detect_3d`). `finish_wear.py` importa da riga di comando, quindi restava intera finché qualcuno non apriva il capo nell'editor (corvo e battitore sì, questi tre no). Nessun avviso.
- **Correzione**: `compress` in `finish_wear.py`, fra i due import; gli stessi valori sui tre outfit.
- **Memoria delle texture, appena entrati nella base**: 511 → 363 MB. Il guadagno c'è sempre: i vestiti stanno in memoria anche se nessuno li porta.
- **Aspetto**, dallo stesso punto e nella stessa posa: nel formato del telefono (ETC2) la luminosità cambia al massimo dello 0,3%, da vicino resta qualche puntino colorato sulla maglia di ferro. Su PC (S3TC) escono più scuri dell'1–3%: da riga di comando Godot comprime senza scheda grafica, con un metodo meno preciso (errore medio 3,7–4,5 su 255 contro 1,4–2,7). «Reimporta» dall'editor li rifà con la scheda grafica; sul telefono non cambia niente.
- **Restano intere**: le icone (apposta), stendardi e maschere piccole (12 file, circa 6 MB).
- **Gente e funghi** (stesso giorno): stesso difetto sulla pelle dei cinque abitanti e sui due funghi. In più ogni abitante si portava una copia degli occhi del protagonista: ora i loro `.glb` leggono il suo file (`tools/glb_share_image.py`). In tutto 52 MB in meno; con tutto dentro, nella base, 358 MB. Teste da vicino uguali (differenza media 0,2 su 255).
- **Perché non ricapiti**: `test_textures.gd` (`TEXTURES ok`) cade se la texture di un modello è rimasta intera, e dice quale.

## Da decidere

- **Ombre delle nuvole su tutto, da ricontrollare** (rinuncia del 2026-12-14): oggi le disegna lo shader del terreno, quindi scuriscono **solo il terreno**; alberi, rocce, case e PG restano in piena luce mentre l'ombra ci passa sotto. Prima erano un `Decal` che scuriva tutto, tolto perché costava ~4 ms sul telefono (ridisegna il terreno una seconda volta). Da riprovare quando il resto è più leggero (obiettivo 60 FPS raggiunto con margine, o qualità Alta su telefoni più forti): rimettere il Decal solo con Qualità Alta, oppure ombre di nuvole anche negli shader del vento (`wind_sway.gdshaderinc`, alberi) e del PG leggendo la stessa `cloud_map` (costo per pixel solo dove c'è l'oggetto, niente secondo passaggio). La versione Decal è nel commit `7ba017f` (`git show 7ba017f:game/world/ambience/cloud_shadows.gd`). Misurare col menu Cheat → Grafica e la sonda prima di decidere.

- **Vulkan o OpenGL (Compatibility)**: OpenGL rende ~15% in più con lo shader leggero ma schiarisce i colori (luce da ritarare). Da rimisurare con lo shader nostro.
- ~~**Risoluzione 3D** (`scaling_3d_scale`) sotto 1 sul telefono: 0,85 è il primo candidato.~~ Decisa: 1440 px di larghezza (vedi Decisioni).
- **Normal map del terreno** accese o spente.
- **Texture del terreno a 512** invece di 1024 (meno banda; con la camera a 14 m si vede poco).
- **ASTC invece di ETC2**: oggi l'APK ha solo texture ETC2.
- **Vestiti caricati solo quando servono**: le texture dei sette outfit occupano circa 92 MB (PC, 2026-12-25) anche se se ne porta uno. Da pesare contro lo scatto al primo capo indossato.
- Esposizione di Media e Bassa (`FAST_EXPOSURE`) ritarata a vista sul telefono; costo dell'antialiasing.

## Piano

1. ~~Shader del terreno nostro: misura e confronto a vista~~ (fatto il 2026-12-14: 8 → 20 FPS, a vista uguale).
2. Texture del terreno a 512, rimisura.
3. Scelta Vulkan / OpenGL e risoluzione 3D sul telefono.
4. ~~Verso i 60 FPS~~ (fatto il 2026-12-26 → «60 FPS»); restano scontri affollati, caccia del branco, tumuli.
5. Prova lunga (10+ minuti) per il calore.

## Crash del filo dell'audio

(2026-12-22) Nelle prove accelerate Godot 4.7.2 ogni tanto si chiude (segnale 11, o «malloc(): corrupted»). Causa trovata e riprodotta anche in un progetto vuoto, senza codice nostro: è un difetto del motore, in `AudioServer::_mix_step`.

- **Cosa succede**: quando cambia il volume di un suono che sta suonando, il motore ne butta la copia vecchia dopo uno o due fotogrammi, senza sapere se il filo dell'audio la sta ancora copiando. Serve che quel filo resti fermo **proprio in quel punto** per più di un fotogramma.
- **Perché nelle prove**: accelerate, un fotogramma dura circa 1 ms, quindi basta una pausa qualunque del processore. In più l'audio va a tempo vero mentre il gioco corre: i suoni si accavallano (15 guaiti insieme) e le occasioni si moltiplicano.
- **A velocità vera** serve una pausa di oltre 17–33 ms a 60 fotogrammi al secondo, 33–67 a 30. Provocandole apposta su 40 suoni: con pause di 10 ms mai, con 40 ms a 60 fotogrammi sì, con 40 ms a 30 fotogrammi no, con 80 sì.
- **Cosa facciamo noi**: meno cambi di volume. `SoundKeeper` (autoload, `game/systems/audio/sound_keeper.gd`) fa aggiornare i suoni 3D 10 volte al secondo invece di 60, da solo, per ogni `AudioStreamPlayer3D`. Musica, vento, battito e musica del re scrivono il volume solo quando cambia di almeno 0,1 dB (`SoundKeeper.slide`): prima la musica lo riscriveva a ogni fotogramma, sempre, anche ferma.
- **Regola**: niente `volume_db` / `volume_linear` scritto a ogni fotogramma né in un tween su un `AudioStreamPlayer` (in 2D ogni scrittura è uno scambio, anche dello stesso valore); si usa `SoundKeeper.slide`. Sui suoni 3D e sui bus si può.
- **Quanto aiuta: non dimostrato.** I cambi di volume sono molti meno (misurato nella prova), ma nel gioco accelerato, con pause provocate di 8 ms, le cadute non sono calate: 2 su 40 prima, 4 su 40 dopo; numeri troppo piccoli per dire altro. A velocità vera col codice di prima: 0 su 12 partite da 12 s, con 2.197 pause provocate da 40 ms. Il difetto resta nel motore: da qui si riducono le occasioni, non si toglie.
- Prova: `test_sound_keeper.gd` (il comportamento dei suoni, non il crash).

## Gioco piantato da un raggio guasto

(2026-12-27) In una partita del giocatore automatico il gioco si è fermato uscendo di casa: un core al 100%, nessun errore, nessun crash. È un difetto di Godot 4.7.2, riprodotto in un progetto vuoto.

- **Cosa succede**: un raggio con dentro un numero che non esiste (NaN) lanciato contro una griglia di altezze (`HeightMapShape3D`, il terreno) non finisce mai. Con un punto lontanissimo o infinito invece finisce.
- **Chi lo lancia**: il motore, da solo. A ogni passo della fisica cerca quale corpo 3D sta sotto il puntatore, per i segnali `input_event` e `mouse_entered` dei corpi: il gioco non li usa mai (un tocco su un nemico si risolve sullo schermo, in `Targeting`).
- **Cosa facciamo noi**: ricerca spenta (`physics/common/enable_object_picking=false` in `project.godot`), anche una ricerca in meno a ogni passo. Chi un giorno vuole un corpo 3D da toccare la riaccende sul suo `Viewport` (`physics_object_picking`).
- **Da dove venga il NaN non si sa ancora**: posizione del PG o della camera, che gli va dietro. Visto di sicuro una volta sola, in una partita accelerata. `play_bot.gd` adesso controlla tutte e due a ogni passo: se succede scrive «POSIZIONE GUASTA» coi valori ed esce col codice 3.
- Prova: `test_screens.gd` controlla che la ricerca resti spenta.

## Pioggia (2026-12-25, su PC, **da misurare sul telefono**)

Bosco di pini, 3216×1440, tre punti, due giri, tempi di GPU: coperto 0,79–0,88 ms, **pioggia 0,85–0,92 (+7%)**, temporale 0,75–0,82 (niente ombre del sole), bufera 0,69–0,76. CPU uguale.

- Gocce e schizzi: due draw call, 1.360 mesh da pochi triangoli mosse nei vertici, niente simulazione. Seguono la camera.
- Pozze e riflessi: nello shader del terreno, dalle mappe che legge già; con `rain_amount` a 0 si saltano.
- Lampo: cambia solo luce ambiente, nebbia e tinta dell'aria; niente luce nuova né ombre.
- Se sul telefono pesa: prima le pozze (sono a tutto schermo), poi il numero di gocce (`Rain.DROPS`).

## Avvisi a terra «Crepe» (2026-12-31, **da misurare sul telefono**)

La terra che si crepa al posto dei cerchi pieni (`docs/combat.md` → «Schianti»): un disegno trasparente per avviso, come prima.

- **In più rispetto a prima**: una lettura di texture (512×512 senza compressione, 1,3 MB con le mipmap, una sola per tutti) e una decina di conti; niente cicli, niente profondità letta, niente luci. La compressione del telefono sfocherebbe le distanze, e le crepe diventerebbero a scalini.
- **In meno**: il cono disegna solo la metà davanti a chi colpisce, prima un quadrato intero attorno a lui.
- Il costo è nei pixel coperti: il caso peggiore è un capo che schianta addosso alla camera con qualcosa che resta a terra. La sonda lo misura con `place_<terra>` → «quattro avvisi a terra» (due cerchi, una carica, un ventaglio insieme).
- **Se pesa**: prima via la seconda trama (le fessure), poi il chiarore sui fianchi delle crepe; il bordo e l'apertura restano, sono quelli che si leggono.
- La trama e lo shader si scaldano sotto la schermata di caricamento, con gli altri effetti dello scontro.

## Alberi nuovi (2026-12-30, su PC, **da misurare sul telefono**)

L'abete (`tools/trees/README.md`) contro il pino che ha sostituito: 40 alberi in campo, 3216×1440, MSAA 2×, RTX 5070, millisecondi di GPU (`bash tools/trees/shots/shots.sh cost <cartella>`), media di due giri all'asciutto e tre con la neve. Fra un giro e l'altro lo stesso albero varia fino a 0,08: si confrontano solo numeri dello stesso giro.

| | Pino | Abete a | Abete b | Abete c | Scena senza alberi |
|---|---|---|---|---|---|
| Triangoli | 977 | 4.204 | 4.451 | 3.307 | — |
| Asciutto | 1,48 | 1,45 | 1,40 | 1,38 | 0,55 |
| Neve 0,7 | 1,67 | 1,66 | 1,60 | 1,59 | 0,58 |
| Tremolio, aria calma | 5,6 | 3,3 | 3,0 | 4,2 | |
| Tremolio, raffica | 8,0 | 4,6 | 3,8 | 6,1 | |

**Le altre specie** (stessa prova, asciutto; ogni riga ha il suo giro, quindi si legge contro l'abete di quel giro, tolta la scena vuota):

| Specie | Triangoli | Costo rispetto all'abete |
|---|---|---|
| Vecchio abete coi licheni | 3.776–4.788 | 1,03–1,13 |
| Betulla viva · secca · spezzata | 3.255–4.289 · 1.840–2.227 · 740–1.086 | 0,82–1,11 · 0,18–0,20 · 0,08–0,11 |
| Pino silvestre · piegato vivo · piegato secco | 3.856–3.928 · 3.188–3.360 · 1.701–1.910 | 0,59–0,67 · 0,53–0,57 · 0,20 |
| Abete incrostato di neve, vivo · spezzato | 2.240–3.316 · 860–1.076 | 0,52–0,79 · 0,13 |
| Quercia viva · spoglia | 5.488 · 4.460 | 1,36 · 0,52 |
| Abete secco · spezzato | 2.565–2.665 · 867–1.328 | 0,24 · 0,14 |
| Tronchi a terra · sradicati | 758–1.039 · 3.416–3.657 | 0,10 · 0,28 |
| Carbonizzati | 1.506–1.772 | 0,72–0,75 del vecchio pino di cenere (scena compresa) |

- **Dove si risparmia e dove no**: senza chioma un albero costa pochissimo, qualunque sia la forma; la quercia è la più cara, ma ce n'è una sola per visita nel Bosco cupo. Il vecchio pino caduto (luogo memorabile) è passato da 2.518 a 9.204 triangoli e costa 0,01 ms in più sul PC (quattro insieme 0,10 ms, erano 0,06): ce n'è uno per mappa, da guardare sul telefono.
- **Quattro volte i triangoli, stesso costo**: all'asciutto dal 3 all'11% in meno (tolta la scena), con la neve pari entro lo scarto fra i giri. La spiegazione più probabile (non misurata da sola) è che pesino i pixel ritagliati e sovrapposti, non la geometria, e le fronde sono ritagliate strette sulla sagoma degli aghi.
- **La neve non si calcola nel passaggio delle ombre** (`IN_SHADOW_PASS`): circa 0,05 ms in meno su 40 abeti, vicino allo scarto fra i giri. Se sul telefono pesa ancora, si toglie per prima la luce sul fianco dei cuscini (`up_light`, una lettura in meno).
- **Neve a cuscini sulle foglie di tutte le altre piante** (`wind_sway_cutout.gdshader`): nel Bosco cupo, scena intera, da 0,77 a 0,79 e da 0,82 a 0,84 ms con la neve; all'asciutto niente. I conti che cambiano piano stanno nei vertici: tutti nei pixel costavano 0,09.
- **Tremolio** = quanto cambia un pixel da un fotogramma all'altro oltre al movimento: meno 23–52%.
- **Punto stretto da misurare**: Bosco cupo, asciutto e con la neve.

## Caricare le mappe ai passaggi

(2026-12-24, scelta dell'utente: caricamenti fra una zona e l'altra, primo caricamento leggero; PC, in finestra. Cosa si vede: `docs/world.md` → «Caricamenti ai passaggi»)

| | Prima | Dopo |
|---|---|---|
| Primo caricamento, dal tocco sul titolo | 8,3 s | 5,5–6,0 s, 80 MB in meno |
| Un luogo nuovo, la prima volta | 1,9–2,0 s | 2,3–3,5 s |
| Un luogo già visto | 1,9–2,0 s | 1,2 s |
| Cripta, prima discesa | 1,4 s, di cui 0,56 fermi sul nero | 2,7 s con la schermata |
| Cripta, dopo | — | 0,9 s |
| Tumulo senza fondo, ogni piano | 1,9 s | 1,0–1,1 s |

- **Come**: la schermata sale (`LoadingScreen.raise`), si aspettano due fotogrammi perché si veda, poi si carica **una dipendenza della mappa a fotogramma** sul filo principale, con la barra che cammina; poi `cover` come prima. Il primo tumulo della sessione ha un pezzo solo da circa 1 s (il codice dei tumuli col suo kit): la barra lì sta ferma.
- **Niente fili**: è il difetto qui sotto. A caricare una mappa sul filo principale non ci si ferma mai, e sotto una schermata ferma non si nota.
- **Il titolo** carica sul suo filo `main.tscn` **e** la mappa del luogo salvato (`PlaceData.of_save`).

## Avvio fermo sulla barra

(2026-12-23) Dal titolo, ogni tanto, «Continua» o «Nuova partita» restavano per sempre sulla schermata di caricamento. C'era già in v0.3.0; l'ha fatto vedere `test_title`, che cadeva per tempo scaduto.

- **Causa**: un difetto di Godot 4.7.2 (c'è anche nel ramo di sviluppo). Con `ResourceLoader.load_threaded_request` ogni `preload` dentro uno script diventa un lavoro a parte, che di solito fa lo stesso filo. Se lo prende un altro, quello deve compilare lo script della scena e aspetta il lucchetto degli script, che è del primo; il primo aspetta la scena. Nessuno dei due va più avanti.
- **Quanto capita**: più il filo principale interroga il caricamento, più spesso. Nelle prove, senza limite di fotogrammi, 1 avvio su 5; a 60 fotogrammi al secondo 2 su 180, a 30 nessuno su 40, su PC. Sul telefono non misurato.
- **Correzione**: `title_screen.gd` carica il gioco su un `Thread` suo: i `preload` restano su quel filo. Il filo però tiene il lucchetto degli script per tutta la compilazione di `main.gd` (secondi: dentro c'è la mappa della base) e intanto può aver bisogno del filo principale: una ventina di fotogrammi per `terrain_assets.tres`, o una risorsa che il principale sta caricando. Se in quel momento il principale carica qualcosa con uno script nuovo, si fermano tutti e due. Per questo il filo parte dal primo `_process`, quando i sistemi hanno finito con la partita letta, chiamate differite comprese (partite costruite apposta, con un'impresa da premiare: prima ferme 18 volte su 18, ora mai). Nelle condizioni peggiori 120 avvii su 120 («Nuova partita» e «Continua»), prima 32 su 38; stessi tempi. Anche col contenuto dell'APK, aperto su PC coi file mai letti prima: 21 su 21. La barra conta i pezzi di `main.tscn` già pronti. Chiudere il gioco a metà caricamento va come prima.
- **Regola**: niente `load_threaded_request` per scene con script che contengono altre scene; si usa un `Thread` con `ResourceLoader.load`, e `wait_to_finish` solo quando `is_alive` è falso (il filo può aver bisogno di un fotogramma del gioco per finire). Mentre il filo lavora, il filo principale non carica risorse che portano script nuovi (es. i pezzi della base in `data/build/`).
