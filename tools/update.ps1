# Wasteland Core :: tools/update.ps1
# Updates a Wasteland Core server to the newest version on GitHub.
#
#   1. Stop the server (txAdmin: Stop).
#   2. Double-click update_wasteland.bat (best in the server folder, next to
#      server.cfg; elsewhere it looks for the server nearby and asks).
#   3. Start the server.
#
# What it does:
#   * shows what is new since the version you have,
#   * backs up the database (if mysqldump / mariadb-dump is found) and the
#     whole resources\[wasteland] folder (server folder\backups\),
#   * replaces resources\[wasteland] with the new version, but KEEPS:
#       - settings you edited (wasteland_config\config\*.lua); when the new
#         version changed one of them, its new file is saved next to yours as
#         <name>.lua.new so you can compare. Settings files you never edited
#         are simply updated;
#       - your own zombie models (wasteland_zombiemodels\stream; peds.meta
#         gets the new version's models added),
#   * adds settings files that are new in this version,
#   * checks server.cfg has an "ensure" line for every Wasteland resource
#     (and offers to add missing ones),
#   * installs / updates the map (The Apocalypse Project, about 1.1 GB, from its own
#     GitHub) into resources\[map] and adds its ensure lines to server.cfg,
#   * installs the satellite pause map / minimap (Oulsen satmap, MIT, about 150 MB),
#   * updates itself.
#
# Options: -ServerPath <folder with server.cfg>   (default: this script's folder)
#          -Ref <branch or tag>                    (default: main)
#          -Yes                                    (answer yes to every question)
#          -SkipDatabaseBackup
#
# Private repository: the script asks once for a GitHub token (github.com >
# Settings > Developer settings > Fine-grained tokens, read-only "Contents" on
# the repository) and saves it in github_token.txt next to this script. The
# environment variable WASTELAND_GITHUB_TOKEN works too.

param(
    [string]$ServerPath = '',
    [string]$Ref = 'main',
    [string]$Repo = 'gosalosey/wasteland-core',
    [switch]$Yes,
    [switch]$SkipDatabaseBackup
)

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Say($text, $color = 'Gray') { Write-Host $text -ForegroundColor $color }
function Ask($question) {
    if ($Yes) { return $true }
    $a = Read-Host "$question [y/n]"
    return $a -match '^(y|yes)$'
}

# --- the server folder ------------------------------------------------------
# A server folder has server.cfg and resources\[wasteland]. Without
# -ServerPath: this script's folder, else nearby folders (its parents and
# their sub-folders, e.g. txData\MyServer.base); asks if there are several.
function IsServer($dir) {
    return (Test-Path -LiteralPath (Join-Path $dir 'server.cfg')) -and (Test-Path -LiteralPath (Join-Path $dir 'resources\[wasteland]'))
}
if ($ServerPath -eq '') {
    if (IsServer $PSScriptRoot) {
        $ServerPath = $PSScriptRoot
    } else {
        $found = @()
        $dir = $PSScriptRoot
        for ($up = 0; $up -lt 3 -and $dir; $up++) {
            if ((IsServer $dir) -and ($found -notcontains $dir)) { $found += $dir }
            Get-ChildItem -LiteralPath $dir -Directory -ErrorAction SilentlyContinue | ForEach-Object {
                if ((IsServer $_.FullName) -and ($found -notcontains $_.FullName)) { $found += $_.FullName }
            }
            $dir = Split-Path -Parent $dir
        }
        if ($found.Count -eq 0) { throw "No Wasteland server folder found near $PSScriptRoot. Put this script in the folder with server.cfg, or pass -ServerPath." }
        if ($found.Count -eq 1) {
            $ServerPath = $found[0]
        } else {
            Write-Host 'Wasteland servers found:'
            for ($i = 0; $i -lt $found.Count; $i++) { Write-Host ("  {0}. {1}" -f ($i + 1), $found[$i]) }
            $pick = if ($Yes) { '1' } else { Read-Host 'Which one? (number)' }
            $n = 0
            if (-not [int]::TryParse($pick, [ref]$n) -or $n -lt 1 -or $n -gt $found.Count) { throw 'No server chosen.' }
            $ServerPath = $found[$n - 1]
        }
    }
}
$ServerPath = (Resolve-Path -LiteralPath $ServerPath).Path
$cfgPath = Join-Path $ServerPath 'server.cfg'
$wlPath = Join-Path $ServerPath 'resources\[wasteland]'
if (-not (Test-Path -LiteralPath $cfgPath)) { throw "No server.cfg in $ServerPath. Put this script in the server folder, or pass -ServerPath." }
if (-not (Test-Path -LiteralPath $wlPath)) { throw "No resources\[wasteland] in $ServerPath." }

