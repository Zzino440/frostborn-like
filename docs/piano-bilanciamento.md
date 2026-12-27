# Bilanciamento: il piano che resta

Scritto il 2026-12-27 dalla sessione che ha fatto cure e vigore, per chi continua. Finiti i passi, questo file si toglie: quello che vale per sempre va nei documenti d'area.
Branch: `claude/inspiring-lovelace-t3lhnv` (parte da `develop` e ha già dentro gli ingressi dei dungeon del 2026-12-27).

- [x] Cure a gradini e attesa fra una e l'altra → [balance.md](balance.md) → «Cure»
- [x] Vigore per la schivata → [combat.md](combat.md) → «Il vigore»
- [x] Passo 1. Vestiti che si sentono e nemici più duri → [balance.md](balance.md) → «Quanto costa uno scontro», «I re misurati»; meno prevedibili (richiesta dell'utente in corso d'opera) → [combat.md](combat.md) → «Nemici meno a memoria»
- [x] Passo 2. Il finale non si salta → [progression.md](progression.md) → «Le terre» → *Le ultime due porte*
- [x] Passo 3. Ricompense dei dungeon più difficili → [dungeon.md](dungeon.md) → «Ricompense», «Cripte», [balance.md](balance.md) → «Bottino delle rovine»
- [ ] Passo 4. Giro completo, documenti, Notion, canvas
- [ ] Passo 5. Unire con `develop`
- [ ] Per ultimo (richiesta dell'utente del 2026-12-27): animazioni ed effetti giusti per tutti i boss, col Portachiusa come modello ([dungeon.md](dungeon.md) → «Le tre figure delle cripte»)

## Cosa vuole l'utente (parole sue, 2026-12-27)

- «vorrei che insomma fosse **necessario impegnarsi** nel gioco e **voler chiaramente avere equipaggiamento migliore** anche solo nelle zone»; «riesco a fare un sacco di cose anche con equip base»; «passare da un item all'altro sia un vero salto».
- «cerchiamo di rendere più difficile sconfiggere i nemici»; «piacevole ma più complesso, in modo che una persona debba prepararsi».
- «Cercherei però di **consolidare** ciò che abbiamo per ora **senza aggiungere troppa roba** (solo l'essenziale)»; «limitiamoci a bilanciare e rendere più complesso ciò che abbiamo»; «una base solida e ben bilanciata da espandere».
- «Va bene magari mettere **cose che già ci sono come ricompensa dei dungeon più difficili**».
- «per ora va bene che **il finale richieda le cose in modo che non si possa skippare**» (in futuro lo vorrebbe persistente, che spinga a continuare: solo un'idea).
- Cure: «sistemare quelle attuali, soprattutto **senza aggiungerne troppe**».
- «Fammi anche domande se hai dubbi in corso d'opera.»
- «c'è un'altra sessione che sta facendo modifiche e che poi metterà su develop, quindi cercate di tenere in conto ognuno il lavoro dell'altro […] cerchiamo di risolvere i conflitti per bene».

**In sospeso per scelta sua, non farli**: tempra, grandi opere, unguenti per le armi, ragni o creature nuove. **Non farli nemmeno di testa tua**: cure nuove, mosse d'arma nuove per grado, quantità gonfiate.

Regole di sempre: «grind onesto» ([balance.md](balance.md)): mai un muro, mai quantità gonfiate, sempre un obiettivo vicino e uno lontano. E **niente spugne**: con l'arma giusta un nemico comune cade in 2–4 s, uno forte in 4–8 (chi porta il sigillo fino a 11), un re in 60–90. La difficoltà viene da quanto fanno male e da quanto spesso, non dalla vita.

## Passo 1. Vestiti che si sentono e nemici più duri

**Il problema, misurato**: a chi schiva bene l'abito serve poco. Nelle terre arancioni la mano brava perde l'11% di vita col grado giusto e il 12% con quello prima. Nelle rosse, con due gradi in meno, 41% contro 17: si sopravvive ancora.

**La regola, già detta all'utente**: ogni grado di vestiti toglie **15 punti in più** ai colpi (15 · 30 · 45 · 60%, adesso 15 · 22,5 · 30 · 37,5) e i nemici picchiano in proporzione. Chi ha il grado giusto sente poco più di adesso, chi è un grado sotto perde quasi il doppio, due gradi sotto il triplo. In percentuale e non in punti di difesa, perché tanta difesa fissa renderebbe innocui i nemici delle terre verdi riusati più avanti.
Danno subito = max(1, (colpo − difesa) × (1 − riduzione)), riduzione al massimo 75% (`Health.MAX_REDUCTION`).

### Vestiti: `data/items/wear/wear_<pezzo>_<outfit>.tres`

Riduzione (sub_resource `reduction`), da → a. Il grado 1 (`hunter`) non cambia.

| Pezzo | Grado 2: studded, bulwark | Grado 3: explorer, warden, raven | Grado 4: runekeeper, wolf, jarl |
|---|---|---|---|
| helmet | 0,03 → **0,04** | 0,04 → **0,06** | 0,05 → **0,08** |
| coat | 0,075 → **0,10** | 0,10 → **0,15** | 0,125 → **0,20** |
| bracers | 0,03 → **0,04** | 0,04 → **0,06** | 0,05 → **0,08** |
| trousers | 0,045 → **0,06** | 0,06 → **0,09** | 0,075 → **0,12** |
| boots | 0,045 → **0,06** | 0,06 → **0,09** | 0,075 → **0,12** |
| **in tutto** | 22,5 → **30%** | 30 → **45%** | 37,5 → **60%** |

Difesa (sub_resource `defense`): resta 8 / 12 / 16 / 20. Solo la serie del guerriero sale un po', perché resti a −10% di vita persa sul cacciatore:

| Outfit | helmet · coat · bracers · trousers · boots | In tutto |
|---|---|---|
| bulwark | 1,875 · 5,625 · 1,875 · 3,75 · 1,875 → **2 · 6 · 2 · 4 · 2** | 15 → 16 |
| raven | 2,5 · 7,5 · 2,5 · 5 · 2,5 → **2,75 · 8,25 · 2,75 · 5,5 · 2,75** | 20 → 22 |
| jarl | 3,125 · 9,375 · 3,125 · 6,25 · 3,125 → **3,5 · 10,5 · 3,5 · 7 · 3,5** | 25 → 28 |

### Nemici: `data/enemies/enemy_<nome>.tres`, primo tentativo

Il danno è scritto sia nell'`AttackData` (`blow`) sia in ogni mossa (`m_…`): vanno cambiati tutti. Sono numeri di partenza da correggere con le misure, non da difendere.

| Nemico | Danno, da → a | Vita, da → a |
|---|---|---|
| wolf | 24 → 26 | 110 → 120 |
| wolf_alpha | 34 · salto 48 → 37 · 52 | 340 → 370 |
| draugr | 24 → 26 | 170 → 185 |
| draugr_axe | 34 · schianto 43 → 37 · 47 | 360 → 390 |
| wolf_black | 38 → 43 | 220 → 245 |
| raider · archer · wanderer | 42 → 48 | 270 → 300 · 190 → 210 · 270 → 300 |
| raider_chief | 48 · 56 → 55 · 65 | 750 → 830 |
| bear | 50 · 60 → 57 · 69 | 480 → 530 |
| wolf_frost | 56 → 71 | 320 → 360 |
| draugr_frost | 45 · 63 → 56 · 80 | 340 → 380 |
| undead_guard | 55 → 70 | 300 → 330 |
| guard_chief | 68 · 75 → 87 · 97 | 1050 → 1160 |
| king_hunter (Vemund) | 32 · 44 → appena di più, a misura | a misura |
| king_smith (Ketill) | 52 · 73 → 58 · 82; braci (`stay_damage` di `m_embers`) 14 → 15–16 | a misura |
| king_frost (Skarde) | 59 · 73 · 87 → 73 · 92 · 111 | a misura |
| king_nameless | 54 · 61 · 63 · 72 · 81 · 97 → 76 · 87 · 90 · 105 · 120 · 146 | a misura |

- **Cripte** (`data/crypts/crypt_easy|medium|hard.tres`; vale anche per il Portachiusa, che prende da qui): `dead_damage` 25 · 40 · 50 → 26–27 · 46 · 63, `dead_health` 360 · 760 · 840 → 380 · 830 · 920.
- **Tumuli** (`data/barrows/*.tres`): `strength` moltiplica vita **e** danni dei morti nelle stanze. Solo `barrow_nameless` va guardato: 1,5 → circa 1,65.
- Se serve più pressione, prima si accorcia la pausa fra i colpi (`attack_interval` −8/10%), poi semmai si alza la vita.
- Assalti alla base, caccia del branco e viandanti usano questi stessi nemici: si induriscono da soli, vanno solo riprovati.

**Le prime uscite non devono cambiare** (il giocatore ci arriva senza vestiti): le quote che moltiplicano vita e danni scendono di altrettanto.
- `Seasons.FIRST_VISITS` (`game/systems/seasons/seasons.gd`), secondo numero di ogni coppia: pine_forest 0,52 · 0,7 · 0,8 · 0,9 → 0,48 · 0,64 · 0,74 · 0,83; stone_field 0,62 · 0,76 · 0,85 · 0,93 → 0,57 · 0,70 · 0,78 · 0,86.
- `FirstWolves.YOUNG` (`game/world/base/first_wolves.gd`) 0,5 → 0,46.

**Effetti da guardare**: «Scudo di cenere» del tumulo senza fondo (`barrow_depths.gd`, `HELPS`) 0,07 → 0,05, perché la riduzione ora si somma a 60; la runa Isa va bene com'è (tetto 75%); il giuramento «Petto nudo» pesa di più (rimisurare «Quanto pesa un giuramento»); l'infuso del berserkr toglie 15 punti di riduzione (`test_cooking.gd` si aspetta il 10–25% di danno in più); «Armature per tipo» va rimisurata coi numeri nuovi.

### Come si misura, e dove si vuole arrivare

`fight_cost.gd` per i gruppetti, `king_arena.gd` per i re (comandi in fondo). Prima di scrivere i file si prova coi moltiplicatori `--life=` e `--hurt=`.

Vita persa per gruppetto, **prima** di questo passo (solo Attacco · mano normale · mano brava, %):

| Terre | Grado giusto | Un grado sotto |
|---|---|---|
| **Verdi** (hunter, spear_bone, liv. 6) | draugr 19·5·2; 2 draugr 44·12·2; 3 draugr 63·19·10; 2 lupi 24·12·2; 3 lupi 41·12·5; capobranco+lupo 53·9·5; draugr con ascia+draugr 73·26·14 | — |
| **Arancioni** (studded, sword_steel, liv. 12) | orso 53·27·16; 2 lupi neri 51·19·6; 3 lupi neri 80·16·19; 2 predoni 52·11·0; 2 predoni+arciere 88·22·4; capo+predone 108·39·23 | hunter e spear_bone: 80·32·14; 105·32·12; 165·48·8; 96·18·5; 128·73·18; 173·59·16 |
| **Rosse** (explorer, sword_warden, liv. 18) | 3 lupi del gelo 73·22·11; 3 draugr di brina 98·22·18; 2 guardiani 39·18·14; 2 guardiani+draugr di brina 82·47·25; capitano+2 guardiani 139·66·19 | hunter e spear_bone (due gradi sotto): 214·87·46; 205·89·33; 113·45·28; 192·113·74; 364·186·24 |

Medie: arancioni normale 22 → 44, brava 11 → 12; rosse normale 35 → 104, brava 17 → 41.

**Traguardi** (medie):

| Terre | Grado giusto | Grado sotto |
|---|---|---|
| Verdi | circa +15% su adesso | — |
| Arancioni | normale ~30, brava ~14 | normale ≥ 60, brava ≥ 22 |
| Rosse | normale 40–43, brava ~21 | un grado sotto: normale 70–80; due: oltre 110 |

**Re** (abilità 0,6, una dozzina di semi per riga):

| Chi | Vittorie volute |
|---|---|
| grado giusto | 60–75% |
| un grado sotto | 20–30% |
| due gradi sotto | quasi mai |
| Vemund col vestito da cacciatore | 50–60%; col grado 2 80–90% |

Prima, con cure e vigore nuovi e i re vecchi: Vemund contro hunter e spear_bone, livello 7, `--cures=salve_base:4,bandage_base:4,meat_roast:3`: 6 vittorie su 6 in 60–105 s. Ketill, livello 14, `--cures=bandage_base:6,stew_hunter:3,salve_base:4`: 3 su 6 con hunter e spear_bone, 6 su 6 in 74–96 s con studded e sword_steel. Skarde e il Senza Nome sono da misurare prima e dopo.

**Partite intere** (`play_bot.gd`), prima: primo re dopo 33 e 52 minuti; partendo dall'atto 3 il finale arrivava in 45–58 minuti col focolare ancora al gradino 5, nessun pezzo epico, i Picchi di ferro mai visitati, zero morti. Dopo i passi 1 e 2 si vuole: una o due morti a partita, vestiti del grado giusto prima di ogni re, focolare al 6 e tutte e due le terre rosse prima del finale, nessun blocco.

**Prove**: `check_character.gd` → `CHECK ok` dopo aver toccato i capi; `balance_report.gd` → `BALANCE ok`; poi gear, armor_kinds, upgrade, wolf, bear, draugr, enemies, packs, raid, hunt, lord, crypts, barrow, coffin, gatekeeper, wanderers, cooking, oaths, first_minutes, blows. Le prove che hanno numeri scritti a mano si aggiornano al dato vero, non si allentano.

## Passo 2. Il finale non si salta

Deciso così, sempre senza muri:

1. **Il Tumulo del Gelo (Skarde), la prima volta, vuole i sigilli di tutte e due le terre rosse**: tre come oggi, ma almeno uno dalla Foresta morta (`place_dead_forest`) e uno dai Picchi di ferro (`place_iron_peaks`). Vale anche il sigillo preso in una cripta di quella terra.
   - Si ricorda in `Progress.firsts` con la chiave `"seal:<id della terra>"`: nessun campo nuovo nel salvataggio.
   - **I salvataggi di prima non si bloccano**: chi ha già tre sigilli rossi, o il tumulo già aperto, e nessuna chiave `seal:` le riceve tutte e due al caricamento (`test_old_save.gd`).
2. **La porta del Senza Nome vuole il focolare al gradino 6** («Fuoco delle rune»), oltre ai tre re e ai sigilli: campo nuovo in `PlaceData`, accanto a `kings_needed` (es. `hearth_needed`). Non è un muro: il gradino 6 chiede Ketill, 10 assi dure, 6 lingotti di rame e 5 argento, cose che a quel punto si hanno. Il gradino 7 chiede Skarde, quindi non si può pretendere.
3. **Si dice sempre cosa manca**, con le parole che il gioco usa già: scheda del tumulo («Sigilli 2/3 · ne manca uno dai Picchi di ferro»), mappa del mondo, scheda del re in Eroe, segnatore della saga.

File: `game/systems/progress/progress.gd` (`SEALS_FIRST`, `SEALS_AGAIN`, `is_open`, `why_closed`, `seals_of`, `add_seal(ring)`, `seals_needed`, `open_barrow`, `firsts`), `game/world/enemies/seal_bearer.gd` (`hand_over(ring)` deve sapere anche la terra; `needed`, `where`), `game/world/crypt/crypt_log.gd` (`beaten`, `wants_seal`), `game/world/barrow/barrow_log.gd` (`open_door`), `game/world/world_map/barrow_card.gd`, `world_map.gd`, `place_data.gd`, `game/ui/hero/king_card.gd`, `game/systems/saga/saga.gd` (`next_king`), `game/systems/saga/catalog.gd` (copie leggere dei luoghi: il campo nuovo va anche lì), `game/ui/cheat/cheat_panel.gd` (i cheat devono poter aprire tutto).
Giocatore automatico: `play_bot.gd` → `_ready_barrow` (guardare anche il focolare) e `_choose_place` (andare nella terra rossa di cui manca il sigillo).
Prove: foundation, barrow, barrow_ways, seal_bearer, progression, zones, saga, crypts, oaths, old_save, world_map, screens.

## Passo 3. Ricompense dei dungeon più difficili, con cose che ci sono già

- **Skarde e il Senza Nome non hanno un pezzo loro** (`uniques` in `data/barrows/barrow_*.tres`; Vemund dà la spada di ferro, Ketill il suo martello). Si danno armi epiche che esistono: `barrow_frost` → `weapon_axe_runekeeper`; `barrow_nameless` → `weapon_sword_runekeeper` e `weapon_spear_runekeeper`. Arrivano entro cinque discese (`BarrowLog.unique_due`, `PITY`).
- **I bracieri accorciano l'attesa del pezzo**: ognuno acceso conta come una discesa a vuoto in più. Chi sceglie la strada dura è premiato prima.
- **Tumulo senza fondo**: ai piani dei re `_king_loot()` usa i dati del Senza Nome, quindi coi suoi `uniques` comincia a darli anche lì: controllare che non piovano armi.
- **Cripte rosse** (`crypt.gd` → `_dead_loot`): una volta su quattro un pezzo pronto con `ChestLoot.find_gear(3, ChestLoot.now(), rng)`, come i bauli buoni. Mai la giacca, mai un doppione: ci pensa già `ChestLoot`.
- `PlaceData.king_loot` deve dire le stesse cose di `BarrowData` (lo controlla `test_progression.gd`); aggiornare la scheda del tumulo se mostra il pezzo.
- Attenzione a dove si scrive nei `.tres` dei tumuli: `uniques` dopo `rooms = 4` e prima di `sleepers`, la sua `ext_resource` in alto con le altre.
- Prove: barrow, progression, rewards, crypts, feats; `balance_report.gd`.

## Passo 4. Giro completo, documenti, Notion, canvas

- Giro completo delle prove (si toccano nemici e vestiti: serve). `test_gather_walk` cade già prima di questo lavoro su «pickup_fiber: anello di 0,90 m»: è il ciuffo di fibre nuovo, non un guasto nostro.
- `docs/balance.md`: «Quattro gradi di equipaggiamento» (difesa e riduzione), «Armature per tipo», «Armi», «Quanto costa uno scontro» (fasce e tabella), «Quanto pesa un giuramento», «Viandanti», «I re misurati». `docs/combat.md`: numeri dei nemici. `docs/gameplay.md`: «Nemici: gradini», focolare. `docs/dungeon.md`: «Ricompense», tumulo senza fondo, cripte. `docs/progression.md`: anelli, portasigillo, tabella di marcia. `docs/ui.md` se cambia una scheda. `docs/ARCHITECTURE.md`, `TODO.md`, una riga in `CLAUDE.md`.
- **Notion**, «Difetti gioco» (https://app.notion.com/p/Difetti-gioco-44028f36105d80a68085dd7311ac7c09): una riga per punto risolto con cosa si è scelto, mai spuntare quello che l'utente non ha provato.
- **Canvas della UI** (indirizzo in `CLAUDE.md`): riportare le tacche del vigore sulla Schivata e le cure che si scuriscono, scheda «Esplorazione». Se è in sola lettura, dirlo.
- Riepilogo per l'utente: cosa cambia giocando, i numeri prima e dopo, cosa provare con F5, cosa è rimasto fuori. Ricordargli di ricaricare il progetto nell'editor prima di salvare.

## Passo 5. Unire con `develop`

- Prima di ogni push: `git fetch`, e se `develop` è andato avanti si unisce **nella propria branch** e si riprovano le aree in comune. Niente rebase né push forzati.
- La sessione degli ingressi dei dungeon è già su `develop` (9d061e4) e già dentro questa branch. File in cui è facile incrociarsi: `player.gd`, `data/barrows/*.tres`, `data/crypts/*.tres`, `enemy_king_nameless.tres`, `barrow.gd`, `crypt.gd`, `crypt_log.gd`, `world_map.gd`.
- Portare la branch su `develop`, fare una versione o toccare `main`: solo quando lo dice l'utente.

## Strumenti

`G` = eseguibile di Godot 4.7.2 (su Windows `Godot_Game_Engine_4.7.2_console.exe`).

```bash
# Quanto costa uno scontro. Terre in parallelo, 4-5 prove a riga: con meno i numeri ballano di un terzo.
timeout 590 $G --headless --fixed-fps 60 --path . --script tools/godot/fight_cost.gd -- arancioni --runs=5
#   --gear=hunter,hunter,hunter  --weapon=weapon_spear_bone   (un grado sotto)   --hands=normale,brava
#   --life=1.1 --hurt=1.15   (prova senza toccare i file)     --group=bear       --tireless (senza vigore)

# Un re, un seme per lancio.
timeout 400 $G --headless --fixed-fps 30 --path . --script tools/godot/king_arena.gd -- --king=smith --gear=studded \
    --level=14 --weapon=sword_steel --cures=bandage_base:6,stew_hunter:3,salve_base:4 --skill=0.6 --seed=1

# Una partita intera; --from=2..4 parte da un atto avanti.
timeout 1500 $G --headless --fixed-fps 30 --path . --script tools/godot/play_bot.gd -- --new-game --minutes=90 --seed=2

GODOT=$G JOBS=4 tools/godot/run_tests.sh [parole]
```

- Prove lanciate insieme: ognuna con la sua `HOME` e `XDG_DATA_HOME` (su Linux), se no scrivono nello stesso salvataggio.
- Su Linux Godot ogni tanto si chiude da solo («Aborted» o segnale 11, un suo filo interno): la prova si rilancia da sola prima di cercare un guasto. `play_bot.gd --seed=1` lo fa sempre: usare 2 e 3. `--from=2` a volte non stampa niente per un quarto d'ora: usare `--from=3`.
- `fight_cost.gd` spegne il 3D: lì `can_dodge()` è sempre falso, si guarda `_can_dodge()`.
- **Nel cloud** il progetto arriva coi puntatori di Git LFS: si scarica Godot per Linux dalle release di GitHub (`Godot_v4.7.2-stable_linux.x86_64.zip`), si fa una **copia** del progetto nella cartella di lavoro, lì `git lfs pull` e `$G --headless --path . --import` (qualche minuto), e si prova sempre nella copia. L'errore «DoubleSlider» durante l'import è dell'addon del terreno e c'è da prima. Le icone si rendono col modulo `bpy` 5.3.1 di pip (più `libegl1 libgl1-mesa-dri mesa-vulkan-drivers libgles2`).
- Sul PC dell'utente: `tools/godot/pc_room.sh` prima dei lavori pesanti e `tools/godot/godot_bg.sh` se serve una finestra.
