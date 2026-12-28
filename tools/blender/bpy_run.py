#!/usr/bin/env python3
"""Fa da `blender` dove Blender non è installato (sessione cloud, Linux), col modulo bpy: `pip install bpy==5.3.1 numpy scipy scikit-image xatlas pillow` (Python 3.13).

    python tools/blender/bpy_run.py [--background] [--factory-startup] [file.blend] --python <script> [-- argomenti]

Gli argomenti sono quelli dell'eseguibile, quindi basta metterlo al suo posto: BLENDER=tools/blender/bpy_run.py bash tools/wear_3dbuilds/outfit.sh <outfit>"""
import os
import runpy
import sys

import bpy

args = sys.argv[1:]
cut = args.index("--") if "--" in args else len(args)
own, rest = args[:cut], args[cut:]
script = own[own.index("--python") + 1]
for file in own:
    if file.endswith(".blend"):
        bpy.ops.wm.open_mainfile(filepath=os.path.abspath(file))
sys.argv = [script, *rest]
sys.path.insert(0, os.path.dirname(os.path.abspath(script)))
runpy.run_path(script, run_name="__main__")
