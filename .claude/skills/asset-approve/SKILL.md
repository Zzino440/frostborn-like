---
name: asset-approve
description: Approva un candidato di asset dall'inbox (concept o modello 3D) e lo archivia con nome e cartella corretti (art/concept o assets), aggiorna art/catalog.md e svuota l'inbox. Usala quando l'utente dice "approva la 2", "va bene questa", "teniamo cand3", "ok salvala", "conferma questo concept", "il modello va bene", anche senza nominare la skill.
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

## Modelli 3D (inbox `art/_inbox/<id>_3d/`, da `asset-3d`)
Stessi passi, con queste differenze:
- Destinazione: `assets/<cartella categoria>/<oggetto>/<id>_<variante>_model_vNN.glb` (file finale del gioco, va su git in LFS).
- `.txt` accanto: origine (concept), workflow con seed/tris/tex, finitura (dimensione), risultato (tris, texture, misure), prompt_id e `file: <nome grezzo>.glb` dal `params.txt`; più la riga della versione alta.
- Versione alta (`cand<N>_hires.glb`, per le icone): copiala in `art/blender/<cartella categoria>/<oggetto>/<id>_<variante>_model_vNN_hires.glb` (solo in locale, fuori da git).
- Catalogo: colonna Modello = `vNN`, Stato = `modello ok`.
- **Vestiti** (`assets/items/wear/`): prima di approvare, il flusso fisso di `asset-outfit` (passi 5.2, 5.3 e 6; lì il file è già in `assets/` come `vNN` di prova):
  torso e braghe tagliati con `split_wear.py` (mesh `wear_part_<zona>`), `WEAR ok` di `wear_check.py` (lunghezze, pelle che non esce, metallo), e dopo il
  `.tres` `CHECK ok` di `check_character.gd`. Senza, non si approva.
- Togli anche `playground/model_review/candidate*` se contiene il candidato approvato o scartati. Se `playground/sandbox/sandbox.tscn` ha `held_item` sul `candidate.glb`, puntalo al `.glb` approvato in `assets/` (altrimenti la scena non si apre più).
- Prossimo passo da proporre: l'icona dal modello alto (skill `asset-icon`).

## Icone (inbox `art/_inbox/<id>_icon/`, da `asset-icon`)
Stessi passi, con queste differenze:
- Destinazione: `assets/<cartella categoria>/<oggetto>/<id>_<variante>_icon_vNN.png`, accanto al modello (va su git in LFS).
- `.txt` accanto: origine (versione alta del modello), script e set (`tools/blender/render_icon.py`), risultato (256x256 PNG RGBA).
- Catalogo: colonna Icona = `vNN`; Stato = `completo` se Concept, Modello e Icona sono tutti pieni.
- Prossimo passo da proporre: le icone delle altre varianti di materiale, se ci sono.

## Problemi noti
- `Remove-Item` con wildcard nel path è bloccato: usa la forma con `Get-ChildItem -LiteralPath`.

Se qualcosa va in errore e trovi la soluzione, aggiorna questa sezione (vedi CLAUDE.md).
