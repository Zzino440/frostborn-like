# Outfit scolpito da script: le vesti lunghe

Dal 2026-12-28, col primo outfit del mago (`seer`, «del veggente», nel gioco dallo stesso giorno). La forma e il colore li scrive
uno script a volumi (`tools/sculpt/`, lo stesso metodo dei nemici delle cripte e degli zaini), poi pesi, prova nei gesti, `WEAR` e
viewer sono quelli della strada principale. Senza crediti, senza 3D Builds, senza passi a mano: 75 secondi dall'inizio alla fine.

**Quando**: vesti lunghe, tuniche, mantelle, strati di stoffa che si aprono e si sovrappongono. Pieghe, orli, spacchi e rovesci
vengono da soli. **Quando no**: cuoio aderente, piastre, maglia, metallo lavorato → `3dbuilds.md`, dove base e pezzi ci sono già.

## File

| File | Cosa contiene |
|---|---|
| `tools/sculpt/gown.py` | la **base**: sezioni del corpo v10 più gonna lunga (`ROBE`), tunica sotto (`TUNIC`), manica larga (`BELL`), cappuccio (`HOOD`), stivale, guanto; braghe, stivali e guanti già fatti; gli attrezzi per la stoffa |
| `tools/sculpt/<outfit>.py` | i pezzi dell'outfit (`seer.py` è l'esempio): forma, colore, `PARTS`, `furs()` |
| `tools/wear_3dbuilds/outfit_<outfit>.py` | la ricetta: capi, pezzi, da chi prendono i pesi, pelo, prova nei gesti |

Attrezzi di `gown.py`: `cloth` (una stoffa da superficie e orlo), `half` (metà da specchiare), `back_of` (il rovescio da non disegnare),
`folds`, `weave`, `fuzz` (peluria: va dove la stoffa gira, i fili di `weave` lì sembrano vene del legno), `groove`, `thread`,
`herring` (punto a spina), `sewn`, `plait` (treccia nel cuoio), `strokes` e `RUNES`, `stave`, `wool`, `fabric`, `leather`, `tablet`
(fascia a rombi) con `ribs`.

## Passi

1. **Riferimento e differenze**: come nella strada principale (`3dbuilds.md` → «2.»), stesse regole dell'utente: braccia coperte, guanti a
   cinque dita, niente armi addosso, niente nomi di giochi nei prompt.
2. **Forma e colore insieme**: `<outfit>.py`, copia di `seer.py`. Per pezzo: `<pezzo>_outer` (dove sta la superficie), `<pezzo>_edge` (dove
   finisce, negativo dentro), `<pezzo>_paint` (tinta, ruvidità, metallo). In `PARTS`: forme e materiali, scatola, passo, triangoli, atlante.
   Si costruisce sempre tutto insieme (~50 s).
3. **Ricetta**: `outfit_<outfit>.py`, copia di `outfit_seer.py`.
4. **Un comando**: `bash tools/wear_3dbuilds/outfit.sh <outfit>` (passi `sculpt`, `weights`, `test`, `export`; dal passo che si vuole in poi). Vede da
   solo che c'è `tools/sculpt/<outfit>.py`. Fuori dal PC: README → «Fuori dal PC».
5. **Cosa deve dire**: `WEAR ok` per ogni capo; nessuna riga `  ! <pezzo>: buco o fessura`; le righe `LOW` coi triangoli rispetto alla guida.
6. **Guardarlo**: accanto agli outfit dello stesso grado che sono nel gioco, con la luce del gioco, davanti, dietro, dalla camera di gioco; poi da
   vicino in corsa, camminata e colpi (`pose_shots.gd`) e il filmato intero (`film.gd`). La prova `TEST` conta quanto si attraversa, non dice se si
   vede: i difetti veri li hanno trovati le foto.
7. **Ok dell'utente** su forma, colore e movimento insieme (qui escono insieme), poi `SKILL.md` → «Finitura».

## Le lunghezze

