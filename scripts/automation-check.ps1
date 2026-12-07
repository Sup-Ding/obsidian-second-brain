[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$VaultPath,

    [switch]$Json
)

$ErrorActionPreference = 'Stop'
$vault = [System.IO.Path]::GetFullPath($VaultPath).TrimEnd('\', '/')
$db = Join-Path $env:USERPROFILE '.workbuddy\workbuddy.db'
$expected = @('自动知识摄入', '知识库体检', '月度复盘')

$memoryHits = New-Object System.Collections.Generic.List[string]
$memoryRoot = Join-Path $env:USERPROFILE '.workbuddy\memory\automations'
if (Test-Path -LiteralPath $memoryRoot -PathType Container) {
    Get-ChildItem -LiteralPath $memoryRoot -Recurse -File -Filter 'memory.md' -ErrorAction SilentlyContinue | ForEach-Object {
        $text = Get-Content -LiteralPath $_.FullName -Raw -Encoding UTF8
        foreach ($name in $expected) {
            if ($text -match [regex]::Escape($name)) {
                $memoryHits.Add($name)
            }
        }
    }
}

if (-not (Test-Path -LiteralPath $db)) {
    $result = [pscustomobject]@{
        database = $db
        database_found = $false
        tasks = @()
        missing = $expected
        memory_hits = @($memoryHits | Sort-Object -Unique)
        note = '未找到 WorkBuddy 数据库，无法确认任务已创建；memory 命中不等于任务已创建。'
    }
} else {
    $python = Get-Command python -ErrorAction SilentlyContinue
    if ($null -eq $python) {
        $result = [pscustomobject]@{
            database = $db
            database_found = $true
            tasks = @()
            missing = $expected
            memory_hits = @($memoryHits | Sort-Object -Unique)
            note = '找不到 python，无法读取数据库；不要据此声称任务已创建。'
        }
    } else {
        $temp = Join-Path $env:TEMP ('obsidian-second-brain-check-' + $PID + '.py')
        $pythonCode = @'
import sqlite3, json, sys, os, datetime

vault = os.path.normcase(os.path.normpath(sys.argv[1]))
db = sys.argv[2]
expected = ["自动知识摄入", "知识库体检", "月度复盘"]

def iso(ms):
    if not ms:
        return ""
    try:
        return datetime.datetime.fromtimestamp(int(ms) / 1000).astimezone().isoformat(timespec="seconds")
    except Exception:
        return str(ms)

con = sqlite3.connect("file:" + db + "?mode=ro", uri=True)
con.row_factory = sqlite3.Row
tasks = []
for row in con.execute("select id,name,status,schedule_type,rrule,next_run_at,last_run_at,cwds,prompt from automations where deleted_at is null order by updated_at desc"):
    try:
        cwds = json.loads(row["cwds"] or "[]")
    except Exception:
        cwds = []
    normalized = []
    for cwd in cwds:
        try:
            normalized.append(os.path.normcase(os.path.normpath(str(cwd))))
        except Exception:
            pass
    related = any(vault == cwd or vault.startswith(cwd + os.sep) or cwd.startswith(vault + os.sep) for cwd in normalized)
    if related:
        tasks.append({
            "id": row["id"],
            "name": row["name"],
            "status": row["status"],
            "schedule_type": row["schedule_type"],
            "rrule": row["rrule"],
            "next_run": iso(row["next_run_at"]),
            "last_run": iso(row["last_run_at"]),
            "cwds": cwds
        })
con.close()
present = {t["name"] for t in tasks}
missing = [name for name in expected if name not in present]
print(json.dumps({"tasks": tasks, "missing": missing}, ensure_ascii=False))
'@
        try {
            [System.IO.File]::WriteAllText($temp, $pythonCode, (New-Object System.Text.UTF8Encoding($false)))
            $raw = & $python.Source $temp $vault $db 2>&1
            if ($LASTEXITCODE -ne 0) { throw ($raw -join "`n") }
            $parsed = $raw | ConvertFrom-Json
            $result = [pscustomobject]@{
                database = $db
                database_found = $true
                tasks = @($parsed.tasks)
                missing = @($parsed.missing)
                memory_hits = @($memoryHits | Sort-Object -Unique)
                note = '只读核验：数据库有记录才算已创建；memory 命中不等于任务已创建。'
            }
        } catch {
            $result = [pscustomobject]@{
                database = $db
                database_found = $true
                tasks = @()
                missing = $expected
                memory_hits = @($memoryHits | Sort-Object -Unique)
                note = "读取数据库失败：$($_.Exception.Message)"
            }
        } finally {
            if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Force }
        }
    }
}

if ($Json) {
    $result | ConvertTo-Json -Depth 6
} else {
    Write-Host "自动化核验：$vault"
    Write-Host "数据库：$($result.database)（存在：$($result.database_found)）"
    Write-Host "找到任务：$($result.tasks.Count) / 3"
    foreach ($task in $result.tasks) {
        Write-Host "  - $($task.name)｜$($task.status)｜$($task.rrule)｜下次：$($task.next_run)｜最近：$($task.last_run)"
    }
    if ($result.missing.Count -gt 0) {
        Write-Host "未找到：$($result.missing -join '、')"
    }
    if ($result.memory_hits.Count -gt 0) {
        Write-Host "memory 命中：$($result.memory_hits -join '、')"
    }
    Write-Host $result.note
}

exit 0

