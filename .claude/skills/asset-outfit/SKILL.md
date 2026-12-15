---
name: asset-outfit
description: Crea il modello 3D da gioco di un capo d'abbigliamento del PG (tunica, braghe, stivali, guanti/fasce, cuffia, cappuccio, mantello, e armature - bracciali e guanti d'arme, schinieri, elmo, piastre) dal suo concept approvato, fino alla prova nel viewer, all'approvazione, al .tres e all'icona. Prima di tutto chiede all'utente il metodo, con saldo e costo in crediti - Meshy (concept disegnato sul corpo, capo intero o pezzo rigido da Meshy, a crediti) oppure TRELLIS e basi da script (gratis - strato dal corpo con la scultura TRELLIS.2 per i capi morbidi, mesh di base dello slot più ricetta per i pezzi rigidi); poi colore UltraTex, finitura con un comando solo (`tools/finish_wear.py`, controlli `WEAR ok` e `CHECK ok`). Usala ogni volta che si parla di modellare un vestito o un pezzo di un outfit, "fai il 3D della tunica", "passiamo alle braghe", "modella gli stivali", "prossimo pezzo dell'outfit", "rifai il capo, è brutto/bucato/a chiazze", "il vestito si buca nella corsa", "la pelle esce dal capo", "nuovo outfit", "il capo è piatto", "mancano i rilievi", "più dettagli/profondità al capo", "nuova base per lo slot", "ricetta del capo", "armature più larghe o più aderenti", "cambia lo standard dei capi", "fallo con Meshy", "metodo Meshy o TRELLIS?", "elmo", anche senza nominare la skill. Vale anche per il concept del capo singolo ("fammi il concept della cuffia"): regole al passo 2, comandi di asset-concept. Per armi, attrezzi e oggetti rigidi usa asset-3d; per il concept dell'outfit intero asset-concept; per l'icona asset-icon.
---

# asset-outfit

Da `art/concept/items/wear/<outfit>/wear_<capo>_<outfit>_concept_vNN.png` a
`assets/items/wear/<outfit>/wear_<capo>_<outfit>_male_model_vNN.glb`, indossato dal PG nel gioco.

Due metodi, **scelti dall'utente ogni volta** (passo 1): **Meshy** (a crediti) e **TRELLIS + basi** (gratis). Cambiano
solo i passi 2 (concept) e 3 (modello); colore, finitura, prova e approvazione sono uguali per tutti.

| Passo | Cosa | Dove |
|---|---|---|
| 1 | scegli il metodo con l'utente | qui sotto |
| 2 | concept del capo + elenco dei dettagli | qui; Meshy: `references/meshy.md`, 2a–2c (pezzo rigido: 2) |
| 3 | modello | `references/meshy.md`, `references/tripo.md`, `references/strato-morbido.md` (TRELLIS) o `references/pezzi-rigidi.md` (basi) |
| 4 | colore | `references/colore-ultratex.md` |
| 5 | finitura: taglio, file `vNN`, import, `.tres`, `WEAR`, `CHECK` | `tools/finish_wear.py` |
| 6 | prova nel viewer | qui |
| 7 | approvazione e icona | qui, poi `asset-approve` e `asset-icon` |
| 8 | documenti | qui |

Errori già visti: `references/meshy.md` → «Problemi trovati e soluzioni» per Meshy, `references/problemi-noti.md` per il resto. Cercaci il
sintomo **prima** di provare una soluzione nuova, e aggiungi lì quello che scopri.

Comandi: Blender `"Z:\Zzino\Programs\Game Dev\Blender\blender.exe"` (`<B>`); Godot
`"Z:\Zzino\Programs\Game Dev\Godot_v4.7.2-stable_win64.exe\Godot_Game_Engine_4.7.2_console.exe"` (`<G>`). Percorsi
assoluti `Z:/...` per i file passati a Blender.

