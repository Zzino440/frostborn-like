---
name: asset-outfit
description: Crea i vestiti e le armature del PG fino al gioco. Strada principale, senza crediti - una base liscia (già fatta in art/wear_bases/ o nuova), poi l'outfit disegnato sopra la base in 3D Builds riusando i pezzi già fatti (cinture, borse, fibbie, scaglie, bracciali, ginocchiere, cappucci), forma approvata sull'artefatto, un comando per riduzione, UV, colore PBR dipinto, pesi e prova nei gesti (outfit.sh, WEAR ok), ok nel viewer, nel gioco con finish_wear.py (CHECK ok), icone. Alternative a crediti, per pezzi più decorati o se le chiede l'utente - outfit intero o capo singolo con Tripo. Usala ogni volta che si parla di modellare un vestito o un outfit, "nuovo outfit", "facciamo una base", "outfit sopra la base", "riusa la cintura di", "3D Builds", "facciamo il 3D dell'outfit", "passiamo al 3D dei capi", "fai il 3D della tunica", "rifai il capo", "il capo è brutto/bucato/storto", "la pelle esce dal capo", "il vestito si buca nella corsa", "colora l'outfit", "texture dei capi", "PBR", "fallo con Tripo", "elmo", "cappuccio", "stivali", anche senza nominare la skill. Vale anche per le viste di un capo singolo. Per il concept (outfit intero o capo singolo) usa asset-concept; per armi, attrezzi e oggetti rigidi asset-3d; per l'icona asset-icon.
---

# asset-outfit

Dal riferimento dell'outfit (concept approvato o immagini dell'utente) ai capi
`assets/items/wear/<outfit>/wear_<capo>_<outfit>_male_model_vNN.glb` indossati dal PG nel gioco, con icona.

**Strada principale: una base, poi l'outfit sopra, con 3D Builds** (scelta dell'utente del 2026-12-23: il risultato migliore
finora). La forma la scrive uno script nell'artefatto «3D Builds» di Claude, il resto è in locale: niente crediti, e i pezzi già
fatti passano da un outfit all'altro. Ogni passo, i pezzi da riusare e i problemi noti: `references/3dbuilds.md`. Comandi e
script: `tools/wear_3dbuilds/README.md`.

| Passo | Cosa | Ok dell'utente |
|---|---|---|
| 0 | c'è già una base adatta in `art/wear_bases/`? Sì → passo 2 | — |
| 1 | base nuova: soli capi lisci | **forma**, sull'artefatto |
| 2 | riferimento, che cosa cambia dalla base, pezzi da riusare | domande tutte insieme |
| 3 | forma dell'outfit sopra la base | **forma**, sull'artefatto |
| 4 | capi da gioco, un comando: `outfit.sh` (riduzione, UV, pesi, prova nei gesti, rilievo, colore, `WEAR ok`) | triangoli oltre la guida |
| 5 | colore e movimento | **colore e movimento**, nel viewer |
| 6 | nel gioco (`.tres`, «Finitura») | — |
| 7 | prova in Godot (viewer, sandbox, F5) | sì |
| 8 | approvazione, icone, documenti | esplicito |

**Vesti lunghe e strati di stoffa** (la serie del mago, dal 2026-12-28): stessi passi e stesse regole, ma forma e colore li scrive uno script a
volumi al posto di 3D Builds, sulla base `tools/sculpt/gown.py`: `references/scolpito.md`. Forma, colore e movimento si approvano insieme, su foto e filmato.

**Alternative con crediti**, per pezzi più decorati o se le chiede l'utente; hanno i loro passi per viste, forma e colore, poi
«Finitura» e passi 7–8 qui sotto:
- outfit intero in un colpo, dalle viste di Klein a Tripo: `references/outfit-intero.md`;
- un capo solo con Tripo: `references/capo-singolo.md`.

