---
name: asset-hair
description: Crea capelli, barbe e visi del PG e della gente del gioco, senza crediti e senza immagini generate - acconciature e barbe disegnate da script sulla testa (tools/blender/hair_styles.py, una texture unica), ombra dei peli e pelle (skin_body.py), un viso diverso sullo stesso corpo (face_variant.py), foto con la luce del gioco (head_sheet.gd), ritratti e approvazione. Usala quando l'utente dice "nuovi capelli", "un'altra barba", "acconciatura", "capelli lunghi", "barba lunga", "fammi una treccia", "rifai i capelli", "i capelli si staccano dalla testa", "la barba copre la bocca", "cambia la faccia", "un viso per …", "sembrano tutti uguali", "un viso da donna", "più vecchio", anche senza nominare la skill. Per copricapi ed elmi usa asset-outfit.
---

# asset-hair

Provato fino al gioco il 2026-12-25: sei acconciature, quattro barbe, cinque visi. Tutto da script, ~20 s a modello.
Storia e scelte: `docs/character.md` → «Capelli, barbe e visi». Partire da un concept disegnato si può ancora:
`references/scultura-trellis.md` (metodo di riserva).

| Cosa | Dove |
|---|---|
| Texture dei peli, una per tutti | `tools/hair_atlas.py` → `assets/characters/human/hair/char_hair_color_v01.png`, `…_normal_v01.png`, materiale `char_hair_material.tres` |
| Acconciature e barbe | `tools/blender/hair_styles.py`, elenco in `STYLES` |
| Viso diverso sullo stesso corpo | `tools/blender/face_variant.py` |
| Pelle, sopracciglia, ombra dei peli | `tools/blender/skin_body.py` |
| Foto con la luce del gioco | `tools/godot/head_sheet.gd` |

Perché così: TRELLIS sul pelo non funziona, le ciocche scolpite si impastano quando si riducono. Il volume lo dà un guscio
calcolato sulla testa, il dettaglio le ciocche piatte sopra e la texture; niente trasparenza (alfa a soglia), quindi costa
poco sul telefono. I colori li dà il materiale (`CharacterAppearance.hair_color`).

I comandi con `<corpo>.blend` cercano `art/blender/characters/` nella cartella principale: da un worktree si passa
`FROSTBORN_ROOT=<cartella con art/ e assets/>`.

## 1. Taglio o barba

```
blender.exe --background art/blender/characters/char_body_base_male_v10.blend --python tools/blender/hair_styles.py -- \
    <cartella> --only hair_short,beard_boxed --version v04 [--shot foglio.png --atlas assets/characters/human/hair --tint .33,.23,.17]
```
- Prima `--shot` (foglio da sei lati, non esporta), poi senza per i `.glb`. Budget: capelli 1.000–2.200 triangoli, barbe 600–1.700.
- Un taglio nuovo è una funzione in `STYLES`. I pezzi: `dome` / `drape` (foglio di pelo dalle linee del cranio o libero),
  `scalp_shell` (guscio), `fill` (righe di ciocche), `gathered` (capelli raccolti in un punto), `braid`, `bundle` (coda),
  `tie`, `wisp` (ciocca che sfugge). Il numero in `STYLES` è il seme: stesse ciocche a ogni lancio.
- Quello che pende (`m.hang`) si divide il peso fra testa, collo e petto.
- Le misure si adattano da sole a un'altra testa: con `--full <oggetto>` si costruisce su quella.

## 2. Pelle

