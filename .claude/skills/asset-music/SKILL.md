---
name: asset-music
description: Crea la musica di sottofondo di una mappa (base, zona, dungeon…) con ACE-Step 1.5 XL in ComfyUI: chiede stile e reference, genera i candidati con strumenti reali e resa "umana", fa il ritocco più naturale, converte in OGG e la mette nella scaletta del nodo Music della mappa. Usala quando l'utente dice "fammi una colonna sonora", "musica per la zona …", "nuovo brano", "una canzone come …", "rifai questa più umana", "variante di questo brano", "ho una reference musicale", anche senza nominare la skill.
---

# asset-music

Flusso provato sulla base (`music_base_a/b_v01`, 2026-12-09). Prefisso `music_<mappa>`, cartella `assets/audio/music/<mappa>/`.
Indicazioni di suono, tag di riferimento e frasi: `art/style-guide.md` → "Musica (ACE-Step)". Leggila prima di scrivere i tag.
Sono indicazioni, non divieti: il riferimento sono i due brani della base v01, e la skill non deve impedire di ottenere brani come quelli.

**Via esterna (Lyria / app Gemini, provata sul bosco di pini 2026-12-16):** se l'utente genera lui con un'altra IA, scrivi il prompt come da style guide → "Via esterna", poi misura il file che ti manda (non puoi ascoltarlo: `ebur128` per LUFS e LRA, `showspectrumpic` per culmini, tagli e pulsazioni, durata e finale) e chiedi a lui il giudizio sul timbro. Approvazione e Godot come ai passi 4–5, con il prompt nel `.txt`.

## 1. Chiedere sempre, prima di generare
Due domande, anche se la richiesta sembra chiara (AskUserQuestion):

**Stile.** Proponi il default e fallo precisare:
- default: orchestrale fantasy nordico, come le colonne sonore di Skyrim e Crimson Desert;
- dove suona (mappa, momento: esplorazione calma, base, notte, dungeon, combattimento);
- umore (sereno, malinconico, solenne, misterioso, teso), intensità (sottofondo leggero / più presente);
- strumenti desiderati o da evitare (coro sì/no, voce solista sì/no), tempo indicativo, durata (default 150 s).
Con le risposte scrivi i tag sulla struttura di quelli della base v01 (style guide), adattando stile, umore, luogo e strumenti; aggiungi le frasi di resa umana e di fusione se servono. Mostra all'utente i tag prima di lanciare.

**Reference.** Chiedi se ha un brano di riferimento:
- **nessuna** → testo → musica (passo 2a);
- **un brano di terzi** (es. un pezzo di una colonna sonora) → brano **nuovo** che ne prende il colore (passo 2b, denoise ≥ 0,75);
- **un nostro brano** (già in `assets/audio/music/` o un candidato) → **versione modificata** (passo 2b, denoise 0,55–0,65);
- oltre al file, chiedi cosa gli piace di quella reference (strumenti, umore, ritmo): va nei tag, perché è ciò che resta quando il denoise è alto.
Su un brano di terzi mai denoise sotto 0,75: il risultato dev'essere un brano diverso, non una copia ritoccata. Se all'ascolto ricorda la melodia originale, scartalo e rigenera con denoise più alto.

