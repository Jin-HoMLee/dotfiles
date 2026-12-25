#requires -Version 5.1
# Windows inventory contract: invented inputs must not require installed packages or personal setup.
$ErrorActionPreference = 'Stop'
$windows = Join-Path $PSScriptRoot '..\windows'
$git = (Get-Command git.exe).Source
$scratch = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
$saved = @{}
try {
    foreach ($key in 'Path','LOCALAPPDATA','ProgramFiles','ProgramFiles(x86)') {
        $saved[$key] = [Environment]::GetEnvironmentVariable($key)
        [Environment]::SetEnvironmentVariable($key, $scratch)
    }
    [void][IO.Directory]::CreateDirectory($scratch)
    $empty = & "$windows\check.ps1" -AsObject
    if (($empty | Where-Object Name -eq Git).Status -ne 'Missing') { throw 'Empty PATH reported Git' }
    $blocked = $empty | Where-Object Status -eq Unsupported
    foreach ($reason in 'fcntl','pwd','resource','/usr/bin/git') {
        if (!$blocked -or $blocked.Path -notlike "*$reason*") { throw "Missing Unix blocker: $reason" }
    }
    & "$windows\setup.ps1" | Out-Null
    if ((Get-ChildItem -Force $scratch) -or $env:Path -ne $scratch) { throw 'Inventory or preview wrote state' }

    $env:Path = Split-Path $git
    & "$windows\setup.ps1" -Apply
    $first = $env:Path
    & "$windows\setup.ps1" -Apply
    if ($first -ne $env:Path) { throw 'Repeated setup changed PATH' }
    $catalog = Import-PowerShellDataFile "$windows\tools.psd1"
    $node = $catalog.Tools | Where-Object Name -eq Node
    $bin = Join-Path $scratch "dotfiles\tools\$($node.Folder)"
    if (!(Test-Path -LiteralPath $bin -PathType Container) -or $bin -notin ($env:Path -split ';')) {
        throw 'Setup did not expose the versioned Node folder'
    }
    $launcher = Join-Path $bin 'npm.cmd'
    Set-Content -LiteralPath $launcher -Value '@exit /b 1'
    $package = [IO.Directory]::CreateDirectory("$bin\node_modules\npm")
    Set-Content -LiteralPath "$($package.FullName)\package.json" -Value '{"name":"npm","version":"11.5.1"}'
    $rows = & "$windows\check.ps1" -AsObject
    $npm = $rows | Where-Object Name -eq npm
    if ($npm.Path -ne $launcher -or $npm.Version -ne '11.5.1' -or $npm.Group -ne 'Release only') {
        throw 'Release metadata did not resolve from user tools'
    }
    $history = $rows | Where-Object Name -eq Git
    if ($history.Path -ne $git -or !$history.Version) { throw 'Lost Git fallback or version' }
    'Passed: empty inventory, Unix blockers, read-only preview, repeat setup, release metadata and Git fallback.'
} finally {
    foreach ($key in $saved.Keys) { [Environment]::SetEnvironmentVariable($key, $saved[$key]) }
    if (Test-Path -LiteralPath $scratch) { Remove-Item -Recurse -Force -LiteralPath $scratch }
}
