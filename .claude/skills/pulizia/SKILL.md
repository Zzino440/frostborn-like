---
name: pulizia
description: Fa pulizia dei file generati e non più usati (output grezzi di ComfyUI e TRELLIS non approvati, candidati scartati) nel progetto e nella cartella output di ComfyUI, tenendo solo ciò che è citato dagli asset approvati o ancora in revisione. Mostra sempre l'elenco e chiede conferma; i file vanno nel Cestino. Usala quando l'utente dice "fai pulizia", "pulisci i file inutili", "togli le immagini non usate", "cancella i concept scartati", anche senza nominare la skill.
---

# pulizia

Elimina solo **file generati e rifacibili**. Non tocca mai `art/concept/`, `art/blender/`, `assets/`, `data/`, `game/`, i workflow né le inbox aperte.

## Cosa si tiene
- File citati per nome nei `.txt`/`.md` accanto agli asset (`art/**`, `assets/**`), in `art/catalog.md`, in `docs/` o nelle skill (es. l'originale da cui è nato un edit, la riga `file:` del candidato approvato).
- Output di lavori ancora in revisione: stesso prefisso (8 caratteri del `prompt_id`) di un `prompt.txt` in `art/_inbox/`, oppure nome che inizia col nome di una cartella dell'inbox (`art/_inbox/weapon_spear_3d/` tiene `weapon_spear_3d_*`).

## Cosa si elimina
- Tutto il resto in `comfy/output/` (anche le sottocartelle: `meshy/`, `tripo/`, `trellis/`…) e in `<ComfyUI>/output/frostborn-like/` (candidati scartati, prove, output grezzi di modelli 3D non approvati).

## Passi
1. Anteprima (dalla radice del progetto):
   `pwsh -NoProfile -File .claude/skills/pulizia/pulizia.ps1` (PowerShell 7)
2. Mostra all'utente l'elenco TENUTI / DA ELIMINARE (con MB) e le inbox aperte. Se qualcosa tra i "da eliminare" sembra ancora utile, dillo.
3. Solo dopo un ok **esplicito**: rilancia con `-Apply`. I file vanno nel **Cestino** di Windows (recuperabili, sono fuori da git).
4. Inbox aperte e versioni vecchie di asset (`v01` superata da `v02`): solo segnalate, si cancellano solo se l'utente lo chiede per quel file preciso.
5. Rispondi con: quanti file e MB eliminati, cosa è stato tenuto e perché.

## Problemi noti
- Un `.txt` vuoto fra le sorgenti dava un errore «Value cannot be null» nella lettura delle citazioni (corretto il 2026-12-25). Dallo stesso giorno i file delle ultime 24 ore si tengono sempre: un'altra chat può averli in lavorazione.
- Con Windows PowerShell 5.1 (`powershell -File …`) lo script restava bloccato per minuti senza scrivere niente; con PowerShell 7 (`pwsh`) finisce in pochi secondi.
- Le inbox dei modelli 3D (`asset-3d`) non hanno `prompt.txt`: lo script proteggeva solo i prompt_id e metteva tra i "da eliminare" gli output grezzi di TRELLIS di un lavoro aperto. Ora tiene anche gli output che iniziano col nome di una cartella dell'inbox.
- Il percorso dell'inbox scritto `"$root\art\_inbox"` si era rovinato (`\a` salvato come carattere BEL): l'inbox non veniva mai letta e la protezione qui sopra non funzionava (corretto il 2026-12-16). Se modifichi lo script con uno strumento che interpreta le sequenze `\`, ricontrolla quella riga.
- `comfy/output` era letto senza sottocartelle: `meshy/`, `tripo/` ecc. non venivano mai controllate (corretto il 2026-12-16). Le forme grezze di Tripo/Meshy di un lavoro in corso vanno citate per nome nel `.txt`/README delle sorgenti, se no finiscono tra i "da eliminare".
- Gli output di ComfyUI Desktop NON stanno nella cartella `output` dell'installazione ma in `Z:\Comfy-Desktop\ComfyUI-Shared\output` (`$comfyOut` nello script). Se cambia, aggiornalo.

Se qualcosa va in errore e trovi la soluzione, aggiorna questa sezione (vedi CLAUDE.md).
