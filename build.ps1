# Compila um downgrade do TFS 1.5 (nekiro) para Windows x64, sem tocar no código-fonte.
# Usado pelo workflow do GitHub e também para conferir a receita num PC com o Visual Studio 2022.
#
#   .\build.ps1 -Source <pasta com o código do commit> -Out <pasta de saída> -VcpkgRoot <pasta do vcpkg>
#
# Saída: <Out>\pacote\tfs.exe (estático: não precisa do Visual C++ instalado) + LICENSE.
param(
    [Parameter(Mandatory)] [string] $Source,
    [Parameter(Mandatory)] [string] $Out,
    [Parameter(Mandatory)] [string] $VcpkgRoot
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Invoke-Checked([string] $exe, [string[]] $arguments) {
    # Avisos no stderr não são erro (no Windows PowerShell 5.1 viram exceção com 'Stop'): vale o código de saída.
    $ErrorActionPreference = 'Continue'
    & $exe @arguments 2>&1 | ForEach-Object { "$_" }
    if ($LASTEXITCODE -ne 0) { throw "$exe terminou com o código $LASTEXITCODE" }
}

if (-not (Test-Path (Join-Path $Source 'CMakeLists.txt'))) { throw "Não achei CMakeLists.txt em $Source" }
if (-not (Test-Path (Join-Path $VcpkgRoot 'scripts\buildsystems\vcpkg.cmake'))) { throw "vcpkg não encontrado em $VcpkgRoot" }
New-Item -ItemType Directory -Force $Out | Out-Null

# Dependências com versões fixas (vcpkg.json deste repositório). O vcpkg lê o manifesto da pasta do código.
Copy-Item (Join-Path $PSScriptRoot 'vcpkg.json') (Join-Path $Source 'vcpkg.json') -Force

$build = Join-Path $Out 'build'
# Ambiente do compilador (vcvars64). Com MSVCs diferentes no projeto e nas dependências faltam símbolos na ligação.
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $vs) { throw 'Visual Studio 2022 com C++ não encontrado' }
$vcvars = Join-Path $vs 'VC\Auxiliary\Build\vcvars64.bat'
$env:PATH = (Split-Path $vswhere) + ';' + $env:PATH      # o vcvars64.bat também chama o vswhere
$ErrorActionPreference = 'Continue'
# O vcpkg usa o MSVC mais novo instalado; o projeto tem que usar o mesmo (o padrão do vcvars pode ser mais antigo).
$msvc = (Get-ChildItem (Join-Path $vs 'VC\Tools\MSVC') -Directory | Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1).Name
$vars = cmd /c "`"$vcvars`" -vcvars_ver=$msvc >nul 2>&1 && set"
$ErrorActionPreference = 'Stop'
foreach ($line in $vars) {
    if ($line -match '^([^=]+)=(.*)$') { [Environment]::SetEnvironmentVariable($Matches[1], $Matches[2], 'Process') }
}
if ($env:VCToolsVersion -notlike "$msvc*") { throw "vcvars64.bat não preparou o MSVC $msvc (veio: $env:VCToolsVersion)" }
Write-Host "MSVC $env:VCToolsVersion em $vs"
# x64-windows-static + runtime estático (/MT): um único .exe, sem DLLs e sem o Visual C++ Redistributable.
# A libmariadb estática precisa das bibliotecas do Windows abaixo, que o FindMySQL.cmake do projeto não acrescenta.
$winLibs = 'kernel32.lib user32.lib gdi32.lib winspool.lib shell32.lib ole32.lib oleaut32.lib uuid.lib comdlg32.lib advapi32.lib ' +
           'ws2_32.lib secur32.lib crypt32.lib shlwapi.lib bcrypt.lib'
Invoke-Checked cmake @(
    '-S', $Source, '-B', $build, '-G', 'Ninja',
    # Release também na configuração: sem isso o vcpkg deixa o CMake achar as bibliotecas de depuração.
    '-DCMAKE_BUILD_TYPE=Release',
    "-DCMAKE_TOOLCHAIN_FILE=$VcpkgRoot\scripts\buildsystems\vcpkg.cmake",
    '-DVCPKG_TARGET_TRIPLET=x64-windows-static',
    '-DCMAKE_POLICY_DEFAULT_CMP0091=NEW', '-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded',
    "-DCMAKE_CXX_STANDARD_LIBRARIES=$winLibs",
    '-DUSE_LUAJIT=ON',
    # Se achar o pacote CryptoPP, o CMakeLists.txt usa o nome fixo cryptopp-static.lib, que o vcpkg não gera; sem ele,
    # o FindCrypto++.cmake do projeto acha cryptopp.lib.
    '-DCMAKE_DISABLE_FIND_PACKAGE_CryptoPP=TRUE',
    # Alguns downgrades (7.72, 8.0) procuram antes o pacote unofficial-libmariadb e usam um nome de alvo que o vcpkg
    # atual não tem; sem ele, todos usam o FindMySQL.cmake do projeto, com a biblioteca indicada abaixo.
    '-DCMAKE_DISABLE_FIND_PACKAGE_unofficial-libmariadb=TRUE',
    # O FindMySQL.cmake do projeto só procura 'libmariadb' no Windows; a versão estática do vcpkg se chama mariadbclient.lib.
    "-DMYSQL_LIB=$build\vcpkg_installed\x64-windows-static\lib\mariadbclient.lib"
)
Invoke-Checked cmake @('--build', $build, '--parallel')

$exe = Join-Path $build 'tfs.exe'
if (-not (Test-Path $exe)) { throw "A compilação terminou, mas $exe não existe" }

$pkg = Join-Path $Out 'pacote'
New-Item -ItemType Directory -Force $pkg | Out-Null
Copy-Item $exe $pkg
Copy-Item (Join-Path $Source 'LICENSE') $pkg
$dlls = @(Get-ChildItem $build -Filter *.dll -ErrorAction SilentlyContinue)
if ($dlls.Count -gt 0) { throw "Esperava um executável estático, mas a compilação gerou DLLs: $($dlls.Name -join ', ')" }
Write-Host "Pronto: $pkg\tfs.exe"
