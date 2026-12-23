---
name: asset-outfit
description: Crea i vestiti e le armature del PG fino al gioco. Strada principale - outfit intero in due tempi (prima la base liscia in un colpo, poi gli accessori come pezzi separati) - viste dell'outfit dal concept approvato (Klein), forma 3D di tutto l'outfit già in pezzi (Tripo, o Meshy), sul corpo e divisa nei 5 capi in Blender, ritocchi di forma capo per capo via MCP, nel gioco con finish_wear.py (WEAR ok, CHECK ok), colore (Tripo da testo o da immagini) poi rifinitura wear_tex_finish.py, prova in Godot, approvazione e icone. Per un capo solo (nuovo o da rifare) c'è la variante capo singolo con Tripo. A ogni scelta che costa crediti o cambia il risultato chiede all'utente, col consiglio in prima posizione. Usala ogni volta che si parla di modellare un vestito o un outfit, "nuovo outfit", "facciamo il 3D dell'outfit", "passiamo al 3D dei capi", "fai il 3D della tunica", "rifai il capo", "il capo è brutto/bucato/storto", "la pelle esce dal capo", "il vestito si buca nella corsa", "colora l'outfit", "texture dei capi", "PBR", "fallo con Tripo", "fallo con Meshy", "elmo", "cappuccio", "stivali", anche senza nominare la skill. Vale anche per le viste di un capo singolo. Per il concept (outfit intero o capo singolo) usa asset-concept; per armi, attrezzi e oggetti rigidi asset-3d; per l'icona asset-icon.
---

# asset-outfit

Dal concept approvato dell'outfit (`art/concept/items/wear/<outfit>/wear_outfit_<outfit>_concept_vNN.png`) ai capi
`assets/items/wear/<outfit>/wear_<capo>_<outfit>_male_model_vNN.glb` indossati dal PG nel gioco, con icona.

**Strada principale: outfit intero in un colpo** (consolidata il 2026-12-15 su `seidr`). Una sola generazione 3D dà
tutti i capi, coerenti tra loro e già in pezzi. Dal 2026-12-16 in due tempi: la generazione fa la sola base liscia,
gli accessori si aggiungono dopo come pezzi separati (regola «Outfit in due tempi» qui sotto). Comandi e numeri di ogni
passo: `references/outfit-intero.md`.

