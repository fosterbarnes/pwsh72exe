$supportedTargets = 'Windows-x64'
$projectType = 'Published'
$codenames = $false
$targets = @{ Windows = 'x64' }
$packages = @{ Windows = 'installer', 'zip' }
$projectName = 'pwsh72exe'
$repoName = 'pwsh72exe'
$appPublisher = 'fosterbarnes'
$exeName = 'pwsh72exe.Gui.exe'
$cliName = 'pwsh72exe.Cli.exe'
# Never change it: updates would install as a second app.
$appId = '{9EBDD321-C1AC-4881-8BBD-5220D11ABE1C}'
$installFolder = '{userappdata}\pwsh72exe'
$csproj = "$repoRoot/src/pwsh72exe/pwsh72exe.csproj"
$cliCsproj = "$repoRoot/src/pwsh72exe.Cli/pwsh72exe.Cli.csproj"
$testsCsproj = "$repoRoot/src/pwsh72exe.Tests/pwsh72exe.Tests.csproj"
