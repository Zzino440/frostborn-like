# Strada principale: una base e i suoi outfit da 3D Builds, passo per passo

Scelta dell'utente del 2026-12-23, dopo base e outfit di pelle del cacciatore («il miglior tentativo che abbiamo fatto»):
la forma la scrive uno script nell'artefatto «3D Builds» di Claude, il resto (riduzione, texture, pesi, prove) è in locale.
Niente crediti, e i pezzi fatti passano da un outfit all'altro. Qui flusso, scelte e pezzi; comandi, file e tempi in
`tools/wear_3dbuilds/README.md`; storia in `docs/character.md` → «Outfit cacciatore: base da 3D Builds».

**Fin dove è provata** (2026-12-23): base `hunter` fino al viewer, forma e colore approvati; outfit di pelle sopra la base fino
al viewer, forma, colore e movimento approvati. Nel gioco come `studded`
«del battitore». Un pezzo riusato in un altro outfit non l'ha ancora fatto nessuno: il primo che ci passa corregge questa pagina.

## 0. C'è già una base adatta?

Le basi stanno in `art/wear_bases/<base>/`, col loro README. Una base dà le **sezioni**: quanto è larga la stoffa e dove passa a
ogni altezza, già provate addosso al corpo e nei gesti. Taglio, strati e pezzi li cambia l'outfit.

| Base | Corpo | Taglio | Sculture e generatore | Capi pronti |
|---|---|---|---|---|
| `hunter` | v10 | casacca a metà coscia, maniche, braghe, stivali alti col risvolto, guanti lunghi | `sculpt/`, `gen_hunter.py` | 4 `.glb` colorati |
| `warden` | v09 | giaco trapuntato lungo, guanti a polsino lungo, braghe aderenti, stivali alti | nessuno (viene da Tripo) | 4 `.glb` senza colore |

- Outfit aderente o di volume simile (cuoio, maglia, imbottito): si parte da `hunter`, passo 2.
- Stesso taglio di `hunter`, altri colori: niente forma nuova, basta una copia di `paint_hunter.py` con altre tinte.
- Stesso taglio di `warden`: è della strada con crediti, si ricolora con Tripo (README di `warden`).
- Base nuova, passo 1: solo se cambia il corpo o il volume è un altro (veste lunga, gonna larga).

## 1. Base nuova

Solo capi lisci e continui (torso, maniche, gambe, stivali, guanti): cinture, borse e strati sono dell'outfit.

1. Misure del corpo: per il v10 ci sono già; per un altro corpo README, «Forma».
2. `gen_<base>.py`, copia di `gen_hunter.py`: in testa le sezioni di ogni capo (corpo più il margine), sotto pieghe, bordi e tagli.
3. `build.sh` finché è tutto a 0: errori, punti del corpo scoperti, bordi aperti. Dove esce la pelle si allarga il capo, non si
   tappa il buco.
4. Prima di mostrarla guarda da vicino ascelle, fine del busto, attacco della manica, base delle dita, punta dei piedi: sulla
   prima base i difetti li ha trovati l'utente, e proprio lì.
5. **Ok dell'utente sulla forma**, nell'artefatto.
6. STL, `body.stl` e `body.json` in `art/wear_bases/<base>/sculpt/`, README della base, riga nella tabella qui sopra.

Ridurla, pesarla e colorarla (`run.sh`) serve solo se la base si indossa anche da sola: all'outfit bastano sezioni e corpo.

## 2. Riferimento e differenze dalla base

Da chiedere all'utente prima di disegnare, tutto insieme:
- il riferimento (sue immagini, un concept approvato, idee da cercare) e che cosa prenderne: taglio, materiali, umore;
- capi, nome e rarità (più è raro, più pezzi e metallo: `docs/character.md` → «Rarità che si vede»);
- capo per capo, che cosa lo fa sembrare un altro outfit;
- quali pezzi riusare (tabella in fondo).

Regole dell'utente:
- **Deve sembrare un altro outfit**, non la base con più roba sopra: si ridisegnano davanti, spalle, orli e materiali di tutti i
  capi, stivali e guanti compresi.
- **Braccia sempre coperte.**
- Dal riferimento si prende l'idea, il taglio è nostro.
- In forma quello che fa ombra o si vede da lontano (strati, falde, orli, pieghe, fibbie, scaglie); cuciture, grana, trama e
  graffi in texture: i dettagli persi riducendo i triangoli tornano da lì.