| Passo | Cosa | Scelta da chiedere all'utente |
|---|---|---|
| 1 | viste dell'outfit e dei capi da soli (Klein, gratis), controllo delle misure (`view_check.py`) | correggere le viste o annotare per il passo 4 |
| 2 | forma 3D dell'outfit intero, già in pezzi | **Tripo** (consigliato) o Meshy; crediti |
| 3 | sul corpo e diviso nei 5 capi (`tripo_outfit.py`, gratis) | — |
| 4 | ritocchi di forma capo per capo (Blender dell'utente, MCP) | ogni modifica di forma |
| 5 | nel gioco senza colore (`export_wear` → `finish_wear.py`) | — |
| 6 | colore + PBR | **Tripo da testo** (consigliato) o Tripo da immagini; poi **rifinitura** `wear_tex_finish.py` (occlusione, spigoli, normal e ruvidità di Tripo), o PBR nostro senza mappe |
| 7 | prova in Godot (viewer, sandbox, F5) | ok dell'utente |
| 8 | approvazione, icone, documenti | ok esplicito |

**Capo singolo** (aggiungere o rifare un capo di un outfit già fatto): `references/capo-singolo.md` (Tripo, forma messa
sul corpo con `tripo_fit.py`), poi passi 5–8 qui sotto.

**Forma disegnata in 3D Builds** (l'artefatto di Claude, senza crediti; fatta il 2026-12-23 sul cacciatore, corpo v10): al
posto dei passi 1–4 si segue `tools/wear_3dbuilds/README.md`, che arriva fino ai candidati nel viewer col colore dipinto da
script (gratis, approvato sul cacciatore); se non basta, passo 6.

**Metodi vecchi** (archivio, solo se l'utente li chiede o la strada principale non va): Meshy capo per capo
(`references/archivio/meshy.md`), TRELLIS e strato dal corpo (`archivio/strato-morbido.md`), basi da script per i
pezzi rigidi (`archivio/pezzi-rigidi.md`), colore UltraTex (`archivio/colore-ultratex.md`), passata finale
(`archivio/passata-finale.md`), problemi di quei metodi (`archivio/problemi-noti.md`). Ci sono fatti i capi `base`,
`huscarl` e il cappuccio `berserker`: per ritoccare quei capi si guarda lì.

Comandi: Blender `"Z:\Zzino\Programs\Game Dev\Blender\blender.exe"` (`<B>`); Godot
`"Z:\Zzino\Programs\Game Dev\Godot_v4.7.2-stable_win64.exe\Godot_Game_Engine_4.7.2_console.exe"` (`<G>`). Percorsi
assoluti `Z:/...` per i file passati a Blender.

> **Corpo v09 (dal 2026-12-16).** Tutti i capi si fanno sul corpo v09 (`char_body_base_male_v09.blend`, mesh `char_body_base_male_v09_game`); viste base tarate su Klein in `art/blender/characters/body_views_v09/` (copiate in ComfyUI come `v09_*.png`): `warp_upper.py` non serve più (prova Klein del 2026-12-16, 4 viste del runekeeper sulle viste base v09 (`art/blender/characters/body_views_v09/prova_klein/`): testa dentro l'elmo, spalle sotto gli spallacci, braccia al centro delle maniche; controlla comunque col contorno). I capi vecchi sono fuori dal gioco (`data/_archivio/wear/`). Linee delle giunture ricalcolate sul v09 (`wear_rules.py`, quote qui sotto) e `SKIN_OUT` verificata col `runekeeper`; il resto dei controlli da ritarare è in `TODO.md` → «Urgente». Le quote nei diari dei capi (`seidr`, `raider`, tabella del passo 4 in `references/`) sono del v07: in dubbio valgono le linee stampate da `wear_check.py` (`LINES`). Gli script dei metodi vecchi sono in `tools/_archivio/` (i percorsi in `references/archivio/` puntano lì): non usarli senza riportarli e ritararli.

## Come chiedere le scelte

Con `AskUserQuestion`, consiglio in prima posizione col motivo, decide l'utente:
- **Crediti** (Tripo, Meshy): prima di ogni operazione a pagamento, con saldo (Meshy `get_balance`; Tripo: costi in
  `credit-rules.md` di `github.com/Tripo-Developer/Tripo-Studio-MCP`) e costo. Mai rigenerare senza aver capito cosa
  non andava: input controllati prima.
- **Forma**: ogni modifica di forma di un capo si dice (cosa, dove, quanti cm) e si fa solo col suo ok.
- Le altre scelte della tabella sopra, quando ci si arriva.

## Regole che valgono per ogni capo

- **Numeri comuni in `tools/blender/wear_rules.py`**: linee delle giunture, guida dei triangoli (`TRIS`), lato delle
  texture, tetto del metallo (`METAL_MAX`). Li leggono `split_wear.py`, `wear_lengths.py`, `wear_check.py`: non si
  copiano altrove. Cambiare uno standard = versione nuova dei capi che lo usano, da decidere con l'utente.
- **Lunghezze alle giunture** (`docs/character.md` → «Regole dei capi»; quote del corpo v09 da `wear_rules.py` e
  `wear_lengths.py`): manica corta fino a 0,518 o almeno fino a 0,563; guanti da 0,563 a 0,583 con `hides`
  "sleeve_end"; braghe sotto 0,452; stivali con cima tra 0,452 e 0,472 e `hides` "feet", "leg_end"; testa con `hides`
  "hair". Tripo non le conosce: si correggono al passo 4.
- **La parte coperta non si disegna**: fine della manica → `wear_part_sleeve_end`, fondo delle braghe →
  `wear_part_leg_end` (`split_wear.py`, dentro `finish_wear.py`); in gioco le spengono guanti e stivali. Nessun capo si
  stringe per stare sotto un altro.
- **Il corpo sotto il capo è spento** (`hides`): la pelle che esce dove un capo la nasconde non conta. **Problema
  aperto**: le parti di un capo che sforano dal capo sopra (piede che esce dallo stivale, gamba dalle braghe in corsa).
  Oggi si correggono capo per capo al passo 4; una soluzione generale è da trovare (`TODO.md`).
- **Outfit in due tempi** (dal 2026-12-16): prima la base semplice (forma 3D senza accessori), poi gli accessori come
  pezzi separati attaccati al capo (rigidi su un osso o appoggiati sulla superficie), texture unica per capo alla fine.
  Passi in `references/outfit-intero.md` → «Regola: outfit in due tempi».
- **Ogni pezzo sta nello slot che copre quella parte**: schinieri negli stivali, bracciali nelle mani, scarselle nel
  torso.
- **Triangoli, guida per slot**: torso 5.000, gambe 3.000, piedi 2.500, mani 2.500, testa 2.500. Con Tripo si accetta
  di più se l'aspetto lo chiede (torso `huscarl` v07 9.797, tenuto dall'utente): dillo col numero, non ridurre senza ok.
- **Texture**: comuni 512, non comuni e oltre 1024 (non comuni: scelta dell'utente 2026-12-15) (colore, ORM, normal). Un materiale per capo.
- **Ritocchi dal vivo, non script alla cieca**: forme (polsini, orli, colli, punte, buchi) e pesi si correggono nel
  Blender dell'utente via MCP (`execute_blender_code`, `look` a riposo e in pose piegate); solo quello che regge si
  porta in uno script. Serve Blender aperto con l'addon (`get_addon_status`; se non risponde chiedilo). Prima di aprire
  un file guarda che quello aperto sia salvato (`bpy.data.is_dirty`).
- **Gli altri capi dell'outfit come riferimento**: nel `.blend` dei ritocchi si caricano i capi già fatti in una
  collezione `riferimento_<outfit>` che non si esporta, parti del corpo coperte spente come in gioco; pose vere dalle
  azioni del file (`Run01_naturale`, `Walk01_naturale`, `Idle01`: ossa in quaternioni, non cambiare `rotation_mode`).
- **Ritocco a mano dell'utente** (facoltativo): pesi (Weight Paint in posa), piccole pulizie della mesh, macchie del
  colore (Texture Paint). È l'ultimo giro su quel candidato: rilanciare il passo che l'ha prodotto lo perde.
- **I capi approvati restano approvati**: regole nuove valgono per i capi nuovi.
- Se un passo non funziona, non aggirarlo in silenzio: correggi script e skill nella stessa chat (`CLAUDE.md`).

## Prima di partire

- Concept dell'outfit approvato (`asset-concept`), con nomi, slot e rarità decisi (`docs/character.md` → «Outfit:
  capi, nomi e rarità»; vocabolario dei capi lì).
- Per ogni capo un `data/items/wear/wear_<capo>_<outfit>.tres`: se manca, copialo da un capo dello stesso slot e cambia
  `id`, `display_name`, `description`, `rarity`, `slot`, `hides` (regioni obbligatorie per slot in `MUST_HIDE` di
  `tools/godot/check_character.gd`); poi l'utente ricarica il progetto in Godot.
- ComfyUI acceso (`server_info`), MCP `tripo` collegato, Blender aperto con l'addon MCP per il passo 4.

## Passi 1–6

Seguili in `references/outfit-intero.md`, uno per uno. Dopo ogni passo mostra il risultato all'utente (viste, immagine
dei gruppi, capo nel viewer) prima di andare avanti.

## Finitura (dentro il passo 5, e di nuovo dopo il colore)

```
python tools/finish_wear.py <capo.glb> wear_<capo>_<outfit> [--v NN]
```
Fa, in ordine (righe `FINISH`):
1. taglio della parte coperta (`split_wear.py`, solo torso e braghe; slot e `hides` letti dal `.tres`);
2. copia in `assets/items/wear/<outfit>/wear_<capo>_<outfit>_male_model_vNN.glb`, `vNN` = versione dopo l'ultima
   (mai sopra una esistente). I giri successivi dello **stesso candidato non approvato** riscrivono con `--v NN`;
3. import di Godot, `.import` col `bone_map` e `texture_map_mode=1` (senza, il capo esplode in gioco), secondo import;
4. `wear_male` del `.tres` sul file nuovo; stampa la versione di prima: se il candidato è scartato si rimette quella e
   si cancellano i file `vNN` (glb, `.import`, texture estratte);
5. `WEAR` (`wear_check.py` sul corpo v09) e `CHECK` (`check_character.gd`).

Deve dare `WEAR ok` e `CHECK ok`. Le righe `!` sono avvisi da dire all'utente col numero (triangoli, texture). Per
`head` e `back` le lunghezze si guardano a mano. A mano: `<B> --background
art/blender/characters/char_body_base_male_v09.blend --python tools/blender/wear_check.py -- <capo.glb> --slot <slot>
[--hides a,b]` (o `-- --all`); `timeout 60 <G> --headless --path . --script tools/godot/check_character.gd`.

Poi l'utente ricarica il progetto in Godot.

## 7. Prova in Godot

```
<G> --path . res://playground/character_viewer/character_viewer.tscn -- --shot=<scratchpad>/v.png [--outfit=<outfit>] [--wear=<id>,<id>] [--hold=<id>] [--clip=<nome> --time=<s>] [--views=front,right,back,head] [--body=visible|hidden] [--studio]
```
- outfit intero (`--outfit=`), capo da solo (`--wear=<id>`) e coi capi di un altro outfit;
- fermo, corsa (`--clip=locomotion_run01 --time=0.2`), un colpo a metà (`--views=threequarter,hands`), vista `game`;
  da vicino `head`, `torso`, `hands`, `feet` (vista mancante: aggiungila a `VIEWS` di `character_viewer.gd`);
- `--studio` per confrontare versioni; `--body=visible` mostra dove la pelle buca.

Mostra gli screenshot accanto al concept, poi l'utente prova lui: viewer (F6), sandbox
`playground/sandbox/sandbox.tscn` (F6; WASD, 1 piccone, 3 accetta, Spazio colpo) e gioco (F5, dallo zaino).

## 8. Approvazione, icone, documenti (solo con ok esplicito)

Ok solo con `WEAR ok` e `CHECK ok` sul file finale. Poi `asset-approve` (parte «Modelli 3D»), con queste differenze:
- il file è già al suo posto. `.txt` accanto: origine (task Tripo/Meshy e crediti), comandi coi parametri, ritocchi di
  forma fatti, colore e PBR usati, risultato (tris, texture, KB, hides), riga `WEAR`, differenze dal concept rimaste;
- in `art/blender/items/wear/<outfit>/` (solo locale): versione alta `…_male_model_vNN_hires.glb` (prima del taglio),
  `.blend` dei ritocchi, FBX di Tripo, prompt delle viste;
- `art/catalog.md`: riga dell'outfit e righe dei capi;
- svuota l'inbox (`Get-ChildItem -LiteralPath … -File | Remove-Item`).

Icone con `asset-icon` dalla versione alta (`--wear`; `--pair` per guanti e bracciali; `--arms-down 50` per i torsi a
maniche lunghe; `--hide-covered` per le braghe; `--no-rim`), poi l'icona nel `.tres`.

Documenti (stessa chat):
- `docs/character.md`: paragrafo dell'outfit (metodo, ritocchi, hides).
- `CLAUDE.md` → «Stato del lavoro»: solo il rimando.
- Questa skill: problemi nuovi e soluzioni in `references/outfit-intero.md` (o `capo-singolo.md`); una correzione di
  forma che torna a ogni outfit si porta in `tripo_outfit.py`.
- Uno standard cambiato: `docs/character.md` → «Standard dei capi» e una riga nello Storico di `art/style-guide.md`.
