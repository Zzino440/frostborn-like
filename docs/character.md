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

- File in `assets/third_party/quaternius/` (licenza in `LICENSE.txt`), nomi originali: si tolgono in blocco quando arrivano i nostri modelli.
  - `universal_base_characters/`: corpo `superhero_male.glb` (~12.600 tris, pelle "Light"), capigliature `hair_long`, `hair_simple_parted`, `hair_buzzed`, barba `hair_beard`. Dai .gltf originali con `python tools/gltf_to_glb.py <in.gltf> <out.glb> [uri_vecchio=percorso_nuovo …]`: un .glb unico, texture ridotte a 1024 px, riferimenti rotti sistemati.
  - `universal_animation_library/ual1_standard.glb`: 43 animazioni senza root motion, importate come **AnimationLibrary** (Godot toglie il suffisso `_Loop` e le mette in loop: `Idle`, `Walk`, `Jog_Fwd`, `Sprint`…).
  - `quaternius_bone_map.tres`: BoneMap scheletro Quaternius (nomi stile UE) → `SkeletonProfileHumanoid`, usata nel `.import` di ogni .glb (`_subresources` → `PATH:Armature/Skeleton3D` → `retarget/bone_map`). Lo scheletro diventa `%GeneralSkeleton`, le tracce `%GeneralSkeleton:Hips`…
- Codice in `game/player/`:
  - `character_appearance.gd` (`CharacterAppearance`): corpo, capelli, barba come scene.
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
- Cambiando corpo si ritarano solo `hand_socket`, `two_hand_carry` ed `elbow_pole_l`; oggetti e posa delle dita restano validi (profilo umanoide).

### A due mani

- **Lo decide l'oggetto**: se ha anche il punto **`Grip2`** (`finish_model.py --grip2 <altezza_m>`) è a due mani, altrimenti a una. Niente flag nel codice o nei dati.
- **`Grip2`** = mano sinistra, sullo stesso asse e con gli stessi assi di `Grip`. Destrorso: la sinistra sta più in basso (verso il fondo), la destra più in alto; mani a contatto = 10–11 cm tra i due punti (piccone: `Grip` 0,21, `Grip2` 0,10).
- **Mano sinistra = specchio della destra**, non serve tararla: le mani del profilo umanoide sono simmetriche in X (misurato sul corpo Quaternius: pugno sinistro identico al destro specchiato). Il palmo sta dall'altro lato del manico: presa da ascia, polsi dallo stesso lato, pollici verso la testa (`MIRROR_X * hand_socket * MIRROR_Z`). Con lo specchio "di lato" il polso sinistro finiva oltre il manico e il braccio non ci arrivava.
- **Posa di trasporto** (`CharacterModel.two_hand_carry`), finché non ci sono animazioni a due mani: l'oggetto sta davanti alla pancia, di traverso (fondo in basso a sinistra, testa in alto a destra) e segue l'osso `Chest`; le due braccia lo prendono con l'IK. Le animazioni di locomozione muovono gambe e busto, le braccia restano sul manico. Servono le due braccia in IK perché nelle animazioni a una mano la destra sta sul fianco e la sinistra non arriva al manico.
- **IK** (modificatori di Godot 4.6+, in quest'ordine sotto lo scheletro, spenti con gli oggetti a una mano): `ModifierBoneTarget3D` sul petto (come un `BoneAttachment3D` ma aggiornato dentro i modificatori, niente ritardo di un frame) → per braccio `TwoBoneIK3D` (spalla-gomito-polso sul punto, gomito verso `elbow_pole_l`, il destro specchiato) → `CopyTransformModifier3D` (ruota la mano come il punto). Verificato: polsi a 0 cm e 0° dal bersaglio.
- **Con le animazioni d'azione** (picconare, colpire a due mani), quando ci saranno: l'oggetto torna sulla mano destra (la posa la dà l'animazione) e resta in IK solo il braccio sinistro, sul `Grip2` seguito con un `ModifierBoneTarget3D` sulla mano destra. Stessi pezzi, cambia solo a cosa è agganciato l'oggetto.

## Da sistemare

- Da fermo l'attrezzo sta in orizzontale in avanti: la posa `Idle` di Quaternius tiene i pugni girati. Serve una posa/animazione "fermo con attrezzo" (almeno per il braccio destro).
- Velocità dei passi: `walk_speed`/`jog_speed` sono stime, i piedi possono scivolare un po'.
- Posa a due mani: tarata a occhio sul corpo Quaternius (`two_hand_carry`), le mani stanno un po' basse (sotto l'ombelico); da rivedere col corpo definitivo o sostituire con un'animazione "fermo/corsa con attrezzo a due mani".

## Piano

1. ~~Decisioni in questo documento.~~
2. ~~Base Quaternius provvisoria importata con il profilo umanoide.~~
3. ~~Script che monta corpo, capelli e barba dall'aspetto, con animazioni.~~ Manca l'equipaggiamento (vestiti negli slot, parti del corpo nascoste).
4. Due vestiti di prova collegati a due `.tres`, provati in `playground/sandbox` (rimandato: questa sessione solo corpo e animazioni).
5. Concept del PG, poi corpi MPFB2.
