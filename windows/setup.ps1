#requires -Version 5.1
[CmdletBinding(SupportsShouldProcess)]
param([switch]$Apply)

$ErrorActionPreference = 'Stop'
$root = Join-Path $env:LOCALAPPDATA 'dotfiles\tools'
$catalog = Import-PowerShellDataFile "$PSScriptRoot\tools.psd1"
$folders = $catalog.Tools.Folder | Select-Object -Unique | ForEach-Object { Join-Path $root $_ }
if (!$Apply) {
    'Preview only. -Apply creates these directories and prepends them to this process PATH:'
    $folders
    return
}
if ($PSCmdlet.ShouldProcess($root, 'Create tool directories and update process PATH')) {
    foreach ($dir in $folders) {
        [void][IO.Directory]::CreateDirectory($dir)
    }
    $rest = $env:Path -split ';' | Where-Object { $_ -notin $folders }
    $env:Path = (@($folders) + @($rest)) -join ';'
}