I metodi vecchi (Meshy per i vestiti, TRELLIS, basi da script, UltraTex, passata finale) sono stati eliminati il 2026-12-23
(scelta dell'utente): non si riprendono. In caso di bisogno stanno in git, commit `ac24ba46`, `tools/_archivio/` e
`references/archivio/`.

Comandi: Blender `"Z:\Zzino\Programs\Game Dev\Blender\blender.exe"` (`<B>`); Godot
`"Z:\Zzino\Programs\Game Dev\Godot_v4.7.2-stable_win64.exe\Godot_Game_Engine_4.7.2_console.exe"` (`<G>`), con la finestra
sempre `tools/godot/godot_bg.sh` al suo posto. Percorsi assoluti `Z:/...` per i file passati a Blender.

> **Corpo in uso: v10** (dal 2026-12-22, `art/blender/characters/char_body_base_male_v10.blend`): ci lavorano la strada principale
> e `finish_wear.py`. Gli script di Tripo sono ancora sul v09 (note in testa a `references/outfit-intero.md`). I capi vecchi sono
> fuori dal progetto (dal 2026-12-28 solo nella storia di git) e le quote nei loro diari sono del v07: in dubbio valgono le linee stampate da
> `wear_check.py` (`LINES`).

## Come chiedere le scelte

Con `AskUserQuestion`, consiglio in prima posizione col motivo, decide l'utente:
- **Forma e aspetto**: gli ok della tabella sopra, uno alla volta e su qualcosa da guardare. Ogni altra modifica di forma si dice
  (cosa, dove, quanti cm) e si fa solo col suo ok.
- **Crediti** (Tripo): prima di ogni operazione a pagamento, con saldo e costo (costi in
  `credit-rules.md` di `github.com/Tripo-Developer/Tripo-Studio-MCP`). Mai rigenerare senza aver capito cosa
  non andava: input controllati prima.

## Regole che valgono per ogni capo

- **Numeri comuni in `tools/blender/wear_rules.py`**: linee delle giunture, guida dei triangoli (`TRIS`), lato delle
  texture, tetto del metallo (`METAL_MAX`). Li leggono `split_wear.py`, `wear_lengths.py`, `wear_check.py`: non si
  copiano altrove. Cambiare uno standard = versione nuova dei capi che lo usano, da decidere con l'utente.
- **Lunghezze alle giunture** (`docs/character.md` → «Regole dei capi»; quote del corpo v10, tra parentesi il v09): manica corta
  fino a 0,530 (0,518) o almeno fino a 0,575 (0,563); guanti da 0,575 a 0,595 (0,563–0,583) con `hides` "sleeve_end"; braghe
  sotto 0,452; stivali con cima tra 0,452 e 0,472 e `hides` "feet", "leg_end"; testa con `hides` "hair".
- **La parte coperta non si disegna**: fine della manica → `wear_part_sleeve_end`, fondo delle braghe →
  `wear_part_leg_end` (`split_wear.py`, dentro `outfit.sh` e `finish_wear.py`); in gioco le spengono guanti e stivali. Nessun
  capo si stringe per stare sotto un altro.
- **Il corpo sotto il capo è spento** (`hides`): la pelle che esce dove un capo la nasconde non conta. **Problema
  aperto**: le parti di un capo che sforano dal capo sopra (piede che esce dallo stivale, gamba dalle braghe in corsa).
  Oggi si correggono capo per capo; una soluzione generale è da trovare (`TODO.md`).
- **Torso corto e braghe tolte**: sotto c'è il panno alla vita, che il torso spegne con `hides` "waist" e, solo se l'orlo scende sotto
  0,80 m, anche "hips". Un capo si prova sempre anche senza le braghe.
- **Outfit in due tempi** (dal 2026-12-16): prima la base semplice, poi gli accessori come pezzi separati attaccati al capo
  (rigidi su un osso o appoggiati sulla superficie), texture unica per capo alla fine. Vale per ogni strada.
- **Ogni pezzo sta nello slot che copre quella parte**: schinieri negli stivali, bracciali nelle mani, scarselle nel
  torso.
- **Triangoli, guida per slot**: torso 5.000, gambe 3.000, piedi 2.500, mani 2.500, testa 2.500. Di più si accetta se
  l'aspetto lo chiede (torso `huscarl` v07 9.797, tenuto dall'utente): dillo col numero, non ridurre senza ok.
- **Texture**: 1024 per ogni grado, comuni compresi (scelta dell'utente 2026-12-26) (colore, ORM, normal). Un materiale per capo.
- **Correzioni di forma**: con 3D Builds nel generatore, poi di nuovo sull'artefatto (un ritocco sul capo ridotto si perde al
  giro dopo). Con Tripo dal vivo, non script alla cieca: polsini, orli, colli, punte, buchi e pesi si correggono nel
  Blender dell'utente via MCP (`execute_blender_code`, `look` a riposo e in pose piegate); solo quello che regge si
  porta in uno script. Serve Blender aperto con l'addon (`get_addon_status`; se non risponde chiedilo). Prima di aprire
  un file guarda che quello aperto sia salvato (`bpy.data.is_dirty`).
