---
name: asset-hair
description: Crea capelli e barba del PG (acconciatura nuova, barba nuova o tutte e due) dal concept fino al gioco - un concept unico su testa-manichino grigia, TRELLIS.2 come scultura, gusci ricavati dalla testa e cotti con colore e normali (tools/blender/bake_hair.py), sfumatura dipinta nella pelle, colore regolabile dal materiale, prova nel viewer e approvazione. Usala quando l'utente dice "nuovi capelli", "un'altra barba", "acconciatura", "capelli lunghi", "barba lunga", "fammi una treccia", "rifai i capelli", "i capelli si staccano dalla testa", "la barba copre la bocca", anche senza nominare la skill. Per copricapi ed elmi usa asset-outfit; per la pelle del corpo tools/blender/skin_body.py.
---

# asset-hair

Da un concept a `assets/characters/human/hair/char_hair_<nome>_model_vNN.glb` e
`assets/characters/human/beard/char_beard_<nome>_model_vNN.glb`, montati da `CharacterAppearance` (`hair`, `beard`,
`hair_color`). Provato una volta end-to-end il 2026-12-11 (capelli `short` e barba `boxed` v01); v02 rifatti sul corpo
v09 il 2026-12-16 (stessa scultura). Dettagli e numeri in `docs/character.md` → Piano, punto 6, e «Corpo v09».

**Dal 2026-12-22 per tagli corti si parte da `tools/blender/hair_cards.py`** (v03: guscio + ciocche calcolati sulla testa, senza
concept né TRELLIS, ~20 s; comando nella testata). Taglio e contorni: `HAIR_LINE`, `BEARD_LINE`, spessori e file di ciocche.
Nell'import dei PNG estratti: `compress/mode=2`, e `compress/normal_map=1` per la normal. Il metodo qui sotto resta per trecce e capelli lunghi.

## Perché questo metodo (non cambiarlo senza motivo)

- **Concept unico su testa-manichino grigia**, non capelli e barba da soli: i concept separati davano teste finte,
  ciocche a punte, barba lunga e baffi arricciati; sulla testa i due pezzi nascono già combacianti alle basette.
- **Gusci ricavati dalla testa del corpo pieno** (come la cuffia, rigidi su `B-head`), spinti fino alla superficie dei
  capelli della scultura: TRELLIS usato come mesh è a doppia parete e pesante. Il dettaglio arriva dal bake.
- **Allineamento a punti fissi** (cima dei capelli = cranio + 2 cm, fondo della barba = mento − 3,5 cm, centro della
  testa): l'ICP con la scala libera rimpiccioliva la scultura fino a farla stare sulla faccia.
