[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$VaultPath,

    [ValidateSet('New', 'Upgrade')]
    [string]$Mode = 'New',

    [string]$AttachmentsPath,

    [switch]$Demo,

    [switch]$Apply
)

$ErrorActionPreference = 'Stop'
$skillRoot = Split-Path -Parent $PSScriptRoot
$assetRoot = Join-Path $skillRoot 'assets\vault'
$date = Get-Date -Format 'yyyy-MM-dd'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'

function Write-Utf8NoBom {
    param([string]$Path, [string]$Content)
    $encoding = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $encoding)
}

function Resolve-FullPath {
    param([string]$Path)
    $full = [System.IO.Path]::GetFullPath($Path)
    $root = [System.IO.Path]::GetPathRoot($full)
    if ($full.Length -gt $root.Length) {
        $full = $full.TrimEnd('\', '/')
    }
    return $full
}

function Test-ForbiddenTarget {
    param([string]$Path)
    $full = Resolve-FullPath $Path
    $root = [System.IO.Path]::GetPathRoot($full)
    if ($full.Length -le $root.Length) { return $true }
    $root = $root.TrimEnd('\', '/')
    $homePath = Resolve-FullPath $env:USERPROFILE
    $forbidden = @(
        $root,
        $homePath,
        (Resolve-FullPath 'C:\Windows'),
        (Resolve-FullPath 'C:\Program Files'),
        (Resolve-FullPath 'C:\Program Files (x86)')
    )
    foreach ($item in $forbidden) {
        if ($full -ieq $item) { return $true }
    }
    return $false
}

function New-ReportPath {
    param([string]$Directory, [string]$BaseName)
    $path = Join-Path $Directory ($BaseName + '.md')
    if (-not (Test-Path -LiteralPath $path)) { return $path }
    $path = Join-Path $Directory ($BaseName + '-复核.md')
    if (-not (Test-Path -LiteralPath $path)) { return $path }
    return Join-Path $Directory ($BaseName + '-复核-' + $stamp + '.md')
}

$vault = Resolve-FullPath $VaultPath
if (Test-ForbiddenTarget $vault) {
    throw "拒绝写入系统目录或根目录：$vault"
}

if ([string]::IsNullOrWhiteSpace($AttachmentsPath)) {
    $parent = Split-Path -Parent $vault
    $AttachmentsPath = Join-Path $parent '第二大脑附件库'
}
$attachments = Resolve-FullPath $AttachmentsPath
if (Test-ForbiddenTarget $attachments) {
    throw "附件目录不能是系统目录或根目录：$attachments"
}
if ($attachments -ieq $vault -or $attachments.StartsWith($vault + '\') -or $vault.StartsWith($attachments + '\')) {
    throw "附件目录不能与知识库互相包含：$attachments"
}

if ($Mode -eq 'New') {
    if (Test-Path -LiteralPath $vault) {
        $existing = @(Get-ChildItem -LiteralPath $vault -Force -ErrorAction SilentlyContinue)
        if ($existing.Count -gt 0) {
            throw "新建模式要求目标为空；已有内容请用 -Mode Upgrade：$vault"
        }
    }
} else {
    if (-not (Test-Path -LiteralPath $vault -PathType Container)) {
        throw "升级模式要求目标库已存在：$vault"
    }
}

$vaultName = Split-Path -Leaf $vault
$directories = @(
    '报告 reports',
    '原始资料 raw',
    '原始资料 raw\已摄入',
    '知识库 wiki',
    '知识库 wiki\资料摘要 sources',
    '知识库 wiki\实体 entities',
    '知识库 wiki\概念 concepts',
    '知识库 wiki\分析 analyses'
)

$fileMap = @(
    @{ Source = 'AGENTS.md.tpl'; Target = 'AGENTS.md' },
    @{ Source = 'CLAUDE.md'; Target = 'CLAUDE.md' },
    @{ Source = 'README.md.tpl'; Target = 'README.md' },
    @{ Source = '全库概览.base'; Target = '知识库 wiki\全库概览.base' },
    @{ Source = '知识库综述.md.tpl'; Target = '知识库 wiki\知识库综述.md' },
    @{ Source = '目录 index.md.tpl'; Target = '知识库 wiki\目录 index.md' },
    @{ Source = '日志 log.md.tpl'; Target = '知识库 wiki\日志 log.md' }
)

$replacements = @{
    '{{VAULT_NAME}}' = $vaultName
    '{{DATE}}' = $date
    '{{ATTACHMENTS_PATH}}' = $attachments
}

$plannedDirs = New-Object System.Collections.Generic.List[string]
$plannedFiles = New-Object System.Collections.Generic.List[object]
$skipped = New-Object System.Collections.Generic.List[string]

foreach ($dir in $directories) {
    $full = Join-Path $vault $dir
    if (-not (Test-Path -LiteralPath $full -PathType Container)) {
        $plannedDirs.Add($dir)
    }
}

foreach ($item in $fileMap) {
    $source = Join-Path $assetRoot $item.Source
    $target = Join-Path $vault $item.Target
    if (Test-Path -LiteralPath $target) {
        $skipped.Add($item.Target)
    } else {
        $plannedFiles.Add([pscustomobject]@{ Source = $source; Target = $target; Relative = $item.Target })
    }
}

if ($Demo) {
    $demoTarget = Join-Path $vault '原始资料 raw\演示素材.md'
    if (Test-Path -LiteralPath $demoTarget) {
        $skipped.Add('原始资料 raw\演示素材.md')
    } else {
        $plannedFiles.Add([pscustomobject]@{
            Source = (Join-Path $skillRoot 'assets\demo\演示素材.md')
            Target = $demoTarget
            Relative = '原始资料 raw\演示素材.md'
        })
    }
}

$plannedAttachments = -not (Test-Path -LiteralPath $attachments -PathType Container)

Write-Host "模式：$Mode"
Write-Host "知识库：$vault"
Write-Host "附件库：$attachments"
Write-Host ''
Write-Host '将创建目录：'
if ($plannedDirs.Count -eq 0) { Write-Host '  （无）' } else { $plannedDirs | ForEach-Object { Write-Host "  $_" } }
Write-Host '将写入文件：'
if ($plannedFiles.Count -eq 0) { Write-Host '  （无）' } else { $plannedFiles | ForEach-Object { Write-Host "  $($_.Relative)" } }
Write-Host '将跳过已有文件：'
if ($skipped.Count -eq 0) { Write-Host '  （无）' } else { $skipped | ForEach-Object { Write-Host "  $_" } }
if ($plannedAttachments) { Write-Host "将创建库外附件目录：$attachments" }

if (-not $Apply) {
    Write-Host ''
    Write-Host '当前为预览，未写入任何文件。确认后加 -Apply。'
    exit 0
}

foreach ($dir in $plannedDirs) {
    New-Item -ItemType Directory -Force -Path (Join-Path $vault $dir) | Out-Null
}
if ($plannedAttachments) {
    New-Item -ItemType Directory -Force -Path $attachments | Out-Null
}

$written = New-Object System.Collections.Generic.List[string]
foreach ($item in $plannedFiles) {
    $content = Get-Content -LiteralPath $item.Source -Raw -Encoding UTF8
    foreach ($key in $replacements.Keys) {
        $content = $content.Replace($key, $replacements[$key])
    }
    $parent = Split-Path -Parent $item.Target
    if (-not (Test-Path -LiteralPath $parent -PathType Container)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }
    Write-Utf8NoBom -Path $item.Target -Content $content
    $written.Add($item.Relative)
}

if ($written.Count -eq 0 -and $plannedDirs.Count -eq 0 -and -not $plannedAttachments) {
    Write-Host ''
    Write-Host '没有需要写入的变更；未生成重复搭建记录。'
    exit 0
}

$reportDir = Join-Path $vault '报告 reports'
$reportPath = New-ReportPath -Directory $reportDir -BaseName "搭建-$date"
$lines = @(
    "# 搭建记录 · $date",
    '',
    "> 模式：$Mode",
    "> 知识库：$vault",
    "> 附件库：$attachments",
    '',
    '## 写入文件',
    ''
)
if ($written.Count -eq 0) { $lines += '- 无（全部跳过）' } else { $written | ForEach-Object { $lines += "- $_" } }
$lines += ''
$lines += '## 跳过文件'
$lines += ''
if ($skipped.Count -eq 0) { $lines += '- 无' } else { $skipped | ForEach-Object { $lines += "- $_" } }
$lines += ''
$lines += '## 说明'
$lines += ''
$lines += '- 本次未删除任何文件。'
$lines += '- 本地 Markdown 请放入 `原始资料 raw/` 顶层。'
$lines += '- 未实际创建定时任务，不得在本记录中写成已创建。'
Write-Utf8NoBom -Path $reportPath -Content ($lines -join "`r`n")

Write-Host ''
Write-Host "已写入 $($written.Count) 个文件，跳过 $($skipped.Count) 个。"
Write-Host "搭建记录：$reportPath"