- **Gli altri capi dell'outfit come riferimento** (ritocchi dal vivo): nel `.blend` si caricano i capi già fatti in una
  collezione `riferimento_<outfit>` che non si esporta, parti del corpo coperte spente come in gioco; pose vere dalle
  azioni del file (`Run01_naturale`, `Walk01_naturale`, `Idle01`: ossa in quaternioni, non cambiare `rotation_mode`).
- **Ritocco a mano dell'utente** (facoltativo): pesi (Weight Paint in posa), piccole pulizie della mesh, macchie del
  colore (Texture Paint). È l'ultimo giro su quel candidato: rilanciare il passo che l'ha prodotto lo perde.
- **Pezzo rigido ad anello attorno a un arto** (polsino, gambale): ogni punto ad almeno 1 cm (`ARMOR_CLEAR`) dalla pelle nella sua
  direzione; un'ellisse grande come la sezione lascia uscire la pelle sulle diagonali. Profilo levigato lungo l'osso, tutti i
  vertici su un osso solo.
- **Stivali**: gambale rigido sullo stinco; caviglia sfumata dal piede allo stinco da 1,2 cm sotto la caviglia per 15 cm davanti e
  6 dietro; metà del peso di `B-toe` a `B-foot`. Coi pesi della pelle la caviglia si accartoccia in corsa.
- **Colori dei vertici**: nel `.glb` moltiplicano il colore anche in gioco. Si tolgono prima dell'export.
- **I capi approvati restano approvati**: regole nuove valgono per i capi nuovi.
- Se un passo non funziona, non aggirarlo in silenzio: correggi script e skill nella stessa chat (`CLAUDE.md`).

## Prima di partire

