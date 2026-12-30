#requires -Version 7.0
param(
    [Parameter(Position=0)]$Target,
    [Parameter(ValueFromRemainingArguments)][object[]]$More,
    [switch]$RefreshReadme, [Alias('h')][switch]$Help
)
if ($Help) { Write-Host 'check.ps1 [targets separated by spaces]  Validate without packaging. Add -RefreshReadme to update Published links. Default is native. Examples: x64 arm64, Windows, Linux-x64, all.'; return }
. "$PSScriptRoot/helpers/scriptHelper.ps1"
trap { closeOut $_; break }
. "$PSScriptRoot/helpers/buildHelper.ps1"

function checkApp {
    param($architectures)
    foreach ($arch in $architectures) {
        foreach ($project in $csproj, $cliCsproj) {
            runNativeCommand dotnet @('build', $project, '-c', 'Debug', "-p:Platform=$arch", '--nologo', '-v', 'quiet', '-warnaserror') "Debug $arch build"
        }
    }
    runNativeCommand dotnet @('test', $testsCsproj, '--nologo', '-v', 'quiet') 'Tests'
}

$selected = @(selectTargets $PSBoundParameters)
assertBuildTools $selected
assertVersion
$local = @(localArchitectures $selected)
if ($local.Count) {
    checkApp $local
    Write-Host "Debug builds passed for $($local -join ', '), and the tests passed."
}
invokeRemoteTargets $selected check
checkDownloadLinks -Refresh:$RefreshReadme
Write-Host "$projectName $versionContents checks complete."
closeOut