Say ''
Say '=== Wasteland Core update ===' Green
Say "Server folder: $ServerPath"

$versionFile = Join-Path $wlPath 'VERSION.txt'
$installed = ''
if (Test-Path -LiteralPath $versionFile) { $installed = (Get-Content -LiteralPath $versionFile -TotalCount 1).Trim() }

# --- what is new ------------------------------------------------------------
$headers = @{ 'User-Agent' = 'wasteland-update' }
$tokenFile = Join-Path $PSScriptRoot 'github_token.txt'
$token = $env:WASTELAND_GITHUB_TOKEN
if (-not $token -and (Test-Path -LiteralPath $tokenFile)) { $token = (Get-Content -LiteralPath $tokenFile -TotalCount 1).Trim() }
if ($token) { $headers['Authorization'] = "Bearer $token" }
$commits = $null
try {
    $commits = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/commits?sha=$Ref&per_page=40" -Headers $headers
} catch {
    $code = 0
    if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
    if ($code -ne 404 -and $code -ne 401) { throw }
    Say "GitHub did not let this script see $Repo (private repository, or the saved token is wrong)." Yellow
    Say 'Paste a GitHub token that can read it (github.com > Settings > Developer settings > Fine-grained tokens;' Yellow
    Say "repository access: $Repo; permission Contents: Read-only). It is saved in github_token.txt." Yellow
    $token = (Read-Host 'Token').Trim()
    if (-not $token) { throw 'No token given.' }
    $headers['Authorization'] = "Bearer $token"
    $commits = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/commits?sha=$Ref&per_page=40" -Headers $headers
    Set-Content -LiteralPath $tokenFile -Value $token -Encoding ASCII
    Say 'Token works; saved for next time.' Green
}
$latest = $commits[0].sha
if ($installed -eq $latest) {
    Say "You already have the newest version ($($latest.Substring(0,7)))." Green
    if (-not (Ask 'Reinstall it anyway?')) {
        # still offer the maps if one is missing (they come after the install)
        $mapsIn = (Test-Path -LiteralPath (Join-Path $ServerPath 'resources\[map]\[the_apocalypse_project]\WASTELAND_MAP_VERSION.txt')) -and
            (Test-Path -LiteralPath (Join-Path $ServerPath 'resources\[map]\wasteland_satmap\WASTELAND_SATMAP_VERSION.txt'))
        if ($mapsIn) { exit 0 }
        Say 'A map is not installed yet: continuing so it can be installed (your settings are kept).' Yellow
    }
} else {
    Say ''
    Say 'New in this update:' Cyan
    $shown = 0
    foreach ($c in $commits) {
        if ($c.sha -eq $installed) { break }
        $line = ($c.commit.message -split "`n")[0]
        Say ("  * " + $line)
        $shown++
    }
    if ($installed -eq '') { Say "  (your version is unknown: showing the latest $shown changes)" DarkGray }
}

Say ''
Say 'Stop the server before updating (txAdmin: Stop).' Yellow
if (-not (Ask 'Is the server stopped, and do you want to update now?')) { Say 'Nothing changed.'; exit 0 }

$stamp = Get-Date -Format 'yyyy-MM-dd_HHmmss'
$backupDir = Join-Path $ServerPath "backups\update_$stamp"
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null

