# Catalogo asset

Una riga per **oggetto + variante**. Ogni colonna è un passaggio del flusso: la versione approvata (`v01`…) o `—` se manca.
Le skill aggiornano la propria colonna; seed, prompt e origine stanno nel `.txt` accanto a ogni file.

- **Concept**: solo per la variante `base` (forma master), in `art/concept/...`.
- **Modello**: `.glb` finale in `assets/...` (sorgente `.blend` in `art/blender/...`). Per le texture del terreno: il set di mappe (sorgenti in `art/concept/...`, versione impacchettata per Terrain3D in `assets/...`).
- **Icona**: obbligatoria per gli oggetti da inventario (tools, weapons, resources, consumables); `n/a` per gli altri. In `assets/...` accanto al modello.
- **Stato**: `concept ok` → `modello ok` → `completo` (tutte le colonne richieste piene).

| Oggetto | Cartella | Variante | Concept | Modello | Icona | Stato |
|---|---|---|---|---|---|---|
| tool_pickaxe | items/tools/pickaxe | base | v01 | v03 (v01 + punti Grip/Grip2, a due mani + manico 5 cm) | v01 | completo |
| tool_axe | items/tools/axe | base | v01 | v01 (a due mani, Grip/Grip2) | v01 | completo |
| weapon_spear | items/weapons/spear | base | v01 | v01 (1,7 m, a una mano, punto Grip) | v01 | completo |
| res_wood | items/resources/wood | base (ramo secco di pino: si raccoglie a mano da terra, modello dell'oggetto a terra; l'icona del Legno è un tronchetto tagliato, concept v02 e modello alto v02 solo in locale) | v01 (ramo), v02 (tronchetto) | v01 (ramo: 1190 tris, 0,9 m, texture 256 JPEG, 0,09 MB; in piedi nel file, sdraiato da `game/world/pickup/pickup_branch.tscn`) | v01 (tronchetto, `render_icon.py --toward 40`) | completo |
| res_stone | items/resources/stone | base (sasso di calcare: si raccoglie a mano da terra, è anche l'icona della Pietra) | v01 | v01 (800 tris, 0,35 m, texture 256 JPEG, 0,05 MB; `game/world/pickup/pickup_stone.tscn`) | v01 | completo |
| char_hair_short | characters/human/hair | base (capelli corti fino alla nuca) | v01 (insieme alla barba su testa-manichino) | v01 (`bake_hair.py`: guscio dalla testa + bake da TRELLIS, 862 tris, 512 JPEG, colore dal materiale; sparisce sotto i copricapi) | n/a | modello ok |
| char_beard_boxed | characters/human/beard | base (barba corta squadrata con baffi) | v01 (stesso concept dei capelli) | v01 (`bake_hair.py`, 600 tris, 512 JPEG) | n/a | modello ok |
| tree_pine | environment/trees/pine | base | v02 | v02 (rado, 6 m: rami portanti in geometria + ciuffi e rametti secchi a cards da `tools/blender/make_pine_boughs.py`, texture `tree_pine_sprig/twig/bark_texture_v01.png`; 977 tris. Il v01 a cono pieno di 7,1 m è superato) | n/a | modello ok |
| tree_pine | environment/trees/pine | tall (slanciato, metà tronco nudo) | v01 | — | n/a | concept ok |
| tree_pine | environment/trees/pine | dead (secco, senza aghi) | v01 (stile vecchio, da riallineare) | v01 (`make_pine_boughs.py --variant dead`: legno sbiancato, cima spezzata; 679 tris, 5,9 m) | n/a | modello ok |
| tree_pine | environment/trees/pine | broken (tronco spezzato, spoglio) | v01 (stile vecchio, da riallineare) | v01 (`make_pine_boughs.py --variant broken`: spaccatura a schegge di legno chiaro; 255 tris, 3,6 m) | n/a | modello ok |
| plant_fern | environment/plants/fern | base | texture v01 (fronda su fondo bianco, `plant_fern_frond_texture_v01.png`) | v01 (8 fronde a cards da `tools/blender/make_plant_cards.py`, 64 tris, ~1 x 0,5 m) | n/a | modello ok |
| plant_grass | environment/plants/grass | base (ciuffo d'erba alta) | texture v01 (`plant_grass_tuft_texture_v01.png`) | — (da rivalutare: candidato a cards provato, si nota poco) | n/a | concept ok |
| ground_grass | environment/ground/grass | base | v01 | texture v01 (albedo/normal/roughness/height) | n/a | completo |
| ground_dirt | environment/ground/dirt | base | v01 | texture v01 (albedo/normal/roughness/height) | n/a | completo |
| ground_forest_floor | environment/ground/forest_floor | base | v01 | texture v01 (albedo/normal/roughness/height) | n/a | completo |
| rock_limestone | environment/rocks/limestone | base (giacimento: masso grande + 3 rocce piccole attaccate; base dei giacimenti di tutti i minerali. v01 = 3 rocce amalgamate, superato) | v02 | v02 (pezzo unico 1,6 m, 4598 tris, texture 512 JPEG, 0,2 MB; 8 punti `Ore` in cavità a pareti ripide con bordo, lungo una vena scavata: minerale incastonato. v01 a cavità morbide superato) | n/a (icona della risorsa calcare a parte) | modello ok |
| rock_limestone | environment/rocks/limestone | stump (moncone dopo l'ultimo colpo: masso v02 schiacciato) | — (dal modello base) | v01 (4598 tris, 1,6 × 1,54 × 0,39 m, stesse texture del base; `make_rock_stump.py`) | n/a | modello ok |
| music_base | audio/music/base | a (orchestrale fantasy: corno, archi, coro maschile) | n/a | v01 (ACE-Step 1.5 XL turbo, 150 s, OGG q6 -16 LUFS; origine nel .txt) | n/a | completo |
| music_base | audio/music/base | b (orchestrale fantasy: violoncello, coro femminile, arpa) | n/a | v01 (come a) | n/a | completo |
| rock_ore | environment/rocks/ore | base (cristalli di minerale dei giacimenti: gruppetto `lump` + scheggia della vena `vein`, senza texture, colore da `ore_crystal.gdshader`: ferro, rame) | n/a (procedurale) | v02 (`tools/blender/make_ore_lump.py`: blocchi tozzi, gruppetto 96 tris, scheggia 24 tris, .obj; v01 a lente liscia superato) | n/a | modello ok (da rifinire: `TODO.md`) |

## Outfit (vestiti)

Indice degli outfit completi: un concept per outfit, un capo per slot, ogni capo con modello e icona suoi. Regole su nomi, capi e rarità: `docs/character.md` → "Outfit: capi, nomi e rarità". Rarità provvisoria (il sistema di rarità di tutti gli oggetti è da fare, `TODO.md`): `common`, `uncommon`, `rare`, `epic`, `legendary`.

| Outfit | Rarità | Materiali e colori | Concept | Testa | Torso | Mani | Gambe | Piedi | Stato |
|---|---|---|---|---|---|---|---|---|---|
| base (di partenza) | common | lana grigio-bruna, lana verde scuro, cuoio bruno, tela di lino grezza | v01 (`art/concept/items/wear/base/`) | `wear_cap_base` | `wear_tunic_base` (con cintura) | `wear_gloves_base` (fasce e guanti senza dita) | `wear_trousers_base` | `wear_boots_base` (con lacci) | concept ok |
| huscarl (armatura pesante) | rare | acciaio scuro e ferro brunito a piastre, cotta di maglia grigia, pelliccia di lupo grigia, cuoio nero | v01 (`art/concept/items/wear/huscarl/`) | `wear_helmet_huscarl` (paraguance, nasale) | `wear_mail_huscarl` (pettorale, spallacci, falde su cotta di maglia, pelliccia) | `wear_bracers_huscarl` (bracciali e guanti a piastre) | `wear_trousers_huscarl` (ginocchiere e schinieri) | `wear_boots_huscarl` (scarpe a piastre) | concept ok |

Una riga per capo (`wear_<capo>_<outfit>`, cartella `items/wear/<outfit>`) si aggiunge qui sotto quando arriva il suo modello:

| Capo | Outfit | Slot | Modello | Icona | Stato |
|---|---|---|---|---|---|
| `wear_tunic_base` | base | torso | concept v01 (capo da solo, maniche a tre quarti); modello v01 (skill `asset-outfit`: mesh pulita dal corpo + colore e normali da TRELLIS.2, 1.730 tris, 512 JPEG) + v02 (`shade_outfit.py`: tinte comuni dell'outfit, ombre di contatto in ORM, sporcizia in basso) + v03 (`shade_outfit.py --rough-only`: ruvidità per materiale nella ORM, cuoio più lucido); + v04 (collo di pelliccia `wear_collar_base`, concept v01: guscio dal corpo + 250 carte di ciuffi fatti con peli veri, `make_fur_tufts.py` + `make_collar.py`, +1.560 tris, PNG 512×256 con alpha) + v05 (il collo sale attorno al collo fin sotto nuca e mento, +504 tris, legato a `B-neck`) + v06 (colore dipinto da UltraTex sulla mesh della v05 dal concept, niente `--lift`; normali, ORM e collo della v05) | v04 (dal modello v05, `render_icon.py --wear`; da rifare dalla v06) | modello ok |
| `wear_trousers_base` | base | gambe | concept v01 (capo da solo: lino beige caldo, sbuffo sopra il ginocchio, polsino a metà polpaccio); modello v01 (skill `asset-outfit`: mesh pulita dal corpo + colore e normali da TRELLIS.2, 1.891 tris, 512 JPEG; nasconde bacino, coscia, stinco) + v02 (`shade_outfit.py`: tinte comuni dell'outfit, ombre di contatto in ORM, sporcizia in basso) + v03 (`shade_outfit.py --rough-only`: ruvidità per materiale nella ORM, cuoio più lucido) | v02 (dal modello v02, `render_icon.py --wear`) | completo |
| `wear_boots_base` | base | piedi | concept v01 (capo da solo: cuoio bruno, lacci incrociati su tutto il gambale, gambale largo sotto il ginocchio); modello v01 (skill `asset-outfit`: mesh pulita dal corpo + colore e normali da TRELLIS.2, 1.650 tris, 512 JPEG; nasconde il piede) + v02 (`shade_outfit.py`: tinte comuni dell'outfit, ombre di contatto in ORM, sporcizia in basso) + v03 (`shade_outfit.py --rough-only`: ruvidità per materiale nella ORM, cuoio più lucido) + v04 (punta rifatta con `boots_toe_fix.py`, colore dipinto da UltraTex dal concept con tinta corretta) | v02 (dal modello v02, `render_icon.py --wear`; da rifare dalla v04) | modello ok |
| `wear_gloves_base` | base | mani | concept v01 (capo da solo: fascia di cuoio lunga mezzo avambraccio con fibbia e rivetti, guanto senza dita); v01 (`asset-outfit`: mesh pulita dal corpo + bake da TRELLIS seed 100, `bake_wear.py --item gloves --hem 0.745 --clearance 0.006 --lift 2.0`, 742 tris, 133 KB; fascia da 0,53 m alle nocche, pollice a metà, non nasconde nulla) + v02 (`shade_outfit.py`: tinte comuni dell'outfit, ombre di contatto in ORM, sporcizia in basso) + v03 (`shade_outfit.py --rough-only`: ruvidità per materiale nella ORM, cuoio più lucido) | v02 (dal modello v02, `render_icon.py --wear --pair`, paio in piedi) | completo (da ricontrollare in gioco) |
| `wear_cap_base` | base | testa | concept v01 (capo da solo: cuffia medievale di feltro grigio-bruno a spicchi, bottoncino in cima, fascia di cuoio piatta all'orlo); v01 (`asset-outfit`: mesh pulita dalla testa + bake da TRELLIS seed 100, `bake_wear.py --item cap --top 1.77 --hem 1.655 --tilt 8 --lift 1.4`, 272 tris, 97 KB; tutta su `B-head`, orecchie scoperte, non nasconde nulla) + v02 (`shade_outfit.py`: tinte comuni dell'outfit, ombre di contatto in ORM, sporcizia in basso) + v03 (`shade_outfit.py --rough-only`: ruvidità per materiale nella ORM, cuoio più lucido) | v02 (dal modello v02, `render_icon.py --wear`) | completo |
