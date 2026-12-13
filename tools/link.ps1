# Links the addon folders into the WoW AddOns folder (a directory junction, no admin needed).
# Edits in this repo are then live in game after /reload.
#   pwsh tools\link.ps1            create the link
#   pwsh tools\link.ps1 -Remove    remove the link (only the link, never the repo files)
param(
    [string]$WowAddOns = 'C:\Games\World of Warcraft\_forever_\Interface\AddOns',
    [switch]$Remove
)
$ErrorActionPreference = 'Stop'
# KuroKit, and KuroKit_FirstPerson (First Person Hands' pictures: a separate addon, not in the repository; made by
# tools/make_firstperson.py and tools/pack_firstperson.py) when it is there.
foreach ($name in 'KuroKit', 'KuroKit_FirstPerson') {
    $folder = Join-Path $PSScriptRoot "..\$name"
    if (-not (Test-Path $folder)) { "Not here: $name (skipped)"; continue }
    $source = Resolve-Path $folder
    $link = Join-Path $WowAddOns $name
    if (Test-Path $link) {
        $item = Get-Item $link -Force
        if ($item.LinkType -ne 'Junction') { throw "$link exists and is not a junction; refusing to touch it." }
        if ($Remove) {
            $item.Delete()   # removes the junction itself, not the target's contents
            "Removed link $link"
            continue
        }
        "Already linked: $link -> $($item.Target)"
        continue
    }
    if ($Remove) { "No link at $link"; continue }
    New-Item -ItemType Junction -Path $link -Target $source | Out-Null
    "Linked $link -> $source"
}