## 1. Scegli il metodo (sempre, prima di tutto)

Meshy costa crediti dell'abbonamento dell'utente e possono finire: **chiedi ogni volta** con `AskUserQuestion`, anche
se il capo prima è stato fatto con Meshy. Prima leggi il saldo (`get_balance` del server `meshy`) e mettilo nella
domanda insieme al costo del capo e a cosa si può fare gratis. Consiglio in prima posizione, con il motivo; decide lui.

| Il capo è… | Meshy (crediti) | Gratis (TRELLIS + basi) | Consiglio |
|---|---|---|---|
| morbido e comune (tunica, braghe di stoffa, cuffia, fasce) | 25 (capo intero, remesh compreso) | **pronto**: strato dal corpo + TRELLIS (`strato-morbido.md`) | gratis |
| mani a piastre (bracciali, guanti d'arme) | 25 | **pronto**: base `gauntlet_base.py` + ricetta (`pezzi-rigidi.md`) | gratis |
| torso o braghe **misti** (maglia o stoffa + pettorale, spallacci, falde, ginocchiere) | 25 (20 forma + 5 remesh) | **solo lo strato morbido**: per i pezzi rigidi manca il comando del capo misto (`pezzi-rigidi.md` → «Capo misto») | Meshy |
| piedi a piastre (stivali con schinieri) | 25 | **manca la base** dei piedi: va costruita prima (`pezzi-rigidi.md` → «Base mancante») | Meshy |
| testa rigida (elmo) | 5 (una vista) | **manca la base** della testa | Meshy |
| pezzo profondo che avvolge la parte (cappuccio con muso, elmo con cresta) | 20 (due viste) | come sopra | Meshy |
| non disegnabile sul corpo (mantello che pende, oggetti lontani dal corpo) | — | da decidere al primo mantello | gratis |

Esempi fatti: Meshy → torso, braghe, stivali ed elmo `huscarl`, cappuccio `berserker`; TRELLIS → outfit `base`; basi →
bracciali `huscarl`. Ogni rigenerazione Meshy costa di nuovo: input controllati prima, mai rigenerare senza aver capito
cosa non andava (`references/meshy.md` → «Crediti»).

**Tripo** (abbonamento Tripo, MCP `tripo`, ok dell'utente prima di ogni operazione a pagamento): provato sul torso
`huscarl` v07, forma più pulita e simmetrica di Meshy, pezzi già staccati; sul corpo con `tools/blender/tripo_fit.py`,
passi e limiti in `references/tripo.md`. Proponilo accanto a Meshy per i capi misti, col costo.

Se l'utente sceglie gratis per un capo con «manca»: diglielo prima di partire (va costruita la base o il comando,
più lavoro) oppure proponi il capo senza i pezzi rigidi.

## Regole che valgono per ogni capo

- **I numeri comuni stanno in `tools/blender/wear_rules.py`**: linee delle giunture, distanze dalla pelle dei pezzi
  rigidi (`ARMOR_CLEAR`), guida dei triangoli (`TRIS`), lato delle texture (`TEX_COMMON`, `TEX_RARE`), tetto del
  metallo (`METAL_MAX`). Lo leggono basi, `split_wear.py`, `wear_lengths.py`, `wear_check.py`: non si copiano altrove.
  Cambiare uno standard è una versione nuova di ogni capo che lo usa, da decidere con l'utente.
- **La parte coperta da un altro capo non si disegna**: fine della manica → `wear_part_sleeve_end`, fondo delle braghe
  → `wear_part_leg_end` (`split_wear.py`, dentro `finish_wear.py`); in gioco le spengono guanti e stivali, che hanno la
  zona nei `hides`. Nessun capo si stringe per stare sotto un altro.
- **Ogni pezzo sta nello slot che copre quella parte del corpo**: schinieri negli stivali, bracciali nelle mani,
  scarselle e piastre del petto nel torso.
- **Coerenza tra outfit**: l'ingombro è dello slot (`wear_rules.py`), lo stile è del capo; materiali e tinte dal
  concept dell'outfit, uguali tra i suoi capi; metallo moderato; più rarità = più pezzi e più sporto, non più triangoli.
- **Triangoli, guida per slot** (`wear_rules.TRIS`, decisa il 2026-12-13): torso 5.000, gambe 3.000, piedi 2.500,
  mani 2.500, testa 2.500; PG raro vestito ~22.000. Si può sforare fino al 20% se l'aspetto lo chiede, dicendolo
  all'utente col numero; si tolgono triangoli dove non si vedono, non ai pezzi che danno carattere. Eccezione decisa:
  torso `huscarl` v05 a 6.120 (+22%).
- **Texture**: capi comuni 512, rari e oltre 1024 (colore, ORM, normal map). Un materiale per capo.
- **I capi approvati restano approvati**: le regole nuove valgono per i capi nuovi e le versioni nuove.
- Se un passo non funziona, non aggirarlo in silenzio: correggi script e skill nella stessa chat (`CLAUDE.md`).
- **Aggiustamenti di forma di un capo (polsini, orli, colli, punte, buchi, pezzi che si storcono): subito dal vivo
  con l'MCP di Blender** (regola dell'utente, 2026-12-14). Apri il `.blend` del fit (`<c>.blend`, capo sul corpo),
  rifai il pezzo con `execute_blender_code` su una copia, guardalo con `look` a riposo e in pose piegate (gomito,
  polso, ginocchio ruotati sull'`Armature`), e solo quando regge portalo nello script come opzione, poi rilancia la
  catena (fit, colore, finitura). Non iterare a cieca sui parametri degli script: sul polsino della tunica `seidr`
  cinque giri di script non hanno convertito, uno dal vivo sì (`references/meshy.md`, riga `--cuff-tube`). Serve
  Blender aperto con l'addon MCP: se non risponde (`get_addon_status`), chiedilo all'utente. Prima di aprire un file
  guarda che quello aperto sia salvato (`bpy.data.is_dirty`).
- **Ritocco a mano dell'utente (facoltativo, 2026-12-14)**: quello che si vede a occhio e da script diventa una regola
  in più si propone all'utente come ritocco suo in Blender: pesi (spalle, gomiti, ginocchia, attacco degli spallacci:
  Weight Paint in posa), piccole pulizie della mesh (punta lasciata dalla riduzione, buco, vertici da unire: Edit Mode
  col proporzionale), macchie o cuciture del colore (Texture Paint sull'immagine del colore). Pesi e mesh si ritoccano
  nel `.blend` del fit dopo il passo 3, poi riesporti tu il `<c>.glb` da quel `.blend` (MCP o export glTF come lo
  script) e si va avanti dal passo 4; il colore si ritocca dopo il passo 4 e si rilancia la finitura. **Il ritocco è
  l'ultimo giro su quel candidato**: se si rilancia il passo 3 si perde; se va rifatto più volte, portalo nello script.
  Il pezzo rigido resta com'è in `references/meshy.md` (solo `G`/`S`, la forma non si corregge a mano).
  **Prima del ritocco, nel `.blend` del fit si caricano gli altri capi dell'outfit** (regola dell'utente, 2026-12-15):
  i `.glb` approvati da `assets/items/wear/<outfit>/` importati, mesh riparentate all'`Armature` del fit (modificatore
  Armature sullo stesso oggetto, armatura importata cancellata), in una collezione `riferimento_<outfit>` che non si
  esporta; parti del corpo coperte e `wear_part_<zona>` spente come in gioco. Pose vere dalle azioni già nel file
  (`Run01_naturale`, `Walk01_naturale`, `Idle01`): le ossa sono in quaternioni, non cambiare `rotation_mode` o l'azione
  non si vede più. Stivali `seidr` primo capo controllato così.

