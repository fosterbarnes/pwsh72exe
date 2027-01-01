# pwsh72exe

Pwsh script .exe wrapper. Windows only. C# .NET 10 WPF

<!-- Quick Reference -->
<table border="0">
<tbody>
<tr><th>Windows x64</th><th>Windows arm64</th></tr>
<tr>
<td valign="top"><a href="https://github.com/fosterbarnes/pwsh72exe/releases/download/v0.0.3/pwsh72exe_v0.0.3_windows-x64_installer.exe"><img src="https://raw.githubusercontent.com/fosterbarnes/res/main/btn/winX64InstallerExe.svg" width="180" height="auto" alt="pwsh72exe_v0.0.3_windows-x64_installer.exe"/></a></td>
<td valign="top"><a href="https://github.com/fosterbarnes/pwsh72exe/releases/download/v0.0.3/pwsh72exe_v0.0.3_windows-arm64_installer.exe"><img src="https://raw.githubusercontent.com/fosterbarnes/res/main/btn/winArm64InstallerExe.svg" width="180" height="auto" alt="pwsh72exe_v0.0.3_windows-arm64_installer.exe"/></a></td>
</tr>
<tr>
<td valign="top"><a href="https://github.com/fosterbarnes/pwsh72exe/releases/download/v0.0.3/pwsh72exe_v0.0.3_windows-x64_portable.zip"><img src="https://raw.githubusercontent.com/fosterbarnes/res/main/btn/winX64PortableZip.svg" width="180" height="auto" alt="pwsh72exe_v0.0.3_windows-x64_portable.zip"/></a></td>
<td valign="top"><a href="https://github.com/fosterbarnes/pwsh72exe/releases/download/v0.0.3/pwsh72exe_v0.0.3_windows-arm64_portable.zip"><img src="https://raw.githubusercontent.com/fosterbarnes/res/main/btn/winArm64PortableZip.svg" width="180" height="auto" alt="pwsh72exe_v0.0.3_windows-arm64_portable.zip"/></a></td>
</tr>
</tbody>
</table>
<!-- End Quick Reference -->


<img src="./res/scr/1.png" width="600" style="margin: 20px; padding: 20px;">

## Examples

- [`hello.ps1`](src/examples/hello.ps1): a minimal script to wrap into an EXE.

## Requirements

- .NET 10 SDK
- PowerShell 7
- Inno Setup 6 for installers
- GitHub CLI for release scripts
- ImageMagick (`magick`) for installer icon helpers

## Versioning

- Version: `VERSION`, changed with `scripts/bump.ps1`
