# Anta della porta del kit a tronchi (2026-12-18): OldDoorOpen e OldDoorClose del pacchetto Darkworld interi
# (gli stessi del coperchio del baule, lì accorciati e abbassati). Da sentire con F5.
import subprocess, os
D = "C:/Users/Zzino/Downloads/Game Dev/free sounds/Darkworld Audio - Survival Effects [Free]/Environment/"
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = ROOT + "/assets/third_party/darkworld/door/"
END = "aformat=channel_layouts=mono,afade=t=in:d=0.005,loudnorm=I=-18:TP=-2,aresample=44100"
os.makedirs(OUT, exist_ok=True)

for name, src, dur in (("door_open_01", "OldDoorOpen.wav", 1.1), ("door_close_01", "OldDoorClose.wav", 0.47)):
    g = f"[0]aresample=44100,atrim=0:{dur},afade=t=out:st={dur - 0.15}:d=0.15,{END}[o]"
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", D + src, "-filter_complex", g, "-map", "[o]", "-ac", "1",
                    "-c:a", "libvorbis", "-q:a", "6", OUT + name + ".ogg"], check=True)
    print(OUT + name + ".ogg")
