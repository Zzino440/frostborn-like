# Passata finale dell'outfit

## Passata finale dell'outfit (dopo tutti i capi; per gli outfit nuovi da decidere)

**Stato (2026-12-13): fatta una volta, sull'outfit `base`, prima di UltraTex.** Dava tre cose: ombre di contatto tra
i capi (AO), tinte comuni per materiale (ricolore) e ruvidità per materiale. Da quando il colore viene da UltraTex:
- il **ricolore non si usa**: sovrascrive il colore di UltraTex (le tinte comuni vengono dal concept dell'outfit);
- **ruvidità e metallo** arrivano dalle mappe di UltraTex (`--orm`, `colore-ultratex.md`);
- le **ombre di contatto tra capi** per un outfit colorato da UltraTex non hanno ancora un comando provato: **da
  decidere con l'utente** al primo outfit nuovo completo (`TODO.md`). Non lanciare la passata intera su un outfit
  nuovo senza chiederlo.

Quello che segue è il metodo com'è stato usato sull'outfit `base`.

Ogni capo è cotto da solo: sembra appoggiato sugli altri e le tinte non si parlano. `tools/_archivio/blender/shade_outfit.py`
(deciso con l'utente il 2026-12-11, outfit `base` v02) riparte dalle `_vNN_hires.glb` **senza toccarle**:
1. tutti i capi sul corpo, AO a distanza corta (5 cm) cotta due volte per capo: da solo con la pelle scoperta e con
   gli altri capi; l'ombra che arriva dagli altri capi è tenuta leggera (`CROSS_FLOOR` 0,80);
2. ricolore per materiale (maschere in `masks`) verso le tinte comuni dell'outfit (`PALETTES[<outfit>]`, sRGB HSV,
   decise con l'utente) + sporcizia che cresce verso terra (`DIRT`);
3. AO nel canale R di una texture ORM (G ruvidità): Godot la importa come AO con `ao_light_affect` 0, cioè scurisce
   solo la luce ambiente. Scelta dell'utente dopo la prova A/B: col colore moltiplicato (`--ao-in color`) di giorno è
   uguale, ma in pieno sole sembra dipinto e al buio non cambia.

```
blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/_archivio/blender/shade_outfit.py -- \
    Z:/…/art/blender/items/wear/<outfit> Z:/…/art/_inbox/wear_outfit_<outfit>_shade [--outfit <outfit>] [--ver v02]
# poi, per ogni capo: slim_model.py <…_v02_hires.glb> <…_v02_slim.glb> --tex 512
```
~1,5 min la prima volta (AO e quote in `_work/`), poi `--compose-only` rifà tinte e intensità in ~20 s. Il log
`SHADE <capo> tinte: <materiale> %…% h…→… s…→… v…→…` dice quanta texture è finita in ogni materiale: se un materiale
prende la parte sbagliata (es. cintura dentro la lana) correggi `masks`. Controllo in Godot con `character_viewer`
(`--outfit=<outfit>` e un capo da solo con `--wear=…`, viste `front,threequarter,back` e `game`), confronto
col prima. Poi approvazione come al passo 7 di `SKILL.md` (vNN nuova), e le icone vanno rifatte dalle `_v02_hires.glb`.
Per un outfit nuovo: aggiungi la sua voce in `PALETTES`, i suoi materiali in `masks` e i suoi `HIDES`.

**Attenzione al corpo:** la passata completa riparte da `--src-ver` (default `v01`), cioè dalle hires dei capi **sul
corpo per cui sono nate** (`base`: v04). Se nel frattempo i capi sono stati portati su un altro corpo con
`refit_wear.py` (`base`: v02 sul v07), la passata completa rifarebbe la forma vecchia: o rifai prima il refit delle
hires v01, o usa una passata solo-texture come quella qui sotto.

**Ruvidità per materiale (canale G della ORM):** `ROUGH` (lana/feltro 0,95, lino 0,90, cuoio 0,62, altro 0,80) e
`LEATHER_WORN` (cuoio più chiaro = consumato = più lucido, fino a −0,12), dalle stesse `masks`. Nella passata completa
è già dentro. Su capi già passati (e già portati sul corpo nuovo) si rifà solo il G:
```
blender.exe --background --factory-startup --python tools/_archivio/blender/shade_outfit.py -- \
    Z:/…/art/blender/items/wear/<outfit> Z:/…/art/_inbox/wear_outfit_<outfit>_material --rough-only --src-ver v02 --ver v03
```
Le maschere si calcolano sul colore **prima** del ricolore (`--mask-ver v01`, stesse UV): sul colore già ritinto la
tunica risultava per metà cuoio. In Godot il materiale importato deve avere `roughness` 1 con la texture sul canale G.

**Capelli e barba** non passano da `bake_wear.py`: `tools/blender/bake_hair.py` (concept unico su testa-manichino grigia,
allineamento a punti fissi, gusci dalla testa densa tagliati lungo una curva, `skin_stubble.npy` per la pelle). Comandi,
numeri e problemi nella skill `asset-hair`.