Sui capi niente armi, foderi con dentro l'arma, frecce o faretre, nemmeno finti: in 3D Builds Claude non li fa, e nel gioco le
armi sono oggetti a parte.

## 3. Forma dell'outfit

1. `gen_<outfit>.py`, copia di `gen_hunter_leather.py`. Prende da solo sezioni e capi della base e i pezzi di `pieces.py`; poi ha un
   blocco `# ---- NOME` per capo: si tengono quelli che servono, si riscrivono gli altri. Tolto un blocco, si tolgono anche i
   suoi nomi da `P` e le sue linee dall'ultima riga; i blocchi dopo possono usare le sue misure (`VEST`, `WAIST`, `RING`).
2. Un pezzo sopra un altro si disegna un po' dentro e gli si toglie quello che ha sotto: `cut(vest(), blend: 0)`. Le superfici
   da togliere sono già pronte: `SHIRT` (maglia), `TORSO` e `VEST` (corpetto liscio o coi rilievi), `twin(…)` (braccio, gamba, stivale).
3. Pezzi piccoli e ripetuti (scaglie, cinghie, lacci, fibbie, borse): ognuno lascia una voce in `LOW`, da cui il capo da gioco li
   rifà puliti; ridotti dalla scultura si impastano. `plates`, `lowring`, `frame` e `small` la scrivono da soli; per borse,
   lacci, tracolla e mezze maniche si copia dal blocco. Le voci vanno prima del `part(…)` del loro pezzo, che dà loro il nome.
4. Bordi, falde e toppe che il colore dovrà seguire si aggiungono a `lines.json` (ultima riga).
5. `build.sh <cartella di lavoro> gen_<outfit>.py` finché è tutto a 0, poi i file di `project/` nell'artefatto.
6. **Ok dell'utente sulla forma**, nell'artefatto, anche accanto alla base.
7. STL, `low.json` e `lines.json` in `art/wear_bases/<base>/<outfit>/sculpt/` (il cacciatore di pelle: `hunter/leather/sculpt/`).

## 4. Capi da gioco

`outfit_<outfit>.py`, copia di `outfit_hunter_leather.py` (capi, pezzi, triangoli, chi sta sopra a chi), poi `outfit.sh <outfit>`.

| Passo | Cosa fa | Cosa controllare | Outfit di pelle |
|---|---|---|---|
| `low` | tiene la superficie che si vede e la riduce; rifà i pezzi piccoli da `low.json` | righe `ITEM` sulla guida; `>2 facce 0`; nessun `RAGGIO A VUOTO` | 15.431 triangoli, torso 6.368 |
| `uv` | una texture per capo, aperta dove passerebbero le cuciture | `uv.png`; riempita oltre il 40%; sovrapposte solo destra/sinistra e scaglie uguali | 43–69%, 0,5–1,5 mm per pixel a 1024 |
| `weights` | pesi dalla pelle; i pezzi sopra da quello che hanno sotto, i piccoli tutti d'un pezzo | ossa sensate nelle righe `WEIGHTS` | 28 pezzi |
| `test` | 10 gesti, momento peggiore di ognuno | `prova.png` **appena esce**, prima del colore: buchi sotto le ascelle, all'inguine, dietro la gonna; i numeri servono a confrontare due giri | cosce fuori dalla gonna fino a 53 mm (schivata) |
| `bake` | rilievo, ombre e spigoli dalla scultura | `senza scultura` solo su cinghie e alamari | luce 0,74–0,91 |
| `paint` | colore, ORM e normal | le immagini in `tex/`, in piano (passo 5) | 1024, circa 7 MB in tutto |
| `export` | `.glb`, taglio alle giunture, `WEAR` sul v10, candidati nel viewer | `WEAR ok` su ogni capo; avvisi `!` col numero | `WEAR ok` su 5, torso 6.572 dopo il taglio (+31%) |

- **Rifatto da zero il 2026-12-23**: 6 min 40 s, capi uguali agli approvati (4 su 5 identici anche nelle texture). I pezzi grandi sono
  tutti morbidi: spigoli vivi solo sui piccoli (`outfit_low.py`), sennò corpetto e stivali cambiano aspetto.
