# Problemi noti di asset-outfit

Quelli del metodo Meshy sono in `meshy.md` → «Problemi trovati e soluzioni». Qui: metodo TRELLIS (strato morbido),
basi, UltraTex e problemi comuni (corpo, Godot, viewer); cerca per parola chiave (TRELLIS, UltraTex, base, `.import`…).

Causa → soluzione, già nello script salvo dove detto. In ordine di scoperta: le voci su `--lift`, sul colore di
TRELLIS e sui pezzi fatti con `armor_plates.py` raccontano il metodo di prima (oggi: colore da UltraTex, pezzi rigidi
dalle basi) e restano per capire i capi approvati.

- **Piedi nudi sotto le suole, pelle che esce da braghe e tunica, corpo «vecchio» sotto i capi** (2026-12-11): non è
  la mesh. L'editor Godot, aperto mentre i `.tres` venivano scritti da fuori, li ha risalvati con la sua copia in
  memoria: spariti `hides` dai capi, profilo del corpo tornato al v04, misure dei colpi vecchie. Controlla
  `git diff` di `data/items/wear/` e di `char_body_base_male_profile.tres`; ripristina e fai ricaricare il progetto
  (regola in `CLAUDE.md` → "Editor Godot aperto").
- **Al centro delle braghe un pezzo «non si muove col resto», schegge al cavallo e sul sedere** (2026-12-11): la
  stoffa gonfiata di una gamba sconfina nell'altra (braghe `base`: 201 vertici, fino a 10,5 cm) e il solco dei glutei
  resta nel capo. Ora lo fa da solo `bake_wear.py --item trousers` dopo il bake (`separate_legs.py`: comprime
  l'interno gamba dalla sua parte tenendo la curva, perché schiacciarlo su un piano dava gambe «segate», e leviga
  cavallo, sedere e patta; il bake si ferma se restano vertici oltre la mezzeria). `refit_wear.py` misura e avvisa
  (`REFIT … gambe incrociate`): in quel caso, o su un glb già fatto, lancia
  `blender.exe --background --factory-startup --python tools/_archivio/blender/separate_legs.py -- <capo.glb>` (`--check` solo
  per misurare: deve dare `0 vertici oltre la mezzeria`). Un capo nuovo con le gambe (calze, gambali) va aggiunto alla
  riga `if a.item == "trousers"` di `bake_wear.main`. Controlla sempre a corpo nascosto (`--body=hidden`) in corsa e
  nel colpo di piccone, fronte e retro.
- **Il corpo si vede sotto i capi** (2026-12-11, corpo v08): le mesh devono chiamarsi `body_<regione>` esatte; se nel
  `.blend` restano le parti di un export precedente, le nuove uscivano `body_feet.001` e `CharacterModel.set_wear` non
  le trovava. `split_body.split` ora toglie le vecchie prima di dividere. L'altra causa è `hides` vuoto nel `.tres`
  del capo. Tutte e due le prende `tools/godot/check_character.gd` (deve dare `CHECK ok`): lancialo a fine capo e a
  fine corpo. Parti obbligatorie per slot: `MUST_HIDE` in `tools/godot/check_character.gd` (testa `hair`; torso
  `torso`; mani `sleeve_end`; gambe `pelvis`, `thigh`, `shin`; piedi `feet`, `leg_end`).
- **Il corpo cambia forma o proporzioni** (stessa mesh MPFB, es. v04 → v07): non rifare i capi da TRELLIS. Si portano
  sul corpo nuovo con `tools/_archivio/blender/refit_wear.py` (Surface Deform dal corpo vecchio al nuovo, stesso scheletro del
  file aperto; UV, texture, ORM e pesi restano), sia i `.glb` di `assets/` sia le `_hires.glb` (con `--png`). Poi
  import di Godot e controllo nel viewer (fermo, corsa, colpi). Fatto il 2026-12-11 per i 5 capi `base` (v04 → v07).
  Verifica: rifatti da TRELLIS sul v07 con gli stessi comandi, scarto mediano dai trasferiti 1-5 mm. Il primo
  trasferimento portava la suola degli stivali fino a 5 cm sotto terra (piede v07 più basso): ora `refit_wear` riporta a
  4 mm da terra tutto ciò che sta sotto, come `bake_wear`.

