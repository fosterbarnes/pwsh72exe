#requires -Version 7.0
# Non-interactive push for the agent-push skill. agentPush.json beside this script says which steps
# this repo has; -Context prints them (and only them) plus what the agent needs to write
# buildNotes.txt. The default mode validates the message, folds checkpoint commits, runs prePush.ps1
# and push.ps1 quietly, then reports. Releases stay with pushRelease.ps1 (user-run).
# -Quick pushes changes that touch no app files (agentPush.json "appPaths"): plain line 1, no build notes, tests or checks.
[CmdletBinding()]
param([Alias('h')][switch]$Help, [switch]$Context, [switch]$Quick, [string]$ApprovedRange)
$ErrorActionPreference = 'Stop'
if ($Help) { Write-Host 'agentPush.ps1 [-Context] [-Quick] [-ApprovedRange <base..tip>]'; return }
. "$PSScriptRoot\scriptHelper.ps1"
Set-Location -LiteralPath $repoRoot

$settings = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'agentPush.json') -Raw | ConvertFrom-Json
$steps = @(
    if ($settings.buildNotes) { 'buildNotes' }
    'message'
    if ($settings.tests) { 'tests' }
    'push'
)

function invokePushGit {
    git @args
    if ($LASTEXITCODE) { throw "git $args failed." }
}

# Review and push the same branch. Pin both ends so approval cannot cover a different set of commits.
$pushBranch = invokePushGit symbolic-ref --quiet --short HEAD
$upstream = invokePushGit rev-parse --symbolic-full-name '@{u}'
if ($upstream -cne "refs/remotes/origin/$pushBranch") { throw "Expected origin/$pushBranch as upstream, found $upstream." }
$pushBase = invokePushGit rev-parse $upstream
$pushTip = invokePushGit rev-parse HEAD
if ((invokePushGit merge-base $pushBase $pushTip) -ne $pushBase) { throw "Branch is behind or diverged from origin/$pushBranch." }
$pushRange = "$pushBase..$pushTip"
$unpushed = @(invokePushGit log --reverse --format='%h %s' $pushRange)
$needsApproval = [bool]($unpushed | Where-Object { $_ -notmatch '^\w+ checkpoint:' })
$fold = $unpushed.Count -gt 0 -and -not $needsApproval
$pushOnly = $needsApproval -and -not (invokePushGit status --porcelain)
if (-not $unpushed -and -not (invokePushGit status --porcelain)) {
    if ($Context) { Write-Host 'Nothing to commit or push.'; return }
    throw 'Nothing to commit or push.'
}
if (-not $Context -and ($needsApproval -or $ApprovedRange) -and $ApprovedRange -cne $pushRange) {
    throw 'Missing or stale approval. Run -Context and confirm the listed commits before pushing.'
}

function showPushPlan {
    if ($fold) { Write-Host "NOTE: $($unpushed.Count) checkpoint commit(s) will be folded into this push." }
    if ($needsApproval) {
        Write-Host 'ACTION: Ask before pushing these existing commits unchanged:'
        $unpushed
        Write-Host "After approval, pass -ApprovedRange $pushRange"
    }
}

function assertPushHead {
    if ((invokePushGit symbolic-ref --short HEAD) -cne $pushBranch -or (invokePushGit rev-parse HEAD) -ne $pushTip) {
        throw 'Branch changed during checks. Run -Context again.'
    }
}

$notesChanged = -not $pushOnly -and (testBuildNotesChanged)

# Folds checkpoint commits, runs each script in-process as one pipeline so closeOut stays a no-op
# (log tail printed only on failure), then reports the pushed commit.
function invokePushScripts {
    param([Parameter(Mandatory)][string[]]$Scripts)
    assertPushHead
    if ($fold) {
        invokePushGit reset -q --soft $pushBase
        $pushTip = $pushBase
        Write-Host "Folded $($unpushed.Count) checkpoint commit(s); their changes are staged."
    }
    $previousPipeline = $env:BASE_BUILD_PIPELINE
    try {
        $env:BASE_BUILD_PIPELINE = '1'
        foreach ($script in $Scripts) {
            if ($script -eq 'push') {
                Set-Location -LiteralPath $repoRoot
                assertPushHead
                if ($pushOnly) {
                    if (invokePushGit status --porcelain) { throw 'Checks changed the working tree. Run -Context again.' }
                    invokePushGit push -q origin "${pushTip}:refs/heads/$pushBranch"
                    continue
                }
            }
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
    Write-Host "--- pushed to origin/$pushBranch"
    invokePushGit log --reverse --format='%h %B' --name-status "$pushBase..HEAD"
}

# Quick push: no path changed since the upstream may match agentPush.json "appPaths"; an app file
# needs the full push (build notes, checks).
if ($Quick) {
    if (-not $settings.appPaths) { throw 'agentPush.json has no "appPaths"; quick push needs it.' }
    $blockers = @(@(git -c core.quotepath=false diff --name-only '@{u}') + @(git -c core.quotepath=false ls-files -o --exclude-standard) |
        Where-Object { $_ -and $_ -match $settings.appPaths -and $_ -notmatch '\.md$' })
    if ($Context) {
        Write-Host "branch: $(git branch --show-current)"
        if ($blockers) {
            Write-Host "ACTION: not a quick push (app files changed); use the full push. App files: $($blockers -join ', ')"
            return
        }
        showPushPlan
        if ($pushOnly) { Write-Host 'steps: push'; return }
        Write-Host 'steps: message, push'
        Write-Host 'line 1: a plain summary, 72 characters or fewer, no version or tag; body optional'
        Write-Host 'message file: buildNotes.txt at the repo root (git-ignored)'
        Write-Host '--- status'
        git status --short 2>$null
        Write-Host '--- last 10 subjects'
        git log -10 --format=%s
        if (-not $pushOnly -and $notesChanged) { Write-Host 'WARN: buildNotes.txt already holds a new message; overwrite it.' }
        return
    }
    if ($blockers) { throw "Not a quick push (app files changed); use the full push. App files: $($blockers -join ', ')" }
    if (-not $pushOnly) {
        if (-not $notesChanged) { throw 'buildNotes.txt (repo root) has no new message: missing, empty, or line 1 matches the last commit; write the new message first.' }
        $subject = @([IO.File]::ReadAllLines($buildNotes))[0].Trim()
        if ($subject.Length -gt 72) { throw "Line 1 is $($subject.Length) characters; the limit is 72." }
        if ($subject -match '[^\x20-\x7E]') { throw 'Line 1 must be plain ASCII.' }
    }
    invokePushScripts @('push')
    return
}

if ($Context) {
    Write-Host "branch: $(git branch --show-current)  version: $versionContents  tag: $tag"
    showPushPlan
    if ($pushOnly) { $steps = @('push') }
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
    if (-not $pushOnly -and $notesChanged) { Write-Host 'WARN: buildNotes.txt already holds a new message; overwrite it.' }
    return
}

# Fail on a bad message or state before the slow checks run.
if (-not $pushOnly) {
    if (-not $notesChanged) { throw 'buildNotes.txt (repo root) has no new message: missing, empty, or line 1 matches the last commit; write the new message first.' }
    $lines = @([IO.File]::ReadAllLines($buildNotes))
    if ($lines.Count -lt 3 -or -not $lines[0].Trim() -or $lines[1].Trim() -or -not ($lines[2..($lines.Count - 1)] -join '').Trim()) {
        throw 'buildNotes.txt needs line 1, one blank line, then a non-empty body.'
    }
}
invokePushScripts @('prePush', 'push')
