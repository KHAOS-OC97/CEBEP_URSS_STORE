# CEBEP URSS ALT+TAB x64 integration. Whisk is third-party MIT software.
$global:WhiskInstallDir = Join-Path $env:LOCALAPPDATA 'CEBEP\URSS-ALT-TAB'
$global:WhiskExe = Join-Path $global:WhiskInstallDir 'CEBEP_URSS_ALT+TAB.exe'
$global:WhiskReleaseApi = 'https://api.github.com/repos/KHAOS-OC97/CEBEP_URSS_STORE/releases/tags/alttab-x64-latest'

function global:Get-CEBEPWhiskPath {
    if (Test-Path -LiteralPath $global:WhiskExe -PathType Leaf) { return $global:WhiskExe }
    return $null
}

function global:Test-CEBEPWhiskPE([string]$Path) {
    $stream = [IO.File]::OpenRead($Path)
    $reader = $null
    try {
        $reader = New-Object IO.BinaryReader($stream)
        if ($reader.ReadUInt16() -ne 0x5A4D) { throw 'Assinatura MZ inválida.' }
        $stream.Position = 0x3C
        $offset = $reader.ReadInt32()
        if ($offset -lt 64 -or $offset -gt ($stream.Length - 26)) { throw 'Cabeçalho PE inválido.' }
        $stream.Position = $offset
        if ($reader.ReadUInt32() -ne 0x00004550) { throw 'Assinatura PE inválida.' }
        $machine = $reader.ReadUInt16()
        $reader.BaseStream.Position = $offset + 24
        $magic = $reader.ReadUInt16()
        if ($machine -ne 0x8664 -or $magic -ne 0x20B) { throw ('Não é PE32+ x64 (machine=0x{0:X4}, magic=0x{1:X4}).' -f $machine, $magic) }
    } finally {
        if ($reader) { $reader.Dispose() } else { $stream.Dispose() }
    }
    return $true
}

