# Frostborn wiki: copia locale per i confronti

Fonte: [Frostborn: Coop Survival Wiki](https://frostborn-coop-survival.fandom.com/wiki/Frostborn:_Coop_Survival_Wiki) (Fandom, scritto dai giocatori, CC-BY-SA). Serve come **termine di paragone** per bilanciamento, risorse, ricette, tempi e potenziamenti; non si copiano oggetti o contenuti, e le nostre quantità le decidono sempre le regole di `docs/balance.md` (`BALANCE ok`).

## La copia locale

- `docs/research/frostborn-wiki/` — **fuori da git** (`.gitignore`), visibile a Grep tramite `.ignore`.
  - `pages/<Titolo>.wiki`: testo di ogni pagina (wikitext); la prima riga dice titolo, link e data dell'ultima modifica.
  - `index.tsv`: titolo, data dell'ultima modifica, file.
- Aggiornarla (o ricrearla su un altro PC): `python -I tools/wiki/frostborn_wiki.py` → `WIKI ok: N pagine` (~1 min, 1,6 MB; 518 pagine il 2026-12-21).
- L'API del wiki (`api.php`) risponde da riga di comando; le pagine HTML del sito invece rifiutano i download automatici (402/403): per vedere una pagina com'è resa si usa il browser integrato.

## Come cercare

- Una cosa precisa: Grep sul nome in `docs/research/frostborn-wiki/pages/` (es. `Pine Log`, `Woodworking Table`).
- Le tabelle sono in wikitext: `{| … |}` con una cella per riga (`|4 minutes`); le schede degli oggetti sono template (`{{Weapon|damage=11|durability=50 …}}`).
- Per categoria: `[[Category:Item]]` (222 pagine), `Craftable` (59), `Weapon` (52), `Furniture` (31), `Armor` (31), `Tables` (29, i banchi), `Blueprint` (28), `Locations` (24), `Resource` (14), `Tool` (10), `Game Mechanics` (8), `Raiding` (7).
- Pagine utili: ogni risorsa (usi, ricette con banco e tempo, combustibile, potenziamenti del villaggio livello per livello, es. `Pine_Log.wiki`), ogni attrezzo e arma (costo, livello richiesto, durabilità, es. `Hatchet.wiki`), i banchi (`Woodworking_Table.wiki`, `Smelter.wiki`…), `New_Heim.wiki` (potenziamenti del villaggio).
- Le date dicono quanto è fresca una pagina: molte sono del 2021, circa 160 del 2026. Un numero vecchio va preso con cautela; se conta, si controlla la pagina online.

## Regola

Per bilanciamento, risorse, ricette, tempi o costi «come Frostborn»: prima la copia locale, il sito solo se la pagina manca o è vecchia. Il numero che usiamo come confronto si annota in `docs/balance.md` con la pagina e la data.
