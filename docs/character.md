# Personaggio giocante — corpo, aspetto, equipaggiamento

Decisioni prese il 2026-12-08. Valgono per il PG e, più avanti, per gli NPC umani.

## Decisioni

- **Due corpi**: uomo subito, donna in futuro. Tutto (slot, dati, nomi) prevede già i due corpi, anche finché ne esiste uno solo.
- **Personalizzazione solo di testa, capelli, barba e colori**: 3–5 teste predefinite per corpo, colore della pelle, capelli e barba intercambiabili, colore dei capelli. Niente cursori sul viso: dalla camera di gioco (6–14 m) la faccia è alta ~10–20 px. La schermata di creazione usa una camera ravvicinata solo per quel momento (interfaccia: `ui.md`, da scrivere; flusso di gioco: [ARCHITECTURE.md](ARCHITECTURE.md)).
- **Base**: il PG parte in mutande (fanno parte del corpo).
- **I vestiti sono l'aspetto dell'equipaggiamento**: ogni capo è un oggetto con il suo `.tres`, non esiste un "outfit" separato dall'oggetto indossato.
- **Partenza provvisoria con asset CC0 di Quaternius** (Universal Base Characters, Universal Animation Library, Modular Character Outfits – Fantasy) per avere presto una scena funzionante. Lo stile non è il nostro: si sostituisce pezzo per pezzo.
- **Corpi definitivi** (da fare): MPFB2 (MakeHuman per Blender), uomo e donna con lo stesso scheletro e la stessa topologia, proporzioni più massicce e texture dipinta nel nostro stile. Licenza dei modelli esportati da verificare prima di usarlo.
- **Corpo definitivo sullo scheletro dei pacchetti Human** (deciso il 2026-12-09): il limite della base Quaternius è il modello, non le animazioni. Misurato sulla corsa `Run01`: gli angoli di gomito e braccio arrivano uguali all'originale (88–131° contro 85–127°), ma il corpo Quaternius ha avambracci +24% e tibie +18% rispetto al manichino per cui le clip sono fatte, e le mani fanno archi più larghi («si sbraccia»). Il manichino del pacchetto (`Models/HumanM_Model.fbx`, 5.500 facce, in ogni zip) provato nel nostro progetto con le stesse clip si muove come nel video del pacchetto. Quindi il nostro corpo si costruisce **con le proporzioni e lo scheletro del manichino** (ossa `B-…`, comprese `B-handProp.R/.L` per gli oggetti in mano), in Blender dal vivo con l'utente; resta il retarget sul profilo umanoide. Il manichino in sé non va nel gioco (è il segnaposto del pacchetto). Vedi "Cosa prendere dai pacchetti Human".
- **Concept del PG** (fronte, lato, retro, in mutande): dopo la prima scena funzionante.
- **Sagoma quando è coperto** (2026-12-09): dietro alberi, rocce, muri il PG si vede come sagoma azzurra semitrasparente con bordo pieno. `material_overlay` su tutte le mesh del corpo e dell'oggetto in mano (`character_model.gd` → `_add_xray`), shader `game/player/xray_silhouette.gdshader`. Il corpo che copre sé stesso non si colora grazie allo stencil: i materiali del PG (copie dei `BaseMaterial3D`) scrivono 1 dove si vedono e la sagoma non si disegna lì (la sola soglia di profondità non bastava: di profilo il lato lontano sta dietro al braccio di oltre 0,3 m). La soglia `min_gap` (0,3 m) resta per i piedi nel terreno.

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
      ├─ corpo a pezzi body_<regione>: head, torso, upperarm, forearm, hands, pelvis (mutande), thigh, shin, feet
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
- outfit a cui appartiene (vedi sotto) e quindi la rarità.

Un ricolore (stessa mesh, texture diversa) è un outfit nuovo che riusa le mesh di un altro.

Un oggetto senza mesh (es. anello) cambia solo le statistiche.

## Nomi e cartelle

Stessa convenzione di `art/README.md`; per ciò che dipende dal corpo si aggiunge `<corpo>` (`male`/`female`) prima del tipo.

| Cosa | Dove | Esempio |
|---|---|---|
| Corpo | `assets/characters/human/body/` | `char_body_base_male_model_v01.glb` |
| Teste | `assets/characters/human/head/` | `char_head_<nome>_male_model_v01.glb` |
| Capelli, barba | `assets/characters/human/hair/`, `…/beard/` | `char_hair_<nome>_model_v01.glb` |
| Animazioni | `assets/characters/human/animations/` | `char_anim_<set>_v01.glb` |
| Concept dell'outfit | `art/concept/items/wear/<outfit>/` | `wear_outfit_base_concept_v01.png` |
| Vestiti (modello, icona) | `assets/items/wear/<outfit>/` | `wear_tunic_base_male_model_v01.glb`, `wear_tunic_base_icon_v01.png` |
| Dati dei vestiti | `data/items/wear/` | `wear_tunic_base.tres` |
| Codice | `game/player/` (in `game/common/` quando servirà anche agli NPC) | |

## Outfit: capi, nomi e rarità

Decisione del 2026-12-11 (richiesta utente: outfit completi riconoscibili, nomi e materiali coerenti, una rarità per outfit).

