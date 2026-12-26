# Base `hunter`: i 4 capi del cacciatore, forma e colore

Forma e colore approvati dall'utente il 2026-12-23. Disegnata in 3D Builds (https://claude.ai/artifact/Dqp9JV3oA6cdheXx7vcqgJ) sul
corpo **v10**, con scheletro e pesi. Taglio: casacca di cuoio a metà coscia (chiusura diagonale, colletto alto, sprone,
spacchi davanti e dietro), maniche di lana, braghe con toppe alle ginocchia, stivali alti col risvolto, guanti lunghi.
Colore dipinto da `tools/wear_3dbuilds/paint_hunter.py` sul rilievo della scultura: un materiale per capo con colore, normal e
ORM. Niente accessori: li portano gli outfit disegnati sopra (sotto).

| File | Cosa | Triangoli | Texture | `hides` |
|---|---|---|---|---|
| `wear_coat_hunter.glb` | casacca e maniche (slot chest), non ancora tagliata | 5.000 | 1024 | torso, upperarm, waist |
| `wear_bracers_hunter.glb` | guanti (slot hands) | 2.500 | 512 | hands, sleeve_end |
| `wear_trousers_hunter.glb` | braghe (slot legs), non ancora tagliate | 2.998 | 512 | pelvis, thigh, shin |
| `wear_boots_hunter.glb` | stivali (slot feet) | 2.498 | 512 | feet, leg_end |
| `sculpt/*.stl` | la scultura, un file per pezzo, in millimetri: da qui si rifanno i capi e si copia il rilievo | circa 396.000 | | |
| `sculpt/body.stl`, `body.json` | il corpo v10 su cui è disegnata, con giunture e linee dei capi | | | |

L'`hunter` in gioco è `trapper/` (sotto); prove e limiti in `docs/character.md` → «Outfit cacciatore: base da 3D Builds».

## Outfit sopra questa base