# --- database backup ----------------------------------------------------------
if (-not $SkipDatabaseBackup) {
    $conn = Select-String -LiteralPath $cfgPath -Pattern 'set\s+mysql_connection_string\s+"([^"]+)"' | Select-Object -First 1
    $dump = @(Get-Command mariadb-dump.exe, mysqldump.exe -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source)
    $dump += @(Get-ChildItem 'C:\Program Files\MariaDB*\bin\mariadb-dump.exe', 'C:\Program Files\MariaDB*\bin\mysqldump.exe',
        'C:\Program Files\MySQL\*\bin\mysqldump.exe', 'C:\xampp\mysql\bin\mysqldump.exe' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty FullName)
    if ($conn -and $dump.Count -gt 0 -and $conn.Matches[0].Groups[1].Value -match '^mysql://([^:@/]+)(?::([^@]*))?@([^:/]+)(?::(\d+))?/([^?]+)') {
        $user = [uri]::UnescapeDataString($Matches[1]); $pass = [uri]::UnescapeDataString("$($Matches[2])")
        $dbHost = $Matches[3]; $port = if ($Matches[4]) { $Matches[4] } else { '3306' }; $db = $Matches[5]
        $opt = Join-Path $env:TEMP "wl_update_$stamp.cnf"
        "[client]`nhost=$dbHost`nport=$port`nuser=$user`npassword=`"$pass`"`n" | Set-Content -LiteralPath $opt -Encoding ASCII
        $sql = Join-Path $backupDir "$db.sql"
        try {
            & $dump[0] "--defaults-extra-file=$opt" --single-transaction --quick --routines --triggers --hex-blob --default-character-set=utf8mb4 "--result-file=$sql" $db
            if ($LASTEXITCODE -ne 0) { throw "exit code $LASTEXITCODE" }
            Compress-Archive -LiteralPath $sql -DestinationPath "$sql.zip" -Force
            Remove-Item -LiteralPath $sql -Force
            Say "Database backed up: $sql.zip" Green
        } catch {
            Say "Database backup failed ($_)." Red
            if (-not (Ask 'Continue without a database backup?')) { Remove-Item -LiteralPath $opt -Force; exit 1 }
        } finally {
            if (Test-Path -LiteralPath $opt) { Remove-Item -LiteralPath $opt -Force }
        }
    } else {
        Say 'Could not back up the database automatically (mysqldump not found, or no mysql:// connection string in server.cfg).' Yellow
        if (-not (Ask 'Continue without a database backup? (back it up yourself first if unsure)')) { exit 1 }
    }
}

# --- download -----------------------------------------------------------------
$tmp = Join-Path $env:TEMP "wl_update_$stamp"
New-Item -ItemType Directory -Force -Path $tmp | Out-Null
$zip = Join-Path $tmp 'wasteland.zip'
Say 'Downloading the new version...'
Invoke-WebRequest -Uri "https://api.github.com/repos/$Repo/zipball/$latest" -OutFile $zip -UseBasicParsing -Headers $headers
$newDir = Join-Path $tmp 'new'
Expand-Archive -LiteralPath $zip -DestinationPath $newDir -Force
$root = Get-ChildItem -LiteralPath $newDir -Directory | Select-Object -First 1
# The version you have, to tell settings you edited from ones you did not.
$oldShippedCfg = $null
if ($installed -match '^[0-9a-f]{40}$') {
    try {
        $oldZip = Join-Path $tmp 'installed.zip'
        Invoke-WebRequest -Uri "https://api.github.com/repos/$Repo/zipball/$installed" -OutFile $oldZip -UseBasicParsing -Headers $headers
        $oldDir = Join-Path $tmp 'installed'
        Expand-Archive -LiteralPath $oldZip -DestinationPath $oldDir -Force
        $oldRoot = Get-ChildItem -LiteralPath $oldDir -Directory | Select-Object -First 1
        $oldShippedCfg = Join-Path $oldRoot.FullName 'resources\[wasteland]\wasteland_config\config'
    } catch {
        Say 'Could not download the version you have; every settings file that differs is kept.' Yellow
    }
}
$newWl = Join-Path $root.FullName 'resources\[wasteland]'
if (-not (Test-Path -LiteralPath $newWl)) { throw 'The download does not contain resources\[wasteland].' }

# --- back up the current version -------------------------------------------
Say 'Backing up your current resources\[wasteland]...'
Copy-Item -LiteralPath $wlPath -Destination (Join-Path $backupDir '[wasteland]') -Recurse -Force

