# Style guide — frostborn-like

Fonte unica dello stile visivo. Le skill `asset-*` leggono questo file: **cambia qui, non nei prompt sparsi**.
Ultimo aggiornamento: 2026-12-08 (prima versione, da affinare man mano).

## Direzione artistica

Survival fantasy nordico (vichingo, terre ghiacciate e maledette), camera isometrica dall'alto su mobile.
Riferimenti di **genere** (non da copiare): survival vichinghi per mobile in stile "stylized-realistic", fantasy medievale tipo Skyrim, realismo "leggibile" alla Crimson Desert.

- **Realismo moderato**: materiali credibili (legno con venature, ferro battuto, cuoio cucito, pietra scheggiata), proporzioni reali, ma forme **semplificate e un po' massicce** per leggersi da lontano su uno schermo piccolo.
- **Leggibilità prima del dettaglio**: sagoma chiara, poche parti grandi, niente micro-ornamenti. Un oggetto si deve riconoscere a 64 px.
- **Usura**: tutto è fatto a mano e usato: graffi, bordi consumati, legno scurito. Niente di lucido o nuovo di fabbrica.
- **Palette**: toni naturali e un po' desaturati; legno bruno caldo, metalli grigio-bluastri, cuoio marrone-rossiccio. Il colore saturo è riservato a materiali speciali (oro, cristalli, magia).
- **Niente**: testo, loghi, cartoon/chibi, cel-shading marcato, look plasticoso, sci-fi.

## Prompt — blocchi fissi

Ogni prompt di concept = `[oggetto]` + `STYLE_OBJECT` + `FRAMING`.
Non nominare giochi esistenti nei prompt: descrivere solo le qualità visive.

**STYLE_OBJECT**
> stylized-realistic 3D game asset for a dark nordic fantasy survival game, believable hand-crafted materials, simplified chunky readable shapes, subtle wear and scratches, painterly textures, muted natural colors

**FRAMING** (concept di oggetti singoli)
> single object, whole object visible and centered, three-quarter view, soft studio lighting, isolated on plain light grey background, no text, no snow, no ice, clean silhouette

Varianti di inquadratura (da usare quando serve):
- per **TRELLIS / 3D**: preferire vista frontale o 3/4 con l'oggetto intero, senza ombre forti né oggetti accanto.
- per **icone inventario**: NON dal concept. Render del modello 3D finale (una per variante di materiale) in Blender con un set fisso uguale per tutte: stessa camera 3/4, stessa luce, sfondo trasparente, 256 px, leggibile a 64 px. Il concept ritagliato solo come segnaposto finché il 3D non esiste.

Neve e ghiaccio non fanno parte dell'oggetto base: si aggiungono come variante/ambiente se serve.

## Materiali (frasi per prompt e varianti)

| id | frase prompt |
|---|---|
| `wood` | made of rough carved wood with visible grain |
| `stone` | made of rough chipped grey flint stone lashed with rope |
| `bone` | made of pale weathered bone |
| `iron` | made of dark forged iron with hammer marks |
| `steel` | made of polished but worn steel |
| `gold` | made of worn gold with soft warm shine |

Manici/impugnature standard: `brown wooden handle wrapped in leather straps with small rivets`.

## Categorie asset (attuali)

- `items/tools` — piccone, accetta, … (strumenti per raccogliere risorse)
- `items/weapons` — armi
- `environment/trees`, `environment/plants` (erba, cespugli), `environment/rocks`, `environment/ores` (minerali)

Si aggiungono categorie quando serve la prima risorsa (vedi `art/README.md`).

## Modelli e workflow

- Concept da testo: FLUX.2 Klein 4B distilled fp8, 4 step, 1024², batch 4 — `comfy/workflows/klein4b_t2i.json`.
- Modifiche a un'immagine: FLUX.2 Klein 4B Image Edit — `comfy/workflows/klein4b_edit.json`.
  Istruzione = cosa cambiare + "Keep everything else exactly the same: same shape, pose, colors, lighting and background."

## Storico decisioni

- 2026-12-08 — niente neve/ghiaccio sugli oggetti base (richiesta utente sul piccone).
- 2026-12-08 — per modificare un'immagine si usa Image Edit, non si rigenera da zero (rigenerare cambia la forma).
- 2026-12-08 — icone inventario = render del modello 3D finale con set fisso in Blender, non il concept ritagliato (il concept non corrisponde al modello e non esiste per le varianti di materiale). Ogni oggetto da inventario deve avere l'icona; stato tracciato in `art/catalog.md`.