## 2. Generare i candidati
1. `server_info` (comfy-mcp): `server.running` true; se no chiedi all'utente di avviare ComfyUI da Comfy Desktop e fermati.
2. Tag in `art/_inbox/music_<mappa>/tags.txt` (una riga). Per togliere qualcosa non scrivere "no …" (non c'è prompt negativo): smetti di nominarlo.
3. **2a — da testo**, 3 candidati con seed diversi (e, se serve, 2 varianti di strumenti):
   `python comfy/tools/prep_music.py t2m --tags-file art/_inbox/music_<mappa>/tags.txt --prefix audio/frostborn-like/music_<mappa>_cand1 --seed <nuovo> --bpm 70 --key "D minor" --out comfy/output/music_cand1.json`
   **2b — da reference**: `python comfy/tools/prep_music.py a2a --audio <file reference> --denoise <0.55–0.85> --tags-file … --prefix … --seed … --out …` (la durata si legge dal file).
4. `validate_workflow` → `run_workflow(wait=False)` per ognuno → `job(action="wait")` (~3 min a brano su RTX 5070; il primo carica i modelli).
5. File in `Z:/Comfy-Desktop/ComfyUI-Shared/output/audio/frostborn-like/`: copiali in `art/_inbox/music_<mappa>/` e mandali all'utente (SendUserFile, `display: attach`) con una riga per candidato (strumenti, tempo, tonalità). In `art/_inbox/music_<mappa>/prompt.txt` annota tag, seed, bpm, tonalità, cfg, temperature, denoise, prompt_id.
6. Chiedi quale tenere. Se nessuno va, chiedi cosa non va (meccanico, strumento che sovrasta, troppo cupo…) e usa la leva corrispondente della style guide ("Leve se un risultato non va"), solo su quel problema.

## 3. Ritocco "più umano" (sempre, sul candidato scelto)
`python comfy/tools/prep_music.py a2a --audio art/_inbox/music_<mappa>/<scelto>.flac --denoise 0.55 --seed <stesso> --tags-file <tags con MUSIC_HUMAN_A2A in più> --prefix audio/frostborn-like/music_<mappa>_<x>_human --out comfy/output/music_human.json`
Fai anche 0,45 (più vicina all'originale) se l'utente vuole confrontare. Manda originale e ritocco: sceglie lui (alla base ha scelto il ritocco 0,55 per A e l'originale per B).

## 4. Approvare
**Solo con ok esplicito.**
1. Converti in OGG normalizzato:
   `ffmpeg -y -i <scelto>.flac -af loudnorm=I=-16:TP=-1.5:LRA=11 -ar 48000 -c:a libvorbis -q:a 6 assets/audio/music/<mappa>/music_<mappa>_<a|b|c…>_vNN.ogg`
2. Accanto, `music_<mappa>_<x>_vNN.txt`: modello, durata, bpm, tonalità, seed, cfg, temperature, tag di ogni passaggio, denoise, reference usata, file sorgente, comando di conversione (formato dei `.txt` della base).
3. Righe in `art/catalog.md` (`music_<mappa> | audio/music/<mappa> | <x> (descrizione) | n/a | vNN (…) | n/a | completo`).
4. Svuota l'inbox: `Get-ChildItem -LiteralPath <dir> -File | Remove-Item`, poi la cartella.

## 5. Godot
1. `"<Godot console exe>" --headless --path . --import` (percorso in CLAUDE.md). Gli OGG restano senza loop: la scaletta la gestisce `MusicPlayer`.
2. Nella scena della mappa aggiungi gli OGG all'array `tracks` del nodo `Music` (`MusicPlayer`, `game/systems/audio/music_player.gd`); se la mappa non ha il nodo, crealo come nella base (`game/world/base/base.tscn`).
3. Verifica headless: script nello scratchpad (`extends SceneTree`) che istanzia la scena, controlla `tracks.size()`, e un secondo che fa `seek` a fine brano e stampa `volume_linear` dei due player per ~12 s (`--audio-driver Dummy`): il vecchio scende, il nuovo sale, poi il vecchio si ferma.
4. Mappa dove si resta poco (es. il plastico): `start_points` del nodo `Music` = inizi di sezione in secondi, una lista per brano nell'ordine di `tracks` (`Array[PackedFloat32Array]`); a ogni ingresso brano e punto a caso, mai la coppia della volta prima. Con più brani su una mappa così servono i punti: in ordine al secondo brano non si arriva. Trovali con un kernel di novità (Foote) su croma + bande di timbro, medie di 1 s, vicino a pause di volume: `python -I tools/audio/music_sections.py <brano> [cartella_spezzoni]` (stampa novità, volume e tonalità; con la cartella taglia gli spezzoni di 17 s col cambio al 5° secondo da far sentire). Mappa dove si resta a lungo (base, zone): stessi `start_points` (2-3 per brano) più `from_top_chance = 0.5`, così le partenze si alternano tra l'inizio del primo brano e un punto a metà.
5. L'utente ascolta con F5. Volume di sottofondo: bus `Music` in `default_bus_layout.tres` (oggi -24 dB); durata della dissolvenza: `crossfade_time` del nodo (8 s).
6. Aggiorna `docs/world.md` (musica della mappa) e "Stato del lavoro" in CLAUDE.md.

## Problemi noti
- Lyria (Pietraia, 2026-12-18): *orchestral*, *solemn*, un corno e *huge open space* → colonna sonora da film con trombone, fuori stile. Lo stile del gioco con Lyria è il piccolo gruppo folk acustico ripreso da vicino (style guide → «Via esterna»); ottoni e orchestra si escludono per nome in *Avoid*.
- ACE-Step 1.5 nasce per canzoni con voce: sugli orchestrali la versione turbo suona un po' sintetica e ripetitiva. Il ritocco a2a a 0,55 con `MUSIC_HUMAN_A2A` la rende più naturale. Se non basta, il passo successivo è il modello XL base (non turbo, più passi): da scaricare.
- Note secche, sottofondo che sovrasta, strumenti che cozzano: vedi "Leve se un risultato non va" nella style guide. Droni e vento vanno bene come sottofondo: se sovrastano si descrivono *soft, distant, low in the mix*, non si tolgono.
- `TextEncodeAceStepAudio1.5` con `generate_audio_codes` attivo in a2a fa inventare al modello una struttura nuova che lotta con l'audio di partenza: nel template a2a è spento.
- I file in output e input di ComfyUI Desktop stanno in `Z:/Comfy-Desktop/ComfyUI-Shared/` (non nella cartella di installazione): `prep_music.py --audio` copia lì la reference.
- `loudnorm` a una passata può non arrivare a -16 LUFS (brano Lyria del plastico: -14,6; `music_base_b` usciva a -13,7 e il bosco a -15,0, rifatti il 2026-12-17). Misura sempre dopo con `-af ebur128`; se è lontano, usa un guadagno fisso (`volume=<-16 - misura>dB`) e controlla il picco (`ebur128=peak=true`, sotto -1,5 dBFS).
- Script GDScript `-s` con `add_child` in `_initialize`: `_ready` del nodo arriva solo al primo frame; un `Array[AudioStream]` tipizzato si riempie con `.assign([...])`, non con `=`.

Se qualcosa va in errore e trovi la soluzione, aggiorna questa sezione (vedi CLAUDE.md, regola di auto-aggiornamento).
