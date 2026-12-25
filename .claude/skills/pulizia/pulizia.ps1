# Pulizia dei file generati non piu' usati.
# Senza -Apply elenca soltanto. Con -Apply sposta nel Cestino di Windows (recuperabili).
param([switch]$Apply)

$root = (Resolve-Path "$PSScriptRoot\..\..\..").Path
$comfyOut = 'Z:\Comfy-Desktop\ComfyUI-Shared\output'  # output di ComfyUI Desktop (cartella condivisa, non quella dell'installazione)

# 1. Riferimenti da tenere: nomi file citati nei .txt/.md di art/ e assets/, in docs/ e nelle skill
$refs = @{}
Get-ChildItem -LiteralPath "$root\art", "$root\assets", "$root\docs", "$root\.claude\skills" -Recurse -File -Include *.txt, *.md -ErrorAction SilentlyContinue |
    ForEach-Object { [regex]::Matches("$(Get-Content -LiteralPath $_.FullName -Raw)", '[\w\-]+\.(png|jpg|webp|glb|obj|ply|fbx|stl|step)') } |
    ForEach-Object { $refs[$_.Value.ToLower()] = $true }

# 2. Lavori in corso: prompt_id dei candidati ancora in art/_inbox (prefisso di 8 caratteri dei file di output)
$open = @{}
Get-ChildItem -LiteralPath "$root\art\_inbox" -Recurse -File -Filter prompt.txt -ErrorAction SilentlyContinue |
    ForEach-Object { [regex]::Matches("$(Get-Content -LiteralPath $_.FullName -Raw)", 'prompt_id:\s*([0-9a-f]{8})') } |
    ForEach-Object { $open[$_.Groups[1].Value] = $true }
# ...e output che iniziano col nome di una cartella dell'inbox (es. inbox weapon_spear_3d -> weapon_spear_3d_c1_00001.glb):
# le inbox dei modelli 3D non hanno prompt.txt
$openNames = @(Get-ChildItem -LiteralPath "$root\art\_inbox" -Directory -ErrorAction SilentlyContinue | ForEach-Object { $_.Name.ToLower() })

# 3. Candidati alla pulizia: output grezzi nel progetto e nella cartella output di ComfyUI (prefisso frostborn-like)
$targets = @()
$targets += Get-ChildItem -LiteralPath "$root\comfy\output" -Recurse -File -ErrorAction SilentlyContinue
$targets += Get-ChildItem -LiteralPath "$comfyOut\frostborn-like" -Recurse -File -ErrorAction SilentlyContinue

$del = $targets | Where-Object {
    $name = $_.Name.ToLower()
    # le ultime 24 ore si tengono: un'altra chat puo' averli in lavorazione
    $_.LastWriteTime -lt (Get-Date).AddDays(-1) -and
    -not $refs[$name] -and -not $open[$name.Substring(0, [Math]::Min(8, $name.Length))] -and
    -not ($openNames | Where-Object { $name.StartsWith($_ + '_') })
}
$keep = $targets | Where-Object { $del -notcontains $_ }

"TENUTI ($($keep.Count)):"
$keep | ForEach-Object { "  $($_.FullName)" }
"DA ELIMINARE ($($del.Count), $([Math]::Round(($del | Measure-Object Length -Sum).Sum / 1MB, 1)) MB):"
$del | ForEach-Object { "  $($_.FullName)" }

# Segnalazioni (mai cancellate in automatico)
Get-ChildItem -LiteralPath "$root\art\_inbox" -Directory -ErrorAction SilentlyContinue |
    ForEach-Object { "INBOX APERTA (non toccata): $($_.FullName)" }

if ($Apply -and $del) {
    Add-Type -AssemblyName Microsoft.VisualBasic
    foreach ($f in $del) {
        [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($f.FullName, 'OnlyErrorDialogs', 'SendToRecycleBin')
    }
    "Spostati nel Cestino: $($del.Count) file."
}
