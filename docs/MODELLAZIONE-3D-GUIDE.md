# Corso pratico: modellare un capo d'abbigliamento in Blender

> Guida da eseguire **a mano**, un modulo alla volta. L'obiettivo è imparare i
> fondamentali della modellazione poligonale e applicarli a un outfit del gioco,
> senza modificare gli asset approvati. Per ora lavoriamo su un `.blend` di prova:
> esportazione, rigging/pesi, texture e pipeline di produzione sono passi successivi.

## Indice

0. [Pro e contro](#0-pro-e-contro)
1. [Come ragiona la modellazione](#1-teoria)
2. [Mappa di partenza del progetto](#2-mappa)
3. [Modulo A – Preparare un banco di lavoro sicuro](#modulo-a)
4. [Modulo B – Navigare, misurare e trasformare](#modulo-b)
5. [Modulo C – Costruire una forma con vertici, spigoli e facce](#modulo-c)
6. [Modulo D – Modellare un polsino aderente](#modulo-d)
7. [Modulo E – Progettare un capo sopra il corpo](#modulo-e)
8. [Modulo F – Valutare forma e vestibilità](#modulo-f)
9. [Trappole comuni](#trappole)
10. [Cheat sheet e glossario](#cheat)
11. [Prossimi passi](#fine)

---

<a id="0-pro-e-contro"></a>
## 0. Pro e contro

### Pro
- **Controllo della forma**: puoi decidere sagoma, spessore, orli e dettagli invece di accettare una mesh generata così com'è.
- **Vestibilità ragionata**: il progetto richiede capi che si combinino tra loro e seguano il corpo nelle animazioni; capire la mesh aiuta a diagnosticare clipping, pieghe e giunture.
- **Competenze riutilizzabili**: estrusione, loop di bordo, normali e modificatori servono per tuniche, pantaloni, guanti e armature.

### Contro
- **La forma è solo una parte del lavoro**: un capo pronto per il gioco richiede anche pesi, materiali, texture, controlli delle pose e vincoli del progetto.
- **Richiede iterazioni**: una forma bella in posa ferma può deformarsi male in corsa o quando il braccio si piega.
- **Non sostituisce la pipeline attuale**: per ora i capi di produzione seguono `asset-outfit`; il corso non cambia né rimpiazza quel flusso.

### Raccomandazione
Impariamo prima a modellare **un bracciale/polsino semplice attorno a una parte del corpo**, poi trasferiamo le stesse idee a un capo morbido. È più didattico partire da una forma piccola e controllabile che tentare subito un outfit intero. Useremo una copia di lavoro del corpo approvato v07 come riferimento, mai salvandoci sopra.

### Criteri di successo verificabili
1. Il file di esercizio è separato dagli asset e salvato in `art/blender/`.
2. Sai navigare in Blender, selezionare componenti e applicare trasformazioni senza perdere orientamento o scala.
3. Hai modellato una forma chiusa e leggibile che avvolge il riferimento senza attraversarlo visibilmente.
4. Sai spiegare la differenza tra vertici, spigoli, facce, normali e topologia.
5. Sai riconoscere che la posa ferma non basta per approvare un capo animato: quello richiede una verifica successiva nel viewer.

---

<a id="1-teoria"></a>
## 1. Come ragiona la modellazione

Una mesh poligonale è una rete di punti collegati: i **vertici** definiscono la forma, gli **spigoli** collegano i punti e le **facce** chiudono le superfici. Modellare significa cambiare questa rete in modo controllato. Per un outfit non basta “fare una forma”: occorre decidere dove la mesh segue il corpo, dove se ne stacca, come termina e come verrà deformata dalle ossa.

```text
Riferimento del corpo → forma principale → giunture e spessore
                     → controlli visivi → (più avanti) pesi e animazione
```

| Concetto | In pratica | Regola utile |
|---|---|---|
| Vertice / spigolo / faccia | Punto / collegamento / superficie | Modifica la componente adatta alla forma, non spostare tutto a caso |
| Topologia | Come la mesh è suddivisa | Anelli regolari aiutano a controllare maniche, polsini e pieghe |
| Normale | Direzione verso cui guarda una faccia | Se una superficie sembra sparire o illuminarsi al contrario, controlla le normali |
| Scala reale | Dimensione del modello in metri | Il progetto usa dimensioni reali; evita di modellare “a occhio” senza riferimento |
| Spessore | Distanza tra superficie esterna e interna | Un capo non è un foglio: gli orli devono avere un bordo credibile |
| Peso (skin weight) | Quanto un vertice segue un osso | Fuori dal perimetro di questa prima parte; una mesh bella può deformarsi male |

### Due modi di costruire

- **Da primitive**: partire da un cilindro/cubo e cambiarne la forma. È ottimo per pezzi rigidi e primi esercizi.
- **Dal corpo**: duplicare o ricostruire una superficie seguendo il corpo e poi darle volume. È utile per capi aderenti, ma richiede attenzione ai bordi e alla deformazione.

Per questo corso raccomando **primitive per imparare i comandi e un riferimento del corpo per giudicare la vestibilità**. Non iniziamo duplicando il corpo: nascondere le facce e gestire le giunture aggiunge complessità prima che i comandi siano familiari.

---

<a id="2-mappa"></a>
## 2. Mappa di partenza del progetto

| Oggi | Perché conta nel corso |
|---|---|
| Blender 5.3.1, sorgenti `.blend` in `art/blender/` | I file sorgente sono locali e non vanno su git; vanno salvati e sottoposti a backup |
| `assets/characters/human/body/char_body_base_male_model_v07.glb` | Corpo di riferimento con proporzioni e scheletro coerenti col personaggio |
| `docs/character.md` → “Regole dei capi” | Definisce giunture e lunghezze compatibili tra outfit |
| `docs/character.md` → “Standard dei capi” | Descrive la pipeline di produzione e i controlli; non la modifichiamo con questo corso |
| `playground/character_viewer/` | Verifica futura del capo nel gioco e nelle animazioni, quando avrà pesi e dati adatti |
| `art/style-guide.md` | Stile: forme leggibili, materiali credibili e dettagli non microscopici |

> ⚠️ Non salvare mai il file di esercizio in `assets/` e non sovrascrivere il `.glb` del corpo: `assets/` contiene solo versioni approvate.
> ⚠️ Un modello statico può servire per studiare la forma, ma non è ancora un capo animabile. Pesi e controlli `WEAR`/`CHECK` sono rimandati.

---

<a id="modulo-a"></a>
## Modulo A – Preparare un banco di lavoro sicuro

**Obiettivo:** creare un file `.blend` di esercizio con il corpo v07 importato come riferimento non modificabile.

La separazione dei file evita di alterare il corpo approvato. Le sorgenti Blender vivono in `art/blender/`, fuori da git: ricordati di includere la cartella nel backup.

### Cosa fare
1. Crea `art/blender/study_outfit/`.
2. Apri Blender 5.3.1 e salva subito un file vuoto come `art/blender/study_outfit/outfit_basics.blend`.
3. Importa `assets/characters/human/body/char_body_base_male_model_v07.glb` con **File → Importa → glTF 2.0**.
4. Rinomina l'oggetto importato `REF_body_v07`; non modificarlo. Selezionalo e disabilita la selezione nella Outliner (icona del cursore/compatibilità selezione, se disponibile).
5. Salva il file.

### Cosa succede qui
- Il `.blend` è una copia di lavoro: l'import non cambia il file sorgente.
- La mesh del corpo è un **riferimento visivo**, non una base da esportare o sovrascrivere.
- La vista iniziale può essere diversa in base alla disposizione dell'interfaccia; impareremo a ritrovare il soggetto nei moduli seguenti.

### Verifica
1. Chiudi e riapri `outfit_basics.blend` → il corpo è ancora presente.
2. Controlla che il GLB originale sia ancora in `assets/` e non sia stato salvato sopra.

### Mini-quiz
1. Perché salviamo il `.blend` in `art/blender/` invece che accanto al modello finale? *(È un sorgente di lavoro locale; `assets/` conserva solo asset approvati.)*

---

<a id="modulo-b"></a>
## Modulo B – Navigare, misurare e trasformare

**Obiettivo:** orientarti nella scena e creare forme alla scala del personaggio.

### Cosa provare
1. Seleziona `REF_body_v07` e inquadralo con **NumPad `.`** (Frame Selected; su tastiera senza tastierino usa il menu View → Frame Selected).
2. Orbita con il tasto centrale del mouse; pan con Shift + tasto centrale; zoom con la rotella.
3. Usa le viste frontale, laterale e superiore dal tastierino numerico o dal menu View.
4. Aggiungi un cilindro, rinominalo `EX_glove_cuff`, spostalo accanto al braccio e annulla l'operazione.
5. Aggiungi un nuovo cilindro e prova `G` (sposta), `R` (ruota), `S` (scala). Annulla finché è tornato vicino alla posa iniziale; poi elimina solo l'esercizio.

### Cosa succede qui
- Blender distingue **Object Mode** (trasformi l'oggetto intero) da **Edit Mode** (cambi la mesh).
- Le trasformazioni sono relative agli assi; `X`, `Y`, `Z` vincolano il movimento o la scala a un asse.
- Il corpo importato può avere più oggetti (mesh, armatura, materiali): non unirli durante gli esercizi.

### Verifica
1. Riesci a mostrare corpo frontale, laterale e posteriore.
2. Riesci a spostare una primitiva lungo un solo asse e annullare senza toccare il corpo.

### Mini-quiz
1. Qual è la differenza pratica tra Object Mode e Edit Mode? *(Nel primo trasformi l'oggetto; nel secondo cambi i componenti della sua mesh.)*

---

<a id="modulo-c"></a>
## Modulo C – Costruire una forma con vertici, spigoli e facce

**Obiettivo:** trasformare un cilindro semplice in un anello leggibile, senza ancora adattarlo al corpo.

### Cosa fare
1. Aggiungi un **Mesh → Cylinder** e rinominalo `EX_ring`.
2. Entra in Edit Mode. Prova selezione vertici, spigoli e facce (tasti `1`, `2`, `3` nella fila superiore della tastiera).
3. Seleziona la faccia superiore e usa **Inset** (`I`) per creare un bordo interno; elimina la faccia centrale (`X` → Faces), ottenendo un anello aperto.
4. Torna in Object Mode e osserva la sagoma in vista frontale e dall'alto.
5. Se alcune superfici sembrano scure o invisibili, torna in Edit Mode, seleziona tutto e ricalcola le normali verso l'esterno con **Shift+N**.

### Cosa succede qui
- Inset aggiunge un anello di spigoli all'interno di una faccia.
- Eliminare la faccia centrale apre il cilindro; l'anello non ha ancora spessore radiale sufficiente a essere un polsino.
- Le normali influenzano luce e visibilità; non sono una texture.

### 🧑‍💻 Esercizio
Rendi l'anello più largo o più stretto senza cambiarne l'altezza. Poi spiega quale componente hai selezionato e quale asse hai vincolato.

### Verifica
1. Guarda il modello in Solid mode da più direzioni: l'apertura centrale è visibile e il bordo non ha facce capovolte.
2. In modalità wireframe riconosci quali facce e anelli determinano la forma.

### Mini-quiz
1. Perché una superficie chiusa non è la stessa cosa di un bordo aperto? *(Una superficie chiusa contiene facce che tappano l'apertura; un bordo aperto lascia passare la vista.)*

---

<a id="modulo-d"></a>
## Modulo D – Modellare un polsino aderente

**Obiettivo:** creare un polsino statico che si posizioni intorno al polso senza penetrare visibilmente il corpo in posa neutra.

### Cosa fare
1. Duplica `EX_ring` e rinominalo `EX_bracer`.
2. Inquadra l'avambraccio e lavora in viste frontale e laterale; usa la vista prospettica solo per controllare il volume.
3. Scala e sposta il polsino finché circonda il polso, lasciando un piccolo distacco uniforme dal corpo. Non deformare il riferimento.
4. In Edit Mode seleziona il bordo terminale e prova a estruderlo (`E`) lungo l'avambraccio. Usa pochi segmenti: anelli regolari sono più facili da controllare.
5. Dai spessore con il modificatore **Solidify** (Thickness piccolo rispetto al braccio; osserva il risultato, senza inseguire un numero arbitrario).
6. Applica Shade Auto Smooth/Auto Smooth solo se serve a rendere leggibili le facce; confronta sempre col wireframe.

### Cosa succede qui
- La forma esterna deve avere spazio dal corpo per non compenetrarlo, ma un distacco eccessivo sembra un bracciale sospeso.
- Estrudere un bordo prolunga la superficie senza tappare l'apertura.
- Solidify crea una parete interna e un bordo: sui capi serve pensare a dove rimane visibile il bordo.
- Un pezzo rigido come un bracciale, quando sarà animato, dovrà seguire l'osso giusto; questo esercizio non assegna pesi.

### 🧑‍💻 Esercizio
Modella due varianti: una fascia morbida e stretta e un bracciale rigido più largo. Quale richiede meno cambi di forma lungo l'avambraccio? Perché?

### Verifica
1. Ispeziona da fronte, lato e retro: il pezzo non scompare dentro il corpo e l'apertura resta aperta.
2. Attiva e disattiva Solidify: sai distinguere la superficie sottile dal bordo con spessore.

### Mini-quiz
1. Perché non basta che il polsino “sembri giusto” dalla vista frontale? *(La profondità e il contatto col corpo si valutano anche lateralmente e da dietro.)*

---

<a id="modulo-e"></a>
## Modulo E – Progettare un capo sopra il corpo

**Obiettivo:** impostare una prima superficie semplice per un pezzo di tunica, decidendo sagoma e orli prima dei dettagli.

Un capo morbido è più difficile di un bracciale: segue alcune parti del corpo e si stacca in altre. In questa prima prova non costruiamo un outfit intero né replichiamo una pipeline di produzione.

### Cosa fare
1. Aggiungi un cilindro semplice attorno al torso e rinominalo `EX_tunic_blockout`.
2. In Edit Mode elimina le facce superiore e inferiore, lasciando una superficie aperta.
3. Scala gli anelli per seguire la sagoma del busto e allarga gradualmente la parte bassa per suggerire una tunica.
4. Decidi dove finisce la manica e dove cade l'orlo. Confronta le lunghezze con `docs/character.md` → “Regole dei capi”; non inventare tagli di produzione.
5. Aggiungi Solidify solo dopo aver controllato la forma esterna.
6. Lascia la mesh neutra: niente fibbie, cuciture o texture finché la sagoma non funziona.

### Decisione di design: come iniziare la tunica

| Approccio | Pro | Contro |
|---|---|---|
| Tubi/anelli estrusi attorno al corpo | Controllo didattico; facile vedere ogni sezione | Può sembrare rigido o cilindrico |
| Superficie duplicata dal corpo | Aderenza iniziale naturale | Difficile gestire selezioni, aperture e parti coperte |
| Mesh generata da un tool | Forma iniziale rapida | Topologia e vestibilità non sono sotto il tuo controllo |

**Raccomando gli anelli estrusi** per questo esercizio: ti fanno capire come la topologia produce la forma. Nella produzione il progetto usa altri metodi; questa scelta è didattica, non una nuova pipeline.

### Verifica
1. Il blocco si legge come una tunica da fronte, lato e retro, senza dipendere dai dettagli.
2. La superficie non è tappata alle aperture e lo spessore non crea punte o pieghe evidenti.

### Mini-quiz
1. Perché conviene fissare prima silhouette e orli e solo dopo aggiungere dettagli? *(I dettagli non correggono una sagoma o una vestibilità sbagliata.)*

---

<a id="modulo-f"></a>
## Modulo F – Valutare forma e vestibilità

**Obiettivo:** fare una piccola revisione visiva e decidere cosa migliorare prima di aggiungere dettagli.

### Checklist
- [ ] Il capo ha una silhouette leggibile da fronte, lato e retro.
- [ ] Nessuna parte attraversa visibilmente il corpo nella posa di riferimento.
- [ ] Orli e aperture hanno una forma intenzionale.
- [ ] Lo spessore è coerente con il materiale (stoffa o pezzo rigido).
- [ ] Wireframe semplice e comprensibile; niente vertici casuali o densità eccessiva.
- [ ] Il corpo di riferimento è ancora intatto e non è incluso per errore nel capo.

### 🧑‍💻 Esercizio di design
Scegli una sola correzione che migliori di più il capo: silhouette, distanza dal corpo, orlo o spessore. Scrivi la motivazione prima di intervenire, fai una modifica e confronta le viste. Evita di aggiungere ornamenti come scorciatoia.

### Verifica
Salva una versione incrementale del `.blend`; chiudilo e riaprilo. Confronta le viste e la checklist. Se il capo sembra corretto solo da una direzione, torna al blockout.

### Mini-quiz
1. Questo capo statico è pronto da usare nel gioco? *(No: servono almeno pesi, controlli nelle pose, materiali/export e le verifiche di progetto.)*

---

<a id="trappole"></a>
## Trappole comuni

1. **Modellare solo dalla prospettiva**: la prospettiva nasconde asimmetrie e profondità; controlla frontale, laterale e retro.
2. **Aggiungere dettagli troppo presto**: fibbie e cuciture non salvano una silhouette sbagliata.
3. **Confondere superficie e volume**: una mesh aperta può avere bordi sottili; uno strato di spessore cambia anche gli orli.
4. **Toccare il riferimento**: blocca la selezione del corpo e lavora su duplicati/esercizi nominati chiaramente.
5. **Approvare in posa ferma**: un outfit deve essere verificato anche in corsa e nelle azioni; il viewer e `WEAR`/`CHECK` fanno parte della pipeline successiva.
6. **Salvare sorgenti importanti senza backup**: `art/blender/` è fuori da git.

---

<a id="cheat"></a>
## Cheat sheet e glossario

| Comando/termine | Uso |
|---|---|
| `Tab` | Object Mode ↔ Edit Mode |
| `G`, `R`, `S` | Sposta, ruota, scala |
| `X`, `Y`, `Z` dopo un comando | Vincola a un asse |
| `I` | Inset: crea un contorno interno alla faccia |
| `E` | Extrude: prolunga una selezione |
| `Shift+N` | Ricalcola le normali selezionate verso l'esterno |
| `NumPad .` | Inquadra l'oggetto selezionato |
| Solidify | Modificatore che dà spessore a una superficie |
| Blockout | Forma semplice per verificare proporzioni e silhouette |
| Clipping | Mesh che si compenetrano o si attraversano |
| Topologia | Disposizione di vertici, spigoli e facce |
| Peso | Influenza di un osso sulla deformazione dei vertici |

---

<a id="fine"></a>
## Prossimi passi, in ordine

1. Rifare il polsino senza guardare i passaggi: è la prova che i comandi sono diventati familiari.
2. Parte 2: loop di bordo e modellazione più controllata di guanti, bracciali e stivali.
3. Parte 3: superfici morbide, giunzioni tra slot, pesi e deformazione nelle animazioni.
4. Parte 4: materiali, UV, export e integrazione nel `character_viewer`, seguendo `asset-outfit` e i controlli del progetto.
5. Solo dopo gli esercizi, valutare un capo reale in una copia di lavoro e concordare cosa toccare: gli asset approvati non si modificano senza richiesta esplicita.
