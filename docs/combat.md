# Scontro: schivata, galdr, rune, peso dei colpi

Come si combatte, oltre alle basi di `gameplay.md` («Combattimento: basi», «Bersaglio agganciato»: valgono ancora, si attacca sempre il bersaglio agganciato). Numeri della crescita: [progression.md](progression.md) → «Galdr» e «Rune».
**Stato: costruito da Claude in autonomia il 2026-12-22; prove headless passate (`test_dodge`, `test_galdr`, `test_battle_runes`), da provare con F5 e sul telefono.**

## Schivata

- Pulsante tondo a sinistra di Attacco, **Maiusc** su PC. Rotola di 3,3 m in mezzo secondo verso il joystick; a joystick fermo si allontana dal bersaglio agganciato, senza bersaglio va dove guarda.
- **0,35 s senza danni** dall'inizio, torna in 1,2 s (Ehwaz: 0,8). Muri e massi la fermano.
- Interrompe un colpo d'arma o d'attrezzo prima dell'impatto, un canto, un boccone. La raccolta da terra solo dopo la presa.
- **Comandi che tornano subito** (2026-12-22, da provare): finito lo spostamento (0,5 s), se il joystick è mosso o Attacco è premuto la coda della capriola si lascia; altrimenti la clip finisce (~0,65 s).
- **Tocco in anticipo**: chiesta quando non si può (ricarica, raccolta in corso) resta valida 0,25 s (`DODGE_MEMORY`) e parte appena può. Si dimentica con la morte, i comandi fermi, un pannello aperto o i comandi lasciati.
- Numeri: costanti `DODGE_*` in `player.gd`. Clip: `tools/godot/bake_roll.gd`.

## Galdr

- Due pulsanti sopra Attacco (**Q** e **R**), nascosti finché non si conosce un canto; anello che si riempie e secondi che mancano. Spenti se il canto vuole un bersaglio e a tiro non c'è nessuno.
- Si canta **camminando piano**: la voce esce dopo 0,38 s, una schivata prima lo annulla senza consumare la ricarica.
- Il bersaglio è quello agganciato se è a tiro, altrimenti il più vicino. +25% di danno per ogni re abbattuto.

| Canto | Dati | Effetto in `game/systems/galdr/` |
|---|---|---|
| Vampa, Urlo, Radici, Pelle di pietra, Fratello lupo, Folgore | `data/galdr/galdr_<id>.tres` (danno, raggio, durata, ricarica, versi, suono) | `galdr_<id>.gd`, estende `GaldrEffect` |

- **Un canto nuovo** = un `.tres` più uno script che estende `GaldrEffect` e riscrive `_begin` (e `_process` se dura). `GaldrEffect` offre chi colpire (`foes`, `strike`), l'onda dipinta a terra (`wave`, `glide`), luce, suono, scossa. Vale anche per un nemico che canta: i suoi bersagli sono il PG.
- **Pietra del canto** (`song_stone.tscn`): si legge col pulsante contestuale, i due versi salgono dalla pietra, il canto va da solo nella prima casella libera. Una per terra (`GaldrData.place`): alla prima visita metà delle volte e con una guardia sola, dalla seconda sempre e con due; imparato il canto, mai più. Nei tumuli la mette il tumulo, con `galdr` già scelto.

## Rune nello scontro

Tutte in `game/systems/combat/battle_runes.gd` (figlio del PG): il colpo dato chiede `against` e `weapon_factor`, quello subito passa da `guard`, `last_stand` e `hurt`, poi schivata, cure e ricariche. Quelle a tempo (Isa, Algiz) si vedono fra gli effetti sotto la vita.

## Peso dei colpi

