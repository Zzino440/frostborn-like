# Style guide — frostborn-like

Fonte unica dello stile visivo. Le skill `asset-*` leggono questo file: **cambia qui, non nei prompt sparsi**.
Ultimo aggiornamento: 2026-12-08 (prima versione, da affinare man mano).

## Direzione artistica

Survival fantasy nordico (vichingo, terre ghiacciate e maledette), camera isometrica dall'alto su mobile.
Riferimenti di **genere** (non da copiare): survival vichinghi per mobile in stile "stylized-realistic", fantasy medievale tipo Skyrim, realismo "leggibile" alla Crimson Desert.

- **Realismo moderato**: materiali credibili (legno con venature, ferro battuto, cuoio cucito, pietra scheggiata), proporzioni reali, ma forme **semplificate e un po' massicce** per leggersi da lontano su uno schermo piccolo.
- **Leggibilità prima del dettaglio**: sagoma chiara, poche parti grandi, niente micro-ornamenti. Un oggetto si deve riconoscere a 64 px.
- **Usura**: tutto è fatto a mano e usato: graffi, bordi consumati, legno scurito. Niente di lucido o nuovo di fabbrica.
- **Palette dell'interfaccia**: fredda e chiara contro le icone calde, **un solo accento, azzurro ghiaccio** `#8fd6f2`; ogni colore ha un significato solo → «Interfaccia».
- **Niente**: testo, loghi, cartoon/chibi, cel-shading marcato, look plasticoso, sci-fi.

### Direzione: il focolare contro il freddo

Scelta dell'utente del 2026-12-22; costruita lo stesso giorno sulla branch `feature/direzione-artistica`, da confermare giocando. Come funziona nel gioco: `docs/world.md` → «Atmosfere» e «Neve». Foto di partenza in `art/concept/style/focolare_contro_freddo/`; foto di oggi con `tools/godot/style_shot.gd`.

- **Idea**: la base è calda e sicura; più ci si allontana, più il mondo è freddo, spento e buio. Il caldo lo portano solo il fuoco, le torce e il PG: il colore ha un significato. Da Frostborn forme e leggibilità, da Diablo 4 luce e atmosfera. Riferimenti confermati dall'utente il 2026-12-23: Enshrouded, Diablo, Frostborn, sempre attenti alle prestazioni.
- **Fisso ovunque**: scala e dettaglio del terreno (texture più fitte e più morbide di oggi), forme, materiali, colori di base poco saturi, PG sempre leggibile e punto più caldo della scena, luce calda contro ombre fredde.
- **Cambia con ora, meteo e zona**: solo luce e aria (sole, luce ambiente, nebbia, neve, pioggia). Le texture restano neutre: l'atmosfera non si dipinge nei colori.