- I triangoli oltre la guida si dicono all'utente col numero: la scelta è sua. Per scendere: `tris` del pezzo, o meno scaglie.
- La prova dei gesti resta leggera (richiesta dell'utente): si guarda la tavola, non si inseguono i millimetri.
- Cambiato qualcosa si riparte dal suo passo, non dall'inizio. I passi lunghi in background, e cose indipendenti insieme (il colore di
  un capo mentre se ne controlla un altro).

## 5. Colore e movimento

1. `paint_<outfit>.py`, copia di `paint_hunter_leather.py`: tinte in `TINT` e una funzione per capo; cuoio, lana, ferro, scaglie,
   cinghie, borse, borchie e cuciture ci sono già.
2. Tinte dal riferimento, un po' diverse tra pezzo e pezzo (orli più scuri, spalle e toppe di un altro cuoio). Nella luce del
   gioco una tinta neutra in ombra vira al celeste: si dipinge più calda di come la si vuole vedere.
3. Per provare le tinte `--bozza` (README): un quarto dei pixel, circa un minuto. Colore e rilievo si guardano prima in piano, poi
   addosso: dentini, chiazze e gradini si vedono subito lì.
4. Viewer, outfit `<ID>` (comando in `SKILL.md`, passo 7): davanti, tre quarti, dietro, vista di gioco, corsa e un gesto; accanto
   la base (`hunterbase`), per vedere se sembra un altro outfit.
5. **Ok dell'utente su colore e movimento.** Poi i `.glb` interi (`glb/`, non `glb/cut/`) vanno in `art/wear_bases/<base>/<outfit>/`,
   e i pezzi nuovi nella tabella qui sotto.

## 6. Nel gioco

Da qui vale `SKILL.md`: `.tres`, «Finitura», passi 7 e 8. In più:
- a `finish_wear.py` si dà il `.glb` intero di `glb/` (torso e braghe li taglia lui); `hides` nel `.tres` come in `ITEMS`;
- `finish_wear.py` controlla sul corpo v10 come `outfit.sh`; `CHECK` vuole il `.tres` vero;
- non c'è una versione alta colorata: l'icona si fa dal `.glb` intero (`--wear --no-rim`; torso anche `--arms-down 50`, bracciali `--pair`);
- si parte da una copia del `.glb` nello scratchpad: `finish_wear.py` scrive il capo tagliato accanto all'originale.

## Pezzi riutilizzabili

Dell'outfit di pelle (`art/wear_bases/hunter/leather/sculpt/`, corpo v10). Blocco = `# ---- …` in `gen_hunter_leather.py`; voci =
in `low.json`; ricetta = in `PIECES` di `outfit_hunter_leather.py`; colore = in `paint_hunter_leather.py`.

| Pezzo | Blocco | STL (voci) | Ricetta | Colore |
|---|---|---|---|---|
| cinturone con treccia e capo a punta | CINTURONE | `belt` (band) | `belt` | `coat()`: `strap("belt"…)`, treccia, `panel` |
| tracolla | TRACOLLA | `strap` (band) | `strap` | `coat()`: `strap("strap"…)` |
| scarsella, taschina, sacca, coi loro alamari | BORSE, `pouch` | `bags` (pouch, cord) | `bags`, `toggles` | `coat()`: `bags(…)`, `toggles` |
| fibbie grandi e fibbiette | METALLO, `frame`, `small` | `buckles` (frame) | `buckles_coat`, `_legs`, `_boots` (divise per altezza) | `buckles(…)` in ogni capo |
| scaglie su collo e fianchi, mezze maniche | MAGLIA, `plates`, `scale` | `scales`, `scale_sleeves` (plate) | uguale | `coat()`: `scales(…)` |
| corpetto incrociato, falde, maglia | CORPETTO, MAGLIA | `vest`, `tails`, `shirt` | uguale | `coat()`: `panel` su `PLATE`, `WRAP`, `UP`, `LO`, `F1`–`B2` |
| maniche imbottite, gomitiera con cinghie | MANICHE | `sleeves`, `elbows` (band) | `sleeves`, `elbows`, `elbow_straps` | `coat()`: `panel` su `EL`, `EC` |
| ginocchiera a due strati | BRAGHE DI CUOIO | `knees` | `knees` | `trousers()`: `panel` su `KNEE`, `CUP` |
| cinghie di coscia e ginocchio | BRAGHE DI CUOIO, `lowring` | `thigh_straps` (band) | `thigh_straps` | `trousers()`: `strap(…)` |
| stivale con risvolto doppio e lingua | STIVALI | `boots` | `boots` | `boots()`: `panel` su `TON`, `CUT_CU` |
| puntale di ferro, scaglie dello stivale | STIVALI, `plates` | `boot_iron` (plate) | `toes`, `boot_scales` | `boots()`: `iron` su `TOE`, `scales(…)` |
| cinturini dello stivale | STIVALI, `lowring` | `boot_straps` (band) | `boot_straps` | `boots()`: `strap(…)` |
| guanto con placca sul dorso | GUANTI E BRACCIALI | `gloves` | `gloves` | `bracers()`: `panel` su `HP` |
| bracciale a tre strati | GUANTI E BRACCIALI | `bracers` | `bracers` | `bracers()`: `panel` su `LA`, `LB`, `LC` |
| cappuccio con mantellina, lacci | CAPPUCCIO | `hood`, `laces` (cord) | uguale (`fix`: segue la testa) | `helmet()` |
| placchette e fermaglio del cappuccio | CAPPUCCIO, METALLO | `hood_iron` (plate), `brooch` (cord) | uguale | `helmet()`: `iron` |

