<#
.SYNOPSIS
    LegacyInterrupts development tasks. One entry point for everything.

.EXAMPLE
    pwsh Tools/dev.ps1 check      # format check + lint + line limit + TOC + tests + ledger (the gate)
    pwsh Tools/dev.ps1 format     # apply StyLua formatting
    pwsh Tools/dev.ps1 test       # run the Lua tests only
    pwsh Tools/dev.ps1 lines      # every .lua/.ps1/.py file at most 300 lines
    pwsh Tools/dev.ps1 package    # check, then build dist/LegacyInterrupts-<version>.zip
    pwsh Tools/dev.ps1 link -AddOns 'D:\Games\WoW Forever\Interface\AddOns'
#>
param(
    [Parameter(Position = 0)]
    [ValidateSet('check', 'format', 'test', 'lines', 'package', 'link')]
    [string]$Task = 'check',
    [string]$Lua = $env:LUA,
    [string]$AddOns = $env:WOW_ADDONS,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$Name = 'LegacyInterrupts' # addon folder, TOC, zip and AddOns link
$SourceDirs = @('Domain', 'Adapters', 'Application', 'Presentation', 'Composition')
$MaxLines = 300 # CLAUDE.md rule; .claude/hooks/line_limit.py applies it to Write/Edit

function Invoke-Native([string]$File, [string[]]$Arguments) {
    & $File @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$([IO.Path]::GetFileName($File)) failed (exit $LASTEXITCODE)" }
}

function Get-Tool([string]$Tool) {
    $command = Get-Command $Tool -ErrorAction SilentlyContinue
    if (-not $command) { throw "$Tool is not on PATH." }
    return $command.Source
}

function Get-LuaPaths {
    $paths = @('LegacyInterrupts.lua', 'Tests', 'Tools') + $SourceDirs
    return @($paths | Where-Object { Test-Path -LiteralPath (Join-Path $Root $_) })
}

# The TOC is the single source of truth for version, interface and load order.
function Get-Toc {
    $meta = @{}
    $files = @()
    foreach ($line in Get-Content -LiteralPath (Join-Path $Root "$Name.toc")) {
        if ($line -match '^##\s*([^:]+):\s*(.*?)\s*$') { $meta[$Matches[1].Trim()] = $Matches[2] }
        elseif ($line.Trim() -and -not $line.StartsWith('#')) { $files += $line.Trim().Replace('\', '/') }
    }
    if ($meta['Version'] -notmatch '^\d+\.\d+\.\d+$') { throw "TOC Version must be x.y.z, got '$($meta['Version'])'" }
    if ($meta['Interface'] -notmatch '^\d+(,\s*\d+)*$') { throw "TOC Interface is invalid: '$($meta['Interface'])'" }
    foreach ($file in $files) {
        if (-not (Test-Path -LiteralPath (Join-Path $Root $file) -PathType Leaf)) { throw "TOC lists a missing file: $file" }
    }
    foreach ($dir in $SourceDirs) {
        $full = Join-Path $Root $dir
        if (-not (Test-Path -LiteralPath $full)) { continue }
        foreach ($item in Get-ChildItem -LiteralPath $full -Recurse -File -Filter '*.lua') {
            $relative = [IO.Path]::GetRelativePath($Root, $item.FullName).Replace('\', '/')
            if ($relative -notin $files) { throw "Source file is not listed in the TOC: $relative" }
        }
    }
    return [pscustomobject]@{ Version = $meta['Version']; Files = $files }
}

function Find-Lua {
    $candidates = @($Lua) + @('lua5.1', 'lua51', 'lua' | ForEach-Object {
            (Get-Command $_ -ErrorAction SilentlyContinue).Source
        }) + @('C:\Program Files (x86)\Lua\5.1\lua.exe')
    foreach ($candidate in $candidates) {
        if (-not $candidate -or -not (Test-Path -LiteralPath $candidate)) { continue }
        $version = (& $candidate -v 2>&1 | Out-String).Trim()
        if ($version -match '^Lua 5\.1') { return $candidate }
    }
    throw 'Lua 5.1 not found. Put it on PATH, set $env:LUA, or pass -Lua.'
}

function Invoke-Format([switch]$CheckOnly) {
    $arguments = @('--config-path', 'stylua.toml')
    if ($CheckOnly) { $arguments += '--check' }
    Invoke-Native (Get-Tool 'stylua') ($arguments + (Get-LuaPaths))
}

function Invoke-Test {
    $toc = Get-Toc
    $lua = Find-Lua
    $runtime = @($toc.Files | Where-Object { $_ -like '*.lua' } | ForEach-Object { Join-Path $Root $_ })
    $tests = @(Get-ChildItem -LiteralPath (Join-Path $Root 'Tests') -Recurse -File -Filter '*_test.lua' | Sort-Object FullName)
    if ($tests.Count -eq 0) { throw 'No Tests/**/*_test.lua files found.' }
    foreach ($test in $tests) {
        Invoke-Native $lua (@((Join-Path $PSScriptRoot 'test_runner.lua'), $test.FullName) + $runtime)
    }
    Write-Host "PASS: $($tests.Count) test files (offline; no WoW client is emulated)"
}

# Physical lines of every script in the repository (addon source, tests, tools, hooks).
function Test-LineLimit {
    $over = foreach ($item in Get-ChildItem -LiteralPath $Root -Recurse -File -Include '*.lua', '*.ps1', '*.py') {
        $relative = [IO.Path]::GetRelativePath($Root, $item.FullName).Replace('\', '/')
        if ($relative -match '^(\.git|dist|\.worktrees)/') { continue }
        $count = @(Get-Content -LiteralPath $item.FullName).Count
        if ($count -gt $MaxLines) { "$relative ($count)" }
    }
    if ($over) { throw "Over $MaxLines lines, split them: $($over -join ', ')" }
    Write-Host "All scripts at most $MaxLines lines"
}

# The three addons that share one combat log filter, run against one saved filter table
# (docs/combat-log-alignment.md, section 5). Skipped when the other repositories are not beside this one.
function Invoke-Shared {
    $parent = Split-Path -Parent $Root
    $script = Join-Path $parent 'legacyInterrupts/Tools/three_addons_test.lua'
    $missing = @('legacyInterrupts', 'legacyECDC', 'legacyIncommingCc') |
        Where-Object { -not (Test-Path -LiteralPath (Join-Path $parent $_) -PathType Container) }
    if ($missing -or -not (Test-Path -LiteralPath $script -PathType Leaf)) {
        Write-Host "skipped: the three repositories are not side by side"
        return
    }
    Invoke-Native (Find-Lua) @($script)
}

function Invoke-Check {
    Write-Host '==> format'; Invoke-Format -CheckOnly
    Write-Host '==> lint'; Invoke-Native (Get-Tool 'luacheck') (@('--config', '.luacheckrc', '--codes') + (Get-LuaPaths))
    Write-Host '==> lines'; Test-LineLimit
    Write-Host '==> toc'; $toc = Get-Toc; Write-Host "$Name $($toc.Version), $($toc.Files.Count) files"
    Write-Host '==> test'; Invoke-Test
    Write-Host '==> shared filter'; Invoke-Shared
    Write-Host '==> ledger'; Invoke-Native (Get-Tool 'python') @((Join-Path $PSScriptRoot 'ledger.py'), 'check')
}

function Invoke-Package {
    Invoke-Check
    $toc = Get-Toc
    $changelog = Get-Content -Raw -LiteralPath (Join-Path $Root 'CHANGELOG.md')
    if ($changelog -notmatch "(?m)^## $([regex]::Escape($toc.Version))\b") {
        throw "CHANGELOG.md needs a '## $($toc.Version)' entry before packaging."
    }
    $dist = Join-Path $Root 'dist'
    $zip = Join-Path $dist "$Name-$($toc.Version).zip"
    if ((Test-Path -LiteralPath $zip) -and -not $Force) { throw "$zip exists. Bump the version or pass -Force." }

    $stage = Join-Path ([IO.Path]::GetTempPath()) "$Name-package-$([Guid]::NewGuid().ToString('N'))"
    try {
        $contents = @("$Name.toc") + $toc.Files + @('README.md', 'LICENSE')
        # The fonts lines are measured in (Tools/make_fonts.py): not in the TOC, loaded by path.
        $contents += @(Get-ChildItem -LiteralPath (Join-Path $Root 'Fonts') -File -Filter '*.ttf' | ForEach-Object { "Fonts/$($_.Name)" })
        foreach ($file in $contents) {
            $target = Join-Path $stage "$Name/$file"
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
            Copy-Item -LiteralPath (Join-Path $Root $file) -Destination $target
        }
        New-Item -ItemType Directory -Force -Path $dist | Out-Null
        if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip }
        Compress-Archive -Path (Join-Path $stage $Name) -DestinationPath $zip
    }
    finally {
        if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
    }
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $zip).Hash.ToLowerInvariant()
    Write-Host "PASS: $zip ($($contents.Count) files)"
    Write-Host "SHA256: $hash"
}

# Junction the working copy into the client's AddOns folder so /reload picks up edits.
function Invoke-Link {
    if (-not $AddOns) { throw 'Pass -AddOns <path to Interface\AddOns> or set $env:WOW_ADDONS.' }
    if (-not (Test-Path -LiteralPath $AddOns -PathType Container)) { throw "AddOns folder not found: $AddOns" }
    $link = Join-Path $AddOns $Name
    if (Test-Path -LiteralPath $link) {
        $item = Get-Item -LiteralPath $link
        if ($item.LinkType -eq 'Junction' -and $item.Target -contains $Root) { Write-Host "Already linked: $link"; return }
        throw "$link already exists and is not a junction to this repository. Remove it yourself first."
    }
    New-Item -ItemType Junction -Path $link -Target $Root | Out-Null
    Write-Host "Linked $link -> $Root"
}

Push-Location $Root
try {
    switch ($Task) {
        'check' { Invoke-Check; Write-Host 'PASS: check' }
        'format' { Invoke-Format }
        'test' { Invoke-Test }
        'lines' { Test-LineLimit }
        'package' { Invoke-Package }
        'link' { Invoke-Link }
    }
}
finally { Pop-Location }
