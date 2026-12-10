# Gera um APK de release que atualiza o app já instalado sem perder os dados.
#
#   .\build_release.ps1               aumenta só o número de build (1.0.0+1 -> 1.0.0+2)
#   .\build_release.ps1 -Version 1.1.0  também troca o nome da versão
#
# O que garante a atualização sem perda de dados:
#   1. Mesmo applicationId (com.arvore.arvore_genealogica).
#   2. Mesma chave de assinatura (android/keystore/arvore-release.keystore).
#      O script confere a impressão digital no APK gerado.
#   3. versionCode sempre maior que o anterior (o número depois do + no pubspec.yaml).
param([string]$Version)

$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

# Impressão digital SHA-256 da chave do primeiro APK instalado.
$expectedCert = 'c6a8d75f6dc82553fbf134efc7c7568811463321e90192d92c167fdfb303d93f'

if (-not (Test-Path 'android\key.properties') -or -not (Test-Path 'android\keystore\arvore-release.keystore')) {
    throw 'Faltam android\key.properties ou android\keystore\arvore-release.keystore. Restaure-os do backup antes de gerar a release.'
}

# --- 1. Aumenta a versão no pubspec.yaml ---
$pubspecPath = Join-Path $PSScriptRoot 'pubspec.yaml'
$pubspec = [IO.File]::ReadAllText($pubspecPath)
$match = [regex]::Match($pubspec, '(?m)^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$')
if (-not $match.Success) { throw 'Linha "version: X.Y.Z+N" não encontrada no pubspec.yaml.' }

$name = if ($Version) { $Version } else { $match.Groups[1].Value }
$build = [int]$match.Groups[2].Value + 1
$newLine = "version: $name+$build"
$pubspec = $pubspec.Remove($match.Index, $match.Length).Insert($match.Index, $newLine)
[IO.File]::WriteAllText($pubspecPath, $pubspec, (New-Object Text.UTF8Encoding($false)))
Write-Host "Versão: $name (versionCode $build)"

# --- 2. Gera o APK ---
flutter build apk --release
if ($LASTEXITCODE -ne 0) { throw 'O build falhou.' }

# --- 3. Confere a chave de assinatura ---
if (-not $env:JAVA_HOME) { $env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr' }
$buildTools = Get-ChildItem "$env:LOCALAPPDATA\Android\sdk\build-tools" | Sort-Object Name | Select-Object -Last 1
$apk = 'build\app\outputs\flutter-apk\app-release.apk'
# O apksigner escreve avisos do Java no stderr; não são erros.
$ErrorActionPreference = 'Continue'
$certs = & "$($buildTools.FullName)\apksigner.bat" verify --print-certs $apk 2>$null
$ErrorActionPreference = 'Stop'
$digest = ($certs | Select-String 'certificate SHA-256 digest: (\w+)').Matches[0].Groups[1].Value
if ($digest -ne $expectedCert) {
    throw "O APK foi assinado com outra chave ($digest). NÃO instale: o Android recusaria a atualização."
}

Write-Host ''
Write-Host "Pronto: $apk"
Write-Host "Versão $name (versionCode $build), assinado com a chave original. Pode instalar por cima do app."
