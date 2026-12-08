#requires -Version 7.0
# Non-interactive push for the agent-push skill. agentPush.json beside this script says which steps
# this repo has; -Context prints them (and only them) plus what the agent needs to write
# buildNotes.txt. The default mode validates the message, folds checkpoint commits, runs prePush.ps1
# and push.ps1 quietly, then reports. Releases stay with pushRelease.ps1 (user-run).
# -Quick pushes changes that touch no app files (agentPush.json "appPaths"): plain line 1, no build notes, tests or checks.
param([Alias('h')][switch]$Help, [switch]$Context, [switch]$Quick)
$ErrorActionPreference = 'Stop'
if ($Help) { Write-Host 'agentPush.ps1 [-Context] [-Quick]'; return }
. "$PSScriptRoot\scriptHelper.ps1"
Set-Location -LiteralPath $repoRoot

$settings = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'agentPush.json') -Raw | ConvertFrom-Json
$steps = @(
    if ($settings.buildNotes) { 'buildNotes' }
    'message'
    if ($settings.tests) { 'tests' }
    'push'
)
$notesChanged = testBuildNotesChanged

# Commits since the last push. All `checkpoint:` commits (core "Local commits") are folded back into
# uncommitted changes before the push; any other commit stops the push for the user to decide.
$unpushed = @(git log '@{u}..HEAD' --format=%s)
if ($LASTEXITCODE) { throw 'git log @{u}..HEAD failed: the branch needs an upstream.' }
$strangers = @($unpushed | Where-Object { $_ -notlike 'checkpoint:*' })

# Folds checkpoint commits, runs each script in-process as one pipeline so closeOut stays a no-op
# (log tail printed only on failure), then reports the pushed commit.
function invokePushScripts {
    param([Parameter(Mandatory)][string[]]$Scripts)
    if ($unpushed) {
        runNativeCommand git @('reset', '--soft', '@{u}') 'git reset --soft @{u} (fold checkpoints)'
        if (git log '@{u}..HEAD' --format=%s) { throw 'Checkpoint fold left commits ahead of the upstream.' }
        Write-Host "Folded $($unpushed.Count) checkpoint commit(s); their changes are staged."
    }
    $previousPipeline = $env:BASE_BUILD_PIPELINE
    try {
        $env:BASE_BUILD_PIPELINE = '1'
        foreach ($script in $Scripts) {
            $log = [Collections.Generic.List[string]]::new()
            try { & "$PSScriptRoot\$script.ps1" *>&1 | ForEach-Object { $log.Add("$_") } }
            catch {
                $log | Select-Object -Last 40
                throw "$script.ps1 failed: $_"
            }
            Write-Host "$script.ps1 passed."
        }
    } finally {
        $env:BASE_BUILD_PIPELINE = $previousPipeline
    }
    Set-Location -LiteralPath $repoRoot
    Write-Host "--- pushed $(git log -1 --format=%h) to origin/$(git branch --show-current)"
    git show -s --format=%B HEAD
    git show --name-status --format= HEAD
}

# Quick push: no path changed since the upstream may match agentPush.json "appPaths"; an app file
# needs the full push (build notes, checks).
if ($Quick) {
    if (-not $settings.appPaths) { throw 'agentPush.json has no "appPaths"; quick push needs it.' }
    $blockers = @(@(git -c core.quotepath=false diff --name-only '@{u}') + @(git -c core.quotepath=false ls-files -o --exclude-standard) |
        Where-Object { $_ -and $_ -match $settings.appPaths -and $_ -notmatch '\.md$' })
    if ($Context) {
        Write-Host "branch: $(git branch --show-current)"
        Write-Host 'steps: message, push'
        Write-Host 'line 1: a plain summary, 72 characters or fewer, no version or tag; body optional'
        Write-Host 'message file: buildNotes.txt at the repo root (git-ignored)'
        Write-Host '--- status'
        git status --short 2>$null
        Write-Host '--- last 10 subjects'
        git log -10 --format=%s
        if ($unpushed -and -not $strangers) { Write-Host "NOTE: $($unpushed.Count) checkpoint commit(s) will be folded into this push." }
        if ($strangers) { Write-Host "ACTION: unpushed commits that are not checkpoints; ask the user before pushing: $($strangers -join ' | ')" }
        if ($blockers) { Write-Host "ACTION: not a quick push (app files changed); use the full push. App files: $($blockers -join ', ')" }
        if ($notesChanged) { Write-Host 'WARN: buildNotes.txt already holds a new message; overwrite it.' }
        return
    }
    if ($strangers) { throw "Unpushed commits that are not checkpoints: $($strangers -join ' | '). Ask the user." }
    if ($blockers) { throw "Not a quick push (app files changed); use the full push. App files: $($blockers -join ', ')" }
    if (-not $notesChanged) { throw 'buildNotes.txt (repo root) has no new message: missing, empty, or line 1 matches the last commit; write the new message first.' }
    $subject = @([IO.File]::ReadAllLines($buildNotes))[0].Trim()
    if ($subject.Length -gt 72) { throw "Line 1 is $($subject.Length) characters; the limit is 72." }
    if ($subject -match '[^\x20-\x7E]') { throw 'Line 1 must be plain ASCII.' }
    invokePushScripts @('push')
    return
}

if ($Context) {
    Write-Host "branch: $(git branch --show-current)  version: $versionContents  tag: $tag"
    Write-Host "steps: $($steps -join ', ')"
    Write-Host 'message file: buildNotes.txt at the repo root (git-ignored); format in AGENTS.md "buildNotes.txt (release copy)"'
    if ($settings.tests) { Write-Host 'tests: dotnet test src\pwsh72exe.Tests' }
    Write-Host '--- status'
    git status --short 2>$null
    if ($settings.buildNotes) {
        Write-Host '--- new buildNotes.md entries (dated after the last commit)'
        getNewBuildNotesEntries
    }
    Write-Host '--- last 10 subjects'
    git log -10 --format=%s
    Write-Host '--- last commit message (style sample)'
    git log -1 --format=%B
    if ($unpushed -and -not $strangers) { Write-Host "NOTE: $($unpushed.Count) checkpoint commit(s) will be folded into this push." }
    if ($strangers) { Write-Host "ACTION: unpushed commits that are not checkpoints; ask the user before pushing: $($strangers -join ' | ')" }
    if ($notesChanged) { Write-Host 'WARN: buildNotes.txt already holds a new message; overwrite it.' }
    return
}

# Fail on a bad message or state before the slow checks run.
if ($strangers) { throw "Unpushed commits that are not checkpoints: $($strangers -join ' | '). Ask the user." }
if (-not $notesChanged) { throw 'buildNotes.txt (repo root) has no new message: missing, empty, or line 1 matches the last commit; write the new message first.' }
$lines = @([IO.File]::ReadAllLines($buildNotes))
if ($lines.Count -lt 3 -or -not $lines[0].Trim() -or $lines[1].Trim() -or -not ($lines[2..($lines.Count - 1)] -join '').Trim()) {
    throw 'buildNotes.txt needs line 1, one blank line, then a non-empty body.'
}

invokePushScripts @('prePush', 'push')
