# Style guide — frostborn-like

Fonte unica dello stile visivo. Le skill `asset-*` leggono questo file: **cambia qui, non nei prompt sparsi**.
Ultimo aggiornamento: 2026-12-08 (prima versione, da affinare man mano).

## Direzione artistica

Survival fantasy nordico (vichingo, terre ghiacciate e maledette), camera isometrica dall'alto su mobile.
Riferimenti di **genere** (non da copiare): survival vichinghi per mobile in stile "stylized-realistic", fantasy medievale tipo Skyrim, realismo "leggibile" alla Crimson Desert.

- **Realismo moderato**: materiali credibili (legno con venature, ferro battuto, cuoio cucito, pietra scheggiata), proporzioni reali, ma forme **semplificate e un po' massicce** per leggersi da lontano su uno schermo piccolo.
- **Leggibilità prima del dettaglio**: sagoma chiara, poche parti grandi, niente micro-ornamenti. Un oggetto si deve riconoscere a 64 px.
- **Usura**: tutto è fatto a mano e usato: graffi, bordi consumati, legno scurito. Niente di lucido o nuovo di fabbrica.
- **Palette**: ardesia medio `#42525e` → `#2a353e` per i pannelli grandi (α 0,97), più scura `#1c242b` per i pannelli piccoli e le schede; incassi (caselle, pillole, riquadri dentro i pannelli) ancora più scuri; testo `#eef2f3`, secondario `#b4c0c6`; **un solo accento: azzurro ghiaccio** `#8fd6f2` (selezione, pulsante principale, avanzamento, «×N»), freddo contro le icone calde; bronzo `#c9ab74` solo per staffe, divisori e livello.
- **Niente**: testo, loghi, cartoon/chibi, cel-shading marcato, look plasticoso, sci-fi.

### Direzione: il focolare contro il freddo

Scelta dell'utente del 2026-12-22; costruita lo stesso giorno sulla branch `feature/direzione-artistica`, da confermare giocando. Come funziona nel gioco: `docs/world.md` → «Atmosfere» e «Neve». Foto di partenza in `art/concept/style/focolare_contro_freddo/`; foto di oggi con `tools/godot/style_shot.gd`.

- **Idea**: la base è calda e sicura; più ci si allontana, più il mondo è freddo, spento e buio. Il caldo lo portano solo il fuoco, le torce e il PG: il colore ha un significato. Da Frostborn forme e leggibilità, da Diablo 4 luce e atmosfera. Riferimenti confermati dall'utente il 2026-12-23: Enshrouded, Diablo, Frostborn, sempre attenti alle prestazioni.
- **Fisso ovunque**: scala e dettaglio del terreno (texture più fitte e più morbide di oggi), forme, materiali, colori di base poco saturi, PG sempre leggibile e punto più caldo della scena, luce calda contro ombre fredde.
- **Cambia con ora, meteo e zona**: solo luce e aria (sole, luce ambiente, nebbia, neve, pioggia). Le texture restano neutre: l'atmosfera non si dipinge nei colori.

