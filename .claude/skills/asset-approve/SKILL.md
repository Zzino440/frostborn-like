---
name: asset-approve
description: Approva un candidato di asset dall'inbox e lo archivia in art/concept con nome e cartella corretti, aggiorna art/catalog.md e svuota l'inbox. Usala quando l'utente dice "approva la 2", "va bene questa", "teniamo cand3", "ok salvala", "conferma questo concept", anche senza nominare la skill.
---

# asset-approve

Solo con un ok **esplicito** dell'utente su un file preciso.

## Passi
1. Individua il candidato in `art/_inbox/<p>_<o>/` e ricava prefisso, oggetto, variante dal nome (`<p>_<o>_<variante>_concept_candN.png`).
2. Cartella di destinazione: `art/concept/<cartella categoria>/<oggetto>/` (mappa prefissi in `asset-concept`). Creala se manca, insieme alle gemelle `art/blender/...` e `assets/...` con lo stesso percorso.
3. Versione: `vNN` = successiva alle esistenti in quella cartella per la stessa variante (prima = `v01`). Non sovrascrivere mai.
4. Copia il file come `<p>_<o>_<variante>_concept_vNN.png` e accanto un `<stesso nome>.txt` con il contenuto di `prompt.txt`/`edit_prompt.txt` dell'inbox (prompt, seed, origine, prompt_id) più una riga `file: comfy/output/<prompt_id 8 caratteri>_<NNN>.png` con l'output grezzo esatto del candidato (candN = `_00(N-1)`). La skill `pulizia` tiene solo gli output citati così.
5. Aggiorna `art/catalog.md`: riga `<p>_<o>` + variante (creala se manca, con Modello `—`, Icona `—` o `n/a` se non è un oggetto da inventario), colonna Concept = `vNN`, Stato = `concept ok`. Le note (seed, origine, "edit di … senza neve") vanno nel `.txt` del passo 4.
6. Svuota la cartella inbox dell'oggetto: `Get-ChildItem -LiteralPath <dir> -File | Remove-Item`, poi rimuovi la cartella vuota. Gli originali restano in `comfy/output`.
7. Rispondi con: percorso finale, riga di catalogo, e il prossimo passo logico (varianti di materiale, 3D, icona).

## Problemi noti
- `Remove-Item` con wildcard nel path è bloccato: usa la forma con `Get-ChildItem -LiteralPath`.

Se qualcosa va in errore e trovi la soluzione, aggiorna questa sezione (vedi CLAUDE.md).