Sotto il bordo ci vuole l'ombra dei peli, se no sembra una parrucca. Cambiando taglio o barba si rifà:
```
… hair_styles.py -- <cartella> --only hair_short,beard_boxed --stubble <maschera>.npy
… skin_body.py -- v10 v10 --tex 1024 --maps art/blender/characters/char_body_base_male_v10_maps.npz --stubble <maschera>.npy
```
`--hair r,g,b` è il colore di sopracciglia, ciglia e ombra (uguale ai capelli, un po' più scuro); `--brow eyebrow001…012`;
`--lips 0…1` quanto si spengono le labbra della foto (uomo 0,6, donna 0,25); `--texture-only <png>` per provare senza esportare.

## 3. Un viso diverso

```
blender.exe --background art/blender/characters/char_body_base_male_v09.blend --python tools/blender/face_variant.py -- \
    v09 char_body_folk_<nome> v01 --macros gender=0,age=.5,weight=.5 --targets lr-eye-scale-incr=.4,head-oval=.4
```
- Senza `--factory-startup` (serve MPFB). Cambia solo la testa: dal collo in giù stessi vertici, quindi vestiti e gesti valgono.
- Donne dal v09 (spalle e collo più sottili), uomini dal v10. `gender=0` basta per un viso femminile; l'età giusta la danno
  insieme `age` e la foto della pelle (`young_…`, `middleage_…`, `old_caucasian_female|male`).
- I nomi dei tratti sono i file `.target` di MPFB; `lr-` davanti vale per i due lati. Pesi fra 0,15 e 0,5: oltre, caricatura.
- Poi, sul `.blend` che ne esce: maschera, pelle con `--prefix char_body_folk_<nome>` e capelli con `--full char_body_folk_<nome>_v01`.
  Le ricette dei cinque visi sono nei `.txt` accanto ai modelli.

## 4. Nel gioco

1. `.glb` in `assets/characters/human/hair|beard|body/`. `.import` accanto, con `[params]` copiati da
   `char_hair_short_model_v04.glb.import` (retarget `humanpack_bone_map.tres` e materiale condiviso) o, per un corpo, da
   `char_body_base_male_model_v10.glb.import`; poi due giri di `--import`.
   Un corpo si porta dietro una copia degli occhi del PG: prima dell'import `python tools/glb_share_image.py <file.glb> char_eyes
   char_body_base_male_model_v10_char_eyes_v10.png`. La pelle estratta resta intera (quattro volte la memoria video): nel suo
   `.import` `compress/mode=2` e `detect_3d/compress_to=0`, poi un altro `--import`.
2. Corpo nuovo: `<nome>_profile.tres` copiato da quello di partenza con la `scene` nuova. `check_character.gd` → `CHECK ok`.
3. Chi lo porta: `appearance` della scena (`player.tscn`, `character_viewer.tscn`, `game/world/folk/people/`, nemici).
   Una scena che eredita da un'altra eredita anche la testa: controllare chi estende quella toccata.
4. Foto: `tools/godot/head_sheet.gd` (persone vere, o tagli provati addosso al PG con `--who`), poi il viewer con gli outfit.
   Guardare sempre anche `game` (dalla camera alta) e una luce di sera (`--air=night`).
5. Abitanti: ritratto con `make_folk_portraits.gd -- <id>`.

## 5. Approvazione (solo con ok esplicito)

`.txt` accanto a ogni `.glb` (comando esatto, risultato, chi lo porta), `art/catalog.md`, `docs/character.md`. Niente icona.

## Problemi noti

- **Capelli chiari che diventano azzurri o verdi in ombra**: la luce d'ambiente è fredda. Bianco 0,95/0,90/0,80, grigio
  0,56/0,49/0,41, biondo 0,84/0,62/0,36.
- **Vertici spariti o NaN** in coda e trecce: pezzi allungati fuori dalla portata delle ossa restavano senza peso.
  I passi del percorso vanno a `frame`, e si controlla che ogni vertice abbia un peso.
- **Fessura in mezzo ai baffi o ai lati della coda**: le due metà devono sovrapporsi di qualche millimetro.
- **La fronte sembra alta** nelle acconciature raccolte da donna: attaccatura più bassa (`low` di `gathered`) e una ciocca libera.
- **Pelle color porcellana**: `skin_color` 0,94–0,97 / 0,80–0,83 / 0,70–0,74 per le donne, 0,93–0,95 / 0,82 / 0,75 per gli uomini.
- **Capelli fuori dalla cuffia** dietro e ai lati → `hides = ["hair"]` nei copricapi (obbligatorio per lo slot testa in
  `check_character.gd`); la barba resta.

Se qualcosa va in errore e trovi la soluzione, aggiorna questa sezione (vedi CLAUDE.md).
