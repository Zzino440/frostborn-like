# Coperchio del baule (2026-12-16): scelti a orecchio dall'utente in prova_baule.
# Apertura = apri_4 (scatto della serratura + cigolio di OldDoorOpen ravvicinati, per stare nei 0,35 s del coperchio;
#   apri_2, solo cigolio un tono sopra, andava ma meno). Chiusura = chiudi_4 (OldDoorClose 2 semitoni sotto: più
#   «baule», scartati il tonfo Kenney da solo e i due strati legno + ferro).
import subprocess, os
D = "C:/Users/Zzino/Downloads/Game Dev/free sounds/Darkworld Audio - Survival Effects [Free]/Environment/"
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = ROOT + "/assets/third_party/darkworld/chest/"
END = "aformat=channel_layouts=mono,afade=t=in:d=0.005,loudnorm=I=-18:TP=-2,aresample=44100"
os.makedirs(OUT, exist_ok=True)

def run(name, inputs, graph, dur):
    args = ["ffmpeg", "-y", "-v", "error"]
    for i in inputs:
        args += ["-i", i]
    g = graph + f",atrim=0:{dur},afade=t=out:st={dur - 0.2}:d=0.2,{END}[o]"
    args += ["-filter_complex", g, "-map", "[o]", "-ac", "1", "-c:a", "libvorbis", "-q:a", "6", OUT + name + ".ogg"]
    subprocess.run(args, check=True)
    print(OUT + name + ".ogg")

run("chest_lid_open_01", [D + "OldDoorOpen.wav", D + "OldDoorOpen.wav"],
    "[0]aresample=44100,atrim=0:0.35,asetpts=PTS-STARTPTS[a];"
    "[1]aresample=44100,atrim=0.45:1.0,asetpts=PTS-STARTPTS,adelay=150[b];[a][b]amix=inputs=2:normalize=0", 0.75)
run("chest_lid_close_01", [D + "OldDoorClose.wav"],
    f"[0]aresample=44100,asetrate=44100*{2 ** (-2 / 12):.4f},aresample=44100", 0.5)