- **Outfit** = insieme coerente di capi (uno per slot: testa, torso, mani, gambe, piedi) disegnati insieme, con **un concept unico** (il PG vestito, fronte e retro) e **una rarità**. Ogni capo resta un oggetto a sé: si trova, si indossa e si mescola con capi di altri outfit; ha modello, icona e `.tres` suoi.
- **Id del capo** = `wear_<capo>_<outfit>`: `<capo>` dice cos'è (vocabolario sotto), `<outfit>` a quale outfit appartiene. Il materiale **non** sta nell'id (lo dice l'outfit; nel nome mostrato sì: «Cuffia di lana»). Così `wear_*_base*` trova tutto un outfit e `wear_tunic_*` tutte le tuniche.
- **Id dell'outfit**: una parola inglese che ne dice il carattere (`base` = outfit di partenza), mai la rarità né il materiale nel nome: la rarità può cambiare col bilanciamento.
- **Cartelle per outfit**: concept in `art/concept/items/wear/<outfit>/`, modelli e icone in `assets/items/wear/<outfit>/`, dati in `data/items/wear/` (piatta, i nomi bastano). Un ricolore che riusa le mesh di un altro outfit punta a quei `.glb`.
- **Vocabolario dei capi** (si allarga solo quando serve un tipo davvero diverso): testa `cap`, `hood`, `helmet`; torso `tunic`, `coat`, `mail`; mani `gloves`, `bracers`; gambe `trousers`; piedi `boots`, `shoes`; schiena `cloak`.
- **Rarità**: sistema unico per **tutti gli oggetti**, si fa più avanti (`docs/gameplay.md` → "Da decidere", `TODO.md`). Per i vestiti vale per l'outfit: tutti i suoi capi la condividono. Livelli provvisori `common`, `uncommon`, `rare`, `epic`, `legendary`; l'outfit `base` è `common`.
- Indice di tutti gli outfit con rarità, materiali, capi e stato: `art/catalog.md` → "Outfit". Punti aperti: "Da decidere" qui sotto.

## Come li faremo noi (dopo la base provvisoria)

- **Corpi**: MPFB2 → proporzioni nostre → texture proiettata dal concept del PG e ritoccata.
- **Teste, capelli, barba, elmi**: pipeline attuale (`asset-concept` → TRELLIS.2 → Blender), pezzi rigidi agganciati all'osso della testa.
- **Vestiti**: in Blender. Aderenti: superficie del corpo duplicata, gonfiata e modellata. Larghi (mantello, gonna della tunica): modellati o da TRELLIS.2, poi adattati. Pesi copiati dal corpo (script). Versione donna trasferita da quella uomo con Surface Deform (possibile perché i due corpi hanno la stessa topologia). Dopo il primo riuscito: skill `asset-outfit`.
  - **Metodo dei vestiti (deciso il 2026-12-11)**: TRELLIS.2 usato direttamente come mesh dava interno nero sotto l'orlo (doppia parete), chiazze scure a scalini e orli a denti; i capi ricavati dal corpo si deformano bene ma sono tinta unita. Quindi: mesh pulita dal corpo (`make_wear.py`, pesi come la pelle) premuta sulla parete esterna della scultura TRELLIS ad alta risoluzione, e colore + normali di TRELLIS cotti sopra (`tools/blender/fit_wear.py` + `bake_wear.py`). Passi, parametri e problemi: skill `asset-outfit`.
  - **Tunica `base` v01 approvata** (2026-12-11): metodo sopra, TRELLIS seed 200 (60k tris, tex 2048), `bake_wear.py --lift 1.7`, poi 512 JPEG: 1.730 tris, 152 KB, maniche a tre quarti (polsini a 0,535 m), orlo a 0,743 m, cintura e fibbia dal bake (niente fascia separata). Nasconde `torso`, `upperarm`. Dettagli nel `.txt` accanto al glb.
  - **Braghe `base` v01 approvate** (2026-12-11): stesso metodo, `bake_wear.py --item trousers` (TRELLIS seed 200 con piedi nudi: suola = 0, scultura stretta sui fianchi ×0,69/×0,65, piedi tolti sotto 0,30 m), 1.891 tris, 168 KB. Vita 1,085 m, giù fino alla caviglia (senza stivali non resta il buco dello stinco); sbuffo libero solo nella parte che si vede (0,44–0,76 m), sotto la gonna della tunica e negli stivali al massimo 1,5 e 1,2 cm dalla pelle, così non li bucano. Nascondono `pelvis`, `thigh`, `shin`.
  - **Stivali `base` v01 approvati** (2026-12-11): stesso metodo, `bake_wear.py --item boots` (TRELLIS seed 100, un paio rigido: ogni stivale si sposta intero sulla sua gamba finché il centro del gambale sta sullo stinco, senza deformarlo; suola rimessa a 0,004 m dopo la pressione), gambale fino a 0,47 m sopra le braghe, `--clearance 0.02`, cuoio schiarito ×2 (`--lift 2.0`: TRELLIS lo dava quasi nero), 1.650 tris, 215 KB. Nascondono `feet`.
  - **Fasce e guanti `base` v01 approvati** (2026-12-11, da ricontrollare in gioco): stesso metodo, `bake_wear.py --item gloves --hem 0.745 --clearance 0.006 --lift 2.0` (TRELLIS seed 100, un paio). La scultura si mette per lato sulla mano (scala sul palmo, nocche verso fuori, pollice in avanti) e la fascia, larga e col polso piegato 4 cm sotto il braccio, si centra e si stringe sull'avambraccio sezione per sezione (sennò il bake non la raggiungeva: fascia a tinta unita); la scultura oltre le nocche si toglie (`--hem`). Mesh pulita: avambraccio da 0,53 m (appena sotto l'orlo della manica a 0,535, prima si incrociavano) a nocche 0,735 m, pollice fino alla prima piega coi suoi ossi, pesi delle dita sulla mano. 742 tris, 133 KB. Non nascondono nulla. Da rivedere: cinghia un po' rossastra, punta vicino al pollice.
  - **Cuffia `base` v01 approvata** (2026-12-11): concept rifatto medievale (feltro di lana a spicchi, bottoncino, fascia di cuoio: il primo, a coste, sembrava moderno) con le regole di `asset-outfit` → "0. Concept del capo"; `bake_wear.py --item cap --top 1.77 --hem 1.655 --tilt 8 --lift 1.4` (TRELLIS seed 100): scultura rigida scalata tra cima e orlo, stretta in larghezza e profondità sulla testa appena sopra l'orlo, inclinata di 8° (fronte libera); mesh pulita `build_cap` con l'orlo sullo stesso piano, punte alle tempie riportate sull'orlo. 272 tris (più della testa del corpo da gioco non si può), 97 KB, tutta su `B-head`. Non nasconde nulla.
  - *(Storico)* Tunica segnaposto (2026-12-11, superata: forma e vestibilità ok, ma per l'utente «molto poco dettagliata»; mancano texture e dettagli, metodo da decidere): `tools/blender/make_wear.py -- tunic` sul file del corpo. Busto e maniche = facce del corpo da gioco v04 (torso, braccia, bacino, più collo e polsi abbondanti), decimate e gonfiate di 1,5 cm; orli netti con piani: scollo inclinato (1,56 m al centro, più basso davanti, solo entro 12 cm dal collo: più largo bucava il trapezio) **sopra** il confine torso/testa, così la pelle del collo chiude l'apertura; polsini a 0,60 m dal centro. Sotto la cintura (1,07 m) la gonna fino a metà coscia (0,74 m) è un tubo di 5 anelli sul contorno convesso di bacino e cosce, svasato di 5 cm. Pesi: busto dal corpo; gonna 10% bacino + 90% osso più vicino, poi levigati lungo ogni anello (con 50% di bacino la coscia usciva dal davanti nella corsa; senza levigatura al centro davanti il peso saltava da una coscia all'altra e la gonna si strappava). Cintura = fascia separata (60% bacino, 40% spina). Le facce aggiunte (gonna, cintura) si orientano verso fuori una per una: un ricalcolo su tutto il busto aperto girava facce vicino allo scollo, e in Godot il retro non si disegna. 1.656 triangoli, materiali a tinta unita `wear_tunic_wool` e `wear_belt_leather` (texture: da fare). Nasconde `torso`, `upperarm`, `forearm`. Controllo: render in Blender con il retro nascosto su riposo, due fotogrammi di `Run01_naturale` e `Idle01`, poi screenshot dal sandbox.
  - **Braghe, stivali, fasce e cuffia `base` v01** (2026-12-11, stesso livello di dettaglio della tunica: tinta unita, texture da fare): `make_wear.py -- trousers boots gloves cap` (`build_surface`: facce del corpo tenute per regione, decimate, gonfiate di uno spessore che cambia col punto, orli tagliati con piani, levigatura e distanza minima dalla pelle, `clearance`, perché levigando la pelle bucava il capo). Lo spessore è a strati, dal più interno: braghe (0,8 cm sotto il ginocchio, gonfie fino a 4 cm sopra il ginocchio, dentro gli stivali fino alla caviglia, così a piedi nudi non resta il buco dello stinco) → stivali (gambale a 2,2 cm dalla pelle, piede levigato: il piede è nascosto e le dita sparivano solo così) → gonna e fasce (2,6 cm sopra la manica da 1,5). Fasce e guanti: avambraccio da 0,50 m + dorso e palmo della mano (facce col peso maggiore su `B-hand`), orlo alle nocche; i vertici del guanto pesano solo sulla mano, sennò nel pugno l'orlo si strappava a punte; un solo materiale (col confine tra due materiali per faccia l'orlo usciva frastagliato). Cuffia: calotta sopra un piano inclinato (più alta davanti), levigata, bordo un po' arrotolato, tutto il peso su `B-head` (così `set_wear` la monta come le altre). Nascondono: braghe `pelvis`, `thigh`, `shin`; stivali `feet`; fasce e cuffia nulla (dita e viso restano). Controllati come la tunica, poi nel sandbox (tasto O) con tutti e 5 i capi: restano visibili solo testa e mani.
- **Animazioni**: Universal Animation Library; azioni specifiche (abbattere, picconare) da fonti esterne con retarget o keyframe in Blender. `AnimationTree` con busto e gambe separati per ridurre il numero di animazioni.

## Base provvisoria (fatta il 2026-12-08)

- File in `assets/third_party/quaternius/` (licenza in `LICENSE.txt`), nomi originali: si tolgono in blocco quando arrivano i nostri modelli. Zip originali in `C:\Users\Zzino\Downloads\Game Dev\packs`.
  - `universal_base_characters/`: corpo `superhero_male.glb` (~12.600 tris, pelle "Light"), capigliature `hair_long`, `hair_simple_parted`, `hair_buzzed`, barba `hair_beard`. Dai .gltf originali con `python tools/gltf_to_glb.py <in.gltf> <out.glb> [uri_vecchio=percorso_nuovo …]`: un .glb unico, texture ridotte a 1024 px, riferimenti rotti sistemati.
  - `universal_animation_library/ual1_standard.glb`: 43 animazioni senza root motion, importate come **AnimationLibrary** (Godot toglie il suffisso `_Loop` e le mette in loop: `Idle`, `Walk`, `Jog_Fwd`, `Sprint`…).
  - `quaternius_bone_map.tres`: BoneMap scheletro Quaternius (nomi stile UE) → `SkeletonProfileHumanoid`, usata nel `.import` di ogni .glb (`_subresources` → `PATH:Armature/Skeleton3D` → `retarget/bone_map`). Lo scheletro diventa `%GeneralSkeleton`, le tracce `%GeneralSkeleton:Hips`…
- Codice in `game/player/`:
  - `character_appearance.gd` (`CharacterAppearance`): corpo (`BodyProfile`, vedi "Taratura del corpo"), capelli, barba come scene.
  - `character_model.gd` (`CharacterModel`): istanzia il corpo (ruotato di 180°: i glTF guardano verso +Z), sposta le mesh di capelli e barba sul suo scheletro (si legano alle ossa per nome), crea `hand_r` (`BoneAttachment3D` su `RightHand`) e un `AnimationTree`: `BlendSpace1D` sulla velocità (`idle` 0, `walk` 2,0 m/s, `run` 3,4 m/s, `sync_mode` ciclico; clip del pacchetto Human, vedi "Locomozione" sotto) e due `Blend2` per le dita (apertura secondo lo spessore, poi filtro sulle dita; vedi "Oggetti in mano").
  - `player.gd` passa la velocità orizzontale a `set_move_speed()`. Il sandbox mette l'oggetto in mano con `CharacterModel.hold()`.
- Peso nel gioco (ETC2): corpo ~5 MB, capelli e barba ~2 MB l'uno (ognuno si porta dietro la sua copia della texture dei capelli), animazioni ~0,75 MB.
- Scelto `AnimationTree` + `BlendSpace1D` sulla velocità invece di `AnimationPlayer.play()` per stato: passaggi fluidi fermo/passo/corsa senza scatti, e regge un futuro strato per il busto (colpi d'attrezzo mentre si cammina).
- **Locomozione dal pacchetto Human** (2026-12-09, al posto di `Idle`/`Walk`/`Jog_Fwd` Quaternius): `Idle01`, `Walk01`, `Run01` (versioni a 30 fps di "Human Crafting Animations", senza root motion). Camminata e corsa passano da `tools/blender/naturalize_locomotion.py` (scelte dell'utente guardando la corsa in Blender: braccia che «volavano», gomiti larghi, gambe leggere): oscillazione di braccia e busto ridotta (corsa ~55–80%, camminata ~70–90%), gomiti ruotati verso i fianchi (13° / 8°), bacino più basso (3,5 / 2 cm) con meno rimbalzo e gambe ricalcolate con l'IK sugli stessi appoggi (scarto dei piedi 0). Le azioni `…_naturale` stanno nel .blend del corpo; da lì si esportano in `playground/sandbox/anim_candidates/locomotion/humanpack_{idle01,walk01,run01}.glb` (import: `PATH:Armature/Skeleton3D`, 30 fps) e `tools/godot/bake_locomotion.gd <profilo>` le cuoce in `assets/third_party/human_pack/locomotion_*.tres`, misurando la velocità del piede in appoggio (corpo nuovo: 1,91 e 3,91 m/s). `Run01` è lo stesso movimento in tutti e sei i pacchetti: non ci sono altre corse. Le dita vengono dallo stesso pacchetto (vedi "Oggetti in mano").

## Fermo vivo

(2026-12-11, da approvare nel sandbox) Da fermo, dopo 5–10 s a caso, il personaggio suona una variazione sopra `Idle01` (mai la stessa due volte di fila: l'utente vedeva sempre la stessa), poi torna al fermo; muovendosi o colpendo la variazione sfuma via (0,4 s).
- Clip (pacchetto "Human Crafting Animations", maschili): `idle_break01` = `Idle01_Break01` (3,2 s); `idle_shift02` = `Idle01-Idle02` + 2 giri di `Idle02` + `Idle02-Idle01` in fila (7,0 s). Sorgenti `.glb` in `playground/sandbox/anim_candidates/idle/` (fuori da git), cotte in `assets/third_party/human_pack/idle_*.tres` da `tools/godot/bake_idle.gd`.
- Nell'`AnimationTree`: `OneShot` `fidget` subito dopo la locomozione, con un `Transition` `fidget_pick` che sceglie la clip; il tempo e la scelta li fa `CharacterModel._process`. Scelto al posto di una macchina a stati dentro il punto `idle` del `BlendSpace1D`: la sincronizzazione ciclica di passo e corsa resta com'è e lo schema è lo stesso del colpo.
- Con un oggetto in mano la variazione non muove il braccio destro (`hold()` toglie quelle ossa dal filtro): l'oggetto resta fermo. A due mani la posa in spalla copre comunque il braccio.
- Da fare: girarsi sul posto (`Turn01`), femminile quando ci sarà il corpo.

### Postura: clip come sono

(2026-12-11) Provata e **tolta** una correzione della postura nel gioco (clavicole avanti di 12° e giù di 6°, braccia avanti di 8°, applicata alle clip al caricamento): sul corpo v04, più asciutto, chiudeva troppo braccia e spalle sul corpo (mano sinistra 7 cm più dentro). L'utente giudica giusta la postura delle clip originali vista in Blender: il gioco deve restare uguale a Blender, la naturalezza si cerca nella forma del corpo, non correggendo le clip.

## Oggetti in mano

Due punti si allineano: il **punto di presa dell'oggetto** e quello **della mano**.

- **`Grip` nell'oggetto**: nodo dentro il `.glb`, creato da `tools/blender/finish_model.py --grip <altezza_m>` sull'asse del manico (ricavato dal modello, anche se inclinato), all'altezza del centro del pugno. Assi: +Y lungo il manico verso la testa, +X verso il lato che colpisce. Porta lo spessore del manico (`handle_diameter`, metadato `extras`). Non dipende dal corpo.
- **Manico da 5 cm**: il pugno chiuso stringe 4 cm, a 5 la mano resta appena aperta e il manico non sembra uno stecco. `finish_model.py` stringe il manico se è più spesso (regola in `art/style-guide.md` → "Oggetti da impugnare"). Niente fisica: nei giochi la presa è una posa della mano su manici di spessore standard; dita "fisiche" o IK si usano in VR, qui la mano è grande 5–8 px.
- **Punto di presa della mano**: `CharacterModel.hand_socket`, nello spazio dell'osso `RightHand` (+Y dita, +X dal mignolo all'indice, +Z palmo). Centro del pugno chiuso, +Y lungo la linea mignolo→indice. **Si tara una volta per corpo**: si misurano le articolazioni delle dita nella posa di presa (centro dell'anello che formano) e la linea tra le nocche di indice e mignolo. Per il corpo Quaternius: centro (0; 0,095; 0,025), linea inclinata di 13° verso le dita.
- **Dita**: `CharacterModel.hold(oggetto)` porta le dita della destra tra mano rilassata (quella del fermo `Idle01`) e chiusa in presa (`pose_grip_hands.tres`, dalla posa `ObjectGripHands01` dei pacchetti Human, cotta con `tools/godot/bake_pose.gd`; fino al 2026-12-09 erano `A_TPose` e `Idle` Quaternius) secondo `handle_diameter`: 4 cm = chiusa (`grip_closed_diameter`), 10 cm = aperta (`grip_open_diameter`); un manico più spesso sposta anche l'asse lontano dal palmo. Filtro solo sulle ossa delle dita, il resto del corpo continua ad animarsi. `hold(null)` = mani vuote.
- Cambiando corpo si ritara solo il suo `BodyProfile` (vedi "Taratura del corpo"); oggetti e posa delle dita restano validi (profilo umanoide).

### Seconda mano

- **Slot arma unico** ([gameplay.md](gameplay.md) → Decisioni): un'arma in due parti (spada e scudo) è un oggetto solo; la seconda parte è `ItemData.off_hand_scene` e `CharacterModel.hold_off_hand(nodo)` la aggancia all'osso `LeftHand` (`hand_l`). Con la sinistra occupata le variazioni del fermo non muovono il braccio sinistro.
- **Provvisorio** (2026-12-11, nessuno scudo ancora): il punto `Grip` dello scudo va sull'origine dell'osso, senza taratura. Col primo scudo: punto di presa della sinistra (o dell'avambraccio), posa di trasporto cotta come `carry_two_handed`, colpi dai pacchetti (`Attack1H`, `AttackShield`). Niente parata per ora (`BlockShield01` non serve, [gameplay.md](gameplay.md) → "Slot arma unico").

### Lancia a una mano

Nel sandbox **2 → Spazio / Affonda**. La destra solleva e arretra la lancia v01, poi la distende in avanti all'altezza del petto; la sinistra controbilancia, i piedi restano in appoggio. Massima estensione a 0,40 s, ritorno alla locomozione a 0,84 s. `tools/godot/bake_spear_thrust.gd` cuoce `game/player/spear_thrust.tres` sul Quaternius; le dita mantengono la presa impostata dal `Grip`. Solo animazione, senza danni o hitbox.

### A due mani

- **Lo decide l'oggetto**: se ha anche il punto **`Grip2`** (`finish_model.py --grip2 <altezza_m>`) è a due mani, altrimenti a una. Niente flag nel codice o nei dati.
- **`Grip2`** = mano sinistra, sullo stesso asse e con gli stessi assi di `Grip`. Destrorso: la sinistra sta più in basso (verso il fondo), la destra più in alto; mani a contatto = 10–11 cm tra i due punti (piccone: `Grip` 0,21, `Grip2` 0,10).
- **Mano sinistra = specchio della destra** (serve nelle animazioni d'azione), non serve tararla: le mani del profilo umanoide sono simmetriche in X (misurato sul corpo Quaternius: pugno sinistro identico al destro specchiato). Il palmo sta dall'altro lato del manico: presa da ascia, polsi dallo stesso lato, pollici verso la testa (`MIRROR_X * hand_socket * MIRROR_Z`). Con lo specchio "di lato" il polso sinistro finiva oltre il manico e il braccio non ci arrivava.
- **Mentre si muove lo porta in spalla, con la sola destra** (`BodyProfile.carry_two_handed`): manico su e indietro oltre la spalla destra, testa dietro la spalla; il braccio sinistro resta libero e oscilla con la corsa. Scelta dall'utente tra quattro pose viste dalla camera di gioco (davanti al petto a due mani com'era prima, larga a due mani, in spalla, bassa lungo il fianco): dall'alto e da dietro le pose a due mani davanti al petto nascondono le braccia e il personaggio sembra senza braccia; in spalla l'attrezzo si legge bene. È anche come fanno di solito i giochi: due mani solo quando si colpisce.
- **La posa è un'animazione cotta**, non IK a ogni frame: `tools/godot/bake_carry_two_handed.gd` (comando in testa allo script) mette l'attrezzo di riferimento (piccone v03) nella posa, porta il polso destro sul `Grip` con l'IK (`TwoBoneIK3D` + `CopyTransformModifier3D`) sopra `Idle` e salva le rotazioni di spalla, braccio e mano destri in `<corpo>_carry_two_handed.tres` accanto al profilo, che la riceve. Posa dell'attrezzo e gomito sono costanti nello script; si rilancia per ogni corpo nuovo. Nel BlendTree la posa si sovrappone alla locomozione (Blend2 `carry`) solo sulle ossa che la posa contiene. L'attrezzo sta nella mano destra come quelli a una mano.
- **Colpi a due mani dai pacchetti Human** (2026-12-09, nel gioco sul corpo nuovo; scelta dell'utente: piccone e accetta a due mani, per l'accetta il taglio **laterale** dell'albero):
  - **Clip**: picconata = `Mining - Begin` + ciclo + `Mining - Stop`, dove il ciclo è la **fusione di `Mining01 - Loop Ground` (55%) e `Loop Wall` (45%)**: da solo il ciclo a terra porta la punta a 12 cm dal suolo e il piccone attraversava il masso fino al terreno (segnalato dall'utente), quello a parete la ferma a 1,17 m; fusi, la punta si ferma a 0,58 m, sul bordo alto del masso (alto 0,82 m al centro). Per questo le rocce hanno misura omogenea: scala 0,9–1,1 invece di 0,5–1,5 (`tools/godot/bake_base_draft.gd` e le 40 rocce già in `base.tscn`, riscalate sul posto); taglio = `TreeChopping - Begin` + `TreeChopping02 - Loop` + `TreeChopping - Stop` (la 02 carica sopra la spalla sinistra e spazza verso destra; la 01 scende dall'alto, da tronco a terra). Cotte in `assets/third_party/human_pack/strike_mining.tres` e `strike_chop02.tres` da `tools/godot/bake_work_clip.gd`, che stampa anche `impact_time`, `chain_from`, `chain_at` e il punto d'impatto per `data/items/tools/*.tres`. Inizio e fine sono le parti Begin/Stop, il colpo di fila ripete il solo ciclo. **Rocce ×1,33** (2026-12-09, ×1,5 era troppo, ×1,2 appena piccolo: modello 1,0, collisione raggio 0,66 × altezza 1,06 in `rock.tscn`; `target_offset` del piccone (−0,07; −1,57)); **misure omogenee**: in `deposit.gd` la variazione del modello scende da 0,85–1,15 a 0,97–1,03, resta quella della mappa (0,9–1,1). Il ciclo resta a velocità originale (provato ×1,35: l'utente lo voleva veloce solo a estrarre e riporre; ottavo argomento `velocita_ciclo` di `bake_work_clip.gd`, default 1). **Corsa → colpo più fluido**: il colpo parte mentre il personaggio si gira e si mette in posizione (`_stand_at` non più atteso in `player.gd`) e la dissolvenza d'ingresso passa da 0,18 a 0,25 s (`character_model.gd`). Avvicinamento in 0,2–0,45 s con uscita dolce e gambe che camminano; **distanza tollerante** (fermo se è tra 5 cm più vicino e 12 cm più lontano della distanza cotta, sennò va solo al bordo della fascia); muovendosi mentre ripone l'attrezzo il colpo sfuma subito (`stop_strike`). **Inizio e fine accelerati ×2,5** (richiesta dell'utente, 2026-12-09: tirare fuori e riporre l'attrezzo erano troppo lenti; settimo argomento di `bake_work_clip.gd`, il ciclo resta a velocità originale; ricotta con `… mining_begin "mining_loop_ground~mining_loop_wall~0.45" mining_stop 0 2.5` e `… chop_begin chop_loop02 chop_stop -70 2.5`): primo impatto a 1,16 s (piccone) e 0,95 s (accetta), clip di 2,15 e 2,22 s. Velocità originale: primo impatto a 1,48 s (piccone) e 1,27 s (accetta), contro 1,03 e 0,80 dei colpi cotti a mano.
  - **L'attrezzo sta sull'osso `B-handProp.R`** (`BodyProfile.hand_bone`), non su `RightHand`: le clip animano quell'osso e l'attrezzo scorre di 14 cm nella destra durante il colpo. L'osso non è nel profilo umanoide ma resta nello scheletro e la sua traccia sopravvive al retarget (misurato: sinistra a 0,411 m dalla destra lungo il manico a inizio ciclo, 0,035 m all'impatto, come nel .fbx). Sul corpo nuovo `grip_center` è zero e `grip_tilt_deg` 90: `Grip` +Y lungo +Y dell'osso, lato che colpisce verso le dita.
  - **Convenzione dei pacchetti, opposta alla nostra**: destra in basso (punto dell'osso), sinistra più su che scorre verso la destra. `Grip2` non serve più a queste clip. I loro attrezzi sono lunghi (piccone 1,0 m, ascia 1,3 m), i nostri corti (0,68 e 0,60 m): con la clip originale la sinistra finirebbe sulla testa dell'attrezzo. `tools/blender/fbx_anim_to_glb.py <…> <sinistra_max_m>` accorcia la corsa della sinistra (piccone 0,30, accetta 0,105) e ricalcola il braccio con l'IK; sull'accetta l'IK non arriva di 2,9 cm al massimo (manico molto corto). Misurato sulle clip cotte: sinistra sempre tra fondo e testa del manico, scatti del braccio sinistro entro 14° in 5 ms.
  - **Taglio laterale**: nella presa normale il filo guarda verso le dita (giusto per i colpi dall'alto); nella spazzata arriverebbe di piatto. La cottura gira l'accetta di −70° attorno al manico per tutta la clip (traccia di rotazione dell'osso, sesto argomento di `bake_work_clip.gd`). Il tronco sta davanti a destra: `target_offset` (0,31; −0,73), tarato sul tronco vero dei pini (raggio 0,23 m a 0,4–0,9 m da terra; il filo entra ~3 cm). Il masso: `target_offset` (−0,07; −1,40). Tutti e due verificati con un render su `rock.tscn` e `tree_pine_dead.tscn`.
  - **Posa in spalla**: cotta da `bake_carry_two_handed.gd`, che dal 2026-12-11 porta il punto di presa dallo spazio di `hand_bone` (`B-handProp.R`, 11,8 cm lungo la mano e ruotato di 90°) a quello di `RightHand` prima dell'IK; ricotta così sul corpo v04: presa nello stesso punto di prima, manico 14° più dritto (a 9° dalla posa voluta, come prima, dall'altro lato). Due cotture di fila differiscono di qualche centesimo di grado (l'IK si cattura su un fotogramma del fermo che si muove); le pose `ObjectGripShoulder01/02` dei pacchetti sui nostri attrezzi corti tengono la testa del piccone davanti al viso.
  - Sorgenti `.glb` in `playground/sandbox/anim_candidates/work/` (fuori da git; in una sottocartella perché il sandbox carica ogni `.glb` della cartella come variante del colpo).
  - Da decidere: velocità dei colpi; manici più lunghi (darebbero la corsa piena della sinistra); **lancia** (`AttackPolearm01` è a due mani e sulla nostra lancia la sinistra cade sull'asta, provato in anteprima; decisione dell'utente del 2026-12-09: per ora resta a una mano con l'affondo cotto sul corpo Quaternius, si rivede alle rifiniture). I colpi cotti a mano (`game/player/pickaxe_strike.tres`, `axe_chop.tres`, con i loro script `tools/godot/bake_*.gd`) non sono più collegati agli attrezzi ma **si conservano** (richiesta dell'utente: potrebbero tornare utili).
  - **Colpi di fila** (pulsante tenuto premuto): si ripete il ciclo saltando la sosta nella posa di riposo tra un colpo e l'altro (richiesta dell'utente: i colpi devono legarsi come quelli di prima): riparte poco dopo l'inizio del ciclo (`chain_from` 0,63 s) appena prima che finisca (`chain_at` 1,95 s piccone, 2,07 s accetta), con la dissolvenza di 0,2 s. Un colpo ogni 1,3–1,4 s.

- **Picconata pesante da fermo** (colpo cotto a mano sul corpo Quaternius, sostituito il 2026-12-09 dalle clip dei pacchetti qui sopra; resta come riferimento del metodo): `tools/godot/bake_pickaxe_strike.gd` cuoce entrambe le prese del piccone v03 e gli appoggi dei piedi del corpo Quaternius. Il personaggio piega le ginocchia, solleva l'attrezzo e sposta il peso in avanti. La discesa accelera per 0,19 s: all'impatto (1,03 s) la punta si ferma sulla roccia, mentre bacino e busto continuano ad abbassarsi. Poi il personaggio sfila il piccone e torna in spalla (1,85 s). Nessuna IK a runtime. Nel sandbox: F6 e **Spazio** oppure **Piccona** dalla posizione iniziale.

  Riferimento: [Human Villager Animations, picconate a due mani nei primi secondi](https://www.youtube.com/watch?v=FRBARSrCrmY&t=3s). In carica il bacino arretra, la schiena si inarca e le mani salgono sopra la spalla destra. Il colpo resta obliquo fino alla roccia: il bacino anticipa il torace di 75 ms, la schiena si piega in avanti e il collo compensa la torsione. I piedi restano piantati. In cottura il piano del gomito guida anche la torsione delle braccia per evitare scatti nel passaggio sopra la testa.

  Il colpo parte e finisce nella posa di trasporto del profilo: la sinistra apre le dita, raggiunge `Grip2` e chiude la presa prima della discesa; dopo un piccolo rimbalzo della punta, lascia il manico mentre la destra riporta il piccone in spalla. La discesa è cotta con più campioni per mantenere la presa anche tra due chiavi.

  Taratura sul Quaternius: il riferimento dei gomiti è basso e laterale; puntandolo indietro il braccio sinistro scattava a circa 0,90 s pur mantenendo la presa. Nella discesa le mani descrivono un arco davanti al petto e il bacino arretra per lasciare spazio agli avambracci.

- **Taglio laterale con l'accetta** (cotto a mano sul corpo Quaternius, sostituito come sopra): `tools/godot/bake_axe_chop.gd` cuoce `game/player/axe_chop.tres` con l'accetta v01 (a due mani, `Grip` 0,21 / `Grip2` 0,10) sul corpo Quaternius, stesso metodo della picconata (IK solo in cottura, piedi in appoggio, partenza e arrivo nella posa in spalla). La sinistra prende il manico (0,30 s), l'accetta carica in orizzontale dietro il fianco destro con busto e bacino ruotati (0,60 s), spazza davanti al petto e il filo entra 2 cm nel tronco a 1 m da terra (impatto a 0,80 s, discesa 0,17 s); il busto prosegue, poi l'accetta si sfila e torna in spalla (1,55 s). Nel sandbox: **3 → Spazio / Taglia**; con l'accetta in mano la roccia di prova lascia il posto a un tronco (`PracticeTrunk`, raggio 15 cm, stessa posizione di `TRUNK_CENTER` nello script).
- **Colpi di fila** (2026-12-09): con il pulsante tenuto premuto accetta e piccone non tornano in spalla tra un colpo e l'altro. Due copie della clip in un `AnimationNodeTransition` (dissolvenza 0,2 s); quella nuova parte da metà clip con la timeline personalizzata (`start_offset`), perché un `TimeSeek` fa chiudere il `OneShot`. Il `Transition` va messo sullo stato "0" all'avvio, altrimenti il colpo non suona. Punti di raccordo in `data/items/tools/*.tres` (`chain_from`, `chain_at`), dettagli in [gameplay.md](gameplay.md).

  Riferimento: [Human Villager Animations, taglio degli alberi a 0:07–0:09](https://www.youtube.com/watch?v=FRBARSrCrmY&t=7s). Differenze volute: i piedi restano nell'appoggio di `Idle` (nel video gambe larghe e molto piegate), un colpo solo invece del ciclo continuo.

  Taratura: gomito destro basso, fuori e indietro; il sinistro basso e **davanti** (attraversa il petto: con lo stesso riferimento del destro entrava 7 cm nel torace). La cottura fallisce se la lama non sta sul lato +X del `Grip`, se un gomito si allinea alla linea spalla–polso (< 25°) o se la presa scarta più di 12 mm. Misurato nell'`AnimationTree` a passi di 1 ms: pugno sinistro entro 1 mm dal `Grip2` tra presa e rilascio, nessuno scatto di braccia o mani oltre 5,4° in 5 ms.

- **Animazioni dai pacchetti comprati** (2026-12-09): i sei pacchetti "Human …" stanno in `HUMAN PACK/` (zip, fuori da git). Sono .fbx senza mesh, scheletro con ossa `B-hips`, `B-upperArm.R`…: `tools/blender/fbx_anim_to_glb.py` li converte in .glb (con una mesh minima per avere lo skin), che si importa come AnimationLibrary col retarget di `assets/characters/human/animations/humanpack_bone_map.tres`. Nel `.import` il percorso dello scheletro dipende dal pacchetto: `PATH:Armature/Skeleton3D` e `animation/fps=30` per Crafting, Melee…; `PATH:Rig/Skeleton3D` e `animation/fps=25` per Basic Motions. Primo uso: raccolta da terra ([gameplay.md](gameplay.md) → "Raccolta a mano"). Per specchiare una clip sul profilo umanoide: scambiare le tracce Left/Right, quaternioni (x, −y, −z, w), posizioni (−x, y, z). Una clip a tutto corpo suonata nel `OneShot` del colpo sposta anche il braccio che porta l'attrezzo: togliere le tracce di quel braccio.

- **Animazioni generate con HY-Motion (in prova)**: movimento da testo in locale, workflow `comfy/workflows/hymotion_t2m.json` (HY-Motion 1.0 Lite + Qwen3-8B 4 bit, pacchetto ComfyUI-HY-Motion1). Licenza Tencent Hunyuan Community: **non vale in UE, Regno Unito e Corea del Sud, anche per le animazioni generate** → solo prove, niente nel gioco finché non si decide. Esce un `.npz` (scheletro SMPL, 22 ossa, 30 fps, senza dita né attrezzo); `tools/blender/hymotion_npz_to_glb.py` lo trasforma in `.glb` (bacino sul posto, piedi a terra; quarto argomento opzionale = durata in secondi, accelera il movimento in modo uniforme: le candidate della picconata sono a 1,85 s come l'attuale), che si importa come AnimationLibrary col retarget di `assets/characters/human/animations/hymotion_bone_map.tres`. Le candidate vanno in `playground/sandbox/anim_candidates/` (fuori da git) e si scelgono nel sandbox dal menu sopra «Piccona» o col tasto **V**; il colpo agisce solo sulle ossa della clip, così le dita restano chiuse sul manico. Prima prova (picconata, 3 s): gesto leggibile e piedi fermi, ma la sinistra non è vincolata al `Grip2` e la clip parte e finisce lontano dalla posa di trasporto.

  **Presa a due mani sulle candidate**: `tools/godot/bake_left_grip.gd <clip_in> <clip_out.tres>` ricuoce una candidata con il polso sinistro sul `Grip2` (IK solo in cottura, dita chiuse) e salva `<nome>_presa.tres` in `anim_candidates/`; il menu del sandbox elenca anche i `.tres`. Misurato nell'`AnimationTree` sulla S2: pugno sinistro entro 1 mm dal `Grip2` fuori dalle dissolvenze del colpo. Mancano ancora: presa e rilascio (la sinistra è vincolata per tutta la clip), raccordo alla posa in spalla, manico orientato sul gesto (oggi pende dal solo polso destro e il colpo finisce a terra tra i piedi, non sulla roccia), piedi larghi 65 cm che scivolano nel raccordo. Decisione dell'utente (2026-12-09): HY-Motion si usa quando serve per lavorare sulle animazioni; la nota sulla licenza resta da sciogliere prima di pubblicare.

  **Pulizia (2026-12-09)**: nel menu del sandbox restano solo il colpo attuale e `pickaxe_strike_hymotion_s2_presa.tres`; S1 (glb e presa) e il glb grezzo della S2 sono stati tolti (nel Cestino). Per ricuocere la S2 con `bake_left_grip.gd` serve rigenerare o recuperare `pickaxe_strike_hymotion_s2.glb`.

## Cosa prendere dai pacchetti Human

Inventario del 2026-12-09 (rig maschile; quasi tutto esiste anche femminile). Obiettivo dell'utente: usare tutto il possibile da questi pacchetti perché il personaggio si muova in modo naturale. Ogni clip ha anche le versioni [RM] con root motion, che dichiarano la velocità.

| Serve per | Clip | Pacchetto |
|---|---|---|
| Fermo, camminata, corsa (nel gioco) | `Idle01`, `Walk01`, `Run01` | Basic Motions |
| Varianti da fermo, girarsi sul posto, scatto, schivata | `Idle02` + transizioni, `Idle01_Break01`, `Turn01`, `Sprint01`, `Roll01`, `Dodge01` | Basic Motions, Crafting, Melee |
| Raccolta da terra (nel gioco) e da cespuglio | `Loot01`, `PickUpObject01`, `Gathering01–03` | Crafting |
| Minare (**nel gioco**, a due mani) | `Mining01` (a terra e a parete, fusi), `MiningOneHand01` | Crafting |
| Tagliare alberi (**nel gioco**: la 02, taglio laterale) | `TreeChopping01–02` | Crafting |
| Costruire e riparare | `HammeringGround/Table/Wall/Anvil01` | Crafting |
| Portare carichi (tronchi, casse) | `Carry01` (prendi, fermo, posa) | Crafting |
| Riporre e sfoderare attrezzi e armi | `Sheathe/UnsheatheBack01`, `…Hips01` | Crafting, Melee, Archer |
| Lancia e armi inastate (al posto dell'affondo cotto a mano) | `AttackPolearm01–04`, `CombatIdlePolearm01`, `ParryPolearm01` | Melee |
| Armi a una e due mani, scudo, pugni | `Attack1H01–05`, `Attack2H01–04`, `AttackShield`, `BlockShield01`, `AttackPunch/Kick` | Melee |
| Arco, trappole | `BowShot01`, `BowIdle`, `SetTrap01–02` | Archer |
| Lanciare lancia, ascia, sassi | `ThrowSpear01–02`, `ThrowWeapon01–04`, `ThrowBigRock01` | Throwing |
| Colpi subiti e morte | `Damage01`, `CombatDamage01–02`, `Death01–02`, `CombatDeath01–06`, `Knockdown01`, `Stun01`, `IdleWounded01` | tutti |
| Sopravvivenza al campo | `Eat01`, `Drink01`, `SitGround/Low/Medium/High01`, `SleepGround01`, `Opening01` | Basic Motions |
| Più avanti: pesca, orto, pelli, nuoto, scale, accovacciato, animali | `Fishing…`, `Seeding`, `Watering`, `FarmingWithPlow`, `Skinning…`, `Swim…`, `ClimbLadder…`, `Crouch…`, `Pet…` | Crafting, Basic Motions |
| NPC e socialità | `Talk01–03`, `HandWave`, `Cheer`, `Angry`… | Basic Motions |

Nei pacchetti ci sono anche modelli di riferimento per le prese (`Models/Weapons`, `Models/Props`, `Models/Scenario`): mostrano come l'autore orienta l'oggetto sull'osso `B-handProp`. I nostri attrezzi dovranno seguire la stessa convenzione perché le clip di lavoro tornino senza IK.

## Cottura delle animazioni: ricette e comando unico

(2026-12-11) Le ricette di tutte le clip cotte del personaggio stanno in `tools/animations.json`: per ogni `.glb` sorgente lo zip e il `.fbx` del pacchetto (con `sinistra_max_m` per le clip a due mani), per ogni cottura script, valori con nome (fusione, rotazione, velocità…), file d'uscita e se dipende dal corpo. `tools/godot/bake_all.gd` (comando in testa) le rifà tutte o solo quelle nominate: rigenera dal `.fbx` le sorgenti che mancano (Blender headless + import), lancia gli script di cottura di sempre con quei valori, stampa le misure e tiene l'uid dei `.tres`. La cottura in sé non cambia: verificato che rifà le clip approvate identiche byte per byte, anche ricotte da sorgenti rigenerate (picconata, taglio, fermo, dita).
- **Eccezioni**: camminata, corsa e fermo `Idle01` vengono dalle azioni `…_naturale` del `.blend` del corpo (vedi "Locomozione dal pacchetto Human") e non si rigenerano dal `.fbx`; la raccolta rigenerata dal `.fbx` differisce di 0,36° al massimo dall'approvata (`.glb` fatti con una versione precedente del convertitore): si tengono i `.glb` originali; la posa in spalla non torna identica byte per byte (qualche centesimo di grado, vedi "Posa in spalla").
- I colpi cotti a mano sul corpo Quaternius (`bake_pickaxe_strike`, `bake_axe_chop`, `bake_spear_thrust`, `bake_left_grip`) restano fuori dall'elenco.

## Taratura del corpo

Ogni corpo ha un **`BodyProfile`** (`game/player/body_profile.gd`), un `.tres` accanto al suo modello (Quaternius: `assets/third_party/quaternius/universal_base_characters/superhero_male_profile.tres`). L'aspetto (`CharacterAppearance.body`) punta al profilo, non al `.glb`. È l'unico posto con numeri che dipendono dal corpo; le regole che li usano stanno in `CharacterModel`, la spiegazione qui.

| Campo | Cosa | Quaternius |
|---|---|---|
| `scene` | modello del corpo (retarget sul profilo umanoide) | `superhero_male.glb` |
| `walk_speed`, `jog_speed` | m/s a cui camminata e corsa non scivolano (`tools/godot/bake_locomotion.gd` li misura) | corpo nuovo 1,9 / 3,9 (Quaternius, non più usato: predefiniti) |
| `hand_bone` | osso a cui si aggancia l'oggetto in mano | `RightHand`; corpo nuovo: `B-handProp.R` (allora `grip_center` zero, `grip_tilt_deg` 90) |
| `grip_center`, `grip_tilt_deg` | centro del pugno e inclinazione della linea mignolo→indice, spazio dell'osso `RightHand` | (0; 0,095; 0,025), 13° |
| `grip_closed_diameter`, `grip_open_diameter` | manico stretto dal pugno chiuso / per cui la mano resta aperta | 0,04 / 0,10 m |
| `carry_two_handed` | come porta gli oggetti a due mani mentre si muove (in spalla), cotta da `tools/godot/bake_carry_two_handed.gd` | `superhero_male_carry_two_handed.tres` |

## Da sistemare

- Da fermo l'attrezzo sta in orizzontale in avanti: la posa `Idle` di Quaternius tiene i pugni girati (da ricontrollare col nuovo `Idle01` del pacchetto Human). Serve una posa/animazione "fermo con attrezzo" (almeno per il braccio destro).
- Trasporto in spalla: una sola posa ferma, in corsa il braccio destro non oscilla. Se sembra rigido si cuociono 2–3 pose (fermo, passo, corsa) con lo stesso strumento e si fondono come la locomozione.

## Da decidere

- **Outfit** (vedi "Outfit: capi, nomi e rarità"): bonus per l'outfit completo (sì/no, quale); se serve un `.tres` dell'outfit (elenco dei capi, rarità, bonus) o bastano i capi; come mostrare nello Zaino a quale outfit appartiene un capo.
- **Rarità dei vestiti**: si decide col sistema di rarità di tutti gli oggetti (`docs/gameplay.md` → "Da decidere"); qui resta da capire se salendo di rarità cambiano anche i materiali e il dettaglio dei capi (style guide).

## Piano

**Outfit: rifinitura per realismo e coesione** (roadmap decisa con l'utente il 2026-12-11, dopo l'outfit `base` v01; in ordine di resa per costo, tutto leggero per il mobile):
1. **Ombre di contatto cotte** — *fatto, v02 approvati il 2026-12-11*: `tools/blender/shade_outfit.py` (skill `asset-outfit` → passo 8) cuoce l'AO del PG vestito tutto insieme, divisa in ombra del capo su sé stesso (forte) e ombra degli altri capi (leggera, perché i capi si indossano anche da soli). L'AO va in una texture ORM (R occlusione, G ruvidità) che Godot applica solo alla luce ambiente: scelta dell'utente dopo la prova A/B contro l'AO moltiplicata nel colore (di giorno uguale, in pieno sole sembrava dipinta). Più sporcizia che cresce verso terra, nel colore. Costo: una texture 512 in più per capo.
2. **Passata di colore sull'outfit intero** — *fatto, v02 approvati il 2026-12-11*: stesso script, ricolore per materiale verso tinte comuni decise con l'utente (`PALETTES["base"]`, albedo sRGB): lana verde h82 s0,22 v0,30, lana grezza beige h36 s0,22 v0,52, feltro h32 s0,14 v0,38, un solo cuoio bruno h20 s0,52 v0,34 (prima tunica più gialla, braghe bianco-rosate, cuoi più arancio e diversi tra loro).
3. **Materiale per stoffa e cuoio**: ruvidità diversa (cuoio un po' lucido sui bordi consumati, lana opaca) e un filo di luce radente sulla stoffa (`Rim` di `StandardMaterial3D`). La ruvidità va nel canale G della texture ORM dei v02 (oggi costante 0,9), con le stesse maschere dei materiali di `shade_outfit.py`.
4. **Pezzi che cambiano la sagoma** (dalla camera alta il PG si legge dalla sagoma, e i capi aderenti la lasciano uguale al corpo): per l'outfit `base` collo di pelliccia o sciarpa sulle spalle e borsa alla cintura. Pezzi rigidi su un osso, poche centinaia di triangoli; concept e modello come la cuffia.
5. **Movimento secondario**: gonna della tunica e code delle cinghie con 2–4 ossa a molla (`SpringBoneSimulator3D`), niente simulazione di stoffa. Più lavoro: dopo.
6. **Il resto del personaggio**: texture della pelle, capelli e barba (vedi sotto, "Da fare" del corpo nuovo): per la coesione conta più di ogni ritocco ai vestiti.

**Corpo nuovo (dal 2026-12-09), in ordine:**
1. ~~Prova del manichino del pacchetto con le nostre clip~~ (fatta: si muove come nel video; file di prova in `playground/sandbox/anim_candidates/locomotion/humanpack_mannequin*`).
2. Corpo nostro in Blender dal vivo: proporzioni e scheletro del manichino, stile del progetto, diviso in parti per i vestiti.
   - La mesh del manichino non si usa (bambola snodata in 13 pezzi rigidi, testa senza viso): solo il suo scheletro. La pelle è un corpo **MPFB2** (estensione Blender 2.0.18, installata il 2026-12-09) creato con `HumanService.create_human(detailed_helpers=True, …)` — senza gli helper dettagliati il rig `game_engine` resta nelle posizioni predefinite, 0,8 m sotto il corpo — e rig `game_engine` con pesi.
   - `tools/blender/fit_body_to_humanpack.py` → `fit("char_body_mpfb", "char_body_base_male")`: mette ogni giuntura del corpo su quella del manichino (braccia da A a T, busto ×1,07, mani e piedi grandi come quelli del manichino), congela la posa, toglie la geometria di servizio e passa i pesi alle ossa `B-…`. ~~Prima passata fatta~~: 26.756 triangoli (da ridurre a 5–10 mila), la corsa `Run01` gira senza retarget.
   - File (fuori da git): `art/blender/characters/char_body_base_male_v01.blend` (corpo legato + scheletro + `Run01`) e `…_v01_mpfb_grezzo.blend` (corpo MPFB prima dell'adattamento: la forma — muscoli, peso, età — si cambia lì dal pannello MPFB, poi si rilancia `fit`).
   - **Nel gioco dal 2026-12-09** (prima versione, da rifinire): `assets/characters/human/body/char_body_base_male_model_v01.glb` (9.800 triangoli col Decimate, due materiali a tinta unita: pelle e mutande) + `char_body_base_male_profile.tres` (`walk_speed` 1,9, `jog_speed` 3,9, `grip_center` = posizione dell'osso `B-handProp.R` rispetto a `RightHand`: (0,006; 0,115; 0,03)) + posa in spalla ricotta. `player.tscn` usa questo profilo, senza capelli e barba (quelli Quaternius non combaciano con la testa nuova); `player.speed` 3,9 m/s.
   - **Forma v02, più massiccia** (2026-12-11, approvata dall'utente in Blender, da vedere nel sandbox): `char_body_base_male_model_v02.glb` (9.800 triangoli), il profilo punta a questo; il v01 resta accanto. Altezza e giunture invariate, quindi locomozione, colpi e posa in spalla non si ricuociono. Valori MPFB: `muscle` 1,0, `weight` 0,75, più i target di dettaglio `torso-muscle-dorsi-incr` 0,6, `torso-muscle-pectoral-incr` 0,5, `torso-vshape-incr` 0,4, `torso-scale-depth-incr` 0,3, `neck-scale-horiz-incr` 0,6, `neck-scale-depth-incr` 0,5, e per lato `upperarm-muscle-incr` 0,7, `upperarm-shoulder-muscle-incr` 0,7, `lowerarm-muscle-incr` 0,6, `upperleg-muscle-incr` 0,5, `lowerleg-muscle-incr` 0,5 (caricati con `TargetService.load_target`; solo target di volume, mai di lunghezza). Controllato in Blender su `Run01_naturale` e `Idle01` (braccia fuori dal busto) e nel sandbox su fermo e picconata. File (fuori da git): `…_v02_mpfb_grezzo.blend` (corpo MPFB con la forma, prima di `fit`; contiene solo gli oggetti, senza scena: si usa con Append di `char_body_mpfb` e `char_body_mpfb.rig` nel file del corpo) e `char_body_base_male_v02.blend` (copia del file di lavoro: v01 e v02 legati, versione da gioco nella collezione `forma_v02`, clip).
   - **Forma v03** (2026-12-11, da approvare con F5): l'utente vedeva le spalle «troppo impostate, indietro e larghe». Confronto nella posa di `Idle01` tra corpo v01 e v02: la posa è la stessa, la causa è soprattutto la **postura delle clip** (clavicole indietro e in su, braccia dietro il busto), in parte la forma. Nella forma: `torso-vshape-incr` 0, `torso-muscle-dorsi-incr` 0,25, `torso-muscle-pectoral-incr` 0,4, `upperarm-shoulder-muscle-incr` 0,3; il resto come v02. File `…_v03_mpfb_grezzo.blend` e `char_body_base_male_v03.blend` (il suo `.glb` non è mai entrato in git: sostituito dal v04). La correzione della postura provata insieme è stata tolta: vedi "Postura: clip come sono".
   - **Forma v04** (2026-12-11, nel gioco, da approvare con F5): l'utente vedeva il tricipite «innaturale e troppo grosso» nella corsa. Misurato a metà omero, a braccia in T: v01 11 cm avanti-dietro, v03 15 cm (quasi tutto sul retro), v04 13 cm. Per lato `upperarm-muscle-incr` 0,2 e `upperarm-scale-depth-decr` 0,5; il resto come v03. `char_body_base_male_model_v04.glb`, file `…_v04_mpfb_grezzo.blend`.
   - **Corpo in parti, v05** (2026-12-11, per i vestiti; forma identica al v04): `tools/blender/split_body.py` divide il corpo da gioco in 9 mesh `body_<regione>` sullo stesso scheletro — `head` (con collo), `torso` (con clavicole), `pelvis` (mutande), `upperarm`, `forearm`, `hands`, `thigh`, `shin`, `feet`, destra e sinistra nello stesso oggetto. Ogni faccia va alla regione dell'osso con più peso (tagli sulle articolazioni, a zig-zag di qualche cm per la decimazione: gli orli dei vestiti devono scendere oltre il taglio); le mutande stanno tutte nel bacino. Le normali dei bordi vengono dal corpo intero (misurato sul `.glb`: 357 vertici di bordo, scarto massimo 0,03°), quindi il corpo nudo non mostra cuciture. Triangoli: testa 1.983, mani 2.013, piedi 1.590, torso 1.237, il resto 490–744. `char_body_base_male_model_v05.glb`, il profilo punta a questo; clip e posa in spalla non cambiano (stesso scheletro). `body_to_game.py` ora esporta già diviso. I vestiti nascondono le parti che coprono (vedi "Com'è fatto il personaggio").
   - **Dal corpo adattato a quello da gioco**: `tools/blender/body_to_game.py` → `build("v03", "v04", {target: peso})` fa tutto il giro in Blender dal vivo (forma, `fit`, copia da gioco, export); a mano restano `.glb.import` e profilo. Cosa fa: copia del corpo, `Decimate` a 9.800 triangoli applicato prima dell'`Armature`, materiali `char_skin` e `char_underwear` (le mutande si riprendono dal modello precedente: faccia più vicina), export glTF di `Armature` + mesh senza animazioni; il `.glb.import` è quello del v01 senza la riga `uid`.
   - ~~Dita e colpi di piccone e accetta dai pacchetti~~ (fatti il 2026-12-09, vedi "Colpi a due mani dai pacchetti Human"; da approvare nel sandbox).
   - Da fare: lancia (decidere una o due mani), pelle e texture nel nostro stile, occhi, capelli/barba, ~~divisione in parti~~ (v05), peso dell'oggetto in mano (mescola graduale per braccio, vedi sotto). Licenza dei modelli MPFB esportati ancora da verificare.
   - **Peso dell'oggetto in mano** (idea dell'utente, da fare quando si rifà la posa in spalla): la mescola `carry` diventa graduale e per braccio — 0 = il braccio oscilla libero, 1 = fermo nella posa di trasporto — col valore preso dall'oggetto (basso per un coltello, medio per la lancia, alto per il piccone). Per i carichi pesanti (tronchi, casse) le clip a corpo intero `Carry01`.
3. Agganci: mani su `B-handProp.R/.L`, schiena e fianchi per gli attrezzi riposti; convenzione di presa degli attrezzi uguale a quella dei modelli del pacchetto.
4. `BodyProfile` del corpo nuovo, poi clip di lavoro e combattimento dall'inventario qui sopra al posto di quelle cotte a mano.

1. ~~Decisioni in questo documento.~~
2. ~~Base Quaternius provvisoria importata con il profilo umanoide.~~
3. ~~Script che monta corpo, capelli e barba dall'aspetto, con animazioni.~~ Manca l'equipaggiamento (vestiti negli slot, parti del corpo nascoste).
4. Due vestiti di prova collegati a due `.tres`, provati in `playground/sandbox` (rimandato: questa sessione solo corpo e animazioni).
5. Concept del PG, poi corpi MPFB2.