Dalla base: casacca, maniche, braghe con toppe, stivali e guanti sono in `art/wear_bases/hunter/sculpt/`, colore in
`paint_hunter.py`. In coda a `gen_hunter.py` ci sono anche una cintura con coda annodata e un cappuccio più semplice, disegnati e
mai approvati.

**Togliere pezzi** (provato il 2026-12-23 fino alla prova nei gesti: outfit senza cappuccio, tracolla, borse e ginocchiere): via la voce da
`PIECES`, da `ITEMS` e da ogni `on`/`under`; le righe di `TEST` rimaste senza pezzi si saltano da sole. Le fibbie sono tutte in
`buckles`: tolta la tracolla, si toglie anche la sua (blocco METALLO, o `where` della ricetta), sennò resta a mezz'aria sul petto.

**Portarne uno in un altro outfit:**
1. **Forma**: si tiene (o si copia) il suo blocco nel generatore nuovo. Se il capo sotto è più spesso o più stretto si cambia ciò
   a cui il pezzo si appoggia (sezione, `WAIST`, `STRAP`), non il pezzo. Senza rigenerarlo, solo se quello che ha sotto è
   identico: si copiano STL, voci e linee (qui sotto).
2. **Ricetta**: la sua voce di `PIECES`, con `on` e `under` che nominano pezzi presenti nell'outfit nuovo, e il nome in `ITEMS`.
3. **Colore**: le sue righe nella funzione del capo e le tinte che usa in `TINT`: di solito è qui che cambia.

```bash
python - art/wear_bases/hunter/leather/sculpt art/wear_bases/<base>/<outfit>/sculpt <<'E'
import json,shutil,sys
SRC,DST=sys.argv[1:]; PIECES,LINES={"belt","bags","knees"},{"KNEE","CUP"}      # STL da portare, linee che usa il loro colore
rd=lambda d,n:json.load(open(d+"/"+n)); wr=lambda n,x:json.dump(x,open(DST+"/"+n,"w"))
for p in PIECES: shutil.copy(SRC+"/"+p+".stl",DST)
wr("low.json",[q for q in rd(DST,"low.json") if q["piece"] not in PIECES]+[q for q in rd(SRC,"low.json") if q["piece"] in PIECES])
wr("lines.json",{**rd(DST,"lines.json"),**{k:v for k,v in rd(SRC,"lines.json").items() if k in LINES}})
E
```

### Pelliccia: guscio e carte di ciuffi (fatta su un collo, 2026-12-11; mai su un capo da 3D Builds)

1. Atlante di 4 ciuffi da veri peli, 1024×512 con trasparenza, radice in alto: `blender.exe --background --factory-startup --python
   tools/wear_3dbuilds/make_fur_tufts.py -- <atlante.png>` (toni in `RAMP` e `TONES`). Resta PNG: il JPEG perde la trasparenza.
