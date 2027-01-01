---
name: asset-creature
description: Porta una creatura nemica (lupo, orso, draugr…) dal concept al gioco - concept di 3/4 di profilo, modello Meshy low poly con scheletro e animazioni (fatto dall'utente o via MCP, con ok sui crediti), texture alleggerite senza Blender, scala all'import, clip in più cotte in Godot (attacco), revisione e approvazione, poi dati EnemyData, scena del nemico, bottino e prova headless. Usala quando l'utente dice "facciamo l'orso", "nuovo nemico", "nuovo mostro", "creatura", "fai il 3D del lupo/orso", "aggiungi un nemico", "animazione d'attacco del mostro", anche senza nominare la skill. Per gli oggetti rigidi usa asset-3d, per i vestiti asset-outfit.
---

# asset-creature

Primo giro fatto col lupo (2026-12-15/16): `assets/creatures/wolf/`, `data/enemies/enemy_wolf.tres`,
`game/world/enemies/wolf.tscn`. Sistema dei nemici e regole: `docs/gameplay.md` → «Primo mostro: lupo e pressione».
Id: `creature_<nome>` (prefisso `creature`, cartella `creatures/<nome>`, vedi `asset-concept`).

## 1. Concept
- Skill `asset-concept` con prefisso `creature`: animale di **3/4 di profilo**, **4 zampe separate e visibili**
  (o braccia staccate dal corpo per i bipedi), bocca chiusa, niente sangue né ferite. Serve al 3D col rig.
- Tagli rossi o sangue rimasti: `asset-edit` per toglierli (il lupo v01 è un edit di cand3). Approva con `asset-approve`.

## 2. Modello, scheletro e animazioni (Meshy)
- Chiedi sempre all'utente prima di spendere crediti (memoria «Meshy crediti»). Col lupo lo ha fatto **l'utente nella
  web app**: smart topology low poly + texture dal concept, rig quadrupede, animazioni della serie dell'animale.
  Via MCP la strada è: `image_to_3d` (smart topology, `target_polycount` ~8–10k) → `check_rigging` → `rig_model` →
  `animate_model` con le azioni quadrupedi di `list_animations` (mai `text_to_motion` per un quadrupede).
- Clip da avere: fermo, camminata, corsa, morte (meglio se finisce sdraiato: diventa la posa del cadavere); verso o
  allerta facoltativi. Attacco: di solito manca, si cuoce al passo 4.
- Sorgente scaricata: in locale `art/blender/creatures/<nome>/<id>_base_model_v01_meshy_source.glb` (fuori da git).

## 3. Finitura, scala, revisione
1. Texture: `python tools/glb_textures.py <sorgente.glb> assets/creatures/<nome>/<id>_base_model_v01.glb --tex 1024`
   (JPEG 85; mesh, ossa e clip restano identiche). **Niente Blender** sui modelli con scheletro (vedi Problemi noti).
2. `Godot --headless --path . --import`, poi scala nel `.glb.import`: `nodes/apply_root_scale=true`,
   `nodes/root_scale=<s>` scelto contro il PG di 1,85 m (lupo: 1.5 → 1,4 m muso-coda, dorso 0,8 m).
3. Revisione: copia in `playground/model_review/candidate.glb`, l'utente guarda in Godot (F6 su `model_review.tscn`).
4. `.txt` accanto al modello: origine, sorgente, finitura, tris, ossa, scala, clip con durata (modello: quello del lupo).
5. Approvazione: `asset-approve` (riga in `art/catalog.md`, Icona `n/a`).

## 4. Clip d'attacco cotta in Godot
- Copia `tools/godot/bake_wolf_bite.gd` in `tools/godot/bake_<nome>_<colpo>.gd` e cambia `BASE_CLIP`, `LENGTH`,
  `IMPACT`, `POSES` (osso → gradi attorno all'asse laterale, + = muso giù) e `ROOT_MOVE` (affondo, in metri **nella
  scala di gioco**): carica → scatto all'impatto → ritorno.
- `Godot --headless --path . --script tools/godot/bake_<…>.gd -- <modello.glb> assets/creatures/<nome>/<id>_base_<colpo>_v01.tres`
- L'istante stampato dell'impatto va nel `windup` della mossa. Si guarda col gioco (cheat F1 → nemico vicino) o nel `model_review`.
- **Quando va a vuoto barcolla** (2026-12-31): chi ha uno scheletro umanoide vuole la clip `Enemy.stumble` (`bake_king_clips.gd -- --body=<corpo> --only=stumble`; se riusa il corpo del PG o del draugr, quelle già cotte); una bestia derapa da sola, senza clip.
- **Una carica o un tuffo** vogliono `dash_clip` (la corsa, dura quanto la strada) e `brake_clip` (come si ferma; il corpo scivola da sé). Senza, tiene la corsa di sempre.
- **Scheletro umanoide** (2026-12-28): niente script nuovo, una ricetta a pose chiave in `tools/godot/bake_king_clips.gd` (mani, piedi, busto; il corpo è `gesture_rig.gd`), un gesto per mossa. Chi tiene un'arma del PG non vuole clip: `blow` nella mossa. Prova `test_king_moves.gd` → `docs/dungeon.md` → «I gesti dei re».

## 5. Nel gioco
1. Bottino: un `ItemData` per pezzo in `data/items/resources/` (es. `res_hide_wolf.tres`; `heal` > 0 = si mangia).
   Icone dopo, con `asset-3d`/`asset-icon`: intanto la casella mostra il nome.
2. Dati: copia `data/enemies/enemy_wolf.tres` → `enemy_<nome>.tres`: nome, vita, `bar_height`, velocità (sotto i
   3,2 m/s del PG se deve potersi scappare), `detect_range`, `leash_range`, `attack` (`AttackData`: danno, portata,
   arco), `attack_interval`, `windup`, `drops`, `hit_sound` (solo la voce), `body_sound` (carne, osso, ferro, ghiaccio).
   - **Le mosse in `moves`, almeno due** (2026-12-31): il colpo di base e uno che arriva da 2–5 m, se no girargli attorno a tre passi è un posto sicuro. `attack.damage` resta uguale al danno del colpo di base (le cripte partono da lì). Una mossa con `warning` si annuncia con la terra che si crepa e **sposta il PG** da sola: non c'è altro da segnare (`docs/combat.md` → «Il colpo preso»).
   - Danni e pause si tarano con `fight_cost.gd` contro le fasce di `docs/balance.md` → «Quanto costa uno scontro», mai a occhio.
   - **Portata misurata, non a occhio**: `measure_reach.gd` dice dove arriva la punta all'impatto; `reach` = punta + 0,15, il resto è `lunge` (passo avanti), riga in `TIPS` di `test_blows.gd` → `BLOWS ok` (`docs/combat.md` → «I colpi dei nemici»).
3. Scena: copia `game/world/enemies/wolf.tscn` → `<nome>.tscn`: istanza del modello, `data`, `attack_clip`, nomi delle
   clip negli export di `Enemy` (`clip_idle`, `clip_run`, `clip_walk`, `clip_dead`), capsula sulla misura del modello in
   scala (orizzontale per i quadrupedi), gruppo `enemies`.
4. Mappa: istanze sotto il nodo `Enemies` della mappa (salvataggio per chiave "x,z" del punto di partenza, già fatto
   da `game_map.gd`), lontane dalla partenza e a più di 2,4 m da tronchi e rocce.
5. Prova headless: copia `tools/godot/test_wolf.gd` e adatta id, clip e numeri;
   `timeout 300 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_<nome>.gd`
   deve finire con `<NOME> ok`.
6. Documenti (regola di auto-aggiornamento): `docs/gameplay.md` (numeri e decisioni), `docs/ARCHITECTURE.md` → riga
   «Nemici», `TODO.md`, `art/catalog.md`; di' all'utente di ricaricare il progetto e dagli la lista per F5.

## Problemi noti
- **Blender sposta il riposo dell'osso root** (import + export di un glb Meshy animato) ma non le chiavi delle clip: in
  Godot il modello sprofonda. Per le texture usare solo `tools/glb_textures.py`.
- Le clip Meshy arrivano **senza loop**: il loop di fermo, camminata e corsa lo mette `Enemy._ready` (`LOOP_LINEAR`), non
  l'import.
- Scala 1.0 del file Meshy: il lupo era 0,93 m, troppo piccolo accanto al PG. Misurare sempre contro 1,85 m.
- Il modello non ha la mascella: il morso è un affondo di collo, testa e radice, non una bocca che si apre.
- Prove con `--script`: niente nomi di classe del gioco (`Enemy`, `GameMap`, `LootContainer`) nello script di prova, si
  compilano prima degli autoload («Identifier not found: SaveGame»); usare costanti int per gli stati.
- Prove sulla base: aspettare la fine della schermata di caricamento (`while _player.process_mode == PROCESS_MODE_DISABLED`),
  altrimenti il PG è fuori dalla fisica e morsi, contenitori e rigenerazione non partono.
- Dizionari tipizzati di risorse nei `.tres` (`drops`): `Dictionary[ExtResource("<id di item_data.gd>"), int]`, non
  `Dictionary[Resource, int]`.

- **Bipede con scheletro Mixamo (draugr Tripo, 2026-12-21)**: per usare le clip dei pacchetti Human serve una BoneMap
  verso `SkeletonProfileHumanoid` (`assets/creatures/draugr/mixamo_bone_map.tres`). I nomi delle ossa vanno scritti
  `mixamorig_Hips`, non `mixamorig:Hips`: all'import Godot cambia i due punti in trattino basso. Riposo in A-pose:
  senza `retarget/rest_fixer/fix_silhouette/enable = true` nell'import le clip girano con le braccia incrociate dietro
  la schiena. Cambiare solo la BoneMap o le opzioni dell'import non fa reimportare il `.glb`: cancellare il suo `.scn`
  in `.godot/imported/` e rilanciare `--import`. Riduzione dei triangoli: `tools/blender/slim_model.py --tris` va bene
  su un rig senza clip (draugr 21.778 → 7.000, clip dei pacchetti ok).

Se qualcosa va in errore e trovi la soluzione, aggiorna questa sezione (vedi CLAUDE.md).