- Riferimento approvato (concept di `asset-concept`, o immagini dell'utente), con nomi, slot e rarità decisi
  (`docs/character.md` → «Outfit: capi, nomi e rarità»; vocabolario dei capi lì).
- Strada principale: Node e i file dell'artefatto 3D Builds (README). Alternative con crediti: ComfyUI acceso (`server_info`),
  MCP `tripo` collegato, Blender aperto con l'addon MCP.
- Prima del gioco (passo 6), per ogni capo un `data/items/wear/wear_<capo>_<outfit>.tres`: se manca, copialo da un capo dello
  stesso slot e cambia `id`, `display_name`, `description`, `rarity`, `slot`, `armor` (tipo: `docs/balance.md` → «Armature per tipo»), `hides` (regioni obbligatorie per slot in
  `MUST_HIDE` di `tools/godot/check_character.gd`), `durability`, `mend_with` e `mend_count` del suo grado (`docs/balance.md` →
  «I vestiti si consumano», «Quanto durano le cose», «Riparare»: regge 2–16 visite, si ripara con un materiale comune, mai uno raro; senza, `balance_report.gd` fallisce); poi l'utente ricarica il progetto in Godot.

## Finitura (passo 6; con Tripo anche prima del colore)

```
python tools/finish_wear.py <capo.glb> wear_<capo>_<outfit> [<capo.glb> wear_<capo>_<outfit> …] [--v NN]
```
Tutti i capi di un outfit in un comando solo: tagli e controlli insieme, import una volta (cinque capi in 45 s). Fa, in ordine
(righe `FINISH`):
1. taglio della parte coperta (`split_wear.py`, solo torso e braghe; slot e `hides` letti dal `.tres`);
2. copia in `assets/items/wear/<outfit>/wear_<capo>_<outfit>_male_model_vNN.glb`, `vNN` = versione dopo l'ultima
   (mai sopra una esistente). I giri successivi dello **stesso candidato non approvato** riscrivono con `--v NN`;
3. import di Godot, `.import` col `bone_map` e `texture_map_mode=1` (senza, il capo esplode in gioco) e texture compresse per la
   scheda grafica (`compress`: da riga di comando Godot le lascia intere, quattro volte la memoria video), secondo import; se il
   capo ha il pelo, anche il suo materiale (`<outfit>_fur.tres` nella cartella dell'outfit);
4. `wear_male` del `.tres` sul file nuovo; stampa la versione di prima: se il candidato è scartato si rimette quella e
   si cancellano i file `vNN` (glb, `.import`, texture estratte);
5. `WEAR` (`wear_check.py` sul corpo v10) e `CHECK` (`check_character.gd`).

Deve dare `WEAR ok` e `CHECK ok`. Le righe `!` sono avvisi da dire all'utente col numero (triangoli, texture). Per
`head` e `back` le lunghezze si guardano a mano. A mano: `<B> --background
art/blender/characters/char_body_base_male_v10.blend --python tools/blender/wear_check.py -- <capo.glb> --slot <slot>
[--hides a,b]` (o `-- --all`); `timeout 60 <G> --headless --path . --script tools/godot/check_character.gd`.

Poi l'utente ricarica il progetto in Godot.

Trappole di Godot: un `.import` copiato senza `path`/`dest_files` dà «Failed loading resource» (si cancella con i suoi file in
`.godot/imported/` e lo rifà `--import`); «material is null» cambiando un capo già addosso è del cambio capo, non del modello;
un `.tres` nuovo senza la riga `wear_male` non mostra il capo.

## 7. Prova in Godot

```
timeout 120 bash tools/godot/godot_bg.sh --path . res://playground/character_viewer/character_viewer.tscn -- --shot=<scratchpad>/v.png [--outfit=<outfit>] [--wear=<id>,<id>] [--hold=<id>] [--clip=<nome> --time=<s>] [--views=front,right,back,head] [--body=visible|hidden] [--studio]
```
- outfit intero (`--outfit=`), capo da solo (`--wear=<id>`) e coi capi di un altro outfit;
- fermo, corsa (`--clip=locomotion_run01 --time=0.2`), un colpo a metà (`--views=threequarter,hands`), vista `game`;
  da vicino `head`, `torso`, `hands`, `feet` (vista mancante: aggiungila a `VIEWS` di `character_viewer.gd`);
- `--studio` per confrontare versioni; `--body=visible` mostra dove la pelle buca.

Mostra gli screenshot accanto al riferimento, poi prova l'utente: viewer (F6), sandbox
`playground/sandbox/sandbox.tscn` (F6; WASD, 1 piccone, 3 accetta, Spazio colpo) e gioco (F5, dallo zaino).

## 8. Approvazione, icone, documenti (solo con ok esplicito)

Ok solo con `WEAR ok` e `CHECK ok` sul file finale. Poi `asset-approve` (parte «Modelli 3D»), con queste differenze:
- il file è già al suo posto. `.txt` accanto: origine (generatore e artefatto 3D Builds, o task Tripo e crediti), comandi
  coi parametri, ritocchi di forma fatti, colore e PBR usati, risultato (tris, texture, KB, hides), riga `WEAR`, differenze dal
  riferimento rimaste;
- capi, sculture e pezzi nuovi in `art/wear_bases/<base>/<outfit>/` (3D Builds); con Tripo, in `art/blender/items/wear/<outfit>/`
  (solo locale): versione alta `…_male_model_vNN_hires.glb` (prima del taglio), `.blend` dei ritocchi, FBX, prompt delle viste;
- `art/catalog.md`: riga dell'outfit e righe dei capi;
- svuota l'inbox (`Get-ChildItem -LiteralPath … -File | Remove-Item`).

Icone con `asset-icon` dalla versione alta (`--wear`; `--pair` per guanti e bracciali; `--arms-down 50` per i torsi a
maniche lunghe; `--hide-covered` per le braghe; `--no-rim`), poi l'icona nel `.tres`.

Documenti (stessa chat):
- `docs/character.md`: paragrafo dell'outfit (metodo, ritocchi, hides).
- `CLAUDE.md` → «Stato del lavoro»: solo il rimando.
- Questa skill: problemi nuovi e soluzioni nel file della strada usata (`references/3dbuilds.md`, `scolpito.md`, `outfit-intero.md`,
  `capo-singolo.md`); basi e pezzi nuovi nelle tabelle di `3dbuilds.md`.
- Uno standard cambiato: `docs/character.md` → «Standard dei capi» e una riga nello Storico di `art/style-guide.md`.