Regole per tenerla coerente in ogni luogo (2026-12-22):
- **Suolo calmo, figure leggibili**: il terreno ha poco contrasto (grana al 60%, saturazione 0,7) e macchie larghe e morbide prese da una texture senza giunture; mai rumore calcolato nello shader (si vedevano i quadrati).
- **Verdi spenti, legno morto grigio**: una sola tavola di tinte per tutte le piante, `TINTS` in `tools/godot/import_vegetation.gd`; una pianta nuova si aggiunge lì, non si ritinge zona per zona.
- **Misure delle piante rispetto al PG (1,85 m)**: felci al ginocchio, ginepro alla coscia (~0,7 m, largo ~1,55 m; dal 2026-12-24), altri cespugli fino alla vita (0,75–1,5 m), cespuglio di bacche a metà coscia (~0,65 m, largo ~1,1 m; dal 2026-12-24), ciuffo di fibre sotto la vita (~0,9 m), funghi al polpaccio (gruppetto ~0,35 m, largo ~0,6 m; dal 2026-12-25, più grossi del vero: si raccolgono, e a misura vera dalla camera erano un puntino).
- **Ogni cosa tocca terra**: felci e piante si scuriscono al piede (`foot` in `wind_sway.gdshaderinc`), gli oggetti bassi seguono la pendenza e affondano di quanto sporgono (`Ground.lie`, `Ground.overhang_box`).
- **La neve ricopre, non colora**: si posa a strati sopra il suolo, dove ha un motivo per stare (contro le rocce, sottovento, poca sotto le chiome).
- **Il caldo sta vicino al fuoco**: anche nei tumuli la luce delle torce si spegne verso il grigio della pietra; mai una stanza tutta arancione, il PG in cuoio ci si perde. Nessuno è una sagoma nera: i vestiti scuri si schiariscono con la tinta (`wear_tint` sopra 1).
- **Tinte di zona leggere**: `ground_tint` corregge il suolo, non lo colora (la Gola era arancione acceso).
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
- `items/bags` — zaini e sacchi che allargano lo Zaino (primo: `bag_backpack`, 2026-12-19)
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

