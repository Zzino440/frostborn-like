# Personaggio giocante — corpo, aspetto, equipaggiamento

Decisioni prese il 2026-12-08. Valgono per il PG e, più avanti, per gli NPC umani.

## Decisioni

- **Due corpi**: uomo subito, donna in futuro. Tutto (slot, dati, nomi) prevede già i due corpi, anche finché ne esiste uno solo.
- **Personalizzazione solo di testa, capelli, barba e colori**: 3–5 teste predefinite per corpo, colore della pelle, capelli e barba intercambiabili, colore dei capelli. Niente cursori sul viso: dalla camera di gioco (6–14 m) la faccia è alta ~10–20 px. La schermata di creazione usa una camera ravvicinata solo per quel momento (interfaccia: `ui.md`, da scrivere; flusso di gioco: [ARCHITECTURE.md](ARCHITECTURE.md)).
- **Base**: il PG parte in mutande (fanno parte del corpo).
- **I vestiti sono l'aspetto dell'equipaggiamento**: ogni capo è un oggetto con il suo `.tres`, non esiste un "outfit" separato dall'oggetto indossato.
- **Partenza provvisoria con asset CC0 di Quaternius** (Universal Base Characters, Universal Animation Library, Modular Character Outfits – Fantasy) per avere presto una scena funzionante. Lo stile non è il nostro: si sostituisce pezzo per pezzo.
- **Corpi definitivi** (da fare): MPFB2 (MakeHuman per Blender), uomo e donna con lo stesso scheletro e la stessa topologia, proporzioni più massicce e texture dipinta nel nostro stile. Licenza dei modelli esportati da verificare prima di usarlo.
- **Concept del PG** (fronte, lato, retro, in mutande): dopo la prima scena funzionante.

## Regola chiave: il profilo umanoide di Godot

Ogni modello di personaggio, vestito o animazione si importa con il **retarget sul profilo umanoide di Godot** (import avanzato → `Skeleton3D` → Retarget → Bone Map con `SkeletonProfileHumanoid`, ossa rinominate).
Così il progetto dipende dai nomi standard di Godot, non dallo scheletro di chi ha fatto il modello: corpo e animazioni si sostituiscono senza toccare codice e dati.

Cosa costa sostituire la base provvisoria:

| Cosa | Costo |
|---|---|
| Codice, dati, slot, salvataggi | nessuno |
| Animazioni | nessuno (retarget di Godot) |
| Corpo | si cambia la mesh |
| Vestiti fatti sul corpo provvisorio | da rifare o riadattare se cambiano le proporzioni |

Per questo sul corpo provvisorio si fanno **solo 1–2 vestiti di prova**: la produzione dei vestiti parte con i corpi definitivi.

## Com'è fatto il personaggio

```
Player (CharacterBody3D)
└─ Visual
   └─ CharacterModel ── Skeleton3D (profilo umanoide)
      ├─ corpo a pezzi: head, torso, arms, hands, pelvis (mutande), legs, feet
      ├─ hair, beard (pezzi intercambiabili)
      ├─ vestiti negli slot: head, chest, hands, legs, feet, back (mesh con pesi sullo stesso scheletro)
      └─ BoneAttachment3D: hand_r, hand_l, back → armi, attrezzi, scudo (oggetti rigidi)
```

- Un solo script monta i pezzi a partire da **aspetto** + **equipaggiamento**. Il gameplay non tocca le mesh: dice solo "equipaggia questo oggetto in questo slot".
- Un vestito **nasconde le parti del corpo** che copre (la tunica nasconde torso e braccia): niente compenetrazioni, meno triangoli. Un elmo può nascondere i capelli.
- Pelle e capelli cambiano colore con un parametro del materiale, non con texture diverse.

## Dati

**Aspetto** (Resource, finisce nel salvataggio): corpo (`male`/`female`), testa, capelli, barba, colore pelle, colore capelli.

**Oggetto indossabile** (`.tres` in `data/items/wear/…`, come gli altri oggetti):
- slot;
- statistiche di gioco (calore, protezione, peso…);
- mesh per corpo: una per `male`, una per `female`;
- parti del corpo che nasconde;
- varianti di materiale: stessa mesh, texture diversa.