2. Guscio liscio sotto, del tono medio del pelo; sopra file di carte strette coi ciuffi, ruotate a caso di ±18°, l'ultima fila che
   ricade sul capo. Carte con pesi e normali del guscio, alpha a ritaglio, due lati.
3. Punte poco più scure del pelo: punte e guscio scuri in Godot sembrano scaglie con buchi neri. Si giudica solo nel viewer.
4. Una texture di pelo tileabile sul guscio è stata scartata dall'utente («per niente naturale»); TRELLIS non regge i ciuffi.

Le carte del collo le faceva `make_collar.py`: in git, commit `ac24ba46`, `tools/_archivio/blender/`.

## Problemi noti

**Forma (3D Builds)**
- **`too many steps`**: il programma ha un tetto ai punti di tutto il disegno. Pesano gli angoli tondi (`corner:`) delle sagome
  ripetute, non il numero dei pezzi: per le scaglie sagome a punti, senza `corner:`.
- **Il bordo di un rilievo fa i denti**: `blend` più largo del `detail`. Se il bordo rialzato finisce sul taglio, si fa uscire di
  6 mm (`rim_`).
- **Pezzi vicini che si fondono**: il `blend` del gruppo li unisce. Il ferro va in un gruppo suo; le scaglie si posano una per una
  (`plates`), `on_surface` le impasta.
- **Spessori sotto i 6 mm che spariscono** togliendo il capo sotto: `cut(…, blend: 0)`.
- **Pellicina attorno al puntale**: era sfumato con lo stivale, poi tolto; sta in un gruppo dentro un gruppo con `blend: 0`.
- **Punti d'appoggio** (`WAIST`, `STRAP`, lacci, placchette): si misurano sul capo costruito, non sul corpo.

**Riduzione e UV**
- **Parti coperte che si scoprono muovendosi** (la maglia sotto le ascelle): la riduzione toglie ciò che a riposo non si vede. `keep`
  nella ricetta le tiene, `ends` le fa rientrare di un centimetro perché non buchino il capo sopra.
- **Dati sugli angoli che spariscono** al secondo giro di `outfit_uv.py`: in Blender un attributo `FLOAT2` sugli angoli è una mappa
  UV e viene cancellato con le altre. Si usa `FLOAT_VECTOR`.
- **Buco sotto l'ascella nei colpi**: di un capo coperto da un altro si toglie la parte che non si vede, ma a braccia avanti si
  scopre. `keep` nella ricetta la tiene. Ha l'ombra del capo sopra e resterebbe nera: nel colore la si schiarisce (`q.ao`).
- **Punte di scaglie che bucano le falde**: `under` nella ricetta delle scaglie toglie quelle coperte e accorcia le altre fin
  sotto il bordo.
- **Scaglie di taglie diverse nello stesso `stack`**: prendono tutte il disegno della prima, sennò la texture si stira.
- **Texture riempita poco** (cappuccio al 36%): un'isola sola a L; un secondo taglio, sotto il mento, l'ha portata al 43%.
- **Capo fuori dalle linee del gioco di qualche mm** (inizio dei guanti, fondo delle braghe): `ends` nella ricetta, 7 mm bastano.

**Colore**
- **Dentini lungo i solchi**: spigoli e cavità venivano dalla scultura, che ha triangoli grossi. Si ammorbidiscono (`Worn.soft`,
  circa 3 mm); vicino al bordo di una pezza li disegna la sua linea (`panel`), non la scultura.
- **Chiazze e puntini scuri** su spalle e solchi: la fodera scura era scelta con la normale coi rilievi. Dentro e fuori si leggono da
  quella liscia del modello da gioco (`lined`), saltando ciò che guarda in alto.
- **Gradini che il disegno non dice**: dove due rialzi si sommano (spalle) la scultura ha uno spigolo in più. Si vede in piano: gli
  si dipinge sopra una lama con la sua linea.

**Comandi**
- **`python -` con heredoc vuoto** apre l'interprete interattivo e resta appeso (10 minuti persi). `python -c` con parentesi o
  virgolette si rompe: heredoc pieno, o un file nello scratchpad.
- **`grep -r` dalla radice** resta appeso: ripgrep (Grep) su cartelle precise.
- Ogni comando con un limite di tempo; quelli oltre il minuto in background, e intanto si fa altro.