- **TRELLIS usato direttamente come mesh**: interno nero sotto l'orlo, chiazze scure a scalini (ombra su sé stesso e
  faccette dei bozzi), orli a denti a 2000 tris → per questo il metodo mesh pulita + bake. Non tornare indietro.
- **Crepe chiare su tutto il capo** dopo l'adattamento: TRELLIS divide i vertici lungo le cuciture UV e spingendoli
  si staccano → saldatura (`remove_doubles`) in `fit`.
- **Capo scuro e lucido**: TRELLIS stima il metallo dalla texture → metallo 0 in `fit`.
- **Verde quasi nero in gioco**: TRELLIS scurisce i colori del concept → `--lift 1.7` (solo stoffa verde).
- **Maniche al contrario** (braccia ruotate verso l'alto): segno della rotazione. Ora la rotazione è
  `rotation_difference` tra direzione dell'osso e asse misurato della manica: niente segni a mano.
- **Retro delle maniche scoperto** (fasce nere dietro ai polsini): TRELLIS fa le maniche giù ~28° **e avanti**
  ~11°; correggendo solo il "giù" la scultura restava davanti al braccio → direzione piena.
- **Manichino di TRELLIS più piatto del PG**: profondità del petto scalata (`FIT profondità ×1.2`).
- **Orli frastagliati spingendo fuori dalla pelle**: spinta levigata sulla mesh, poi quella netta.
- **Normal map a chiazze gialle/verdi** ("mimetica"): il bake prendeva la parete interna → `drop_inner_wall`. Il test
  "lungo la normale incontro ancora il capo" è **sbagliato** (dalla parete interna si vede l'altro lato della cavità):
  usare "rivolta verso la pelle", con la sola pelle del braccio per le maniche.
- **Fasce nere ai polsini**: l'apertura della manica di TRELLIS è obliqua (tunica: da 0,39 a 0,57 m); tagliando al
  5° percentile la manica diventava cortissima → polsino a metà apertura + **rete di sicurezza** (copia della mesh
  pulita col colore medio e normali piatte) dove TRELLIS manca.
- **Cintura a chiazze dietro, due volte, per due cause diverse:**
  1. la fascia separata della cintura e la tunica sotto erano premute sulla stessa superficie (coincidenti); alzare
     la fascia di 4 mm la faceva galleggiare verde → **niente fascia separata**, colore e rilievo dal bake;
  2. con la rete a 5 mm: Blender in "selected to active" prende l'impatto **più vicino alla superficie**, non il
     primo, e la rete batteva la cintura → **rete a 25 mm**.
  Per capire quale delle due: rifai il bake senza la rete (se la cintura torna intera è la rete).
- **Gonna strappata davanti nella corsa**: il peso saltava da una coscia all'altra → quota del bacino (`--hips`)
  e pesi levigati lungo la mesh sotto la vita.
- **Nome `wear_<…>.001`** nel glb: la scultura nella scena aveva lo stesso nome → rinomina dopo averla tolta.
- **Texture estratte da Godot dei candidati vecchi** accanto al glb (`_Image_0/1/2.jpg`): cancellarle.
- **Prove automatiche nel sandbox**: in headless `Input.action_press` non muove il PG (resta a ~0,6 m): per provare
  una funzione chiamala direttamente (es. `_surface_at`); il movimento lo prova l'utente.
- **Zone in ombra quasi nere in gioco** anche col capo giusto: luce ambiente bassa della scena, non è un problema
  del capo (da guardare a parte).
- **Braghe enormi e a faccette** (sbuffo a 11 cm dalla pelle): la scultura di TRELLIS era larga 1,5× i nostri
  fianchi e `fit` allargava soltanto → per le braghe si stringe anche (`FIT larghezza`).
- **Fascia rossastra sotto il polsino delle braghe**: TRELLIS fa i piedi nudi e il bake ne prendeva la pelle →
  `--cut-below 0.30`; lì il colore viene dalla rete (colore medio della stoffa).
- **Telo tra le gambe fino al polpaccio**: l'interno coscia guardava l'altra gamba e la pressione prendeva la sua
  stoffa → sotto 0,85 m niente impatti dall'altra parte (`press(..., legs_below)`). Da dietro lo sbuffo sopra il
  ginocchio si tocca ancora tra le gambe: è normale per braghe larghe, approvato.
- **Capi uno sopra l'altro**: braghe sotto la gonna della tunica e dentro gli stivali le bucavano → `caps` (distanza
  massima dalla pelle dove un altro capo copre). Il lavoro "vero" dello sbuffo sta solo nella fascia che si vede.
- **Per misurare dove il capo si allontana dalla pelle**: distanza dalla pelle per fasce di 10 cm sui vertici del
  capo (find_nearest sul BVH delle regioni coperte); è il modo più rapido per capire se un difetto è forma o bake.
- **Cuoio degli stivali quasi nero** (tinta media 0,19 contro 0,42 del concept): TRELLIS scurisce anche il cuoio →
  `--lift 2.0` sui capi non verdi (vedi «Capi nuovi» in `strato-morbido.md`).
- **Seconda TRELLIS fallita per memoria GPU** (`torch.OutOfMemoryError` in `VaeDecodeTextureTrellis`, mesh da 45M
  facce) con altre sessioni sulla GPU: se il primo candidato è già fedele al concept chiedi all'utente se basta quello
  (stivali: sì) invece di rifarla.
- **Pelliccia: TRELLIS non ce la fa** (collo di pelliccia `base`, 2026-12-11): il concept a ciuffi sfrangiati fa
  `torch.OutOfMemoryError` in `VaeDecodeShapeTrellis` (14 GB allocati su 12) e con l'upsample a 1024 invece di 1536
  dopo 7 minuti non aveva ancora finito. Ogni ciuffo diventa geometria. Per i capi di pelliccia niente TRELLIS: vedi
  «Pelliccia: guscio + carte di ciuffi» in `strato-morbido.md`.
- **Pelo in una texture tileabile (AI) sul guscio**: scartato dall'utente, «per niente naturale». Il pelo va fatto con le
  carte di ciuffi resi da peli veri (`make_fur_tufts.py`).
- **Ciuffi scuri sulle punte + guscio scuro** → in Godot il collo sembrava fatto di scaglie, con buchi neri tra i ciuffi
  (in Blender non si vedeva). Punte poco più scure del corpo, guscio del tono medio del pelo, carte strette e ruotate a
  caso (±18°): giudica sempre negli screenshot del viewer, non nell'anteprima di Blender.
- **`.import` copiato senza `path`/`dest_files`** → «Failed loading resource» sul `.glb` anche dopo l'import. Cancella
  il `.import` e i file in `.godot/imported/`, fai generare il `.import` a Godot con `--import`, poi aggiungi il
  `_subresources` col `bone_map` (come negli altri capi) e reimporta.
- **«material is null» (4 righe) nel viewer** quando si cambia un capo già indossato nello stesso slot (anche coi capi
  approvati): difetto del cambio capo, non del modello. Per giudicare un capo nuovo, indossalo direttamente.
- **Job TRELLIS "cancelled" senza errore** e nessun file in output: ComfyUI è stato fermato o riavviato (dopo,
  `comfy run` dà `server_not_running`). Chiedi all'utente di riavviarlo da Comfy Desktop; appena acceso la porta 8188
  può non rispondere ancora per qualche secondo (`Get-NetTCPConnection -State Listen` per vederla), poi rimetti in coda.
- **Screenshot di `shot_wear.gd`**: `SHOT_OUT=<dir>/shot` scrive `<dir>/shot_a.png` (è un prefisso, non una cartella).
- **Fascia dei guanti a tinta unita** (bake senza scultura, 155 vertici su 493): TRELLIS fa il polso piegato e la fascia, piazzata
  scalando sul palmo, restava 4 cm sotto l'avambraccio. Stringerla soltanto non basta: va **centrata** sulla pelle sezione per
  sezione (`_place_gloves`), poi i vertici senza scultura scendono a ~50, solo ai bordi delle nocche.
- **Fascia del guanto e manica della tunica che si incrociano**: la fascia partiva a 0,50, dentro la manica (orlo 0,535) →
  parte a 0,53. Misura la distanza dalla pelle dei due capi per fasce di x (`find_nearest`) prima di guardare le immagini.
- **"Buchi" nelle viste ravvicinate in Blender**: nel blend del corpo ci sono altri corpi nascosti (v02, v03, `HumanM_BodyMesh`…)
  che il render mostra lo stesso → nelle viste di controllo tieni visibili solo `char_body_base_male_v07_game` e `wear_*`.
- Il log `BAKE senza TRELLIS per zona` usa nomi di zona della tunica: per gli altri capi conta solo il totale.
- **Cuffia: punte sotto l'orlo alle tempie** (la pressione prendeva un impatto lontano lungo la normale obliqua
  dell'orlo) → per `--item cap` `caps` = max 3 cm dalla pelle ovunque e i vertici sotto la linea dell'orlo inclinato
  (`--hem`, `--tilt`) tornano sull'orlo (`BAKE cuffia: N vertici riportati sull'orlo`).
- **Cuffia a 272 tris anche con `--tris` alto**: la mesh pulita non può avere più facce della testa del corpo da gioco
  sopra l'orlo; il dettaglio arriva dalla normal map.
- `python -c` su più righe in Git Bash fallisce: `python - <<'EOF' … EOF`.
- **Texture cambiata in Blender ma glb esportato con quella vecchia** (ORM v03, 2026-12-11): un'immagine importata da
  un glb è impacchettata e l'export riusa quei byte anche dopo `pixels[:] = …` e `save()` → salva il PNG, ricaricalo con
  `bpy.data.images.load`, `pack()` e `user_remap` sulla vecchia (`shade_outfit.rough_only`). Controllo: leggi il canale
  dalla texture estratta da Godot (`…_orm.jpg`), non dal PNG salvato.
- **Passata finale (`shade_outfit.py`), braghe da sole scure sopra e sotto**: l'AO con tutti i capi metteva l'ombra
  della tunica e degli stivali anche quando non ci sono → AO divisa (capo su sé stesso forte, dagli altri capi leggera).
  Il davanti scuro negli scatti del viewer è il lato in ombra rispetto al sole, non l'AO: confronta col retro.
- **Texture estratta da Godot col nome sbagliato** (`…_cap_color.jpg` invece di `…_wear_cap_base_color.jpg`): l'export
  glTF prende il nome dell'immagine dal file, non da `image.name` → il PNG si chiama `wear_<capo>_<outfit>_color.png`.
- **`STATS` di `slim_model.py` con 80 triangoli in più** rispetto al log del bake: è la forma d'osso (Icosphere) che
  Blender importa; il glb ha la stessa mesh.
- **UltraTex: 5 viste su 6 vuote** (tunica, 2026-12-12): la mesh era uscita in **centimetri** (scheletro con scala
  0,01; togliendo il genitore senza applicarla) e la camera, in metri, mirava nel vuoto. `ultratex_prep_mesh.py`
  applica la scala ai vertici; il log `SIZE` deve dare misure in metri (tunica 1,16 × 0,37 × 0,83).
- **UltraTex: senza camera nessuna vista**: da riga di comando il `viewport_state` di Load 3D (Advanced) è vuoto e
  `Create Camera Orbit` non ha la prima camera. Lo script la scrive nel `viewport_state` (`camera_info`).
- **UltraTex: stesso risultato di prima** dopo aver cambiato la mesh: ComfyUI tiene in cache per nome di file. Ogni
  prova con un nome nuovo in `input/3d/`.
- **UltraTex: job «completed» senza file in `output/ultratex/`** (2026-12-12, braghe huscarl): a
  `ultratex_prep_mesh.py` era stato passato il percorso completo del concept; ComfyUI scarta tutte le uscite
  (`Invalid image file` in `get_logs`) e il job finisce lo stesso in un secondo. L'ultimo argomento è il **nome** del file
  caricato con `upload_file` (es. `wear_trousers_huscarl_concept_v01.png`).
- **UltraTex: licenza** di FLUX.2 Klein 9B non commerciale: prima di un rilascio a pagamento va verificato l'uso delle
  immagini generate (Klein 4B dei concept non ha il vincolo).

- **Cotta di maglia: `IndexError` in `tunic` su `cuffs`** (2026-12-12, torso huscarl): TRELLIS fa maniche e gonna di
  maglia piene di buchi, le aperture non si trovano (le maniche diventano un unico bordo lungo 20 m). Si passano a mano:
  `--cuff` (polsini al polso, quota sul v04; usato `0.655`, vedi la voce sotto) e `--hem-at 0.74` (orlo a metà coscia). Il bake sulle maniche viene
  grigio piatto: il colore della maglia lo mette UltraTex.
- **Buco al polso con le maniche lunghe** (2026-12-12, torso huscarl): se il capo nasconde `forearm`, la manica deve
  arrivare fin dove finisce l'avambraccio del corpo (v08 in T: avambraccio fino a x 0,722, mano da 0,683). Con
  `--cuff 0.60` finiva a 0,664 e tra manica e mano si vedeva attraverso; con `--cuff 0.655` arriva a 0,722.
- **Orlo schiarito da UltraTex** (torso huscarl: frangia biancastra in fondo alla gonna): sull'albedo 4K, prima di
  ridurla, `tools/_archivio/blender/hem_tone.py -- <capo.glb> <oggetto> <albedo.png> <out.png> [--band 0.04]` porta la fascia
  dell'orlo a media e contrasto della fascia sopra.
- **Capi di metallo opachi**: `ultratex_apply_color.py … --orm <roughness.png> <metallic.png> --metal-gain <g>
  --rough-floor 0.35` (mappe UltraTex 4K) aggiunge l'ORM. Il valore dipende dal capo e si regola sul metallo medio che
  stampa `WEAR` (tetto `METAL_MAX`): cotta `huscarl` 1.2, bracciali `huscarl` 0.6; con 2 e senza `--rough-floor` il
  metallo sembrava bagnato, col metallo medio a 1,0 (bracciali v01) il capo usciva slavato.
- **Armature: piastre piatte e dettagli impastati** (2026-12-12, torso huscarl; da qui la regola dei pezzi in rilievo,
  passo 1b). Il guscio nasce dalla pelle e non ha piastre che sporgono; a 512 con le UV di smart_project (36% della texture) restavano ~2,5 px/cm. Ora `bake_wear`
  reimpacchetta le UV (`pack_islands` CONCAVE, 63%) e per i capi rari si fa lo slim a `--tex 1024` (~6 px/cm).
  `--pauldrons` (metodo di prima, oggi solo per rigenerare quel capo) aggiungeva spallacci rigidi a due lame (`tools/blender/armor_plates.py`: griglie proiettate dall'asse del
  braccio sul guscio, bordo di spessore, pesi livellati) dopo `press` e prima di UV e bake: UltraTex li dipinge col
  resto. Griglia 4×6: +248 triangoli (5×8 ne faceva 400); con `--tris 850` il torso huscarl sta a 1769 come la
  tunica base. L'ORM di `--orm` si salva in JPEG (impacchettata finiva PNG nel .glb: 1,2 MB su 1,74).
- **Guanti dalla scultura di TRELLIS usata direttamente** (2026-12-12, bracciali `huscarl`): la versione alta ridotta si rompe in schegge, quella bassa si accartoccia stretta sul braccio, senza stringerla non sta allineata. Le dita coperte si fanno dal corpo, con le piastre come pezzi rigidi: oggi con la base delle mani (`pezzi-rigidi.md`); `--fingers` era la v01.
- **Guanti che partono 1 mm oltre il taglio della manica** (`LENGTHS … parte a 0.566`): la mesh dei guanti si taglia a `X(0.53)` del v04, che sul v07 cade al limite della finestra 0,545–0,565. Bracciali v01: primo anello spostato di 1,2 cm verso il gomito sul glb finito (sfumato su 2,5 cm, UV invariate). Per il prossimo guanto morbido conviene tagliare a `X(0.52)` in `build_gloves` (non ancora fatto: è una modifica allo script).
- **`comfy run` va sul cloud** (2026-12-12): dopo un `auth_login` a Comfy Cloud il `comfy run` da terminale manda il
  workflow al cloud (`"where": "cloud"`, lì i modelli TRELLIS non ci sono e fallisce in validazione; potrebbe anche
  spendere crediti). Si lancia sempre con `run_workflow` di comfy-mcp, che punta a `127.0.0.1:8188`.

- **Un capo esce da quello sopra (manica dal guanto, braghe dallo stivale)** (2026-12-12): non si stringe il capo
  sotto per farlo stare dentro (la cotta `huscarl` stretta a 6 mm sotto i guanti `base` a mani nude sembrava «a
  calza»). La parte coperta si mette in `wear_part_<zona>` con `split_wear.py` e il capo sopra la spegne (`hides`);
  basta che rispetti le lunghezze delle «Regole dei capi».

- **Pelle che esce dall'orlo di un polsino rigido** (2026-12-13, guanto d'arme sulla base): non erano i pesi (pelle e
  polsino tutti su `B-forearm`) ma la forma. Il polsino era un'ellisse grande quanto il riquadro della sezione del
  braccio: l'ellisse sta dentro il riquadro, la pelle no, e sulle diagonali usciva. Ora ogni vertice dell'anello sta
  ad almeno `ARMOR_CLEAR` (1 cm, `wear_rules.py`) dalla pelle nella sua direzione. Controllo numerico: raggio dall'asse dell'avambraccio
  per ogni vertice della pelle sotto il polsino contro la parete (0 vertici fuori).
- **Polsino a zig-zag** (stesso capo): profilo preso stazione per stazione dalla sezione del corpo, che è rumorosa
  (polso, pollice). Centro e raggi si levigano con una retta sulle stazioni; la parete interna va fatta anello per
  anello (dritta tra il primo e l'ultimo sbucava dove il polsino si stringe).

- **Macchie chiare sotto i pezzi sovrapposti** (2026-12-13, bracciali `huscarl` v03 con la tunica): UltraTex dipinge
  solo ciò che vede dalle sue 6 viste; sotto lame, alette e fasce lascia strisce chiare a caso, che si intravedono
  dove il pezzo sopra si stacca (sotto l'aletta, al bordo delle lame). `ultratex_apply_color.py --fill-hidden`: le
  facce che lungo la normale incontrano un altro pezzo entro 3 cm prendono la tinta scura delle parti viste (come in
  ombra). Controllo: facce col colore molto più chiaro della media (v03: da 31 a 8).
- **Capo più chiaro degli altri dello stesso outfit (in gioco azzurrino, icona argento)** (elmo `huscarl` v01,
  2026-12-14): UltraTex aveva dipinto l'albedo a luminanza doppia del concept. Correzione in HSV sull'albedo 4K:
  `colore-ultratex.md` → «Luminanza».
- **Viewer: `Parameter "material" is null` cambiando copricapo** (cuffia ↔ elmo, 2026-12-14): errore del
  RenderingServer allo scambio di due capi della testa, non dipende dal modello (esce in tutti e due i sensi). Da
  capire in `CharacterModel.set_wear`; per ora innocuo.
- **`.tres` nuovo senza `wear_male`: il capo non si vede** (braghe `seidr`, 2026-12-14): `finish_wear.py` sostituisce
  solo un `wear_male` che c'è già; il `.tres` scritto da zero non lo aveva e lo script stampava comunque «ora …».
  Il `.tres` si copia da un capo dello stesso slot **tenendo** riga `ext_resource` e `wear_male` (passo 2); ora lo
  script, se manca, lo dice senza la riga «ora».

Se qualcosa va in errore e trovi la soluzione, aggiungila qui (regola di auto-aggiornamento di `CLAUDE.md`).
