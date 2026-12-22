# Uso: .\assinar.ps1 -Setup usuario/repositorio   (uma vez; depois recompile o EXE)
#      .\assinar.ps1                              (a cada versão; aumente $global:AppBuild antes)
param([string]$Setup, [switch]$CopiarChave)
$ErrorActionPreference = 'Stop'
$keyFile = Join-Path $HOME 'cebep-chave-privada.dat'   # nunca envie para o GitHub
$app = Join-Path $PSScriptRoot 'CEBEP-URSS-Store.ps1'
$rsa = New-Object Security.Cryptography.RSACryptoServiceProvider 3072
$rsa.PersistKeyInCsp = $false
if ($env:SIGNING_KEY) {
    $rsa.FromXmlString($env:SIGNING_KEY)
} elseif (Test-Path $keyFile) {
    $secure = Get-Content $keyFile | ConvertTo-SecureString
    $rsa.FromXmlString([Net.NetworkCredential]::new('', $secure).Password)
} else {
    ConvertTo-SecureString $rsa.ToXmlString($true) -AsPlainText -Force | ConvertFrom-SecureString | Set-Content $keyFile
}
if ($CopiarChave) { Set-Clipboard $rsa.ToXmlString($true); Write-Host 'Chave copiada. Cole no secret SIGNING_KEY e depois copie outra coisa.' }
$utf8 = New-Object Text.UTF8Encoding $true
if ($Setup) {
    if ($Setup -notmatch '^[\w.-]+/[\w.-]+$') { throw 'Use usuario/repositorio.' }
    $text = [IO.File]::ReadAllText($app)
    $text = [regex]::Replace($text, "(?m)^\`$global:UpdateRepo = '[^'\r\n]*'", "`$`$global:UpdateRepo = '$Setup'")
    $text = [regex]::Replace($text, "(?m)^\`$global:UpdateKey = '[^'\r\n]*'", "`$`$global:UpdateKey = '$($rsa.ToXmlString($false))'")
    [IO.File]::WriteAllText($app, $text, $utf8)
}
$out = Join-Path $PSScriptRoot 'release'
New-Item -ItemType Directory $out -Force | Out-Null
$code = [IO.File]::ReadAllBytes($app)
$build = [int][regex]::Match([Text.Encoding]::UTF8.GetString($code), '(?m)^\$global:AppBuild = (\d+)').Groups[1].Value
$hash = [BitConverter]::ToString([Security.Cryptography.SHA512]::Create().ComputeHash($code)).Replace('-', '')
$manifest = [Text.Encoding]::UTF8.GetBytes((@{ build = $build; sha512 = $hash; version = [regex]::Match([Text.Encoding]::UTF8.GetString($code), "AppVersion\s*=\s*'([^']+)'").Groups[1].Value } | ConvertTo-Json -Compress))
[IO.File]::WriteAllBytes((Join-Path $out 'app.ps1'), $code)
[IO.File]::WriteAllBytes((Join-Path $out 'manifest.json'), $manifest)
[IO.File]::WriteAllBytes((Join-Path $out 'manifest.sig'), $rsa.SignData($manifest, [Security.Cryptography.HashAlgorithmName]::SHA512, [Security.Cryptography.RSASignaturePadding]::Pkcs1))
Write-Host "Versão $build pronta em $out. Envie os 3 arquivos na Release."
