# Scontro: schivata, galdr, rune, peso dei colpi

Come si combatte, oltre alle basi di `gameplay.md` («Combattimento: basi», «Bersaglio agganciato»: valgono ancora, si attacca sempre il bersaglio agganciato). Numeri della crescita: [progression.md](progression.md) → «Galdr» e «Rune».
**Stato: costruito da Claude in autonomia il 2026-12-22; prove headless passate (`test_dodge`, `test_galdr`, `test_battle_runes`), da provare con F5 e sul telefono.**

## Schivata

- Pulsante tondo a sinistra di Attacco, **Maiusc** su PC. Rotola di 3,3 m in mezzo secondo verso il joystick; a joystick fermo si allontana dal bersaglio agganciato, senza bersaglio va dove guarda.
- **0,35 s senza danni** dall'inizio, torna in 1,2 s (Ehwaz: 0,8). Muri e massi la fermano.
- Interrompe un colpo d'arma o d'attrezzo prima dell'impatto, un canto, un boccone. Non interrompe la raccolta da terra.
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
