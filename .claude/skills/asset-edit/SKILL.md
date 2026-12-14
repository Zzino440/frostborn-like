---
name: asset-edit
description: Modifica un'immagine di asset esistente senza rigenerarla (togliere/aggiungere dettagli, cambiare colore o materiale, correggere una parte) con FLUX.2 Klein Image Edit, mantenendo forma, posa e colori. Usala quando l'utente dice "togli la neve", "uguale ma…", "stessa immagine senza…", "cambia il manico", "rendila di pietra", "ritocca questa", anche senza nominare la skill.
---

# asset-edit

Parte da un'immagine e cambia **solo** quello che l'utente chiede.

## 1. Immagine di partenza
Individua il file (inbox, concept approvato o `comfy/output`). Se l'utente indica "la 1", "quella di prima", risali al percorso esatto e confermalo nella risposta.

## 2. Istruzione
Scrivi in inglese: **cosa cambiare** + sempre la frase di conservazione dalla style guide:
`Keep everything else exactly the same: same shape, pose, colors, lighting and background.`
Elenca anche gli elementi da preservare che contano per quell'oggetto (es. "same wooden handle with leather straps and rivets").
Una modifica per volta: più cambi insieme peggiorano la fedeltà.

## 3. Eseguire
1. `server_info` → ComfyUI attivo (altrimenti chiedi all'utente di avviarlo e fermati).
2. `upload_file([percorso assoluto], overwrite=true)` → usa il `cloud_name` restituito.
3. Salva l'istruzione in `art/_inbox/<p>_<o>/edit_prompt.txt` (crea la cartella se manca).
4. `python comfy/tools/prep.py edit --prompt-file <edit_prompt.txt> --image <cloud_name> --prefix frostborn-like/<p>_<o>_edit --seed <seed>`
   Per avere alternative, ripeti con 2–3 seed diversi (un run = 1 immagine, ~6 s).
5. `validate_workflow` su `comfy/workflows/klein4b_edit.json` (l'avviso su nodo 81 non è un problema) → `run_workflow` → `fetch_outputs(..., out_dir=comfy/output, inline_images=true)`.
6. Copia i risultati in inbox come `<p>_<o>_<variante>_concept_candN.png` (N successivo agli esistenti, o sostituisci se l'utente ha scartato i precedenti) e annota in `edit_prompt.txt`: immagine di origine, seed, prompt_id.

## 4. Mostrare
Mostra prima/dopo (SendUserFile) e dì se qualcosa oltre alla modifica è cambiato. Se la modifica non è riuscita, riformula l'istruzione (più esplicita sulla parte da cambiare) prima di cambiare seed.

## Problemi noti
- Non usare `set_workflow_slot` (sfasa i subgraph) → solo `prep.py`.
- Rigenerare con text-to-image cambia la forma: per "uguale ma…" usare sempre questa skill.
- Ombra a terra da togliere: "Remove the … cast shadow on the ground" la lascia quasi uguale; funziona nominare la zona e il riempimento: "Erase the dark grey shadow area on the floor at the bottom left of the … and fill it with the same flat light grey as the rest of the background, so the … appears isolated and floating on a completely uniform light grey background with no floor and no shadow" (scudo, 2026-12-12).
- Parti che l'edit non rimpicciolisce (orecchie dell'orso, cappuccio `berserker` 2026-12-14): «smaller», «remove» e perfino cancellarle a mano col fondo e chiedere «add small ears» restituiscono le stesse orecchie grandi. Non insistere: la misura di una parte si corregge nel 3D (Blender).
- L'edit non cambia le proporzioni dell'oggetto (provato sul pino: "più alto e slanciato" e "giovane e piccolo" restituiscono l'immagine quasi identica). Funziona per togliere/sostituire parti (pino secco, pino spezzato). Per una variante con proporzioni diverse usare `asset-concept` (t2i) con la descrizione del concept base adattata.

Se qualcosa va in errore e trovi la soluzione, aggiorna questa sezione (vedi CLAUDE.md).