function global:Start-CEBEPWhisk {
    $exe = Get-CEBEPWhiskPath
    if (-not $exe) { throw 'O Alt+Tab ainda não está instalado.' }
    Test-CEBEPWhiskPE $exe | Out-Null
    $proc = @(Get-CimInstance Win32_Process -Filter "Name='CEBEP_URSS_ALT+TAB.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.ExecutablePath -and $_.ExecutablePath -ieq $exe })
    if (-not $proc) { Start-Process -FilePath $exe | Out-Null }
    Set-UiStatus 'CEBEP URSS ALT+TAB iniciado. Use Alt+Tab.'
}

function global:Install-CEBEPWhisk {
    if ($global:IsBusy) { return }
    if (-not [Environment]::Is64BitOperatingSystem -or $env:PROCESSOR_ARCHITECTURE -eq 'ARM64') {
        [void][Windows.MessageBox]::Show('Esta versão requer Windows x64 em processador Intel ou AMD. ARM64 não é suportado.', 'CEBEP URSS ALT+TAB', 'OK', 'Warning')
        return
    }
    if ([Windows.MessageBox]::Show('Instalar o CEBEP URSS ALT+TAB x64? O aplicativo usa um hook de teclado para substituir Alt+Tab.', 'Confirmar instalação', 'YesNo', 'Warning') -ne 'Yes') { return }
    $global:IsBusy = $true
    $work = Join-Path $global:TempRoot ([guid]::NewGuid().ToString('N'))
    try {
        New-Item -ItemType Directory -Path $work -Force | Out-Null
        $headers = @{ 'User-Agent' = "CEBEP-URSS-Store/$global:AppVersion"; 'Accept' = 'application/vnd.github+json' }
        Set-UiStatus 'Consultando Release x64...'
        $release = Invoke-RestMethod -Uri $global:WhiskReleaseApi -Headers $headers -TimeoutSec 30 -ErrorAction Stop
        $zipAsset = $release.assets | Where-Object name -eq 'CEBEP_URSS_ALT+TAB-x64.zip' | Select-Object -First 1
        $shaAsset = $release.assets | Where-Object name -eq 'CEBEP_URSS_ALT+TAB-x64.zip.sha256' | Select-Object -First 1
        if (-not $zipAsset -or -not $shaAsset) { throw 'A Release x64 ainda não foi publicada. Nenhum arquivo foi instalado.' }
        $zip = Join-Path $work 'package.zip'
        $sha = Join-Path $work 'package.sha256'
        Receive-File -Url $zipAsset.browser_download_url -Destination $zip -DisplayName 'Alt+Tab x64'
        Receive-File -Url $shaAsset.browser_download_url -Destination $sha -DisplayName 'Checksum SHA-256'
        $line = (Get-Content -LiteralPath $sha -Raw).Trim()
        if ($line -notmatch '^([0-9a-fA-F]{64})\s+\*?CEBEP_URSS_ALT\+TAB-x64\.zip$') { throw 'Checksum da Release em formato inválido.' }
        if (-not (Test-Sha256 -Path $zip -Expected $Matches[1])) { throw 'SHA-256 incorreto. A instalação foi bloqueada.' }
        $extract = Join-Path $work 'extract'
        [IO.Compression.ZipFile]::ExtractToDirectory($zip, $extract)
        $candidate = Join-Path $extract 'CEBEP_URSS_ALT+TAB.exe'
        Test-CEBEPWhiskPE $candidate | Out-Null
        New-Item -ItemType Directory -Path $global:WhiskInstallDir -Force | Out-Null
        $staged = "$global:WhiskExe.new"
        Copy-Item -LiteralPath $candidate -Destination $staged -Force
        Test-CEBEPWhiskPE $staged | Out-Null
        Move-Item -LiteralPath $staged -Destination $global:WhiskExe -Force
        foreach ($file in @('LICENSE','THIRD-PARTY-NOTICE.txt','LEIA-ME-PT.txt')) {
            $source = Join-Path $extract $file
            if (Test-Path -LiteralPath $source) { Copy-Item -LiteralPath $source -Destination (Join-Path $global:WhiskInstallDir $file) -Force }
        }
        $programs = [Environment]::GetFolderPath('Programs')
        $shell = New-Object -ComObject WScript.Shell
        $shortcut = $shell.CreateShortcut((Join-Path $programs 'CEBEP URSS ALT+TAB.lnk'))
        $shortcut.TargetPath = $global:WhiskExe
        $shortcut.WorkingDirectory = $global:WhiskInstallDir
        $shortcut.Description = 'CEBEP URSS ALT+TAB — Windows x64'
        $shortcut.Save()
        Start-CEBEPWhisk
        [void][Windows.MessageBox]::Show('Instalado e validado como PE32+ x64. Use Alt+Tab para testar.', 'CEBEP', 'OK', 'Information')
    } catch {
        Remove-Item -LiteralPath "$global:WhiskExe.new" -Force -ErrorAction SilentlyContinue
        [void][Windows.MessageBox]::Show($_.Exception.Message, 'Falha na instalação', 'OK', 'Error')
    } finally {
        Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
        $global:IsBusy = $false
        Set-UiStatus 'Pronto.' 0
        if ($global:Page -eq 'windows') { Show-Page 'windows' }
    }
}

function global:Uninstall-CEBEPWhisk {
    $exe = Get-CEBEPWhiskPath
    if (-not $exe) { return }
    if ([Windows.MessageBox]::Show('Desinstalar CEBEP URSS ALT+TAB? O processo será encerrado e o executável removido.', 'Confirmar desinstalação', 'YesNo', 'Warning') -ne 'Yes') { return }
    try {
        $processes = @(Get-CimInstance Win32_Process -Filter "Name='CEBEP_URSS_ALT+TAB.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.ExecutablePath -and $_.ExecutablePath -ieq $exe })
        foreach ($p in $processes) {
            try { & $exe ctl quit 2>$null | Out-Null } catch {}
            $deadline = (Get-Date).AddSeconds(3)
            while ((Get-Process -Id $p.ProcessId -ErrorAction SilentlyContinue) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 100 }
            if (Get-Process -Id $p.ProcessId -ErrorAction SilentlyContinue) { Stop-Process -Id $p.ProcessId -Force -ErrorAction Stop }
        }
        Remove-Item -LiteralPath (Join-Path ([Environment]::GetFolderPath('Programs')) 'CEBEP URSS ALT+TAB.lnk') -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $global:WhiskInstallDir -Recurse -Force
        [void][Windows.MessageBox]::Show('CEBEP URSS ALT+TAB foi desinstalado.', 'CEBEP', 'OK', 'Information')
    } catch {
        [void][Windows.MessageBox]::Show($_.Exception.Message, 'Falha na desinstalação', 'OK', 'Error')
    }
    if ($global:Page -eq 'windows') { Show-Page 'windows' }
}
