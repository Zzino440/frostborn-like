---
name: prestazioni-telefono
description: Prova il gioco sul telefono Android collegato e ne misura le prestazioni - esporta l'APK di debug snello, lo installa via adb, attiva la sonda PerfProbe che spegne una cosa alla volta e scrive tempi di GPU e CPU nel log, salva screenshot dal telefono per il confronto a vista, poi si corregge la causa e si rimisura. Usala quando l'utente dice "provalo sul telefono", "fammi l'APK", "installalo sul cellulare", "va a pochi FPS", "scatta sul telefono", "quanto pesa l'APK", "Vulkan o OpenGL?", "arriviamo a 30/60 FPS", "ottimizza per mobile", anche senza nominare la skill.
---

# prestazioni-telefono

Dalla scena del progetto alle misure sul telefono vero, e dalla misura alla causa. Diario di misure e decisioni: `docs/optimization.md` (leggilo prima, aggiornalo alla fine).

## 1. Cosa serve (già installato il 2026-12-14)
- Template di export 4.7.2 (Android arm64) in `%APPDATA%\Godot\export_templates\4.7.2.stable`.
- JDK 17 `C:\Users\Zzino\.jdks\temurin-17.0.21.1` e Android SDK in `%LOCALAPPDATA%\Android\Sdk` (platform-tools, build-tools 35.0.1, platforms android-35), già nelle impostazioni dell'editor. Il vecchio `sdkmanager` ora rimanda a `cmdline-tools\latest\bin\android.exe sdk install <pacchetto>/<versione>` (barra, non punto e virgola).
- Preset `Android` in `export_presets.cfg` (fuori da git): solo arm64, keystore di debug dell'editor, pacchetto `com.example.frostbornlike`.
- Telefono: OPPO Reno10 5G, Mali-G68, debug USB attivo, autorizzazione "consenti sempre" per il PC.

## 2. APK e installazione
- `bash tools/godot/export_android.sh [percorso.apk]` → APK di debug (default `../frostborn-like-builds/android/frostborn-like.apk`). Esporta tutto tranne `playground/` e i modelli, suoni e icone di `assets/` che nessun file del gioco cita: le esclusioni si ricalcolano a ogni export e scrivono `exclude_filter` nel preset. Non passare alla selezione per dipendenze di Godot: perde in silenzio i `preload` degli script e altre dipendenze.
- Installare: `"$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe" install -r <apk>`; avviare: `adb shell monkey -p com.example.frostbornlike -c android.intent.category.LAUNCHER 1`; log del gioco: `adb logcat -s godot`; screenshot: `adb exec-out screencap -p > file.png` (poi `Read` per vederlo).