## 2. Concept del capo e elenco dei dettagli

**Cosa serve prima**: concept dell'**outfit** approvato (`wear_outfit_<outfit>_concept_vNN.png`);
`data/items/wear/wear_<capo>_<outfit>.tres` (se manca, copialo da un capo dello stesso slot e cambia `id`,
`display_name`, `description`, `rarity`, `slot`, `hides`: le regioni obbligatorie per slot sono in `MUST_HIDE` di
`tools/godot/check_character.gd`; l'utente ricarica il progetto in Godot); ComfyUI acceso (`server_info`); nomi,
slot e rarità in `docs/character.md` → "Outfit: capi, nomi e rarità".

**Il concept**, per metodo:
- **Meshy**: il capo si disegna sul render del corpo del PG (`references/meshy.md` → «Capo intero», 2a–2c; pezzo rigido: «Pezzo rigido», 2).
- **TRELLIS e basi**: concept del capo da solo su manichino invisibile, comandi di `asset-concept`, prompt e scarti in
  `references/strato-morbido.md` → «Concept del capo».
- **Tripo, outfit intero in un colpo**: oltre alle viste del corpo intero servono **sempre anche le viste di ogni capo
  da solo** (davanti, dietro, lato, in primo piano), per il colore capo per capo (regola dell'utente, 2026-12-15):
  `references/tripo.md` → «Outfit intero in un colpo».

Regole del prompt per tutti e due:
1. **Forma come indossata** dal PG massiccio a riposo e **tinta precisa** ("warm oatmeal beige"), materiali e colori
   dal concept dell'outfit. **Le lunghezze dove il capo incontra gli altri (polsi, vita, stinco)** sono solo quelle
   delle regole dei capi: frasi `WEAR_LIMITS` di `art/style-guide.md`. Le altre si scrivono riferite al corpo.
2. **Epoca esplicita** ("medieval nordic", "hand-sewn"); niente zip, bottoni moderni, loghi.
3. **Niente parti molli che pendono** (frange, lacci, cinghie pendenti, tese larghe; se servono: "sewn flat", "tight").
   **I pezzi sovrapposti si chiedono**: piastre, spallacci, cintura con fibbia, bordi spessi, rinforzi, distinti e
   spessi sopra lo strato sotto (frase `WEAR_LAYERS` di `art/style-guide.md`). Un concept tutto allo stesso livello dà
   un capo piatto.

**Elenco dei dettagli** (sempre, prima del 3D): guarda il concept del capo e dell'outfit (fronte e retro), scrivi ogni
dettaglio col suo tipo e mostralo all'utente col concept.

| Tipo | Cosa | Come si fa |
|---|---|---|
| **A. Pezzo rigido in rilievo** | rigido, a sé, sporge di ~1 cm o più o fa ombra: spallacci, piastre, scarselle, bracciali, ginocchiere, schinieri, fibbie grandi | Meshy: dalla forma di Meshy (il fit lo rende rigido dove serve, es. spallacci); basi: geometria separata su un osso solo, a `ARMOR_CLEAR` dalla pelle |
| **B. Bordo tra due strati** | orli, polsini, scollo, maglia sotto la piastra | spessore vero sul bordo; nello strato morbido di TRELLIS lo strumento manca (esce dalla normal map) |
| **C. Rilievo fine** | sotto il cm: cuciture, borchie, incisioni, trama della maglia | normal map e colore |

- Nel dubbio tra A e C è **A**: dalla camera di gioco conta la sagoma. Pelliccia e pezzi morbidi cuciti (cintura di
  stoffa, toppe) non sono A.
- Ogni voce A: nome, dove sta, osso, quanto sporge (dal concept, in cm), triangoli previsti.
- Elenco A vuoto: dillo (capo davvero liscio, o concept da ritoccare con `asset-edit`).
- Sotto l'elenco la riga **Limiti**: dove il capo inizia e finisce alle giunture, e se rispetta `docs/character.md` →
  «Regole dei capi»; se no, si corregge il concept prima del 3D.
- L'elenco va nel `.txt` del modello approvato (riga `dettagli:`).

Poi `asset-approve` (concept).

## 3. Modello

Segui il riferimento del metodo scelto, per intero:
- **Meshy**: `references/meshy.md` (capo intero: 3a–3c; pezzo rigido: «Pezzo rigido», 3a–3c).
- **Tripo** (capo intero): `references/tripo.md` (forma, colore e PBR di Tripo, `tools/blender/tripo_fit.py`).
- **Tripo, outfit intero in un colpo**: `references/tripo.md` → «Outfit intero in un colpo» (una generazione per tutti
  i capi, `tools/blender/tripo_outfit.py` sul corpo e nei 5 capi, ritocchi alle giunture via MCP, `export_wear`).
- **TRELLIS** (capo morbido): `references/strato-morbido.md` (scultura, mesh pulita + bake, controllo, slim).
- **Basi** (pezzi rigidi): `references/pezzi-rigidi.md` (ricetta, forma in grigio, controllo della forma con l'utente).

## 4. Colore

`references/colore-ultratex.md`: UltraTex dipinge il capo guardando il concept, poi `ultratex_apply_color.py` (ORM,
metallo). Per metodo: Meshy → `references/meshy.md`, «Passo 4. Colore» (pezzo rigido: 4); basi → `references/pezzi-rigidi.md` → «Passi del modello (3a–3c) e del colore».

## 5. Finitura (un comando)

```
python tools/finish_wear.py <capo.glb> wear_<capo>_<outfit> [--v NN]
```
Fa, in ordine (righe `FINISH`):
1. taglio della parte coperta (`split_wear.py`, solo torso e braghe; slot e `hides` letti dal `.tres`);
2. copia in `assets/items/wear/<outfit>/wear_<capo>_<outfit>_male_model_vNN.glb`, con `vNN` = la versione dopo
   l'ultima (mai sopra una esistente). I giri successivi dello **stesso candidato non approvato** riscrivono la sua
   versione con `--v NN`;
3. import di Godot, `.import` col `bone_map` e `texture_map_mode=1` (senza, il capo esplode in gioco), secondo import;
4. `wear_male` del `.tres` sul file nuovo; stampa la versione di prima: se il candidato è scartato si rimette quella e
   si cancellano i file `vNN` (glb, `.import`, texture estratte);
5. `WEAR` (`wear_check.py` sul corpo v07) e `CHECK` (`check_character.gd`).

Deve dare `WEAR ok` (lunghezze alle giunture e parte coperta in `wear_part_<zona>`, pelle che non esce a riposo e in
corsa, metallo sotto `METAL_MAX`) e `CHECK ok` (nomi del corpo, `hides` obbligatori). Le righe `!` sono avvisi da dire
all'utente col numero (triangoli sopra la guida, texture più grandi della rarità). Per slot: torso con manica corta
(fino a 0,50) o almeno fino a 0,545; gambe sotto il taglio (0,435); mani da 0,545 a 0,565 con `hides` "sleeve_end";
piedi con cima tra 0,435 e 0,455 e `hides` "feet", "leg_end"; testa con `hides` "hair". Per `head` e `back` le
lunghezze si guardano a mano.

A mano (o su tutti i capi collegati ai `.tres`): `<B> --background art/blender/characters/char_body_base_male_v07.blend
--python tools/blender/wear_check.py -- <capo.glb> --slot <slot> [--hides a,b]` (o `-- --all`); `timeout 60 <G>
--headless --path . --script tools/godot/check_character.gd` (anche prima di ogni commit con capi o corpo).

Poi l'utente ricarica il progetto in Godot. Se durante il lavoro hai toccato una base, `armor_plates.py`, un modulo
comune o `wear_rules.py`, serve anche `SAME ok` sui capi approvati di quella base (`references/pezzi-rigidi.md`).

## 6. Prova nel viewer

```
<G> --path . res://playground/character_viewer/character_viewer.tscn -- --shot=<scratchpad>/v.png [--outfit=<outfit>] [--wear=<id>,<id>] [--hold=<id>] [--clip=<nome> --time=<s>] [--views=front,right,back,head] [--body=visible|hidden] [--studio]
```
- da solo (`--wear=<id>`), col suo outfit (`--outfit=`) e coi capi di un altro outfit;
- fermo, corsa (`--clip=locomotion_run01 --time=0.2`), un colpo a metà con `--views=threequarter,hands`, la vista
  `game`; da vicino `head`, `torso`, `hands`, `hand_back`, `hand_low`, `feet` (se manca una vista, aggiungila a `VIEWS`
  di `character_viewer.gd`);
- `--studio` per confrontare versioni (la luce del gioco ha le ombre delle nuvole); `--body=visible` mostra dove la
  pelle buca;
- se un altro capo dell'outfit ha ancora un pezzo che passerà a questo, dillo: la sovrapposizione non è un difetto.

Mostra gli screenshot affiancati al concept, poi l'utente lo prova lui: viewer (F6, capo per capo, clip ferma o al
rallentatore), sandbox `playground/sandbox/sandbox.tscn` (F6; **O** veste l'outfit `base`, WASD, 1 piccone, 3 accetta,
Spazio colpo, R raccolta) e gioco (F5, dallo zaino). Il colpo di piccone e accetta va guardato a mano.

## 7. Approvazione e icona (solo con ok esplicito)

Si chiede l'ok solo con `WEAR ok` e `CHECK ok` sul file del passo 5. Poi `asset-approve` (parte "Modelli 3D"), con
queste differenze:
- il file è già al suo posto. `.txt` accanto: origine, comandi con i parametri, risultato (tris, texture, KB, hides),
  riga `WEAR`, riga `dettagli:`, differenze dal concept rimaste, percorsi della versione alta e dei file di lavoro; più
  i dati del metodo (task e crediti di Meshy; seed e prompt_id di TRELLIS; base e ricetta; prompt_id di UltraTex e
  opzioni di `ultratex_apply_color.py`);
- in `art/blender/items/wear/<outfit>/` (solo locale): versione alta `…_male_model_vNN_hires.glb` (prima del taglio),
  mappe UltraTex 4K `wear_<capo>_<outfit>_ultratex_<mappa>_vNN_4k.png`, `.blend` di lavoro, sorgente alta del metodo
  (forma Meshy o scultura TRELLIS);
- `art/catalog.md`, tabella dei capi: Modello `vNN` col metodo in breve;
- svuota l'inbox (`Get-ChildItem -LiteralPath … -File | Remove-Item`).

Poi l'icona con `asset-icon` dalla versione alta (opzioni dei vestiti: `--wear`, `--pair` per guanti e bracciali,
`--arms-down 50` per i torsi a maniche lunghe, `--no-rim`), e l'icona nel `.tres`.

Quando tutti i capi di un outfit sono fatti: «Passata finale dell'outfit» (`references/passata-finale.md`) è da
decidere per gli outfit nuovi.

## 8. Documenti (stessa chat)

- `docs/character.md`: paragrafo del capo (metodo, parametri, hides).
- `CLAUDE.md` → "Stato del lavoro": solo il rimando.
- Questa skill: problemi nuovi e soluzioni nel riferimento del metodo; capo morbido nuovo: riga in «Capi nuovi» di
  `strato-morbido.md`; pezzo o base nuovi: `pezzi-rigidi.md` e la tabella del passo 1.
- Uno standard cambiato (numero di `wear_rules.py`, regola, metodo): `docs/character.md` → «Standard dei capi» e una
  riga nello Storico di `art/style-guide.md`.