- `ActionData.weight` (0–1: lancia 0,2, spada 0,4, ascia da guerra 1) decide quanto si sposta chi prende il colpo e quanto si muove la camera. Con un'arma pesante un nemico comune resta fermo 0,22 s (il suo colpo va a vuoto); uno forte si sposta la metà, un re mai.
- Colpi speciali delle rune (da ×1,5): numero grande e dorato, tonfo, fermo immagine più lungo. Un nemico forte o un re che cade: un attimo di rallentatore.
- Colpiti: camera spinta dalla parte opposta, vibrazione, freccia rossa sul bordo se chi ha colpito è fuori dallo schermo. Sotto un quarto di vita il bordo dello schermo pulsa di rosso (`fight_feedback.gd`: una cornice, niente disegni a tutto schermo).
- Le scosse e la vibrazione tacciono se il giocatore le spegne (`Settings.camera_shake`, `Settings.vibration`).

- **Attrezzi** (2026-12-22, da provare sul telefono): vibrazione leggera a ogni colpo (0,2), appena sentita prendendo da terra (0,08), forte all'ultimo colpo di un albero o di una roccia (0,6) con una spinta leggera della camera e un fermo immagine di 0,03 s. Il permesso Android lo accende `tools/godot/export_android.sh`.

## Fruscio e scia dell'arma

(2026-12-22, di Claude: suono da ascoltare e scia da approvare con F5.)

- **Fruscio** (`ActionData.swing_sound`, `swing_at`): spada e lancia `blade_swing.tres`, ascia da guerra `heavy_swing.tres`, le stesse registrazioni dei nemici. `swing_at` è il secondo della clip in cui parte: il file ha il massimo a metà (~0,16 s la lama, ~0,31 s l'ascia), che cade ~0,04 s prima dell'impatto. A -10 dB (`Player.SWING_VOLUME`). Una schivata prima lo annulla. La regola resta: **il suono del colpo lo porta il bersaglio**; il fruscio è il movimento e si sente anche a vuoto.
- **Scia** (`game/systems/combat/weapon_trail.gd`): nastro fra impugnatura e punta del modello, da 0,15 s prima a 0,08 s dopo l'impatto, sfuma in 0,12 s. Acciaio chiaro con un po' del colore della rarità, d'oro col colpo speciale delle rune. La lancia (`ActionData.thrust`) lascia una striscia corta e dritta. Un disegno solo, senza luci né ombre; col fermo immagine si ferma; niente scia agli attrezzi.
- La punta è l'estremo del modello più lontano dal `Grip` lungo il suo asse lungo: **un'arma nuova non chiede niente**, basta che il suo gesto abbia `impact_time`, `swing_sound` e `swing_at`.
- `WeaponTrail.warm(parent, at)` disegna una scia ferma: la chiama la schermata di caricamento, così lo shader non si prepara al primo colpo di uno scontro.

## Mangiare e curarsi

Cibo, unguento e bende si usano anche nello scontro, camminando piano: il pezzo si consuma e cura dopo **mezzo secondo**, una schivata prima lo annulla e il pezzo resta. Se non serve, un avviso dice perché. Ingresso unico: `Player.use_item`.

## Barra del re

`GameEvents.boss_started(nemico)` la apre, `boss_ended(nemico, vinto)` la chiude: nome, vita larga in alto al centro, una tacca dove cambia fase (`EnemyData.phases`). La barretta sopra la testa sparisce finché c'è.

## Decisioni (di Claude, 2026-12-22, da confermare)

| Scelta | Perché | Scartato |
|---|---|---|
| Si canta e si mangia camminando | fermarsi davanti a un nemico col pollice su un altro pulsante vuol dire prenderle sempre | canto da fermi |
| Il canto annullato non costa | punire chi legge bene il colpo del nemico è il contrario di quello che si vuole | ricarica consumata |
| Fratello lupo attraversa corpi e muri | è nebbia, e un alleato incastrato dietro un masso è peggio di uno che passa attraverso | alleato con collisione |
| Il lupo non sveglia chi non ti ha visto | un aiuto non deve portarti addosso mezza zona | attacca il più vicino comunque |