# --- keep the server's own files --------------------------------------------
$oldCfg = Join-Path $wlPath 'wasteland_config\config'
$newCfg = Join-Path $newWl 'wasteland_config\config'
$changedSettings = @(); $newSettings = @()
Get-ChildItem -LiteralPath $newCfg -Filter '*.lua' | ForEach-Object {
    $mine = Join-Path $oldCfg $_.Name
    if (Test-Path -LiteralPath $mine) {
        $a = (Get-FileHash -LiteralPath $mine).Hash; $b = (Get-FileHash -LiteralPath $_.FullName).Hash
        $shipped = $null
        if ($oldShippedCfg) { $shipped = Join-Path $oldShippedCfg $_.Name }
        $untouched = $false
        if ($shipped -and (Test-Path -LiteralPath $shipped)) {
            $untouched = ((Get-FileHash -LiteralPath $shipped).Hash -eq $a)
        }
        if ($a -ne $b -and -not $untouched) {
            Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $newCfg ($_.Name + '.new')) -Force
            Copy-Item -LiteralPath $mine -Destination $_.FullName -Force
            $changedSettings += $_.Name
        }
    } else {
        $newSettings += $_.Name
    }
}
# Settings files only you have (none in the new version): keep them too.
Get-ChildItem -LiteralPath $oldCfg -Filter '*.lua' | ForEach-Object {
    if (-not (Test-Path -LiteralPath (Join-Path $newCfg $_.Name))) { Copy-Item -LiteralPath $_.FullName -Destination $newCfg -Force }
}
# Your zombie models.
$oldModels = Join-Path $wlPath 'wasteland_zombiemodels'
$newModels = Join-Path $newWl 'wasteland_zombiemodels'
if (Test-Path -LiteralPath (Join-Path $oldModels 'stream')) {
    # -LiteralPath everywhere: the [wasteland] in the path would be read as a wildcard.
    $dest = Join-Path $newModels 'stream'
    New-Item -ItemType Directory -Force -Path $dest | Out-Null
    Get-ChildItem -LiteralPath (Join-Path $oldModels 'stream') | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $dest -Recurse -Force
    }
}
# peds.meta: yours, plus the new version's models you do not have yet.
$oldMeta = Join-Path $oldModels 'peds.meta'
$newMeta = Join-Path $newModels 'peds.meta'
if ((Test-Path -LiteralPath $oldMeta) -and (Test-Path -LiteralPath $newMeta)) {
    $mine = [IO.File]::ReadAllText($oldMeta)
    $theirs = [IO.File]::ReadAllText($newMeta)
    $add = ''
    foreach ($m in [regex]::Matches($theirs, '(?s)[ \t]*<Item type="CPedModelInfo__InitData">.*?</Item>\r?\n?')) {
        $name = [regex]::Match($m.Value, '<Name>([^<]+)</Name>').Groups[1].Value
        if ($name -and $mine -notmatch ('<Name>' + [regex]::Escape($name) + '</Name>')) { $add += $m.Value }
    }
    if ($add -and $mine -match '</InitDatas>') { $mine = $mine.Replace('</InitDatas>', $add + '  </InitDatas>') }
    [IO.File]::WriteAllText($newMeta, $mine)
}

# --- swap -----------------------------------------------------------------------
Remove-Item -LiteralPath $wlPath -Recurse -Force
Move-Item -LiteralPath $newWl -Destination $wlPath
Set-Content -LiteralPath (Join-Path $wlPath 'VERSION.txt') -Value $latest -Encoding ASCII
# The core keeps its own copy for the update notice (a resource may only read its own files).
Set-Content -LiteralPath (Join-Path $wlPath 'wasteland_core\VERSION.txt') -Value $latest -Encoding ASCII
Say 'resources\[wasteland] updated.' Green

# --- server.cfg -------------------------------------------------------------------
$template = Get-Content -LiteralPath (Join-Path $root.FullName 'txadmin\server.cfg')
$cfg = Get-Content -LiteralPath $cfgPath
$wanted = $template | Where-Object { $_ -match '^ensure\s+(wasteland_\w+)' } | ForEach-Object { ($_ -split '\s+')[1] }
$missing = @($wanted | Where-Object { $name = $_; -not ($cfg | Where-Object { $_ -match ('^\s*ensure\s+' + [regex]::Escape($name) + '\s*(#.*)?$') }) })
if ($missing.Count -gt 0) {
    Say ''
    Say ('server.cfg has no "ensure" line for: ' + ($missing -join ', ')) Yellow
    if (Ask 'Add them after the other Wasteland resources?') {
        $last = -1
        for ($i = 0; $i -lt $cfg.Count; $i++) { if ($cfg[$i] -match '^\s*ensure\s+wasteland_') { $last = $i } }
        $add = $missing | ForEach-Object { "ensure $_" }
        if ($last -ge 0 -and $last -lt $cfg.Count - 1) { $cfg = @($cfg[0..$last]) + $add + @($cfg[($last + 1)..($cfg.Count - 1)]) }
        else { $cfg = @($cfg) + $add }   # (a reversed range would repeat the last line)
        Copy-Item -LiteralPath $cfgPath -Destination (Join-Path $backupDir 'server.cfg') -Force
        Set-Content -LiteralPath $cfgPath -Value $cfg -Encoding UTF8
        Say 'server.cfg updated (old copy in the backup folder).' Green
    }
}

