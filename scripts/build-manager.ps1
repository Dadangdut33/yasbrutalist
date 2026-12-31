# Build from the same manifest as the shell archive, wheel and release notes.
[CmdletBinding()]
param([string]$Compiler)
$ErrorActionPreference = 'Stop'
Push-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
try {
    $version = (Get-Content -LiteralPath manifest.json -Raw | ConvertFrom-Json).shellVersion
    if ($version -cnotmatch '^\d+\.\d+\.\d+(?:-(?:alpha|beta|rc)\.?\d+)?$') { throw "Invalid version" }
    if (!$Compiler) {
        $cmd = Get-Command ISCC.exe -ErrorAction SilentlyContinue
        if ($cmd) { $Compiler = $cmd.Source }
        else {
            $Compiler = @("$env:ProgramFiles\Inno Setup 7\ISCC.exe",
                "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
                "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe") |
                Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
        }
    }
    if (!$Compiler) { throw 'Install Inno Setup 6.3 or newer, or supply -Compiler with the path to ISCC.exe.' }
    $deps = @('run','--no-project','--python','3.12','--with','pyinstaller>=6.11,<7','--with','pyqt6>=6.7,<7','--with','pyyaml>=6')
    New-Item -ItemType Directory -Force -Path build,dist | Out-Null
    & uv @deps python -c "from yasbrutalist.gui import QApplication,logo; app=QApplication([]); assert logo().save('build/manager.ico','ICO')"
    if ($LASTEXITCODE) { throw 'Icon generation failed.' }
    & uv @deps python -m PyInstaller --noconfirm --log-level WARN --distpath build/windows --workpath build/freeze installer/manager.spec
    if ($LASTEXITCODE) { throw 'Manager build failed.' }
    $bundle = 'build\windows\Yasbrutalist'
    $portable = "dist\yasbrutalist-v$version-portable"
    & uv @deps python -c "import shutil;shutil.make_archive(r'$portable','zip',r'$bundle')"
    if ($LASTEXITCODE) { throw 'Portable ZIP failed.' }
    & $Compiler /Qp "/DShellVersion=$version" installer\manager.iss
    if ($LASTEXITCODE) { throw 'Inno Setup compiler failed.' }
    & "$bundle\yasbrutalist.exe" --version
    if ($LASTEXITCODE) { throw 'Frozen CLI did not start.' }
    Get-Item -LiteralPath "$portable.zip","dist\yasbrutalist-v$version-setup.exe" | Select-Object Name,Length
} finally {
    Pop-Location
}
