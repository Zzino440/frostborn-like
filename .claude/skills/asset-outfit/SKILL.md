---
name: asset-outfit
description: Crea il modello 3D da gioco di un capo d'abbigliamento del PG (tunica, braghe, stivali, guanti/fasce, cuffia, mantello…) dal suo concept approvato - TRELLIS.2 fa da "scultura", la mesh vera è ricavata dal corpo (pesi come la pelle, uno strato solo) e colore e pieghe le arrivano col bake, fino alla prova nel sandbox, all'approvazione e al .tres. Usala ogni volta che si parla di modellare un vestito o un pezzo di un outfit, "fai il 3D della tunica", "passiamo alle braghe", "modella gli stivali", "prossimo pezzo dell'outfit", "rifai il capo, è brutto/bucato/a chiazze", "il vestito si buca nella corsa", "nuovo outfit", anche senza nominare la skill. Per armi, attrezzi e oggetti rigidi usa asset-3d; per il concept del capo asset-concept; per l'icona asset-icon.
---

# asset-outfit

Da `art/concept/items/wear/<outfit>/wear_<capo>_<outfit>_concept_vNN.png` a
`assets/items/wear/<outfit>/wear_<capo>_<outfit>_male_model_vNN.glb`, indossato dal PG nel gioco.

## Perché questo metodo (non cambiarlo senza motivo)