L'orlo sta **fra il 35% e l'80% dalla caviglia al ginocchio** (`ROBE` in `tools/blender/wear_rules.py`): sotto la cima degli stivali, così le braghe non si
vedono mai, e sopra il collo del piede. A mezzo ginocchio no: la gamba che si piega lo buca. `wear_check.py` lo controlla.

## Pesi delle stoffe che pendono

Non c'è simulazione: ogni stoffa segue le ossa, e di chi è figlia si decide qui.

| Pezzo | Come | Perché |
|---|---|---|
| gonna aperta davanti | `share`: davanti ogni lembo segue la sua coscia, dietro si passa in mezzo | i lembi si aprono col passo |
| dalla coscia allo stinco | `long`: un passaggio **lungo**, dietro da mezza coscia (z 0,85) al polpaccio (0,40) fin quasi tutta stinco, davanti metà coscia e metà stinco | dietro la stoffa sta a 15 cm dalla gamba: passando in 10 cm, a ginocchio piegato si accavallava su se stessa e l'orlo sembrava strappato |
| tunica fra le gambe | `closed`: in alto passa presto alla coscia (±13 cm), in basso i due lati vanno insieme | in alto la coscia che sale esce all'inguine; in basso il telo si attorciglia |
| tunica sotto i lembi della gonna | `like="skirt"`, `near=(.03,.06)`: dove è coperta prende i pesi del lembo | negli affondi ne usciva un angolo in mezzo alla veste (83 punti fuori, ora 9) |
| nastro sopra la tunica (stola) | `plank`: i pesi dei due bordi alla stessa quota, in mezzo dritti da uno all'altro | resta un nastro piatto invece di accartocciarsi |
| stoffa a due facce | `both` (metri): dentro e fuori, nello stesso punto, stessi pesi | piegandosi la faccia di dentro bucava quella di fuori |

Prima di ricostruire tutto per cambiare un peso, `outfit.sh <outfit> weights` (25 s).

## Pelo attorno al viso

Mai scolpito a riccioli: ridotto e dipinto sembra una fila di perline (utente: «riusciamo a fare meglio il pelo?»). Frange e ciuffi veri
(`fur_cards.py`), **tre giri** attorno all'orlo, ognuno col suo angolo: uno all'indietro sulla stoffa (`loose`, solo ciuffi), uno dritto in
fuori col rotolo sotto (`lining` falso: niente fodera verso il viso), uno verso il viso (`loose`). Lunghezze 31, 30 e 25 mm, un ciuffo ogni 13–26 mm (`every`).
Le linee le scrive `furs()` in `<outfit>.py`; l'atlante dell'outfit è `art/wear_bases/fur/<ID>_fur_color.png`, un po' più caldo del bianco: in ombra il neutro
vira all'azzurro.

## Problemi noti

- **Strisce scure, o un triangolo liscio che copre gallone e cuciture, dove la stoffa si piega** (ginocchia, gomiti): è il **rovescio**. In gioco i materiali
  sono a due facce, quindi dove il rovescio manca si vede il retro del dritto, col suo gallone; una fodera vera invece, piegandosi, passa davanti ai triangoli
  grandi del dritto. Si toglie tutto (`UNSEEN` + `back_of`) tranne un risvolto di 6 mm all'orlo nelle stoffe che si piegano (gonna, tunica, maniche), 3 cm dove
  stanno ferme. Allontanare la fodera invece di toglierla non bastava.
- **Buchi e fessure dopo aver tolto il rovescio**: il taglio fra facce tenute e tolte fa i denti, e riducendo un dente si apre in una fessura
  lunga. Ora `even` lo liscia, `sew` cuce quello che resta e `build.py` avvisa col punto. `back_of` guarda due cose insieme (da che parte guarda la faccia e quanto
  sta sotto il dritto): una sola inganna sui gradini.
- **Macchia nera sull'orlo di un gallone**: lì la normale della forma guarda di lato. Sui pezzi in `UNSEEN` vince quella della faccia grande; penne e
  nastri vanno in `SHEETS`, dritti fino in fondo.
