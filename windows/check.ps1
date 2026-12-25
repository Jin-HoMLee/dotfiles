#requires -Version 5.1
[CmdletBinding()]
param([switch]$AsObject)

$ErrorActionPreference = 'Stop'
$catalog = Import-PowerShellDataFile "$PSScriptRoot\tools.psd1"
$root = Join-Path $env:LOCALAPPDATA 'dotfiles\tools'

function Find-Tool($tool) {
    $local = Join-Path $root $tool.Folder
    $dirs = @($local) + ($env:Path -split ';')
    if ($tool.Name -eq 'Chrome') {
        foreach ($base in @($env:LOCALAPPDATA, $env:ProgramFiles, ${env:ProgramFiles(x86)})) {
            if ($base) { $dirs += Join-Path $base 'Google\Chrome\Application' }
        }
    }
    foreach ($dir in $dirs) {
        $dir = $dir.Trim('"')
        $normalized = $dir.Replace('\','/')
        if ($normalized -notmatch '^[A-Za-z]:/') { continue }
        if ($dir -ne $local -and $normalized -match '/(WindowsApps|Temp|cache|\.cache)(/|$)') { continue }
        foreach ($file in $tool.Files) {
            $candidate = [IO.Path]::Combine($dir, $file)
            if ([IO.File]::Exists($candidate)) { return $candidate }
        }
    }
}

function Read-Version($tool, $row) {
    $path = $row.Path
    switch ($tool.Name) {
        'Chrome' { return [Diagnostics.FileVersionInfo]::GetVersionInfo($path).ProductVersion }
        { $_ -in 'npm','npx' } {
            # Both launchers use npm's package. Never run release commands or read npm config.
            $metadata = Join-Path (Split-Path $path) 'node_modules\npm\package.json'
            return (Get-Content -Raw -LiteralPath $metadata | ConvertFrom-Json).version
        }
        'Python' { $arguments = @('-I','-B','-S','--version') }
        { $_ -in 'pdfinfo','pdftotext' } { $arguments = @('-v') }
        default { $arguments = @('--version') }
    }
    # Poppler prints its version on stderr; Windows PowerShell wraps it in ErrorRecord.
    $ErrorActionPreference = 'Continue'
    $banner = (& $path @arguments 2>&1) -join "`n"
    if ($tool.Group -eq 'PDF' -and $banner -notmatch 'poppler') {
        # Xpdf prints a valid version and exits 99, but cannot establish a Poppler pair.
        $row.Status = 'Not verified as Poppler'
    } elseif ($LASTEXITCODE -ne 0) { return }
    if ($banner -match '\d+\.\d+(?:\.\d+)*') { return $Matches[0] }
}

function Inspect-Tool($tool) {
    $path = Find-Tool $tool
    $row = [pscustomobject]@{ Group=$tool.Group; Name=$tool.Name; Status='Missing'; Version=$null; Target=$tool.Target; Path=$path }
    if (!$path) { return $row }
    $row.Status = 'Unverified'
    try {
        $version = Read-Version $tool $row
        if ($version -match '^\d+\.\d+') {
            $row.Version = $version
            if ($row.Status -eq 'Unverified') { $row.Status = 'Found' }
            if ($tool.Minimum -and [version]$version -lt [version]$tool.Minimum) {
                $row.Status = "Needs $($tool.Minimum)+"
            } elseif ($tool.Name -eq 'Git') {
                & $path --no-lazy-fetch --version 2>$null | Out-Null
                if ($LASTEXITCODE) { $row.Status = 'No --no-lazy-fetch' }
            } elseif ($tool.Name -eq 'Node' -and (Split-Path $path) -notin ($env:Path -split ';')) {
                $row.Status = 'Off PATH'
            }
        }
    } catch { $row.Status = 'Probe failed' }
    $row
}

function Inspect-Packages($python) {
    # Avoid imports, bytecode writes and site startup hooks; inspect distribution metadata only.
    $probe = @'
import importlib.metadata as md, sys, sysconfig
for dist in md.distributions(path=[sysconfig.get_path('purelib')]):
    name = dist.metadata['Name']
    if name and name.lower() in sys.argv[1:]:
        print(name, dist.version, dist.locate_file(''), sep='|')
'@
    $packages = @{}
    $status = 'Not checked'
    if ($python.Status -eq 'Found') {
        $names = $catalog.Packages | ForEach-Object { $_.ToLowerInvariant() }
        $ErrorActionPreference = 'Continue'
        $output = & $python.Path -I -B -S -c $probe @names 2>$null
        if (!$LASTEXITCODE) {
            $status = 'Missing'
            foreach ($line in $output) {
                $name, $version, $location = $line -split '\|',3
                $packages[$name] = @{ Version=$version; Path=$location }
            }
        }
    }
    foreach ($name in $catalog.Packages) {
        $pkg = $packages[$name]
        [pscustomobject]@{ Group='Tests'; Name=$name; Status=$(if ($pkg) { 'Metadata' } else { $status }); Version=$pkg.Version; Target=$null; Path=$pkg.Path }
    }
}

$rows = foreach ($tool in $catalog.Tools) { Inspect-Tool $tool }
$rows += Inspect-Packages ($rows | Where-Object Name -eq Python)
$rows += [pscustomobject]@{ Group='Full suite'; Name='Unix assumptions'; Status='Unsupported'; Version=$null; Target=$null; Path='fcntl, pwd, resource, /usr/bin/git' }
if ($AsObject) { return $rows }
$rows | Format-Table Group, Name, Status, Version, Target -AutoSize -Wrap
foreach ($item in $rows) {
    if ($item.Path) { '{0}: {1}' -f $item.Name, $item.Path }
}
'Inventory only. Tool presence does not verify history, Node tests, browser isolation or full validation.'
