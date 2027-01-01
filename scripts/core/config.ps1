# Everything the scripts need to know about this app.
$projectName = 'pwsh72exe'
$repoName = 'pwsh72exe'
$appPublisher = 'fosterbarnes'
$projectType = 'Published' # 'Published' makes GitHub releases. pushRelease.ps1 offers to turn it on.
$codenames = $false
$exeName = 'pwsh72exe.Gui.exe'
$cliName = 'pwsh72exe.Cli.exe'
$architectures = 'x64', 'arm64'
$appId = '{9EBDD321-C1AC-4881-8BBD-5220D11ABE1C}' # Never change it after a release: updates would install as a second app. Both versions share it, so one replaces the other.

$csproj = "$repoRoot/src/pwsh72exe/pwsh72exe.csproj"
$cliCsproj = "$repoRoot/src/pwsh72exe.Cli/pwsh72exe.Cli.csproj"

# --- How the app is compiled

function buildDebugApp($Architecture) {
    runNativeCommand dotnet @('build', $csproj, '-c', 'Debug', "-p:Platform=$Architecture", '--nologo', '-v', 'quiet') "$Architecture debug build"
}

function getDebugApp($Architecture) { "$repoRoot/src/$projectName/bin/$Architecture/Debug/net10.0-windows/$exeName" }

# Each program is one file. Only the two EXEs and the version belong in the app folder.
function buildReleaseApp($Architecture, $Folder) {
    $parts = "$Folder-parts"
    New-Item -ItemType Directory -Path $Folder -Force | Out-Null
    foreach ($part in @{ Project = $cliCsproj; Exe = $cliName }, @{ Project = $csproj; Exe = $exeName }) {
        runNativeCommand dotnet @(
            'publish', $part.Project, '-c', 'Release', '-r', "win-$Architecture", '--self-contained', 'false'
            '-p:PublishSingleFile=true', '-p:DebugType=None', '--nologo', '-v', 'quiet', '-o', "$parts/$($part.Exe)"
        ) "$($part.Exe) $Architecture release build"
        Copy-Item -LiteralPath "$parts/$($part.Exe)/$($part.Exe)" -Destination $Folder
    }
    Copy-Item -LiteralPath $versionFile -Destination "$Folder/Version"
    Remove-Item -LiteralPath $parts -Recurse -Force
}

# What check.ps1 does. Warnings count as errors.
function checkApp($Architecture) {
    foreach ($project in $csproj, $cliCsproj) {
        runNativeCommand dotnet @('build', $project, '-c', 'Debug', "-p:Platform=$Architecture", '--nologo', '-v', 'quiet', '-warnaserror') "$Architecture check"
    }
    runNativeCommand dotnet @('test', "$repoRoot/src/pwsh72exe.Tests/pwsh72exe.Tests.csproj", '--nologo', '-v', 'quiet') 'Tests'
}
