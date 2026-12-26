# Calci del PG (candidati v01, 2026-12-26)

Tre colpi a mani nude costruiti da script, senza pacchetti: **candidati, non approvati e non ancora nel gioco**. Mai provati in Godot.

`char_kicks_v01.glb`: solo lo scheletro del corpo v10 (ossa `B-…`) e tre clip a 60 fps.

| Clip | Durata | Impatto | Piede destro all'impatto (avanti, altezza) | Avanza di | Cos'è |
|---|---|---|---|---|---|
| `calcio_volante` | 1,30 s | 0,55 s | 1,93 m, 1,53 m | 1,56 m | salto, ginocchio al petto, gamba tesa di lato |
| `calcio_girato_in_aria` | 1,42 s | 0,62 s | 1,60 m, 1,55 m | 1,06 m | giro completo in volo, tallone alla fine |
| `calcio_sfondamento` | 1,20 s | 0,45 s | 1,14 m, 1,06 m | 0,74 m | a terra, pianta del piede in pieno petto |

Il movimento in avanti è nella traccia di posizione di `B-hips`.

## Rifarli o ritoccarli

- Pose e tempi: `tools/blender/kicks/kick_poses.py` (dizionario `K`, spiegato in testa).
- Clip: `blender.exe --background --factory-startup --python tools/blender/kicks/build_kicks.py` → deve dare `KICKS ok`.
- Guardarli nel browser: lo stesso comando con `-- --viewer=<cartella>`, poi `python -m http.server` in quella cartella (serve la rete per three.js). Manichino, fermo immagine, scia, neve e scossa sono solo di quella pagina.

## Prima di metterli nel gioco

- Scegliere quale e a cosa serve (mossa nuova, alternativa al Balzo, attacco a mani nude) → `docs/combat.md` → «Calci, in prova».
- Provarli in Godot: retarget, avanzamento sul bacino da dare al `Player`, sandbox.
- Con un'arma in mano le braccia vanno riviste; la falda della giacca resta rigida con la gamba alta.
