[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$VaultPath,

    [switch]$Json
)

$ErrorActionPreference = 'Stop'
$vault = [System.IO.Path]::GetFullPath($VaultPath).TrimEnd('\', '/')
$errors = New-Object System.Collections.Generic.List[string]
$warnings = New-Object System.Collections.Generic.List[string]
$passed = New-Object System.Collections.Generic.List[string]

function Add-Error { param([string]$Message) $errors.Add($Message) }
function Add-Warning { param([string]$Message) $warnings.Add($Message) }
function Add-Passed { param([string]$Message) $passed.Add($Message) }

function Read-Text {
    param([string]$Path)
    return Get-Content -LiteralPath $Path -Raw -Encoding UTF8
}

function Get-FrontMatter {
    param([string]$Text)
    if (-not $Text.StartsWith('---')) { return $null }
    $match = [regex]::Match($Text, '(?s)^---\s*\r?\n(.*?)\r?\n---\s*(\r?\n|$)')
    if (-not $match.Success) { return $null }
    $map = @{}
    foreach ($line in ($match.Groups[1].Value -split "\r?\n")) {
        if ($line -match '^\s*([^:#][^:]*)\s*:\s*(.*)$') {
            $map[$matches[1].Trim()] = $matches[2].Trim()
        }
    }
    return $map
}

if (-not (Test-Path -LiteralPath $vault -PathType Container)) {
    Add-Error "知识库不存在：$vault"
}

$requiredPaths = @(
    'AGENTS.md',
    'CLAUDE.md',
    'README.md',
    '报告 reports',
    '原始资料 raw',
    '原始资料 raw\已摄入',
    '知识库 wiki',
    '知识库 wiki\资料摘要 sources',
    '知识库 wiki\实体 entities',
    '知识库 wiki\概念 concepts',
    '知识库 wiki\分析 analyses',
    '知识库 wiki\知识库综述.md',
    '知识库 wiki\目录 index.md',
    '知识库 wiki\日志 log.md',
    '知识库 wiki\全库概览.base'
)

foreach ($rel in $requiredPaths) {
    $path = Join-Path $vault $rel
    if (-not (Test-Path -LiteralPath $path)) {
        Add-Error "缺少：$rel"
    } else {
        Add-Passed "存在：$rel"
    }
}

$agentsPath = Join-Path $vault 'AGENTS.md'
if (Test-Path -LiteralPath $agentsPath) {
    $agents = Read-Text $agentsPath
    foreach ($n in 0..10) {
        if ($agents -notmatch ('(?m)^##\s+' + $n + '\b')) {
            Add-Error "AGENTS.md 缺少第 $n 节"
        }
    }
    if ($agents -notmatch '摄入素材') { Add-Error 'AGENTS.md 未定义摄入素材口令' }
    if ($agents -notmatch '体检') { Add-Error 'AGENTS.md 未定义体检口令' }
    if ($agents -notmatch '月度复盘') { Add-Error 'AGENTS.md 未定义月度复盘口令' }
    Add-Passed 'AGENTS.md 结构检查完成'
}

$claudePath = Join-Path $vault 'CLAUDE.md'
if (Test-Path -LiteralPath $claudePath) {
    if ((Read-Text $claudePath) -notmatch '@AGENTS\.md') {
        Add-Error 'CLAUDE.md 没有导入 @AGENTS.md'
    } else {
        Add-Passed 'CLAUDE.md 桥接正常'
    }
}

$readmePath = Join-Path $vault 'README.md'
if (Test-Path -LiteralPath $readmePath) {
    $readme = Read-Text $readmePath
    if ($readme -notmatch '摄入素材') { Add-Warning 'README.md 未写摄入素材口令' }
    if ($readme -notmatch '体检') { Add-Warning 'README.md 未写体检口令' }
}

$wikiRoot = Join-Path $vault '知识库 wiki'
$allowedTypes = @(
    '资料摘要', '实体/人物', '实体/机构', '实体/产品', '概念',
    '分析', '综述', '索引', '日志', '摄入报告', '体检报告'
)
$allowedStatus = @('草稿', '稳定', '过时')
$requiredHeadings = @('## 一句话', '## 要点', '## 与已有知识的关系', '## 争议或未解', '## 来源')

$wikiFiles = @()
if (Test-Path -LiteralPath $wikiRoot -PathType Container) {
    $wikiFiles = @(Get-ChildItem -LiteralPath $wikiRoot -Recurse -File -Filter '*.md' | Sort-Object FullName)
}

$pageNames = @{}
foreach ($file in $wikiFiles) {
    $key = $file.BaseName.ToLowerInvariant()
    if ($pageNames.ContainsKey($key)) {
        Add-Warning "同名页面：$($file.BaseName)"
    } else {
        $pageNames[$key] = $file.FullName
    }
}

foreach ($file in $wikiFiles) {
    $rel = $file.FullName.Substring($vault.Length + 1)
    $text = Read-Text $file.FullName
    $fm = Get-FrontMatter $text
    if ($null -eq $fm) {
        Add-Error "缺少 frontmatter：$rel"
        continue
    }
    foreach ($field in @('类型', '来源', '更新', '状态')) {
        if (-not $fm.ContainsKey($field) -or [string]::IsNullOrWhiteSpace($fm[$field])) {
            Add-Error "frontmatter 缺少 $field：$rel"
        }
    }
    if ($fm.ContainsKey('类型') -and ($allowedTypes -notcontains $fm['类型'])) {
        Add-Error "类型不在清单内（$($fm['类型'])）：$rel"
    }
    if ($fm.ContainsKey('状态') -and ($allowedStatus -notcontains $fm['状态'])) {
        Add-Error "状态非法（$($fm['状态'])）：$rel"
    }
    if ($fm.ContainsKey('更新') -and $fm['更新'] -notmatch '^\d{4}-\d{2}-\d{2}$') {
        Add-Error "更新日期格式错误：$rel"
    }
    $lineCount = ($text -split "\r?\n").Count
    if ($lineCount -gt 200) {
        Add-Warning "页面超过 200 行（$lineCount）：$rel"
    }
    if ($file.Name -notin @('目录 index.md', '日志 log.md')) {
        foreach ($heading in $requiredHeadings) {
            if ($text -notmatch [regex]::Escape($heading)) {
                Add-Error "缺少正文段 $heading：$rel"
            }
        }
    }
    Add-Passed "页面格式：$rel"
}

$basePath = Join-Path $vault '知识库 wiki\全库概览.base'
if (Test-Path -LiteralPath $basePath) {
    $base = Read-Text $basePath
    if ($base -notmatch 'file\.ext\s*==\s*"md"') {
        Add-Error '全库概览.base 缺少 file.ext == "md" 过滤'
    } else {
        Add-Passed '全库概览.base 已过滤 .base 自身'
    }
}

$allFiles = @()
if (Test-Path -LiteralPath $vault -PathType Container) {
    $allFiles = @(Get-ChildItem -LiteralPath $vault -Recurse -File -Force | Sort-Object FullName)
}
$linkNames = @{}
foreach ($file in $allFiles) {
    $linkNames[$file.Name.ToLowerInvariant()] = $true
    $linkNames[$file.BaseName.ToLowerInvariant()] = $true
    $rel = $file.FullName.Substring($vault.Length + 1).Replace('\', '/')
    $linkNames[$rel.ToLowerInvariant()] = $true
    $linkNames[($rel -replace '\.[^.]+$', '').ToLowerInvariant()] = $true
}

$broken = New-Object System.Collections.Generic.List[string]
$seenBroken = @{}
$linkPattern = [regex]'\[\[([^\]]+)\]\]'
$linkCheckRoots = @(
    (Join-Path $vault '知识库 wiki'),
    (Join-Path $vault '报告 reports')
)
$linkCheckFiles = @($allFiles | Where-Object {
    if ($_.Extension -ine '.md') { return $false }
    foreach ($root in $linkCheckRoots) {
        if ($_.FullName.StartsWith($root + '\')) { return $true }
    }
    return $false
})
foreach ($file in $linkCheckFiles) {
    $text = Read-Text $file.FullName
    $clean = [regex]::Replace($text, '(?s)```.*?```', '')
    $clean = [regex]::Replace($clean, '`[^`]*`', '')
    $clean = [regex]::Replace($clean, '(?s)<!--.*?-->', '')
    foreach ($match in $linkPattern.Matches($clean)) {
        $target = $match.Groups[1].Value.Trim()
        $target = ($target -split '\|')[0]
        $target = ($target -split '#')[0]
        $target = ($target -split '\^')[0]
        $target = $target.Trim().Replace('/', '\')
        if ([string]::IsNullOrWhiteSpace($target)) { continue }
        if ($target -match '\{\{|\.\.\.|TODO|页面名|主名|新页|素材摘要页|相关页|^X$|^x$') { continue }
        $key = $target.ToLowerInvariant()
        if ($linkNames.ContainsKey($key)) { continue }
        $parentKey = (Split-Path -Leaf $target).ToLowerInvariant()
        if ($linkNames.ContainsKey($parentKey)) { continue }
        $msg = "未解析链接 [[$($match.Groups[1].Value)]] 于 $($file.FullName.Substring($vault.Length + 1))"
        if (-not $seenBroken.ContainsKey($msg)) {
            $seenBroken[$msg] = $true
            $broken.Add($msg)
        }
    }
}
foreach ($msg in $broken) { Add-Error $msg }

$rawDir = Join-Path $vault '原始资料 raw'
$ingestedDir = Join-Path $vault '原始资料 raw\已摄入'
$rawTop = 0
$ingested = 0
if (Test-Path -LiteralPath $rawDir) {
    $rawTop = @(Get-ChildItem -LiteralPath $rawDir -File -Filter '*.md').Count
    $nonMd = @(Get-ChildItem -LiteralPath $rawDir -File | Where-Object { $_.Extension -ine '.md' })
    if ($nonMd.Count -gt 0) { Add-Warning "raw 顶层有 $($nonMd.Count) 个非 Markdown 文件" }
}
if (Test-Path -LiteralPath $ingestedDir) {
    $ingested = @(Get-ChildItem -LiteralPath $ingestedDir -File -Filter '*.md').Count
}
Add-Passed "raw 顶层 $rawTop 篇，已摄入 $ingested 篇"

$reportDir = Join-Path $vault '报告 reports'
$reportCount = 0
if (Test-Path -LiteralPath $reportDir) {
    $reportCount = @(Get-ChildItem -LiteralPath $reportDir -File -Filter '*.md').Count
}
Add-Passed "报告 $reportCount 篇"

$result = [pscustomobject]@{
    vault = $vault
    pass = ($errors.Count -eq 0)
    error_count = $errors.Count
    warning_count = $warnings.Count
    wiki_pages = $wikiFiles.Count
    raw_top = $rawTop
    ingested = $ingested
    reports = $reportCount
    errors = @($errors)
    warnings = @($warnings)
    passed = @($passed)
}

if ($Json) {
    $result | ConvertTo-Json -Depth 5
} else {
    Write-Host "验收：$(if ($result.pass) { '通过' } else { '未通过' })"
    Write-Host "知识库：$vault"
    Write-Host "wiki 页面：$($result.wiki_pages)；raw 顶层：$rawTop；已摄入：$ingested；报告：$reportCount"
    Write-Host "错误：$($errors.Count)；警告：$($warnings.Count)"
    if ($errors.Count -gt 0) {
        Write-Host ''
        Write-Host '错误：'
        $errors | ForEach-Object { Write-Host "  - $_" }
    }
    if ($warnings.Count -gt 0) {
        Write-Host ''
        Write-Host '警告：'
        $warnings | ForEach-Object { Write-Host "  - $_" }
    }
}

if ($errors.Count -gt 0) { exit 1 } else { exit 0 }