- **Taglio lungo una curva** del campo capelli/pelle levigato: prendendo facce intere il bordo veniva a gradini.
- **Colore in grigio chiaro**, tinto nel gioco da `hair_color`: una texture per tutti i colori.
- **Copricapi**: i capelli spariscono (`"hair"` in `hides`, deciso con l'utente), la barba resta.

## 0. Concept

Comandi di `asset-concept` (`server_info`, `prep.py t2i`, batch 4, inbox `art/_inbox/char_hair_<nome>/`). Prompt di
partenza: `art/concept/characters/hair/char_hair_beard_short_concept_v01.txt`. Regole:
- "head and neck bust … made of smooth plain light grey clay with no skin colour, calm neutral face with closed mouth
  and closed eyes": la pelle grigia separa capelli e argilla per colore (`hair_pixels`: scuro o saturo = capello).
- Capelli e barba **scuri o saturi** (con capelli grigi o biondi chiari la separazione dal grigio non regge: va
  rivista `hair_pixels`), **vicini alla testa**, a grosse ciocche morbide; vieta per nome punte, trecce, perline,
  baffi arricciati se non voluti.
- "cut cleanly at the base of the neck, no shoulders, no clothes, no stand", "front three-quarter view", "floating, no
  shadow".
Scarta (e dillo con il motivo): teste colorate come pelle, capelli lontani dal cranio, pezzi staccati, ombre a terra.
Approvazione con `asset-approve` in `art/concept/characters/hair/`.

## 1. TRELLIS.2

`upload_file` del concept, poi direttamente l'alta (la forma si sceglie dal concept):
`python comfy/tools/prep3d.py --image <concept>.png --prefix frostborn-like/char_hair_<nome>_3d_c1_hires --seed 100 --tris 60000 --tex 2048`,
`run_workflow` su `comfy/workflows/trellis2_i2m.json`, `job` wait (anche 20 minuti con ComfyUI condiviso). Copia in
`art/_inbox/char_hair_<nome>_3d/raw_c1_hires.glb` e anteprima con `tools/blender/preview_model.py`.

## 2. Gusci e bake (`tools/blender/bake_hair.py`)

```
blender.exe --background art/blender/characters/char_body_base_male_v09.blend --python tools/blender/bake_hair.py -- \
    Z:/…/art/_inbox/char_hair_<nome>_3d/raw_c1_hires.glb Z:/…/art/_inbox/char_hair_<nome>_3d \
    --hair char_hair_<nome> --beard char_beard_<nome> \
    --game char_body_base_male_v09_skin_game --full char_body_base_male_v09 [--check Z:/…/check.blend]
```
~3 min. Prima volta con `--check` (solo allineamento e gusci) e un render di controllo con la scultura accanto.
Righe del log da leggere:
- `HAIR scultura: … % capelli` (busto v01: 57%);
- `HAIR punti fissi: cranio 1.850 mento 1.613 scala …, scarto argilla mediano …` (corpo v09, v02: scala 0,395; v01:
  scarto 1,7 cm; molto di più = scultura storta o classificazione sbagliata);
- `HAIR bocca a … m` (v02: 1,666; se è all'altezza degli occhi ha preso le palpebre);
- `HAIR hair/beard: N → M triangoli, spessore mediano …` (v01: capelli 862, barba 600; tetti in `TRIS`).
Escono `<nome>_cand.glb` (bake 1024), le texture, `hair_work.blend` e `skin_stubble.npy`.

Zone fisse per il viso (costanti in testa allo script, pensate per barba corta con baffi): `LIPS` (labbra libere),
`MOUSTACHE` (baffi, raccordi agli angoli della bocca e mento pieno forzati a pelo: lì la scultura era argilla),
`HAIR_TOP`/`BEARD_DROP` (punti fissi). **Barba lunga, senza baffi o senza barba** → vanno rese opzioni e annotate qui.

## 3. Pelle

```
blender.exe --background art/blender/characters/char_body_base_male_v09.blend --python tools/blender/skin_body.py -- \
    v09 v09 --stubble Z:/…/skin_stubble.npy
```
Rifà la pelle v09 con barba corta e attaccatura sfumate sotto il bordo dei gusci (`STUBBLE` = forze) ed esporta
`char_body_base_male_model_v09.glb`. Il colore della barba dipinta è fisso (bruno scuro): con capelli chiari va tinto.
Un solo corpo per tutte le acconciature: se ne convivono più d'una, la maschera va unita o resa leggera.

## 4. Gioco

1. `slim_model.py <cand>.glb <slim>.glb --tex 512` per capelli e barba.
2. Copia in `assets/characters/human/hair/char_hair_<nome>_model_vNN.glb` e `…/beard/char_beard_<nome>_model_vNN.glb`.
3. `Godot…console.exe --headless --path . --import`, poi nel `.import` sostituisci tutto da `[params]` in giù con
   quello di `assets/characters/human/hair/char_hair_short_model_v02.glb.import` (retarget `humanpack_bone_map.tres`:
   senza, la mesh non si lega a `Head`) e reimporta.
4. `hair`/`beard` nell'aspetto di `game/player/player.tscn` e `playground/character_viewer/character_viewer.tscn`
   (ext_resource con l'uid del `.import`). Di' all'utente di ricaricare il progetto nell'editor.
5. Prova: `Godot…console.exe --path . res://playground/character_viewer/character_viewer.tscn -- --shot=<scratchpad>/h.png --views=head,threequarter,back`
   e con `--outfit=runekeeper` (capelli spariti sotto l'elmo); `tools/godot/check_character.gd` → `CHECK ok`. Corsa e
   colpi li guarda l'utente (F6).

## 5. Approvazione (solo con ok esplicito)

`asset-approve` (parte "Modelli 3D"): `.txt` accanto a ogni glb (origine, seed, prompt_id, comando, punti fissi,
risultato); solo in locale in `art/blender/characters/human/hair|beard/`: `…_model_vNN_hires.glb` (il `cand`),
scultura TRELLIS, `.blend` di lavoro, `skin_stubble` `.npy`. Catalogo `art/catalog.md`, `docs/character.md`, riga di
stato in `CLAUDE.md`. Niente icona (non sono oggetti da inventario).

## Problemi noti

- **ICP che rimpicciolisce la scultura** (scala ×0,19, poi ×0,187 anche nei due versi): sostituito dai punti fissi.
- **Collarino e falda grigio scuro alla base del busto** presi per capelli: la cima e il fondo usano i quantili 0,999
  e 0,03 dei capelli, la falda è esclusa dalla fascia del centro.
- **Bordo a dente di sega** (testa da gioco) e **a scaletta** (testa densa a facce intere) → taglio lungo la curva a
  0,5 del campo levigato (`iso_cut`, `SMOOTH`).
- **Barba lungo il collo fino alle clavicole**: dal collo il raggio verso fuori prendeva la barba sopra → collo sotto
  il mento escluso.
- **Capelli che sporgono dalla scultura** tra le ciocche → guscio 3 mm dentro (`INSET`).
- **Baffi sul labbro / baffi spariti / mento nudo**: dalla bocca i raggi prendevano argilla (faccia della scultura
  1,7 cm fuori) → zone fisse `LIPS` e `MOUSTACHE`. La bocca si cerca tra mento e naso (senza limite vincono le palpebre).
- **Capelli fuori dalla cuffia** dietro e ai lati → `hides = ["hair"]` nei copricapi (obbligatorio per lo slot testa in
  `check_character.gd`); il viewer li nasconde in `_apply_body_mode`.
- `rm` con `*` dentro una cartella relativa è bloccato dal controllo di sicurezza: percorso assoluto.

Se qualcosa va in errore e trovi la soluzione, aggiorna questa sezione (vedi CLAUDE.md).
