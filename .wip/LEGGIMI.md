# Lavori a metà

Patch dei lavori interrotti dal limite d'uso la notte del 2026-12-22. Godot ignora questa cartella e il gioco non le usa.
Si applicano con `git apply --3way .wip/<nome>.patch` partendo dal commit indicato; ognuna si toglie quando il suo lavoro è finito e unito.

| Patch | Cosa | Parte da |
|---|---|---|
| `ways` | Vie delle rune (passi a 3, 5 e 8 rune) e imprese | `dad1783bc2` |
| `crypts` | Cripte piccole nelle terre | `dad1783bc2` |
| `raid` | Assalto alla casa: corno, nemici in marcia, stendardi | `dad1783bc2` |
| `folk` | Gente al focolare e mercante | `dad1783bc2` |
| `props` | Ritocco di cenere del focolare e cristalli di gelo | `bc1f39ce5d` |