- **Fondo delle pieghe nero in gioco**: `SHADE = .32` (chiari e scuri del mago); con 0,12 sull'abbottonatura restava una tacca nera.
- **Una stoffa buca quella sopra solo correndo**: prima di toccare i pesi, guardare se quella di sotto serve lì. Coperta sempre → si toglie (`UNSEEN` con una
  funzione sua: la tunica sotto la stola); coperta quasi sempre → rientra di 7–9 mm e perde le pieghe in quel punto.
- **Una macchia in movimento, e non si sa di chi è**: prima di correggere, `outfit_ray.py` con le stesse parole della foto dice pezzo, faccia e triangolo di
  quel pixel. Qui i sospetti a occhio erano sbagliati due volte su tre (braghe e tunica, ed era sempre il rovescio della stoffa sopra).
- **Difetti che si vedono solo da dietro o negli affondi**: il fermo, il fianco e la corsa di fronte non li mostravano. Sempre anche `chestback` in corsa, piccone,
  affondo, raccolta e seduto.
- **Una caviglia nuda in cima allo stivale** (`pelle fuori dal capo`): l'orlo delle braghe va 3–4 mm più largo sotto gli stivali.
- **Il giro della manica si apre dietro** col braccio in avanti: lì la veste entra 2–3 cm di più sotto la manica.
- **Uno spiraglio sotto il cinturone quando si china** (piccone, raccolta): il cinturone sale col busto e il corpino finiva poco sotto. Dietro il corpino
  scende 6 cm dentro la gonna e lì sta 1 cm più stretto.
- **Le braghe che spuntano dalla gonna dietro** (natiche, retro della coscia): 8 mm di braghe in meno e 7 mm di gonna in più in quel punto. Prima la forma, poi i pesi.
- **Stivali nell'icona col fondo tappato**: il tappo che chiude la cima serve solo nel gioco; per l'icona si toglie (`tools/blender/open_boots.py -- <stivali.glb> <aperti.glb>`), sennò si vede un disco piatto.
- **Una scarpa che sembra una pantofola a punta** (l'utente, 2026-12-29: «meno a punta e più naturali»): non due capsule fuse, ma la **pianta** disegnata dalle
  misure del piede vero (`FOOT` in `stag.py`: avanzamento, centro, larghezza, altezza), punta tonda e più lunga dal lato dell'alluce, suola a parte col bordo cucito.
- **Una pelle appesa sopra la gonna si buca correndo**: niente gonna dove la pelle la copre sempre (`skirt_unseen`), e alla pelle gli stessi pesi della gonna (`skirt=True`, `fix=long`), non quelli presi dalla gonna.
- **Pelo che copre fermagli e gioielli**: ciuffi a zero attorno al gioiello (`clear` in `furs()`) e gioiello 2–3 cm fuori dal guscio.
- **Corna, piume o punte alte sulla testa**: misurare quanto passa vicino l'arma nei gesti della classe prima di chiudere la forma; col cervo il bastone le attraversava in tre gesti. Meglio spostare l'arma di qualche centimetro nel gesto (vale per tutti) che rimpicciolire la forma.
- **Capo che arde** (epico della brace, 2026-12-29): la pittura restituisce anche il calore (quarto valore, 0–1); `outfit_sculpt.py` ne fa `tex/<capo>_glow.jpg` coi colori della brace, `export.py` la collega all'emissione, `finish_wear.py` la comprime e in gioco `CharacterModel` la fa respirare. Poca: crepe rade e orli; se copre più di un decimo del capo sembra lava. Sotto l'emissione il colore va scurito, o di giorno viene salmone. Si guarda anche di notte.
- **Corona o punte sulla testa**: dritte e regolari; lingue curve e rosse sembravano una cresta di gallo (l'utente). Prova veloce del solo cappuccio: un modulo con le sole parti dell'atlante `helmet`, 25 s.
- **Restano**: in capriola, da seduto e negli affondi più larghi cosce e veste si attraversano per un attimo; correndo un nastro lungo si torce un po'.
