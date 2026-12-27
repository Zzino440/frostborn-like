---
name: asset-ambience
description: Crea i suoni d'ambiente di una mappa (non la musica) a strati - letto in loop (vento, caverna…), raffiche o eventi ogni tanto, versi singoli (uccelli, corvi, gocce…) in punti casuali attorno alla camera - da registrazioni vere CC0 di Freesound; suggerisce le parole chiave, analizza le registrazioni, chiude il loop senza giunta, taglia raffiche e versi, li collega al nodo AmbientSound della mappa. Usala quando l'utente dice "suoni d'ambiente di …", "ambient della mappa …", "vento e uccelli", "sottofondo della caverna", "aggiungi il picchio / il corvo", "l'ambient è troppo forte", "ho scaricato i suoni d'ambiente", anche senza nominare la skill. Per la musica usa asset-music, per i suoni di un'azione asset-sfx.
---

# asset-ambience

Flusso provato sulla base (vento tra i pini, 4 raffiche, 14 canti di uccelli; 2026-12-10).
Decisioni e valori: `docs/world.md` → Decisioni → "Suoni d'ambiente a strati".
Approccio: **registrazioni vere CC0 tagliate**; la generazione (Stable Audio Open) resta da provare solo sul vento (`TODO.md`).

## 1. Decidere gli strati della mappa
- **Letto**: suono continuo in loop, non posizionale (vento, rimbombo di caverna).
- **Raffiche / eventi lunghi**: 10–16 s ogni tanto sopra al letto (folate).
- **Versi singoli**: suoni brevi in punti casuali attorno alla camera (uccelli; in un dungeon gocce o sassi).
- Uno strato può mancare: una mappa innevata o un dungeon non hanno uccelli. Chiedi all'utente se la mappa ha acqua, notte o altro che cambia l'elenco.