## 3. Misurare
1. Scegli le prove nella lista `steps` di `game/systems/debug/perf_probe.gd`: ogni prova è `[nome, func(on): …]` (on = true applica, false ripristina); un terzo campo `"nome_corto"` chiede uno screenshot. Metti una prova di riferimento all'inizio e la stessa in fondo (il telefono si scalda: 104 → 124 ms in due minuti).
2. `bash tools/godot/probe_android.sh vk` (renderer del progetto) oppure `gl` (variante Compatibility/OpenGL: cambia `project.godot` solo per l'export e lo rimette). Lancialo in background (3-5 minuti). Fa tutto: export, riavvio di adb, installazione, sonda, screenshot in `../frostborn-like-builds/android/probe/`, righe `PERF`, e alla fine toglie il file che attiva la sonda.
3. Leggi: `gpu` ms = lavoro della GPU per fotogramma (in OpenGL non è misurato: guarda `frame`), `cpu` ms = invio dei comandi, `draw`/`prim` dicono se una modifica è stata davvero applicata. Obiettivo: GPU < ~31 ms per 30 FPS, < ~15 ms per 60.
4. Mostra all'utente gli screenshot prima/dopo dello stesso punto e chiedi l'ok a vista prima di tenere una rinuncia di qualità.

## 4. Metodo
- Prima la causa, poi la correzione: spegni una cosa alla volta (o riaccendi una alla volta partendo da tutto spento), poi correggi la voce più pesante e rimisura.
- `probe_android.sh` esporta l'APK di misura senza vsync (Swappy, il frame pacing di Android, è spento nel progetto dal 2026-12-14), poi rimette `project.godot`: con uno dei due acceso i tempi si agganciano a 16,7 / 33,3 / 50 ms e prove diverse sembrano uguali.
- Una scelta che cambia l'aspetto va confermata dall'utente con lo screenshot dal telefono, non dal PC.
- Annota in `docs/optimization.md` misure (con data, renderer, vsync), decisioni e cosa resta da provare.

## Problemi noti
- **Mappa del mondo**: `bash tools/godot/probe_android.sh vk world_map` scrive `world_map` nel file della sonda e misura il plastico invece della mappa di gioco. Scrivere il file con `adb shell "run-as <pacchetto> sh -c '… > files/perf_probe'"` tutto in una stringa: con gli argomenti separati la redirezione la fa la shell di adb, senza permessi (`can't create files/perf_probe`), e il gioco parte senza sonda.
- **Misure prese durante la schermata di caricamento** (numeri peggiori del vero): sotto la schermata Godot riscalda gli shader e la GPU va lenta apposta. La sonda aspetta che il nodo `LoadingScreen` sia nascosto, poi 3 s di assestamento (dal 2026-12-17; prima erano 8 s fissi). Ogni misura, anche a mano o dopo un cambio di mappa (mappa del mondo, zona), si prende solo a schermata di caricamento chiusa.
- **Calo solo la prima volta** (primo colpo, primo effetto, primo oggetto): sono pipeline degli shader preparate al volo. Il log di debug lo dice: `adb logcat -d | grep PICCO` → `pipeline preparate al volo +N`. Si risolve aggiungendo la cosa al riscaldamento sotto la schermata di caricamento (`game/ui/loading/loading_screen.gd`, `docs/optimization.md` → «Riscaldamento degli shader»). Prima riprodurlo sul PC con lo stesso contatore (`RenderingServer.get_rendering_info(RENDERING_INFO_PIPELINE_COMPILATIONS_*)`): l'APK serve solo per la conferma.
- **Sul telefono il corpo si vede sotto i vestiti** (o un'altra proprietà di dati è vuota solo nell'APK): la conversione dei `.tres` in binario all'export perdeva `ItemData.hides`. Ora `project.godot` ha `editor/export/convert_text_resources_to_binary=false`: non toglierlo. Per controllare un dato nell'APK: `unzip -p <apk> assets/data/items/wear/<id>.tres | grep hides`. Per un dubbio simile, carica in Godot headless il file estratto dall'APK e stampa la proprietà, invece di indovinare dal rendering.
- **FSR non esiste nel renderer Mobile**: `scaling_3d_mode = FSR` dà l'avviso «FSR1 3D scaling is only available when using the Forward+ renderer» e resta bilineare. Leggere gli avvisi nel log prima di confrontare due modi.
- **Prove lentissime o ferme** (minuti per passo, oppure nessuna riga dopo `PERF inizio`): il telefono si è bloccato durante l'export (~5 minuti) e il gioco è partito dietro il blocco schermo, in pausa. Tenere il telefono sbloccato (o sbloccarlo appena parte il gioco). I timer della sonda ignorano anche `Engine.time_scale` (il fermo immagine lo abbassa).
- **Tetto a 40 FPS (120/n)**: in Vulkan il telefono di prova non spegne il vsync (avviso «V-Sync mode Disabled is not available») e lo schermo è a 120 Hz: oltre 40 FPS la misura si aggancia a 60/40. Un valore a 40 FPS esatti vuol dire «costo vero ≤ 25 ms», non quanto.
- **Lo script finisce prima di `PERF fine`**: una riga stampata dalla sonda iniziava con «PERF fine…» («PERF finestra») e lo script la prendeva per la fine (corretto: ora «PERF risoluzione»). Nessuna riga della sonda deve iniziare con «PERF fine» se non l'ultima. Se ricapita, la sonda continua sul telefono. Leggere le righe con `adb logcat -d -s godot:V | grep PERF` finché compare `PERF fine`, poi togliere il file `files/perf_probe` a mano.
- **Telefono caldo = numeri falsi**: dopo 30-40 minuti di prove lo stesso riferimento passa da 45 a 82 ms e tutte le varianti sembrano uguali (20 FPS esatti). Fare poche prove per serie, le importanti all'inizio, e lasciar raffreddare il telefono (10 minuti, schermo spento, meglio non in carica) tra una serie e l'altra.
- **FPS agganciati a 60/30/20 e prove tutte uguali** (20 FPS, 45 ms) anche con il vsync spento dalla sonda: era Swappy (`display/window/frame_pacing/android/enable_frame_pacing`, acceso di default), che fa anche rallentare la GPU. Ora è spento nel progetto (`project.godot`); se i numeri tornano identici fra prove diverse, controlla che nessuno l'abbia riacceso. Swappy legge anche il limite FPS solo all'avvio.
- Lo shader completo del terreno scalda il telefono in pochi secondi (127 ms di GPU): le prove dopo risultano gonfiate. Mettilo per ultimo.
- **adb "scompare" o diventa `unauthorized` dopo ogni export**: l'export headless di Godot spegne adb quando si chiude (`export/android/shutdown_adb_on_exit`). `probe_android.sh` fa già `kill-server`, `start-server`, `wait-for-device`. Se resta `unauthorized`: sul telefono accettare "Consenti debug USB" con "Consenti sempre".
- **Nel log dell'export**: `Nonexistent function 'get_version'` (plugin di export di Terrain3D) e "DLL di Terrain3D bloccata" con l'editor aperto non impediscono l'APK; l'APK contiene `libterrain.android.debug.arm64.so` (verificabile con `unzip -l`).
- **Shader che non compila sul telefono** (terreno invisibile, nel log `SHADER ERROR`): prima di ogni export di uno shader cambiato lanciare `Godot_Game_Engine_4.7.2_console.exe --path . --script tools/godot/shader_check.gd -- res://<shader>.gdshader` (senza `--headless`, che non compila gli shader). Caso visto: `UV2` passato direttamente a una funzione con parametro `const` → copiarlo prima in una variabile.
- **Sonda che non parte**: un errore di sintassi in `perf_probe.gd` compare come `Parse Error` nell'output di `probe_android.sh`; controlla prima con `Godot_Game_Engine_4.7.2_console.exe --headless --path . --check-only --script game/systems/debug/perf_probe.gd`.
- **`project.godot` cambiato da fuori** (autoload `PerfProbe`, variante gl): con l'editor aperto ricaricare il progetto prima di salvare, altrimenti l'editor lo riscrive.
- **Shader `lightweight` di Terrain3D così com'è**: mostrava solo terra; usare il nostro `game/world/terrain/terrain_light.gdshader`.