| Cartella | Outfit | Stato | Cosa c'è |
|---|---|---|---|
| `trapper/` | cacciatore povero, comune: berretto di lana col bordo di pelo, casacca di pelle con alamari d'osso su tunica di lana, corda in vita, braghe con le toppe, stivali con fasce e corda, guanti col polsino allacciato; niente metallo | approvato il 2026-12-26 (forma, colore, movimento), nel gioco come `hunter` | `sculpt/`: gli STL, `low.json`, `lines.json`. Accanto, i 5 `.glb` interi |
| `leather/` | cacciatore di pelle (`hunterleather` nel viewer): corpetto incrociato con falde e scaglie, cinturone con borse, tracolla, ginocchiere, bracciali a strati, stivali col puntale, cappuccio | approvato il 2026-12-23 (forma, colore, movimento), nel gioco come `studded` «del battitore» | `sculpt/`: 23 STL (uno per pezzo), `low.json` (scaglie, cinghie, lacci, fibbie e borse, una voce l'uno), `lines.json` (linee del taglio, in mm). Accanto, i 5 `.glb` interi e colorati |
| `explorer/` | esploratore: cappello con paraorecchie e occhiali da neve, mantella, giacca orlata di pelo, cinturone con placche e corda, braghe a righe, stivali col risvolto, guanti a polsino alto | approvato il 2026-12-23 (forma, colore, movimento), nel gioco come `explorer` «dell'esploratore» | `sculpt/`: 51 STL, `low.json` (anche le linee dei bordi di pelo), `lines.json`. Le sculture del pelo non ci sono: si rifà a frange. Accanto, i 5 `.glb` interi; il materiale del pelo è in `../fur/` e in `assets/items/wear/explorer/explorer_fur.tres` |
| `wolf/` | signore dei lupi: cappuccio, mantello e gambali di pelo di lupo, giacca di cuoio nero a strati su una tunica rosso scuro, spallacci, cinturone con la testa di lupo, denti e argento, guanti con bracciale trapuntato, ginocchiere a scudo | approvato il 2026-12-24 (forma, colore, movimento), nel gioco come `wolf` «del signore dei lupi», epico accanto al custode delle rune | `sculpt/`: 81 STL (il pelo c'è, una per tinta: si cuoce sul guscio), `low.json` (anche i ciuffi), `lines.json`. Accanto, i 5 `.glb` interi; atlante del pelo in `../fur/wolf_fur_color.png`, materiale in `assets/items/wear/wolf/wolf_fur.tres` |
| `bulwark/` | guerriero, non comune: elmo a mezza maschera col camaglio, cotta di maglia su una veste trapuntata, gorgiera, piastra sulla schiena, spallacci, quattro piastre appese, bracciali, ginocchiere e schinieri di ferro, guanti e stivali neri | approvato il 2026-12-24 (forma, colore, movimento), nel gioco come `bulwark` «del veterano», non comune accanto al battitore | `sculpt/`: 31 STL (`coat_plain` e `aventail_plain` = maglia senza anelli, è quella che si cuoce: gli anelli li fa il colore), `low.json`, `lines.json`. Accanto, i 5 `.glb` interi |
| `raven/` | guerriero, raro: elmo con la fascia a nodi e le penne sulla nuca, corazza col corvo di bronzo, spallacci, schiena e gonna di piume d'acciaio, gorgiera a lame, collana ritorta, bracciali e schinieri a penne, tunica prugna con la treccia d'osso | approvato il 2026-12-24 (forma, colore, movimento), nel gioco come `raven` «del corvo», raro accanto all'esploratore | `sculpt/`: 52 STL (metallo scritto da `steel.py`), `low.json` (piume e cordoni già in versione da gioco, coi loro pesi), `lines.json`. Accanto, i 5 `.glb` interi |
| `jarl/` | guerriero, epico: elmo a coppi con la fascia di granati e la maschera d'oro, corazza lucida coi due draghi intrecciati, teste di drago sulle spalle, collare e cintura a placche d'oro, disco col nodo sulla schiena, gonna a lastre su tunica avorio, bracciali e schinieri con la treccia d'oro | forma approvata il 2026-12-25, nel gioco come `jarl` «dello jarl», epico accanto a custode e signore dei lupi | `sculpt/`: 62 STL (metallo da `steel.py`, teste da `drago.py`), `low.json` (metallo e strisce nascoste già in versione da gioco, coi loro pesi), `lines.json`. Accanto, i 5 `.glb` interi |

## Per un altro outfit

Flusso, scelte e tabella dei pezzi riusabili (dove sta ogni pezzo e come si porta altrove): skill `asset-outfit` →
`references/3dbuilds.md`. Comandi: `tools/wear_3dbuilds/README.md`.

- **Da questa base**: le sezioni di ogni capo (tabelle in testa a `gen_hunter.py`), o un capo intero così com'è
  (`sculpt/<pezzo>.stl`, colore in `paint_hunter.py`).
- **Dall'outfit di pelle**: ogni pezzo, dal cinturone al cappuccio (generatore, ricetta e colore: `gen_`, `outfit_` e
  `paint_hunter_leather.py`).
- **Dall'esploratore**: ricami, bordi di pelo, mantella, cappello, risvolti e il resto (`gen_`, `outfit_` e `paint_explorer.py`).
- **Dal signore dei lupi**: capi interi di pelo, spallacci, cinturone con fibbia, collana, bracciali trapuntati, ginocchiere (`gen_`, `outfit_`
  e `paint_wolf.py`).
- **Dal guerriero**: maglia di ferro, piastre rigide con bordo e ribattini, elmo col camaglio, bracciali e schinieri (`gen_`, `outfit_` e
  `paint_bulwark.py`).
- **Dal corvo**: piume d'acciaio (spalle, schiena, gonna, nuca, polpacci), corazza con stemma, gorgiera a lame, torque, cinturone a borchie,
  bracciali e schinieri (`gen_`, `outfit_` e `paint_raven.py`; il metallo in `steel.py`).
- **Dallo jarl**: teste di drago (anche piccole), draghi intrecciati, collare e cintura a placche con le gemme, disco a nodo, gonna a lastre, elmo con la maschera, bracciali,
  schinieri (`gen_`, `outfit_` e `paint_jarl.py`; le teste in `drago.py`).
- In coda a `gen_hunter.py` ci sono altri accessori (cintura con coda annodata, borse, tracolla, cappuccio semplice): solo disegnati,
  mai approvati, senza STL.
