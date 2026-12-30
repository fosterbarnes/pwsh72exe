#requires -Version 7.0
param([Alias('h')][switch]$Help, [switch]$Cli, [Parameter(ValueFromRemainingArguments)][string[]]$AppArguments)
if ($Help) {
    Write-Host @'
run.ps1 [app arguments]: makes a debug build and runs it.
run.ps1 -Cli [arguments]: runs the command line version once.
r or up arrow rebuilds and restarts, q quits. If the app was already open, that copy is closed once
the build works, and opened again at the end.
'@
    return
}
. "$PSScriptRoot/helpers/scriptHelper.ps1"
trap { closeOut $_; break }
. "$PSScriptRoot/helpers/buildHelper.ps1"
syncVersion
$architecture = getHostArchitecture
if ($Cli) {
    runNativeCommand dotnet @('build', $cliCsproj, '-c', 'Debug', "-p:Platform=$architecture", '--nologo', '-v', 'quiet') 'Debug build'
    runNativeCommand "$repoRoot/src/pwsh72exe.Cli/bin/$architecture/Debug/net10.0/$cliName" @($AppArguments) $cliName
    return
}
runApp -App "$repoRoot/src/pwsh72exe/bin/$architecture/Debug/net10.0-windows/$exeName" -Arguments $AppArguments -Build {
    Write-Host "=== building $projectName $versionContents ==="
    runNativeCommand dotnet @('build', $csproj, '-c', 'Debug', "-p:Platform=$architecture", '--nologo', '-v', 'quiet') 'Debug build'
}
closeOut -Seconds 0
