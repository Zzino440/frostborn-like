---
name: animazione-personaggio
description: Crea o rifinisce un'animazione del personaggio Godot con l'equipaggiamento del progetto e la rende provabile nel sandbox. Usala per «anima l'accetta», «fammi un affondo con la lancia», «spada e scudo», «dai più peso al gesto», «si deforma il braccio» o per adattare un riferimento video al rig attuale. Per creare la mesh dell'oggetto usa invece asset-3d.
---

# Animare il personaggio equipaggiato

Consegna una clip giocabile con **quel corpo e quegli oggetti**, il sorgente per ricuocerla e un'anteprima. La picconata è il caso verificato: riusa il metodo, non i suoi angoli, tempi o coordinate.

1. **Parti da ciò che esiste.** Leggi `docs/character.md` (base provvisoria e oggetti in mano), `art/catalog.md`, `game/player/character_model.gd` e `playground/sandbox/sandbox.gd`. Controlla il profilo attivo in `game/player/player.tscn` e i nodi dei GLB realmente disponibili. Se manca un modello approvato, dillo: un proxy può servire per studiare il gesto, non per dichiarare verificata la presa finale.

2. **Definisci il gesto in una riga.** Quale oggetto, quale mano fa cosa, posa iniziale, eventuale bersaglio, posa finale e come provarlo. Se c'è un video, guarda i fotogrammi del gesto richiesto e annota il timestamp; non dedurre le pose dal titolo. In assenza di riferimento, cerca prima una clip adatta nelle librerie Quaternius già importate. Chiedi chiarimenti solo se cambia l'azione (ad esempio per «spada e scudo» senza indicazione di attacco, guardia o parata).

3. **Scegli i vincoli dall'asset.**

   | Configurazione | Impostazione della clip |
   |---|---|
   | Un oggetto con `Grip` | Attaccalo a `HandR` tramite il socket del `BodyProfile`. La sinistra è libera. La lancia attuale è a una mano: non imporre `Grip2`. |
   | Un oggetto con `Grip` e `Grip2` | La destra guida l'oggetto; calcola il bersaglio sinistro dal secondo grip e dal socket specchiato. Vincola la sinistra **solo** tra presa e rilascio. Per l'accetta scegli dal modello effettivo, non dal nome. |
   | Due oggetti, uno per mano | Due attacchi indipendenti. Lo scudo segue la sua mano o il suo punto di fissaggio e non è il `Grip2` della spada. Verifica prima il supporto allo slot sinistro: se manca, predisponi l'attacco minimo per la prova senza cambiare il significato di `hold()`. |

4. **Costruisci prima le pose leggibili.** Posa di trasporto reale → preparazione → punto di massima estensione o contatto → assorbimento → recupero. Guardale dalla camera isometrica: mani, attrezzo e busto devono distinguersi anche piccoli. Disegna il percorso delle mani **davanti** al torace e lascia spazio alla testa. Per un gesto pesante fai partire il bacino prima delle spalle e lascia che il busto prosegua dopo il contatto. Per una lancia cambia traiettoria e ritmo; non ruotare semplicemente la picconata. Blocca solo i piedi che devono restare in appoggio.