# --- voice chat (pma-voice) ------------------------------------------------------------
$voicePath = Join-Path $ServerPath 'resources\[standalone]\pma-voice'
if (-not (Test-Path -LiteralPath $voicePath)) {
    Say ''
    Say 'Voice chat (pma-voice) is not installed.' Yellow
    if (Ask 'Download and install pma-voice into resources\[standalone]?') {
        $vzip = Join-Path $tmp 'pma-voice.zip'
        Invoke-WebRequest -Uri 'https://codeload.github.com/AvarianKnight/pma-voice/zip/refs/tags/v6.6.2' -OutFile $vzip -UseBasicParsing
        $vdir = Join-Path $tmp 'pma-voice'
        Expand-Archive -LiteralPath $vzip -DestinationPath $vdir -Force
        New-Item -ItemType Directory -Force -Path (Join-Path $ServerPath 'resources\[standalone]') | Out-Null
        Move-Item -LiteralPath (Join-Path $vdir 'pma-voice-6.6.2') -Destination $voicePath
        Say 'pma-voice installed.' Green
    }
}
$cfg = Get-Content -LiteralPath $cfgPath
if ((Test-Path -LiteralPath $voicePath) -and -not ($cfg | Where-Object { $_ -match '^\s*ensure\s+pma-voice' })) {
    $block = @()
    $inBlock = $false
    foreach ($line in $template) {
        if ($line -match '^## Voice chat') { $inBlock = $true }
        if ($inBlock) { $block += $line }
        if ($inBlock -and $line -match '^ensure\s+pma-voice') { break }
    }
    Say ''
    Say 'server.cfg does not start pma-voice (voice chat).' Yellow
    if ($block.Count -gt 0 -and (Ask 'Add the voice chat lines after "ensure oxmysql"?')) {
        $at = -1
        for ($i = 0; $i -lt $cfg.Count; $i++) { if ($cfg[$i] -match '^\s*ensure\s+oxmysql') { $at = $i } }
        if ($at -ge 0 -and $at -lt $cfg.Count - 1) { $cfg = @($cfg[0..$at]) + $block + @($cfg[($at + 1)..($cfg.Count - 1)]) }
        else { $cfg = @($cfg) + $block }
        Copy-Item -LiteralPath $cfgPath -Destination (Join-Path $backupDir 'server.cfg.before-voice') -Force
        Set-Content -LiteralPath $cfgPath -Value $cfg -Encoding UTF8
        Say 'server.cfg updated.' Green
    }
}

# --- the map: The Apocalypse Project ---------------------------------------------------
# Free post-apocalyptic map (bs19.org/map; free to use and modify, credit
# required, no reselling). Not stored in this repository (about 1.1 GB): it is
# downloaded from its own GitHub, at the version below, when it is missing or
# older. Credits: docs/map.md.
$MapRepo = 'Arcainex/The-Apocalypse-Project'
$MapCommit = '0a32af9975361b75a2aa68455d9049013ddc39c3'
$MapResources = @('apocalypse-core', 'apocalypse-ipl', 'apocalypse-los-santos', 'apocalypse-blaine', 'apocalypse-buildings',
    'apocalypse-statewide', 'apocalypse-infrastructure', 'apocalypse-interiors', 'apocalypse-fall-of-the-bridge',
    'apocalypse-last-of-us', 'apocalypse-post-apocalyptic', 'apocalypse-roads', 'apocalypse-road-signs', 'apocalypse-traffic',
    'apocalypse-gas-stations', 'apocalypse-story-banners', 'apocalypse-world-core')