TRELLIS.2 fa capi belli da vedere ma con una mesh da scultura: chiusa a **doppia parete** (sotto l'orlo e nei
polsini si vede l'interno, che in gioco esce nero), bozzi e orli frastagliati quando la si riduce a ~2000 triangoli,
e si deforma male nelle animazioni. I capi ricavati dal corpo (`tools/blender/make_wear.py`) invece si deformano come
la pelle ma sono tinta unita. Quindi (deciso con l'utente il 2026-12-11, tunica `base`):

1. la **forma** e i **pesi** vengono dal corpo (mesh pulita di `make_wear.py`);
2. la mesh pulita si **preme** sulla parete esterna di TRELLIS e ne prende la sagoma;
3. **colore e normali** di TRELLIS (versione ad alta risoluzione) si **cuociono** sulla mesh pulita.

Risultato tunica: 1730 tris, uno strato solo, nessun interno nero, pieghe dalla normal map, cintura e fibbia dal
bake, gonna che segue le gambe nella corsa.

**Stato:** provato end-to-end **solo sulla tunica**. `tools/blender/bake_wear.py` oggi costruisce solo la tunica: per
ogni capo nuovo va esteso (sezione "Capi nuovi"), e quello che si scopre va scritto qui, nella stessa chat (regola di
auto-aggiornamento di CLAUDE.md). Se un passo qui sotto non funziona per un capo, non aggirarlo in silenzio:
correggi lo script e la skill.

## 1. Cosa serve

- Concept dell'**outfit** approvato (`wear_outfit_<outfit>_concept_vNN.png`) e concept del **capo da solo**
  approvato (`wear_<capo>_<outfit>_concept_vNN.png`): si fa con `asset-concept` (`FRAMING_WEAR_PIECE`, forma e
  colori copiati dal concept dell'outfit; inbox `wear_<capo>_<outfit>`). Il capo da solo serve perché TRELLIS da
  un'immagine col PG intero non separa i pezzi.
- `data/items/wear/wear_<capo>_<outfit>.tres` (lo fa la parte dati/gioco; qui si collegano `wear_male` e `hides`).
- Blend del corpo: `art/blender/characters/char_body_base_male_v01.blend` (corpo `char_body_base_male_v04_game`,
  `Armature`, metri, braccia in T).
- ComfyUI avviato dall'utente (`server_info` di comfy-mcp prima di tutto).
- Regole dei nomi, slot e rarità: `docs/character.md` → "Outfit: capi, nomi e rarità".

Inbox di lavoro: `art/_inbox/wear_<capo>_<outfit>_3d/`. Comandi Blender:
`"Z:\Zzino\Programs\Game Dev\Blender\blender.exe"`; Godot:
`"Z:\Zzino\Programs\Game Dev\Godot_v4.7.2-stable_win64.exe\Godot_Game_Engine_4.7.2_console.exe"`. Percorsi
assoluti `Z:/...` per i file passati a Blender.

## 2. TRELLIS.2: scelta della scultura

1. `upload_file` del concept del capo (overwrite), poi per i seed 100 e 200, uno dopo l'altro:
   `python comfy/tools/prep3d.py --image <nome caricato>.png --prefix frostborn-like/wear_<capo>_<outfit>_3d_c<N> --seed <S> --tris 3000 --tex 1024`
   e subito `comfy run --workflow comfy/workflows/trellis2_i2m.json` (non blocca; prep3d riscrive lo stesso file).
   `job` action=wait (timeout 900: ComfyUI è condiviso).
2. Copia da `Z:\Comfy-Desktop\ComfyUI-Shared\output\frostborn-like\` in inbox come `raw_c<N>.glb` e fai
   l'anteprima di ognuno con `tools/blender/preview_model.py` (`--factory-startup`, percorsi assoluti).
3. Scegli il candidato con orli puliti e forma più fedele al concept (tunica: il c1 aveva l'orlo sfrangiato) e
   dillo all'utente. Questa è solo la scultura: i difetti di mesh non contano, contano sagoma, colori e pieghe.
4. **Versione alta** dello stesso seed, quella che si usa davvero:
   `prep3d.py … --prefix frostborn-like/wear_<capo>_<outfit>_3d_c<N>_hires --seed <S> --tris 60000 --tex 2048`
   → `raw_c<N>_hires.glb` (~12 MB). Pochi minuti se la forma è in cache.

## 3. Mesh pulita + bake (`tools/blender/bake_wear.py`)

```
blender.exe --background art/blender/characters/char_body_base_male_v01.blend --python tools/blender/bake_wear.py -- \
    Z:/…/art/_inbox/wear_<capo>_<outfit>_3d/raw_c<N>_hires.glb Z:/…/art/_inbox/wear_<capo>_<outfit>_3d/wear_<capo>_<outfit>_male_model_cand<N>.glb \
    --name wear_<capo>_<outfit> --lift 1.7
```

~45 s. Salva il `.glb`, il `.blend` accanto (serve al controllo) e le due texture cotte `<name>_color.png`,
`<name>_normal.png`. Cosa fa, in ordine (dettagli nel docstring dello script):

| Passo | Dove | Note |
|---|---|---|
| TRELLIS nella posa del corpo | `fit_wear.fit` | salda le cuciture UV, metallo 0, `--lift`, scala `--top`/`--hem`, profondità del petto, maniche nella direzione misurata (giù **e** avanti), pesi dal corpo in posa, "sposa" inversa fino alle braccia in T, distanza dalla pelle |
| Via la parete interna | `drop_inner_wall` | facce rivolte verso la pelle; per le maniche solo la pelle del braccio |
| Polsini e orlo | `_rim_loops` | dalle aperture rimaste di TRELLIS: polsino a metà dell'apertura obliqua, orlo dal lato più corto |
| Mesh pulita | `make_wear.build_tunic` | `--tris` (busto e maniche), `--rings` (gonna); la fascia separata della cintura si toglie |
| Pressione | `press` | ogni vertice sull'**ultimo** impatto lungo la normale entro `--reach`; spostamento levigato; distanza dalla pelle |
| Bake | `bake` | UV nuove (smart project), colore (DIFFUSE/COLOR) e normali (TANGENT) `--tex`, cage 3 cm, raggio 8 cm, rete di sicurezza 25 mm dietro |

Parametri (default = tunica `base`): `--top 1.56` colmo delle spalle, `--hem 0.72` orlo della scultura,
`--waist 1.02`, `--hips 0.5` peso del bacino all'orlo, `--clearance 0.012`, `--lift 1.0` (tunica: 1.7),
`--tris 1000`, `--rings 8`, `--reach 0.10`, `--tex 1024`.

**Leggi le righe del log** prima di guardare le immagini:
- `FIT maniche: giù ~28° avanti ~11°` → valori così sono normali; se "avanti" è 0 e dietro le maniche escono nere, la
  misura dell'asse non ha trovato gli anelli (manica corta o capo senza maniche: adatta `fit`).
- `BAKE parete interna tolta: N facce` → circa **metà** delle facce della scultura. Molto meno: il test non funziona
  per quel capo (chiazze gialle/verdi nella normal map).
- `BAKE polsini a X (apertura A-B), orlo a Z` → apertura molto larga = orlo obliquo, normale; X deve stare dentro.
- `BAKE senza TRELLIS per zona: {…}` → qualche decina di punti su collo e scollo è normale (li copre la rete). Molti
  su "manica dietro" = maniche non allineate; su "gonna" = orlo troppo basso.
- `BAKE <name>: N triangoli` → tunica 1730. Budget del PG vestito: sotto ~10k tris in tutto (testa ~2000, mani ~2000).

## 4. Controllo in Blender

```
blender.exe --background <…_cand<N>.blend> --python tools/blender/preview_wear.py -- <capo> <hides_csv> <out.png>
```
(`<hides_csv>` = le regioni del corpo che il capo nasconde, es. `torso,upperarm`.) Griglia 3×4: riposo, corsa ×2,
fermo, da davanti/lato/dietro. Controlla, in quest'ordine:
1. **Chiazze** gialle o verdi a "mimetica" → normali prese dalla parete interna (vedi log, passo 3).
2. **Fasce nere** (polsini, scollo) → buchi del bake: rete di sicurezza assente o polsino oltre l'apertura.
3. **Cintura o dettagli a chiazze** su un lato → due superfici coincidenti o rete troppo vicina (Problemi noti).
4. **Pelle che buca** e **gonna strappata** nella corsa → `--clearance`, `--hips`.
5. Sagoma e colore rispetto al concept.
Guarda anche la normal map (`<name>_normal.png`): deve essere quasi tutta lilla uniforme con pieghe; macchie gialle
e verdi = errore. Controllo rapido: blu medio > 0,9 sui pixel usati.

## 5. Peso e prova in gioco

1. `blender.exe --background --factory-startup --python tools/blender/slim_model.py -- <cand>.glb <cand>_slim.glb --tex 512`
   (JPEG 512: tunica 152 KB). Verifica che pelle e nome siano intatti: importa il `_slim.glb` e controlla che ci
   sia l'oggetto `wear_<capo>_<outfit>` con modificatore `ARMATURE` e i gruppi delle ossa.
2. Per la prova copia il `_slim.glb` **sopra** `assets/items/wear/<outfit>/wear_<capo>_<outfit>_male_model_v01.glb`
   (il segnaposto di `make_wear.py` si rigenera; tienine comunque una copia nello scratchpad). Al primo capo il
   `.import` si copia da un altro capo **senza la riga uid**. Collega `wear_male` e `hides` nel `.tres`.
3. Godot importa: `Godot…console.exe --headless --path . --import`. Godot estrae le texture del glb accanto
   (`…_model_v01_<nome>.jpg`): quelle dei candidati vecchi (`_Image_0/1/2.jpg`) vanno cancellate, quelle del modello
   finale vanno su git come per le rocce.
4. Screenshot automatico: `$env:SHOT_OUT = "<scratchpad>/shot"; Godot…console.exe --path . --script tools/godot/shot_wear.gd --resolution 2560x1440`
   → `shot_a.png` e la riga `VISIBLE [...]` (il capo deve esserci, le parti nascoste no). Ritaglia attorno al PG
   (circa x 1180-1380, y 600-830 a 2560×1440) e confronta prima/dopo affiancati.
5. Mostra all'utente griglia di Blender e ritaglio di Godot, poi chiedigli di provarlo lui: sandbox
   `playground/sandbox/sandbox.tscn` (F6, **O** veste/sveste, WASD, 1 piccone, 3 accetta, Spazio colpo, R raccolta)
   e gioco (F5, dallo zaino). Il colpo di piccone e accetta va guardato a mano: lo screenshot non lo prova.

## 6. Approvazione (solo con ok esplicito)

Usa `asset-approve` (parte "Modelli 3D") con queste differenze per i vestiti:
- file finale `assets/items/wear/<outfit>/wear_<capo>_<outfit>_male_model_vNN.glb` (il `_slim`); v01 anche se il
  segnaposto aveva lo stesso nome (non era approvato; resta nella storia di git). `.txt` accanto con: origine, seed,
  prompt_id e file grezzi (bassa e alta), comando di finitura con i parametri, risultato (tris, texture, KB, polsini,
  orlo, hides), percorsi della versione alta e della scultura.
- In `art/blender/items/wear/<outfit>/` (solo locale): `…_male_model_vNN_hires.glb` (il `cand` col bake 1024, per
  l'icona), `wear_<capo>_<outfit>_trellis_vNN.glb` (la scultura alta, per rifare il bake), il `.blend` di lavoro
  come `wear_<capo>_<outfit>_vNN.blend`.
- `art/catalog.md`, tabella dei capi: Modello `vNN` con il metodo in breve, Stato `modello ok`.
- Svuota l'inbox (`Get-ChildItem -LiteralPath … -File | Remove-Item`).
- Prossimo passo: l'icona con `asset-icon` dalla versione alta (per i vestiti ancora da provare: il glb ha lo
  scheletro e il capo è in posa a braccia in T; se l'icona non regge, va adattato `render_icon.py` e annotato qui).

## 7. Documenti (stessa chat)

- `docs/character.md`: paragrafo del capo (metodo, parametri, hides) al posto di quello del segnaposto.
- `CLAUDE.md` → "Stato del lavoro": solo il rimando.
- Questa skill: ogni problema nuovo e la sua soluzione in "Problemi noti"; per un capo nuovo, la sua riga in
  "Capi nuovi" passa da "piano" a "fatto" con i parametri veri.

## Capi nuovi: come estendere `bake_wear.py`

Oggi `bake_wear.py` chiama `make_wear.build_tunic` e ha tre parti pensate per la tunica: l'allineamento in
`fit_wear.fit` (scala tra `--top` e `--hem`, centro sul petto, maniche), polsini e orlo da `_rim_loops`, e la
rimozione della fascia della cintura. Per un capo nuovo aggiungi un'opzione `--item <capo>` che sceglie builder e
allineamento, e lascia la tunica com'è (rifalla girare per controllare di non averla rotta). Piano per i capi
dell'outfit `base` (**da verificare**: aggiorna la riga quando il capo è fatto):

| Capo | Mesh pulita (`make_wear.py`) | Allineamento della scultura | Attenzioni |
|---|---|---|---|
| tunica | `build_tunic` | `--top` spalle, `--hem` orlo, maniche misurate | **fatto** (2026-12-11), hides torso, upperarm |
| braghe | `build_trousers` (`build_surface`, taglio in vita 1,085 e alla caviglia 0,14) | vita → caviglia come `--top`/`--hem`; due gambe: separare la scultura per lato o misurare l'asse di ogni gamba come le maniche | stanno **sotto** tunica e stivali: `--clearance` più piccolo, niente pressione fuori dove li coprono; hides pelvis, thigh, shin |
| stivali | `build_boots` (suola a z ≥ 0,004) | TRELLIS dà un paio: dividere per segno di x, suola a z 0, punta in −y | la suola non deve scendere sotto il piede; distanza dalle braghe al gambale (0,022) |
| fasce/guanti | `build_gloves` (senza dita: pesi delle dita sulla mano) | paio, per lato; avambraccio orizzontale (braccia in T) | il polso si piega: niente pressione profonda vicino alla mano; hides vuoto |
| cuffia | `build_cap` (tutta su `B-head`) | rigida: basta scala e posizione sulla testa, niente "sposa" inversa | bordo arrotolato; non deve coprire gli occhi |

Per i capi non verdi `--lift` (che schiarisce solo i pixel col verde dominante) non fa niente: se TRELLIS scurisce
anche il cuoio, generalizza la scelta dei pixel (es. per tinta media del capo) e annota qui.

## Problemi noti

Tutti dalla tunica `base` (2026-12-11). Causa → soluzione, già nello script salvo dove detto.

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
- `python -c` su più righe in Git Bash fallisce: `python - <<'EOF' … EOF`.

Se qualcosa va in errore e trovi la soluzione, aggiorna questa sezione (vedi CLAUDE.md).
