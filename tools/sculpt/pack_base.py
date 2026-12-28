"""Lo zaino comune com'è in gioco: vedi packs.py. `python tools/sculpt/build.py pack_base <cartella> 512`."""
import bags
from packs import figure

globals().update(figure(bags.SATCHEL, {"hemp": 760, "sole": 260, "patch": 60, "cord": 620}, {"cord": .009, "hemp": .012}, ("cord", "patch")))
