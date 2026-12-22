"""Suono di quando si trova o si crea un pezzo epico (EventSounds, `find_epic`): più lungo di quello dei pezzi rari, che è recipe_new.ogg.

Uso: python tools/audio/build_rare_find_sound.py     (non serve AUDIO_SRC: parte solo da suoni già nel progetto, tutti CC0)
Uscita: assets/third_party/freesound/progress/find_epic.ogg e la sua voce in LICENSE.txt. Da ascoltare.
"""
from sound_kit import *

OUT = FS / "progress"
P = "third_party/freesound/progress/"
L = lambda x, db=-20.0: level(x, db)
cut = lambda f, a, d, st=0.0, i=0.004, o=0.4: fade(own(P + f, a, d, st), i, o)

p = [(L(cut("recipe_new.ogg", 0.0, 0.99)), 0.0, 0),                       # pergamena, legno, una nota
     (L(cut("coin_silver_02.ogg", 0.0, 0.42, -5, o=0.25)), 0.30, -8),      # metallo che si posa
     (L(cut("rune_ready.ogg", 0.0, 1.1, 0, o=0.7)), 0.62, -1),             # la stessa nota, più chiara
     (L(cut("rune_ready.ogg", 0.02, 1.1, 7, o=0.8)), 0.92, -6),            # e la sua quinta
     (L(cut("goal_done.ogg", 0.08, 0.95, -5, i=0.12, o=0.6)), 0.62, -5)]   # corno basso sotto
save(room(place(p, 2.1, 0.9), "sala", -12), OUT / "find_epic.ogg", -19.5,
     "un pezzo epico trovato o creato: pergamena, metallo, una nota che si apre in quinta sopra un corno; 2 s", tail=38, end=0.8)
licence(OUT, "tools/audio/build_progress_sounds.py")
