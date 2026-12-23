# Base `hunter`: i 4 capi del cacciatore, forma e colore

Forma e colore approvati dall'utente il 2026-12-23. Disegnata in 3D Builds (https://claude.ai/artifact/Dqp9JV3oA6cdheXx7vcqgJ) sul
corpo **v10**, con scheletro e pesi. Taglio: casacca di cuoio a metà coscia (chiusura diagonale, colletto alto, sprone,
spacchi davanti e dietro), maniche di lana, braghe con toppe alle ginocchia, stivali alti col risvolto, guanti lunghi.
Colore dipinto da `tools/wear_3dbuilds/paint_hunter.py` sul rilievo della scultura: un materiale per capo con colore, normal e
ORM. Niente accessori: arrivano dopo, come pezzi separati.

| File | Cosa | Triangoli | Texture | `hides` |
|---|---|---|---|---|
| `wear_coat_hunter.glb` | casacca e maniche (slot chest), non ancora tagliata | 5.000 | 1024 | torso, upperarm, waist |
| `wear_bracers_hunter.glb` | guanti (slot hands) | 2.500 | 512 | hands, sleeve_end |
| `wear_trousers_hunter.glb` | braghe (slot legs), non ancora tagliate | 2.998 | 512 | pelvis, thigh, shin |
| `wear_boots_hunter.glb` | stivali (slot feet) | 2.498 | 512 | feet, leg_end |
| `sculpt/*.stl` | la scultura, un file per pezzo, in millimetri: da qui si rifanno i capi e si copia il rilievo | circa 396.000 | | |
| `sculpt/body.stl`, `body.json` | il corpo v10 su cui è disegnata, con giunture e linee dei capi | | | |

Per rifarli o partire da qui per un altro outfit: `tools/wear_3dbuilds/README.md`. In gioco c'è ancora l'`hunter`
ridipinto; prove e limiti in `docs/character.md` → «Outfit cacciatore: base da 3D Builds».