Un oggetto senza mesh (es. anello) cambia solo le statistiche.

## Nomi e cartelle

Stessa convenzione di `art/README.md`; per ciò che dipende dal corpo si aggiunge `<corpo>` (`male`/`female`) prima del tipo.

| Cosa | Dove | Esempio |
|---|---|---|
| Corpo | `assets/characters/human/body/` | `char_body_base_male_model_v01.glb` |
| Teste | `assets/characters/human/head/` | `char_head_<nome>_male_model_v01.glb` |
| Capelli, barba | `assets/characters/human/hair/`, `…/beard/` | `char_hair_<nome>_model_v01.glb` |
| Animazioni | `assets/characters/human/animations/` | `char_anim_<set>_v01.glb` |
| Vestiti | `assets/items/wear/<oggetto>/` | `wear_tunic_leather_male_model_v01.glb` |
| Dati dei vestiti | `data/items/wear/` | `wear_tunic_leather.tres` |
| Codice | `game/player/` (in `game/common/` quando servirà anche agli NPC) | |

## Come li faremo noi (dopo la base provvisoria)

- **Corpi**: MPFB2 → proporzioni nostre → texture proiettata dal concept del PG e ritoccata.
- **Teste, capelli, barba, elmi**: pipeline attuale (`asset-concept` → TRELLIS.2 → Blender), pezzi rigidi agganciati all'osso della testa.
- **Vestiti**: in Blender. Aderenti: superficie del corpo duplicata, gonfiata e modellata. Larghi (mantello, gonna della tunica): modellati o da TRELLIS.2, poi adattati. Pesi copiati dal corpo (script). Versione donna trasferita da quella uomo con Surface Deform (possibile perché i due corpi hanno la stessa topologia). Dopo il primo riuscito: skill `asset-outfit`.
- **Animazioni**: Universal Animation Library; azioni specifiche (abbattere, picconare) da fonti esterne con retarget o keyframe in Blender. `AnimationTree` con busto e gambe separati per ridurre il numero di animazioni.

## Base provvisoria (fatta il 2026-12-08)

- File in `assets/third_party/quaternius/` (licenza in `LICENSE.txt`), nomi originali: si tolgono in blocco quando arrivano i nostri modelli. Zip originali in `C:\Users\Zzino\Downloads\Game Dev\packs`.
  - `universal_base_characters/`: corpo `superhero_male.glb` (~12.600 tris, pelle "Light"), capigliature `hair_long`, `hair_simple_parted`, `hair_buzzed`, barba `hair_beard`. Dai .gltf originali con `python tools/gltf_to_glb.py <in.gltf> <out.glb> [uri_vecchio=percorso_nuovo …]`: un .glb unico, texture ridotte a 1024 px, riferimenti rotti sistemati.
  - `universal_animation_library/ual1_standard.glb`: 43 animazioni senza root motion, importate come **AnimationLibrary** (Godot toglie il suffisso `_Loop` e le mette in loop: `Idle`, `Walk`, `Jog_Fwd`, `Sprint`…).
  - `quaternius_bone_map.tres`: BoneMap scheletro Quaternius (nomi stile UE) → `SkeletonProfileHumanoid`, usata nel `.import` di ogni .glb (`_subresources` → `PATH:Armature/Skeleton3D` → `retarget/bone_map`). Lo scheletro diventa `%GeneralSkeleton`, le tracce `%GeneralSkeleton:Hips`…
- Codice in `game/player/`:
  - `character_appearance.gd` (`CharacterAppearance`): corpo (`BodyProfile`, vedi "Taratura del corpo"), capelli, barba come scene.
  - `character_model.gd` (`CharacterModel`): istanzia il corpo (ruotato di 180°: i glTF guardano verso +Z), sposta le mesh di capelli e barba sul suo scheletro (si legano alle ossa per nome), crea `hand_r` (`BoneAttachment3D` su `RightHand`) e un `AnimationTree`: `BlendSpace1D` sulla velocità (`Idle` 0, `Walk` 1,5 m/s, `Jog_Fwd` 4,5 m/s, `sync_mode` ciclico) e due `Blend2` per le dita (apertura secondo lo spessore, poi filtro sulle dita; vedi "Oggetti in mano").
  - `player.gd` passa la velocità orizzontale a `set_move_speed()`. Il sandbox mette l'oggetto in mano con `CharacterModel.hold()`.
