[CmdletBinding()]
param(
    [ValidateSet('WorkBuddy', 'Codex', 'Both')]
    [string]$Target = 'Both',

    [switch]$Force
)

$ErrorActionPreference = 'Stop'
$source = Split-Path -Parent $PSScriptRoot
$targets = @()

if ($Target -in @('WorkBuddy', 'Both')) {
    $targets += @{ Name = 'WorkBuddy'; Path = (Join-Path $env:USERPROFILE '.workbuddy\skills\obsidian-second-brain') }
}
if ($Target -in @('Codex', 'Both')) {
    $targets += @{ Name = 'Codex'; Path = (Join-Path $env:USERPROFILE '.codex\skills\obsidian-second-brain') }
}

foreach ($item in $targets) {
    $dest = [System.IO.Path]::GetFullPath($item.Path).TrimEnd('\', '/')
    if ($dest -ieq $source) {
        Write-Host "$($item.Name)：已是当前目录，跳过。"
        continue
    }
    if (Test-Path -LiteralPath $dest) {
        if (-not $Force) {
            Write-Host "$($item.Name)：目标已存在，未覆盖。加 -Force 才更新：$dest"
            continue
        }
        $backupRoot = Join-Path $env:LOCALAPPDATA ('ObsidianSecondBrain\backups\skill-' + $item.Name + '-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
        New-Item -ItemType Directory -Force -Path $backupRoot | Out-Null
        Copy-Item -LiteralPath $dest -Destination (Join-Path $backupRoot 'obsidian-second-brain') -Recurse -Force
        Write-Host "$($item.Name)：已备份到 $backupRoot"
    }
    $parent = Split-Path -Parent $dest
    New-Item -ItemType Directory -Force -Path $parent | Out-Null
    New-Item -ItemType Directory -Force -Path $dest | Out-Null
    Get-ChildItem -LiteralPath $source -Force | Copy-Item -Destination $dest -Recurse -Force
    Write-Host "$($item.Name)：已安装到 $dest"
}

