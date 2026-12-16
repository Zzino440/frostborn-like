# Base `warden`: forma dei 4 capi senza colore, da ricolorare

Forma finale dell'outfit raro `warden` (guardiano), che è anche la base del leggendario `runekeeper`: sul corpo v09,
con tutti i ritocchi approvati (2026-12-16) e i pesi dalla pelle. Guanti e braghe aggiornati alla forma della v02 (polsino dentro la manica, braghe lisce sotto il ginocchio). Taglio: giaco trapuntato lungo fino a metà coscia con
apertura davanti, guanti a polsino lungo, braghe aderenti fino alla caviglia (calza dentro gli stivali), stivali alti
sotto il ginocchio con fodera.

| File | Cosa | Triangoli | `hides` |
|---|---|---|---|
| `wear_coat_warden.glb` | giaco (slot chest), non ancora tagliato | 10.053 | torso, upperarm |
| `wear_bracers_warden.glb` | guanti (slot hands) | 1.315 | hands, sleeve_end |
| `wear_trousers_warden.glb` | braghe (slot legs), non ancora tagliate | 2.769 | pelvis, thigh, shin |
| `wear_boots_warden.glb` | stivali (slot feet) | 1.726 | feet, leg_end |
| `warden_set_da_colorare.glb` | i 4 capi uniti, senza UV né materiali: l'ingresso del generatore di texture di Tripo | 15.863 | |

I 4 capi sono le uscite di `export_wear` (scheletro, pesi, mesh `<…>_chk`): i nomi interni restano quelli del runekeeper,
gli script leggono l'outfit dal nome del file. Sorgente di lavoro (solo in locale):
`art/blender/items/wear/runekeeper/wear_outfit_runekeeper_tripo_src/tripo_outfit_groups.blend`. Se cambi la forma
lì, riesporta qui (`export_wear`) e rifai `warden_set_da_colorare.glb`.

## Outfit nuovo con lo stesso taglio

Salta viste, forma e ritocchi (skill `asset-outfit` → `references/outfit-intero.md`, passi 1–4): si parte dal colore.

1. Copia i 4 capi in `art/blender/items/wear/<nuovo>/…_src/check/` come `wear_<capo>_<nuovo>.glb`; `.tres` copiati da
   quelli del warden (`data/items/wear/`) con id, nome, rarità e descrizione nuovi.
2. Tripo, web app: generatore di texture, scheda testo, su `warden_set_da_colorare.glb`, «Rimuovi illuminazione»
   (crediti: ok dell'utente). Descrizione come `…/runekeeper/…/tripo/descrizione_tripo_runekeeper.txt`.
3. Da lì è tutto a script, come in `references/outfit-intero.md` → passo 6: `tripo_set_align.py`,
   `tripo_uv_transfer.py` per capo (i triangoli di questa base sono già in `TN`), `tripo_atlas_split.py --size 1024
   --maps`, set unito + `tripo_set_fix_covered.py`, `wear_tex_finish.py` (`--clean` per un outfit pulito, senza per uno
   consumato: confrontale nel viewer), `ultratex_apply_color.py`, `finish_wear.py`.

Varianti di tinta dello stesso warden (es. lana grigia per un comune): dalla texture già fatta, in locale, senza Tripo.