## 2. Le registrazioni le sceglie l'utente
**Strada consigliata (dal 2026-12-18, Pietraia): cerca e prescegli tu con l'API di Freesound**, l'utente sceglie solo a orecchio.
- Chiave API gratuita dell'utente in `FREESOUND_API_KEY` (variabile d'ambiente utente; mai in chat). Se manca, chiedila (si crea su `https://freesound.org/apiv2/apply`).
- `python tools/audio/freesound.py search "<parole>" --min <s> [--max <s>] -n 10`: solo CC0 (filtro + licenza ricontrollata), con durata, download, voto e link. Più ricerche per strato (es. `wind mountain`, `wind whistling`, `wind howling gust`, `raven`, `common raven call`).
- Prima di scaricare di' all'utente quanti file, da dove e quanto pesano (le anteprime HQ pesano ~1,3 MB/min) e aspetta l'ok; poi `python tools/audio/freesound.py preview <id> ... --out <scratchpad>/fs/<strato>`. Il CDN delle anteprime è lento (~1 MB ogni 20–30 s): lancia in background.
- Analizza (passo 3), poi monta un **file d'ascolto** unico: tratti di 25 s per i letti (stesso RMS), 25–30 s per le raffiche, i versi interi (stesso picco), un bip prima di ognuno, e in chat la tabella tempo → codice (A1, B2, C1…) → suono → cosa dice l'analisi. L'utente risponde coi codici.
- Le anteprime HQ MP3 bastano per i versi e, provate sulla Pietraia, anche per letto e raffiche; se un letto suona povero, l'utente scarica l'originale da loggato (l'API vuole OAuth2 per gli originali).
- Copia le sorgenti scelte in `C:\Users\Zzino\Downloads\Game Dev\<mappa>\` (fuori dal progetto), come le altre.

Strada a mano (se non c'è la chiave):
- Dai le parole chiave in inglese per Freesound, strato per strato, con filtro licenza **Creative Commons 0**, cosa cercare, cosa evitare e quante scaricarne.
  - Letto: registrazione lunga (2+ min), regolare, senza folate; evitare traffico, aerei, voci, vento nel microfono.
  - Uccelli: specie adatte al luogo (base: europee/nordiche), un uccello per volta; evitare cori fitti e specie fuori posto.
  - Raffiche: folate staccate che salgono e si spengono.
- L'utente scarica in `C:\Users\Zzino\Downloads\Game Dev\` (fuori dal progetto).
- **Verifica tu la licenza** di ogni file sulla pagina `https://freesound.org/s/<id>/` (l'id è il numero all'inizio del nome del file); le NC non si usano.

## 3. Analizzare (senza ascoltare)
- `ffprobe` per durata e canali; inviluppo RMS con numpy da un raw `f32le` mono a 22,05 kHz fatto con ffmpeg (finestre di 1–2 s per vento e raffiche, 50 ms per i versi).
- **Letto**: cerca un tratto piatto (RMS entro ±1 dB) di ~100 s. Controlla quanta energia sta sotto i 100 Hz: oltre il 60–70% è vento nel microfono, scarta la registrazione.
- **Raffiche**: tratti dove l'RMS sale di 5+ dB e ridiscende; taglia da valle a valle.
- **Versi**: inviluppo dopo `highpass=f=1500` (due volte); un verso = tratto sopra la soglia (fondo + ~12 dB) con buchi sotto 0,4 s. Scarta i tratti sotto 0,3 s; i richiami brevi ripetuti si raggruppano a 3–4 per clip.

## 4. Montare
- Script di partenza: `tools/audio/build_ambience_base.py` (copialo in `build_ambience_<mappa>.py` e cambia sorgenti e tagli).
- **Letto**: stereo, `highpass=f=70`, loop chiuso in numpy con dissolvenza incrociata di 8 s a potenza costante (la coda entra sotto la testa), **guadagno fisso** a RMS -26 dB (≈ -23 LUFS).
- **Raffiche**: stereo, entrata 2,5 s, uscita 3,5 s, picco a -6 dB.
- **Versi**: mono (servono mono per il 3D), `highpass=f=1500` due volte per togliere il fondo, 0,15 s prima e 0,35 s dopo, sfumati, picco a -3 dB.
- OGG q5 a 44,1 kHz in `assets/third_party/freesound/ambience/`, nomi `amb_<cosa>_NN.ogg` (`amb_wind_pine_loop`, `amb_gust_01`, `amb_bird_01`). Sorgenti, autori e tagli in `assets/third_party/freesound/LICENSE.txt`.

## 5. Collegare in Godot
- Nella scena della mappa: nodo `AmbientSound` (tipo `Node`) con script `game/systems/audio/ambience_player.gd` (`AmbiencePlayer`); campi `bed`, `gusts`, `birds`. Il loop del letto lo attiva lo script, non serve toccare l'import.
- Bus `Ambience` (`default_bus_layout.tres`, -20 dB). Valori di partenza del nodo: `bed_volume_db` -4, `gust_pause` 15–40 s, `bird_pause` 3–12 s, `bird_distance` 6–24 m.
- Import: `Godot_Game_Engine_4.7.2_console.exe --headless --path . --import`.

## 6. Verifica
- Headless: carica `main.tscn`, aspetta ~7 s e controlla che i player figli di `AmbientSound` siano sul bus `Ambience`, il letto `playing` con `loop` vero e un verso partito.
- L'utente ascolta con F5 un paio di minuti. Regolazioni tipiche: volume del bus `Ambience` (tutto), `bed_volume_db` (solo il letto), `bird_pause` (quanto sono fitti), togliere un `amb_bird_NN` che stona.

## 7. Documenti
- `docs/world.md` → Decisioni (strati, valori, sorgenti, scartati) e, se cambia lo stato, la riga "Musica" di `docs/ARCHITECTURE.md` → Sistemi.

## Problemi noti
- **Luoghi chiusi** (tumuli e cripte, 2026-12-27): l'utente non vuole né versi di animali né folate dove non c'è il cielo. Al loro posto i rumori di quel luogo (radici, metallo, ghiaccio, acqua, ossa), scritti nei dati (`BarrowData` → «Suoni», `near` e `far`) e messi con `AmbiencePlayer.dress`: niente scena nuova. L'aria di fuori solo vicino a una porta sul giorno.
- Raffiche: il rilevatore «picco +5 dB sulle valli» con finestre di 0,5 s e media su 5 ne trova pochissime nelle registrazioni di folate fitte. Meglio guardare l'inviluppo secondo per secondo (riga di caratteri) e tagliare da valle a valle sui minimi locali dell'inviluppo a 0,25 s (Pietraia: 5 tagli di 12–14 s).
- Corvi: passa-alto a 300 Hz, non a 1,5 kHz come gli uccelli canori (il gracchio sta più in basso).
- Script con caratteri non ASCII in `print` dalla console di Windows (cp1252): `UnicodeEncodeError`; `freesound.py` riapre `stdout` in UTF-8.
- `loudnorm` sul loop del letto cambia il guadagno nel tempo e può far sentire la giunta: usa un guadagno fisso.
- Registrazione di uccelli con fondo forte sotto i 300 Hz: il passa-alto a 1,5 kHz lo toglie senza toccare i canti (stanno a 3–4 kHz).
- "Vento forte" registrato all'aperto è spesso rombo nel microfono (energia quasi tutta sotto i 100 Hz): inutilizzabile anche filtrato.
- Primo ascolto: il bus a -12 dB era troppo forte accanto alla musica a -24 dB; portato a -16 e poi a -20 dB.
- Errori `Parameter "material" is null` nel test headless: vengono dal renderer finto, si ignorano.