5. **Cuoci e integra.** Usa `tools/godot/bake_pickaxe_strike.gd` come esempio eseguibile: `Idle` retargettata su `%GeneralSkeleton`, `motion_scale` per le traslazioni, pose delle mani dai socket, IK a due segmenti durante la cottura, `Animation` senza IK continua sul telefono. Scrivi il nuovo `tools/godot/bake_<azione>.gd` con un proprio output; ricava diametro, offset, bordo o punta dal nuovo oggetto. Per la riproduzione riusa il `BlendTree` e il raccordo alla locomozione di `CharacterModel`; per un gesto singolo usa `OneShot`. Collega il comando PC/touch nel sandbox solo con l'equipaggiamento pertinente. Conserva le azioni già provabili.

   Dalla radice del progetto, in PowerShell (`$g` è l'eseguibile console indicato in `CLAUDE.md`):

   ```powershell
   & $g --headless --path . --script tools/godot/bake_<azione>.gd
   & $g --headless --path . --script .claude/skills/animazione-personaggio/check_rotations.gd -- res://game/player/<clip>.tres
   ```

6. **Correggi prima di presentare.** Il secondo comando segnala osso e istante dei maggiori scatti di braccia e mani a intervallo fisso (5 ms). È un indizio, non un voto estetico. Poi prova il vero `AnimationTree` con oggetto equipaggiato: avanzalo manualmente a passi di 1 ms attraverso presa, azione e recupero. Misura la distanza fra centro del pugno e grip **durante la presa**, la deriva dei piedi **durante l'appoggio** e, se previsto, la distanza tra geometria dell'oggetto e bersaglio all'impatto. Come riferimento per la picconata: scarti inferiori a 5 mm; non applicare questi vincoli alla mano libera o al piede in passo. Verifica che il comando possa essere ripetuto e che torni alla posa prevista.

7. **Guarda il modello renderizzato.** Cattura almeno preparazione, apice, discesa, contatto e recupero: una vista di gioco per la leggibilità, una ravvicinata di tre quarti o laterale per compenetrazioni e torsioni. Guarda anche in movimento il tratto indicato dallo scan. Se un controllo fallisce, correggi la causa e ricuoci; non presentare una buona misura di contatto come prova di naturalezza. Mostra l'anteprima, il comando F6 e cosa osservare. Aggiorna `docs/character.md` e lo stato in `CLAUDE.md`; l'approvazione visiva spetta all'utente.

## Problemi noti

- **Mano sul manico, spalla che collassa:** nella picconata il polo del gomito si allineava alla linea spalla–polso; il braccio girava di ~60° in 5 ms. Ispeziona quel fotogramma, sposta il polo basso e laterale, controlla il piano del gomito durante *tutto* il gesto. Aumentare i campioni non corregge una posa singolare.
- **Avambracci dentro il petto:** confronta di lato polsi, gomiti e torace nello spazio del personaggio. Correggi arco e bacino prima dei pesi della mesh. Se anche `Idle` o una clip originale deformano lo stesso punto, allora verifica retarget, rest pose e skin sul corpo isolato.
- **Scatto solo in entrata/uscita:** usa le rotazioni reali di trasporto del profilo; raccorda la mano libera separatamente. Una sfumatura più lunga non sostituisce la posa di partenza corretta.
- **Contatto corretto solo sulla chiave:** misura fra le chiavi; infittisci i campioni solo nella fase veloce se la geometria delle pose è già corretta.
- **Misura della presa falsata (0,36 m sulla mano che porta l'oggetto):** dopo `AnimationTree.advance()` manuale il `global_position` dell'oggetto in mano è ancora quello del fotogramma prima (il `BoneAttachment3D` si aggiorna dopo). Calcola i grip dalla posa dell'osso: `skeleton.global_transform * get_bone_global_pose(RightHand) * item.transform * Grip.position`. Per riprovare il colpo avanza a passi piccoli: un solo `advance(0.8)` non fa partire il `OneShot`.
- **Braccio che attraversa il petto (taglio laterale con l'accetta):** con lo stesso polo del gomito destro specchiato, il gomito sinistro entrava 7 cm nel torace in carica. Per il braccio che incrocia usa un polo basso e **davanti** (`(-0.3, -0.8, -0.5)`), per l'altro basso, fuori e indietro; `tools/godot/bake_axe_chop.gd` fa fallire la cottura se un polo si allinea alla linea spalla–polso (< 25°). Controlla con `check_body_clip.gd`.
- **Piedi che si spostano di ~2,5 cm a fine colpo:** succede solo nella dissolvenza d'uscita verso `Idle` (misura l'appoggio a peso pieno, dopo la dissolvenza d'entrata e prima di quella d'uscita).