$mapPath = Join-Path $ServerPath 'resources\[map]\[the_apocalypse_project]'
$mapVersionFile = Join-Path $mapPath 'WASTELAND_MAP_VERSION.txt'
$mapHave = ''
if (Test-Path -LiteralPath $mapVersionFile) { $mapHave = (Get-Content -LiteralPath $mapVersionFile -TotalCount 1).Trim() }
if ($mapHave -ne $MapCommit) {
    Say ''
    if ($mapHave -eq '') { Say 'The map (The Apocalypse Project) is not installed.' Yellow }
    else { Say 'A newer version of the map (The Apocalypse Project) is available.' Yellow }
    if (Ask 'Download and install it now? (about 1.1 GB)') {
        $mzip = Join-Path $tmp 'map.zip'
        Say 'Downloading the map (this takes a while)...'
        Invoke-WebRequest -Uri "https://codeload.github.com/$MapRepo/zip/$MapCommit" -OutFile $mzip -UseBasicParsing
        $mdir = Join-Path $env:SystemDrive ('wlx' + (Get-Random)) # short: deep map paths pass 260 characters in Temp
        Say 'Unpacking the map...'
        New-Item -ItemType Directory -Force -Path $mdir | Out-Null
        tar.exe -xf $mzip -C $mdir
        if ($LASTEXITCODE -ne 0) { Remove-Item -LiteralPath $mdir -Recurse -Force -ErrorAction SilentlyContinue; throw 'Could not unpack the download.' }
        $mroot = Get-ChildItem -LiteralPath $mdir -Directory | Select-Object -First 1
        $mnew = Join-Path $mroot.FullName '[the_apocalypse_project]'
        if (-not (Test-Path -LiteralPath $mnew)) { throw 'The map download does not contain [the_apocalypse_project].' }
        New-Item -ItemType Directory -Force -Path (Join-Path $ServerPath 'resources\[map]') | Out-Null
        if (Test-Path -LiteralPath $mapPath) { Remove-Item -LiteralPath $mapPath -Recurse -Force }
        robocopy $mnew $mapPath /E /MOVE /NFL /NDL /NJH /NJS /NP | Out-Null # works across drives
        if ($LASTEXITCODE -ge 8) { throw 'Could not copy the map into resources\[map].' }
        Set-Content -LiteralPath $mapVersionFile -Value $MapCommit -Encoding ASCII
        Say 'Map installed: resources\[map]\[the_apocalypse_project]' Green
        Remove-Item -LiteralPath $mdir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
$cfg = Get-Content -LiteralPath $cfgPath
if ((Test-Path -LiteralPath $mapPath) -and -not ($cfg | Where-Object { $_ -match '^\s*ensure\s+apocalypse-core' })) {
    Say ''
    Say 'server.cfg does not start the map.' Yellow
    if (Ask 'Add the map lines at the end of server.cfg?') {
        $block = @('', '## Map: The Apocalypse Project (bs19.org/map) - free, credit: docs/map.md') + ($MapResources | ForEach-Object { "ensure $_" })
        Copy-Item -LiteralPath $cfgPath -Destination (Join-Path $backupDir 'server.cfg.before-map') -Force
        Set-Content -LiteralPath $cfgPath -Value (@($cfg) + $block) -Encoding UTF8
        Say 'server.cfg updated.' Green
    }
}

# --- the satellite pause map / minimap (Oulsen satmap, MIT) ---------------------------
# Only its map images (stream folder) and LICENSE are installed; its script is
# left out (it forced the minimap zoom every frame). Credits: docs/map.md.
$SatRepo = 'Oulsen/oulsen_satmap'
$SatCommit = 'e09e2ca9102f1309ee27e9c100cf252d70fd6fa5'
$SatVersion = "$SatCommit-nogrid" # its no-grid images over the grid ones
$satPath = Join-Path $ServerPath 'resources\[map]\wasteland_satmap'
$satVersionFile = Join-Path $satPath 'WASTELAND_SATMAP_VERSION.txt'
$satHave = ''
if (Test-Path -LiteralPath $satVersionFile) { $satHave = (Get-Content -LiteralPath $satVersionFile -TotalCount 1).Trim() }
if ($satHave -ne $SatVersion) {
    Say ''
    if ($satHave -eq '') { Say 'The satellite map (detailed pause map and minimap) is not installed.' Yellow }
    else { Say 'The satellite map has an update (no grid lines).' Yellow }
    if (Ask 'Download and install it now? (about 150 MB download, 64 MB installed)') {
        $szip = Join-Path $tmp 'satmap.zip'
        Say 'Downloading the satellite map...'
        Invoke-WebRequest -Uri "https://codeload.github.com/$SatRepo/zip/$SatCommit" -OutFile $szip -UseBasicParsing
        $sdir = Join-Path $env:SystemDrive ('wlx' + (Get-Random)) # short: deep map paths pass 260 characters in Temp
        New-Item -ItemType Directory -Force -Path $sdir | Out-Null
        tar.exe -xf $szip -C $sdir
        if ($LASTEXITCODE -ne 0) { Remove-Item -LiteralPath $sdir -Recurse -Force -ErrorAction SilentlyContinue; throw 'Could not unpack the download.' }
        $sroot = Get-ChildItem -LiteralPath $sdir -Directory | Select-Object -First 1
        $sstream = Join-Path $sroot.FullName 'oulsen_satmap\stream'
        if (-not (Test-Path -LiteralPath $sstream)) { throw 'The satellite map download does not contain its stream folder.' }
        New-Item -ItemType Directory -Force -Path (Join-Path $ServerPath 'resources\[map]') | Out-Null
        if (Test-Path -LiteralPath $satPath) { Remove-Item -LiteralPath $satPath -Recurse -Force }
        New-Item -ItemType Directory -Force -Path $satPath | Out-Null
        robocopy $sstream (Join-Path $satPath 'stream') /E /MOVE /NFL /NDL /NJH /NJS /NP | Out-Null
        if ($LASTEXITCODE -ge 8) { throw 'Could not copy the satellite map.' }
        Get-ChildItem -LiteralPath (Join-Path $sroot.FullName 'nogrid') -Filter '*.ytd' | ForEach-Object {
            Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $satPath 'stream') -Force }
        Copy-Item -LiteralPath (Join-Path $sroot.FullName 'LICENSE') -Destination (Join-Path $satPath 'LICENSE') -Force
        $manifest = @(
            "fx_version 'cerulean'",
            "game 'gta5'",
            "name 'wasteland_satmap'",
            "description 'Satellite pause map and minimap by Oulsen (MIT, see LICENSE; github.com/Oulsen/oulsen_satmap). Map images only.'"
        )
        Set-Content -LiteralPath (Join-Path $satPath 'fxmanifest.lua') -Value $manifest -Encoding ASCII
        Set-Content -LiteralPath $satVersionFile -Value $SatVersion -Encoding ASCII
        Say 'Satellite map installed: resources\[map]\wasteland_satmap' Green
        Remove-Item -LiteralPath $sdir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
$cfg = Get-Content -LiteralPath $cfgPath
if ((Test-Path -LiteralPath $satPath) -and -not ($cfg | Where-Object { $_ -match '^\s*ensure\s+wasteland_satmap' })) {
    Say ''
    Say 'server.cfg does not start the satellite map.' Yellow
    if (Ask 'Add "ensure wasteland_satmap" at the end of server.cfg?') {
        Copy-Item -LiteralPath $cfgPath -Destination (Join-Path $backupDir 'server.cfg.before-satmap') -Force
        Set-Content -LiteralPath $cfgPath -Value (@($cfg) + @('', '## Satellite map by Oulsen (MIT) - credit: docs/map.md', 'ensure wasteland_satmap')) -Encoding UTF8
        Say 'server.cfg updated.' Green
    }
}

# --- update this script -----------------------------------------------------------
$newScript = Join-Path $root.FullName 'tools\update.ps1'
if ((Test-Path -LiteralPath $newScript) -and $PSCommandPath) { Copy-Item -LiteralPath $newScript -Destination $PSCommandPath -Force }
Remove-Item -LiteralPath $tmp -Recurse -Force

# --- summary --------------------------------------------------------------------------
Say ''
Say "=== Done: version $($latest.Substring(0,7)) ===" Green
if ($newSettings.Count -gt 0) { Say ('New settings files (defaults): ' + ($newSettings -join ', ')) Cyan }
if ($changedSettings.Count -gt 0) {
    Say ('Your settings were kept. These differ from the new version: ' + ($changedSettings -join ', ')) Cyan
    Say '  The new version of each is saved next to yours as <name>.lua.new (wasteland_config\config): compare them for new options.' DarkGray
}
Say "Backup of the old version: $backupDir" DarkGray
Say 'Start the server now. Its console should show every Wasteland module as "running".' Yellow
