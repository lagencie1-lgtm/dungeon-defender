# Builds the game from the scripts and publishes it to Roblox, without Studio.
# Needs:
#   scripts\publish.json        -> { "universeId": 123, "placeId": 456 }  (from Creator Hub)
#   tools\roblox-api-key.txt    -> your Open Cloud API key (never in git: tools\ is ignored)
# Run:  powershell -ExecutionPolicy Bypass -File scripts\publish.ps1
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root

$settings = Get-Content "$PSScriptRoot\publish.json" -Raw | ConvertFrom-Json
$keyFile = Join-Path $root "tools\roblox-api-key.txt"
if (-not (Test-Path $keyFile)) { throw "API key missing: put it in tools\roblox-api-key.txt" }
$key = (Get-Content $keyFile -Raw).Trim()

$out = Join-Path $root "tools\publish-build.rbxlx"
& "$root\tools\rojo.exe" build -o $out
if ($LASTEXITCODE -ne 0) { throw "rojo build failed" }
& "$PSScriptRoot\check-terrain-packs.ps1" -PlaceFile $out

# the game's place first, then the Trading Plaza (same build: the code sees which place it runs in, server/Plaza.luau).
# The Plaza's id: "plazaPlaceId" in publish.json, else Config.PlazaPlaceId in src/shared/Config.luau.
$places = @($settings.placeId)
$plaza = $settings.plazaPlaceId
if (-not $plaza) {
    $line = Select-String -Path (Join-Path $root "src\shared\Config.luau") -Pattern '^Config\.PlazaPlaceId = (\d+)' | Select-Object -First 1
    if ($line) { $plaza = [int64]$line.Matches[0].Groups[1].Value }
}
if ($plaza -and $plaza -ne 0) { $places += $plaza }
foreach ($placeId in $places) {
    $url = "https://apis.roblox.com/universes/v1/$($settings.universeId)/places/$placeId/versions?versionType=Published"
    $done = $false
    # Roblox sometimes answers "server is busy": try again a few times
    for ($try = 1; $try -le 6 -and -not $done; $try++) {
        try {
            $result = Invoke-RestMethod -Method Post -Uri $url -InFile $out -ContentType "application/xml" -Headers @{ "x-api-key" = $key }
            Write-Output "Place $placeId published version $($result.versionNumber)"
            $done = $true
        } catch {
            Write-Output "Place $placeId try $try failed: $($_.ErrorDetails.Message)"
            if ($try -lt 6) { Start-Sleep -Seconds (30 * $try) }
        }
    }
    if (-not $done) { throw "Publishing place $placeId failed" }
}
exit 0
