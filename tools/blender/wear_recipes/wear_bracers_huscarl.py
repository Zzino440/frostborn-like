"""Ricetta dei bracciali `wear_bracers_huscarl` (v03, approvata il 2026-12-13): guanto d'arme d'acciaio scuro.
Base: tools/blender/gauntlet_base.py (lì il significato di ogni nome).

    blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/gauntlet_base.py -- tools/blender/wear_recipes/wear_bracers_huscarl.py <out.glb>

Forme lette dal concept art/concept/items/wear/huscarl/wear_bracers_huscarl_concept_v01.png. Cambiare un numero
cambia le UV: versione nuova del capo e texture da ridipingere.
"""
import math

NAME = "wear_bracers_huscarl"
ROLL = (0.0035, 5)                         # orlo arrotolato in cima al polsino
LAME = (0.42, 0.20, 0.005, 0.81)           # lama diagonale, fino a poco dentro la fascia del polso
WING = (0.20, 0.016)                       # aletta a punta sul lato del pollice
BAND = (0.78, 1.0, 0.007, 0.008)           # fascia del polso, sopra la lama
BELL = (-0.028, 0.092, 0.006, 0.013, 80)   # piastra del dorso a campana, fino alle nocche
BELL_GRID = (5, 9)
CUFF_RIVETS = ((0.16, math.pi / 2 - 0.5), (0.16, math.pi / 2 + 0.5), (0.16, -math.pi / 2 + 0.5))
LAME_RIVETS = (0.9, 1.9, -0.9)
BAND_RIVETS = (math.pi / 2 - 0.6, math.pi / 2 + 0.6, 0.0)
BELL_RIVETS = ((1, 2), (1, -3), (-2, 1), (-2, -2), (-2, 4))