Regole per tenerla coerente in ogni luogo (2026-12-22):
- **Suolo calmo, figure leggibili**: il terreno ha poco contrasto (grana al 60%, saturazione 0,7) e macchie larghe e morbide prese da una texture senza giunture; mai rumore calcolato nello shader (si vedevano i quadrati).
- **Legno e pelli si dipingono caldi e un po' scuri** (2026-12-25): col cielo coperto la luce d'ambiente è azzurra, quindi un legno grigio esce blu e uno appena bruno esce grigio. Rosso/blu del colore medio: 1,1 = blu in gioco, 1,4 = grigio, 1,7–1,9 = bruno. Si giudica in gioco, mai in Blender.
- **Verdi spenti, legno morto grigio**: una sola tavola di tinte per tutte le piante, `TINTS` in `tools/godot/import_vegetation.gd`; una pianta nuova si aggiunge lì, non si ritinge zona per zona.
- **Misure delle piante rispetto al PG (1,85 m)**: felci al ginocchio, ginepro alla coscia (~0,7 m, largo ~1,55 m; dal 2026-12-24), altri cespugli fino alla vita (0,75–1,5 m), cespuglio di bacche a metà coscia (~0,65 m, largo ~1,1 m; dal 2026-12-24), ciuffo di fibre sotto la vita (~0,9 m, largo ~1,45 m; dal 2026-12-25, foglie a nastro con fili chiari che si staccano, mai spighe: sembrava grano), funghi al polpaccio (gruppetto ~0,35 m, largo ~0,6 m; dal 2026-12-25, più grossi del vero: si raccolgono, e a misura vera dalla camera erano un puntino).
- **Ogni cosa tocca terra**: felci e piante si scuriscono al piede (`foot` in `wind_sway.gdshaderinc`), gli oggetti bassi seguono la pendenza e affondano di quanto sporgono (`Ground.lie`, `Ground.overhang_box`).
- **La neve ricopre, non colora**: si posa a strati sopra il suolo, dove ha un motivo per stare (contro le rocce, sottovento, poca sotto le chiome).
- **Il caldo sta vicino al fuoco**: anche nei tumuli la luce delle torce si spegne verso il grigio della pietra; mai una stanza tutta arancione, il PG in cuoio ci si perde. Nessuno è una sagoma nera: i vestiti scuri si schiariscono con la tinta (`wear_tint` sopra 1).
- **Ogni fuoco è grande quanto quello che brucia** (2026-12-31, richiesta dell'utente sulle torce dei tumuli): 45 cm su una torcia, 55 su una cesta di ferro, 9 su una candela. A riempire la stanza è la luce sulla pietra, non la fiamma.
- **La pietra sotto terra ha la stessa cura del suolo di fuori** (2026-12-31, richiesta dell'utente: «un aspetto più naturale come il fuori anche i dungeon»; regole di Claude, da confermare):
  - le **lastre sono più chiare della terra** che le tiene, circa il doppio: è quella differenza a fare il pavimento, non le fughe disegnate;
  - quello che ricopre la pietra (**muschio, brina, fuliggine**) ha una grana sua, cresce dalle crepe e sta dove non si passa; mai una tinta piatta stesa sopra;
  - il **bagnato brilla negli avvallamenti**, non su tutta la chiazza; l'acqua ferma è scura e appena increspata;
  - la **brace sono fessure accese fra carboni neri**, il metallo fuso si rompe a chiazze sotto una crosta scura all'orlo: mai un piano arancione tutto uguale, che da lontano è un disco. Quella che sta sotto una grata è rosso cupo, e diventa viva solo quando avvisa;
  - **niente finisce con una riga**: terra ai piedi dei muri, detriti attorno a pilastri e massi, un orlo sfrangiato fra un materiale e l'altro;
  - la **pelliccia** è fatta di ciocche sottili con la punta chiara: file regolari di peli larghi sembravano scaglie di corteccia.
- **Tinte di zona leggere**: `ground_tint` corregge il suolo, non lo colora (la Gola era arancione acceso).
- **Alberi naturali, mai a blocchi** (2026-12-30): chioma e neve senza sagome squadrate, ogni fronda esce da un ramo e ogni ramo dal tronco, il piede si perde nel suolo, il ceppo è quello dello stesso albero. Si giudicano accanto a foto di alberi veri, da vicino, in movimento e con la neve.
- **La neve sta in mezzo alla foglia, le punte restano verdi** (2026-12-30): cuscini con l'ombra sotto il bordo, mai un velo uguale su tutta la pianta. Vale per alberi, felci e cespugli.
- **Quello che cresce prende il colore del suolo** (2026-12-23): erba, erica, sassi e rametti in volume nascono dalla texture che hanno sotto, a macchie e più fitti contro rocce e tronchi; mai sopra ciò che si raccoglie (`GroundCover`).
- **Una sagoma da ricordare per ogni terra** (2026-12-23): un luogo solo, grande, che si riconosce dall'alto e in controluce (colosso, ossa, vecchio pino, nave, campo, cerchio di pietre).
- **Niente sangue**: i non morti si sgretolano in polvere e lasciano ossa, bestie e uomini restano dove cadono.
- **Il fuoco azzurro è dei morti** (2026-12-25): ghiaccio, stretto, solo al buio e solo sopra un tesoro. Freddo di colore perché non scalda: un fuoco caldo resta sempre un posto sicuro.
- **L'acqua è scura** (2026-12-25): le pozze hanno il bordo netto e riflettono un cielo spento; chiare sembrano neve o brina.
- **Atmosfere dalla stessa tavolozza**: coperto, pioggia, temporale, tramonto, notte (blu e leggibile, mai nera), nevicata, bufera. Eventi futuri: un solo colore fuori tavolozza (aurora verde, luna rossa) e qualche momento di respiro (alba limpida, radura al sole).

## Prompt — blocchi fissi

Ogni prompt di concept = `[oggetto]` + `STYLE_OBJECT` + `FRAMING`.
Non nominare giochi esistenti nei prompt: descrivere solo le qualità visive.

**STYLE_OBJECT**
> stylized-realistic 3D game asset for a dark nordic fantasy survival game, believable hand-crafted materials, simplified chunky readable shapes, subtle wear and scratches, painterly textures, muted natural colors

**FRAMING** (concept di oggetti singoli)
> single object, whole object visible and centered, three-quarter view, soft studio lighting, isolated on plain light grey background, no text, no snow, no ice, clean silhouette

**FRAMING_WEAR** (concept di vestiti e outfit, categoria `wear`: il PG vestito, fronte e retro nella stessa immagine)
> character turnaround sheet, the same character shown twice side by side, full body front view on the left and full body back view on the right, standing straight in a relaxed A-pose with arms slightly away from the body, feet slightly apart, whole figure visible from head to feet, orthographic view, soft studio lighting, isolated on plain light grey background, no text, no snow, no ice, clean silhouette

**FRAMING_WEAR_PIECE** (concept di un singolo capo, input per TRELLIS.2: il capo da solo, vuoto, con la forma che avrebbe indossato dal PG nella posa di riposo del corpo, braccia in T)
> single garment only, worn by an invisible ghost mannequin so the garment keeps its full 3D volume and is hollow inside, no body, no head, no hands visible, sleeves stretched straight out horizontally to the sides, front view, whole garment visible and centered, soft studio lighting, isolated on plain light grey background, no text, no snow, no ice, clean silhouette

**WEAR_LAYERS** (da aggiungere alla descrizione di outfit e capi che hanno pezzi sovrapposti, con i pezzi veri del capo al posto di quelli d'esempio)
> built in clearly separate layers, thick separate steel shoulder plates overlapping the mail sleeves, raised riveted edges casting a shadow on the layer below, a wide leather belt worn over the plates, each piece with visible thickness

**WEAR_LIMITS** (lunghezze dei capi, `docs/character.md` → «Regole dei capi»: nella descrizione di ogni capo le frasi degli slot che tocca, in quella dell'outfit l'ultima)
- torso: > hem ending at mid-thigh, well above the knees, covering the waistband of the trousers; long sleeves reaching the wrists with slim cuffs made to be tucked under the gloves
  (oppure, maniche corte: > short sleeves ending just below the elbows, bare forearms)
- mani: > gloves or bracers covering the wrist and the lower half of the forearm, worn over the sleeve cuffs
- gambe: > trousers reaching the ankles, slim where they are tucked into the boots, waistband hidden under the tunic
- piedi: > tall boots reaching the upper shin just below the knee, worn over the trousers (niente scarpe basse; gli schinieri sono degli stivali)
- outfit: > clean layered joints: the gloves cover the sleeve cuffs, the boots cover the trousers up to just below the knee, the tunic covers the waistband of the trousers down to mid-thigh
- testa: da fissare con il primo elmo.

Il capo si descrive copiando forma, materiali e colori dal concept dell'outfit approvato (`art/concept/items/wear/<outfit>/`), così i capi restano coerenti tra loro.

Varianti di inquadratura (da usare quando serve):
- per **TRELLIS / 3D**: preferire vista frontale o 3/4 con l'oggetto intero, senza ombre forti né oggetti accanto.
- per **icone inventario**: NON dal concept. Render del modello 3D finale (una per variante di materiale) in Blender con un set fisso uguale per tutte: stessa camera 3/4, stessa luce, sfondo trasparente, 256 px, leggibile a 64 px. Il set è `tools/blender/render_icon.py` (asse lungo dell'oggetto a 45°, testa in alto a destra, rollio 30°, camera ortografica frontale 15° dall'alto, luce key/fill/rim, senza contorno), dalla versione alta del modello. Vestiti: `--wear` (capo dritto di 3/4 invece della diagonale; paio di fasce/guanti affiancati con `--pair`), il resto del set uguale. Arredi della base (banco, fucina, baule): `--prop` (dritto di 3/4, camera a 30° dall'alto per vedere il piano). Il concept ritagliato solo come segnaposto finché il 3D non esiste.

Neve e ghiaccio non fanno parte dell'oggetto base: si aggiungono come variante/ambiente se serve.

## Texture del terreno (tileabili)

Prompt texture = `TEXTURE_HEAD` + `[superficie]` + `STYLE_TEXTURE`. Prefisso file `ground`, cartella `environment/ground`.

**TEXTURE_HEAD**
> seamless tileable ground texture, top-down orthographic view looking straight down at the ground, flat surface filling the whole image,

**STYLE_TEXTURE**
> stylized-realistic hand-painted game texture for a dark nordic fantasy survival game, painterly details, muted natural colors, even flat diffuse overcast lighting, no cast shadows, no strong highlights, uniform density across the whole image, no perspective, no horizon, no sky, no large objects, no text, no snow

Superfici della prima mappa (frase `[superficie]`):

| id | frase |
|---|---|
| `grass` | dense short meadow grass, soft green and olive tones with slight yellow variation, small clover patches, a few tiny scattered pebbles |
| `dirt` | compacted bare earth, dry packed brown soil with subtle fine cracks, many small scattered pebbles and tiny stones, a few small dry grass blades, warm muted brown and grey-brown tones |
| `forest_floor` | coniferous forest floor, dark damp soil covered by a dense even layer of fallen brown pine needles and small dry leaves in muted brown and dull orange, scattered small patches of dark green moss, a few tiny twigs, no grass |
| `gravel` | rocky ground of loose pale grey limestone gravel, many small angular stones of mixed small sizes packed among a little grey-brown earth, a few tiny dry grass blades, cool light grey and grey-brown tones, no moss |
| `rock` | bare weathered grey limestone bedrock surface, flat rough stone with fine cracks and shallow pits, subtle tonal variation in cool light and mid grey with faint ochre stains, a few tiny pale lichen spots, no plants |

**Superfici dei tumuli** (negli shader dei tumuli, non in Terrain3D): in testa «seamless tileable texture, top-down orthographic view looking straight down, flat surface filling the whole image,», in coda `STYLE_TEXTURE` senza la luce («even flat diffuse overcast lighting…») per ciò che arde da sé.

| id | frase |
|---|---|
| `melt` (metallo fuso) | the surface of slowly flowing molten iron in a foundry channel, irregular rafts of black cooled slag crust of very different sizes drifting on bright glowing orange-yellow molten metal, thin glowing cracks branching through the rafts, crumbly matte charcoal crust with fine ropey wrinkles, deep red only where the crust is thin → `tools/barrow_melt_tex.py` |

Flusso (provato sull'erba, 2026-12-08):
1. t2i Klein batch 4 → scegliere il candidato più **uniforme** (niente chiazze chiare o ciuffi grandi: ripetuti diventano motivi). Si giudica sull'anteprima ripetuta.
2. `python comfy/tools/tile.py make <cand> <..._albedo_v01.png>` → senza giunture; controllo con `tile.py preview` (3×3).
3. `python comfy/tools/pbr.py <..._albedo_v01.png> --pack-dir assets/environment/ground/<superficie>` → `_height`, `_normal` (OpenGL/Y+, come Godot), `_roughness`, tutte tileabili, accanto all'albedo; in `assets/` le due immagini RGBA per Terrain3D (`_albedo_height`, `_normal_roughness`).
4. Approvazione: sorgenti (candidato + 4 mappe + `.txt`) in `art/concept/environment/ground/<superficie>/`, versioni impacchettate in `assets/environment/ground/<superficie>/`, riga in `art/catalog.md`.
5. Import in Godot: nei due `.png.import` `compress/mode=2` (VRAM), `mipmaps/generate=true`, `compress/normal_map=2` (altrimenti la roughness nell'alfa si perde), `detect_3d/compress_to=0`. Prova in `playground/terrain_test/` (aggiungere la texture a `game/world/terrain/terrain_assets.tres`).
Nomi: `ground_<superficie>_<variante>_<mappa>_v01.png` (mappa = albedo, normal, roughness, height).

Le mappe normal/roughness/height si ricavano dall'albedo (non si generano): l'albedo non deve avere ombre o luci dipinte.

## Materiali (frasi per prompt e varianti)

| id | frase prompt |
|---|---|
| `wood` | made of rough carved wood with visible grain |
| `stone` | made of rough chipped grey flint stone lashed with rope |
| `bone` | made of pale weathered bone |
| `iron` | made of dark forged iron with hammer marks |
| `iron` (attrezzi e armi di ferro, 2026-12-18) | bright forged steel-grey iron head with honed edges, warm golden bronze collar, rivets and end cap, dark red dyed leather grip (accento del livello ferro: bronzo + rosso scuro, per distinguerli dai base) |
| `steel` | made of polished but worn steel |
| `gold` | made of worn gold with soft warm shine |

Manici/impugnature standard: `brown wooden handle wrapped in leather straps with small rivets`.

## Categorie asset (attuali)

- `items/tools` — piccone, accetta, … (strumenti per raccogliere risorse)
- `items/bags` — zaini, si indossano sulla schiena e danno le caselle (primo: `bag_backpack`, 2026-12-19)
- `items/weapons` — armi
- `items/resources` — materiali (prefisso `res`); `items/consumables` — oggetti che si usano dallo Zaino, come unguento e bende (prefisso `con`, dal 2026-12-19). Senza modello 3D: icona dal concept (`tools/icon_from_concept.py`)
- `items/wear` — vestiti e armature indossabili (slot testa, torso, mani, gambe, piedi), raggruppati per outfit (`items/wear/<outfit>/`); concept = outfit intero sul PG con `FRAMING_WEAR`, file `wear_outfit_<outfit>_concept_vNN.png`. Dentro un outfit materiali e colori restano coerenti tra i capi
- `creatures` — nemici e animali (prefisso `creature`): concept con `FRAMING` di 3/4 di profilo, in piedi su 4 zampe separate e bocca chiusa (base per scheletro e animazioni); niente icona
- `environment/trees`, `environment/plants` (erba, cespugli), `environment/rocks`, `environment/ores` (minerali)
- `environment/ruins` — rovine sparse nelle zone (prefisso `ruin`, es. `ruin_hut`, `ruin_palisade`, `ruin_cart`; 2026-12-18, docs/world.md → «Mappe più vive»): scenario, a volte con un baule; concept con `FRAMING`, un oggetto per concept
- `environment/buildings` — pezzi della Costruzione nella base (prefisso `build`, stesso id del `.tres` in `data/build/`, es. `build_chest_wood`); concept con `FRAMING`

Si aggiungono categorie quando serve la prima risorsa (vedi `art/README.md`).

## Modelli e workflow

- Concept da testo: FLUX.2 Klein 4B distilled fp8, 4 step, 1024², batch 4 — `comfy/workflows/klein4b_t2i.json`.
- Texture tileabili: stesso t2i + `comfy/tools/tile.py` (giunture) + `comfy/tools/pbr.py` (mappe).
- Modifiche a un'immagine: FLUX.2 Klein 4B Image Edit — `comfy/workflows/klein4b_edit.json`.
  Istruzione = cosa cambiare + "Keep everything else exactly the same: same shape, pose, colors, lighting and background."
- Modelli 3D: TRELLIS.2 — `comfy/workflows/trellis2_i2m.json` preparato con `comfy/tools/prep3d.py`, poi `tools/blender/finish_model.py` (scala reale, origine alla base; per gli oggetti da impugnare anche `--grip`). Skill `asset-3d`.

## Budget modelli 3D (mobile, camera isometrica)

Gli oggetti si vedono da 6–14 m: un oggetto da 0,7 m occupa ~35–80 px su un telefono 1080p. Più dettaglio non si vede, pesa e basta.

| Categoria | Triangoli | Texture (colore + ORM + normal) |
|---|---|---|
| Oggetti piccoli (tools, weapons, risorse) | 800–1500 | 256 |
| Medi (mobili, casse, rocce piccole) | 1000–3000 | 512 |
| Grandi (alberi, rocce, edifici) | 2000–6000 + LOD | 512–1024 (rocce: 512) |
| Personaggi e creature | 5000–10000 | 1024 |

- Si tiene la normal map: corregge le ombreggiature sporche della topologia decimata in automatico.
- Texture nel `.glb` in **JPEG** (`tools/blender/slim_model.py`, qualità 85): su disco pesano ~15 volte meno del PNG e in Godot vengono comunque ricompresse in VRAM (ETC2/ASTC), quindi in gioco la qualità non cambia. Le rocce grandi stanno a 512: da 6–14 m 1024 non si distingue.
- Dimensione reale: lato lungo in metri passato a `finish_model.py` (piccone 0,7 m).
- Versione alta (5000 tris, texture 1024) tenuta solo in locale in `art/blender/...` per i render delle icone.

## Pezzi della base: misure e collisioni

Vale per ogni arredo o costruzione nuova del recinto (banco, fucina, baule e i prossimi); misure di riferimento: casella 2 m, muro spesso 0,32 m e centrato sul bordo (entra 0,16 m nella casella), PG largo 0,6 m (raggio 0,3). Obiettivo: il PG non resta mai bloccato, anche in spazi stretti (docs/gameplay.md → «Mai bloccati nella base»).
- **Modello**: sta dentro la casella, lato lungo al massimo 1,7 m, poggiato a terra e centrato.
- **Collisione = nocciolo del modello**: un box centrato di circa il 75% del modello, **mai oltre 1,3 m per lato**, alto quanto il corpo. Fuori dalla collisione le parti sporgenti o basse (mantice, attrezzi appoggiati, gambe, sporgenze del coperchio): il PG ci può entrare un poco. Nella scena il box si chiama `Shape0`.
- **Stazioni**: in più un box spento `Reach` (`disabled = true`) con la misura piena del modello: il gesto alla stazione si ferma da lì (`Player._step_to_station`), così le mani arrivano sul piano anche con la collisione piccola.
- **Corridoi di una casella**: nessuna collisione credibile lascia il varco (servirebbe un nocciolo di ~0,38 m), quindi la casella di un arredo conta come chiusa e ci pensa la regola «Ti chiuderesti dentro» di `BasePlot.check`. Un pezzo nuovo che occupa una casella deve essere `Kind.CHEST` o `Kind.STATION` (o un tipo nuovo aggiunto anche lì); un muro con un passaggio ha `passable = true`.
- Controllo: la misura del box va scritta nel `.txt` del modello; prova headless `tools/godot/test_no_stuck.gd`.

## Oggetti da impugnare (regole funzionali)

Strumenti e armi devono stare in mano al personaggio: la forma "massiccia e leggibile" vale per la testa/lama, non per il manico.

- **Manico dritto, 5 cm** dove si impugna: il pugno chiuso stringe 4 cm, a 5 la mano resta appena aperta e il manico si legge meglio da lontano. TRELLIS li fa spessi quasi il doppio: `finish_model.py --grip` li stringe in automatico (`--handle`, default 0,05) senza toccare la testa.
- **Punto di presa** `Grip` nel modello (`finish_model.py --grip <altezza_m>`, centro del pugno misurato lungo il manico dall'estremità bassa; piccone 0,12). Il gioco allinea `Grip` alla mano e chiude le dita in base allo spessore salvato nel modello.
- **Concept**: nella descrizione dell'oggetto aggiungi la frase `long straight slender wooden handle` (o l'equivalente in altro materiale) e descrivi la testa come parte separata e più larga del manico.
- Manici più grossi (clave, tronchi) sono possibili: si passa `--handle` col diametro voluto e la mano resta più aperta.
- **A due mani** (piccone, asce grandi, mazze; la lancia base no, è a una mano): si aggiunge `--grip2 <altezza_m>`, punto della mano sinistra più in basso della destra (verso il fondo del manico); mani a contatto = `--grip` meno 10–11 cm (piccone: `--grip 0.21 --grip2 0.10`). Il manico deve avere almeno ~25 cm liberi sotto la testa. Senza `--grip2` l'oggetto si tiene a una mano. Quali oggetti sono a due mani lo decide l'utente (chiedilo prima del modello 3D).

## Interfaccia (kit UI)

- **Artwork di caricamento** (`ui_loading_art`, categoria `ui`, 2026-12-15): render 3D stilizzato come il gioco (non dipinto), il PG con l'outfit `base` descritto capo per capo come nel suo concept e l'oggetto in mano in una posa semplice (in spalla o di traverso FLUX sbaglia mani e proporzioni); 16:9 1344×768 (`prep.py --width --height`), senza scritte, centro e destra liberi per consiglio e barra.

Direzione **«Intaglio»** (2026-12-30, scelta dell'utente fra tre anteprime nel gioco, «in maniera definitiva»; prima la D «cornice nordica», la E «tono medio e luce» e la F «a schermo intero»: stanno nella storia di git). Perché: a invecchiare HUD e pannelli erano **i riquadri**, ogni cosa chiusa in una scatola grigia con bordi e ombre, e icone di quattro stili diversi. Adesso sul mondo restano segni e numeri, e dietro i pannelli si vede il gioco sfocato. Posti, misure e gesti sono quelli di prima. Come si comporta ogni pezzo: `docs/ui.md`; quanto costa: `docs/optimization.md` → «HUD Intaglio».

**Le regole**
- **Una linea, non un riquadro.** Sul mondo una linea inclinata che si consuma e testo chiaro con la sua ombra (`Ink.write`), al più un velo scuro morbido dietro (`Root/Shade`). Nei pannelli, fra elenco e scheda, un filo bianco α 0,2 (`SidePanel`, `SheetPanel`). Un riquadro c'è solo per schede uguali affiancate (`DetailPanel`), caselle e finestre (`DialogPanel`).
- **Un colore, un significato** (costanti in `game/ui/theme/ink.gd`; mai un colore nuovo per abbellire):

  | Colore | Vuol dire |
  |---|---|
  | ghiaccio `#8fd6f2` (`ICE`) | quello che conta adesso: si può fare, c'è, sale, ti aiuta; e la Fama |
  | bianco `#f3f5f6`, `#cfd8de`, `#a9b6bf` (`TEXT`, `DIM`, `FAINT`) | testo, testo secondario, quello che non si può ancora |
  | brace `#f0b06a` (`EMBER`) | il fuoco e basta: focolare, riposo, giuramenti |
  | corallo `#ec8069` nei pannelli (`SHORT`), `#e0705a` sul mondo | manca, non basta, è finito |
  | rosso acceso `#ff6b3d` | premi ora (schivata, lampo del nemico), il branco è qui; solo quello |
  | rosso `#a8382d` → `#f0795c` (`LIFE`) | la vita, di chiunque |
  | oro | i colpi forti e le occasioni del giocatore; sulla mappa il bottino mai aperto |
  | rarità: `#6fa584`, `#5798c9`, `#9279cc` | non comune, raro, epico; leggendario da decidere |
  | difficoltà `#7fae5a` `#e3a24a` `#d45a4a`, viola dei presagi `#c3a6ec`, i tre metalli delle imprese | solo quelle cose, solo lì |
- **Un segno solo per «scelto»** (`ChosenBox`): bordo bianco e **losanga di ghiaccio** a cavallo del bordo sotto. Vale per caselle, linguette, schede e slot in mano; una cosa sola per gruppo. La stessa losanga dice «pronto» in cima a un pulsante e «adesso» davanti all'obiettivo.
- **Tre famiglie di icone**, un mestiere l'una (qui sotto). Mai mischiarle nello stesso gruppo, mai prenderle da una raccolta esterna.

**Icone**
- **Menu, stati ed effetti**: bianche **a tratto**, griglia 48, tratto 3, spigoli vivi, il corpo riempito a α 0,24 e un solo particolare pieno. Una **croce piccola in basso a destra vuol dire «senza»** (Digiuno, Silenzio, Petto nudo). Sorgenti `art/ui/icons/<nome>.svg`. Quelle che stanno dritte sul mondo hanno l'ombra già dentro (`ui_hud_<nome>.tres`: si aggiungono a `OVER_WORLD`).
- **Azioni** (mosse, schivata, urli): **il personaggio vero nella posa vera della mossa**, in acciaio chiaro, con **una luce sola del colore del potere**: oro = colpo forte, ghiaccio = movimento, voce e lupo, brace = fuoco, giallo pallido = fulmine, muschio = radici, pietra = pelle di pietra. Si capisce cosa succede, non solo che tipo di mossa è. Una mossa nuova: soggetto in `tools/ui/abilities/figures.json`, poi `render_figures.gd` e `compose.py`.
- **Oggetti**: il render 3D dell'oggetto (skill `asset-icon`), ovunque ci sia una cosa che si ha o si usa: anche in Attacco, negli slot e nel pulsante contestuale.
- **Mappa**: sagome **piene** bianche col contorno scuro, griglia 24, tinte dal `.tres` (`art/ui/signs/`).
- **Rune**: solo dove vogliono dire una runa. Mai come decorazione.

**Testi**: **Barlow Condensed** ovunque, mai sotto 18 px sul mondo (17 i nomi sulla mappa grande) e 19 nei pannelli. Titolo di schermata 34, nomi 22–24, numeri 26, base 19–20, titoli di sezione 22 (`#a9c4d4`). Solo l'iniziale maiuscola: il maiuscolo spaziato resta al titolo del gioco e alle parole della storia.

**Scritte nel mondo** (`Label3D`: numeri dei colpi, battute, «×N» delle stazioni, versi): Barlow Condensed SemiBold, `TEXT` col contorno blu notte `NIGHT`. Qui il contorno resta, perché sotto passa di tutto. Oro il colpo forte, verde la cura, il colore della sua famiglia una parola («Visto!», «Scorza −12»).

**Pannelli**
- **Fondo**: una foto piccola e sfocata del gioco com'era all'apertura (`Hud._frozen`), portata quasi tutta al blu-acciaio (`frozen_world.gdshader`: del luogo restano le luci e un accenno di colore, così il pannello è uguale nel bosco, sulla neve e nei tumuli), con sopra il velo `screen_veil.tres`, più chiaro al centro. Niente finestra né cornice: il pannello è lo schermo. Margine sinistro 48 px.
- **Chiudi**: X da 40 px con la parola sotto, su una striscia di 104 px a tutta altezza a destra. **Si prende in tutta la striscia** (`CloseButton`).
- **Caselle** (`Slot`): fondo `#1c2730` α 0,74 (vuote 0,46: devono vedersi anche loro), filo bianco α 0,11, raggio 11. Dove va un vestito, una sagoma chiara e leggera di cosa ci va. L'icona le riempie; quantità in basso a destra, **usura una linea in basso, sempre visibile** (chiara `#d8dfe4`, rossa `#e0705a` sotto un quarto; in Attacco e nel pulsante contestuale è un arco con gli stessi colori). Dove si può lasciare quello che si trascina: filo di ghiaccio (`SlotDropTarget`).
- **Rarità nelle caselle**: comune senza colore; dalla non comune in su il fondo pieno del suo colore, scuro al centro e più acceso ai bordi, e il filo della tinta chiara. Sul mondo solo il filo.
- **Pulsanti**: contorno bianco α 0,30 su un velo bianco α 0,07 (`SecondaryButton`, `ChoiceButton`; il `Button` semplice è scuro come una casella); quelli che stanno **sul mondo** hanno il fondo scuro (`WorldButton`, «Torna»), **ghiaccio pieno col testo scuro per l'unica cosa principale** della schermata (`AccentButton`), rosso `#b24a39` per ciò che non si annulla (`DangerButton`, sempre accanto ad «Annulla» o dentro una conferma). Raggio 11, alti almeno 56 px. Spenti: contorno più tenue e testo grigio, mai spariti.
- **Linguette**: testo semplice (`IconButton`), quella aperta col segno di «scelto» e il testo mai a contatto col bordo. Le **scelte** affiancate («1 / 10 / Pila») hanno invece il contorno (`ChoiceButton`).
- **Personaggio e oggetti grandi**: nudi, con un chiarore dietro e l'ombra sotto i piedi (`IconStage`). I numeri sotto il personaggio sono scritti e basta (`StatLabel`); quelli di un oggetto stanno in pillole scure (`Pill`, `FactLabel`).
- **Nome dentro una tessera** (Crafting, Costruzione): in basso, su un'ombra che sfuma verso l'alto (`NameShade`).
- **Liste lunghe**: dove continuano si sciolgono nel fondo in 44 px (`list_fade.tres`, colore `scroll_hint_vertical_color` del tema), mai un taglio netto a metà casella. Mentre si seleziona, la metà che non c'entra scende tutta a α 0,45.
- **Finestre**, sopra un pannello o sul mondo (`DialogPanel`): opache `#2e3c48`, raggio 18, titolo a sinistra, X senza riquadro. **Avvisi** (`WarnPanel`): contorno ambra con l'icona di attenzione.
- **Barre e cursori** (`CraftProgress`, `HSlider`): binario sottile, riempimento ghiaccio o bianco, niente smussi.
- **Riquadri dal vivo** (`LiveView`, 2026-12-24): dove conta vedere una cosa com'è (il PG in Eroe, il focolare ai suoi gradini) il pannello mostra il modello vero in 3D, non un'icona né un render fermo; 30 volte al secondo e solo quando si vede.

**HUD**
- **Pulsanti d'azione**: disco blu-notte quasi pieno (α 0,86–0,88, più chiaro in alto) con un filo chiaro attorno e l'ombra morbida già nell'immagine. Misure uniformi (richiesta dell'utente, 2026-12-21): slot e icone accanto 72 px, mosse, urlo e schivata 88, Raccogli 84, Attacco 108; mai un pulsante molto più grande degli altri. Pulsanti di menu: solo l'icona.
- **Ricarica**: la figura si spegne, un anello bianco si chiude in senso orario coi secondi in mezzo; pronta, torna accesa con la losanga in cima.
- **Vita**: linea inclinata di 286×9 px con la punta accesa e i numeri accanto; l'anello del livello a sinistra. La stessa linea, più piccola, per i nemici e più lunga per i re, sempre con quello che si è appena perso che si svuota in ritardo.
- **Adesso** (2026-12-24): il rosso `#ff6b3d` con un anello che si stringe vuol dire «premi ora», e solo quello.
- **Effetti attivi**: tondi da 40 px sotto la vita. Anello di ghiaccio che si consuma = ti aiuta; rosso con la freccia in giù = ti danneggia; spento con l'anello bianco che si riempie = si ricarica; anello di ghiaccio pieno = pronto.
- **Minimappa**: 156 px, terreno smorzato (luminosità 0,4 in ogni terra), attorno solo un filo bianco: verso il bordo i segni sfumano, mai tagliati. **Un colore, un significato**: rosso `#ff6b52` nemici, oro `#f4cf66` bottino mai aperto (già visto `#b39f68`), bianco luoghi e gente, ghiaccio pietre, sigilli e il proprio sacco, arancio `#ffab5e` fuoco, il suo per ogni minerale; alberi e rocce spenti, quello che si coglie a mano è un puntino chiaro (la sagoma solo sulla mappa grande).
- **Joystick**: anello chiaro sottile e levetta piena; premuto si accende di ghiaccio.
- **Suggerimenti** (2026-12-23): riquadro piccolo con la **punta** verso il comando di cui parla.
- **Dietro gli ostacoli**: del personaggio si vedono un velo e un contorno chiaro sottile, non una sagoma piena.
- **A terra**: anello ambra `#e3a24a` a filo luminoso sotto il bersaglio agganciato, verde `#9cc27a` attorno a ciò che si può frugare, chiaro (`TEXT`) attorno a quello che si può raccogliere.
- **Pericolo a terra** (2026-12-31, scelta dell'utente fra tre): **la terra che si crepa**, non più cerchi e strisce rosse sopra il mondo. Il suolo si scurisce in tutta la forma, il bordo rotto si accende subito, le crepe si aprono e prendono fuoco dal punto del colpo verso il bordo e ci arrivano nell'istante del colpo (`Telegraph`). Arancio di fuoco `#f26b47` (lo stesso di prima) che schiarisce a `#ffcc85` dove si sta aprendo; ghiaccio `#8fd6f5` per il gelo. Niente cerchi perfetti, niente riempimenti piatti, niente neon: poche crepe irregolari, di spessore diverso, più larghe dove cade il colpo. Crepe arancio o ghiaccio vogliono dire pericolo: dove è il PG a spaccare la terra sono d'oro.
- **Numeri dei colpi**: bianchi i tuoi, d'oro e più grandi quelli forti, verdi le cure, **rossi `#f0573c` col meno quelli che prendi** (lo stesso rosso della freccia di chi ti colpisce da fuori schermo; il rosso acceso resta di «premi ora»), più grandi se il colpo ti sposta.

**Mappa del mondo**: medaglione scuro con la sagoma del luogo e l'anello nel colore della difficoltà, nome sotto; a sinistra lo stato («1/3», lucchetto). Stessa misura a ogni zoom.
- **Storia e rune** (2026-12-25, di Claude, da confermare): l'unico posto dove l'interfaccia è materia. Le parole nascono **brace** (`#ffb25e`) e si raffreddano in pergamena; pietra vera solo dove nel mondo c'è una pietra (quelle di Ásta, il nome, la runa da incidere), mai come cornice di un pannello. Segni degli atti e dei cartelli bianchi, dentro il doppio cerchio inciso delle porte dei tumuli, 256 px (`tools/story_signs.py`).

**Niente**: cornici di legno, cuoio, pietra o bronzo, staffe agli angoli, font medievali o gotici, gradienti vistosi, pulsanti in rilievo, forme copiate da altri giochi. La losanga è un segno, mai la forma di uno slot o di un pulsante.

**In Godot: come si cambia un pezzo**
- **Due temi**: `ui_theme.tres` per quello che sta sul mondo (fondi opachi quanto serve a leggere), `screen_theme.tres` per i pannelli (eredita dal primo; un tema con un suo font nasconde i caratteri delle varianti di quello esterno, quindi ogni variante col suo carattere va ridichiarata lì). Una finestra o una scelta che si apre **sopra il mondo** usa `ui_theme.tres`, se no non ha fondo.
- **Cornici**: un disegno solo, `assets/ui/kit/ui_kit.svg`, importato come `DPITexture` (si ridisegna alla risoluzione vera); il tema ne ritaglia i pezzi (`region_rect`). Spostare un pezzo lì vuol dire spostarlo anche nel tema.
- **Icone, segni e pezzi dell'HUD**: un atlante solo, `ui_icons_atlas.png`. Si cambia l'SVG in `art/ui/`, si rilancia `tools/ui/bake_ui_atlas.gd` e si reimporta.
- **Un pezzo dell'HUD disegna tutto da sé** in un colpo (`Ink`): niente `StyleBoxFlat`, `draw_arc`, materiali o contorni del testo, che spezzano il disegno.
- Colore diverso su una copia sola: `self_modulate` di un `TintFill`/`TintRing`, mai lo stile del tema.
- Guardarla: `tools/godot/ui_look.gd` (`docs/ui.md` → «Guardare la UI»).

## Musica (ACE-Step)

Obiettivo: musica che sembri **suonata da persone in una sala**, organica, con gli strumenti che si fondono e note morbide più che secche o meccaniche.
Stile di base: orchestrale fantasy nordico, come le colonne sonore di Skyrim e Crimson Desert (qui i nomi dei giochi si possono citare); va comunque chiesto e precisato ogni volta (skill `asset-music`).
Quelle che seguono sono **indicazioni, non divieti**: il metro è il risultato. I due brani della base v01 sono venuti bene e vanno presi come riferimento; nulla qui deve impedire di ottenere brani come quelli.

**Riferimento: i tag della base v01** (approvati)
- A (poi ritoccato a2a 0,55): *Skyrim style soundtrack, Crimson Desert style, epic fantasy orchestral, calm and majestic, full symphony orchestra, lush legato strings, warm solo french horn melody, soft distant male choir humming, harp arpeggios, distant timpani, nordic mountains at sunrise, open world exploration score, slow evolving dynamics, realistic live orchestra recording, concert hall reverb, instrumental*
- B: *Skyrim ambient exploration music, Crimson Desert soundtrack style, cinematic fantasy orchestral, peaceful and wistful, solo cello theme over soft string ensemble, low brass swells, ethereal female choir, harp, wind ambience, ancient northern wilderness, gradual build and release, realistic orchestral recording, instrumental*
Struttura: `[stile e riferimenti]` + `[umore e luogo]` + `[strumenti e sottofondo]` + `[resa: registrazione dal vivo, sala]` + `instrumental`. Parametri: 60–75 BPM, tonalità minore, 150 s, `cfg_scale` 3, `temperature` 1.0, 8 passi turbo.

**Frasi che aiutano** (da aggiungere quando servono, non obbligatorie)
- Resa umana: *real acoustic instruments, expressive human performance, legato phrasing, soft attacks, notes that bloom and fade naturally, natural rubato, gentle dynamics, warm hall reverb*
- Fusione: *cohesive organic orchestration, instruments blend smoothly, balanced warm mix, background textures soft and low in the mix*
- Ritocco a2a "più umano" (`MUSIC_HUMAN_A2A`): *real live symphony orchestra performance, expressive human players, natural rubato and breathing phrasing, subtle timing imperfections, bow noise and string texture, natural vibrato, recorded in a concert hall with room ambience, acoustic, warm analog mix*

**Leve se un risultato non va** (correggere il problema sentito, non tutto insieme)
- Note troppo secche o meccaniche → più strumenti ad attacco morbido (archi legato, violoncello, corno, legni gravi, coro), meno strumenti pizzicati o percussivi in primo piano (arpa, pianoforte, pizzicato, colpi di timpano: vanno bene se "distant/soft"); aggiungere le frasi di resa umana; ritocco a2a.
- Uno strumento di sottofondo che sovrasta → descriverlo come *soft, distant, low in the mix* invece di toglierlo (droni, bordoni e vento ci stanno, come sottofondo); frasi di fusione.
- Strumenti che cozzano → meno strumenti diversi nominati, o di famiglie più affini (archi + corno + coro); frasi di fusione.
- Suono digitale → *realistic live orchestra recording, acoustic, warm analog mix*; evitare synth, arpeggiatori, drum machine, "electronic".
- Ripetitivo → `temperature` 1.0, seed diverso, *slow evolving dynamics, gradual build and release*.
ACE-Step turbo non ha prompt negativo: per togliere qualcosa non si scrive "no …" (lo farebbe comparire), si smette di nominarlo.

**Via esterna: Google Lyria (app Gemini)** — la genera l'utente, noi scriviamo il prompt e misuriamo il file. Prompt descrittivo in inglese (frasi, non tag), senza nomi di giochi (descrivere le qualità), con una riga finale *Avoid: …* (qui i "no" funzionano). Parole come *tense, swells, heartbeat, epic, cinematic* portano culmini e percussioni: per un sottofondo atmosferico chiedere suoni tenuti, frammenti rari, *no story arc, no build-up, no climax*, *dynamics stay soft and even*, *no percussion*. Controllo sul file: LRA intorno a 4–6 LU come la base, nessun picco a metà nello spettrogramma. Esempio approvato: prompt in `assets/audio/music/pine_forest/music_pine_forest_a_v01.txt`. **Stile del gioco con Lyria = piccolo gruppo acustico ripreso da vicino** (2–3 strumenti: bordone d'arco, nyckelharpa/hardanger fiddle, kantele/lira, flauto di legno; stanza piccola o sala di legno), come mappa del mondo e Pietraia: *orchestral*, *solemn*, *horn* e *huge open space / echo across the valley* portano una colonna sonora da film con ottoni (Pietraia, primo giro scartato); per un posto aperto e austero si scrive *Nordic folk ambient*, *small ensemble of two or three players*, *intimate and close*, e in *Avoid* si nominano *orchestra, brass, horns, trombone, French horn, big hall reverb*.

## Storico decisioni
- 2026-12-31 — **gli avvisi dei colpi pesanti sono la terra che si crepa** (scelta dell'utente fra «Crepe», «Ombra» e «Solco», su foto nel gioco; difetto segnalato da lui: cerchi e strisce rosse «a livello estetico stonano un po'»). Regole in «Interfaccia» → «Pericolo a terra». Colpo preso: numero rosso e vita persa che resta chiara un attimo, come sulle barre dei nemici.
- 2026-12-31 — **dungeon più naturali e torce vere** (richiesta dell'utente: torce «enormi e con un fuoco gigante», «un aspetto più naturale come il fuori», ispirazione Diablo, Crimson Desert, Frostborn e Skyrim): fiamme grandi quanto quello che brucia, torce, bracieri e statue rifatti da script, lastre chiare nella terra scura, muschio e brina con la loro grana, detriti ai piedi dei muri, ombre vere di chi cammina, fasci di luna. I muri davanti al PG restano come sono, si abbassano (scelta dell'utente lo stesso giorno: niente sagoma come nel bosco). Aspetto scelto da Claude, da approvare → «Direzione», `docs/dungeon.md`.
- 2026-12-31 — **un colpo forte è lo stesso segno del colpo normale, più grande** (richiesta dell'utente sullo scoppio del bastone: «più coerente con il resto dei colpi»): circa una volta e mezza, senza strati in più e con la terra quasi pulita. Il fuoco ha gli stessi colori ovunque, senza orlo scuro da cartone → `docs/combat.md` → «Il Veggente».
- 2026-12-31 — **pannelli di «Intaglio» riportati ai toni di prima** (richiesta dell'utente: «coerenti con ciò che c'era prima e che siano migliorate al massimo»): fondo blu-acciaio uguale ovunque, caselle vuote che si vedono, rarità piena, pulsanti più netti, liste che si sciolgono, croce piccola = «senza» → `docs/ui.md` → «Pannelli confrontati con quelli di prima».
- 2026-12-31 — **quattro icone ridisegnate** (difetto dell'utente: il corvo «è diventato un uccellino»): corvo con becco grosso, gola arruffata e ala piena; tomba col teschio (mai croci cristiane: il mondo è nordico); furia = pugno alzato; Fama = stendardo, non una coppa sportiva.
- 2026-12-30 — **interfaccia «Intaglio», definitiva** (scelta dell'utente fra tre anteprime): via i riquadri, le icone piene di game-icons.net, il filo attorno alle icone e l'anello di bronzo della minimappa. Sul mondo linee, numeri e segni; dietro i pannelli il gioco sfocato; un segno solo per «scelto»; icone delle azioni col personaggio vero e una luce colorata («più chiare possibile e belle da vedere», «magari colorarle o effettarle»). **L'usura resta sempre visibile** (l'utente). Posti, misure e gesti non cambiano → «Interfaccia», `docs/ui.md` → «Interfaccia Intaglio».
- 2026-12-30 — **alberi rifatti, una famiglia per terra** (richiesta dell'utente: «più naturali possibile», non «squadrati e a blocchi», rami che «non sembrino dei pezzi attaccati al tronco»): non più pini ritinti terra per terra. Densità e colori dell'abete di prova approvati come base per le altre specie; restano bassi, radi, col tronco in vista. Forme e colori delle altre specie di Claude, approvati il 2026-12-31: ognuna si riconosce dall'alto dalla sagoma e da un colore solo (silvestre tronco rosso, betulla oro spento, quercia cuoio, carbonizzati nero con la cenere sugli spigoli, abeti dei Picchi bianchi) → `docs/world.md` → «Alberi: una famiglia per terra».
- 2026-12-30 — **il tocco nei menu è cuoio** (scelta a orecchio dell'utente fra sei versioni): cinghia toccata per i pulsanti, ogni oggetto col suo materiale appena sfiorato. Mai legnetti da gioco da tavolo, scatolette o ritagli a strati: «poco adatti» → `docs/ui.md` → «Il suono del tocco».
- 2026-12-29 — **scarpe naturali** (richiesta dell'utente sull'outfit del cervo: «meno a punta e più naturali»): punta tonda, pianta larga come il piede vero, suola a parte. Vale per i capi nuovi → `docs/character.md` → «Outfit mago: la veste lunga».
- 2026-12-28 — **un cibo cucinato ha una forma sua, mai la carne cruda ricolorata** (richiesta dell'utente; forme di Claude, approvate dall'utente lo stesso giorno): l'icona racconta la ricetta. Arrosto = tre pezzi scuri e bruciacchiati su uno spiedo (carne + legno); affumicata = trancio legato con lo spago, quasi nero fuori e rosso cupo venato di grasso dentro, con due fette. La carne cotta resta scura e poco lucida: chiara e lucida sembra pollo di plastica.
- 2026-12-27 — **bende: un rotolo di lino grezzo in piedi, legato con una striscia rossa** (scelta dell'utente fra due, al posto dei due rotoli con la croce rossa). Le prime prove, lisce e bianche, «sembrano carta igienica»: la stoffa di una cura è lino sporco con la trama in vista, bordi strappati, spire irregolari e un legaccio colorato. Il riferimento sono le bende dei survival del genere, mai quelle da pronto soccorso → `tools/blender/make_cures.py`.
- 2026-12-27 — **ingressi fusi col paesaggio** (richiesta dell'utente: «appena meno squadrati e ancora meglio integrati nel resto del paesaggio»): niente scatole di pietra posate sull'erba. Si scava il terreno vero, terra e zolle del modello prendono la tinta di quelle attorno, profili mossi, e la forma viene dalla terra in cui si è (casa di zolle, dolmen, ceppo cavo…) → `docs/dungeon.md` → «Gli ingressi». Da approvare in gioco.
- 2026-12-27 — **il nero ha un fondo** (richiesta dell'utente: «le zone nere … renderle più ambient»; scelte di Claude, da confermare): attorno alle stanze dei dungeon una spaccatura con quello che è di quel re, sempre più buia e più bassa di dove si cammina → `docs/dungeon.md` → «Oltre i muri».
- 2026-12-27 — **ogni re la sua sagoma, dentro e fuori** (scelte di Claude, da confermare): sulla mappa del mondo quattro tumuli diversi, che si riconoscono dalla forma prima che dal colore; quello che si muove (faville, nebbia, lumini, neve) è suo e piccolo → `docs/world.md` → *Tumuli dei re*.
- 2026-12-26 — **outfit comune: povero ma curato** (scelte dell'utente, è il primo che tutti incontrano): il grado si legge dai materiali (lana, pelle, corda, osso, **niente metallo**), non da meno dettaglio. Texture **1024 per tutti i vestiti**, comuni compresi (prima 512).
- 2026-12-25 — **fibre: niente spighe** (scelta dell'utente: «più fibra vegetale e meno grano»): foglie larghe a nastro, verde salvia, rigate, con fili chiari che si staccano dai bordi e ricadono; tre fasci in un cespo, perché si noti dalla camera.
- 2026-12-25 — **epico negli slot** (scelta dell'utente sull'anteprima): niente angoli né cornice di bronzo, non piacciono; armi e vestiti rari ed epici si distinguono con il colore fino al centro e un filo più spesso; un solo riflesso all'apertura dello Zaino, nessuno che si ripete nel Crafting (troppo rumore). I materiali tengono il fondo della rarità di oggi (da costruire, `docs/ui.md`).
- 2026-12-25 — **ognuno ha la sua testa** (richiesta dell'utente di migliorare personaggio, capelli e barba; scelte di Claude, da confermare): niente più la stessa faccia ricolorata; età e sesso si leggono dal viso, il mestiere da capelli e barba. Tagli da nordico: raccolti, trecce, lati rasati; niente capelli cortissimi moderni. Bianchi, grigi e biondi si dipingono caldi, se no all'ombra virano all'azzurro o al verde → `docs/character.md` → «Capelli, barbe e visi».
- 2026-12-25 — **legno delle rovine più caldo** (scelta di Claude, da confermare): palizzata, carro e catasta di assi uscivano blu o neri sotto il cielo coperto; stessi modelli, solo la tinta del materiale. Vedetta e riparo dei predoni nuovi da 3D Builds → `docs/world.md` → «Luoghi memorabili», `tools/props_3dbuilds/README.md`.
- 2026-12-24 — **minimappa** (richieste dell'utente): si vede tutto ciò che si può toccare, con sagome diverse per albero, minerale e gente nemica; alone attorno a chi ti ha visto; il tocco apre la mappa grande. Aspetto di Claude, da confermare giocando.
- 2026-12-25 — **outfit dello jarl, l'epico del guerriero** (scelte dell'utente): **un drago dev'essere un drago**, non una bestia qualsiasi (le prime teste sulle spalle parevano «bestie»): testa a tutto tondo, stretta e lunga, corna all'indietro, cresta, fauci aperte coi denti, scaglie sul collo. Tinte: acciaio lucido un po' caldo (troppo chiaro sembra vernice bianca), oro vecchio, granati piccoli, lana avorio con fasce rosse, rosso bruno e cuoio bruno sotto → `docs/character.md` → «Outfit guerriero: la serie in ferro».
- 2026-12-24 — **dungeon: forme naturali** (richiesta dell'utente: «forme molto squadrate, tutto molto artificiale»): niente che si veda sulla griglia, stanze dal contorno mosso, terra a gobbe con lastre affondate, roccia grezza fra i muri a secco, niente cubi; nessun motivo che si ripete uguale. Fatto in tutti i tumuli e le cripte, approvato dall'utente sui fogli prima/dopo → `docs/dungeon.md` → «Forme naturali».
- 2026-12-24 — **un fuoco solo per tutto il gioco** (richiesta dell'utente: fatto bene e riusato): stessa fiamma simulata dentro e fuori, componente `Fire` → `docs/world.md` → «Il fuoco». Da approvare.
- 2026-12-24 — **caricamenti ai passaggi da zona a zona**, non tutti all'avvio (scelta dell'utente); per ora la stessa schermata dell'inizio → `docs/world.md` → «Caricamenti ai passaggi».
- 2026-12-24 — **outfit da guerriero: ferro fin dal non comune** (scelta dell'utente): pezzi rigidi, elmo, spalle larghe, lontani dai cacciatori (cuoio, lana, pelo) a ogni grado; salendo cresce la finitura, non la quantità di armatura. Nordico: maglia, lamelle, piastre rivettate, niente cavaliere → `docs/character.md` → «Outfit guerriero: la serie in ferro».
- 2026-12-24 — **outfit del signore dei lupi, il primo epico da 3D Builds** (scelte dell'utente): sta **accanto** al custode con gli stessi numeri, quindi si sceglie per l'aspetto. **Il pelo dev'essere il più naturale possibile** senza pesare troppo: ciuffi a strati su un guscio scuro, una tinta per ciuffo, mai superfici lisce. **Un animale su un dettaglio si deve riconoscere** (la prima fibbia sembrava un felino). Tinte: pelo grigio freddo, cuoio nero, rosso scuro spento (vivo accanto al pelo chiaro fa Babbo Natale), argento e osso solo sui dettagli → skill `asset-outfit` → `references/3dbuilds.md`.
- 2026-12-23 — **outfit dell'esploratore, il primo raro da 3D Builds** (scelte dell'utente): si seguono da vicino le sue immagini cambiando dettagli e colori; **più è raro, più è bello da vedere** dell'ultimo fatto; **guanti sempre a cinque dita**; pelliccia curata, a frange ritagliate; un artefatto nuovo per ogni outfit. Tinte: vinaccia scura, ardesia, cuoio bruno, pelo grigio-bruno, ottone e osso solo sui dettagli → skill `asset-outfit` → `references/3dbuilds.md`.
- 2026-12-23 — **vestiti: eliminati i metodi vecchi** (scelta dell'utente): Meshy, TRELLIS, basi da script, UltraTex e passata finale; di riserva resta solo Tripo. Le righe qui sotto che li citano sono storia (file in git, commit `ac24ba46`).
- 2026-12-23 — **vestiti: strada preferita 3D Builds** (scelta dell'utente dopo base e outfit di pelle del cacciatore: «il miglior tentativo che abbiamo fatto»): una base liscia, poi gli outfit disegnati sopra riusando i pezzi già fatti; Tripo e Meshy restano alternative. Un outfit nuovo deve sembrare un altro, non la base con più roba sopra; braccia sempre coperte → skill `asset-outfit` → `references/3dbuilds.md`.
- 2026-12-23 — **capi disegnati in 3D Builds: colore dipinto da script sulla scultura** (scelta dell'utente dopo il confronto con l'`hunter` in gioco), senza concept né Tripo o Meshy, che restano per pezzi più decorati. Cuciture e orli seguono i pezzi veri; altri colori sullo stesso taglio non costano nulla → `tools/wear_3dbuilds/README.md`.
- 2026-12-23 — **su git anche ciò che serve a rifare un flusso** (richiesta dell'utente): il `.blend` del corpo in uso, la scultura dei vestiti fatti in 3D Builds e i loro script → `art/README.md` → «Cosa va su git», `tools/wear_3dbuilds/README.md`.
- 2026-12-22 — colpi d'arma (grill con l'utente): i primi due della catena **realistici**, solo scia d'acciaio; **la runa d'oro sta sul terzo colpo e sulle mosse**, così si vede quando pesa. Effetti pochi e leggeri. Fatta il 2026-12-23 sulle mosse e sul terzo colpo → `docs/combat.md` → «Il Guerriero: cosa si costruisce».
- 2026-12-22 — personaggio (richiesta dell'utente): **il più umano, naturale e realistico possibile**, bello da vedere, in forma, pelle e movimento (camminata, corsa e ogni gesto). Dal riferimento di genere si prende solo ciò che funziona (silhouette leggibile, postura dritta, passo ampio), non l'effetto disegnato: niente solchi scuri dipinti né addominali da statua, la forma la danno mesh, normal map e luce.
- 2026-12-22 — **direzione «il focolare contro il freddo»** (scelta dell'utente dopo le prove di stile nel bosco e nella Pietraia: il gioco gli sembrava ancora amatoriale e poco coerente): sezione «Direzione artistica». Non ancora applicata.
- 2026-12-22 — **tumuli e cripte con la pietra e la terra delle terre** (richiesta dell'utente: coerenti col resto del gioco): roccia, terra e ghiaia del terreno, muri di pietre spaccate, niente fughe nere, pietra opaca, colori smorzati; la luce delle torce resta quella approvata (`docs/dungeon.md` → «Come i tumuli stanno col resto del gioco»).
- 2026-12-21 — pannelli **a schermo intero «F»** (Zaino, Crafting, Stazioni, Bottino/Baule, Impostazioni): fondo blu-acciaio più chiaro, Barlow Condensed più grande, nome dentro le tessere, striscia «Chiudi» a destra; via finestra, targa e staffe bronzo. Scelta dell'utente dopo il confronto con i survival mobile di riferimento (il kit E restava troppo scuro, piccolo e vuoto). L'HUD resta nel kit E, da rivedere a parte.
- 2026-12-21 — **HUD «F»**: Barlow Condensed anche nell'HUD e nel tema base, icone del menu più grandi e bianche (ai loro posti: sistema in alto, Zaino e Crafting accanto agli slot, Costruisci sotto la minimappa), slot rapidi a vetro con filo (rarità solo sul filo), joystick ad anello, barra della vita col filo; Costruzione, scheda dell'oggetto e Cheat nel blu dei pannelli F. Scelta dell'utente dopo il confronto con i riferimenti.
- 2026-12-19 — HUD nel kit E: pulsanti tondi in vetro con ombra e senza bronzo, Attacco con anello ghiaccio, barra della vita senza bordo, minimappa con un solo anello bronzo più netto (scheda «Esplorazione» del canvas).
- 2026-12-19 — kit UI: direzione **E «tono medio e luce»** al posto della D (scelta dell'utente sul canvas): la D sembrava piatta e poco leggibile accanto ai survival mobile di riferimento. Pannelli ardesia medio senza fili, caselle incassate, accento azzurro ghiaccio al posto dell'ambra, testi più grandi; icone che sporgono **solo un po'** dalla casella (l'utente non le voleva sporgenti come nel prototipo).
- 2026-12-18 — anelli a terra (bersaglio, bottino, raccolta) a **filo luminoso** al posto dei trattini, scelto dall'utente fra trattini, filo luminoso, quattro archi, onda e alone (gli altri sembravano «poco moderni» o coprivano l'oggetto).
- 2026-12-18 — anello a terra del nodo da raccogliere (albero, giacimento, ramo, sasso) **crema `#ece4d2`**, come la mano del pulsante Raccogli; tenue senza l'attrezzo giusto (colore scelto da Claude su delega dell'utente).
- 2026-12-18 — nuova categoria `ruin` (`environment/ruins`): rovine delle zone (capanna crollata, palizzata rotta, carro rotto), un concept per oggetto, modelli con Meshy (scelta dell'utente).
- 2026-12-18 — musica della Pietraia (Lyria): l'utente ha scartato la versione orchestrale «solenne» col trombone (troppo cinematica, «non nello stile del gioco») e approvato quella folk spoglia a 2–3 strumenti; regola nella sezione «Musica» → «Via esterna».
- 2026-12-18 — pezzi della base: collisione = nocciolo centrato ~75% del modello e mai oltre 1,3 m per lato, stazioni con box spento `Reach` della misura del modello, casella dell'arredo chiusa per la regola «Ti chiuderesti dentro» (richiesta dell'utente: mai bloccati negli spazi stretti; banco, fucina e baule ridotti così).
- 2026-12-18 — icone degli arredi della base (banco, fucina, baule, ora oggetti da zaino): `render_icon.py --prop`, dritti di 3/4 con camera a 30° dall'alto; la diagonale degli attrezzi li storceva e coricava la fucina.
- 2026-12-18 — attrezzi di ferro: ogni livello di materiale ha un accento di colore suo per distinguersi dai base anche in mano e a 64 px; il ferro = finiture di bronzo dorato + grip di cuoio rosso scuro (scelta dell'utente). Si ottiene ritoccando il concept con `asset-edit` (un giro solo per l'accetta: «Change only the color of the small metal collar band… the whole wooden handle stays the same brown wood», altrimenti il manico diventa d'oro) e ricolorando lo stesso modello con Meshy `texture_model`.

- 2026-12-25 — interfaccia dopo il giro di tutte le schermate (di Claude, da confermare): avvisi in basso a destra coi pannelli aperti, 7 colonne nello zaino grande, sagome negli slot vuoti, filo attorno alle icone dell'HUD, nomi del Crafting su sfumatura, stato dei luoghi in una targhetta accanto al medaglione, Impostazioni a fondo pieno.
- 2026-12-25 — mappa del mondo: non più campiture pulite ma un paesaggio in miniatura con luce e ombre cotte, monti erosi, boschi fatti coi modelli veri e ogni terra riconoscibile dal suo luogo unico; resta la regola «fredda e spenta, caldo solo l'accampamento» (scelta di Claude, da confermare)
- 2026-12-17 — mappa del mondo: suolo pulito (campiture pastello da script + grana di texture **dipinte**, niente illustrazione unica), pini e rocce in pastello solo sul plastico, nuvole ai bordi; luoghi con **segnalini** (medaglione col tipo, anello della difficoltà, targa col nome) al posto di nomi 3D e stendardi; «Torna» come pulsante secondario `SecondaryButton`. Dettagli: `docs/world.md` → «Plastico pulito», `docs/ui.md` → «Mappa del mondo».
- 2026-12-16 — musica: brano del bosco di pini fatto con Google Lyria (app Gemini) dall'utente, su nostro prompt; voluto **atmosferico, non cinematico** (scelta dell'utente dopo una prima versione con culmine e percussioni). Regole del prompt Lyria nella sezione "Musica".
- 2026-12-16 — nuova categoria `build` (`environment/buildings`) per i pezzi della Costruzione, con lo stesso id del `.tres` (`build_chest_wood`); primo: il baule.
- 2026-12-16 — anello a terra del contenitore a portata (cadavere, poi casse) **verde `#9cc27a`**, scelto dall'utente fra crema, bronzo, verde e ghiaccio; prendere dal Bottino = doppio tocco o trascinamento sullo Zaino, un tocco solo seleziona.
- 2026-12-16 — icone degli oggetti che si trovano **solo nei contenitori** e non compaiono mai nel mondo (pelle e carne del lupo, scelta dell'utente): niente modello 3D, l'icona è il concept ritagliato (maschera BiRefNet di ComfyUI + `tools/icon_from_concept.py`, 256 px, margine 5 %). Gli oggetti che stanno anche nel mondo o in mano restano render del modello (regola del 2026-12-08).
- 2026-12-16 — bottino degli animali (pelle e carne del lupo, scelte dell'utente dopo 6 giri): materiale **grezzo, appena preso dall'animale** e forma semplice. Pelle = un solo pezzo irregolare coperto di pelo, bordo di cuoio scuro appena visibile, niente lato interno rosa, niente coda, zampe, lacci o fibbie (scartati: fagotto legato, rotolo con cinghie, pelle stesa con zampe, piega col lato rosa). Carne = pezzo tagliato irregolare con osso spezzato, senza spago né grasso a calotta (scartati: prosciutto conservato, coscia da cartone). Prompt in `art/concept/items/resources/hide_wolf/` e `meat_wolf/`.
- 2026-12-16 — vestiti: outfit in due tempi (scelta dell'utente dopo il `raider`, accessori fusi e storti nella forma generata tutta insieme): prima la base semplice del 3D, poi gli accessori come pezzi separati attaccati al capo (sono loro a rendere unico l'outfit e a far leggere la rarità), texture unica per capo alla fine. Passi in `.claude/skills/asset-outfit/references/outfit-intero.md`.
- 2026-12-16 — minimappa (grill con l'utente): sagome per categoria e colore disegnate da noi (non game-icons.net), freccia del PG bianca, contenitore già aperto = baule aperto in oro spento (richiesta dell'utente: deve essere chiaro se è già stato aperto).
- 2026-12-16 — minimappa: i cadaveri hanno una sagoma loro, un teschio uguale per tutti i nemici (richiesta dell'utente), con lo stesso oro / oro spento per «da aprire» / «già aperto»; il baule resta ai bauli.
- 2026-12-15 — nuova categoria `creatures` (prefisso `creature`) col lupo, primo nemico: concept di 3/4 di profilo su 4 zampe separate (base per il 3D con scheletro quadrupede); concept v01 approvato dall'utente (cand3 senza tagli rossi), il 3D lo fa l'utente su Meshy.
- 2026-12-15 — terreno del plastico della mappa del mondo (`ui/world_map`): non un t2i libero (Klein mette sempre un cerchio al centro, simmetrico), ma una bozza a macchie di colore con le zone al loro posto (`tools/world_map_guide.py`) ridipinta con Klein Edit; niente sentieri nell'immagine (li disegna il gioco).
- 2026-12-15 — X di chiusura uguali in tutti i pannelli (richiesta utente): quella delle Impostazioni con fondo, un poco più piccola (56 px invece di 64) e spostata dentro la cornice, variante `CloseButton`.
- 2026-12-15 — artwork di caricamento (`ui_loading_art` v01): render 3D come il gioco col PG dell'outfit base, ascia abbassata in mano; scartata la prima prova dipinta con un vichingo generico e l'ascia in spalla (l'utente: «poco coerenti», «il problema era la posizione dell'ascia»).
- 2026-12-15 — outfit intero con Tripo (regola dell'utente): oltre alle viste del corpo intero si fanno sempre anche le viste di ogni capo da solo (davanti, dietro, lato, in primo piano), per colorare i capi uno alla volta; sul set intero le texture uscivano sfocate → skill `asset-outfit` → `references/outfit-intero.md`.
- 2026-12-14 — icone di Zaino e Crafting: sagome piene crema di game-icons.net (`knapsack`, `anvil` di Lorc) al posto di quelle a linee (scelta dell'utente su un confronto; generarle con ComfyUI scartato: a 48 px le dipinte si leggono peggio). Stessa famiglia della mano della raccolta. Poi anche Impostazioni (`cog`) e Costruisci (`wood-cabin` di Delapouite): i pulsanti di menu dell'HUD sono sagome piene, non più a linee.
- 2026-12-14 — HUD per il pollice (richiesta dell'utente): joystick dinamico su tutta la fascia sinistra (cerchio 170 px), contestuale da 72 a 112 px, Crafting e Zaino in basso a destra sulla riga degli slot rapidi, alla loro sinistra, Costruisci in alto a destra al posto del Crafting. → `docs/ui.md` → HUD.
- 2026-12-14 — barra del nemico agganciato sopra la sua testa (scelta dell'utente, prima era in alto al centro dell'HUD) e anello ambra tratteggiato a terra sotto di lui (richiesta dell'utente, preso dal canvas).
- 2026-12-14 — vestiti: il metodo di ogni capo (Meshy a crediti, o TRELLIS + basi gratis) si chiede all'utente ogni volta, con saldo e costo, perché i crediti possono finire; finitura con un comando solo (`tools/finish_wear.py`); skill `asset-outfit` riordinata in passi 1–8 uguali per i due metodi.
- 2026-12-14 — vestiti: outfit `epic` = `berserker` (scelta dell'utente tra tre direzioni): pelle d'orso bruno scuro con testa-cappuccio, petto nudo con bandoliera, accento rosso ocra e bronzo, trofei d'orso. Scala della rarità: stoffa → acciaio scuro → selvaggio con trofei e primo colore caldo; le rune luminose restano per un leggendario. Nel prompt solo qualità visive, mai nomi di giochi.
- 2026-12-14 — capi: secondo metodo Meshy accanto allo standard, scelto dall'utente col consiglio della skill `asset-outfit` (capo intero per torso e braghe misti, pezzo rigido per l'elmo: posa in scala uniforme e ritocco a mano, non fit da script); dopo UltraTex si controlla anche la luminanza col concept.
- 2026-12-13 — vestiti: **standard dei capi** (richiesta dell'utente dopo i bracciali `huscarl`: metodo riproducibile, valori facili da cambiare, forme coerenti tra outfit). Un metodo solo: strato sotto dal corpo, TRELLIS solo per sagoma e pieghe dei capi morbidi, pezzi rigidi su un osso dalla mesh di base dello slot più la ricetta del capo, colore UltraTex. Numeri in un file (`tools/blender/wear_rules.py`), controllo unico `WEAR ok`. Per i concept: l'ingombro è dello slot, lo stile è del capo. → `docs/character.md` → «Standard dei capi», skill `asset-outfit`.

- 2026-12-12 — vestiti: **regole dei capi** per gli outfit futuri. Lunghezze fisse dove i capi si incontrano, così pezzi di outfit diversi si combinano senza invadersi: il guanto copre la fine della manica (metà avambraccio), lo stivale arriva sotto il ginocchio sopra le braghe, il torso copre la vita delle braghe fino a metà coscia. Concept con le frasi `WEAR_LIMITS`, controllo `tools/blender/wear_lengths.py`; centimetri, non millimetri (scelta dell'utente). La parte di un capo coperta da un altro non si disegna (`wear_part_<zona>`, spenta dal capo sopra), così gli spessori non contano. Dettagli in `docs/character.md` → «Regole dei capi».

- 2026-12-12 — kit UI: **Zaino più denso** (l'utente trovava ancora più gradevole lo Zaino dei giochi di riferimento: mancavano densità e informazioni, non ornamento). Slot più chiari del pannello e ravvicinati, icone a tutto slot, quantità più grande, azioni sempre visibili, velo a vignetta dietro i pannelli.

- 2026-12-12 — kit UI: **cornice nordica** sul kit D (richiesta dell'utente: la UI era «piatta», «poco fantasy», sembrava «l'interfaccia di un software»; voleva colori e tratti nordici senza stravolgere). Scelta dopo un confronto a livelli: l'utente ha chiesto che i dettagli non fossero fregi «all'interno» ma «proprio parte dell'interfaccia», quindi il bordo stesso cambia forma (angoli smussati, doppio filo scuro + bronzo, borchie, targa del titolo). Cadono tre regole di prima: «solo `StyleBoxFlat`, niente 9-slice» (ora un atlas 9-slice), «niente ardesia blu» e «niente gradienti»; selezione da bianco a crema. Restano escluse le cornici di materiale scartate l'8 dicembre.

- 2026-12-12 — vestiti: i dettagli del concept che sporgono o si sovrappongono (piastre, spallacci, bracciali, cintura e fibbia, borse, bordi spessi) si modellano come pezzi di geometria separati e ben visibili sopra lo strato di base, non dipinti; nei concept dei capi vanno chiesti come pezzi distinti e spessi appoggiati sopra lo strato sotto (restano vietate solo le parti molli che pendono). Richiesta dell'utente: i capi sembravano tutti uguali, senza profondità. Skill `asset-outfit` → passo 2 (concept ed elenco dei dettagli).

- 2026-12-12 — vestiti: outfit `rare` = armatura pesante nordica a piastre (acciaio scuro, ferro brunito, cotta di maglia grigia, pelliccia di lupo grigia, niente colori accesi), outfit `huscarl` concept v01. Riferimento chiesto dall'utente: le armature pesanti nordiche e d'acciaio dei fantasy; nel prompt solo le qualità visive (piastre spesse sovrapposte, spallacci a lame, nodi incisi solo sui bordi), mai il nome del gioco.
- 2026-12-12 — vestiti: dopo UltraTex la tinta media del capo si confronta con quella del concept e, se è più satura, si corregge sull'albedo (stivali `base` v04: cuoio da s 0,73 a 0,52, valore ×0,85, per stare con guanti e cintura); il giudizio si dà nel viewer con l'outfit intero. Scelta dell'utente sugli stivali v04.
- 2026-12-12 — vestiti: il colore di un capo può venire da UltraTex (template ComfyUI, FLUX.2 Klein 9B) dipinto sulla mesh pulita dal concept, invece che cotto da TRELLIS: più fedele al concept, niente `--lift` né chiazze (tunica `base` v06, scelta dell'utente dopo il confronto con la v05). Workflow `comfy/workflows/ultratex_texture_mesh.json`, skill `asset-outfit` → passo 4 (colore). Il verde della tunica resta quello del concept anche se più scuro della tinta comune dell'outfit.
- 2026-12-12 — rarità negli slot (richiesta utente: «sfondo blu che cattura l'occhio» sugli oggetti rari, comuni senza sfondo): fondo colorato con alone e bordo del colore della rarità; selezione da bordo ambra 3 px a bordo bianco 2 px, «più in tema e più leggero».
- 2026-12-12 — rarità negli slot, seconda versione (l'utente: «troppo diverso» dagli esempi del genere che aveva mostrato): fondo quasi pieno poco saturo con bordo scuro e filo chiaro interno al posto del blu elettrico con alone e bordo azzurro.
- 2026-12-12 — rarità negli slot, terza versione (l'utente: al centro gli esempi sono «meno colorati», con più gradiente): il colore pieno sta ai bordi e il centro sfuma in grigio-ardesia; prima era il contrario (centro più chiaro).
- 2026-12-12 — trascinamento nello Zaino (richiesta utente: «un leggero hint» sullo slot giusto): lo slot d'equipaggiamento che accetta l'oggetto trascinato si accende con un bordo bianco tenue, più leggero della selezione; niente ambra.
- 2026-12-12 — crafting: dietro l'icona grande della scheda vetro con alone invece della pergamena del riferimento (scelta dell'utente: resta il kit D, nessun asset nuovo).
- 2026-12-12 — Zaino: suoni per famiglia di oggetto (materiali, attrezzi, vestiti, armatura) × posare/equipaggiare + tonfo di rifiuto, con un rimbalzo dello slot e vibrazione all'equipaggiamento (richiesta utente: azioni «con più peso», immersive ma con pochi suoni generici; `docs/ui.md` → "Suoni dello Zaino").
- 2026-12-12 — crafting: Crea diventa una barra ambra «Creazione…» della stessa misura (variante `CraftProgress`), con i suoni del lavoro sotto (richiesta utente: la «classica barra breve di caricamento» e un crafting soddisfacente).
- 2026-12-12 — notifica di creazione (scelta dell'utente): icona + «Creato» + nome e «×N» in ambra, vetro piccolo in alto al centro, al posto di un messaggio generico.
- 2026-12-12 — impostazioni: volume con slider (non −/+ a passi del 10 % della bozza) e altoparlante per il muto di ogni canale (richiesta utente: poter togliere la musica con un tocco).
- 2026-12-11 — outfit: tinte comuni per materiale decise per tutto l'outfit (outfit `base`: lana verde spenta, lana grezza beige, feltro grigio-bruno, un solo cuoio bruno per tutti i pezzi di cuoio) e ombre di contatto cotte con tutti i capi insieme, in una texture ORM che scurisce solo la luce ambiente (scelta dell'utente dopo una prova A/B contro l'ombra nel colore). Script `tools/_archivio/blender/shade_outfit.py`, skill `asset-outfit` → `references/archivio/passata-finale.md`.
- 2026-12-11 — barra della vita e pillole delle statistiche nel tema Godot (varianti `HealthBar` e `Pill`), riprese dalle schede `Esplorazione` e `InventarioD` del canvas: prima barra e prime statistiche del PG (vestiti con difesa e riduzione danni).
- 2026-12-11 — capi dei vestiti: ognuno ha un concept suo (`FRAMING_WEAR_PIECE`, capo vuoto su manichino invisibile con le maniche in T come il corpo a riposo) che va a TRELLIS.2, per avere dettaglio e texture veri. Il modello fatto solo dalla superficie del corpo resta il segnaposto per vestibilità e pesi (richiesta utente: la tunica a tinta unita era «molto poco dettagliata»).
- 2026-12-11 — outfit: capi `wear_<capo>_<outfit>`, cartelle per outfit, una rarità per outfit (richiesta utente: outfit completi riconoscibili e futura rarità). Regole in `docs/character.md` → "Outfit: capi, nomi e rarità", indice in `art/catalog.md` → "Outfit".
- 2026-12-11 — nuova categoria `wear` (`items/wear`): il concept di vestiti e outfit è il PG vestito (uomo, corporatura massiccia), fronte e retro affiancati in A-pose (`FRAMING_WEAR`), per fissare forme e colori prima di modellare i capi in Blender sulla superficie del corpo v04.
- 2026-12-11 — icone dei vestiti: capo dritto di 3/4 (`render_icon.py --wear`, paio di guanti `--pair`) invece della diagonale degli attrezzi, che storceva la tunica; camera, luci e dimensioni come le altre icone.
- 2026-12-11 — piante basse (felce; erba provata e rimandata): texture su fondo bianco col gambo in basso come il ciuffo del pino (felce = fronda vista dall'alto, erba = ciuffo visto di lato; prompt nei `.txt` accanto a `art/concept/environment/plants/*/plant_*_texture_v01.png`), poi cards aperte con `tools/blender/make_plant_cards.py`, che rende la texture più satura e più scura (`--sat 1.7 --gain 0.85`): con la luce A (AgX) l'oliva poco saturo usciva grigiastro.
- 2026-12-11 — materiali dei vestiti: ruvidità per materiale nel canale G della ORM (lana/feltro opachi 0,95, lino 0,90, cuoio 0,62 più lucido dove consumato); niente `Rim` sulla stoffa (provato, scartato: sembra velluto). Outfit `base` v03, `shade_outfit.py --rough-only`, skill `asset-outfit` → `references/archivio/passata-finale.md`.
- 2026-12-09 — musica: indicazioni per una resa "umana" e organica (sezione "Musica"), come leve da usare sul problema sentito e non come divieti; riferimento = i tag della base v01, che sono venuti bene. Droni e vento ammessi come sottofondo morbido (richiesta utente: regole non rigide). Stile e reference si chiedono sempre all'inizio.

- 2026-12-09 — musica: nei prompt audio (ACE-Step) si possono citare giochi esistenti come riferimento di stile (richiesta utente: "stile Skyrim / Crimson Desert", orchestrale fantasy, strumentale). Il divieto resta per i prompt di immagini e 3D. Primo tentativo folk-ambient scartato: ripetitivo e poco realistico.

- 2026-12-09 — pulsanti tondi senza ombra e Raccogli da 96 a 72 px: con l'ombra il fondo sembrava nero accanto agli slot rapidi (richiesta utente).
- 2026-12-09 — pulsanti d'azione tondi: anello bianco sottile al posto di quello ambra da 4 px (richiesta utente: il giallo stonava col resto della UI). L'ambra resta per lo stato attivo (premuto, slot selezionato).
- 2026-12-09 — mano della raccolta: sagoma piena che pizzica ("Card pickup" di game-icons.net senza la carta) al posto dell'icona a linee; una disegnata a mano è stata scartata (richiesta utente, riferimento solo per la forma). Vale per le icone dei gesti nei pulsanti d'azione.
- 2026-12-09 — icona del Legno: un solo tronchetto tagliato con la sezione tonda in vista (prima idea una catasta, poi l'utente ha chiesto un pezzo solo, come il sasso), non il ramo che si raccoglie da terra (richiesta utente, con un'immagine di riferimento solo per la forma: colori e stile restano i nostri). L'icona di una risorsa può avere un modello suo, diverso dall'oggetto a terra. Per mostrare la sezione il set delle icone ha l'opzione `--toward` (testa verso la camera), da usare solo per oggetti che si riconoscono dalla faccia in testa.

- 2026-12-09 — minerali dei giacimenti realistici (richiesta utente: «il ferro non è marrone», i grumi sembravano messi lì): ferro = ematite grigio acciaio metallica con bordo di ruggine bruna, rame = rame nativo arancio metallico con verderame; minerale dipinto dentro le cavità a faccette irregolari più cristalli tozzi, mai lenti lisce o spine (`docs/gameplay.md` → "Rocce = giacimenti").
- 2026-12-09 — modelli più leggeri: texture JPEG nel `.glb` e rocce a 512 (richiesta utente: il giacimento pesava 2,8 MB; ora 0,18 MB, stessa resa dall'alto). Provato anche 2000 tris sulla roccia: la decimazione fa spigoli schizzati, si resta a 3000.
- 2026-12-09 — alberi: bassi (~6 m), radi, tronco e rami portanti visibili, fogliame a ciuffi piccoli appesi ai rami, rametti secchi che sporgono (richiesta utente: il pino v01 a cono pieno di 8 m era troppo alto e fitto). Servono due texture su fondo bianco col fusto in basso: ciuffo di aghi e ramo secco (prompt nei `.txt` accanto a `art/concept/environment/trees/pine/tree_pine_sprig_texture_v01.png` e `tree_pine_twig_texture_v01.png`; il ciuffo è un ventaglio di rametti stretti, non una fronda ovale). Approvato come `tree_pine_base_model_v02`.
- 2026-12-09 — HUD: i pulsanti di menu sono solo icona senza fondo (richiesta utente, come negli esempi del genere); il vetro scuro resta su pannelli, joystick, pulsanti d'azione e slot.
- 2026-12-08 — niente neve/ghiaccio sugli oggetti base (richiesta utente sul piccone).
- 2026-12-08 — per modificare un'immagine si usa Image Edit, non si rigenera da zero (rigenerare cambia la forma).
- 2026-12-08 — icone inventario = render del modello 3D finale con set fisso in Blender, non il concept ritagliato (il concept non corrisponde al modello e non esiste per le varianti di materiale). Ogni oggetto da inventario deve avere l'icona; stato tracciato in `art/catalog.md`.
- 2026-12-08 — texture del terreno: tileabili, vista dall'alto, luce piatta; mappe PBR ricavate dall'albedo con script, non generate. Le giunture si tolgono con `tile.py` (spostamento di metà + fusione), non con Klein Edit: l'edit non toglie la linea della giuntura e sposta i colori.
- 2026-12-08 — budget modelli 3D per categoria (tabella sopra), validato sul piccone v01: 800 tris + texture 256 = 0,22 MB contro 40 MB dell'output grezzo, silhouette e ombreggiatura invariate dalla visuale di gioco.
- 2026-12-08 — oggetti da impugnare: manico dritto da 5 cm alla presa (prima 4 cm: troppo esile, l'utente lo voleva "più massiccio") e punto `Grip` nel modello (sezione "Oggetti da impugnare"). Motivo: il manico del piccone v01 (9,4 cm) era spesso il doppio del pugno e le dita entravano nel legno; nei giochi la presa si fa con pose della mano su manici di spessore standard, non con la fisica.
- 2026-12-08 — oggetti a due mani: punto `Grip2` (mano sinistra) nel modello, sotto `Grip`; se c'è, il personaggio impugna a due mani in automatico (docs/character.md → "A due mani"). Il piccone diventa a due mani: `Grip` spostato da 0,12 a 0,21 per far stare la sinistra sotto la destra.
- 2026-12-08 — oggetti a due mani mentre il personaggio si muove: in spalla con la sola destra (scelta dall'utente tra quattro pose viste dalla camera di gioco); a due mani davanti al petto, da dietro e dall'alto, le braccia sparivano. Le due mani solo nelle animazioni d'azione (docs/character.md → "A due mani").
- 2026-12-08 — lancia base: 1,7 m, a una mano, `Grip` sulla fascia di cuoio a 0,35 m dal fondo (scelta utente).
- 2026-12-08 — prima icona (lancia): set fisso in `tools/blender/render_icon.py`; senza contorno scuro (provato con contorno 3 px, l'utente ha scelto senza).
- 2026-12-17 — kit UI: pulsante rosso `DangerButton`, riquadro d'avviso `WarnPanel` e pallino della selezione multipla, per distruggere oggetti nello Zaino (`docs/ui.md` → «Distruggere oggetti nello Zaino»).
- 2026-12-08 — kit UI: direzione D «Moderna, vetro scuro» (sezione "Interfaccia"). Scartate legno e ferro, cuoio e pergamena, pietra runica: l'utente le trovava "di vecchio", voleva un look moderno come quello dei survival mobile recenti. Accento ambra.
- 2026-12-22 — «il focolare contro il freddo» costruita: atmosfere come dati, neve a strati, texture v02 di erba e sottobosco, tavola di tinte unica e misure delle piante (sezione «Direzione»). Motivo: l'utente trovava il gioco «amatoriale» e voleva un contesto coerente in ogni luogo.
- 2026-12-22 — mappa del mondo non più pastello: fredda e spenta come le terre, con l'accampamento unico punto caldo (scelta dell'utente). Nello stesso giro: luce dei tumuli meno arancione, guardie, predoni e bauli schiariti, cristalli della conca di ghiaccio dimezzati.
- 2026-12-23 — il mondo che reagisce e l'ambientazione (richiesta dell'utente, solo grafica): orme, manto a terra, neve e fango addosso, nemici che si sgretolano, un luogo memorabile per terra, lame di luce, nebbia nelle conche. Approvati dall'utente lo stesso giorno sui fogli prima/dopo → `docs/world.md`.
- 2026-12-25 — nebbia ai bordi: da lenzuolo piatto a banco basso con gobbe e margini sfilacciati, come nelle schermate di riferimento di Frostborn; pieghe grigio-azzurre, mai celesti (sembrerebbe cielo visto dall'alto), colore di ogni terra. Da confermare con F5.
- 2026-12-28 — tolto il guardiano (`warden`: outfit e tre armi, metodo vecchio con Tripo e modelli ridipinti), scelta dell'utente: le armi si rifanno nuove, i vestiti seguono tutti la strada 3D Builds → `TODO.md` → «Scala di progressione da rifare».
- 2026-12-28 — tolti anche il custode delle rune (`runekeeper`: outfit e tre armi) e gli zaini dopo il primo, scelta dell'utente: confermato solo lo zaino di livello 1, gli altri si rifanno → `TODO.md` → «Scala di progressione da rifare». Tolti dal progetto anche i cinque outfit archiviati di metà dicembre: niente cartelle di archivio, quello che si toglie resta nella storia di git.
- 2026-12-28 — **armi della serie del corvo** (spada `weapon_sword_raven`, approvata dall'utente): acciaio brunito coi fili chiari, penne d'acciaio, bronzo a treccia, cuoio nero, un granato. Il corvo si dice con le ali (guardia) e la penna incisa (lama), niente teste di corvo. Lancia e ascia seguono la stessa famiglia.
- 2026-12-28 — **stoffa e zaini nelle icone** (zaino da viaggio, tessuto spesso, approvati dall'utente): lana a spina di pesce color avena, strati gonfi che cedono ai bordi, orlo cucito a mano col filo bruno; niente righe colorate sulla stoffa (rosse provate, tolte dall'utente) e niente bordi a costine, che sembrano cartone. Uno zaino mostra i materiali della sua ricetta.
- 2026-12-28 — **zaino comune rifatto** (richiesta dell'utente: quello di Tripo, liscio e azzurro, stonava; deve essere «più scarno e piccolo» del raro; approvato il 2026-12-28): sacco di canapa bruna stretto da una corda, fondo di cuoio cucito a croce, una toppa. Stessa famiglia del cacciatore povero. Gli zaini si vedono addosso: icona e modello escono dagli stessi volumi.
- 2026-12-28 — **lo zaino non copre l'outfit**: cinghie solo dietro, niente sul petto (utente: meglio meno realismo che un'imbracatura troppo evidente).
- 2026-12-28 — **vesti lunghe** (serie del mago): l'orlo sta fra il 35% e l'80% dalla caviglia al ginocchio, sotto la cima degli stivali e sopra il collo del piede, mai a mezzo ginocchio. Il mago si riconosce da lontano dalla sagoma lunga e dal bordo chiaro del cappuccio, non dal metallo. La sua magia è il **fuoco caldo del focolare**: l'azzurro resta dei morti. Pelo attorno al viso: ciuffi veri su tre giri, mai riccioli scolpiti (utente: «riusciamo a fare meglio il pelo?»). Nel gioco dallo stesso giorno.
- 2026-12-28 — **bastoni del mago**: un'arma alta quanto una persona si riconosce dalla testa, quindi lì stanno metà dei triangoli e i dettagli; mai due gemme vicine, sembrano occhi; il bronzo lucido riflette il cielo e viene grigio, va opaco e più caldo. Rune incise: texture 1024 invece di 512, 2.125 triangoli invece di 1.500 (bastone del veggente, richiesta di più dettagli dell'utente). Nell'icona l'asta è accorciata: intera, a 64 px la testa è un puntino. La luce del suo fuoco è chiara (`Staff.WARM`): arancione piena tinge il terreno di rosso.
- 2026-12-29 — **corone** (l'utente sull'epico del mago: «meno che sembri un gallo»): punte alte, curve e tutte rosse fanno una cresta. Punte dritte, regolari e basse, di metallo scuro bordato; il colore acceso solo in un filo. Vale per ogni cosa che sta in cima alla testa.