Direzione **E: tono medio e luce** (2026-12-19, scelta dell'utente sul canvas, riga «Zaino: oggi e proposta E»; prima la D «cornice nordica», 2026-12-12). Perché: la D era piatta e poco leggibile, perché tante linee sottili su un fondo quasi nero schiacciano tutto. La profondità si fa con **tono, ombre interne e luce dall'alto**, non con le cornici; il carattere nordico resta in poco bronzo (staffe agli angoli, divisori, livello). Atlas: `tools/ui/make_ui_atlas.py`. I punti qui sotto ancora sulla D (segnalini, barre del Crafting e delle Impostazioni) valgono finché non si rivedono.

**Pannelli a schermo intero «F»** (2026-12-21, scelta dell'utente dopo il confronto misurato con i survival mobile di riferimento; vale per Zaino, Crafting, Stazioni, Bottino/Baule, Impostazioni e vince sui punti E qui sotto dove contrastano). Perché: il kit E restava meno bello per **valore** (fondo troppo scuro), **scala del testo** (troppo piccolo) e **vuoti**, più l'effetto «finestra di un'app»; le cornici contavano poco.
- **Impianto**: il pannello **è lo schermo** (niente finestra, targa, staffe bronzo né velo sul gioco); titolo in alto a sinistra (`ScreenTitle`, Barlow Condensed Regular 32, chiaro); a destra **striscia «Chiudi»** a tutta altezza (104 px, `#2a353e` α 0,96, filo di luce a sinistra) con X 40 px e la scritta «Chiudi» sotto, senza riquadro. Margine interno sinistro 48 px (notch).
- **Fondo**: sfumato radiale blu-acciaio, `#4f6577` in alto a sinistra del centro → `#364552` ai bordi (`GlassPanel` del tema `screen_theme.tres`). Impostazioni: stesso fondo un po' trasparente (α 0,82) per vedere dal vivo i cambi di grafica.
- **Caselle** (variante `Slot`): piatte, `#2b3843` piene, `#29363f` α 0,85 vuote, angoli 6 px, filo di luce in basso; selezionata con l'anello ghiaccio del kit E. Schede (`DetailPanel`) `#313d49` α 0,95, angoli 8. Finestre sopra un pannello (Distruggi, `DialogPanel`): `#3e4d5b`, angoli 12, filo chiaro α 0,08 e ombra morbida 24 px.
- **Testi**: **Barlow Condensed** ovunque nei pannelli: base Regular 20 px, nomi Medium 24 (`NameLabel`), secondari Regular 19 `#c9d2d8` (`DimLabel`, più chiari di prima), titoli di sezione SemiBold 22–30, pulsanti 20–22, quantità nelle caselle 22. Mai sotto 19 px nei pannelli.
- **Densità**: tessere grandi con l'icona che le riempie e **il nome dentro la tessera**, in basso a sinistra con contorno scuro (Crafting: tessere 132 px su 4 colonne; ingredienti 96 px con «posseduti/richiesti» dentro in basso a destra). Zaino: caselle 100 px (si stringono se lo zaino non sta), equipaggiamento 88 px, personaggio 330×470.

**HUD «F»** (2026-12-21, scelta dell'utente; vince sui punti E qui sotto dove contrastano):
- **Carattere**: Barlow Condensed anche nel tema base `ui_theme.tres` (HUD, notifiche, bersaglio, scheda dell'oggetto, Costruzione, Mappa del mondo): base Regular 19, nomi Medium 22, secondari 18 `#c9d2d8`, pulsanti 19–21; testo sul mondo bianco con ombra e contorno scuro α 0,45.
- **Icone del menu**: posti come nel riferimento — in alto accanto alla minimappa solo le icone di sistema (Impostazioni, poi missioni e simili), **Crafting e Zaino in basso a sinistra degli slot rapidi**, **Costruisci sotto la minimappa** (correzione dell'utente del 2026-12-21: non tutte in alto); 64 px con sagome bianche di ~56 px (SVG importati a scala 1,4), su un alone scuro morbido senza fondo (variante `HudIcon`).
- **Slot rapidi**: vetro scuro `#12171c` α 0,58 (vuoti α 0,34) con **filo chiaro** α 0,22, angoli 6; scelto = filo ghiaccio 2 px con alone. La rarità sull'HUD colora **solo il filo**, mai il fondo.
- **Misure uniformi** (richiesta dell'utente, 2026-12-21): slot rapidi e icone accanto 72 px, pulsante dell'arma 108 (1,5 volte uno slot), pulsanti tondi secondari (Raccogli, consumabili) 72–84, mosse, urlo e schivata 88 (2026-12-22: si toccano senza guardare); mai un pulsante d'azione molto più grande del resto.
- **Adesso** (2026-12-24): il rosso acceso `#ff6b3d` con un anello che si stringe vuol dire «premi ora», e solo quello: sul pulsante Schivata e nel lampo davanti a chi sta per colpire. L'oro resta dei colpi forti e delle occasioni del giocatore («Schivato!», anello ai piedi di chi è scoperto).
- **Joystick**: **anello** chiaro α 0,55 di 3 px su un velo appena scuro, levetta piena chiara α 0,8.
- **Vita**: barra 16 px con filo chiaro α 0,22 attorno.
- **Suggerimenti** (primi passi, 2026-12-23): riquadro piccolo con una **punta** dello stesso colore (20 px di base, 10 di altezza) verso il comando di cui parla.
- **Costruzione, scheda dell'oggetto, Cheat**: fondo nel blu dei pannelli F (`#3e4f5e` α 0,95, angoli 10; scheda `#3e4d5b` con ombra), niente bronzo; titolo della Costruzione bianco, non in maiuscolo.

- **Palette**: vetro ardesia freddo `#1e272d` → `#0e1216` (dall'alto in basso, α 0,95), bordo esterno quasi nero `#07090b`, **filo bronzo** `#c9ab74`, filo acciaio `#56626a` (slot e pulsanti secondari), crema `#e9dfc6` per la selezione, titoli `#ece4d2`.
- **Pannelli grandi** (Zaino, Crafting, Impostazioni): angoli tondi 14 px, **niente bordo scuro né doppio filo né borchie**; luce dall'alto (gradiente più chiaro in alto, filo di luce bianco α 0,06–0,10 sul bordo), **staffe di bronzo** a L sui quattro angoli; titolo su una scheda scura tonda in alto al centro.
- **Pannelli piccoli** (scheda dell'oggetto, riquadro del personaggio, scheda del crafting, notifiche): angoli tondi 10 px, fondo `#1c242b` α 0,92, filo di luce α 0,06; niente bronzo.
- **Caselle (slot)**: **incassate**, più scure del pannello (`#253039` piene, `#181f25` α 0,78 vuote), angoli tondi 8 px, **ombra interna** in alto e filo di luce in basso, **nessun bordo**; **selezionata = anello ghiaccio** 2 px più un alone interno, fondo `#3f4e5a`. **Zaino**: 5 colonne, caselle 88 px a 6 px di distanza, che si stringono da sole (fino a 56) se uno zaino più grande non starebbe nello schermo a 720 px di altezza; l'**icona riempie la casella e sporge appena** (2 px ai lati, 4 in alto: `ItemSlot.ICON_SPILL`), quantità in Barlow Bold 18 px con contorno scuro in basso a destra; barretta di durabilità 4 px in basso (verde `#9cc27a`, rossa `#e0705a` sotto il 25%). Le azioni dell'oggetto scelto restano sempre visibili, spente se non valgono. Casella dove si può lasciare l'oggetto trascinato = anello chiaro `#cfd6d9` e velo bianco α 0,1 (variante `SlotDropTarget`), solo mentre si trascina. **Pulsanti secondari** (`SecondaryButton`, `ChoiceButton`): **in rilievo**, gradiente `#4a5964` → `#38444e` con un labbro scuro di 3 px sotto; i `Button` semplici restano incassati come le caselle.
- **Segnalini sulla mappa del mondo** (2026-12-17): medaglione scuro tondo con l'icona del tipo di luogo (sagome della minimappa) e **anello nel colore della difficoltà** (verde `#7fae5a`, arancione `#e3a24a`, rosso `#d45a4a`, base bronzo), sotto una targa a trapezio col nome in maiuscolo e un piccolo rombo della difficoltà a sinistra; spento con «In arrivo» per le zone non costruite, alone crema se selezionato, elmo dove si è. Stessa misura a ogni zoom.
- **Rarità negli slot** (Zaino, equipaggiamento, slot rapidi): comune senza fondo; dalla non comune in su fondo del colore della rarità, **pieno ai bordi** (blu acciaio, non elettrico) e che **verso il centro sfuma in un'ardesia desaturata e più scura**, più acceso in alto a sinistra e più spento in basso a destra; il **filo della cornice prende il colore chiaro della rarità** (non comune `#6fa283`, raro `#5f93bd`, epico `#8a70c0`) come filo della casella. Niente alone luminoso. Fondi: non comune `#33523f`, raro `#1f4f75`, epico `#45336b`; leggendario da decidere (non ambra, è dell'accento). Selezionato: anello ghiaccio come gli altri, il fondo della rarità resta. In Godot `rarity_slot.gdshader` su un `ColorRect` dietro l'icona (angoli tondi, rientrato di 1 px), colori e cornice nel tema (tipo `Rarity`).
- **Pulsante principale** (Crea, Impugna, Indossa, Torna al gioco): rettangolo tondo 8 px **in rilievo**, ghiaccio `#a9e2f7` → `#6cbbe0` con labbro `#2f6f8f`, testo scuro `#0b1820` Barlow Bold 18 px. Spento: `#2a343c` piatto, testo `#7d8a91`.
- **Pulsante di distruzione** (Distruggi, 2026-12-17; variante `DangerButton`, cella `danger` dell'atlas): stessa forma in rilievo del principale, rosso `#c4543e` → `#93361f` con labbro `#5c1e12`, testo chiaro `#fff6f0`; spento come il principale. Solo per azioni che non si annullano, sempre dentro una conferma o accanto ad Annulla.
- **Avvisi** (variante `WarnPanel`): riquadro ambra α 0,12 con filo ambra α 0,55, icona `ui_warning_base_icon_v01.svg` ambra e testo `#f3d9a6` (es. «Oggetti di valore: …» nella conferma di distruzione).
- **Selezione multipla negli slot**: pallino 22 px in alto a sinistra, vuoto (scuro α 0,7, filo crema) o spuntato (ambra `#efb760` con spunta scura), slot spuntato col bordo crema della selezione; caselle vuote α 0,45.
- **Dietro i pannelli a tutto schermo** (Zaino, Crafting): velo scuro a vignetta, `rgba(10,14,17,0.55)` al centro → `rgba(4,6,8,0.9)` ai bordi.
- **Fondo scuro solo dove serve**: pannello obiettivi, joystick, Attacco, abilità, contestuale, slot rapidi, minimappa, ritratto, indicatori di stato. I pulsanti di menu (Missioni, Eroe, Opzioni, Crafting, Zaino, Costruisci, Corsa, Emote) sono **solo icona**, chiara con ombra scura (`drop-shadow`), senza fondo né bordo né scritta; l'area di tocco resta ≥56 px.
- **HUD (kit E, 2026-12-19)**: niente fili bronzo tranne l'**anello della minimappa** (2,5 px, con ombra morbida fuori), unico tocco nordico dell'HUD. Pulsanti d'azione tondi (`RoundAction`): vetro `#1c242b` α 0,82, **senza bordo**, ombra morbida sotto (10 px, scesa di 4); spento α 0,55. **Attacco** (`RoundActionMain`): fondo un po' più chiaro e **anello ghiaccio** 3 px, l'unico pulsante con l'accento. **Arco dell'usura** (2026-12-24) in basso dentro Attacco e contestuale, col verde e il rosso della barretta nelle caselle. **Anello di lavoro** (2026-12-24) accanto a ciò che si apre: disco di vetro 76 px, anello ghiaccio di 7 px che si riempie, rosso `#e0705a` se lasciato a metà. Pillole e barra della vita senza bordo. Joystick (`VirtualJoystick`, stili nel tema): disco di vetro `#1c242b` α 0,42 con ombra, levetta chiara α 0,32; premuto più pieno, levetta con anello ghiaccio.
- **Icone dei gesti nei pulsanti d'azione** (es. mano della raccolta): sagoma **piena** `#f2f2ee`, non a sole linee, così stanno accanto alle icone 3D degli attrezzi. Si prendono da game-icons.net (CC BY 3.0, in `assets/third_party/game_icons/` con `LICENSE.txt` e autore), ritoccate e ricentrate; disegnate a mano venivano brutte.
- **Colore**: solo sulle azioni (attacco, contestuale, pulsante principale) e sulla rarità degli oggetti. Accento nei pannelli **azzurro ghiaccio `#8fd6f2`** (dal 2026-12-19) con testo scuro `#0b1820`; l'ambra `#e3a24a` resta nel mondo (anello del bersaglio) e negli avvisi. Vita `#d45a4a`, stamina `#e3c66a`.
- **Barre** (vita, creazione, volume): estremità **smussate** (non a punta). `HealthBar` (`ProgressBar`): binario scuro `#0b0e11` α 0,8 **senza bordo**, angoli tondi 5 px, alta 12 px, riempimento `#d45a4a`; la cura in arrivo è un tratto verde dopo il rosso (2026-12-24); sopra, «Vita» a sinistra e «69 / 100» a destra in Barlow Bold 17 px con ombra scura; in alto a sinistra dell'HUD, larga 330 px. `CraftProgress` (Crea del Crafting): stessa misura del pulsante che sostituisce (alta 52 px), smusso 8 px, filo bronzo 2 px, riempimento ambra `#e3a24a`; scritta al centro («Creazione…») in Barlow Bold 15 px chiara con contorno scuro (`CraftProgressLabel`).
- **Bersaglio agganciato** (2026-12-14): sopra la testa del nemico la stessa `HealthBar` in piccolo (larga 150 px, alta 9 px), sopra il nome a sinistra e «75 / 100» a destra in Barlow Bold 14 px con ombra scura; il numero del danno parte sopra la barra. A terra un **anello ambra `#e3a24a` a filo luminoso** (dal 2026-12-18: linea sottile piena, bagliore morbido ai due lati, ombra scura appena fuori; prima tratteggiato), diametro 1,3 m; a vita zero più tenue (α 0,4). **Contenitore a portata** (cadavere da saccheggiare, 2026-12-16): stesso anello ma **verde `#9cc27a`**, diametro 1,8 m. Niente cornice né fondo sulla barra del nemico: si legge sul terreno grazie al fondo scuro della barra.
- **Slider del volume** (`HSlider` del tema): binario alto 12 px, fondo `#0b0d0f` con filo bronzo α 0,7 e smusso 4 px, parte piena crema `#ece4d2`; cursore ottagonale crema 26 px con bordo scuro (`ui_slider_grabber_base_icon_v01.svg`). Area di tocco alta 44 px. Canale spento (muto o 0 %): slider a α 0,4 e «Off» al posto della percentuale. Accanto, altoparlante solo icona (acceso/barrato) che fa muto.
- **X di chiusura** dei pannelli (Zaino, Crafting, Impostazioni, Costruisci, finestra di un luogo nella Mappa del mondo): una sola, variante `CloseButton` (fondo e cornice dello slot, icona `ui_close_base_icon_v01.svg` 28 px), quadrata 56 px; nei pannelli grandi in alto a destra **dentro il secondo filo bronzo** (40 px sotto il bordo alto, 4 px in più dal lato), mai sopra la cornice.
- **Minimappa** (2026-12-16, canvas «Minimappa – kit D»): tonda 156 px, fondo `#141a1e`, bordo scuro 2 px + filo bronzo 1,5 px e ombra interna leggera. Sotto, il terreno ripreso dall'alto con colori smorzati (saturazione 0,6, luminosità media 0,24 uguale in ogni terra); oltre l'uscita della mappa velo scuro `#07090b` α 0,7. **Sagome nostre** (`assets/ui/map/`, SVG bianchi col contorno scuro, tinti dal `.tres`): pino verde `#8fbf6a` 11 px, vecchio `#7fb35c` 14, secco e spezzato `#c0ae90` 12, bruciato `#a8a39c` 12, quercia arancio `#e5824a` 14, roccia grigia `#b4b0a6` 12, ferro a schegge blu acciaio `#8ea6d6` 15 (il grigio scuro vero dei grumi non si leggerebbe), rame a noduli `#d9773f` 15, cristalli di gelo `#8fe0ff` 15; **raccolti a mano** piccoli: ramo `#c9a06a` 9, sasso `#cfcabd` 9, fibre `#cdd67c` 10, bacche rosa `#e26a9a` 10 (non rosse: il rosso è dei nemici); stazioni (martello) avorio 14, orto (germoglio) `#a9d08a` 14, gente ambra `#f2b85c` 14, tutto il resto che si usa = rombo ghiaccio `#8fd6f2` 11; nemici rossi `#e0705e` 15 con la sagoma della loro gente (orso 17, corona dei re 21), alone dello stesso rosso α 0,4 attorno a chi ti ha visto, **cadavere = teschio** oro `#f0d36e` 14, già aperto = stesso teschio oro spento `#a08c56`; bauli (in futuro) = baule chiuso oro, **già aperto = baule aperto oro spento**, edificio avorio `#ece4d2` 16; il PG è una freccia bianca `#f2f2ee` 18 px (non ambra: si confonderebbe coi contenitori). Base in pianta: pavimenti `#a08d6c`, muri `#ece4d2` spessi 0,4 m con il varco della porta.
- **Titoli di sezione** dentro un pannello (variante `SectionLabel`): Barlow Condensed SemiBold 19 px, maiuscolo spaziato, bronzo `#c9ab74`.
- **Pillole delle statistiche** (variante `Pill`, `PanelContainer`): incasso tondo 6 px, fondo `#161d22` α 0,6, senza filo, margini 14×6 px; nome in grigio secondario 13 px, valore in Barlow Bold 14 px chiaro («Difesa 8», «Riduzione 15%»). Sotto il personaggio nello Zaino.
- **Scheda del crafting**: icona grande su un riquadro più scuro del pannello (variante `IconStage`) con un **alone** radiale bianco (α 0,13 → 0) dietro l'icona e un'ombra ellittica a terra; niente pergamena. Quantità che non bastano («3 / 4») in rosso `#e0705a` (variante `MissingLabel`).
- **Notifiche** (variante `Toast`, `PanelContainer`): pannello piccolo, margini 6 px (18 a destra); icona in uno slot da 44 px, scritta in grigio secondario 13 px, nome in Barlow Bold 17 px chiaro e quantità «×N» in ambra (`AccentLabel`). In alto al centro, al massimo 3 in colonna.
- **Divisori**: linea bronzo sottile, con tre losanghe al centro sotto i blocchi importanti o sfumata verso un lato accanto ai titoli.
- **Rune**: solo come segno tenue (α ~0,3) negli slot d'equipaggiamento vuoti; mai come decorazione sparsa.
- **Testo**: `#f2f2ee`, secondario `#a9b4b8` (nel tema Godot ancora `#b9bfbb`). Font **Barlow Condensed SemiBold** per i titoli, in **maiuscolo spaziato** (targa 22 px, spaziatura 2 px), **Barlow** (Regular, SemiBold, Bold) per testi e numeri; licenza OFL: file e `OFL.txt` in `assets/fonts/barlow/`.
- **Storia e rune** (2026-12-25, di Claude, da confermare): l'unico posto dove l'interfaccia è materia. Le parole nascono **brace** (`#ffb25e`) e si raffreddano in pergamena; pietra vera solo dove nel mondo c'è una pietra (quelle di Ásta, il nome, la runa da incidere), mai come cornice di un pannello. Segni degli atti e dei cartelli bianchi, dentro il doppio cerchio inciso delle porte dei tumuli, 256 px (`tools/story_signs.py`).
- **Niente**: cornici di legno, cuoio o pietra, font medievali o gotici, gradienti vistosi (ammessi solo quelli leggeri del vetro, dell'ambra e della rarità), copia di forme di altri giochi (slot a rombo, barre a freccia). Le losanghe sono solo borchie d'angolo e fermi dei divisori, non la forma di slot o pulsanti.
- **In Godot**: un solo `Theme` (`game/ui/theme/ui_theme.tres`). Le forme della cornice stanno in **un atlas 9-slice** `assets/ui/kit/ui_kit_atlas.png` (256×132 px, ~20 KB), disegnato da `tools/ui/make_ui_atlas.py` e usato dal tema con `StyleBoxTexture` + `region_rect`: per cambiare una forma si cambia lo script e si rilancia; se cambiano le celle vanno aggiornati i `region_rect`. Barre, pillole e pulsanti tondi restano `StyleBoxFlat` (gli angoli tagliati si fanno con `corner_detail = 1`). La targa è la variante `PlaqueLabel` (stile `normal` di una `Label` con `uppercase`).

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
- 2026-12-24 — **minimappa** (richieste dell'utente): si vede tutto ciò che si può toccare, con sagome diverse per albero, minerale e gente nemica; alone attorno a chi ti ha visto; il tocco apre la mappa grande. Aspetto di Claude, da confermare giocando.
- 2026-12-24 — **dungeon: forme naturali** (richiesta dell'utente: «forme molto squadrate, tutto molto artificiale»): niente che si veda sulla griglia, stanze dal contorno mosso, terra a gobbe con lastre affondate, roccia grezza fra i muri a secco, niente cubi; nessun motivo che si ripete uguale. Fatto in tutti i tumuli e le cripte, approvato dall'utente sui fogli prima/dopo → `docs/dungeon.md` → «Forme naturali».
- 2026-12-24 — **un fuoco solo per tutto il gioco** (richiesta dell'utente: fatto bene e riusato): stessa fiamma simulata dentro e fuori, componente `Fire` → `docs/world.md` → «Il fuoco». Da approvare.
- 2026-12-24 — **caricamenti ai passaggi da zona a zona**, non tutti all'avvio (scelta dell'utente); per ora la stessa schermata dell'inizio → `docs/world.md` → «Caricamenti ai passaggi».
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
