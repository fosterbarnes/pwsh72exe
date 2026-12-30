#requires -Version 7.0
param(
    [Parameter(Position=0)]$Target,
    [Parameter(ValueFromRemainingArguments)][object[]]$More,
    [Alias('h')][switch]$Help
)
if ($Help) { Write-Host 'build.ps1 [targets separated by spaces]  Build release binaries in publish/build/. Default is native. Examples: x64 arm64, Windows, Linux-x64, all.'; return }
. "$PSScriptRoot/helpers/scriptHelper.ps1"
trap { closeOut $_; break }
. "$PSScriptRoot/helpers/buildHelper.ps1"

function buildTarget($Architecture) {
    $folder = "$buildFolder/windows-$Architecture"
    $temp = "$folder-parts"
    deleteDir $folder
    deleteDir $temp
    New-Item -ItemType Directory -Path $folder -Force | Out-Null
    # Each program is one file. Only the two EXEs and the version belong in the app folder.
    $options = '-c', 'Release', '-r', "win-$Architecture", '--self-contained', 'false', '-p:PublishSingleFile=true', '-p:DebugType=None'
    foreach ($part in @{ Project = $cliCsproj; Exe = $cliName }, @{ Project = $csproj; Exe = $exeName }) {
        runNativeCommand dotnet (@('publish', $part.Project) + $options + @('-o', "$temp/$($part.Exe)")) "$($part.Exe) $Architecture build"
        Copy-Item -LiteralPath "$temp/$($part.Exe)/$($part.Exe)" -Destination $folder
    }
    Copy-Item -LiteralPath $version -Destination "$folder/Version"
    deleteDir $temp
}

$selected = @(selectTargets $PSBoundParameters)
assertBuildTools $selected
syncVersion
foreach ($arch in localArchitectures $selected) {
    Write-Host "=== building $projectName $versionContents $arch ==="
    buildTarget $arch
}
invokeRemoteTargets $selected build
closeOut