- Peso nel gioco (ETC2): corpo ~5 MB, capelli e barba ~2 MB l'uno (ognuno si porta dietro la sua copia della texture dei capelli), animazioni ~0,75 MB.
- Scelto `AnimationTree` + `BlendSpace1D` sulla velocità invece di `AnimationPlayer.play()` per stato: passaggi fluidi fermo/passo/corsa senza scatti, e regge un futuro strato per il busto (colpi d'attrezzo mentre si cammina).

## Oggetti in mano

Due punti si allineano: il **punto di presa dell'oggetto** e quello **della mano**.

- **`Grip` nell'oggetto**: nodo dentro il `.glb`, creato da `tools/blender/finish_model.py --grip <altezza_m>` sull'asse del manico (ricavato dal modello, anche se inclinato), all'altezza del centro del pugno. Assi: +Y lungo il manico verso la testa, +X verso il lato che colpisce. Porta lo spessore del manico (`handle_diameter`, metadato `extras`). Non dipende dal corpo.
- **Manico da 5 cm**: il pugno chiuso stringe 4 cm, a 5 la mano resta appena aperta e il manico non sembra uno stecco. `finish_model.py` stringe il manico se è più spesso (regola in `art/style-guide.md` → "Oggetti da impugnare"). Niente fisica: nei giochi la presa è una posa della mano su manici di spessore standard; dita "fisiche" o IK si usano in VR, qui la mano è grande 5–8 px.
- **Punto di presa della mano**: `CharacterModel.hand_socket`, nello spazio dell'osso `RightHand` (+Y dita, +X dal mignolo all'indice, +Z palmo). Centro del pugno chiuso, +Y lungo la linea mignolo→indice. **Si tara una volta per corpo**: si misurano le articolazioni delle dita nella posa di presa (centro dell'anello che formano) e la linea tra le nocche di indice e mignolo. Per il corpo Quaternius: centro (0; 0,095; 0,025), linea inclinata di 13° verso le dita.
- **Dita**: `CharacterModel.hold(oggetto)` porta le dita di ogni mano che impugna tra mano aperta (`A_TPose`) e pugno chiuso (`Idle`, pugni chiusi tutte e due) secondo `handle_diameter`: 4 cm = chiusa (`grip_closed_diameter`), 10 cm = aperta (`grip_open_diameter`); un manico più spesso sposta anche l'asse lontano dal palmo. Filtro solo sulle ossa delle dita, il resto del corpo continua ad animarsi. `hold(null)` = mani vuote.
- Cambiando corpo si ritara solo il suo `BodyProfile` (vedi "Taratura del corpo"); oggetti e posa delle dita restano validi (profilo umanoide).

### Lancia a una mano

Nel sandbox **2 → Spazio / Affonda**. La destra solleva e arretra la lancia v01, poi la distende in avanti all'altezza del petto; la sinistra controbilancia, i piedi restano in appoggio. Massima estensione a 0,40 s, ritorno alla locomozione a 0,84 s. `tools/godot/bake_spear_thrust.gd` cuoce `game/player/spear_thrust.tres` sul Quaternius; le dita mantengono la presa impostata dal `Grip`. Solo animazione, senza danni o hitbox.

### A due mani

- **Lo decide l'oggetto**: se ha anche il punto **`Grip2`** (`finish_model.py --grip2 <altezza_m>`) è a due mani, altrimenti a una. Niente flag nel codice o nei dati.
- **`Grip2`** = mano sinistra, sullo stesso asse e con gli stessi assi di `Grip`. Destrorso: la sinistra sta più in basso (verso il fondo), la destra più in alto; mani a contatto = 10–11 cm tra i due punti (piccone: `Grip` 0,21, `Grip2` 0,10).
- **Mano sinistra = specchio della destra** (serve nelle animazioni d'azione), non serve tararla: le mani del profilo umanoide sono simmetriche in X (misurato sul corpo Quaternius: pugno sinistro identico al destro specchiato). Il palmo sta dall'altro lato del manico: presa da ascia, polsi dallo stesso lato, pollici verso la testa (`MIRROR_X * hand_socket * MIRROR_Z`). Con lo specchio "di lato" il polso sinistro finiva oltre il manico e il braccio non ci arrivava.
- **Mentre si muove lo porta in spalla, con la sola destra** (`BodyProfile.carry_two_handed`): manico su e indietro oltre la spalla destra, testa dietro la spalla; il braccio sinistro resta libero e oscilla con la corsa. Scelta dall'utente tra quattro pose viste dalla camera di gioco (davanti al petto a due mani com'era prima, larga a due mani, in spalla, bassa lungo il fianco): dall'alto e da dietro le pose a due mani davanti al petto nascondono le braccia e il personaggio sembra senza braccia; in spalla l'attrezzo si legge bene. È anche come fanno di solito i giochi: due mani solo quando si colpisce.
- **La posa è un'animazione cotta**, non IK a ogni frame: `tools/godot/bake_carry_two_handed.gd` (comando in testa allo script) mette l'attrezzo di riferimento (piccone v03) nella posa, porta il polso destro sul `Grip` con l'IK (`TwoBoneIK3D` + `CopyTransformModifier3D`) sopra `Idle` e salva le rotazioni di spalla, braccio e mano destri in `<corpo>_carry_two_handed.tres` accanto al profilo, che la riceve. Posa dell'attrezzo e gomito sono costanti nello script; si rilancia per ogni corpo nuovo. Nel BlendTree la posa si sovrappone alla locomozione (Blend2 `carry`) solo sulle ossa che la posa contiene. L'attrezzo sta nella mano destra come quelli a una mano.
- **Picconata pesante da fermo**: `tools/godot/bake_pickaxe_strike.gd` cuoce entrambe le prese del piccone v03 e gli appoggi dei piedi del corpo Quaternius. Il personaggio piega le ginocchia, solleva l'attrezzo e sposta il peso in avanti. La discesa accelera per 0,19 s: all'impatto (1,03 s) la punta si ferma sulla roccia, mentre bacino e busto continuano ad abbassarsi. Poi il personaggio sfila il piccone e torna in spalla (1,85 s). Nessuna IK a runtime. Nel sandbox: F6 e **Spazio** oppure **Piccona** dalla posizione iniziale.

  Riferimento: [Human Villager Animations, picconate a due mani nei primi secondi](https://www.youtube.com/watch?v=FRBARSrCrmY&t=3s). In carica il bacino arretra, la schiena si inarca e le mani salgono sopra la spalla destra. Il colpo resta obliquo fino alla roccia: il bacino anticipa il torace di 75 ms, la schiena si piega in avanti e il collo compensa la torsione. I piedi restano piantati. In cottura il piano del gomito guida anche la torsione delle braccia per evitare scatti nel passaggio sopra la testa.

  Il colpo parte e finisce nella posa di trasporto del profilo: la sinistra apre le dita, raggiunge `Grip2` e chiude la presa prima della discesa; dopo un piccolo rimbalzo della punta, lascia il manico mentre la destra riporta il piccone in spalla. La discesa è cotta con più campioni per mantenere la presa anche tra due chiavi.

  Taratura sul Quaternius: il riferimento dei gomiti è basso e laterale; puntandolo indietro il braccio sinistro scattava a circa 0,90 s pur mantenendo la presa. Nella discesa le mani descrivono un arco davanti al petto e il bacino arretra per lasciare spazio agli avambracci.

- **Taglio laterale con l'accetta** (da approvare): `tools/godot/bake_axe_chop.gd` cuoce `game/player/axe_chop.tres` con l'accetta v01 (a due mani, `Grip` 0,21 / `Grip2` 0,10) sul corpo Quaternius, stesso metodo della picconata (IK solo in cottura, piedi in appoggio, partenza e arrivo nella posa in spalla). La sinistra prende il manico (0,30 s), l'accetta carica in orizzontale dietro il fianco destro con busto e bacino ruotati (0,60 s), spazza davanti al petto e il filo entra 2 cm nel tronco a 1 m da terra (impatto a 0,80 s, discesa 0,17 s); il busto prosegue, poi l'accetta si sfila e torna in spalla (1,55 s). Nel sandbox: **3 → Spazio / Taglia**; con l'accetta in mano la roccia di prova lascia il posto a un tronco (`PracticeTrunk`, raggio 15 cm, stessa posizione di `TRUNK_CENTER` nello script).
- **Colpi di fila** (2026-12-09): con il pulsante tenuto premuto accetta e piccone non tornano in spalla tra un colpo e l'altro. Due copie della clip in un `AnimationNodeTransition` (dissolvenza 0,2 s); quella nuova parte da metà clip con la timeline personalizzata (`start_offset`), perché un `TimeSeek` fa chiudere il `OneShot`. Il `Transition` va messo sullo stato "0" all'avvio, altrimenti il colpo non suona. Punti di raccordo in `data/items/tools/*.tres` (`chain_from`, `chain_at`), dettagli in [gameplay.md](gameplay.md).

  Riferimento: [Human Villager Animations, taglio degli alberi a 0:07–0:09](https://www.youtube.com/watch?v=FRBARSrCrmY&t=7s). Differenze volute: i piedi restano nell'appoggio di `Idle` (nel video gambe larghe e molto piegate), un colpo solo invece del ciclo continuo.

  Taratura: gomito destro basso, fuori e indietro; il sinistro basso e **davanti** (attraversa il petto: con lo stesso riferimento del destro entrava 7 cm nel torace). La cottura fallisce se la lama non sta sul lato +X del `Grip`, se un gomito si allinea alla linea spalla–polso (< 25°) o se la presa scarta più di 12 mm. Misurato nell'`AnimationTree` a passi di 1 ms: pugno sinistro entro 1 mm dal `Grip2` tra presa e rilascio, nessuno scatto di braccia o mani oltre 5,4° in 5 ms.

- **Animazioni dai pacchetti comprati** (2026-12-09): i sei pacchetti "Human …" stanno in `HUMAN PACK/` (zip, fuori da git). Sono .fbx senza mesh, scheletro con ossa `B-hips`, `B-upperArm.R`…: `tools/blender/fbx_anim_to_glb.py` li converte in .glb (con una mesh minima per avere lo skin), che si importa come AnimationLibrary col retarget di `assets/characters/human/animations/humanpack_bone_map.tres`. Primo uso: raccolta da terra ([gameplay.md](gameplay.md) → "Raccolta a mano"). Per specchiare una clip sul profilo umanoide: scambiare le tracce Left/Right, quaternioni (x, −y, −z, w), posizioni (−x, y, z). Una clip a tutto corpo suonata nel `OneShot` del colpo sposta anche il braccio che porta l'attrezzo: togliere le tracce di quel braccio.

- **Animazioni generate con HY-Motion (in prova)**: movimento da testo in locale, workflow `comfy/workflows/hymotion_t2m.json` (HY-Motion 1.0 Lite + Qwen3-8B 4 bit, pacchetto ComfyUI-HY-Motion1). Licenza Tencent Hunyuan Community: **non vale in UE, Regno Unito e Corea del Sud, anche per le animazioni generate** → solo prove, niente nel gioco finché non si decide. Esce un `.npz` (scheletro SMPL, 22 ossa, 30 fps, senza dita né attrezzo); `tools/blender/hymotion_npz_to_glb.py` lo trasforma in `.glb` (bacino sul posto, piedi a terra; quarto argomento opzionale = durata in secondi, accelera il movimento in modo uniforme: le candidate della picconata sono a 1,85 s come l'attuale), che si importa come AnimationLibrary col retarget di `assets/characters/human/animations/hymotion_bone_map.tres`. Le candidate vanno in `playground/sandbox/anim_candidates/` (fuori da git) e si scelgono nel sandbox dal menu sopra «Piccona» o col tasto **V**; il colpo agisce solo sulle ossa della clip, così le dita restano chiuse sul manico. Prima prova (picconata, 3 s): gesto leggibile e piedi fermi, ma la sinistra non è vincolata al `Grip2` e la clip parte e finisce lontano dalla posa di trasporto.

  **Presa a due mani sulle candidate**: `tools/godot/bake_left_grip.gd <clip_in> <clip_out.tres>` ricuoce una candidata con il polso sinistro sul `Grip2` (IK solo in cottura, dita chiuse) e salva `<nome>_presa.tres` in `anim_candidates/`; il menu del sandbox elenca anche i `.tres`. Misurato nell'`AnimationTree` sulla S2: pugno sinistro entro 1 mm dal `Grip2` fuori dalle dissolvenze del colpo. Mancano ancora: presa e rilascio (la sinistra è vincolata per tutta la clip), raccordo alla posa in spalla, manico orientato sul gesto (oggi pende dal solo polso destro e il colpo finisce a terra tra i piedi, non sulla roccia), piedi larghi 65 cm che scivolano nel raccordo. Decisione dell'utente (2026-12-09): HY-Motion si usa quando serve per lavorare sulle animazioni; la nota sulla licenza resta da sciogliere prima di pubblicare.

  **Pulizia (2026-12-09)**: nel menu del sandbox restano solo il colpo attuale e `pickaxe_strike_hymotion_s2_presa.tres`; S1 (glb e presa) e il glb grezzo della S2 sono stati tolti (nel Cestino). Per ricuocere la S2 con `bake_left_grip.gd` serve rigenerare o recuperare `pickaxe_strike_hymotion_s2.glb`.

## Taratura del corpo

Ogni corpo ha un **`BodyProfile`** (`game/player/body_profile.gd`), un `.tres` accanto al suo modello (Quaternius: `assets/third_party/quaternius/universal_base_characters/superhero_male_profile.tres`). L'aspetto (`CharacterAppearance.body`) punta al profilo, non al `.glb`. È l'unico posto con numeri che dipendono dal corpo; le regole che li usano stanno in `CharacterModel`, la spiegazione qui.

| Campo | Cosa | Quaternius |
|---|---|---|
| `scene` | modello del corpo (retarget sul profilo umanoide) | `superhero_male.glb` |
| `walk_speed`, `jog_speed` | m/s a cui camminata e corsetta non scivolano | 1,5 / 4,5 (stime) |
| `grip_center`, `grip_tilt_deg` | centro del pugno e inclinazione della linea mignolo→indice, spazio dell'osso `RightHand` | (0; 0,095; 0,025), 13° |
| `grip_closed_diameter`, `grip_open_diameter` | manico stretto dal pugno chiuso / per cui la mano resta aperta | 0,04 / 0,10 m |
| `carry_two_handed` | come porta gli oggetti a due mani mentre si muove (in spalla), cotta da `tools/godot/bake_carry_two_handed.gd` | `superhero_male_carry_two_handed.tres` |

## Da sistemare

- Da fermo l'attrezzo sta in orizzontale in avanti: la posa `Idle` di Quaternius tiene i pugni girati. Serve una posa/animazione "fermo con attrezzo" (almeno per il braccio destro).
- Velocità dei passi: `walk_speed`/`jog_speed` sono stime, i piedi possono scivolare un po'.
- Trasporto in spalla: una sola posa ferma, in corsa il braccio destro non oscilla. Se sembra rigido si cuociono 2–3 pose (fermo, passo, corsa) con lo stesso strumento e si fondono come la locomozione.

## Piano

1. ~~Decisioni in questo documento.~~
2. ~~Base Quaternius provvisoria importata con il profilo umanoide.~~
3. ~~Script che monta corpo, capelli e barba dall'aspetto, con animazioni.~~ Manca l'equipaggiamento (vestiti negli slot, parti del corpo nascoste).
4. Due vestiti di prova collegati a due `.tres`, provati in `playground/sandbox` (rimandato: questa sessione solo corpo e animazioni).
5. Concept del PG, poi corpi MPFB2.
