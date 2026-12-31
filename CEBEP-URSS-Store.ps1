#requires -Version 5.1
# CEBEP | URSS Store - Windows launcher, runtime manager and maintenance tools.
# Runtime metadata is based on the publicly published VODKA runtime catalog.
# Binaries are downloaded on demand, SHA-256 checked, and installed only to a user-selected folder.

$ErrorActionPreference = 'Stop'
# identidade própria na barra de tarefas (antes de abrir qualquer janela)
try {
    Add-Type -Namespace Cebep -Name Shell -MemberDefinition '[DllImport("shell32.dll", CharSet=CharSet.Unicode)] public static extern int SetCurrentProcessExplicitAppUserModelID(string id);'
    [void][Cebep.Shell]::SetCurrentProcessExplicitAppUserModelID('CEBEP.URSSStore')
} catch {}
# ---- Atualização assinada (preenchida por assinar.ps1) ----
$global:AppBuild = 136
# Login: cole a Chave de API da Web do Firebase (vazio = login desligado)
$global:FirebaseKey = 'AIzaSyC3FBvHX2XNk8pYk71qEqiuNe55kUjIviE'
$global:FirebaseDb = 'https://cebep-urss-store-default-rtdb.firebaseio.com'
$global:UpdateRepo = 'KHAOS-OC97/CEBEP_URSS_STORE'
$global:UpdateKey = '<RSAKeyValue><Modulus>oSSaLlKO1wew4ttR3hEicqGneuFgaUJPHAB0DbzOgrndCZx9i98fDR/oKItwWTr3huvGOeY/H8qe9adk2m/EmK38JXr4JPShyXRtsjH4DgF7M4r/f+G5UBVCpIi1ho2my6G3adk3CPHWSmQdRzxENqGd+2xcZ3ImMDlXaJktNiEB4TpSRg9Okry7RtLQmwazjQDi5T35+wO+sq0DpkLv8lJei0Og/zWLHnq69IyjLj/XJCLTFQI3mJWJ1pGWV187JBbV251ovcsm6NhFrShN+QsRWK/++Hz14VLDRJZd7dviJtpc4RhRUelI1W1OWNSYt44I08tfMwbMPzZ992eNOEAINwpO4aceNW8xTGbgSNF3/6fN0/dEX8RSAiWoLr2pb8PJRMkbg8GOpiZAzgOwoPgSqFnq/LRp3NxyfkBCda7+EcQjB0qfFp9XDhxFhqKYq27ZCteDFvlHTOZAgOFoI3NTAov3m4cj+0QZkbZ6pXnfCzN3ra/xnClRJUlT1a8h</Modulus><Exponent>AQAB</Exponent></RSAKeyValue>'
$global:UpdateDir = Join-Path "$env:LOCALAPPDATA" 'CEBEP-URSS-Store-update'
function global:Test-Update([byte[]]$Manifest, [byte[]]$Signature, [byte[]]$Code) {
    if (-not $global:UpdateKey) { throw 'Atualização não configurada.' }
    $rsa = New-Object Security.Cryptography.RSACryptoServiceProvider
    $rsa.PersistKeyInCsp = $false
    $rsa.FromXmlString($global:UpdateKey)
    if (-not $rsa.VerifyData($Manifest, $Signature, [Security.Cryptography.HashAlgorithmName]::SHA512, [Security.Cryptography.RSASignaturePadding]::Pkcs1)) { throw 'Assinatura inválida.' }
    $info = [Text.Encoding]::UTF8.GetString($Manifest) | ConvertFrom-Json
    $sha = [Security.Cryptography.SHA512]::Create()
    $hash = [BitConverter]::ToString($sha.ComputeHash($Code)).Replace('-', '')
    if ($hash -ne $info.sha512) { throw 'SHA-512 não confere.' }
    if ([int]$info.build -le $global:AppBuild) { throw 'Não há versão mais nova.' }
    return [int]$info.build
}
if (-not $env:CEBEP_UPDATED -and $global:UpdateKey -and (Test-Path -LiteralPath $global:UpdateDir)) {
    $run = $null
    $trying = Join-Path $global:UpdateDir 'testando.txt'
    if (Test-Path -LiteralPath $trying) {
        try { (Get-Content -Raw (Join-Path $global:UpdateDir 'manifest.json') | ConvertFrom-Json).build | Set-Content (Join-Path $global:UpdateDir 'ruim.txt'); Remove-Item (Join-Path $global:UpdateDir 'app.ps1'), $trying -Force } catch {}
    }
    try {
        $code = [IO.File]::ReadAllBytes((Join-Path $global:UpdateDir 'app.ps1'))
        [void](Test-Update ([IO.File]::ReadAllBytes((Join-Path $global:UpdateDir 'manifest.json'))) ([IO.File]::ReadAllBytes((Join-Path $global:UpdateDir 'manifest.sig'))) $code)
        $run = Join-Path $PSScriptRoot 'atualizado.ps1'
        [IO.File]::WriteAllBytes($run, $code)
    } catch { $run = $null }
    if ($run) { Set-Content -LiteralPath $trying 1; $env:CEBEP_UPDATED = '1'; & $run; return }
}


try {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
} catch {
    Write-Error "Não foi possível carregar os componentes gráficos do Windows: $($_.Exception.Message)"
    exit 1
}

[System.Windows.Forms.Application]::EnableVisualStyles()
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$global:AppVersion = '1.9.7'
$global:AppData = Join-Path $env:LOCALAPPDATA 'CEBEP\URSS Store'
$global:TempRoot = Join-Path $env:TEMP 'CEBEP-URSS-Store'
New-Item -ItemType Directory -Path $global:AppData -Force | Out-Null
New-Item -ItemType Directory -Path $global:TempRoot -Force | Out-Null
$global:IsElevated = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
function global:Start-AsAdmin {
    $start = Join-Path $PSScriptRoot 'CEBEP-URSS-Store.ps1'
    Remove-Item Env:CEBEP_UPDATED -ErrorAction SilentlyContinue
    Start-Process (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') -Verb RunAs -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -File `"$start`""
}
if (-not $global:IsElevated -and "$(Get-Content -LiteralPath (Join-Path $global:AppData 'admin_sempre.txt') -ErrorAction SilentlyContinue)" -eq '1') {
    try {
        Start-AsAdmin
        # sem isto, uma atualização recém-baixada seria marcada como defeituosa
        Remove-Item -LiteralPath (Join-Path $global:UpdateDir 'testando.txt') -ErrorAction SilentlyContinue
        return
    } catch {}   # permissão negada: abre normalmente
}
$global:IsBusy = $false
$global:CancelOperation = $false
$global:ProgressBar = $null
$global:StatusLabel = $null
$global:CurrentTargetBox = $null
$global:TargetPath = ''
$global:MainContent = $null
$global:PageTitle = $null
$global:PageSubtitle = $null
$global:NavButtons = @{}
$global:CurrentPage = 'home'

# Palette
$global:C = @{
    Background = [System.Drawing.Color]::FromArgb(9, 10, 14)
    Sidebar    = [System.Drawing.Color]::FromArgb(13, 15, 20)
    Panel      = [System.Drawing.Color]::FromArgb(20, 22, 28)
    Panel2     = [System.Drawing.Color]::FromArgb(29, 32, 40)
    Border     = [System.Drawing.Color]::FromArgb(57, 45, 47)
    Text       = [System.Drawing.Color]::FromArgb(246, 242, 235)
    Muted      = [System.Drawing.Color]::FromArgb(157, 161, 169)
    Accent     = [System.Drawing.Color]::FromArgb(157, 22, 42)
    Accent2    = [System.Drawing.Color]::FromArgb(224, 55, 69)
    Green      = [System.Drawing.Color]::FromArgb(105, 181, 132)
    Yellow     = [System.Drawing.Color]::FromArgb(218, 177, 100)
}

function global:New-Member {
    param([string]$Name, [string]$Entry, [string]$Sha256)
    return @{ Name = $Name; Entry = $Entry; Sha256 = $Sha256.ToLowerInvariant() }
}

# Catalog: 12 packages, including the two separate DLSS Neural Rendering variants.
$global:Packages = @(
    @{
        Id='agility'; Title='Direct3D 12 Agility SDK 1.620.2'; Vendor='Microsoft'; Tag='DIRECTX 12';
        Detail='Componente Direct3D 12 usado por aplicações e jogos que adotam o Agility SDK.';
        Folder='D3D12'; Kind='Archive'; Url='https://api.nuget.org/v3-flatcontainer/microsoft.direct3d.d3d12/1.620.2/microsoft.direct3d.d3d12.1.620.2.nupkg'; ArchiveSha='';
        Members=@(
            (New-Member 'D3D12Core.dll' 'build/native/bin/x64/D3D12Core.dll' '70a6d47d335b4a15180544c01a35b84474522a369dc582d85fe057313a3aeaa0'),
            (New-Member 'LICENSE.txt' 'LICENSE.txt' 'c30b054818f141f016901bbb6260069bed3bdb0ee30bbad52f389258ec1a50af')
        )
    },
    @{
        Id='sdl'; Title='SDL3 3.4.20'; Vendor='SDL'; Tag='CONTROLES';
        Detail='Biblioteca de janela, entrada e controle para jogos compatíveis.';
        Folder=''; Kind='Archive'; Url='https://github.com/libsdl-org/SDL/releases/download/release-3.4.20/SDL3-3.4.20-win32-x64.zip'; ArchiveSha='';
        Members=@(
            (New-Member 'SDL3.dll' 'SDL3.dll' '66844f10251cc1c10619ed5d8e4e3224f564900ee6d69ba87d63de782addae40'),
            (New-Member 'sdl3-license.txt' 'LICENSE.txt' '1c040b8271b37e5076359f8fd54240e371114112924d2df81ef87c7d6a1dfdfd')
        )
    },
    @{
        Id='dlss'; Title='NVIDIA DLSS 310.9.16'; Vendor='NVIDIA'; Tag='RTX';
        Detail='Upscaling DLSS para placas GeForce RTX compatíveis.';
        Folder='dlss'; Kind='Files'; Base='https://github.com/NVIDIA/DLSS/raw/9981c6350dc58c0ce21f024fd65e31e851c31689/lib/Windows_x86_64/rel';
        Members=@((New-Member 'nvngx_dlss.dll' '' 'd00b5b0ab29c3ca101b70c3a5ecb3a01b7ef33766a3383a28a18623083e6123e'))
    },
    @{
        Id='dlss-rr'; Title='NVIDIA DLSS Ray Reconstruction 310.9.16'; Vendor='NVIDIA'; Tag='RTX';
        Detail='Redução de ruído em reflexos e iluminação com Ray Reconstruction.';
        Folder='dlss'; Kind='Files'; Base='https://github.com/NVIDIA/DLSS/raw/9981c6350dc58c0ce21f024fd65e31e851c31689/lib/Windows_x86_64/rel';
        Members=@((New-Member 'nvngx_dlssd.dll' '' 'b49435ae346f227feafe7bbe937d88277ea0ee7323975ec06488f377fdb46cee'))
    },
    @{
        Id='dlss-latewarp'; Title='NVIDIA Reflex 2 Frame Warp 310.7'; Vendor='NVIDIA'; Tag='RTX / OPCIONAL';
        Detail='Recurso experimental opcional para reduzir latência de entrada em placas RTX compatíveis.';
        Folder='dlss'; Kind='Files'; Base='https://github.com/skuza-oss/vodka-runtimes/releases/download/latewarp-310.7';
        Members=@((New-Member 'nvngx_latewarp.dll' '' '4cd075c1602458f731480db39c8c84965fb15c36e77c5ecc3304a6c199a893d2'))
    },
    @{
        Id='dlss-nr'; Title='DLSS 5 Neural Rendering 310.9.16'; Vendor='NVIDIA'; Tag='RTX 50 / EXPERIMENTAL';
        Detail='Variante assinada pela NVIDIA para RTX 50. Experimental e específica para aplicações compatíveis.';
        Folder='dlss'; Kind='Archive'; Url='https://github.com/ShyVortex/dlss-unlocked/releases/download/NR-v0.10.11/dlss-unlocked-standalone-NR-v0.10.11.zip'; ArchiveSha='ccdaeed76f8a1cf4247909b11635b79aa23a727012a7baf867c8b4796f7488e4';
        Members=@((New-Member 'nvngx_dlssnr.dll' 'OptiScaler/streamline/nvngx_dlssnr.dll' '2bc19bc09a7b89dd44f73e2ac0108fcc586e2154bdd0830f242f4f040e28789f'))
    },
    @{
        Id='dlss-nr-compat'; Title='DLSS 5 Neural Rendering 310.9.16'; Vendor='NVIDIA / openNR'; Tag='RTX 20/30/40 / EXPERIMENTAL';
        Detail='Variante openNR não assinada para RTX 20, 30 e 40. Experimental; não instalar junto à variante RTX 50.';
        Folder='dlss-nr-compat'; Kind='Archive'; Url='https://github.com/ShyVortex/dlss-unlocked/releases/download/NR-v0.10.11/dlss-unlocked-standalone-NR-v0.10.11.zip'; ArchiveSha='ccdaeed76f8a1cf4247909b11635b79aa23a727012a7baf867c8b4796f7488e4';
        Members=@((New-Member 'nvngx_dlssnr.dll' 'nvngx_dlssnr.dll' 'cdfa6c1ec784867182164c7836f324f087b5c9f374d0c9fe46f54999feabf3ed'))
    },
    @{
        Id='dlss-int8'; Title='DLSS INT8 Accelerator 0.4.3-bugfix2'; Vendor='Comunidade'; Tag='RTX 20/30 / AVANÇADO';
        Detail='Acelerador complementar de frame generation para RTX 20 e 30; componente avançado.';
        Folder='dlss-int8'; Kind='Archive'; Url='https://github.com/sdli1995/dlssg_for_sm86/releases/download/0.4.3-bugfix2/dlssg-release-0.4.3-bugfix2-x64.zip'; ArchiveSha='032735c063d372d52961ca4583d449fa2f800be74d5d6373da3ee9b574bc0860';
        Members=@(
            (New-Member 'dlssg_sm86.dll' 'version.dll' '898190fe1521027cd6b3a2a881a2558a993be7dbf9c94ec90c6128e36f634a56'),
            (New-Member 'dlssg_sm86/backend/sm86_backend.dll' 'dlssg_sm86/backend/sm86_backend.dll' '2e73ff16db16cf75bd9aecfdbe918520c112db4595572602bab0be311e472fdb'),
            (New-Member 'dlssg_sm86/kernels/fg_kernels.dll' 'dlssg_sm86/kernels/fg_kernels.dll' '1b98a185873edefbfac0fbc2874b1da85289b84c963d340f87c7cc5e7eaff7b3'),
            (New-Member 'dlssg_sm86/runtime/nvngx_dlssg.dll' 'dlssg_sm86/runtime/nvngx_dlssg.dll' 'cadee1aa6db3907babdc3285da2aebc4553d92b89c38ba3eae8abd8bba1bea72'),
            (New-Member 'dlssg_sm86/sr/nvngx_dlss.dll' 'dlssg_sm86/sr/nvngx_dlss.dll' '858ccff96360c3098db9264cd6f13d04a027e09b6ce7ad5bbc297570e824b4f2'),
            (New-Member 'dlssg_sm86/sr/sr_kernels.dll' 'dlssg_sm86/sr/sr_kernels.dll' 'da77fb2ee39137145545511b68a179c85942b32615ddc615dcc4807a9c48801c'),
            (New-Member 'dlssg_sm86/rr/nvngx_dlssd.dll' 'dlssg_sm86/rr/nvngx_dlssd.dll' '8be37e0da7a04852a84e45315f7d231ca59a3c3c71f6b4ea9680e883966b3cbf'),
            (New-Member 'dlssg_sm86/rr/rr_kernels.dll' 'dlssg_sm86/rr/rr_kernels.dll' '66450c1e516c8341323adb95eb4b872b8165ee6bec0edc0c7919368c94d4cc7a'),
            (New-Member 'THIRD_PARTY_NOTICES.txt' 'THIRD_PARTY_NOTICES.txt' '4963071aad4988b4b2323a35eb36ae0fbb23faba3d50be03cf0d85313f5206b9')
        )
    },
    @{
        Id='fsr'; Title='AMD FidelityFX 2.4.0'; Vendor='AMD'; Tag='AMD / DIRECTX 12';
        Detail='Upscaling FSR e frame generation em jogos que oferecem suporte.';
        Folder='fsr'; Kind='Files'; Base='https://github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/raw/7539ae8b6568ad29ed78a753404351daf3b5cca7/Kits/FidelityFX/signedbin';
        Members=@(
            (New-Member 'amd_fidelityfx_loader_dx12.dll' '' 'e2191d3c0828be45eb8affd4e3ec0378f2293adc345b772a7170edcf3b021ecb'),
            (New-Member 'amd_fidelityfx_upscaler_dx12.dll' '' 'aad4fccccb29084a655f9a4f9f613bd22c8c03fb4a0f8840148cc6543b4ccace'),
            (New-Member 'amd_fidelityfx_framegeneration_dx12.dll' '' 'e6843252f58b0341a0d80f6a20bc0d840643ee95bc48c22cac08745344577bb6')
        )
    },
    @{
        Id='xess'; Title='Intel XeSS 3.0.2'; Vendor='Intel'; Tag='UPSCALE / FRAME GEN';
        Detail='Upscaling XeSS e frame generation para hardware e jogos compatíveis.';
        Folder='xess'; Kind='Archive'; Url='https://github.com/intel/xess/releases/download/v3.0.2/XeSS_SDK_3.0.2.zip'; ArchiveSha='88b8a373f30e33f3558a77a93e634f11b8132fc3047ea1a8edeead32b8471990';
        Members=@(
            (New-Member 'libxess.dll' 'bin/libxess.dll' '251659dd84a3e84de67c886a4186e01f3eca49b00641906fe38bb6b807e5d5b7'),
            (New-Member 'libxess_fg.dll' 'bin/libxess_fg.dll' 'ec5e0c65e075570c6ede72618bb666d0be0c2e10b2ea9762c0fe8cb8e375ab27'),
            (New-Member 'libxell.dll' 'bin/libxell.dll' 'd2030dcd694fda8f2ec7e044b13e6db8f0b56d4ba9113a5efad334e3f3ded8c7'),
            (New-Member 'LICENSE.txt' 'LICENSE.txt' '784be42c39a4a4d03cf85d88e15e59d75828fca773ce45b8dbfffbd7eaf208df')
        )
    },
    @{
        Id='streamline'; Title='NVIDIA Streamline 2.14.16'; Vendor='NVIDIA'; Tag='DLSS / REFLEX';
        Detail='Camada de integração para DLSS Frame Generation e NVIDIA Reflex.';
        Folder='streamline'; Kind='Archive'; Url='https://github.com/NVIDIA-RTX/Streamline/releases/download/v2.14.16/streamline-sdk-v2.14.16.zip'; ArchiveSha='32041e51db0cab709a271b72a352281b690c2abbd669a827809401a5dd23956b';
        Members=@(
            (New-Member 'sl.interposer.dll' 'bin/x64/sl.interposer.dll' 'b1d7395aebd7b9722841d64dcf7433680020b6a8e421f851c16d5ba0c2182edf'),
            (New-Member 'sl.common.dll' 'bin/x64/sl.common.dll' '38eea3b4209afc455636ea372b5933d65fcc13becec6c84d101dcfc4d8648f75'),
            (New-Member 'sl.dlss_g.dll' 'bin/x64/sl.dlss_g.dll' '3ed9538df724993bea8a050195a6a78b9c8c8a566d5b05ade477aab3c390e90f'),
            (New-Member 'sl.reflex.dll' 'bin/x64/sl.reflex.dll' '443577e869352436ff7ec8f4d9c90418d3e95368436ce219261e0f4f07a38122'),
            (New-Member 'sl.pcl.dll' 'bin/x64/sl.pcl.dll' '5698c38e722318681f215c9fe68e45b9bedd51378acc699d8eee26e961e57770'),
            (New-Member 'nvngx_dlssg.dll' 'bin/x64/nvngx_dlssg.dll' '8d59d49b36410dd6b62fef2503a5871d347415bd85d943fa0848563a95dd50c7')
        )
    },
    @{
        Id='mfg'; Title='Universal MFG-Unlocker 1.7.3'; Vendor='Comunidade'; Tag='RTX 20/30/40 / AVANÇADO';
        Detail='Desbloqueio de frame generation em certas configurações RTX. Alteração avançada e não oficial.';
        Folder='mfg'; Kind='Archive'; Url='https://github.com/dashdogy/MFG-Unlocker/releases/download/v1.7.3/MFGUnlocker-v1.7.3.zip'; ArchiveSha='004a22747fd00aa0ea906b5d9a6f2f7ef35578631b7f3849da73cba811cd1222';
        Members=@((New-Member 'MFGUnlocker.dll' 'MFGUnlocker.dll' 'ae31d1d40ad47c017e7a61c94b40ee828475ebc544bf4a84711c70b7fa46db7c'))
    }
)

function global:Set-UiStatus {
    param([string]$Text, [int]$Percent = -1)
    if ($global:StatusLabel -and -not $global:StatusLabel.IsDisposed) { $global:StatusLabel.Text = $Text }
    if ($global:ProgressBar -and -not $global:ProgressBar.IsDisposed -and $Percent -ge 0) {
        $global:ProgressBar.Value = [Math]::Max(0, [Math]::Min(100, $Percent))
    }
    [System.Windows.Forms.Application]::DoEvents()
}

function global:Test-Sha256 {
    param([string]$Path, [string]$Expected)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $false }
    $actual = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
    return $actual -eq $Expected.ToLowerInvariant()
}

function global:Get-PackageFilePath {
    param([hashtable]$Package, [hashtable]$Member, [string]$Target)
    $relative = if ([string]::IsNullOrWhiteSpace($Package.Folder)) { $Member.Name } else { Join-Path $Package.Folder $Member.Name }
    return Join-Path $Target $relative
}

function global:Get-PackageState {
    param([hashtable]$Package, [string]$Target)
    if ([string]::IsNullOrWhiteSpace($Target) -or -not (Test-Path -LiteralPath $Target -PathType Container)) { return 'AUSENTE' }
    $all = $true
    foreach ($member in $Package.Members) {
        $path = Get-PackageFilePath -Package $Package -Member $member -Target $Target
        if (-not (Test-Sha256 -Path $path -Expected $member.Sha256)) { $all = $false; break }
    }
    if ($all) { return 'VERIFICADO' }
    return 'INCOMPLETO'
}

function global:Test-SafeTarget {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { throw 'Escolha a pasta do jogo/aplicativo antes de instalar.' }
    $full = [System.IO.Path]::GetFullPath($Path).TrimEnd('\')
    $root = [System.IO.Path]::GetPathRoot($full).TrimEnd('\')
    if ($full -eq $root) { throw 'Não é permitido instalar runtimes na raiz de uma unidade.' }
    $windows = [System.IO.Path]::GetFullPath($env:WINDIR).TrimEnd('\')
    if ($full.Equals($windows, [StringComparison]::OrdinalIgnoreCase) -or $full.StartsWith($windows + '\', [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Por segurança, o CEBEP não instala arquivos dentro da pasta do Windows.'
    }
    return $full
}

function global:Assert-NoReparsePoint {
    param([string]$Path, [string]$Boundary)
    $boundaryFull = [System.IO.Path]::GetFullPath($Boundary).TrimEnd('\')
    $current = [System.IO.Path]::GetFullPath($Path)
    if (-not $current.StartsWith($boundaryFull + '\', [StringComparison]::OrdinalIgnoreCase)) {
        throw 'O caminho solicitado está fora da pasta-alvo selecionada.'
    }
    while ($current.StartsWith($boundaryFull + '\', [StringComparison]::OrdinalIgnoreCase)) {
        if (Test-Path -LiteralPath $current) {
            $item = Get-Item -LiteralPath $current -Force
            if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                throw "O CEBEP não grava através de links simbólicos/junctions: $current"
            }
        }
        $parent = Split-Path -Parent $current
        if ([string]::IsNullOrWhiteSpace($parent) -or $parent -eq $current) { break }
        $current = $parent
    }
    if (Test-Path -LiteralPath $boundaryFull) {
        $rootItem = Get-Item -LiteralPath $boundaryFull -Force
        if (($rootItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw 'A pasta-alvo é um link/junction. Selecione o caminho físico da pasta.'
        }
    }
}

function global:Receive-File {
    param([string]$Url, [string]$Destination, [string]$DisplayName)
    $request = [System.Net.HttpWebRequest]::Create($Url)
    $request.UserAgent = "CEBEP-URSS-Store/$global:AppVersion"
    $request.Timeout = 30000
    $request.ReadWriteTimeout = 30000
    $request.AllowAutoRedirect = $true
    $response = $null; $inputStream = $null; $outputStream = $null
    try {
        Set-UiStatus "Conectando: $DisplayName" 0
        $response = $request.GetResponse()
        $total = [int64]$response.ContentLength
        if ($total -gt 1100MB) { throw 'O arquivo excede o limite de segurança do CEBEP (1,1 GB).' }
        $inputStream = $response.GetResponseStream()
        $outputStream = [System.IO.File]::Open($Destination, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
        $buffer = New-Object byte[] (128KB)
        [int64]$received = 0
        while (($read = $inputStream.Read($buffer, 0, $buffer.Length)) -gt 0) {
            if ($global:CancelOperation) { throw 'Operação cancelada pelo usuário.' }
            $outputStream.Write($buffer, 0, $read)
            $received += $read
            if ($received -gt 1100MB) { throw 'O download excedeu o limite de segurança do CEBEP (1,1 GB).' }
            if ($total -gt 0) {
                $pct = [int](($received * 100) / $total)
                Set-UiStatus ("Baixando {0}: {1:N1} / {2:N1} MB" -f $DisplayName, ($received / 1MB), ($total / 1MB)) $pct
            } else {
                Set-UiStatus ("Baixando {0}: {1:N1} MB" -f $DisplayName, ($received / 1MB)) 0
            }
        }
        $outputStream.Flush()
        if ($total -gt 0 -and $received -ne $total) { throw 'Download incompleto: o tamanho recebido não corresponde ao informado pelo servidor.' }
    } finally {
        if ($outputStream) { $outputStream.Dispose() }
        if ($inputStream) { $inputStream.Dispose() }
        if ($response) { $response.Dispose() }
    }
}

function global:Copy-VerifiedFile {
    param([string]$SourceFile, [string]$DestinationFile, [string]$ExpectedSha, [string]$RelativePath, [string]$TargetRoot)
    if (-not (Test-Sha256 -Path $SourceFile -Expected $ExpectedSha)) {
        throw "Falha de integridade SHA-256: $RelativePath. O arquivo não será instalado."
    }
    Assert-NoReparsePoint -Path $DestinationFile -Boundary $TargetRoot
    $parent = Split-Path -Parent $DestinationFile
    New-Item -ItemType Directory -Path $parent -Force | Out-Null
    if (Test-Path -LiteralPath $DestinationFile) {
        if (-not (Test-Path -LiteralPath $DestinationFile -PathType Leaf)) {
            throw "O destino existe e não é um arquivo: $DestinationFile"
        }
        if (Test-Sha256 -Path $DestinationFile -Expected $ExpectedSha) { return 'Já estava verificado' }
        $backupRoot = Join-Path $TargetRoot ('.cebep-backups\' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
        $targetFull = [System.IO.Path]::GetFullPath($TargetRoot).TrimEnd('\')
        $destFull = [System.IO.Path]::GetFullPath($DestinationFile)
        if (-not $destFull.StartsWith($targetFull + '\', [StringComparison]::OrdinalIgnoreCase)) {
            throw 'O caminho de backup está fora da pasta de destino selecionada.'
        }
        $relative = $destFull.Substring($targetFull.Length).TrimStart('\')
        $backupPath = Join-Path $backupRoot $relative
        Assert-NoReparsePoint -Path $backupPath -Boundary $TargetRoot
        New-Item -ItemType Directory -Path (Split-Path -Parent $backupPath) -Force | Out-Null
        Copy-Item -LiteralPath $DestinationFile -Destination $backupPath -Force
    }
    Copy-Item -LiteralPath $SourceFile -Destination $DestinationFile -Force
    if (-not (Test-Sha256 -Path $DestinationFile -Expected $ExpectedSha)) { throw "A verificação após a cópia falhou: $RelativePath" }
    return 'Instalado e verificado'
}

function global:Install-Package {
    param([hashtable]$Package)
    if ($global:IsBusy) { return }
    $global:IsBusy = $true
    $global:CancelOperation = $false
    $workDir = Join-Path $global:TempRoot ([guid]::NewGuid().ToString('N'))
    try {
        New-Item -ItemType Directory -Path $workDir -Force | Out-Null
        $target = Test-SafeTarget -Path $global:CurrentTargetBox.Text.Trim()
        if (-not (Test-Path -LiteralPath $target -PathType Container)) { throw 'A pasta de destino não existe. Selecione uma pasta existente.' }
        $warning = "Componente: $($Package.Title)`r`nDestino: $target`r`n`r`nO CEBEP irá baixar o pacote, validar o SHA-256 de todos os arquivos e somente então iniciar a cópia. Arquivos existentes diferentes serão copiados para .cebep-backups antes da substituição.`r`n`r`nEste componente pode funcionar apenas com jogos/aplicativos compatíveis. Deseja continuar?"
        if ([System.Windows.Forms.MessageBox]::Show($warning, 'Confirmar instalação', 'YesNo', 'Question') -ne [System.Windows.Forms.DialogResult]::Yes) { return }

        # Stage every member and validate every hash before modifying the target folder.
        $staged = @()
        if ($Package.Kind -eq 'Archive') {
            $archivePath = Join-Path $workDir 'package.download'
            Receive-File -Url $Package.Url -Destination $archivePath -DisplayName $Package.Title
            if (-not [string]::IsNullOrWhiteSpace($Package.ArchiveSha)) {
                Set-UiStatus 'Verificando hash do pacote...' 100
                if (-not (Test-Sha256 -Path $archivePath -Expected $Package.ArchiveSha)) { throw 'Hash SHA-256 do pacote não corresponde ao catálogo. Nada foi instalado.' }
            }
            $zip = [System.IO.Compression.ZipFile]::OpenRead($archivePath)
            try {
                foreach ($member in $Package.Members) {
                    Set-UiStatus "Extraindo e verificando $($member.Name)..." 100
                    $entry = $zip.GetEntry($member.Entry)
                    if (-not $entry) { throw "O arquivo $($member.Entry) não foi encontrado no pacote." }
                    if ([int64]$entry.Length -gt 500MB) { throw "O arquivo $($member.Name) excede o limite de 500 MB por componente." }
                    $tempMember = Join-Path $workDir ([guid]::NewGuid().ToString('N') + '.part')
                    $sourceStream = $entry.Open(); $destinationStream = [System.IO.File]::Create($tempMember)
                    try { $sourceStream.CopyTo($destinationStream) } finally { $destinationStream.Dispose(); $sourceStream.Dispose() }
                    if (-not (Test-Sha256 -Path $tempMember -Expected $member.Sha256)) { throw "Falha de integridade SHA-256: $($member.Name). Nenhum arquivo deste pacote foi instalado." }
                    $destination = Get-PackageFilePath -Package $Package -Member $member -Target $target
                    $relative = if ([string]::IsNullOrWhiteSpace($Package.Folder)) { $member.Name } else { Join-Path $Package.Folder $member.Name }
                    $staged += [pscustomobject]@{ SourceFile=$tempMember; DestinationFile=$destination; ExpectedSha=$member.Sha256; RelativePath=$relative }
                }
            } finally { $zip.Dispose() }
        } elseif ($Package.Kind -eq 'Files') {
            foreach ($member in $Package.Members) {
                $fileUrl = $Package.Base.TrimEnd('/') + '/' + $member.Name.Replace('\','/')
                $tempMember = Join-Path $workDir ([guid]::NewGuid().ToString('N') + '.part')
                Receive-File -Url $fileUrl -Destination $tempMember -DisplayName $member.Name
                if (-not (Test-Sha256 -Path $tempMember -Expected $member.Sha256)) { throw "Falha de integridade SHA-256: $($member.Name). Nenhum arquivo deste pacote foi instalado." }
                $destination = Get-PackageFilePath -Package $Package -Member $member -Target $target
                $relative = if ([string]::IsNullOrWhiteSpace($Package.Folder)) { $member.Name } else { Join-Path $Package.Folder $member.Name }
                $staged += [pscustomobject]@{ SourceFile=$tempMember; DestinationFile=$destination; ExpectedSha=$member.Sha256; RelativePath=$relative }
            }
        } else { throw 'Tipo de pacote não reconhecido.' }

        # Ask once, before any writes, when existing files would be replaced.
        $conflicts = @()
        foreach ($item in $staged) {
            if (Test-Path -LiteralPath $item.DestinationFile) {
                if (-not (Test-Path -LiteralPath $item.DestinationFile -PathType Leaf)) {
                    throw "O caminho de destino existe e não é um arquivo: $($item.DestinationFile)"
                }
                if (-not (Test-Sha256 -Path $item.DestinationFile -Expected $item.ExpectedSha)) { $conflicts += $item.RelativePath }
            }
        }
        if ($conflicts.Count -gt 0) {
            $preview = ($conflicts | Select-Object -First 8) -join "`r`n"
            if ($conflicts.Count -gt 8) { $preview += "`r`n... e mais $($conflicts.Count - 8) arquivo(s)." }
            $replace = [System.Windows.Forms.MessageBox]::Show(
                "Estes arquivos já existem e serão substituídos após backup:`r`n$preview`r`n`r`nContinuar?",
                'Confirmar substituição', 'YesNo', 'Warning')
            if ($replace -ne [System.Windows.Forms.DialogResult]::Yes) { throw 'Substituição cancelada pelo usuário. Nenhum arquivo do pacote foi copiado.' }
        }

        $installed = 0
        foreach ($item in $staged) {
            $result = Copy-VerifiedFile -SourceFile $item.SourceFile -DestinationFile $item.DestinationFile -ExpectedSha $item.ExpectedSha -RelativePath $item.RelativePath -TargetRoot $target
            if ($result -like 'Instalado*') { $installed++ }
        }
        Set-UiStatus 'Instalação concluída e arquivos verificados.' 100
        [System.Windows.Forms.MessageBox]::Show("$($Package.Title)`r`n`r`nInstalação concluída. Arquivos novos: $installed`r`nEstado: $(Get-PackageState -Package $Package -Target $target)", 'CEBEP | URSS Store', 'OK', 'Information') | Out-Null
        $global:IsBusy = $false; Show-Page 'runtimes'
    } catch {
        Set-UiStatus 'A operação foi interrompida.' 0
        [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, 'Falha na instalação', 'OK', 'Error') | Out-Null
    } finally {
        try { Remove-Item -LiteralPath $workDir -Recurse -Force -ErrorAction SilentlyContinue } catch {}
        $global:IsBusy = $false
        $global:CancelOperation = $false
        Set-UiStatus 'Pronto.' 0
    }
}

function global:Show-OpenUrl {
    param([string]$Url)
    try { Start-Process $Url } catch { [System.Windows.Forms.MessageBox]::Show("Não foi possível abrir o link.`r`n$($_.Exception.Message)", 'CEBEP', 'OK', 'Error') | Out-Null }
}

function global:Get-CleanupTargets {
    return @(
        @{ Id='crash'; Title='Application Crash Dumps'; Path=(Join-Path $env:LOCALAPPDATA 'CrashDumps'); Desc='Despejos de memória criados quando aplicativos falham. Apagá-los remove material útil para diagnóstico.'; Warning='Relatórios de falha serão removidos. Se você está investigando travamentos, mantenha esses arquivos.' },
        @{ Id='wer'; Title='Windows Error Reports'; Path=(Join-Path $env:ProgramData 'Microsoft\Windows\WER\ReportArchive'); Desc='Relatórios antigos de erros do Windows armazenados localmente.'; Warning='Os relatórios de erro serão excluídos. O Windows poderá gerar novos relatórios no futuro.' },
        @{ Id='temp'; Title='Arquivos TEMP'; Path=$env:TEMP; Desc='Arquivos temporários do usuário. Arquivos em uso ou protegidos serão ignorados.'; Warning='Arquivos temporários serão removidos. Arquivos abertos serão ignorados e não haverá reinicialização forçada de aplicativos.' },
        @{ Id='nvidia'; Title='NVIDIA Shader Cache (DXCache)'; Path=(Join-Path $env:LOCALAPPDATA 'NVIDIA\DXCache'); Desc='Cache DirectX de shaders da NVIDIA. Pode ser recriado automaticamente pelos jogos.'; Warning='O cache será recriado ao jogar novamente. A primeira inicialização de alguns jogos pode apresentar stutter enquanto os shaders são recompilados.' }
    )
}

function global:Get-FolderSizeSafe {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) { return [int64]0 }
    [int64]$sum = 0
    try {
        foreach ($item in Get-ChildItem -LiteralPath $Path -Force -ErrorAction SilentlyContinue) {
            try {
                if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
                if ($item.PSIsContainer) { $sum += Get-FolderSizeSafe -Path $item.FullName }
                else { $sum += [int64]$item.Length }
            } catch {}
        }
    } catch {}
    return $sum
}

function global:Clear-FolderContentsSafe {
    param([string]$Path, [ref]$DeletedFiles, [ref]$DeletedBytes, [ref]$Skipped)
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) { return }
    try {
        $rootItem = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
        if (($rootItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { $Skipped.Value++; return }
    } catch { $Skipped.Value++; return }
    foreach ($item in Get-ChildItem -LiteralPath $Path -Force -ErrorAction SilentlyContinue) {
        try {
            if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { $Skipped.Value++; continue }
            if ($item.PSIsContainer) {
                Clear-FolderContentsSafe -Path $item.FullName -DeletedFiles $DeletedFiles -DeletedBytes $DeletedBytes -Skipped $Skipped
                try { Remove-Item -LiteralPath $item.FullName -Force -ErrorAction Stop } catch { $Skipped.Value++ }
            } else {
                $length = [int64]$item.Length
                Remove-Item -LiteralPath $item.FullName -Force -ErrorAction Stop
                $DeletedFiles.Value++; $DeletedBytes.Value += $length
            }
        } catch { $Skipped.Value++ }
    }
}

function global:Format-Bytes {
    param([int64]$Bytes)
    if ($Bytes -ge 1GB) { return ('{0:N2} GB' -f ($Bytes / 1GB)) }
    if ($Bytes -ge 1MB) { return ('{0:N1} MB' -f ($Bytes / 1MB)) }
    if ($Bytes -ge 1KB) { return ('{0:N1} KB' -f ($Bytes / 1KB)) }
    return "$Bytes bytes"
}

function global:Get-GpuClass {
    param([string]$Name, [string]$PnpId)
    $text = (($Name + ' ' + $PnpId).Trim())
    if ($text -match '(?i)NVIDIA|GeForce|Quadro|Tesla|Intel\s*\(?R?\)?\s*Arc|Radeon\s+RX|Radeon\s+PRO') {
        return 'DEDICADA'
    }
    if ($text -match '(?i)Intel.*(UHD|Iris)|Radeon.*(Graphics|Vega)|\b(780M|760M|740M|680M|660M)\b') {
        return 'INTEGRADA'
    }
    if ($PnpId -match '(?i)VEN_10DE') { return 'DEDICADA' }
    if ($PnpId -match '(?i)VEN_8086') { return 'INTEGRADA' }
    if ($PnpId -match '(?i)VEN_1002') { return 'AMD / NÃO CLASSIFICADA' }
    return 'ADAPTADOR GRÁFICO'
}

function global:Get-GpuVendor {
    param([string]$Name, [string]$PnpId)
    if ($PnpId -match '(?i)VEN_10DE' -or $Name -match '(?i)NVIDIA|GeForce|Quadro') { return 'NVIDIA' }
    if ($PnpId -match '(?i)VEN_1002' -or $Name -match '(?i)AMD|Radeon') { return 'AMD' }
    if ($PnpId -match '(?i)VEN_8086' -or $Name -match '(?i)Intel') { return 'INTEL' }
    return 'FABRICANTE NÃO IDENTIFICADO'
}

function global:Get-GpuInventory {
    # Combina Win32_VideoController (driver, memória e processador de vídeo)
    # com Plug-and-Play (adaptadores físicos presentes, mesmo que não sejam o primário).
    $devices = @{}
    $addDevice = {
        param([string]$Name, [string]$PnpId, [string]$DriverVersion, [string]$DeviceStatus, [int64]$MemoryBytes)
        if ([string]::IsNullOrWhiteSpace($Name)) { return }
        if ($Name -match '(?i)^Microsoft Basic Render Driver$|^Microsoft Remote Display Adapter$') { return }
        $key = if (-not [string]::IsNullOrWhiteSpace($PnpId)) { $PnpId.ToUpperInvariant() } else { $Name.ToUpperInvariant() }
        if (-not $devices.ContainsKey($key)) {
            $devices[$key] = [pscustomobject]@{
                Name = $Name.Trim()
                PnpId = $PnpId
                DriverVersion = $DriverVersion
                DeviceStatus = $DeviceStatus
                MemoryBytes = $MemoryBytes
            }
        } else {
            $entry = $devices[$key]
            if ([string]::IsNullOrWhiteSpace($entry.DriverVersion) -and -not [string]::IsNullOrWhiteSpace($DriverVersion)) { $entry.DriverVersion = $DriverVersion }
            if ([string]::IsNullOrWhiteSpace($entry.DeviceStatus) -and -not [string]::IsNullOrWhiteSpace($DeviceStatus)) { $entry.DeviceStatus = $DeviceStatus }
            if ($entry.MemoryBytes -le 0 -and $MemoryBytes -gt 0) { $entry.MemoryBytes = $MemoryBytes }
        }
    }

    try {
        $controllers = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction Stop)
        foreach ($controller in $controllers) {
            $code = $null
            try { $code = [int]$controller.ConfigManagerErrorCode } catch {}
            # List only functioning adapters: non-zero ConfigManager codes indicate a device problem.
            if ($null -ne $code -and $code -ne 0) { continue }
            $status = [string]$controller.Status
            if ($status -match '(?i)^(Error|Degraded|Pred Fail)$') { continue }
            $status = 'Disponível'
            $memory = [int64]0
            try {
                $reported = [int64]$controller.AdapterRAM
                # AdapterRAM is a 32-bit WMI field and can overflow on GPUs with 4 GB+.
                if ($reported -gt 0 -and $reported -lt 3800000000) { $memory = $reported }
            } catch {}
            & $addDevice ([string]$controller.Name) ([string]$controller.PNPDeviceID) ([string]$controller.DriverVersion) $status $memory
        }
    } catch {}

    $pnpFound = $false
    try {
        $pnpDevices = @(Get-PnpDevice -Class Display -PresentOnly -ErrorAction Stop)
        $pnpFound = $true
        foreach ($device in $pnpDevices) {
            if ([string]$device.Status -match '(?i)^(Error|Degraded|Disabled)$') { continue }
            $status = if ([string]$device.Status -eq 'OK') { 'Disponível' } else { 'Presente no sistema' }
            & $addDevice ([string]$device.FriendlyName) ([string]$device.InstanceId) '' $status 0
        }
    } catch {}

    if (-not $pnpFound) {
        try {
            $pnpDevices = @(Get-CimInstance -ClassName Win32_PnPEntity -Filter "PNPClass='Display'" -ErrorAction Stop)
            foreach ($device in $pnpDevices) {
                if ($null -ne $device.ConfigManagerErrorCode -and [int]$device.ConfigManagerErrorCode -ne 0) { continue }
                $status = 'Disponível'
                & $addDevice ([string]$device.Name) ([string]$device.PNPDeviceID) '' $status 0
            }
        } catch {}
    }

    $result = @()
    foreach ($device in $devices.Values) {
        $kind = Get-GpuClass -Name $device.Name -PnpId $device.PnpId
        $result += [pscustomobject]@{
            Name = $device.Name
            PnpId = $device.PnpId
            Vendor = Get-GpuVendor -Name $device.Name -PnpId $device.PnpId
            Kind = $kind
            DriverVersion = $device.DriverVersion
            DeviceStatus = $device.DeviceStatus
            MemoryText = if ($device.MemoryBytes -gt 0) { Format-Bytes -Bytes $device.MemoryBytes } else { '' }
        }
    }
    return @($result | Sort-Object @{Expression={ if ($_.Kind -eq 'DEDICADA') { 0 } elseif ($_.Kind -eq 'INTEGRADA') { 1 } else { 2 } }}, Name)
}

function global:Start-ElevatedTool {
    param([string]$Exe, [string]$Arguments, [string]$Description)
    if ($global:IsBusy) { return }
    $confirm = [System.Windows.Forms.MessageBox]::Show("Ferramenta: $Description`r`nComando: $Exe $Arguments`r`n`r`nO Windows poderá solicitar confirmação do UAC. Deseja abrir?", 'Ferramenta administrativa', 'YesNo', 'Warning')
    if ($confirm -ne [System.Windows.Forms.DialogResult]::Yes) { return }
    try { Start-Process -FilePath $Exe -ArgumentList $Arguments -Verb RunAs }
    catch { [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, 'Não foi possível iniciar', 'OK', 'Error') | Out-Null }
}

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, Microsoft.VisualBasic
# 15: temas (troca os tons base)
$global:Themes = @('Vermelho', 'Preto', 'Clássico', 'Neon Sunset')
$global:ThemeFile = Join-Path $global:AppData 'tema.txt'
$global:Map = @{}
$saved = Get-Content -LiteralPath $global:ThemeFile -ErrorAction SilentlyContinue
function global:Get-ThemeMap([string]$saved) {
    $map = @{}
if ($saved -eq 'Preto') { $map = @{ '14080B'='010101'; '1D0B0F'='0A0A0A'; '261014'='141414'; '3A151C'='222222'; '3A171D'='262626'; '4A2229'='333333'; 'B3132B'='8A6D24' } }
if ($saved -eq 'Clássico') { $map = @{ '14080B'='2A0507'; '1D0B0F'='4A0A0E'; '261014'='4F0D12'; '3A151C'='6B1218'; '3A171D'='6B1218'; '4A2229'='7A2228'; 'B3132B'='CC0000' } }
if ($saved -eq 'Neon Sunset') { $map = @{ '14080B'='120A2A'; '1D0B0F'='1C0F3D'; '261014'='27134F'; '3A151C'='3D1C6B'; '3A171D'='3D1C6B'; '4A2229'='4B2A7A'; 'B3132B'='E0247E'; 'E2B45C'='FFB357'; 'C9B8AE'='B9E9F2' } }
    return $map
}
$global:Map = Get-ThemeMap $saved
function global:Col([string]$hex) { $rgb = $hex.Substring($hex.Length - 6); if ($global:Map[$rgb]) { $hex.Substring(0, $hex.Length - 6) + $global:Map[$rgb] } else { $hex } }
$global:Motion = [Windows.SystemParameters]::ClientAreaAnimation

$raw = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
 Title="CEBEP | URSS Store" Width="1240" Height="780" MinWidth="980" MinHeight="620" WindowStartupLocation="CenterScreen" Background="#14080B" FontFamily="Bahnschrift, Segoe UI" Foreground="#F5EFE6">
 <Window.Resources>
  <Style TargetType="Button">
   <Setter Property="Foreground" Value="#F5EFE6"/><Setter Property="Background" Value="#3A171D"/><Setter Property="FontSize" Value="14"/><Setter Property="Padding" Value="16,9"/><Setter Property="Cursor" Value="Hand"/>
   <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
     <Border x:Name="b" Background="{TemplateBinding Background}" CornerRadius="3" Padding="{TemplateBinding Padding}" BorderThickness="2" BorderBrush="Transparent">
      <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="Center"/></Border>
     <ControlTemplate.Triggers>
      <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#E2B45C"/></Trigger>
      <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#F5EFE6"/></Trigger>
     </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style TargetType="ScrollBar">
   <Setter Property="Width" Value="8"/><Setter Property="MinWidth" Value="8"/>
   <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ScrollBar">
    <Track x:Name="PART_Track" IsDirectionReversed="True">
     <Track.Thumb><Thumb><Thumb.Template><ControlTemplate TargetType="Thumb"><Border Background="#80E2B45C" CornerRadius="4"/></ControlTemplate></Thumb.Template></Thumb></Track.Thumb>
    </Track></ControlTemplate></Setter.Value></Setter>
  </Style>
 </Window.Resources>
 <Grid>
  <Canvas x:Name="Sky" IsHitTestVisible="False" ClipToBounds="True"/>
  <DockPanel>
   <Border DockPanel.Dock="Left" Width="196" Background="#E61D0B0F" BorderBrush="#B3132B" BorderThickness="0,0,3,0" Padding="12,16">
    <ScrollViewer VerticalScrollBarVisibility="Hidden" HorizontalScrollBarVisibility="Disabled"><StackPanel><TextBlock Text="★ CEBEP" FontSize="28" FontWeight="Bold" Foreground="#E2B45C" Margin="4,0,0,12"/>
     <TextBlock Text="Buscar" Foreground="#C9B8AE" Margin="0,0,0,4"/><TextBox x:Name="Search" Padding="6" Margin="0,0,0,12"/>
     <StackPanel x:Name="Nav"/></StackPanel></ScrollViewer></Border>
   <StackPanel DockPanel.Dock="Bottom" Margin="24,8"><TextBlock x:Name="Status" Text="Pronto." Foreground="#C9B8AE"/>
    <ProgressBar x:Name="Bar" Height="4" Margin="0,6,0,0" Foreground="#E2B45C" Background="#3A171D" BorderThickness="0"/></StackPanel>
   <ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel x:Name="Body" Margin="24,20,8,8"/></ScrollViewer>
  </DockPanel>
 </Grid>
</Window>
'@
foreach ($k in $global:Map.Keys) { $raw = $raw.Replace($k, $global:Map[$k]) }
[xml]$xaml = $raw
$global:Win = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$global:WinClosed = $false; $global:Restarting = $false
$Win.Add_Closed({ $global:WinClosed = $true })
$global:Body = $Win.FindName('Body'); $global:Nav = $Win.FindName('Nav')
$global:StatusLabel = $Win.FindName('Status'); $global:ProgressBar = $Win.FindName('Bar')

function global:Set-UiStatus {
    param([string]$Text, [int]$Percent = -1)
    $global:StatusLabel.Text = $Text
    if ($Percent -ge 0) { $global:ProgressBar.Value = [Math]::Min(100, $Percent) }
    $global:Win.Dispatcher.Invoke([Action]{}, [Windows.Threading.DispatcherPriority]::Background)
}

function global:Start-Anim {
    param($Target, $Property, [double]$From, [double]$To, [double]$Seconds, [switch]$Loop, [double]$Delay = 0)
    if (-not $global:Motion) { return }
    $a = New-Object Windows.Media.Animation.DoubleAnimation($From, $To, [Windows.Duration][TimeSpan]::FromSeconds($Seconds))
    $a.BeginTime = [TimeSpan]::FromSeconds($Delay)
    if ($Loop) { $a.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever }
    else { $e = New-Object Windows.Media.Animation.CubicEase; $a.EasingFunction = $e }
    $Target.BeginAnimation($Property, $a)
}

function global:New-Text {
    param($Parent, [string]$Text, [int]$Size = 14, [string]$Color = (Col '#F5EFE6'), [string]$Margin = '0,0,0,6')
    $t = New-Object Windows.Controls.TextBlock
    $t.Text = $Text; $t.FontSize = $Size; $t.Foreground = $Color; $t.Margin = $Margin; $t.TextWrapping = 'Wrap'
    [void]$Parent.Children.Add($t); return $t
}

function global:New-Btn {
    param($Parent, [string]$Text, [scriptblock]$Action, [string]$Color = (Col '#3A171D'))
    $b = New-Object Windows.Controls.Button
    $b.Content = $Text; $b.Background = $Color; $b.Margin = '0,8,8,0'; $b.Add_Click($Action)
    [void]$Parent.Children.Add($b); return $b
}

# Cartão: entra em cascata e sobe quando o mouse passa por cima
function global:New-Tile {
    param($Parent, [string]$Title, [string]$Tag, [string]$Desc, [object[]]$Buttons, [int]$Width = 370)
    $card = New-Object Windows.Controls.Border
    $card.Width = $Width; $card.Margin = '0,0,16,16'; $card.Padding = '18'; $card.CornerRadius = '3,22,3,3'
    $card.Background = (Col '#F0261014'); $card.BorderBrush = (Col '#B3132B'); $card.BorderThickness = '4,0,0,0'
    $move = New-Object Windows.Media.TranslateTransform; $card.RenderTransform = $move
    $stack = New-Object Windows.Controls.StackPanel; $card.Child = $stack
    [void](New-Text $stack $Title 20)
    if ($Tag) { [void](New-Text $stack $Tag 13 (Col '#E2B45C')) }
    if ($Desc) { [void](New-Text $stack $Desc 13 (Col '#C9B8AE')) }
    $row = New-Object Windows.Controls.WrapPanel; [void]$stack.Children.Add($row)
    foreach ($item in $Buttons) { if ($item) { [void](New-Btn $row $item.T $item.A) } }
    $card.Add_MouseEnter({ $card.Background = (Col '#FF3A151C'); Start-Anim $move ([Windows.Media.TranslateTransform]::YProperty) 0 -6 0.18 }.GetNewClosure())
    $card.Add_MouseLeave({ $card.Background = (Col '#F0261014'); Start-Anim $move ([Windows.Media.TranslateTransform]::YProperty) -6 0 0.25 }.GetNewClosure())
    [void]$Parent.Children.Add($card)
    Start-Anim $card ([Windows.UIElement]::OpacityProperty) 0 1 0.35
    Start-Anim $move ([Windows.Media.TranslateTransform]::YProperty) 28 0 0.45
    return $stack
}

function global:New-Wrap { $w = New-Object Windows.Controls.WrapPanel; [void]$global:Body.Children.Add($w); return $w }

# Medidor circular; o relógio de animação aproxima o valor atual do alvo
function global:New-Gauge {
    param($Parent, [string]$Name)
    $box = New-Object Windows.Controls.StackPanel; $box.Margin = '0,0,34,0'
    $grid = New-Object Windows.Controls.Grid; $grid.Width = 124; $grid.Height = 124
    foreach ($color in (Col '#4A2229'), (Col '#E2B45C')) {
        $ring = New-Object Windows.Shapes.Ellipse
        $ring.Stroke = $color; $ring.StrokeThickness = 10
        $ring.RenderTransformOrigin = '0.5,0.5'; $ring.RenderTransform = New-Object Windows.Media.RotateTransform(-90)
        [void]$grid.Children.Add($ring)
    }
    $value = New-Object Windows.Controls.TextBlock; $value.FontSize = 26; $value.HorizontalAlignment = 'Center'; $value.VerticalAlignment = 'Center'
    [void]$grid.Children.Add($value); [void]$box.Children.Add($grid)
    $label = New-Text $box $Name 14 (Col '#F5EFE6') '0,8,0,0'; $label.HorizontalAlignment = 'Center'
    [void]$Parent.Children.Add($box)
    return @{ Ring = $ring; Text = $value; Now = 0.0; Goal = 0.0 }
}

function global:Update-Goals {
    if (-not $global:Gauges) { return }
    try { $global:Gauges[0].Goal = [double]$global:Cpu.NextValue() } catch {}
    try { $m = New-Object Microsoft.VisualBasic.Devices.ComputerInfo; $global:Gauges[1].Goal = 100 - 100 * $m.AvailablePhysicalMemory / $m.TotalPhysicalMemory } catch {}
    try { $d = New-Object IO.DriveInfo($env:SystemDrive); $global:Gauges[2].Goal = 100 - 100 * $d.AvailableFreeSpace / $d.TotalSize } catch {}
}

function global:Show-HomeView {
    $hero = New-Object Windows.Controls.Border
    $hero.Background = (Col '#F0B3132B'); $hero.CornerRadius = '3,48,3,3'; $hero.Padding = '28'; $hero.Margin = '0,0,16,16'; $hero.ClipToBounds = $true
    $dock = New-Object Windows.Controls.DockPanel; $hero.Child = $dock
    $star = New-Object Windows.Controls.TextBlock
    $star.Text = [string][char]0x2605; $star.FontSize = 150; $star.Foreground = (Col '#E2B45C'); $star.RenderTransformOrigin = '0.5,0.54'
    $spin = New-Object Windows.Media.RotateTransform; $star.RenderTransform = $spin
    [Windows.Controls.DockPanel]::SetDock($star, 'Right'); [void]$dock.Children.Add($star)
    Start-Anim $spin ([Windows.Media.RotateTransform]::AngleProperty) 0 360 24 -Loop
    $words = New-Object Windows.Controls.StackPanel; $words.VerticalAlignment = 'Center'; [void]$dock.Children.Add($words)
    [void](New-Text $words 'CEBEP URSS STORE' 46)
    [void](New-Text $words 'O que você quer fazer agora?' 20)
    $row = New-Object Windows.Controls.WrapPanel; [void]$words.Children.Add($row)
    [void](New-Btn $row 'Instalar runtimes' { Show-Page 'runtimes' } (Col '#14080B'))
    [void](New-Btn $row 'Limpar o PC' { Show-Page 'cleanup' } (Col '#14080B'))
    [void](New-Btn $row 'Otimizar o Windows' { Show-Page 'optimize' } (Col '#14080B'))
    [void]$global:Body.Children.Add($hero)

    $live = New-Wrap; $live.Margin = '8,8,0,20'
    $global:Gauges = @((New-Gauge $live 'Processador em uso'), (New-Gauge $live 'Memória em uso'), (New-Gauge $live 'Disco do sistema'))
    Update-Goals

    [void](New-Text $global:Body 'Discos do PC' 22 (Col '#F5EFE6') '0,0,0,10')
    $disks = New-Wrap
    foreach ($drive in [IO.DriveInfo]::GetDrives()) {
        $root = $drive.Name; $letter = $root.TrimEnd('\')
        $kind = switch ([string]$drive.DriveType) { 'Fixed' {'Disco local'} 'Removable' {'Removível'} 'Network' {'Rede'} 'CDRom' {'CD ou DVD'} default {'Unidade'} }
        $format = ''; try { $format = $drive.DriveFormat } catch {}
        $title = "Disco $letter"; $info = 'Sem mídia ou indisponível'; $used = $null
        try {
            if ($drive.IsReady -and $drive.TotalSize -gt 0) {
                if ($drive.VolumeLabel) { $title = "Disco $letter  $($drive.VolumeLabel)" }
                $info = "$(Format-Bytes $drive.AvailableFreeSpace) livres de $(Format-Bytes $drive.TotalSize)"
                $used = 100 - 100 * $drive.AvailableFreeSpace / $drive.TotalSize
            }
        } catch {}
        $stack = New-Tile $disks $title "$kind  $format" $info
        if ($null -ne $used) {
            $meter = New-Object Windows.Controls.ProgressBar
            $meter.Height = 8; $meter.Margin = '0,4,0,4'; $meter.BorderThickness = '0'; $meter.Background = (Col '#4A2229')
            $meter.Foreground = if ($used -ge 90) { (Col '#FF4D5E') } else { (Col '#E2B45C') }
            [void]$stack.Children.Add($meter)
            Start-Anim $meter ([Windows.Controls.Primitives.RangeBase]::ValueProperty) 0 $used 0.9
            $meter.Value = $used
            [void](New-Btn $stack 'Abrir disco' { Start-Process explorer.exe $root }.GetNewClosure())
        }
    }

    [void](New-Text $global:Body 'Placas de vídeo' 22 (Col '#F5EFE6') '0,6,0,10')
    if ($null -eq $global:Gpus) { Set-UiStatus 'Procurando placas de vídeo...'; $global:Gpus = @(Get-GpuInventory); Set-UiStatus 'Pronto.' }
    $wrap = New-Wrap
    foreach ($g in $global:Gpus) { [void](New-Tile $wrap $g.Name "$($g.Kind)  |  $($g.Vendor)" "$($g.DeviceStatus)  $($g.DriverVersion)") }
    if ($global:Gpus.Count -eq 0) { [void](New-Tile $wrap 'Nenhuma GPU detectada' '' 'Confira o driver no Gerenciador de Dispositivos.') }
}

function global:Show-RuntimesView {
    [void](New-Text $global:Body '1. Escolha a pasta do jogo.  2. Instale só o que ele pedir.' 18 (Col '#F5EFE6') '0,0,0,8')
    $global:CurrentTargetBox = New-Object Windows.Controls.TextBox
    $global:CurrentTargetBox.Text = $global:TargetPath; $global:CurrentTargetBox.Padding = '8'; $global:CurrentTargetBox.Margin = '0,0,16,0'
    $global:CurrentTargetBox.Add_TextChanged({ $global:TargetPath = $global:CurrentTargetBox.Text })
    [void]$global:Body.Children.Add($global:CurrentTargetBox)
    $bar = New-Wrap; $bar.Margin = '0,0,0,16'
    [void](New-Btn $bar 'Escolher pasta' {
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        if ($dlg.ShowDialog() -eq 'OK') { $global:TargetPath = $dlg.SelectedPath; Show-Page 'runtimes' }
    } (Col '#B3132B'))
    [void](New-Btn $bar 'Verificar instalados' { Show-Page 'runtimes' })
    [void](New-Btn $bar 'Abrir backups' {
        $path = Join-Path $global:TargetPath '.cebep-backups'
        if ($global:TargetPath -and (Test-Path -LiteralPath $path)) { Start-Process explorer.exe ('"' + $path + '"') }
        else { Set-UiStatus 'Ainda não há backups nesta pasta.' }
    })
    $wrap = New-Wrap
    foreach ($pkg in $global:Packages) {
        $state = Get-PackageState -Package $pkg -Target $global:TargetPath
        $act = { Install-Package -Package $pkg }.GetNewClosure()
        [void](New-Tile $wrap $pkg.Title "$($pkg.Tag)  |  $state" $pkg.Detail @(@{T='Instalar ou reparar'; A=$act}))
    }
}

# ---- RustyFiles (projeto de terceiros, licença MIT): instalador oficial, versão fixa e SHA-256 conferido ----
# Para trocar de versão, atualize as três linhas juntas.
$global:RustyVersion = '1.3.5'
$global:RustyUrl = 'https://github.com/gelenmedya/rustyfiles/releases/download/v1.3.5/rustyfiles-win-Setup.exe'
$global:RustySha = 'a5d15f64d6b2fc692d145aa2e6d9f44713c93ccb385b381b142581f406d195a9'

function global:Get-RustyFilesPath {
    $exe = Join-Path $env:LOCALAPPDATA 'rustyfiles\current\rustyfiles.exe'
    if (Test-Path -LiteralPath $exe -PathType Leaf) { $exe }
}

function global:Install-RustyFiles {
    if ($global:IsBusy) { return }
    $installed = Get-RustyFilesPath
    if ($installed) {
        try { Start-AsUser $installed } catch { [void][Windows.MessageBox]::Show($_.Exception.Message, 'CEBEP', 'OK', 'Error') }
        return
    }
    if (-not [Environment]::Is64BitOperatingSystem) { [void][Windows.MessageBox]::Show('O RustyFiles exige Windows de 64 bits.', 'CEBEP'); return }
    $warning = "Instalar o RustyFiles $global:RustyVersion (cerca de 55 MB)?`r`n`r`n- É um programa de terceiros (licença MIT), não é feito pela CEBEP.`r`n- O instalador ainda não tem assinatura digital: o Windows ou o antivírus podem alertar.`r`n- Depois de instalado, ele se atualiza sozinho pelo GitHub (dá para desligar nas configurações dele)."
    if ([Windows.MessageBox]::Show($warning, 'Confirmar instalação', 'YesNo', 'Warning') -ne 'Yes') { return }
    $global:IsBusy = $true
    $global:CancelOperation = $false
    $workDir = Join-Path $global:TempRoot ([guid]::NewGuid().ToString('N'))
    try {
        New-Item -ItemType Directory -Path $workDir -Force | Out-Null
        $setup = Join-Path $workDir 'rustyfiles-win-Setup.exe'
        Receive-File -Url $global:RustyUrl -Destination $setup -DisplayName 'RustyFiles'
        if (-not (Test-Sha256 -Path $setup -Expected $global:RustySha)) { throw 'Falha de integridade SHA-256 (ou o antivírus removeu o arquivo). Nada foi instalado.' }
        Set-UiStatus 'Instalando o RustyFiles...' 100
        # sem -Wait: ele esperaria também o RustyFiles, que abre no fim da instalação
        $process = Start-Process -FilePath $setup -PassThru
        while (-not $process.HasExited) { Set-UiStatus 'Instalando o RustyFiles...' 100; Start-Sleep -Milliseconds 200 }
        if (-not (Get-RustyFilesPath)) { throw 'A instalação não foi concluída. Verifique se foi cancelada ou bloqueada pelo antivírus.' }
    } catch {
        [void][Windows.MessageBox]::Show($_.Exception.Message, 'Falha na instalação', 'OK', 'Error')
    } finally {
        Remove-Item -LiteralPath $workDir -Recurse -Force -ErrorAction SilentlyContinue
        $global:IsBusy = $false
        Set-UiStatus 'Pronto.' 0
    }
    Show-Page 'windows'
}

# ---- Bugio (terceiros, código fechado): instalador oficial do autor, versão fixa e SHA-256 conferido ----
# Depois de instalado, o próprio Bugio procura as atualizações do autor.
$global:BugioVersion = '0.8.1'
$global:BugioUrl = 'https://github.com/ptkdaherr/bugio-releases/releases/download/windows-v0.8.1/Bugio-0.8.1-setup.exe'
$global:BugioSha = 'd9245e3364e864e2ce46cfd29cb2940e37b659eba11fd9d7cb17f52158e7f374'

function global:Get-BugioPath {
    $dirs = @(Join-Path $env:LOCALAPPDATA 'Bugio')
    $reg = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Bugio' -ErrorAction SilentlyContinue
    if ($reg.InstallLocation) { $dirs += $reg.InstallLocation.Trim('"') }
    foreach ($dir in $dirs) {
        $exe = Join-Path $dir 'bugio.exe'
        if (Test-Path -LiteralPath $exe -PathType Leaf) { return $exe }
    }
}

function global:Install-Bugio {
    if ($global:IsBusy) { return }
    $installed = Get-BugioPath
    if ($installed) {
        try { Start-AsUser $installed } catch { [void][Windows.MessageBox]::Show($_.Exception.Message, 'CEBEP', 'OK', 'Error') }
        return
    }
    if (-not [Environment]::Is64BitOperatingSystem) { [void][Windows.MessageBox]::Show('O Bugio exige Windows de 64 bits.', 'CEBEP'); return }
    $warning = "Instalar o Bugio $global:BugioVersion (cerca de 10 MB)?`r`n`r`n- É um programa de terceiros, de código fechado, não é feito pela CEBEP.`r`n- O instalador não tem assinatura digital: o Windows ou o antivírus podem alertar.`r`n- Ele usa teclado, área de transferência e captura de tela nas funções dele.`r`n- As atualizações vêm direto do autor, que também pode exigir uma versão mínima."
    if ([Windows.MessageBox]::Show($warning, 'Confirmar instalação', 'YesNo', 'Warning') -ne 'Yes') { return }
    $global:IsBusy = $true
    $global:CancelOperation = $false
    $workDir = Join-Path $global:TempRoot ([guid]::NewGuid().ToString('N'))
    try {
        New-Item -ItemType Directory -Path $workDir -Force | Out-Null
        $setup = Join-Path $workDir 'Bugio-setup.exe'
        Receive-File -Url $global:BugioUrl -Destination $setup -DisplayName 'Bugio'
        if (-not (Test-Sha256 -Path $setup -Expected $global:BugioSha)) { throw 'Falha de integridade SHA-256 (ou o antivírus removeu o arquivo). Nada foi instalado.' }
        $process = Start-Process -FilePath $setup -PassThru
        while (-not $process.HasExited) { Set-UiStatus 'Instalando o Bugio...' 100; Start-Sleep -Milliseconds 200 }
        if (-not (Get-BugioPath)) { throw 'A instalação não foi concluída. Verifique se foi cancelada ou bloqueada pelo antivírus.' }
    } catch {
        [void][Windows.MessageBox]::Show($_.Exception.Message, 'Falha na instalação', 'OK', 'Error')
    } finally {
        Remove-Item -LiteralPath $workDir -Recurse -Force -ErrorAction SilentlyContinue
        $global:IsBusy = $false
        Set-UiStatus 'Pronto.' 0
    }
    Show-Page 'windows'
}

# ---- Desinstalar RustyFiles / Bugio pelo desinstalador do próprio programa ----
function global:Get-UninstallCommand([string]$Line) {
    if ($Line -match '^\s*"([^"]+)"\s*(.*)$') { return @{ File = $Matches[1]; Args = $Matches[2].Trim() } }
    if ($Line -match '^\s*(.+?\.exe)\s*(.*)$') { return @{ File = $Matches[1]; Args = $Matches[2].Trim() } }
}

function global:Uninstall-Tool([string]$Name, [string]$Key, [scriptblock]$Find) {
    if ($global:IsBusy) { return }
    if ([Windows.MessageBox]::Show("Desinstalar o $Name deste computador?", 'Confirmar desinstalação', 'YesNo', 'Warning') -ne 'Yes') { return }
    try {
        $reg = Get-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\$Key", "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\$Key" -ErrorAction SilentlyContinue | Select-Object -First 1
        $command = Get-UninstallCommand "$($reg.UninstallString)"
        if (-not $command -or -not (Test-Path -LiteralPath $command.File)) { throw "Não encontrei o desinstalador. Remova o $Name em Configurações do Windows > Aplicativos." }
        if ($command.Args) { Start-Process -FilePath $command.File -ArgumentList $command.Args } else { Start-Process -FilePath $command.File }
    } catch {
        [void][Windows.MessageBox]::Show($_.Exception.Message, 'Falha ao desinstalar', 'OK', 'Error')
        return
    }
    # o desinstalador roda à parte: observa por até 5 minutos e atualiza o botão quando o programa sumir
    $timer = New-Object Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromSeconds(1)
    $state = @{ Ticks = 0 }
    $timer.Add_Tick({
        $state.Ticks++
        $gone = -not (& $Find)
        if ($gone -or $state.Ticks -ge 300) {
            $timer.Stop()
            if ($gone -and $global:Page -eq 'windows') { Show-Page 'windows' }
        }
    }.GetNewClosure())
    $timer.Start()
}

# ---- Argus (gerenciador de tarefas, AGPL-3.0): instalador oficial, versão fixa e SHA-256 conferido ----
# Depois de instalado, o próprio Argus baixa as atualizações do autor.
$global:ArgusVersion = '0.10.1'

function global:Get-ArgusPath {
    $dirs = @(Join-Path $env:ProgramFiles 'Argus')
    $reg = Get-ItemProperty 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Argus' -ErrorAction SilentlyContinue
    if ($reg.InstallLocation) { $dirs += $reg.InstallLocation.Trim('"') }
    foreach ($dir in $dirs) {
        $exe = Join-Path $dir 'argus.exe'
        if (Test-Path -LiteralPath $exe -PathType Leaf) { return $exe }
    }
}

function global:Install-Argus {
    if ($global:IsBusy) { return }
    $installed = Get-ArgusPath
    if ($installed) {
        try { Start-AsUser $installed } catch { [void][Windows.MessageBox]::Show($_.Exception.Message, 'CEBEP', 'OK', 'Error') }
        return
    }
    if (-not [Environment]::Is64BitOperatingSystem -or [Environment]::OSVersion.Version.Build -lt 19045) { [void][Windows.MessageBox]::Show('O Argus exige Windows 10 22H2 ou mais novo, de 64 bits.', 'CEBEP'); return }
    if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { $arch = 'arm64'; $sha = '06046915a4345d7f713a913bc70a81fd4bbf72b3800e2b8eddc40b0977303ee3' }
    else { $arch = 'x64'; $sha = '75dc50e62fdb42a61d3b2735caf287b6d0471d2808c7ab59b6f6a62bfabef384' }
    $url = "https://github.com/Ray-lea/Argus/releases/download/v$global:ArgusVersion/Argus_$($global:ArgusVersion)_$arch-setup.exe"
    $warning = "Instalar o Argus $global:ArgusVersion (cerca de 14 MB)?`r`n`r`n- É um programa de terceiros (licença AGPL-3.0), não é feito pela CEBEP.`r`n- O Windows vai pedir permissão de administrador.`r`n- Ele baixa as próprias atualizações automaticamente (dá para desligar nas configurações).`r`n- Trocar o Gerenciador de Tarefas é opcional e vale para o PC inteiro."
    if ([Windows.MessageBox]::Show($warning, 'Confirmar instalação', 'YesNo', 'Warning') -ne 'Yes') { return }
    $global:IsBusy = $true
    $global:CancelOperation = $false
    $workDir = Join-Path $global:TempRoot ([guid]::NewGuid().ToString('N'))
    try {
        New-Item -ItemType Directory -Path $workDir -Force | Out-Null
        $setup = Join-Path $workDir 'Argus-setup.exe'
        Receive-File -Url $url -Destination $setup -DisplayName 'Argus'
        if (-not (Test-Sha256 -Path $setup -Expected $sha)) { throw 'Falha de integridade SHA-256 (ou o antivírus removeu o arquivo). Nada foi instalado.' }
        $process = Start-Process -FilePath $setup -PassThru
        while (-not $process.HasExited) { Set-UiStatus 'Instalando o Argus...' 100; Start-Sleep -Milliseconds 200 }
        if (-not (Get-ArgusPath)) { throw 'A instalação não foi concluída. Verifique se foi cancelada ou bloqueada pelo antivírus.' }
    } catch {
        [void][Windows.MessageBox]::Show($_.Exception.Message, 'Falha na instalação', 'OK', 'Error')
    } finally {
        Remove-Item -LiteralPath $workDir -Recurse -Force -ErrorAction SilentlyContinue
        $global:IsBusy = $false
        Set-UiStatus 'Pronto.' 0
    }
    Show-Page 'windows'
}

# ---- Pilune (barra de tarefas, GPL-3.0): instalador oficial, versão fixa e SHA-256 conferido ----
# Depois de instalado, o próprio Pilune baixa as atualizações do autor.
# Para trocar de versão, atualize as três linhas juntas.
$global:PiluneVersion = '0.1.0'
$global:PiluneUrl = 'https://github.com/JunnDung/pilune/releases/download/v0.1.0/Pilune-Setup.exe'
$global:PiluneSha = 'c7e52753ac03e3ffc7ac91e5b665865d87f9df38a7fc065f7f57ef6f4c267bfb'

function global:Get-PilunePath {
    $exe = Join-Path $env:LOCALAPPDATA 'Programs\Pilune\pilune.exe'
    if (Test-Path -LiteralPath $exe -PathType Leaf) { $exe }
}

function global:Install-Pilune {
    if ($global:IsBusy) { return }
    $installed = Get-PilunePath
    if ($installed) {
        try { Start-AsUser $installed } catch { [void][Windows.MessageBox]::Show($_.Exception.Message, 'CEBEP', 'OK', 'Error') }
        return
    }
    if (-not [Environment]::Is64BitOperatingSystem -or [Environment]::OSVersion.Version.Build -lt 22000) { [void][Windows.MessageBox]::Show('O Pilune exige Windows 11 de 64 bits.', 'CEBEP'); return }
    $warning = "Instalar o Pilune $global:PiluneVersion?`r`n`r`n- É um programa de terceiros (licença GPL-3.0), não é feito pela CEBEP.`r`n- Ele substitui a barra de tarefas e inicia junto com o Windows.`r`n- É um projeto novo e pode ter falhas.`r`n- O instalador não tem assinatura digital: o Windows ou o antivírus podem alertar.`r`n- Ele se atualiza sozinho pelo GitHub (dá para desligar nas configurações dele)."
    if ([Windows.MessageBox]::Show($warning, 'Confirmar instalação', 'YesNo', 'Warning') -ne 'Yes') { return }
    $global:IsBusy = $true
    $global:CancelOperation = $false
    $workDir = Join-Path $global:TempRoot ([guid]::NewGuid().ToString('N'))
    try {
        New-Item -ItemType Directory -Path $workDir -Force | Out-Null
        $setup = Join-Path $workDir 'Pilune-Setup.exe'
        Receive-File -Url $global:PiluneUrl -Destination $setup -DisplayName 'Pilune'
        if (-not (Test-Sha256 -Path $setup -Expected $global:PiluneSha)) { throw 'Falha de integridade SHA-256 (ou o antivírus removeu o arquivo). Nada foi instalado.' }
        # sem -Wait: ele esperaria também o Pilune, que pode abrir no fim da instalação
        $process = Start-Process -FilePath $setup -PassThru
        while (-not $process.HasExited) { Set-UiStatus 'Instalando o Pilune...' 100; Start-Sleep -Milliseconds 200 }
        if (-not (Get-PilunePath)) { throw 'A instalação não foi concluída. Verifique se foi cancelada ou bloqueada pelo antivírus.' }
    } catch {
        [void][Windows.MessageBox]::Show($_.Exception.Message, 'Falha na instalação', 'OK', 'Error')
    } finally {
        Remove-Item -LiteralPath $workDir -Recurse -Force -ErrorAction SilentlyContinue
        $global:IsBusy = $false
        Set-UiStatus 'Pronto.' 0
    }
    Show-Page 'windows'
}

function global:Uninstall-Pilune {
    # o nome da chave de desinstalação é procurado pelo nome exibido do programa
    $key = Get-ChildItem 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall' -ErrorAction SilentlyContinue |
        Where-Object { $_.GetValue('DisplayName') -like 'Pilune*' } | Select-Object -First 1 -ExpandProperty PSChildName
    if (-not $key) { $key = 'Pilune' }
    Uninstall-Tool 'Pilune' $key { Get-PilunePath }
}

function global:Restore-Taskbar {
    $exe = Get-PilunePath
    if (-not $exe) { return }
    try { Start-Process -FilePath $exe -ArgumentList '--restore' } catch { [void][Windows.MessageBox]::Show($_.Exception.Message, 'CEBEP', 'OK', 'Error') }
}

# ---- Topgrade (atualizador, GPL-3.0): zip oficial, versão fixa e SHA-256 conferido ----
# É um programa portátil de terminal: fica em uma pasta própria, sem instalador.
# Para trocar de versão, atualize as três linhas juntas.
$global:TopgradeVersion = '18.0.0'
$global:TopgradeUrl = 'https://github.com/topgrade-rs/topgrade/releases/download/v18.0.0/topgrade-v18.0.0-x86_64-pc-windows-msvc.zip'
$global:TopgradeSha = '05f047dcf655a21f3caaa7021202af7a8bf1306a8c8e97de0187be646a027973'
$global:TopgradeDir = Join-Path $env:LOCALAPPDATA 'CEBEP\Topgrade'

function global:Get-TopgradePath {
    $exe = Join-Path $global:TopgradeDir 'topgrade.exe'
    if (Test-Path -LiteralPath $exe -PathType Leaf) { $exe }
}

# abre em uma janela de terminal que continua aberta, para dar tempo de ler o resultado
function global:Start-Topgrade([switch]$DryRun) {
    $exe = Get-TopgradePath
    if (-not $exe) { return }
    if (-not $DryRun -and [Windows.MessageBox]::Show("Atualizar agora os programas deste PC com o Topgrade?`r`n`r`nPode demorar. Salve seu trabalho antes.", 'CEBEP', 'YesNo', 'Warning') -ne 'Yes') { return }
    $line = '/k ""' + $exe + '""'
    if ($DryRun) { $line = '/k ""' + $exe + '" --dry-run"' }
    try { Start-Process -FilePath cmd.exe -ArgumentList $line } catch { [void][Windows.MessageBox]::Show($_.Exception.Message, 'CEBEP', 'OK', 'Error') }
}

function global:Install-Topgrade {
    if ($global:IsBusy) { return }
    if (Get-TopgradePath) { Start-Topgrade; return }
    if (-not [Environment]::Is64BitOperatingSystem) { [void][Windows.MessageBox]::Show('O Topgrade exige Windows de 64 bits.', 'CEBEP'); return }
    $warning = "Instalar o Topgrade $global:TopgradeVersion (cerca de 5 MB)?`r`n`r`n- É um programa de terceiros (licença GPL-3.0), não é feito pela CEBEP.`r`n- Ele roda no terminal e, ao ser executado, atualiza vários programas do PC.`r`n- O Windows ou o antivírus podem alertar."
    if ([Windows.MessageBox]::Show($warning, 'Confirmar instalação', 'YesNo', 'Warning') -ne 'Yes') { return }
    $global:IsBusy = $true
    $global:CancelOperation = $false
    $workDir = Join-Path $global:TempRoot ([guid]::NewGuid().ToString('N'))
    try {
        New-Item -ItemType Directory -Path $workDir -Force | Out-Null
        $zip = Join-Path $workDir 'topgrade.zip'
        Receive-File -Url $global:TopgradeUrl -Destination $zip -DisplayName 'Topgrade'
        if (-not (Test-Sha256 -Path $zip -Expected $global:TopgradeSha)) { throw 'Falha de integridade SHA-256 (ou o antivírus removeu o arquivo). Nada foi instalado.' }
        Set-UiStatus 'Instalando o Topgrade...' 100
        Expand-Archive -LiteralPath $zip -DestinationPath $workDir -Force
        $found = Get-ChildItem -LiteralPath $workDir -Filter 'topgrade.exe' -Recurse | Select-Object -First 1
        if (-not $found) { throw 'O arquivo baixado não contém o topgrade.exe.' }
        New-Item -ItemType Directory -Path $global:TopgradeDir -Force | Out-Null
        Copy-Item -LiteralPath $found.FullName -Destination $global:TopgradeDir -Force
    } catch {
        [void][Windows.MessageBox]::Show($_.Exception.Message, 'Falha na instalação', 'OK', 'Error')
    } finally {
        Remove-Item -LiteralPath $workDir -Recurse -Force -ErrorAction SilentlyContinue
        $global:IsBusy = $false
        Set-UiStatus 'Pronto.' 0
    }
    Show-Page 'windows'
}

function global:Uninstall-Topgrade {
    if ($global:IsBusy) { return }
    if ([Windows.MessageBox]::Show('Desinstalar o Topgrade deste computador?', 'Confirmar desinstalação', 'YesNo', 'Warning') -ne 'Yes') { return }
    try { Remove-Item -LiteralPath (Join-Path $global:TopgradeDir 'topgrade.exe') -Force -ErrorAction Stop }
    catch { [void][Windows.MessageBox]::Show($_.Exception.Message, 'Falha ao desinstalar', 'OK', 'Error') }
    Show-Page 'windows'
}

# ---- Window Switcher (Alt+Tab, MIT): instalado pelo winget, que confere o SHA-256 ----
$global:SwitcherId = 'sigoden.WindowSwitcher'

function global:Get-SwitcherPath {
    $root = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages'
    Get-ChildItem -Path (Join-Path $root "$($global:SwitcherId)*") -Filter 'window-switcher.exe' -Recurse -ErrorAction SilentlyContinue |
        Select-Object -First 1 -ExpandProperty FullName
}

function global:Start-Switcher {
    $exe = Get-SwitcherPath
    if (-not $exe -or (Get-Process -Name 'window-switcher' -ErrorAction SilentlyContinue)) { return }
    try { Start-Process -FilePath $exe -WorkingDirectory (Split-Path $exe) } catch { [void][Windows.MessageBox]::Show($_.Exception.Message, 'CEBEP', 'OK', 'Error') }
}

function global:Install-Switcher {
    if ($global:IsBusy) { return }
    if (Get-SwitcherPath) { Start-Switcher; Set-UiStatus 'Window Switcher em execução.'; return }
    if (-not (Get-Command winget.exe -ErrorAction SilentlyContinue)) { [void][Windows.MessageBox]::Show('O winget não foi encontrado. Atualize o "Instalador de Aplicativo" pela Microsoft Store.', 'CEBEP'); return }
    $warning = "Instalar o Window Switcher?`r`n`r`n- É um programa de terceiros (licença MIT), não é feito pela CEBEP.`r`n- Ele substitui o Alt+Tab e adiciona o Alt+`` (janelas do mesmo programa).`r`n- O Windows ou o antivírus podem alertar."
    if ([Windows.MessageBox]::Show($warning, 'Confirmar instalação', 'YesNo', 'Warning') -ne 'Yes') { return }
    $global:IsBusy = $true
    try {
        $process = Start-Process -FilePath winget.exe -PassThru -ArgumentList "install --id $global:SwitcherId -e --source winget --accept-source-agreements --accept-package-agreements"
        while (-not $process.HasExited) { Set-UiStatus 'Instalando o Window Switcher...' 100; Start-Sleep -Milliseconds 200 }
        $exe = Get-SwitcherPath
        if (-not $exe) { throw 'A instalação não foi concluída. Verifique a internet ou se o antivírus bloqueou.' }
        # o Alt+Tab vem desligado de fábrica: liga sem apagar uma configuração que já exista
        $ini = Join-Path (Split-Path $exe) 'window-switcher.ini'
        if (-not (Test-Path -LiteralPath $ini)) { Set-Content -LiteralPath $ini -Encoding ASCII -Value '[switch-apps]', 'enable = yes' }
        Start-Switcher
    } catch {
        [void][Windows.MessageBox]::Show($_.Exception.Message, 'Falha na instalação', 'OK', 'Error')
    } finally {
        $global:IsBusy = $false
        Set-UiStatus 'Pronto.' 0
    }
    Show-Page 'windows'
}

function global:Uninstall-Switcher {
    if ($global:IsBusy) { return }
    if ([Windows.MessageBox]::Show("Desinstalar o Window Switcher deste computador?`r`n`r`nSe você ativou `"iniciar com o Windows`" no ícone dele, desative antes.", 'CEBEP', 'YesNo', 'Warning') -ne 'Yes') { return }
    $global:IsBusy = $true
    try {
        Get-Process -Name 'window-switcher' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction Stop
        # --force: a pasta tem o .ini criado aqui, e sem isso o winget se recusa a removê-la
        $process = Start-Process -FilePath winget.exe -PassThru -ArgumentList "uninstall --id $global:SwitcherId -e --force"
        while (-not $process.HasExited) { Set-UiStatus 'Desinstalando o Window Switcher...' 100; Start-Sleep -Milliseconds 200 }
        if (Get-SwitcherPath) { throw 'Não foi possível remover. Feche o Window Switcher e tente de novo.' }
    } catch {
        [void][Windows.MessageBox]::Show($_.Exception.Message, 'Falha ao desinstalar', 'OK', 'Error')
    } finally {
        $global:IsBusy = $false
        Set-UiStatus 'Pronto.' 0
    }
    Show-Page 'windows'
}

# ---- Faxina CEBEP: ajustes e remoção de apps do Windows, com cópia dos valores para desfazer ----
function global:Get-FaxinaItems {
    $cu = 'HKCU:\Software\Microsoft\Windows\CurrentVersion'
    $cdm = "$cu\ContentDeliveryManager"
    @(
        @{ T='Desligar o ID de publicidade'; R=@(,@("$cu\AdvertisingInfo", 'Enabled', 0)) }
        @{ T='Desligar dicas e sugestões do Windows'; R=@(@($cdm, 'SubscribedContent-338389Enabled', 0), @($cdm, 'SoftLandingEnabled', 0)) }
        @{ T='Impedir apps sugeridos no menu Iniciar'; R=@(@($cdm, 'SilentInstalledAppsEnabled', 0), @($cdm, 'SystemPaneSuggestionsEnabled', 0), @($cdm, 'SubscribedContent-338388Enabled', 0)) }
        @{ T='Desligar a gravação de jogos em segundo plano'; R=@(,@('HKCU:\System\GameConfigStore', 'GameDVR_Enabled', 0)) }
        @{ T='Mostrar as extensões dos arquivos'; R=@(,@("$cu\Explorer\Advanced", 'HideFileExt', 0)) }
        @{ T='Tirar a busca na web do menu Iniciar'; Admin=$true; R=@(,@('HKCU:\Software\Policies\Microsoft\Windows\Explorer', 'DisableSearchBoxSuggestions', 1)) }
        @{ T='Desligar os Widgets'; Admin=$true; R=@(,@('HKLM:\SOFTWARE\Policies\Microsoft\Dsh', 'AllowNewsAndInterests', 0)) }
    )
    $apps = [ordered]@{ 'Microsoft.Copilot'='Copilot'; 'Microsoft.BingNews'='Notícias'; 'Microsoft.BingWeather'='Clima'; 'Microsoft.MicrosoftSolitaireCollection'='Paciência'; 'Clipchamp.Clipchamp'='Clipchamp'; 'Microsoft.MicrosoftOfficeHub'='Hub do Microsoft 365'; 'Microsoft.WindowsFeedbackHub'='Hub de Comentários'; 'Microsoft.GetHelp'='Obter Ajuda' }
    foreach ($id in $apps.Keys) { if (Get-AppxPackage -Name $id) { @{ T="Remover o app $($apps[$id])"; App=$id } } }
}

function global:Invoke-Faxina($Items, [bool]$Undo) {
    $file = Join-Path $global:AppData 'faxina_backup.json'
    $backup = @{}
    if (Test-Path -LiteralPath $file) { (Get-Content -LiteralPath $file -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $backup[$_.Name] = $_.Value } }
    $done = 0; $failed = @()
    foreach ($item in $Items) {
        try {
            if ($item.App) {
                if ($Undo) { continue }
                Get-AppxPackage -Name $item.App | Remove-AppxPackage -ErrorAction Stop
            } else {
                foreach ($r in $item.R) {
                    $path, $name, $value = $r; $id = "$path|$name"
                    if ($Undo) {
                        if (-not $backup.ContainsKey($id)) { continue }
                        if ($null -eq $backup[$id]) { Remove-ItemProperty -LiteralPath $path -Name $name -ErrorAction SilentlyContinue }
                        else { New-ItemProperty -LiteralPath $path -Name $name -Value ([int]$backup[$id]) -PropertyType DWord -Force | Out-Null }
                        $backup.Remove($id)
                    } else {
                        if (-not (Test-Path -LiteralPath $path)) { New-Item -Path $path -Force | Out-Null }
                        if (-not $backup.ContainsKey($id)) { $backup[$id] = (Get-ItemProperty -LiteralPath $path -Name $name -ErrorAction SilentlyContinue).$name }
                        # grava a cópia antes de alterar
                        ConvertTo-Json $backup | Set-Content -LiteralPath $file -Encoding UTF8
                        New-ItemProperty -LiteralPath $path -Name $name -Value $value -PropertyType DWord -Force | Out-Null
                    }
                }
            }
            $done++
        } catch { $failed += $item.T }
    }
    ConvertTo-Json $backup | Set-Content -LiteralPath $file -Encoding UTF8
    $message = "$done item(ns) processado(s). Alguns só valem depois de sair da conta ou reiniciar."
    if ($failed) { $message += "`n`nNão foi possível:`n- " + ($failed -join "`n- ") }
    [void][Windows.MessageBox]::Show($message, 'Faxina CEBEP')
}

function global:Show-Faxina {
    if ($global:IsBusy) { return }
    $window = New-Object Windows.Window -Property @{ Title='Faxina CEBEP'; Width=520; SizeToContent='Height'; MaxHeight=680; WindowStartupLocation='CenterOwner'; Owner=$global:Win; Background='#171310' }
    $stack = New-Object Windows.Controls.StackPanel -Property @{ Margin=20 }
    $stack.Children.Add((New-Object Windows.Controls.TextBlock -Property @{ Text='Marque o que deseja. "Desfazer" restaura os ajustes; apps removidos voltam pela Microsoft Store.'; TextWrapping='Wrap'; Foreground='#E0A93F'; Margin='0,0,0,12' })) | Out-Null
    $boxes = foreach ($item in Get-FaxinaItems) {
        $blocked = $item.Admin -and -not $global:IsElevated
        $text = if ($blocked) { "$($item.T) (precisa do modo administrador)" } else { $item.T }
        $box = New-Object Windows.Controls.CheckBox -Property @{ Content=$text; Tag=$item; IsEnabled=(-not $blocked); Foreground='White'; Margin='0,4,0,4' }
        $stack.Children.Add($box) | Out-Null
        $box
    }
    $row = New-Object Windows.Controls.StackPanel -Property @{ Orientation='Horizontal'; Margin='0,16,0,0' }
    foreach ($undo in $false, $true) {
        $button = New-Object Windows.Controls.Button -Property @{ Content=$(if ($undo) { 'Desfazer marcados' } else { 'Aplicar marcados' }); Padding='14,8'; Margin='0,0,10,0' }
        $button.Add_Click({
            $items = @($boxes | Where-Object { $_.IsChecked } | ForEach-Object { $_.Tag })
            if (-not $items) { return }
            if (-not $undo -and [Windows.MessageBox]::Show("Aplicar $($items.Count) item(ns)?", 'Faxina CEBEP', 'YesNo', 'Question') -ne 'Yes') { return }
            Invoke-Faxina $items $undo
            $window.Close()
        }.GetNewClosure())
        $row.Children.Add($button) | Out-Null
    }
    $stack.Children.Add($row) | Out-Null
    $window.Content = New-Object Windows.Controls.ScrollViewer -Property @{ VerticalScrollBarVisibility='Auto'; Content=$stack }
    [void]$window.ShowDialog()
}

# ---- Faxina CEBEP: aba própria. Ajustes adaptados do Win11Debloat (c) Raphire, licença MIT ----
$global:FxData = @'
#DisableTelemetry|Privacidade e Anúncios|Desabilitar telemetria, rastreamento e anúncios direcionados|0|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo]
"Enabled"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Privacy]
"TailoredExperiencesWithDiagnosticDataEnabled"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy]
"HasAccepted"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Input\TIPC]
"Enabled"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\InputPersonalization]
"RestrictImplicitInkCollection"=dword:00000001
"RestrictImplicitTextCollection"=dword:00000001
[HKEY_CURRENT_USER\Software\Microsoft\InputPersonalization\TrainedDataStore]
"HarvestContacts"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Personalization\Settings]
"AcceptedPrivacyPolicy"=dword:00000000
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection]
"AllowTelemetry"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"Start_TrackProgs"=dword:00000000
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\System]
"PublishUserActivities"=dword:00000000
"UploadUserActivities"=dword:00000000
[HKEY_CURRENT_USER\SOFTWARE\Microsoft\Siuf\Rules]
"NumberOfSIUFInPeriod"=dword:00000000
"PeriodInNanoSeconds"=-
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\DataCollection]
"DoNotShowFeedbackNotifications"=dword:00000001
[HKEY_CURRENT_USER\Control Panel\International\User Profile]
"HttpAcceptLanguageOptOut"=dword:00000001
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\AppCompat]
"AITEnable"=dword:00000000
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Edge]
"PersonalizationReportingEnabled"=dword:00000000
"DiagnosticData"=dword:00000000
[HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Services\DiagTrack]
"Start"=dword:00000004
[HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Services\WerSvc]
"Start"=dword:00000004
#DisableSuggestions|Privacidade e Anúncios|Desabilitar dicas, truques e conteúdo sugerido em todo o Windows|0|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager]
"SubscribedContent-310093Enabled"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager]
"SubscribedContent-338388Enabled"=dword:00000000
"SystemPaneSuggestionsEnabled"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"Start_IrisRecommendations"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager]
"SubscribedContent-338389Enabled"=dword:00000000
"SoftLandingEnabled"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager]
"SubscribedContent-338393Enabled"=dword:00000000
"SubscribedContent-353694Enabled"=dword:00000000
"SubscribedContent-353696Enabled"=dword:00000000
"SubscribedContent-353698Enabled"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\SystemSettings\AccountNotifications]
"EnableAccountNotifications"=dword:00000000
[HKEY_CURRENT_USER\SOFTWARE\Microsoft\Windows\CurrentVersion\UserProfileEngagement]
"ScoobeSystemSettingEnabled"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"ShowSyncProviderNotifications"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager]
"SilentInstalledAppsEnabled"=dword:00000000
"PreInstalledAppsEnabled"=dword:00000000
"OemPreInstalledAppsEnabled"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.SystemToast.Suggested]
"Enabled"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Mobility]
"OptedIn"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"Start_AccountNotifications"=dword:00000000
[HKEY_CURRENT_USER\SOFTWARE\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.SystemToast.BackupReminder]
"Enabled"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\CDP]
"EnablePromotionalAppsForShare"=dword:00000000
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\CloudContent]
"DisableCopilotPinScreen"=dword:00000001
"DisableGetStarted"=dword:00000001
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Explorer]
"HideRecommendedPersonalizedSites"=dword:00000001
#DisableNotifications|Sistema|Desabilitar notificações do sistema e de apps do Windows|0|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\PushNotifications]
"ToastEnabled"=dword:00000000
#DisableLocationServices|Privacidade e Anúncios|Desabilitar serviços de localização do Windows e acesso dos apps à localização|0|999999
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors]
"DisableLocation"=dword:00000001
#DisableFindMyDevice|Privacidade e Anúncios|Desabilitar rastreamento de localização do Localizar Meu Dispositivo|0|999999
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\FindMyDevice]
"AllowFindMyDevice"=dword:00000000
#DisableLockscreenTips|Privacidade e Anúncios|Desabilitar dicas e truques na tela de bloqueio|0|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager]
"SubscribedContent-338387Enabled"=dword:00000000
"RotatingLockScreenOverlayEnabled"=dword:00000000
#EnableDesktopSpotlight|Aparência|Habilitar papel de parede e atalho do destaque do Windows na área de trabalho|0|999999
[HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\CloudContent]
"DisableSpotlightCollectionOnDesktop"=-
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel]
"{2cc5ca98-6485-489a-920e-b3e88a6ccce3}"=-
#DisableDesktopSpotlight|Aparência|Desabilitar papel de parede do destaque do Windows na área de trabalho|0|999999
[HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\CloudContent]
"DisableSpotlightCollectionOnDesktop"=dword:00000001
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel]
"{2cc5ca98-6485-489a-920e-b3e88a6ccce3}"=-
#HideDesktopSpotlightIcon|Aparência|Ocultar o atalho de área de trabalho 'Saiba mais sobre esta imagem'|0|999999
[HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\CloudContent]
"DisableSpotlightCollectionOnDesktop"=-
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel]
"{2cc5ca98-6485-489a-920e-b3e88a6ccce3}"=dword:00000001
#DisableEdgeAds|Navegadores|Desabilitar anúncios, sugestões e feed de notícias no Microsoft Edge|0|999999
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Edge]
"NewTabPageContentEnabled"=dword:00000000
"NewTabPageHideDefaultTopSites"=dword:00000001
"EdgeShoppingAssistantEnabled"=dword:00000000
"TabServicesEnabled"=dword:00000000
"AlternateErrorPagesEnabled"=dword:00000000
"UserFeedbackAllowed"=dword:00000000
"ShowRecommendationsEnabled"=dword:00000000
"WalletDonationEnabled"=dword:00000000
"HideFirstRunExperience"=dword:00000001
"ShowMicrosoftRewards"=dword:00000000
"DefaultBrowserSettingEnabled"=dword:00000000
"DefaultBrowserSettingsCampaignEnabled"=dword:00000000
"SpotlightExperiencesAndRecommendationsEnabled"=dword:00000000
"ShowAcrobatSubscriptionButton"=dword:00000000
"AddressBarTrendingSuggestEnabled"=dword:00000000
"ShowPDFDefaultRecommendationsEnabled"=dword:00000000
"MicrosoftEdgeInsiderPromotionEnabled"=dword:00000000
#DisableBackgroundApps|Sistema|Desabilitar a atividade em segundo plano de apps da Microsoft Store|0|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications]
"GlobalUserDisabled"=dword:00000001
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Search]
"BackgroundAppGlobalToggle"=dword:00000000
#DisableCopilot|IA|Desabilitar Microsoft Copilot|22621|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"ShowCopilotButton"=dword:00000000
[HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\WindowsCopilot]
"TurnOffWindowsCopilot"=dword:00000001
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot]
"TurnOffWindowsCopilot"=dword:00000001
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"CopilotPWAPin"=dword:00000000
"TaskbarCompanion"=dword:00000000
"ShowCopilotNudges"=dword:00000000
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked]
"{CB3B0003-8088-4EDE-8769-8B354AB2FF8C}"=""
#DisableOfficeCopilot|IA|Desabilitar Copilot no Word, Excel, PowerPoint e OneNote|0|999999
[HKEY_CURRENT_USER\Software\Microsoft\Office\16.0\Word\Options]
"EnableCopilot"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Office\16.0\Excel\Options]
"EnableCopilot"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Office\16.0\PowerPoint\Options]
"Enable Copilot in Settings"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Office\16.0\OneNote\Options\Copilot]
"CopilotEnabled"=dword:00000000
"CopilotNotebooksEnabled"=dword:00000000
"CopilotSkittleEnabled"=dword:00000000
#DisableRecall|IA|Desabilitar Windows Recall|22621|999999
[HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\WindowsAI]
"DisableAIDataAnalysis"=dword:00000001
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsAI]
"DisableAIDataAnalysis"=dword:00000001
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsAI]
"AllowRecallEnablement"=dword:00000000
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsAI]
"TurnOffSavingSnapshots"=dword:00000001
[HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\WindowsAI]
"DisableClickToDo"=dword:00000001
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsAI]
"DisableClickToDo"=dword:00000001
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"RecallPin"=dword:00000000
#DisableAISvcAutoStart|IA|Impedir que o serviço de IA inicie automaticamente|22621|999999
[HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Services\WSAIFabricSvc]
"Start"=dword:00000003
#DisableDVR|Jogos|Desabilitar gravação de tela/jogos do Xbox|0|999999
[HKEY_CURRENT_USER\System\GameConfigStore]
"GameDVR_Enabled"=dword:00000000
[HKEY_CURRENT_USER\SOFTWARE\Microsoft\Windows\CurrentVersion\GameDVR]
"AppCaptureEnabled"=dword:00000000
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\GameDVR]
"AllowGameDVR"=dword:00000000
#DisableGameBarIntegration|Jogos|Desabilitar integração do Game Bar|0|999999
[HKEY_CURRENT_USER\SOFTWARE\Microsoft\GameBar]
"UseNexusForGameBarEnabled"=dword:00000000
[HKEY_CLASSES_ROOT\ms-gamebar]
@="URL:ms-gamebar"
"URL Protocol"=""
"NoOpenWith"=""
[HKEY_CLASSES_ROOT\ms-gamebar\shell\open\command]
@="%SystemRoot%/System32/systray.exe"
[HKEY_CLASSES_ROOT\ms-gamebarservices]
@="URL:ms-gamebarservices"
"URL Protocol"=""
"NoOpenWith"=""
[HKEY_CLASSES_ROOT\ms-gamebarservices\shell\open\command]
@="%SystemRoot%/System32/systray.exe"
#DisableStartRecommended|Menu Iniciar|Ocultar seção de recomendações no Menu Iniciar|22621|999999
[HKEY_CURRENT_USER\SOFTWARE\Policies\Microsoft\Windows\Explorer]
"HideRecommendedSection"=dword:00000001
#DisableStartAllApps|Menu Iniciar|Ocultar seção 'Todos os Apps' no Menu Iniciar|26200|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer]
"NoStartMenuMorePrograms"=dword:00000001
#DisableStartPhoneLink|Menu Iniciar|Desabilitar integração do Vincular ao Celular no Menu Iniciar|22621|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Start\Companions\Microsoft.YourPhone_8wekyb3d8bbwe]
"IsEnabled"=dword:00000000
#HideStartUserInformation|Menu Iniciar|Ocultar seu nome e foto de perfil no Menu Iniciar|26200|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Start]
"HideUserInformation"=dword:00000001
#DisableBing|Pesquisa|Desabilitar pesquisa web do Bing e integração do Copilot na pesquisa|0|999999
[HKEY_CURRENT_USER\Software\Policies\Microsoft\Windows\Explorer]
"DisableSearchBoxSuggestions"=dword:00000001
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Windows Search]
"AllowCortana"=dword:00000000
"CortanaConsent"=dword:00000000
#DisableCloudSearch|Pesquisa|Desabilitar conteúdo da nuvem na pesquisa do Windows|16299|999999
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Windows Search]
"AllowCloudSearch"=dword:00000000
#DisableStoreSearchSuggestions|Pesquisa|Desabilitar sugestões de apps da Microsoft Store na pesquisa|22621|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\SearchSettings]
"IsStoreSuggestionsEnabled"=dword:00000000
#DisableStartWebView2|Pesquisa|Otimizar o uso de memória da pesquisa do Windows desabilitando o WebView2|22000|999999
[HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\FeatureManagement\Overrides\8\1694661260]
"EnabledState"=dword:00000001
#DisableSettings365Ads|Privacidade e Anúncios|Ocultar anúncios do Microsoft 365 Copilot na Página Inicial de Configurações|22000|999999
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\CloudContent]
"DisableConsumerAccountStateContent"=dword:00000001
#DisableSettingsHome|Outros|Ocultar página 'Inicial' de Configurações|22000|999999
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer]
"SettingsPageVisibility"="hide:home"
#DisableEdgeAI|Navegadores|Desabilitar funcionalidades de IA no Microsoft Edge|22621|999999
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Edge]
"CopilotCDPPageContext"=dword:00000000
"CopilotPageContext"=dword:00000000
"HubsSidebarEnabled"=dword:00000000
"Microsoft365CopilotChatIconEnabled"=dword:00000000
"EdgeEntraCopilotPageContext"=dword:00000000
"EdgeHistoryAISearchEnabled"=dword:00000000
"ComposeInlineEnabled"=dword:00000000
"GenAILocalFoundationalModelSettings"=dword:00000001
"NewTabPageBingChatEnabled"=dword:00000000
"BuiltInAIAPIsEnabled"=dword:00000000
"AIGenThemesEnabled"=dword:00000000
"ShareBrowsingHistoryWithCopilotSearchAllowed"=dword:00000000
"CopilotCoworkToolActionsEnabled"=dword:00000000
"CopilotAddressBarSuggestionsEnabled"=dword:00000000
"CopilotNewTabPageEnabled"=dword:00000000
"M365LinksAutoOpenCopilotEnabled"=dword:00000000
"RemixAvailability"=dword:00000000
"BlueprintGWAAvailability"=dword:00000000
#DisableChromeAI|Navegadores|Desabilitar funcionalidades de IA no Google Chrome|22621|999999
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Google]
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Google\Chrome]
"AIModeSettings"=dword:00000001
"AutofillPredictionSettings"=dword:00000002
"ChromeSuggestionsSettings"=dword:00000001
"CreateThemesSettings"=dword:00000002
"DevToolsGenAiSettings"=dword:00000002
"FindAndFillWithGeminiSettings"=dword:00000002
"GeminiSettings"=dword:00000001
"GeminiSparkSettings"=dword:00000001
"GenAILocalFoundationalModelSettings"=dword:00000001
"HelpMeWriteSettings"=dword:00000002
"HistorySearchSettings"=dword:00000002
"SearchContentSharingSettings"=dword:00000001
"SmartTabSharingSettings"=dword:00000001
"TabCompareSettings"=dword:00000002
"ThirdPartyAiChatSettings"=dword:00000001
"VoiceTypingSettings"=dword:00000002
#DisablePaintAI|IA|Desabilitar funcionalidades de IA no Paint|22621|999999
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint]
"DisableCocreator"=dword:00000001
"DisableGenerativeFill"=dword:00000001
"DisableImageCreator"=dword:00000001
"DisableGenerativeErase"=dword:00000001
"DisableRemoveBackground"=dword:00000001
#DisableNotepadAI|IA|Desabilitar funcionalidades de IA no Bloco de Notas|22621|999999
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\WindowsNotepad]
"DisableAIFeatures"=dword:00000001
#EnableDarkMode|Aparência|Habilitar tema escuro para o sistema e apps|0|999999
[HKEY_CURRENT_USER\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize]
"AppsUseLightTheme"=dword:00000000
"SystemUsesLightTheme"=dword:00000000
#RevertContextMenu|Sistema|Usar estilo clássico de menu de contexto do Windows 10|22000|999999
[HKEY_CURRENT_USER\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32]
@=""
[HKEY_CURRENT_USER\Software\Classes\CLSID\{51668040-5e31-4023-bbe3-149163bd80f1}\InprocServer32]
@=""
#DisableMouseAcceleration|Teclado e Mouse|Desabilitar Melhorar Precisão do Ponteiro (aceleração do mouse)|0|999999
[HKEY_CURRENT_USER\Control Panel\Mouse]
"MouseSpeed"="0"
"MouseThreshold1"="0"
"MouseThreshold2"="0"
#DisableWindowSnapping|Multitarefa|Desabilitar ajuste de janelas|0|999999
[HKEY_CURRENT_USER\Control Panel\Desktop]
"WindowArrangementActive"="0"
#DisableSnapAssist|Multitarefa|Desabilitar sugestões de apps ao ajustar janelas|22000|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"SnapAssist"=dword:00000000
#DisableSnapLayouts|Multitarefa|Ocultar painel de layouts de ajuste no topo da tela e no botão de maximizar|22000|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"EnableSnapBar"=dword:00000000
"EnableSnapAssistFlyout"=dword:00000000
#HideTabsInAltTab|Multitarefa|Ocultar abas de apps ao ajustar janelas ou pressionar Alt+Tab|22000|999999
[HKEY_CURRENT_USER\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"MultiTaskingAltTabFilter"=dword:00000003
#Show3TabsInAltTab|Multitarefa|Mostrar 3 abas de apps ao ajustar janelas ou pressionar Alt+Tab|22000|999999
[HKEY_CURRENT_USER\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"MultiTaskingAltTabFilter"=dword:00000002
#Show5TabsInAltTab|Multitarefa|Mostrar 5 abas de apps ao ajustar janelas ou pressionar Alt+Tab|22000|999999
[HKEY_CURRENT_USER\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"MultiTaskingAltTabFilter"=dword:00000001
#Show20TabsInAltTab|Multitarefa|Mostrar 20 abas de apps ao ajustar janelas ou pressionar Alt+Tab|22000|999999
[HKEY_CURRENT_USER\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"MultiTaskingAltTabFilter"=dword:00000000
#TaskbarAlignLeft|Barra de tarefas|Alinhar a barra de tarefas à esquerda|22000|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"TaskbarAl"=dword:00000000
#HideSearchTb|Barra de tarefas|Ocultar ícone de pesquisa da barra de tarefas|22000|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Search]
"SearchboxTaskbarMode"=dword:00000000
#ShowSearchIconTb|Barra de tarefas|Mostrar ícone de pesquisa na barra de tarefas|22000|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Search]
"SearchboxTaskbarMode"=dword:00000001
#ShowSearchLabelTb|Barra de tarefas|Mostrar ícone de pesquisa com rótulo na barra de tarefas|22000|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Search]
"SearchboxTaskbarMode"=dword:00000003
#ShowSearchBoxTb|Barra de tarefas|Mostrar caixa de pesquisa na barra de tarefas|22000|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Search]
"SearchboxTaskbarMode"=dword:00000002
#HideTaskview|Barra de tarefas|Ocultar botão 'Visualização de tarefas' na barra de tarefas|22000|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"ShowTaskViewButton"=dword:00000000
#HideChat|Barra de tarefas|Ocultar ícone do Chat (Reunir agora) na barra de tarefas|0|22621
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"TaskbarMn"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer]
"HideSCAMeetNow"=dword:00000001
#DisableStorageSense|Sistema|Desabilitar limpeza automática de disco do Sensor de Armazenamento|22000|999999
[HKEY_CURRENT_USER\SOFTWARE\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy]
"01"=dword:00000000
#DisableStartupDelay|Sistema|Desabilitar o atraso dos aplicativos de inicialização|0|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize]
"Startupdelayinmsec"=dword:00000000
"WaitForIdleState"=dword:00000000
#DisableEdgeStartup|Navegadores|Impedir que o Microsoft Edge inicie em segundo plano com o Windows|0|999999
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Edge]
"StartupBoostEnabled"=dword:00000000
"BackgroundModeEnabled"=dword:00000000
#DisableFastStartup|Sistema|Desabilitar inicialização rápida|0|999999
[HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\Power]
"HiberbootEnabled"=dword:00000000
#DisableLockScreen|Sistema|Desabilitar a tela de bloqueio|0|999999
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Personalization]
"NoLockScreen"=dword:00000001
#DisableBitlockerAutoEncryption|Sistema|Desabilitar criptografia automática de dispositivos do BitLocker|22000|999999
[HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\BitLocker]
"PreventDeviceEncryption"=dword:00000001
#DisableModernStandbyNetworking|Sistema|Desabilitar conectividade de rede do Modern Standby|22000|999999
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Power\PowerSettings\f15576e8-98b7-4186-b944-eafa664402d9]
"ACSettingIndex"=dword:00000000
"DCSettingIndex"=dword:00000000
#EnableEndTask|Barra de tarefas|Mostrar opção 'Finalizar tarefa' no menu de contexto da barra de tarefas|22631|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings]
"TaskbarEndTask"=dword:00000001
#EnableLastActiveClick|Barra de tarefas|Abrir a última janela ativa ao clicar em um app da barra de tarefas|22000|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"LastActiveClick"=dword:00000001
#CombineTaskbarAlways|Barra de tarefas|Sempre combinar botões da barra de tarefas e ocultar rótulos na tela principal|22000|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"TaskbarGlomLevel"=dword:00000000
#CombineMMTaskbarAlways|Barra de tarefas|Sempre combinar botões da barra de tarefas e ocultar rótulos em telas secundárias|22000|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"MMTaskbarGlomLevel"=dword:00000000
#CombineTaskbarWhenFull|Barra de tarefas|Combinar botões da barra de tarefas e ocultar rótulos quando a barra estiver cheia na tela principal|22000|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"TaskbarGlomLevel"=dword:00000001
#CombineMMTaskbarWhenFull|Barra de tarefas|Combinar botões da barra de tarefas e ocultar rótulos quando a barra estiver cheia em telas secundárias|22000|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"MMTaskbarGlomLevel"=dword:00000001
#CombineTaskbarNever|Barra de tarefas|Nunca combinar botões da barra de tarefas e mostrar rótulos na tela principal|22000|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"TaskbarGlomLevel"=dword:00000002
#CombineMMTaskbarNever|Barra de tarefas|Nunca combinar botões da barra de tarefas e mostrar rótulos em telas secundárias|22000|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"MMTaskbarGlomLevel"=dword:00000002
#MMTaskbarModeAll|Barra de tarefas|Mostrar ícones de apps em todas as barras de tarefas|22000|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"MMTaskbarMode"=dword:00000000
#MMTaskbarModeMainActive|Barra de tarefas|Mostrar ícones de apps na barra principal e na barra onde a janela está aberta|22000|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"MMTaskbarMode"=dword:00000001
#MMTaskbarModeActive|Barra de tarefas|Mostrar ícones de apps apenas na barra de tarefas onde a janela está aberta|22000|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"MMTaskbarMode"=dword:00000002
#ExplorerToHome|Explorador de Arquivos|Alterar o local padrão de abertura do Explorador de Arquivos para 'Início'|0|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"LaunchTo"=dword:00000002
#ExplorerToThisPC|Explorador de Arquivos|Alterar o local padrão de abertura do Explorador de Arquivos para 'Este Computador'|0|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"LaunchTo"=dword:00000001
#ExplorerToDownloads|Explorador de Arquivos|Alterar o local padrão de abertura do Explorador de Arquivos para 'Downloads'|0|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"LaunchTo"=dword:00000003
#ExplorerToOneDrive|Explorador de Arquivos|Alterar o local padrão de abertura do Explorador de Arquivos para 'OneDrive'|0|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"LaunchTo"=dword:00000004
#ShowKnownFileExt|Explorador de Arquivos|Mostrar extensões de arquivo para tipos de arquivo conhecidos|0|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"HideFileExt"=dword:00000000
#ShowHiddenFolders|Explorador de Arquivos|Mostrar arquivos, pastas e unidades ocultos|0|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"Hidden"=dword:00000001
#HideDupliDrive|Explorador de Arquivos|Ocultar entradas duplicadas de unidades removíveis|0|999999
[-HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Desktop\NameSpace\DelegateFolders\{F5FB2C77-0E2F-4A16-A381-3E560C68BC83}]
#HideHome|Explorador de Arquivos|Ocultar 'Início' do painel de navegação|22000|999999
[HKEY_CURRENT_USER\Software\Classes\CLSID\{f874310e-b6b7-47dc-bc84-b9e6b38f5903}]
@="CLSID_MSGraphHomeFolder"
"System.IsPinnedToNameSpaceTree"=dword:00000000
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced\NavPane\ShowHome]
"CheckedValue"=dword:00000001
"DefaultValue"=dword:00000000
"HKeyRoot"=dword:80000001
"Id"=dword:0000000d
"RegPath"="Software\\Classes\\CLSID\\{f874310e-b6b7-47dc-bc84-b9e6b38f5903}"
"Text"="Show Home"
"Type"="checkbox"
"UncheckedValue"=dword:00000000
"ValueName"="System.IsPinnedToNameSpaceTree"
#HideGallery|Explorador de Arquivos|Ocultar 'Galeria' do painel de navegação|22000|999999
[HKEY_CURRENT_USER\Software\Classes\CLSID\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}]
"System.IsPinnedToNameSpaceTree"=dword:00000000
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced\NavPane\ShowGallery]
"CheckedValue"=dword:00000001
"DefaultValue"=dword:00000000
"HKeyRoot"=dword:80000001
"Id"=dword:0000000d
"RegPath"="Software\\Classes\\CLSID\\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}"
"Text"="Show Gallery"
"Type"="checkbox"
"UncheckedValue"=dword:00000000
"ValueName"="System.IsPinnedToNameSpaceTree"
#DisableTransparency|Aparência|Desabilitar efeitos de transparência|0|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize]
"EnableTransparency"=dword:00000000
#DisableAnimations|Aparência|Desabilitar animações e efeitos visuais|0|999999
[HKEY_CURRENT_USER\Control Panel\Desktop]
"UserPreferencesMask"=hex:90,12,07,80,10,00,00,00
#DisableUpdateASAP|Atualização do Windows|Impedir que receba atualizações assim que estiverem disponíveis|0|999999
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings]
"IsContinuousInnovationOptedIn"=dword:00000000
#PreventUpdateAutoReboot|Atualização do Windows|Impedir reinicializações automáticas após atualizações enquanto conectado|0|999999
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU]
"NoAutoRebootWithLoggedOnUsers"=dword:00000001
"AUOptions"=dword:00000004
#DisableDriverUpdates|Atualização do Windows|Desativar atualizações de drivers pelo Windows Update|0|999999
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate]
"ExcludeWUDriversInQualityUpdate"=dword:00000001
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching]
"SearchOrderConfig"=dword:00000003
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\WindowsUpdate\UpdatePolicy\PolicyState]
"ExcludeWUDrivers"=dword:00000001
#DisableDeliveryOptimization|Atualização do Windows|Desabilitar compartilhamento de atualizações baixadas com outros PCs|0|999999
[HKEY_USERS\S-1-5-20\Software\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Settings]
"DownloadMode"=dword:00000000
#DisableDeviceAutoAppDownload|Atualização do Windows|Impedir a instalação automática de apps de dispositivos e fabricantes|0|999999
[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\Device Metadata]
"PreventDeviceMetadataFromNetwork"=dword:00000001
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Device Installer]
"DisableCoInstallers"=dword:00000001
[HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager]
"DisableWpbtExecution"=dword:00000001
#HideOnedrive|Explorador de Arquivos|Ocultar 'OneDrive' do painel de navegação|0|999999
[HKEY_CURRENT_USER\Software\Classes\CLSID\{018D5C66-4533-4307-9B53-224DE2ED1FE6}]
"System.IsPinnedToNameSpaceTree"=dword:00000000
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced\NavPane\ShowOneDrive]
"CheckedValue"=dword:00000001
"DefaultValue"=dword:00000000
"HKeyRoot"=dword:80000001
"Id"=dword:0000000d
"RegPath"="Software\\Classes\\CLSID\\{018D5C66-4533-4307-9B53-224DE2ED1FE6}"
"Text"="Show OneDrive"
"Type"="checkbox"
"UncheckedValue"=dword:00000000
"ValueName"="System.IsPinnedToNameSpaceTree"
#Hide3dObjects|Explorador de Arquivos|Ocultar pasta 'Objetos 3D' em 'Este Computador'|0|21999
[-HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\MyComputer\NameSpace\{0DB7E03F-FC29-4DC6-9020-FF41B59E513A}]
[-HKEY_LOCAL_MACHINE\SOFTWARE\Wow6432Node\Microsoft\Windows\CurrentVersion\Explorer\MyComputer\NameSpace\{0DB7E03F-FC29-4DC6-9020-FF41B59E513A}]
#HideMusic|Explorador de Arquivos|Ocultar pasta 'Músicas' em 'Este Computador'|0|21999
[-HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\MyComputer\NameSpace\{3dfdf296-dbec-4fb4-81d1-6a3438bcf4de}]
[-HKEY_LOCAL_MACHINE\SOFTWARE\Wow6432Node\Microsoft\Windows\CurrentVersion\Explorer\MyComputer\NameSpace\{3dfdf296-dbec-4fb4-81d1-6a3438bcf4de}]
#AddFoldersToThisPC|Explorador de Arquivos|Adicionar pastas comuns de volta à página 'Este Computador'|22000|999999
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\MyComputer\NameSpace\{B4BFCC3A-DB2C-424C-B029-7FE99A87C641}]
"HideIfEnabled"=-
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\MyComputer\NameSpace\{B4BFCC3A-DB2C-424C-B029-7FE99A87C641}]
"HiddenByDefault"=dword:00000000
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\MyComputer\NameSpace\{d3162b92-9365-467a-956b-92703aca08af}]
"HideIfEnabled"=-
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\MyComputer\NameSpace\{d3162b92-9365-467a-956b-92703aca08af}]
"HiddenByDefault"=dword:00000000
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\MyComputer\NameSpace\{088e3905-0323-4b02-9826-5d99428e115f}]
"HideIfEnabled"=-
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\MyComputer\NameSpace\{088e3905-0323-4b02-9826-5d99428e115f}]
"HiddenByDefault"=dword:00000000
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\MyComputer\NameSpace\{3dfdf296-dbec-4fb4-81d1-6a3438bcf4de}]
"HideIfEnabled"=-
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\MyComputer\NameSpace\{1CF1260C-4DD0-4ebb-811F-33C572699FDE}]
"HiddenByDefault"=dword:00000000
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\MyComputer\NameSpace\{3dfdf296-dbec-4fb4-81d1-6a3438bcf4de}]
"HiddenByDefault"=dword:00000000
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\MyComputer\NameSpace\{24ad3ad4-a569-4530-98e1-ab02f9417aa8}]
"HideIfEnabled"=-
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\MyComputer\NameSpace\{24ad3ad4-a569-4530-98e1-ab02f9417aa8}]
"HiddenByDefault"=dword:00000000
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\MyComputer\NameSpace\{f86fa3ab-70d2-4fc7-9c99-fcbf05467f3a}]
"HideIfEnabled"=-
[HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\MyComputer\NameSpace\{f86fa3ab-70d2-4fc7-9c99-fcbf05467f3a}]
"HiddenByDefault"=dword:00000000
#HideIncludeInLibrary|Explorador de Arquivos|Ocultar opção 'Incluir na biblioteca' no menu de contexto|0|21999
[-HKEY_CLASSES_ROOT\Folder\ShellEx\ContextMenuHandlers\Library Location]
[-HKEY_LOCAL_MACHINE\SOFTWARE\Classes\Folder\ShellEx\ContextMenuHandlers\Library Location]
#HideGiveAccessTo|Explorador de Arquivos|Ocultar opção 'Dar acesso a' no menu de contexto|0|21999
[-HKEY_CLASSES_ROOT\*\shellex\ContextMenuHandlers\Sharing]
[-HKEY_CLASSES_ROOT\Directory\Background\shellex\ContextMenuHandlers\Sharing]
[-HKEY_CLASSES_ROOT\Directory\shellex\ContextMenuHandlers\Sharing]
[-HKEY_CLASSES_ROOT\Drive\shellex\ContextMenuHandlers\Sharing]
[-HKEY_CLASSES_ROOT\LibraryFolder\background\shellex\ContextMenuHandlers\Sharing]
[-HKEY_CLASSES_ROOT\UserLibraryFolder\shellex\ContextMenuHandlers\Sharing]
#HideShare|Explorador de Arquivos|Ocultar opção 'Compartilhar' no menu de contexto|0|21999
[-HKEY_CLASSES_ROOT\*\shellex\ContextMenuHandlers\ModernSharing]
#DisableExplorerPreloading|Explorador de Arquivos|Desativar o pré-carregamento do Explorador de Arquivos|26100|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]
"ShouldPrelaunchFileExplorer"=dword:00000000
#DisableBraveBloat|Navegadores|Desabilitar bloat no navegador Brave (IA, Crypto, etc.)|0|999999
[HKEY_LOCAL_MACHINE\Software\Policies\BraveSoftware\Brave]
"BraveVPNDisabled"=dword:00000001
"BraveWalletDisabled"=dword:00000001
"BraveAIChatEnabled"=dword:00000000
"BraveRewardsDisabled"=dword:00000001
"BraveTalkDisabled"=dword:00000001
"BraveNewsDisabled"=dword:00000001
#ShowDriveLettersFirst|Explorador de Arquivos|Mostrar letras de unidade antes da etiqueta da unidade|0|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer]
"ShowDriveLettersFirst"=dword:00000004
#ShowDriveLettersLast|Explorador de Arquivos|Mostrar letras de unidade após a etiqueta da unidade|0|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer]
"ShowDriveLettersFirst"=dword:00000000
#ShowNetworkDriveLettersFirst|Explorador de Arquivos|Mostrar letras de unidade de rede antes da etiqueta da unidade|0|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer]
"ShowDriveLettersFirst"=dword:00000001
#HideDriveLetters|Explorador de Arquivos|Ocultar todas as letras de unidade|0|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer]
"ShowDriveLettersFirst"=dword:00000002
#StartAllAppsCategory|Menu Iniciar|Mostrar Todos os Apps em visualização por categoria (Padrão)|26200|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Start]
"AllAppsViewMode"=dword:00000000
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer]
"NoStartMenuMorePrograms"=-
#StartAllAppsGrid|Menu Iniciar|Mostrar Todos os Apps em visualização em grade|26200|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Start]
"AllAppsViewMode"=dword:00000001
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer]
"NoStartMenuMorePrograms"=-
#StartAllAppsList|Menu Iniciar|Mostrar Todos os Apps em visualização em lista|26200|999999
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Start]
"AllAppsViewMode"=dword:00000002
[HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer]
"NoStartMenuMorePrograms"=-
'@
$global:FxApps = 'Clipchamp.Clipchamp,Microsoft.3DBuilder,Microsoft.549981C3F5F10,Microsoft.BingFinance,Microsoft.BingFoodAndDrink,Microsoft.BingHealthAndFitness,Microsoft.BingNews,Microsoft.BingSports,Microsoft.BingTranslator,Microsoft.BingTravel,Microsoft.BingWeather,XP9CXNGPPJ97XX,Microsoft.Copilot,ARP\Machine\X86\Microsoft Copilot,Microsoft.Windows.AIHub,Microsoft.PCManager,Microsoft.MicrosoftPCManager,Microsoft.Getstarted,Microsoft.Messaging,Microsoft.Microsoft3DViewer,Microsoft.MicrosoftJournal,Microsoft.MicrosoftOfficeHub,Microsoft.MicrosoftPowerBIForWindows,Microsoft.MicrosoftSolitaireCollection,Microsoft.MicrosoftStickyNotes,Microsoft.MixedReality.Portal,Microsoft.NetworkSpeedTest,Microsoft.Office.OneNote,Microsoft.Office.Sway,Microsoft.OneConnect,Microsoft.Print3D,Microsoft.PowerAutomateDesktop,Microsoft.SkypeApp,Microsoft.Todos,Microsoft.Windows.DevHome,Microsoft.WindowsAlarms,Microsoft.WindowsFeedbackHub,Microsoft.WindowsMaps,Microsoft.WindowsSoundRecorder,Microsoft.XboxApp,Microsoft.ZuneVideo,MicrosoftCorporationII.MicrosoftFamily,MicrosoftCorporationII.QuickAssist,MicrosoftTeams,MSTeams,ACGMediaPlayer,ActiproSoftwareLLC,AdobeSystemsIncorporated.AdobePhotoshopExpress,Amazon.com.Amazon,AmazonVideo.PrimeVideo,Asphalt8Airborne,Asphalt8AirborneWP,AutodeskSketchBook,CaesarsSlotsFreeCasino,COOKINGFEVER,CyberLinkMediaSuiteEssentials,DisneyMagicKingdoms,Disney.37853FC22B2CE,DrawboardPDF,Duolingo-LearnLanguagesforFree,FACEBOOK.FACEBOOK,FarmVille2CountryEscape,Flipboard,HiddenCity,HiddenCityMysteryofShadows,HULULLC.HULUPLUS,iHeartRadio,Facebook.Instagram,Facebook.InstagramBeta,king.com.BubbleWitch3Saga,king.com.CandyCrushSaga,king.com.CandyCrushSodaSaga,LinkedInforWindows,MarchofEmpires,4DF9E0F8.Netflix,NYTCrossword,OneCalendar,PandoraMediaInc,PhototasticCollage,PicsArt-PhotoStudio,PolarrPhotoEditorAcademicEdition,flaregamesGmbH.RoyalRevolt,flaregamesGmbH.RoyalRevolt2,Sidia.LiveWallpaper,SlingTV,SpotifyAB.SpotifyMusic,BytedancePte.Ltd.TikTok,TuneInRadio,WinZipUniversal,Microsoft.People,Microsoft.windowscommunicationsapps' -split ','

function global:Get-FxItems {
    $build = [Environment]::OSVersion.Version.Build; $item = $null
    $all = foreach ($line in ($global:FxData -split '\r?\n')) {
        if ($line.StartsWith('#')) {
            if ($item) { $item }
            $p = $line.Substring(1).Split('|')
            $item = [pscustomobject]@{ Cat=$p[1]; Label=$p[2]; Min=[int]$p[3]; Max=[int]$p[4]; Reg=(New-Object Collections.ArrayList) }
        } elseif ($item) { [void]$item.Reg.Add($line) }
    }
    @($all) + $item | Where-Object { $build -ge $_.Min -and $build -le $_.Max }
}

# monta um .reg que devolve os valores atuais; é gravado antes de qualquer mudança
function global:Get-FxUndo($Lines, $Dir) {
    $key = $null
    foreach ($l in $Lines) {
        if ($l -match '^\[(-?)(.+)\]$') {
            $key = $Matches[2]; $gone = $Matches[1]
            if (Test-Path -LiteralPath "Registry::$key") {
                if ($gone) { $tmp = Join-Path $Dir 'key.tmp'; & reg.exe export $key $tmp /y | Out-Null; Get-Content -LiteralPath $tmp | Select-Object -Skip 1 }
                else { "[$key]" }
            } elseif (-not $gone) { "[$key]" }
        } elseif ($key -and $l -match '^(@|"((?:[^"\\]|\\.)*)")=') {
            $token = $Matches[1]; $name = if ($token -eq '@') { '' } else { $Matches[2] -replace '\\(.)', '$1' }
            $k = Get-Item -LiteralPath "Registry::$key" -ErrorAction SilentlyContinue
            if (-not $k -or $k.GetValueNames() -notcontains $name) { "$token=-"; continue }
            $v = $k.GetValue($name, $null, 'DoNotExpandEnvironmentNames')
            switch ("$($k.GetValueKind($name))") {
                'DWord'  { '{0}=dword:{1:x8}' -f $token, $v }
                'String' { '{0}="{1}"' -f $token, ($v -replace '\\', '\\' -replace '"', '\"') }
                'Binary' { '{0}=hex:{1}' -f $token, (($v | ForEach-Object { $_.ToString('x2') }) -join ',') }
                'QWord'  { '{0}=hex(b):{1}' -f $token, (([BitConverter]::GetBytes([long]$v) | ForEach-Object { $_.ToString('x2') }) -join ',') }
                default  { $t = if ("$($k.GetValueKind($name))" -eq 'MultiString') { 7 } else { 2 }
                           $s = if ($t -eq 7) { ($v -join [char]0) + [char]0 + [char]0 } else { "$v" + [char]0 }
                           '{0}=hex({1}):{2}' -f $token, $t, (([Text.Encoding]::Unicode.GetBytes($s) | ForEach-Object { $_.ToString('x2') }) -join ',') }
            }
        }
    }
}

function global:Import-FxReg($File) {
    $p = Start-Process reg.exe -ArgumentList "import `"$File`"" -Verb RunAs -Wait -PassThru
    if ($p.ExitCode -ne 0) { throw 'O Windows recusou parte das alterações.' }
}

function global:Invoke-FxApply {
    $items = @($global:FxBoxes | Where-Object { $_.IsChecked -and $_.Tag.Reg } | ForEach-Object { $_.Tag })
    $apps = @($global:FxBoxes | Where-Object { $_.IsChecked -and $_.Tag.App } | ForEach-Object { $_.Tag.App })
    if (-not ($items.Count + $apps.Count)) { Set-UiStatus 'Marque ao menos um item.'; return }
    if ([Windows.MessageBox]::Show("Aplicar $($items.Count) ajuste(s) e remover $($apps.Count) app(s)?`r`n`r`nAjustes podem ser desfeitos. Apps removidos só voltam pela Microsoft Store.", 'Faxina CEBEP', 'YesNo', 'Warning') -ne 'Yes') { return }
    try {
        $dir = Join-Path $global:AppData 'faxina'; New-Item -ItemType Directory $dir -Force | Out-Null
        if ($items.Count) {
            $head = 'Windows Registry Editor Version 5.00'
            $lines = @($items | ForEach-Object { $_.Reg })
            $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
            Set-Content (Join-Path $dir "desfazer-$stamp.reg") (@($head) + @(Get-FxUndo $lines $dir)) -Encoding Unicode
            $apply = Join-Path $dir 'aplicar.reg'
            Set-Content $apply (@($head) + $lines) -Encoding Unicode
            Import-FxReg $apply
        }
        foreach ($a in $apps) { Get-AppxPackage -Name $a | Remove-AppxPackage -ErrorAction Stop }
        [void][Windows.MessageBox]::Show('Faxina concluída. Reinicie o PC para aplicar tudo.', 'Faxina CEBEP')
    } catch { [void][Windows.MessageBox]::Show($_.Exception.Message, 'Faxina CEBEP', 'OK', 'Error') }
    Show-Page 'faxina'
}

function global:Invoke-FxUndo {
    $last = Get-ChildItem (Join-Path $global:AppData 'faxina') -Filter 'desfazer-*.reg' -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -Last 1
    if (-not $last) { Set-UiStatus 'Não há faxina para desfazer.'; return }
    if ([Windows.MessageBox]::Show('Desfazer os ajustes da última faxina?', 'Faxina CEBEP', 'YesNo', 'Question') -ne 'Yes') { return }
    try { Import-FxReg $last.FullName; Remove-Item -LiteralPath $last.FullName; Set-UiStatus 'Ajustes desfeitos. Reinicie o PC.' }
    catch { [void][Windows.MessageBox]::Show($_.Exception.Message, 'Faxina CEBEP', 'OK', 'Error') }
}

function global:Add-FxGroup($Title, $Entries) {
    $card = New-Object Windows.Controls.Border -Property @{ CornerRadius='14'; Padding='18,14'; Margin='0,0,14,14'; Width=390; BorderThickness='1'; VerticalAlignment='Top'; Background=(Col '#CC17110D'); BorderBrush=(Col '#40E2B45C') }
    $stack = New-Object Windows.Controls.StackPanel; $card.Child = $stack
    [void](New-Text $stack $Title 17 (Col '#E2B45C') '0,0,0,8')
    foreach ($e in $Entries) {
        $box = New-Object Windows.Controls.CheckBox -Property @{ Tag=$e; Margin='0,4'; Foreground=(Col '#F5EFE6'); Cursor='Hand' }
        $box.Content = New-Object Windows.Controls.TextBlock -Property @{ Text=$e.Label; TextWrapping='Wrap'; MaxWidth=320 }
        [void]$stack.Children.Add($box); [void]$global:FxBoxes.Add($box)
    }
    $card.Add_MouseEnter({ param($s) $s.BorderBrush = (Col '#E2B45C'); $s.Effect = New-Object Windows.Media.Effects.DropShadowEffect -Property @{ Color=[Windows.Media.Colors]::Goldenrod; BlurRadius=22; ShadowDepth=0; Opacity=0.45 } })
    $card.Add_MouseLeave({ param($s) $s.BorderBrush = (Col '#40E2B45C'); $s.Effect = $null })
    [void]$global:FxWrap.Children.Add($card)
}

function global:Show-FaxinaPage {
    $global:FxBoxes = New-Object Collections.ArrayList
    $hero = New-Object Windows.Controls.Border -Property @{ CornerRadius='18'; Padding='26,20'; Margin='0,0,0,14' }
    $hero.Background = New-Object Windows.Media.LinearGradientBrush ([Windows.Media.ColorConverter]::ConvertFromString('#B3132B')), ([Windows.Media.ColorConverter]::ConvertFromString('#2A0A0E')), 20
    $h = New-Object Windows.Controls.StackPanel; $hero.Child = $h
    [void](New-Text $h '★ FAXINA CEBEP' 30 (Col '#FFE3A6') '0')
    [void](New-Text $h 'Deixe o Windows do seu jeito: menos anúncios, menos rastreio, menos peso.' 14 (Col '#F5EFE6') '0,4,0,12')
    $bar = New-Object Windows.Controls.WrapPanel; [void]$h.Children.Add($bar)
    [void](New-Btn $bar 'Privacidade' { foreach ($b in $global:FxBoxes) { if ($b.Tag.Cat -match 'Priv') { $b.IsChecked = $true } } })
    [void](New-Btn $bar 'Sem IA' { foreach ($b in $global:FxBoxes) { if ($b.Tag.Cat -match '^(IA|AI|Intelig)') { $b.IsChecked = $true } } })
    [void](New-Btn $bar 'Limpar seleção' { foreach ($b in $global:FxBoxes) { $b.IsChecked = $false } })
    [void](New-Btn $bar 'Aplicar marcados' { Invoke-FxApply })
    [void](New-Btn $bar 'Desfazer última' { Invoke-FxUndo })
    [void]$global:Body.Children.Add($hero)
    $global:FxWrap = New-Object Windows.Controls.WrapPanel; [void]$global:Body.Children.Add($global:FxWrap)
    Get-FxItems | Group-Object Cat | ForEach-Object { Add-FxGroup $_.Name $_.Group }
    $found = @(Get-AppxPackage | Where-Object { $global:FxApps -contains $_.Name } | Sort-Object Name | ForEach-Object { [pscustomobject]@{ Cat='Apps'; Label=($_.Name -replace '^[^.]+\.', ''); App=$_.Name } })
    if ($found.Count) { Add-FxGroup 'Apps para remover' $found }
    Start-Anim $global:FxWrap ([Windows.UIElement]::OpacityProperty) 0 1 0.5
}

function global:Show-WindowsView {
    $wrap = New-Wrap
    $items = @(
        @('Visual C++ x64', 'Para programas de 64 bits.', 'https://aka.ms/vc14/vc_redist.x64.exe'),
        @('Visual C++ x86', 'Para programas de 32 bits.', 'https://aka.ms/vc14/vc_redist.x86.exe'),
        @('.NET Desktop Runtime 10', 'Para aplicativos .NET 10.', 'https://dotnet.microsoft.com/pt-br/download/dotnet/10.0'),
        @('WebView2', 'Componente web usado por vários apps.', 'https://developer.microsoft.com/pt-br/microsoft-edge/webview2/'),
        @('DirectX (June 2010)', 'Bibliotecas para jogos antigos.', 'https://www.microsoft.com/en-us/download/details.aspx?id=35'))
    foreach ($i in $items) {
        $url = $i[2]
        [void](New-Tile $wrap $i[0] 'Link oficial' $i[1] @(@{T='Baixar'; A={ Show-OpenUrl $url }.GetNewClosure()}))
    }
    if (Get-RustyFilesPath) {
        $state = 'Instalado'
        $buttons = @(
            @{T='Desinstalar'; A={ Uninstall-Tool 'RustyFiles' 'rustyfiles' { Get-RustyFilesPath } }},
            @{T='Abrir'; A={ Install-RustyFiles }})
    } else {
        $state = 'Terceiros, licença MIT'
        $buttons = @(@{T='Instalar'; A={ Install-RustyFiles }})
    }
    $buttons += @{T='Código-fonte'; A={ Show-OpenUrl 'https://github.com/gelenmedya/rustyfiles' }}
    [void](New-Tile $wrap 'RustyFiles' $state 'Gerenciador de arquivos rápido, com abas e dois painéis.' $buttons)
    if (Get-BugioPath) {
        $state = 'Instalado'
        $buttons = @(
            @{T='Desinstalar'; A={ Uninstall-Tool 'Bugio' 'Bugio' { Get-BugioPath } }},
            @{T='Abrir'; A={ Install-Bugio }})
    } else {
        $state = 'Terceiros, código fechado'
        $buttons = @(@{T='Instalar'; A={ Install-Bugio }})
    }
    $buttons += @{T='Site oficial'; A={ Show-OpenUrl 'https://macaquinho.pages.dev/bugio' }}
    [void](New-Tile $wrap 'Bugio' $state 'Ilha no topo da tela com agentes de IA, ditado e lembretes.' $buttons)
    if (Get-ArgusPath) {
        $state = 'Instalado'
        $buttons = @(
            @{T='Desinstalar'; A={ Uninstall-Tool 'Argus' 'Argus' { Get-ArgusPath } }},
            @{T='Abrir'; A={ Install-Argus }})
    } else {
        $state = 'Terceiros, código aberto (AGPL)'
        $buttons = @(@{T='Instalar'; A={ Install-Argus }})
    }
    $buttons += @{T='Site oficial'; A={ Show-OpenUrl 'https://argustask.com/en/' }}
    [void](New-Tile $wrap 'Argus' $state 'Gerenciador de tarefas moderno, com histórico de uso.' $buttons)
    if (Get-PilunePath) {
        $state = 'Instalado'
        $buttons = @(
            @{T='Desinstalar'; A={ Uninstall-Pilune }},
            @{T='Abrir'; A={ Install-Pilune }},
            @{T='Restaurar barra'; A={ Restore-Taskbar }})
    } else {
        $state = 'Terceiros, código aberto (GPL)'
        $buttons = @(@{T='Instalar'; A={ Install-Pilune }})
    }
    $buttons += @{T='Código-fonte'; A={ Show-OpenUrl 'https://github.com/JunnDung/pilune' }}
    [void](New-Tile $wrap 'Pilune' $state 'Barra de tarefas personalizável para Windows 11, feita em Rust.' $buttons)
    if (Get-TopgradePath) {
        $state = 'Instalado'
        $buttons = @(
            @{T='Desinstalar'; A={ Uninstall-Topgrade }},
            @{T='Abrir'; A={ Install-Topgrade }},
            @{T='Simular'; A={ Start-Topgrade -DryRun }})
    } else {
        $state = 'Terceiros, código aberto (GPL)'
        $buttons = @(@{T='Instalar'; A={ Install-Topgrade }})
    }
    $buttons += @{T='Código-fonte'; A={ Show-OpenUrl 'https://github.com/topgrade-rs/topgrade' }}
    [void](New-Tile $wrap 'Topgrade' $state 'Atualiza vários programas de uma vez, pelo terminal.' $buttons)
    if (Get-SwitcherPath) {
        $state = 'Instalado'
        $buttons = @(
            @{T='Desinstalar'; A={ Uninstall-Switcher }},
            @{T='Abrir'; A={ Install-Switcher }})
    } else {
        $state = 'Terceiros, código aberto (MIT)'
        $buttons = @(@{T='Instalar'; A={ Install-Switcher }})
    }
    $buttons += @{T='Código-fonte'; A={ Show-OpenUrl 'https://github.com/sigoden/window-switcher' }}
    [void](New-Tile $wrap 'Window Switcher' $state 'Alt+Tab alternativo feito em Rust, leve, para Windows x64.' $buttons)
    [void](New-Tile $wrap 'Faxina CEBEP' 'Feito pelo CEBEP' 'Desliga anúncios e sugestões do Windows e remove apps que você não usa.' @(
        @{T='Abrir'; A={ Show-Page 'faxina' }}))
}

function global:Show-CleanupView {
    $wrap = New-Wrap
    foreach ($item in Get-CleanupTargets) {
        $path = $item.Path; $warn = $item.Warning
        $stack = New-Tile $wrap $item.Title $path $item.Desc
        $size = New-Text $stack 'Tamanho ainda não analisado' 22 (Col '#E2B45C') '0,8,0,0'
        [void](New-Btn $stack 'Analisar' { $size.Text = Format-Bytes (Get-FolderSizeSafe -Path $path) }.GetNewClosure())
        [void](New-Btn $stack 'Limpar' {
            if ([Windows.MessageBox]::Show("$path`r`n`r`n$warn`r`n`r`nSerão liberados até $(Format-Bytes (Get-FolderSizeSafe -Path $path)).`r`nApagar o conteúdo?", 'Confirmar limpeza', 'YesNo', 'Warning') -ne 'Yes') { return }
            [int64]$files = 0; [int64]$bytes = 0; [int64]$skipped = 0
            Clear-FolderContentsSafe -Path $path -DeletedFiles ([ref]$files) -DeletedBytes ([ref]$bytes) -Skipped ([ref]$skipped)
            $size.Text = "Liberado: $(Format-Bytes $bytes)"
            Set-UiStatus "Removidos: $files. Ignorados ou em uso: $skipped."
        }.GetNewClosure() (Col '#B3132B'))
    }
}

# ---- Ajustes da placa de rede (roda como administrador, em um processo separado) ----
$global:NetScript = @'
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework
$key = 'HKLM:\SOFTWARE\CEBEP\Rede'
$off = '*LsoV2IPv4', '*LsoV2IPv6', '*EEE', 'EEE', 'AdvancedEEE', 'EnableGreenEthernet', 'GigaLite', 'PowerSavingMode'
$report = @()
function Wait-Link($Name) {
    foreach ($i in 1..30) { Start-Sleep 1; $n = Get-NetAdapter -Name $Name; if ($n.Status -eq 'Up') { return $n } }
}
try {
    if (-not (Test-Path $key)) { New-Item $key -Force | Out-Null }
    $adapters = @(Get-NetAdapter -Physical | Where-Object { $_.MediaType -eq '802.3' -and $_.Status -ne 'Disabled' -and ($mode -eq 'undo' -or $_.Status -eq 'Up') })
    if (-not $adapters) { throw 'Nenhuma placa de rede a cabo conectada. Estes ajustes não valem para Wi-Fi.' }
    foreach ($a in $adapters) {
        $props = @(Get-NetAdapterAdvancedProperty -Name $a.Name)
        $changed = 0; $speed = $null
        if ($mode -eq 'undo') {
            foreach ($p in $props) {
                $id = "$($a.InterfaceGuid)|$($p.RegistryKeyword)".Replace('*', '_')
                $old = (Get-ItemProperty $key).$id
                if ($null -eq $old) { continue }
                $p | Set-NetAdapterAdvancedProperty -RegistryValue $old -NoRestart
                Remove-ItemProperty $key -Name $id; $changed++
            }
        } else {
            foreach ($p in $props) {
                $word = $p.RegistryKeyword; $value = $null
                if ($off -contains $word) { if (@($p.ValidRegistryValues) -contains '0') { $value = '0' } }
                elseif ($word -eq '*SpeedDuplex') {
                    $best = 0; $labels = @($p.ValidDisplayValues); $codes = @($p.ValidRegistryValues)
                    for ($i = 0; $i -lt $labels.Count; $i++) {
                        if ($labels[$i] -match 'full|complet' -and $labels[$i] -match '([\d.,]+)\s*([GM])') {
                            $rate = [double]::Parse($Matches[1].Replace(',', '.'), [Globalization.CultureInfo]::InvariantCulture)
                            if ($Matches[2] -eq 'G') { $rate *= 1000 }
                            if ($rate -gt $best) { $best = $rate; $value = $codes[$i] }
                        }
                    }
                }
                $now = "$(@($p.RegistryValue)[0])"
                if ($null -eq $value -or $now -eq "$value") { continue }
                $id = "$($a.InterfaceGuid)|$word".Replace('*', '_')
                if ($null -eq (Get-ItemProperty $key).$id) { New-ItemProperty $key -Name $id -Value $now | Out-Null }
                $p | Set-NetAdapterAdvancedProperty -RegistryValue $value -NoRestart
                $changed++
                if ($word -eq '*SpeedDuplex') { $speed = @{ prop = $p; old = $now; id = $id } }
            }
        }
        if ($changed) {
            Restart-NetAdapter -Name $a.Name
            $link = Wait-Link $a.Name
            # se a velocidade fixa derrubar ou reduzir o link, volta ao que era
            if ($speed -and (-not $link -or $link.Speed -lt $a.Speed)) {
                $speed.prop | Set-NetAdapterAdvancedProperty -RegistryValue $speed.old -NoRestart
                Remove-ItemProperty $key -Name $speed.id
                Restart-NetAdapter -Name $a.Name
                [void](Wait-Link $a.Name)
                $changed--; $report += "$($a.Name): a velocidade fixa não funcionou no seu cabo ou roteador e foi desfeita."
            }
        }
        $report += "$($a.Name): $changed ajuste(s) $(if ($mode -eq 'undo') { 'restaurado(s)' } else { 'aplicado(s)' })."
    }
} catch { $report += "Erro: $($_.Exception.Message)" }
[void][Windows.MessageBox]::Show(($report -join "`n"), 'CEBEP | Internet')
'@
function global:Set-NetTuning([string]$Mode) {
    $code = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes("`$mode = '$Mode'`n" + $global:NetScript))
    try {
        Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -ArgumentList "-NoProfile -EncodedCommand $code"
        Set-UiStatus 'Ajustando a rede. A internet cai por alguns segundos; aguarde o aviso.'
    } catch { Set-UiStatus 'Permissão de administrador não concedida. Nada foi alterado.' }
}
# ---- Otimização em abas ----
$global:OptTab = 'Sistema'
function global:Show-OptimizeView {
    $bar = New-Object Windows.Controls.Border; $bar.BorderBrush = (Col '#B3132B'); $bar.BorderThickness = '0,0,0,2'; $bar.Margin = '0,0,16,16'
    $tabs = New-Object Windows.Controls.WrapPanel; $bar.Child = $tabs; [void]$global:Body.Children.Add($bar)
    foreach ($name in 'Sistema', 'Internet', 'Energia', 'Disco e reparo') {
        $tab = New-Object Windows.Controls.Border; $tab.CornerRadius = '10,10,0,0'; $tab.Padding = '20,9'; $tab.Margin = '0,0,4,0'; $tab.Cursor = 'Hand'
        $tab.Background = if ($name -eq $global:OptTab) { (Col '#B3132B') } else { (Col '#3A171D') }
        $label = New-Object Windows.Controls.TextBlock; $label.Text = Tr $name; $label.Foreground = '#F5EFE6'; $tab.Child = $label
        $tab.Add_MouseLeftButtonUp({ $global:OptTab = $name; Show-Page 'optimize' }.GetNewClosure())
        [void]$tabs.Children.Add($tab)
    }
    $wrap = New-Wrap
    $open = { param($Title, $Uri) [void](New-Tile $wrap $Title 'Configurações do Windows' '' @(@{T='Abrir'; A={ Start-Process $Uri }.GetNewClosure()})) }
    switch ($global:OptTab) {
        'Sistema' {
            & $open 'Modo de Jogo' 'ms-settings:gaming-gamemode'
            & $open 'Gráficos' 'ms-settings:display-advancedgraphics'
            & $open 'Apps de inicialização' 'ms-settings:startupapps'
            & $open 'Windows Update' 'ms-settings:windowsupdate'
        }
        'Internet' {
            [void](New-Tile $wrap 'Otimizar rede a cabo' 'Administrador e reversível' "Desativa LSO v2 (IPv4 e IPv6), Ethernet com eficiência de energia, Ethernet Verde, Gigabit Lite e o modo de economia, e fixa a maior velocidade Full Duplex da placa. Reduz atrasos causados por economia de energia; o ganho varia em cada PC. A internet cai por alguns segundos." @(
                @{T='Otimizar agora'; A={ Set-NetTuning 'apply' }}, @{T='Restaurar'; A={ Set-NetTuning 'undo' }}) 760)
        }
        'Energia' {
            & $open 'Energia' 'ms-settings:powersleep'
            [void](New-Tile $wrap 'Plano de energia' 'Reversível' 'Alto desempenho aumenta consumo e calor.' @(
                @{T='Alto desempenho'; A={ powercfg.exe /setactive SCHEME_MIN; if ($LASTEXITCODE) { Set-UiStatus 'Plano indisponível neste PC.' } else { Set-UiStatus 'Alto desempenho ativado.' } }},
                @{T='Equilibrado'; A={ powercfg.exe /setactive SCHEME_BALANCED; if ($LASTEXITCODE) { Set-UiStatus 'Não foi possível restaurar.' } else { Set-UiStatus 'Plano equilibrado ativado.' } }}))
        }
        'Disco e reparo' {
            & $open 'Armazenamento' 'ms-settings:storagesense'
            [void](New-Tile $wrap 'Reparar o Windows' 'Administrador' 'SFC verifica arquivos; DISM repara a imagem.' @(
                @{T='SFC'; A={ Start-ElevatedTool -Exe 'cmd.exe' -Arguments '/k sfc /scannow' -Description 'Verificação SFC' }},
                @{T='DISM'; A={ Start-ElevatedTool -Exe 'cmd.exe' -Arguments '/k DISM /Online /Cleanup-Image /RestoreHealth' -Description 'Reparo DISM' }}))
            [void](New-Tile $wrap 'Otimizar unidades' 'Administrador' 'TRIM em SSD e desfragmentação quando aplicável.' @(@{T='Otimizar'; A={ Start-ElevatedTool -Exe 'defrag.exe' -Arguments '/C /O /U /V' -Description 'Otimização de unidades' }}))
        }
    }
}

function global:Show-Page {
    param([string]$Page)
    if ($global:IsBusy) { return }
    $global:Body.Children.Clear(); $global:Gauges = $null
    foreach ($b in $global:Nav.Children) { $b.Background = if ($b.Tag -eq $Page) { (Col '#B3132B') } else { (Col '#00000000') } }
    switch ($Page) {
        'home' { Show-HomeView }
        'runtimes' { Show-RuntimesView }
        'windows' { Show-WindowsView }
        'cleanup' { Show-CleanupView }
        'faxina' { Show-FaxinaPage }
        'optimize' { Show-OptimizeView }
    }
}

foreach ($n in @(@('home','Início',0xE80F), @('runtimes','Runtimes',0xE896), @('windows','Essenciais',0xE71D), @('cleanup','Limpeza',0xE74D), @('faxina','Faxina CEBEP',0xE735), @('optimize','Otimização',0xE713), @('monitor','Monitor',0xE9D9), @('games','Jogos',0xE7FC), @('tools','Ferramentas',0xE90F))) {
    $key = $n[0]
    $row = New-Object Windows.Controls.StackPanel; $row.Orientation = 'Horizontal'
    $icon = New-Text $row ([string][char]$n[2]) 18 (Col '#E2B45C') '0,0,12,0'; $icon.FontFamily = 'Segoe MDL2 Assets'
    [void](New-Text $row $n[1] 15 (Col '#F5EFE6') '0')
    $turn = New-Object Windows.Media.RotateTransform; $icon.RenderTransform = $turn; $icon.RenderTransformOrigin = '0.5,0.5'
    $b = New-Btn $global:Nav ' ' { Show-Page $key }.GetNewClosure()
    $b.Content = $row; $b.Tag = $key; $b.Margin = '0,0,0,6'; $b.HorizontalContentAlignment = 'Left'
    $b.Add_MouseEnter({ Start-Anim $turn ([Windows.Media.RotateTransform]::AngleProperty) 0 360 0.6 }.GetNewClosure())
}

New-Item -ItemType Directory $global:AppData -Force | Out-Null
$global:LogFile = Join-Path $global:AppData 'historico.log'
$global:Hist = @{ cpu = @(); mem = @() }; $global:Net = $null; $global:Mon = $null

# 20: histórico
$global:BaseStatus = ${function:Set-UiStatus}
function global:Set-UiStatus {
    param([string]$Text, [int]$Percent = -1)
    if ($Text -match '^(Removidos|Instalação concluída|Restaurados|Alto desempenho|Plano equilibrado|Ponto|Lixeira)') {
        Add-Content -LiteralPath $global:LogFile -Encoding UTF8 -Value "$(Get-Date -Format 'dd/MM/yyyy HH:mm')  $Text $global:LogNote"
        $global:LogNote = ''
    }
    & $global:BaseStatus $Text $Percent
}
$global:BaseInstall = ${function:Install-Package}
function global:Install-Package { param($Package) $global:LogNote = $Package.Title; & $global:BaseInstall $Package }

# 19: ponto de restauração opcional
$global:BaseElevated = ${function:Start-ElevatedTool}
function global:Start-ElevatedTool {
    param($Exe, $Arguments, $Description)
    if ($Exe -eq 'cmd.exe' -and [Windows.MessageBox]::Show('Criar um ponto de restauração antes? (opcional)', 'CEBEP', 'YesNo') -eq 'Yes') { New-RestorePoint }
    & $global:BaseElevated $Exe $Arguments $Description
}
function global:New-RestorePoint {
    try {
        $p = Start-Process powershell.exe -Verb RunAs -Wait -PassThru -ArgumentList "-NoProfile -Command `"try { Checkpoint-Computer -Description 'CEBEP' -RestorePointType MODIFY_SETTINGS -ErrorAction Stop -WarningAction Stop } catch { `$_; pause; exit 1 }`""
        if ($p.ExitCode -eq 0) { Set-UiStatus 'Ponto de restauração criado.' } else { Set-UiStatus 'O ponto de restauração não foi criado.' }
    } catch { Set-UiStatus 'Criação do ponto cancelada.' }
}

# 3 e 4: caches de navegadores, lixeira e análise total
$global:BaseTargets = ${function:Get-CleanupTargets}
function global:Get-CleanupTargets {
    @(& $global:BaseTargets)
    foreach ($b in @(@('Cache do Chrome', 'Google\Chrome'), @('Cache do Edge', 'Microsoft\Edge'))) {
        @{ Title = $b[0]; Path = (Join-Path $env:LOCALAPPDATA "$($b[1])\User Data\Default\Cache"); Desc = 'Cache do perfil principal. Feche o navegador antes.'; Warning = 'Os sites serão baixados novamente quando visitados.' }
    }
}
function global:Get-RecycleSize { $sum = 0; foreach ($i in (New-Object -ComObject Shell.Application).NameSpace(10).Items()) { $sum += $i.Size }; [int64]$sum }
$global:BaseClean = ${function:Show-CleanupView}
function global:Show-CleanupView {
    $top = New-Wrap
    $stack = New-Tile $top 'Analisar tudo' 'Total que pode ser liberado' '' @() 760
    $total = New-Text $stack 'Ainda não analisado' 30 (Col '#E2B45C')
    [void](New-Btn $stack 'Analisar tudo' {
        [int64]$sum = Get-RecycleSize
        foreach ($t in Get-CleanupTargets) { Set-UiStatus "Analisando $($t.Title)..."; $sum += Get-FolderSizeSafe -Path $t.Path }
        Start-Count $total $sum; Set-UiStatus 'Análise concluída.'
    }.GetNewClosure() (Col '#B3132B'))
    [void](New-Btn $stack 'Esvaziar Lixeira' {
        if ([Windows.MessageBox]::Show("Apagar definitivamente os itens da Lixeira ($(Format-Bytes (Get-RecycleSize)))?", 'CEBEP', 'YesNo', 'Warning') -eq 'Yes') {
            try { Clear-RecycleBin -Force -ErrorAction Stop; Set-UiStatus 'Lixeira esvaziada.' } catch { Set-UiStatus $_.Exception.Message }
        }
    })
    & $global:BaseClean
}

# 5 a 10: monitor
function global:Update-Goals {
    $cpu = 0; $mem = 0
    try { $cpu = [double]$global:Cpu.NextValue() } catch {}
    try { $m = New-Object Microsoft.VisualBasic.Devices.ComputerInfo; $mem = 100 - 100 * $m.AvailablePhysicalMemory / $m.TotalPhysicalMemory } catch {}
    $global:Hist.cpu = @($global:Hist.cpu + $cpu | Select-Object -Last 100)
    $global:Hist.mem = @($global:Hist.mem + $mem | Select-Object -Last 100)
    if ($global:Gauges) {
        $global:Gauges[0].Goal = $cpu; $global:Gauges[1].Goal = $mem
        try { $d = New-Object IO.DriveInfo($env:SystemDrive); $global:Gauges[2].Goal = 100 - 100 * $d.AvailableFreeSpace / $d.TotalSize } catch {}
    }
    [int64]$down = 0; [int64]$up = 0
    try { foreach ($n in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
        if ($n.OperationalStatus -eq 'Up' -and $n.NetworkInterfaceType -ne 'Loopback') { $s = $n.GetIPv4Statistics(); $down += $s.BytesReceived; $up += $s.BytesSent }
    } } catch {}
    $now = Get-Date
    $global:Net = @{ At = $now; Down = $down; Up = $up }
}
# 11 a 14: jogos
function global:Restore-Backups {
    try {
        $target = Test-SafeTarget -Path $global:TargetPath
        $root = Join-Path $target '.cebep-backups'
        if (-not (Test-Path -LiteralPath $root)) { Set-UiStatus 'Não há backups na pasta escolhida.'; return }
        if ([Windows.MessageBox]::Show("Restaurar os arquivos originais em:`n$target`n`nFeche o jogo antes.", 'CEBEP', 'YesNo', 'Warning') -ne 'Yes') { return }
        $done = @{}
        foreach ($dir in Get-ChildItem -LiteralPath $root -Directory | Sort-Object Name) {
            foreach ($f in Get-ChildItem -LiteralPath $dir.FullName -Recurse -File) {
                $rel = $f.FullName.Substring($dir.FullName.Length + 1)
                if ($done[$rel]) { continue }
                $dest = Join-Path $target $rel
                Assert-NoReparsePoint -Path $dest -Boundary $target
                Copy-Item -LiteralPath $f.FullName -Destination $dest -Force; $done[$rel] = $true
            }
        }
        Set-UiStatus "Restaurados: $($done.Count) arquivo(s) em $target"
    } catch { Set-UiStatus $_.Exception.Message }
}
# 2, 15, 19, 20: ferramentas
function global:Find-Duplicates {
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    if ($dlg.ShowDialog() -ne 'OK') { return }
    $global:IsBusy = $true
    try {
        Set-UiStatus 'Listando arquivos acima de 1 MB...'
        $same = Get-ChildItem -LiteralPath $dlg.SelectedPath -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Length -gt 1MB } | Group-Object Length | Where-Object Count -gt 1
        $found = @(foreach ($g in $same) {
            Set-UiStatus "Comparando $($g.Group[0].Name)..."
            $g.Group | ForEach-Object { try { [pscustomobject]@{ File = $_; Hash = (Get-FileHash -LiteralPath $_.FullName).Hash } } catch {} } | Group-Object Hash | Where-Object Count -gt 1
        })
        $wrap = New-Wrap
        foreach ($d in $found | Sort-Object { $_.Group[0].File.Length } -Descending | Select-Object -First 30) {
            $first = $d.Group[0].File.FullName
            [void](New-Tile $wrap "$($d.Count) cópias de $(Format-Bytes $d.Group[0].File.Length)" '' (($d.Group.File.FullName) -join "`n") @(@{T='Mostrar na pasta'; A={ Start-Process explorer.exe "/select,`"$first`"" }.GetNewClosure()}))
        }
        Set-UiStatus "Grupos de duplicados: $($found.Count). Nada foi apagado."
    } finally { $global:IsBusy = $false }
}
function global:Show-ToolsView {
    $wrap = New-Wrap
    [void](New-Tile $wrap 'Arquivos duplicados' 'Só mostra, não apaga' 'Escolha uma pasta para comparar.' @(@{T='Escolher pasta'; A={ Find-Duplicates }}))
    [void](New-Tile $wrap 'Tema de cores' 'Vale na hora' '' @(foreach ($name in $global:Themes) { @{T=$name; A={ Set-Theme $name }.GetNewClosure()} }))
    [void](New-Tile $wrap 'Ponto de restauração' 'Opcional, pede administrador' 'Requer a Proteção do Sistema ativada.' @(@{T='Criar ponto'; A={ New-RestorePoint }}))
    $log = 'Nada registrado ainda.'
    if (Test-Path -LiteralPath $global:LogFile) { $log = (Get-Content -LiteralPath $global:LogFile -Encoding UTF8 -Tail 25) -join "`n" }
    [void](New-Tile $wrap 'Histórico' 'Últimas ações' $log @() 760)
}

$global:BasePage = ${function:Show-Page}
function global:Show-Page {
    param([string]$Page)
    if ($global:IsBusy) { return }
    $global:Mon = $null; $global:Page = $Page
    & $global:BasePage $Page
    switch ($Page) { 'monitor' { Show-MonitorView } 'games' { Show-GamesView } 'tools' { Show-ToolsView } }
}

# 17: busca
$global:Search = $Win.FindName('Search')
$global:Search.Add_TextChanged({
    $q = $global:Search.Text.Trim()
    if (-not $q) { Show-Page $global:Page; return }
    if ($global:IsBusy) { return }
    $global:Body.Children.Clear(); $global:Gauges = $null; $global:Mon = $null
    $wrap = New-Wrap
    $index = @{ home='discos espaço placas de vídeo'; runtimes='runtimes dlss fsr xess dll instalar'; windows='visual c++ .net webview directx'; cleanup='limpeza lixeira cache chrome edge temp'; optimize='otimização energia sfc dism reparar modo de jogo'; monitor='monitor temperatura memória processador rede saúde ssd ficha programas'; games='jogos steam epic restaurar backup drivers versões'; tools='duplicados tema cores restauração histórico' }
    foreach ($entry in $index.GetEnumerator()) {
        if ($entry.Value.IndexOf($q, [StringComparison]::CurrentCultureIgnoreCase) -ge 0) {
            $key = $entry.Key
            [void](New-Tile $wrap $entry.Value '' '' @(@{T='Abrir'; A={ Show-Page $key }.GetNewClosure()}))
        }
    }
})

# 18: bandeja
$global:Tray = New-Object System.Windows.Forms.NotifyIcon
$global:Tray.Icon = New-Object System.Drawing.Icon((Join-Path $PSScriptRoot 'assets\icon.ico')); $global:Tray.Text = 'CEBEP'; $global:Tray.Visible = $true
$global:OpenWin = { $global:Win.Show(); $global:Win.WindowState = 'Normal'; [void]$global:Win.Activate() }
$menu = New-Object System.Windows.Forms.ContextMenuStrip
[void]$menu.Items.Add('Abrir', $null, $global:OpenWin)
[void]$menu.Items.Add('Limpeza', $null, { & $global:OpenWin; Show-Page 'cleanup' })
[void]$menu.Items.Add('Monitor', $null, { & $global:OpenWin; Show-Page 'monitor' })
[void]$menu.Items.Add('Sair', $null, { $global:Win.Close() })
$global:Tray.ContextMenuStrip = $menu; $global:Tray.Add_DoubleClick($global:OpenWin)

$global:Root = $Win.Content
$global:Toasts = New-Object Windows.Controls.StackPanel
$global:Toasts.HorizontalAlignment = 'Right'; $global:Toasts.VerticalAlignment = 'Bottom'; $global:Toasts.Margin = '0,0,24,52'
[void]$global:Root.Children.Add($global:Toasts)

# 53/54: avisos no canto, com cor de estado
function global:Show-Toast([string]$Text, [string]$Color = '#2E9E5B') {
    $box = New-Object Windows.Controls.Border
    $box.Background = '#F2101010'; $box.BorderBrush = $Color; $box.BorderThickness = '5,0,0,0'; $box.Padding = '14,10'; $box.Margin = '0,8,0,0'; $box.MaxWidth = 380
    $t = New-Object Windows.Controls.TextBlock; $t.Text = $Text; $t.Foreground = '#FFFFFF'; $t.TextWrapping = 'Wrap'; $box.Child = $t
    [void]$global:Toasts.Children.Add($box)
    $timer = New-Object Windows.Threading.DispatcherTimer; $timer.Interval = [TimeSpan]::FromSeconds(5)
    $timer.Add_Tick({ $timer.Stop(); $global:Toasts.Children.Remove($box) }.GetNewClosure()); $timer.Start()
}
$global:Status6 = ${function:Set-UiStatus}
function global:Set-UiStatus {
    param([string]$Text, [int]$Percent = -1)
    & $global:Status6 $Text $Percent
    if ($Text -match 'não |cancelad|indisponível') { Show-Toast $Text '#E5484D' }
    elseif ($Text -match 'concluíd|Removidos|Restaurados|ativado|criado|copiada|Salva|salvo') { Show-Toast $Text }
}

# 35 e 41: títulos de impacto e botão com efeito de carimbo
$global:Text6 = ${function:New-Text}
function global:New-Text {
    param($Parent, [string]$Text, [int]$Size = 14, [string]$Color = '#F5EFE6', [string]$Margin = '0,0,0,6')
    $t = & $global:Text6 $Parent $Text $Size $Color $Margin
    if ($Size -ge 20) { $t.FontFamily = 'Impact, Bahnschrift' }
    return $t
}
function global:Add-Stamp($Button) {
    $scale = New-Object Windows.Media.ScaleTransform
    $Button.RenderTransform = $scale; $Button.RenderTransformOrigin = '0.5,0.5'
    $Button.Add_PreviewMouseDown({
        Start-Anim $scale ([Windows.Media.ScaleTransform]::ScaleXProperty) 0.86 1 0.3
        Start-Anim $scale ([Windows.Media.ScaleTransform]::ScaleYProperty) 0.86 1 0.3
    }.GetNewClosure())
}
$global:Btn6 = ${function:New-Btn}
function global:New-Btn {
    param($Parent, [string]$Text, [scriptblock]$Action, [string]$Color)
    $b = & $global:Btn6 @PSBoundParameters
    Add-Stamp $b; return $b
}

# 46 e 55: menu recolhível e dicas
foreach ($b in $global:Nav.Children) { Add-Stamp $b; $b.ToolTip = $b.Content.Children[1].Text }
$global:Side = $global:Nav.Parent
$toggle = & $global:Btn6 $global:Side ([string][char]0x2630) {
    $border = $global:Side.Parent.Parent
    $show = if ($border.Width -lt 100) { 'Visible' } else { 'Collapsed' }
    $border.Width = if ($show -eq 'Visible') { 196 } else { 96 }
    foreach ($child in $global:Side.Children) { if ($child -ne $global:Nav -and $child.Tag -ne 'toggle') { $child.Visibility = $show } }
    foreach ($b in $global:Nav.Children) { $b.Content.Children[1].Visibility = $show }
}
$toggle.Tag = 'toggle'; $global:Side.Children.Remove($toggle); $global:Side.Children.Insert(0, $toggle)

# 34 e 42: raios girando e fundo que reage ao mouse
$sky = $Win.FindName('Sky')
$geo = ''
foreach ($deg in 0..17) {
    $a = $deg * [Math]::PI / 9; $z = $a + 0.17
    $geo += "M0,0 L$([int](1400*[Math]::Cos($a))),$([int](1400*[Math]::Sin($a))) L$([int](1400*[Math]::Cos($z))),$([int](1400*[Math]::Sin($z))) Z "
}
$rays = New-Object Windows.Shapes.Path; $rays.Data = [Windows.Media.Geometry]::Parse($geo); $rays.Fill = (Col '#B3132B'); $rays.Opacity = 0.09
[Windows.Controls.Canvas]::SetLeft($rays, 900); [Windows.Controls.Canvas]::SetTop($rays, 200)
$turn = New-Object Windows.Media.RotateTransform; $rays.RenderTransform = $turn; [void]$sky.Children.Add($rays)
Start-Anim $turn ([Windows.Media.RotateTransform]::AngleProperty) 0 360 120 -Loop
$global:Drift = New-Object Windows.Media.TranslateTransform; $sky.RenderTransform = $global:Drift
$Win.Add_MouseMove({ param($s, $e) if ($global:Motion) { $p = $e.GetPosition($global:Win); $global:Drift.X = $p.X / -40; $global:Drift.Y = $p.Y / -40 } })

# 38: transição entre páginas
$global:Slide = New-Object Windows.Media.TranslateTransform; $global:Body.RenderTransform = $global:Slide
$global:Page6 = ${function:Show-Page}
function global:Show-Page {
    param([string]$Page)
    if ($global:IsBusy) { return }
    & $global:Page6 $Page
    Start-Anim $global:Slide ([Windows.Media.TranslateTransform]::XProperty) 60 0 0.4
}

# 20: painel flutuante, liga/desliga e troca de monitor na hora
$global:Hud = New-Object Windows.Window
$global:Hud.WindowStyle = 'None'; $global:Hud.AllowsTransparency = $true; $global:Hud.Background = '#CC000000'
$global:Hud.Topmost = $true; $global:Hud.ShowInTaskbar = $false; $global:Hud.ShowActivated = $false; $global:Hud.SizeToContent = 'WidthAndHeight'
$global:HudText = New-Object Windows.Controls.TextBlock; $global:HudText.Foreground = '#FFFFFF'; $global:HudText.FontSize = 15; $global:HudText.Margin = '12,8'
$global:HudText.Text = 'CEBEP'; $global:Hud.Content = $global:HudText
$global:Hud.Add_MouseLeftButtonDown({ $global:Hud.DragMove() })
function global:Move-Hud($Screen) {
    $scale = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds.Width / [Windows.SystemParameters]::PrimaryScreenWidth
    $global:Hud.Left = $Screen.WorkingArea.Left / $scale + 16; $global:Hud.Top = $Screen.WorkingArea.Top / $scale + 16
    $global:Hud.Show()
}

# 19: alertas e atualização do painel
$global:Goals6 = ${function:Update-Goals}
function global:Update-Goals {
    & $global:Goals6
    $gpu = ''; $temp = 0
    if ($global:Hud.IsVisible -or (++$global:GpuTick % 20 -eq 0)) {
        try { $f = (@(& nvidia-smi.exe --query-gpu=temperature.gpu,utilization.gpu --format=csv,noheader,nounits)[0]) -split ', '; $temp = [int]$f[0]; $gpu = "`nGPU $($f[1])%  $temp °C" } catch {}
    }
    $global:HudText.Text = ('CPU {0:N0}%  RAM {1:N0}%' -f $global:Hist.cpu[-1], $global:Hist.mem[-1]) + $gpu
    if ($temp -ge 85 -and -not $global:Warned.gpu) { Show-Toast "GPU quente: $temp °C" '#F5A524'; $global:Warned.gpu = $true }
    if (-not $global:Warned.disk) {
        try { $d = New-Object IO.DriveInfo($env:SystemDrive); if ($d.AvailableFreeSpace -lt 0.1 * $d.TotalSize) { Show-Toast 'Disco do sistema com menos de 10% livre.' '#F5A524' } } catch {}
        $global:Warned.disk = $true
    }
}
$global:Warned = @{}

# 11, 17, 22, 23, 25
function global:Find-Large {
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    if ($dlg.ShowDialog() -ne 'OK') { return }
    Set-UiStatus 'Procurando arquivos grandes e antigos...'
    $old = (Get-Date).AddDays(-180)
    $found = @(Get-ChildItem -LiteralPath $dlg.SelectedPath -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Length -gt 500MB -and $_.LastWriteTime -lt $old } | Sort-Object Length -Descending | Select-Object -First 30)
    $wrap = New-Wrap
    foreach ($f in $found) {
        $full = $f.FullName
        [void](New-Tile $wrap $f.Name (Format-Bytes $f.Length) $full @(@{T='Mostrar na pasta'; A={ Start-Process explorer.exe "/select,`"$full`"" }.GetNewClosure()}))
    }
    Set-UiStatus "Busca concluída: $($found.Count) arquivo(s). Nada foi apagado."
}
function global:Set-GameMode([bool]$On) {
    $file = Join-Path $global:AppData 'plano.txt'
    if ($On) {
        if (-not (Test-Path $file) -and "$(powercfg.exe /getactivescheme)" -match '[0-9a-f-]{36}') { Set-Content $file $Matches[0] }
        powercfg.exe /setactive SCHEME_MIN
        if ($LASTEXITCODE) { Set-UiStatus 'Alto desempenho indisponível neste PC.' } else { Set-UiStatus 'Modo jogo ativado.' }
    } elseif (Test-Path $file) { powercfg.exe /setactive (Get-Content $file); Remove-Item $file; Set-UiStatus 'Plano anterior: restauração concluída.' }
}
$global:Tools6 = ${function:Show-ToolsView}
function global:Show-ToolsView {
    $wrap = New-Wrap
    [void](New-Tile $wrap 'Painel flutuante' 'Arraste para reposicionar' 'Não aparece sobre jogos em tela cheia exclusiva.' @(
        @(@{T='Desligar'; A={ $global:Hud.Hide() }})
        $n = 0
        foreach ($screen in [System.Windows.Forms.Screen]::AllScreens) { $n++; @{T="Ligar no monitor $n"; A={ Move-Hud $screen }.GetNewClosure()} }))
    [void](New-Tile $wrap 'Modo jogo' 'Um clique, reversível' 'Usa o plano de alto desempenho.' @(@{T='Ativar'; A={ Set-GameMode $true }}, @{T='Desfazer'; A={ Set-GameMode $false }}))
    [void](New-Tile $wrap 'Arquivos grandes e antigos' '500 MB ou mais, sem mudança há 6 meses' 'Só mostra, não apaga.' @(@{T='Escolher pasta'; A={ Find-Large }}))
    [void](New-Tile $wrap 'Velocidade do disco' 'Administrador' 'Teste do Windows (WinSAT) no disco do sistema.' @(@{T='Testar'; A={ & $global:BaseElevated 'cmd.exe' "/k winsat disk -drive $($env:SystemDrive[0])" 'Teste de disco' }}))
    [void](New-Tile $wrap 'Drivers com problema' '' 'Lista dispositivos com erro no Windows.' @(@{T='Verificar'; A={
        $bad = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -ne 0 } | ForEach-Object { "$($_.Name) (código $($_.ConfigManagerErrorCode))" })
        [void][Windows.MessageBox]::Show($(if ($bad.Count) { $bad -join "`n" } else { 'Nenhum dispositivo com erro.' }), 'Drivers') }}))
    [void](New-Tile $wrap 'Instalar programas' 'Via winget (usa internet)' '' @(foreach ($app in @(@('Steam','Valve.Steam'), @('Discord','Discord.Discord'), @('7-Zip','7zip.7zip'), @('VLC','VideoLAN.VLC'), @('OBS','OBSProject.OBSStudio'))) {
        $id = $app[1]
        @{T=$app[0]; A={ Start-Process cmd.exe "/k winget install --id $id -e" }.GetNewClosure()} }))
    & $global:Tools6
}
$Win.Add_Closed({ $global:Hud.Close() })

# 32: abertura com a estrela se montando
if ($global:Motion) {
    $splash = New-Object Windows.Controls.Grid; $splash.Background = (Col '#14080B')
    $stack = New-Object Windows.Controls.StackPanel; $stack.VerticalAlignment = 'Center'; $stack.HorizontalAlignment = 'Center'; [void]$splash.Children.Add($stack)
    $star = & $global:Text6 $stack ([string][char]0x2605) 180 (Col '#E2B45C') '0'; $star.HorizontalAlignment = 'Center'
    [void](New-Text $stack 'CEBEP URSS STORE' 40)
    $zoom = New-Object Windows.Media.ScaleTransform; $spin = New-Object Windows.Media.RotateTransform
    $group = New-Object Windows.Media.TransformGroup; $group.Children.Add($zoom); $group.Children.Add($spin)
    $star.RenderTransform = $group; $star.RenderTransformOrigin = '0.5,0.54'
    [void]$global:Root.Children.Add($splash)
    Start-Anim $zoom ([Windows.Media.ScaleTransform]::ScaleXProperty) 0 1 1.1
    Start-Anim $zoom ([Windows.Media.ScaleTransform]::ScaleYProperty) 0 1 1.1
    Start-Anim $spin ([Windows.Media.RotateTransform]::AngleProperty) -360 0 1.2
    $wait = New-Object Windows.Threading.DispatcherTimer; $wait.Interval = [TimeSpan]::FromSeconds(1.9)
    $wait.Add_Tick({ $wait.Stop(); $global:Root.Children.Remove($splash) }.GetNewClosure()); $wait.Start()
}

function global:Ask([string]$Text) { [Windows.MessageBox]::Show($Text, 'CEBEP', 'YesNo', 'Warning') -eq 'Yes' }
function global:New-List([string]$Title) {
    $global:Body.Children.Clear()
    [void](New-Text $global:Body $Title 24)
    [void](New-Btn $global:Body 'Voltar' { Show-Page 'tools' })
    return (New-Wrap)
}
# 10: mapa do disco
function global:Show-DiskMap {
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    if ($dlg.ShowDialog() -ne 'OK') { return }
    $sizes = @(foreach ($d in Get-ChildItem -LiteralPath $dlg.SelectedPath -Directory -ErrorAction SilentlyContinue) { Set-UiStatus "Medindo $($d.Name)..."; @{ Name = $d.Name; Size = (Get-FolderSizeSafe -Path $d.FullName) } }) | Sort-Object { $_.Size } -Descending | Select-Object -First 12
    [void](New-List "Mapa de $($dlg.SelectedPath)")
    $max = [Math]::Max(1, [double](@($sizes)[0].Size))
    foreach ($s in $sizes) {
        [void](New-Text $global:Body "$($s.Name): $(Format-Bytes $s.Size)")
        $bar = New-Object Windows.Controls.Border; $bar.Height = 14; $bar.Width = 700 * $s.Size / $max; $bar.HorizontalAlignment = 'Left'; $bar.Background = (Col '#E2B45C'); $bar.Margin = '0,0,0,8'
        [void]$global:Body.Children.Add($bar)
        Start-Anim $bar ([Windows.FrameworkElement]::WidthProperty) 0 $bar.Width 0.8
    }
    Set-UiStatus 'Mapa concluído.'
}
# 12: organizar Downloads, com desfazer
function global:Move-Downloads([bool]$Undo) {
    $log = Join-Path $global:AppData 'organizar.csv'; $root = Join-Path $env:USERPROFILE 'Downloads'; $n = 0
    if ($Undo) {
        if (-not (Test-Path $log)) { Set-UiStatus 'Nada para desfazer.'; return }
        foreach ($m in Import-Csv $log) { if ((Test-Path -LiteralPath $m.To) -and -not (Test-Path -LiteralPath $m.From)) { Move-Item -LiteralPath $m.To -Destination $m.From; $n++ } }
        Remove-Item $log
    } elseif (Ask "Separar os arquivos de $root em subpastas por tipo?") {
        $types = @{ Imagens = '.jpg .jpeg .png .gif .webp'; Videos = '.mp4 .mkv .mov .avi'; Documentos = '.pdf .docx .xlsx .pptx .txt'; Instaladores = '.exe .msi'; Compactados = '.zip .rar .7z' }
        foreach ($f in Get-ChildItem -LiteralPath $root -File) {
            $kind = $types.Keys | Where-Object { ($types[$_] -split ' ') -contains $f.Extension.ToLower() } | Select-Object -First 1
            if (-not $kind) { continue }
            $dir = Join-Path $root $kind; $to = Join-Path $dir $f.Name
            if (Test-Path -LiteralPath $to) { continue }
            New-Item -ItemType Directory $dir -Force | Out-Null
            try { Move-Item -LiteralPath $f.FullName -Destination $to; [pscustomobject]@{ From = $f.FullName; To = $to } | Export-Csv $log -Append -NoTypeInformation -Encoding UTF8; $n++ } catch {}
        }
    }
    Set-UiStatus "Organização concluída: $n arquivo(s) movidos."
}
# 13 e 16: programas e possíveis restos
function global:Get-Programs { Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -and $_.UninstallString -and -not $_.SystemComponent } | Sort-Object DisplayName -Unique }
function global:Show-Programs {
    $wrap = New-List 'Desinstalar programas'
    foreach ($p in Get-Programs) {
        $name = $p.DisplayName; $cmd = $p.UninstallString
        [void](New-Tile $wrap $name $p.DisplayVersion '' @(@{T='Desinstalar'; A={ if (Ask "Desinstalar $name?") { Start-Process cmd.exe "/c `"$cmd`""; Set-UiStatus 'Siga o desinstalador do programa.' } }.GetNewClosure()}))
    }
}
function global:Show-Leftovers {
    $names = (Get-Programs | ForEach-Object { "$($_.DisplayName) $($_.Publisher)" }) -join ' '
    $wrap = New-List 'Possíveis restos (confira antes de apagar)'
    foreach ($d in Get-ChildItem $env:APPDATA, $env:LOCALAPPDATA -Directory -ErrorAction SilentlyContinue) {
        if ($d.Name -match '^(Microsoft|Packages|Temp|CrashDumps|CEBEP)' -or $names.IndexOf($d.Name, [StringComparison]::OrdinalIgnoreCase) -ge 0) { continue }
        $full = $d.FullName
        [void](New-Tile $wrap $d.Name 'Sem programa com o mesmo nome' $full @(@{T='Abrir pasta'; A={ Start-Process explorer.exe "`"$full`"" }.GetNewClosure()}))
    }
}
# 14: inicialização (do usuário atual), reversível
function global:Show-Startup {
    $on = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; $off = 'HKCU:\Software\CEBEP\RunOff'
    if (-not (Test-Path $off)) { New-Item $off -Force | Out-Null }
    $wrap = New-List 'Programas de inicialização do seu usuário'
    foreach ($pair in @(@($on, $off, 'Ativo', 'Desativar'), @($off, $on, 'Desativado', 'Reativar'))) {
        $from = $pair[0]; $to = $pair[1]; $key = Get-Item $from
        foreach ($name in $key.GetValueNames() | Where-Object { $_ }) {
            [void](New-Tile $wrap $name $pair[2] "$($key.GetValue($name))" @(@{T=$pair[3]; A={
                $k = Get-Item $from
                New-ItemProperty $to -Name $name -Value $k.GetValue($name, $null, 'DoNotExpandEnvironmentNames') -PropertyType $k.GetValueKind($name) -Force | Out-Null
                Remove-ItemProperty $from -Name $name; Show-Startup }.GetNewClosure()}))
        }
    }
}
# 30: assistente inicial / 15: lembrete de limpeza
function global:Start-Wizard {
    [void][Windows.MessageBox]::Show("Bem-vindo à CEBEP!`n`n1. Escolha um tema em Ferramentas.`n2. Em Jogos, selecione um jogo.`n3. Clique com o botão direito num cartão para ver detalhes.", 'Primeiros passos')
    if (Ask 'Lembrar você de fazer limpeza a cada 7 dias (ao abrir o app)?') { Set-Content (Join-Path $global:AppData 'lembrete.txt') (Get-Date).ToString('o') }
}
$global:Tools7 = ${function:Show-ToolsView}
function global:Show-ToolsView {
    $wrap = New-Wrap
    [void](New-Tile $wrap 'Discos e arquivos' '' '' @(@{T='Mapa do disco'; A={ Show-DiskMap }}, @{T='Organizar Downloads'; A={ Move-Downloads $false }}, @{T='Desfazer'; A={ Move-Downloads $true }}))
    [void](New-Tile $wrap 'Programas' '' '' @(@{T='Desinstalar'; A={ Show-Programs }}, @{T='Inicialização'; A={ Show-Startup }}, @{T='Restos'; A={ Show-Leftovers }}))
    [void](New-Tile $wrap 'Atualizar programas' 'Via winget (usa internet)' 'Liste e depois informe o ID do que quer atualizar.' @(
        @{T='Listar'; A={ Start-Process cmd.exe '/k winget upgrade' }},
        @{T='Atualizar um'; A={ $id = [Microsoft.VisualBasic.Interaction]::InputBox('ID do programa:', 'CEBEP'); if ($id -match '^[\w.+-]+$') { Start-Process cmd.exe "/k winget upgrade --id $id -e" } }}))
    [void](New-Tile $wrap 'Temperaturas' 'Administrador' 'CPU e SSD, quando o hardware informa ao Windows.' @(@{T='Ler'; A={ & $global:BaseElevated 'powershell.exe' '-NoExit -Command "Get-PhysicalDisk | ForEach-Object { $_.FriendlyName; ($_ | Get-StorageReliabilityCounter).Temperature }; Get-CimInstance -Namespace root/wmi MSAcpi_ThermalZoneTemperature | ForEach-Object { ''Zona térmica: '' + ($_.CurrentTemperature / 10 - 273.15) }"' 'Temperaturas' }}))
    [void](New-Tile $wrap 'Assistente' '' '' @(@{T='Abrir'; A={ Start-Wizard }}))
    & $global:Tools7
}
# 40: contagem animada
function global:Start-Count($Label, [int64]$To) {
    $state = @{ i = 0 }; $timer = New-Object Windows.Threading.DispatcherTimer; $timer.Interval = [TimeSpan]::FromMilliseconds(30)
    $timer.Add_Tick({ $state.i++; $Label.Text = Format-Bytes ([int64]($To * $state.i / 30)); if ($state.i -ge 30) { $timer.Stop() } }.GetNewClosure()); $timer.Start()
}
# 7, 6 e 44: anti-cheat, perfil por pasta e engrenagem
$global:Install7 = ${function:Install-Package}
function global:Install-Package {
    param($Package)
    if ($global:TargetPath -and (Test-Path -LiteralPath $global:TargetPath)) {
        $ac = Get-ChildItem -LiteralPath $global:TargetPath -Recurse -Depth 3 -ErrorAction SilentlyContinue | Where-Object { $_.Name -match 'EasyAntiCheat|BattlEye|^BEService' } | Select-Object -First 1
        if ($ac -and -not (Ask "Anti-cheat detectado ($($ac.Name)). Trocar DLLs pode causar banimento. Continuar?")) { return }
    }
    $gear = New-Object Windows.Controls.TextBlock; $gear.Text = [string][char]0x2699; $gear.FontSize = 120; $gear.Foreground = (Col '#E2B45C'); $gear.HorizontalAlignment = 'Center'; $gear.VerticalAlignment = 'Center'; $gear.IsHitTestVisible = $false
    $spin = New-Object Windows.Media.RotateTransform; $gear.RenderTransform = $spin; $gear.RenderTransformOrigin = '0.5,0.5'
    [void]$global:Root.Children.Add($gear); Start-Anim $spin ([Windows.Media.RotateTransform]::AngleProperty) 0 360 2 -Loop
    $target = $global:TargetPath
    try { & $global:Install7 $Package } finally { $global:Root.Children.Remove($gear) }
    if ((Get-PackageState -Package $Package -Target $target) -eq 'VERIFICADO') {
        $ids = @(Get-Profile) + $Package.Id | Select-Object -Unique
        Set-Content -LiteralPath (Get-ProfileFile) $ids
    }
}
function global:Get-ProfileFile { Join-Path $global:AppData ('perfil_' + ($global:TargetPath -replace '[^\w]', '_') + '.txt') }
function global:Get-Profile { if ($global:TargetPath) { Get-Content -LiteralPath (Get-ProfileFile) -ErrorAction SilentlyContinue } }
# 49 e 48: filtros e abas
function global:Add-Filter($Wrap, $Options) {
    $bar = New-Object Windows.Controls.WrapPanel; $bar.Margin = '0,0,0,12'
    $global:Body.Children.Insert($global:Body.Children.IndexOf($Wrap), $bar)
    foreach ($o in $Options) {
        $rx = $o[1]
        [void](New-Btn $bar $o[0] { foreach ($card in $Wrap.Children) { $card.Visibility = if ($card.Tag -match $rx) { 'Visible' } else { 'Collapsed' } } }.GetNewClosure())
    }
}
$global:Page7 = ${function:Show-Page}
function global:Show-Page {
    param([string]$Page)
    if ($global:IsBusy) { return }
    & $global:Page7 $Page
    $wrap = $global:Body.Children[$global:Body.Children.Count - 1]
    if ($Page -eq 'runtimes') {
        Add-Filter $wrap @(@('Todos', '.'), @('DLSS', 'DLSS'), @('FSR', 'FSR'), @('XeSS', 'XeSS'))
        foreach ($card in $wrap.Children) {
            if ($card.Child.Children[1].Text -notmatch 'VERIFICADO') { continue }
            $seal = New-Text $card.Child ([string][char]0x2714 + ' INSTALADO') 20 '#2E9E5B' '0,10,0,0'
            $zoom = New-Object Windows.Media.ScaleTransform; $seal.RenderTransform = $zoom
            Start-Anim $zoom ([Windows.Media.ScaleTransform]::ScaleXProperty) 2.5 1 0.6; Start-Anim $zoom ([Windows.Media.ScaleTransform]::ScaleYProperty) 2.5 1 0.6
        }
        $ids = @(Get-Profile)
        if ($ids.Count) { [void](New-Btn $global:Body "Reinstalar perfil desta pasta ($($ids -join ', '))" { foreach ($p in $global:Packages | Where-Object { @(Get-Profile) -contains $_.Id }) { Install-Package -Package $p } }) }
    }
    # 33: cartaz original de cada página
    $slogan = @{ runtimes = 'MAIS QUADROS, CAMARADA'; windows = 'BASE FORTE, PC FORTE'; cleanup = 'ORDEM NO DISCO'; optimize = 'FORÇA TOTAL'; games = 'HORA DO JOGO'; tools = 'A OFICINA' }[$Page]
    if ($slogan) {
        $poster = New-Object Windows.Controls.Border; $poster.Background = (Col '#B3132B'); $poster.CornerRadius = '3,34,3,3'; $poster.Padding = '22,14'; $poster.Margin = '0,0,16,16'
        $row = New-Object Windows.Controls.DockPanel; $poster.Child = $row
        $art = New-Object Windows.Shapes.Path; $art.Data = [Windows.Media.Geometry]::Parse('M0,60 L90,0 L110,0 L30,60 Z M45,60 L135,0 L145,0 L70,60 Z M150,5 L158,27 L182,27 L163,41 L170,60 L150,48 L130,60 L137,41 L118,27 L142,27 Z'); $art.Fill = (Col '#E2B45C')
        [Windows.Controls.DockPanel]::SetDock($art, 'Right'); [void]$row.Children.Add($art)
        [void](New-Text $row $slogan 34 '#FFFFFF' '0')
        $global:Body.Children.Insert(0, $poster)
    }
    # 39: marcador que desliza no menu
    $active = $global:Nav.Children | Where-Object { $_.Tag -eq $Page }
    if ($active) { $global:Win.UpdateLayout(); $y = $active.TranslatePoint((New-Object Windows.Point(0, 0)), $global:Nav).Y; Start-Anim $global:MarkMove ([Windows.Media.TranslateTransform]::YProperty) $global:MarkY $y 0.35; if (-not $global:Motion) { $global:MarkMove.Y = $y }; $global:MarkY = $y }
}
$mark = New-Object Windows.Controls.Border; $mark.Width = 5; $mark.Height = 38; $mark.Margin = '-8,0,0,-38'; $mark.HorizontalAlignment = 'Left'; $mark.Background = (Col '#E2B45C'); $mark.Tag = 'toggle'
$global:MarkMove = New-Object Windows.Media.TranslateTransform; $global:MarkY = 0; $mark.RenderTransform = $global:MarkMove
$global:Side.Children.Insert($global:Side.Children.IndexOf($global:Nav), $mark)
# 31: emblema próprio (engrenagem e estrela)
$logo = [Windows.Markup.XamlReader]::Parse('<Viewbox xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Height="52" Margin="0,0,0,2"><Grid Width="80" Height="80"><Ellipse Stroke="#E2B45C" StrokeThickness="7" StrokeDashArray="1.3,0.9"/><Ellipse Margin="8" Fill="#B3132B"/><Path Fill="#F5EFE6" Data="M40,18 L45,33 L61,33 L48,43 L53,58 L40,49 L27,58 L32,43 L19,33 L35,33 Z"/></Grid></Viewbox>')
$global:Side.Children.Insert(1, $logo)
# 37: ícones próprios do menu
$icons = @{ home='M2,11 L12,2 L22,11 M5,10 V21 H19 V10'; runtimes='M12,3 V16 M6,10 L12,16 L18,10 M4,21 H20'; windows='M3,3 H10 V10 H3 Z M14,3 H21 V10 H14 Z M3,14 H10 V21 H3 Z M14,14 H21 V21 H14 Z'; cleanup='M4,6 H20 M9,6 V3 H15 V6 M6,6 L7,21 H17 L18,6'; optimize='M13,2 L4,14 H11 L10,22 L20,9 H13 Z'; monitor='M2,13 H7 L10,4 L14,20 L17,13 H22'; games='M7,7 H17 L22,18 L18,19 L15,15 H9 L6,19 L2,18 Z'; tools='M4,20 L13,11 M13,11 C11,5 16,2 20,4 L16,8 L17,11 L20,11 L22,7 C23,13 17,15 13,11' }
foreach ($b in $global:Nav.Children) {
    $old = $b.Content.Children[0]
    $path = New-Object Windows.Shapes.Path; $path.Data = [Windows.Media.Geometry]::Parse($icons[$b.Tag]); $path.Stroke = (Col '#E2B45C'); $path.StrokeThickness = 2; $path.Width = 24; $path.Height = 24
    $path.Margin = '0,0,10,0'; $path.RenderTransform = $old.RenderTransform; $path.RenderTransformOrigin = '0.5,0.5'
    $b.Content.Children.RemoveAt(0); $b.Content.Children.Insert(0, $path)
}
foreach ($b in $global:Nav.Children) { $b.Padding = '14,5'; $b.Margin = '0,0,0,3' }
# 36: textura de papel
$grain = New-Object Windows.Media.DrawingGroup; $rnd = New-Object Random 7
foreach ($i in 1..90) { $grain.Children.Add((New-Object Windows.Media.GeometryDrawing([Windows.Media.Brushes]::White, $null, (New-Object Windows.Media.RectangleGeometry((New-Object Windows.Rect($rnd.Next(96), $rnd.Next(96), 1, 1))))))) }
$brush = New-Object Windows.Media.DrawingBrush $grain; $brush.TileMode = 'Tile'; $brush.ViewportUnits = 'Absolute'; $brush.Viewport = New-Object Windows.Rect(0, 0, 96, 96)
$paper = New-Object Windows.Shapes.Rectangle; $paper.Fill = $brush; $paper.Opacity = 0.07; $paper.IsHitTestVisible = $false; [void]$global:Root.Children.Add($paper)
# 51: detalhes no botão direito
$global:Detail = New-Object Windows.Controls.Border; $global:Detail.Width = 340; $global:Detail.HorizontalAlignment = 'Right'; $global:Detail.Background = '#FA101010'; $global:Detail.Padding = '20'; $global:Detail.Visibility = 'Collapsed'
[void]$global:Root.Children.Add($global:Detail)
$global:Tile7 = ${function:New-Tile}
function global:New-Tile {
    param($Parent, [string]$Title, [string]$Tag, [string]$Desc, [object[]]$Buttons, [int]$Width = 370)
    $stack = & $global:Tile7 $Parent $Title $Tag $Desc $Buttons $Width
    $stack.Parent.Add_MouseRightButtonUp({
        $info = New-Object Windows.Controls.StackPanel
        [void](New-Text $info $Title 22); [void](New-Text $info $Tag 14); [void](New-Text $info $Desc 14)
        [void](New-Btn $info 'Fechar' { $global:Detail.Visibility = 'Collapsed' })
        $global:Detail.Child = $info; $global:Detail.Visibility = 'Visible'
    }.GetNewClosure())
    return $stack
}
# 52: barra de título própria
$chrome = New-Object Windows.Shell.WindowChrome; $chrome.CaptionHeight = 34; $chrome.GlassFrameThickness = '0'; $chrome.ResizeBorderThickness = '6'; $chrome.UseAeroCaptionButtons = $false
[Windows.Shell.WindowChrome]::SetWindowChrome($Win, $chrome)
$title = New-Object Windows.Controls.DockPanel; $title.Height = 34; $title.Background = '#000000'
foreach ($def in @(@(0x2715, { $global:Win.Close() }), @(0x25A1, { $global:Win.WindowState = if ($global:Win.WindowState -eq 'Maximized') { 'Normal' } else { 'Maximized' } }), @(0x2013, { $global:Win.WindowState = 'Minimized' }))) {
    $b = New-Btn $title ([string][char]$def[0]) $def[1] '#000000'; $b.Margin = '0'
    [Windows.Controls.DockPanel]::SetDock($b, 'Right'); [Windows.Shell.WindowChrome]::SetIsHitTestVisibleInChrome($b, $true); $b.Padding = '16,4'
}
[void](New-Text $title 'CEBEP | URSS Store' 13 '#F5EFE6' '12,8,0,0')
$main = $global:Root.Children[1]; [Windows.Controls.DockPanel]::SetDock($title, 'Top'); $main.Children.Insert(0, $title)
$Win.Add_StateChanged({ $global:Root.Margin = if ($global:Win.WindowState -eq 'Maximized') { '7' } else { '0' } })
# primeira abertura e lembrete
$Win.Add_ContentRendered({
    $seen = Join-Path $global:AppData 'visto.txt'; $rem = Join-Path $global:AppData 'lembrete.txt'
    if (-not (Test-Path $seen)) { Set-Content $seen '1'; Start-Wizard }
    elseif ((Test-Path $rem) -and ((Get-Date) - [datetime](Get-Content $rem)).TotalDays -ge 7) {
        Set-Content $rem (Get-Date).ToString('o'); if (Ask 'Já faz 7 dias. Abrir a tela de limpeza?') { Show-Page 'cleanup' }
    }
})

# Idiomas: português|english|русский
$global:LangFile = Join-Path $global:AppData 'idioma.txt'
$global:Lang = Get-Content -LiteralPath $global:LangFile -ErrorAction SilentlyContinue
if (-not $global:Lang) { $global:Lang = (Get-UICulture).TwoLetterISOLanguageName }
if ($global:Lang -notin 'pt', 'en', 'ru') { $global:Lang = 'en' }
$global:Table = @'
Início|Home|Главная
Alt+Tab alternativo feito em Rust, leve, para Windows x64.|Lightweight alternative Alt+Tab built in Rust, for Windows x64.|Лёгкий альтернативный Alt+Tab на Rust для Windows x64.
Terceiros, código aberto (MIT)|Third party, open source (MIT)|Сторонняя программа, открытый код (MIT)
Instalando o Window Switcher...|Installing Window Switcher...|Установка Window Switcher...
Desinstalando o Window Switcher...|Uninstalling Window Switcher...|Удаление Window Switcher...
Window Switcher em execução.|Window Switcher is running.|Window Switcher запущен.
Atualiza vários programas de uma vez, pelo terminal.|Updates many programs at once, in the terminal.|Обновляет много программ сразу, в терминале.
Instalando o Topgrade...|Installing Topgrade...|Установка Topgrade...
Simular|Dry run|Пробный запуск
Terceiros, código aberto (GPL)|Third party, open source (GPL)|Сторонняя программа, открытый код (GPL)
Barra de tarefas personalizável para Windows 11, feita em Rust.|Customizable Windows 11 taskbar, built in Rust.|Настраиваемая панель задач для Windows 11 на Rust.
Instalando o Pilune...|Installing Pilune...|Установка Pilune...
Restaurar barra|Restore taskbar|Вернуть панель задач
Terceiros, código aberto (AGPL)|Third party, open source (AGPL)|Сторонняя программа, открытый код (AGPL)
Gerenciador de tarefas moderno, com histórico de uso.|Modern task manager with usage history.|Современный диспетчер задач с историей нагрузки.
Instalando o Argus...|Installing Argus...|Установка Argus...
Instalando o Bugio...|Installing Bugio...|Установка Bugio...
Terceiros, código fechado|Third party, closed source|Сторонняя программа, закрытый код
Ilha no topo da tela com agentes de IA, ditado e lembretes.|Island at the top of the screen with AI agents, dictation and reminders.|Панель вверху экрана: ИИ-агенты, диктовка и напоминания.
Site oficial|Official website|Официальный сайт
Instalar|Install|Установить
Código-fonte|Source code|Исходный код
Instalado|Installed|Установлено
Terceiros, licença MIT|Third party, MIT license|Сторонняя программа, лицензия MIT
Gerenciador de arquivos rápido, com abas e dois painéis.|Fast file manager with tabs and dual panes.|Быстрый файловый менеджер с вкладками и двумя панелями.
Instalando o RustyFiles...|Installing RustyFiles...|Установка RustyFiles...
Runtimes|Runtimes|Компоненты
Essenciais|Essentials|Основное
Limpeza|Cleanup|Очистка
Otimização|Optimize|Оптимизация
Monitor|Monitor|Монитор
Jogos|Games|Игры
Ferramentas|Tools|Инструменты
Buscar|Search|Поиск
O que você quer fazer agora?|What do you want to do?|Что вы хотите сделать?
Instalar runtimes|Install runtimes|Установить компоненты
Limpar o PC|Clean the PC|Очистить ПК
Otimizar o Windows|Optimize Windows|Оптимизировать Windows
Processador em uso|CPU usage|Загрузка ЦП
Memória em uso|Memory usage|Память
Disco do sistema|System disk|Системный диск
Discos do PC|Drives|Диски
Placas de vídeo|Graphics cards|Видеокарты
Abrir disco|Open drive|Открыть диск
1. Escolha a pasta do jogo.  2. Instale só o que ele pedir.|1. Pick the game folder.  2. Install only what it needs.|1. Выберите папку игры.  2. Установите только нужное.
Escolher pasta|Choose folder|Выбрать папку
Verificar instalados|Check installed|Проверить
Abrir backups|Open backups|Резервные копии
Instalar ou reparar|Install or repair|Установить или восстановить
Todos|All|Все
Baixar|Download|Скачать
Abrir|Open|Открыть
Analisar|Analyze|Анализ
Limpar|Clean|Очистить
Analisar tudo|Analyze all|Анализировать всё
Esvaziar Lixeira|Empty Recycle Bin|Очистить корзину
Ativar|Enable|Включить
Desfazer|Undo|Отменить
Voltar|Back|Назад
Fechar|Close|Закрыть
Restaurar|Restore|Восстановить
Verificar|Check|Проверить
Copiar|Copy|Копировать
Exportar|Export|Экспорт
Atualizar|Refresh|Обновить
Desligar|Turn off|Выключить
Desinstalar|Uninstall|Удалить
Inicialização|Startup|Автозагрузка
Restos|Leftovers|Остатки
Mapa do disco|Disk map|Карта диска
Organizar Downloads|Sort Downloads|Сортировать загрузки
Listar|List|Список
Atualizar um|Update one|Обновить одну
Ler|Read|Считать
Testar|Test|Тест
Tudo|All|Всё
Gráficos|Graphs|Графики
Hardware|Hardware|Оборудование
Sistema|System|Система
Painel flutuante|Floating panel|Плавающая панель
Modo jogo|Game mode|Игровой режим
Discos e arquivos|Disks and files|Диски и файлы
Programas|Programs|Программы
Atualizar programas|Update programs|Обновление программ
Temperaturas|Temperatures|Температуры
Leitura direta pelo CEBEP|Read directly by CEBEP|Читается самим CEBEP
Assistente|Wizard|Помощник
Arquivos duplicados|Duplicate files|Дубликаты файлов
Tema de cores|Color theme|Цветовая тема
Idioma|Language|Язык
Ponto de restauração|Restore point|Точка восстановления
Criar ponto|Create point|Создать точку
Histórico|History|История
Arquivos grandes e antigos|Large old files|Большие старые файлы
Velocidade do disco|Disk speed|Скорость диска
Drivers com problema|Faulty drivers|Проблемные драйверы
Instalar programas|Install programs|Установка программ
Restaurar DLLs originais|Restore original DLLs|Вернуть исходные DLL
Versões novas|New versions|Новые версии
Drivers de vídeo|Video drivers|Видеодрайверы
Usar nos runtimes|Use in runtimes|Использовать
Limpar shaders|Clear shaders|Очистить шейдеры
Rede|Network|Сеть
Temperatura e uso da GPU|GPU temperature and load|Температура и загрузка GPU
Programas que mais usam memória|Top memory users|Больше всего памяти
Saúde dos discos|Disk health|Состояние дисков
Ficha do PC|PC specs|Характеристики ПК
MAIS QUADROS, CAMARADA|MORE FRAMES, COMRADE|БОЛЬШЕ КАДРОВ, ТОВАРИЩ
BASE FORTE, PC FORTE|STRONG BASE, STRONG PC|КРЕПКАЯ ОСНОВА — МОЩНЫЙ ПК
ORDEM NO DISCO|ORDER ON THE DISK|ПОРЯДОК НА ДИСКЕ
FORÇA TOTAL|FULL POWER|ПОЛНАЯ МОЩНОСТЬ
VIGILÂNCIA DA MÁQUINA|MACHINE WATCH|НАДЗОР ЗА МАШИНОЙ
HORA DO JOGO|GAME TIME|ВРЕМЯ ИГРАТЬ
A OFICINA|THE WORKSHOP|МАСТЕРСКАЯ
Pronto.|Ready.|Готово.
'@
$global:Words = @{}
if ($global:Lang -ne 'pt') {
    $col = if ($global:Lang -eq 'en') { 1 } else { 2 }
    foreach ($line in $global:Table -split "`n") { $f = $line.Trim() -split '\|'; if ($f.Count -eq 3) { $global:Words[$f[0]] = $f[$col] } }
}
function global:Tr([string]$s) { if ($s -and $global:Words.ContainsKey($s)) { $global:Words[$s] } else { $s } }
$global:Text8 = ${function:New-Text}
function global:New-Text {
    param($Parent, [string]$Text, [int]$Size = 14, [string]$Color = '#F5EFE6', [string]$Margin = '0,0,0,6')
    & $global:Text8 $Parent (Tr $Text) $Size $Color $Margin
}
$global:Btn8 = ${function:New-Btn}
function global:New-Btn {
    param($Parent, [string]$Text, [scriptblock]$Action, [string]$Color)
    $b = & $global:Btn8 @PSBoundParameters
    $b.Content = Tr $Text; return $b
}
# o título original fica no Tag, para os filtros funcionarem em qualquer idioma
$global:Tile8 = ${function:New-Tile}
function global:New-Tile {
    param($Parent, [string]$Title, [string]$Tag, [string]$Desc, [object[]]$Buttons, [int]$Width = 370)
    $stack = & $global:Tile8 $Parent $Title $Tag $Desc $Buttons $Width
    $stack.Parent.Tag = $Title; return $stack
}
$global:Status8 = ${function:Set-UiStatus}
function global:Set-UiStatus {
    param([string]$Text, [int]$Percent = -1)
    & $global:Status8 $Text $Percent
    $global:StatusLabel.Text = Tr $Text
}
$global:Status = $global:StatusLabel; $global:Status.Text = Tr $global:Status.Text
foreach ($b in $global:Nav.Children) { $label = $b.Content.Children[1]; $label.Text = Tr $label.Text; $b.ToolTip = $label.Text }
foreach ($child in $global:Side.Children) { if ($child -is [Windows.Controls.TextBlock]) { $child.Text = Tr $child.Text } }
$global:ToolsLang = ${function:Show-ToolsView}
function global:Show-ToolsView {
    $wrap = New-Wrap
    [void](New-Tile $wrap 'Idioma' 'Português / English / Русский' '' @(foreach ($l in @(@('Português','pt'), @('English','en'), @('Русский','ru'))) {
        $code = $l[1]
        @{T=$l[0]; A={ Set-Language $code }.GetNewClosure()} }))
    & $global:ToolsLang
}

# ---- Guardrails: onde o app pode gravar ou apagar ----
function global:Test-Inside([string]$Path, [string]$Root) {
    if (-not $Root) { return $false }
    $sep = [IO.Path]::DirectorySeparatorChar
    $p = [IO.Path]::GetFullPath($Path).TrimEnd($sep) + $sep
    $r = [IO.Path]::GetFullPath($Root).TrimEnd($sep) + $sep
    return $p.StartsWith($r, [StringComparison]::OrdinalIgnoreCase)
}
function global:Deny([string]$Reason) {
    try { Add-Content -LiteralPath (Join-Path $global:AppData 'bloqueios.log') -Value "$(Get-Date -Format s)  $Reason" -Encoding UTF8 } catch {}
    throw "Bloqueado por segurança: $Reason"
}
$global:SafeTarget = ${function:Test-SafeTarget}
function global:Test-SafeTarget {
    param([string]$Path)
    $full = & $global:SafeTarget $Path
    if ($full.StartsWith('\\')) { Deny "pasta de rede: $full" }
    foreach ($folder in $env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:ProgramData, $env:USERPROFILE, $env:APPDATA, $env:LOCALAPPDATA) {
        if ($folder -and $full -eq $folder.TrimEnd('\')) { Deny "pasta ampla demais: $full" }
    }
    return $full
}
$global:ClearSafe = ${function:Clear-FolderContentsSafe}
function global:Clear-FolderContentsSafe {
    param([string]$Path, [ref]$DeletedFiles, [ref]$DeletedBytes, [ref]$Skipped)
    $allowed = @(Get-CleanupTargets | ForEach-Object { $_.Path } | Where-Object { $_ })
    $ok = $Path -match '[\\/]steamapps[\\/]shadercache[\\/]\d+([\\/]|$)' -and $Path -notmatch '\.\.'
    foreach ($root in $allowed) { if (Test-Inside $Path $root) { $ok = $true } }
    if (-not $ok) { Deny "limpeza fora da lista permitida: $Path" }
    & $global:ClearSafe -Path $Path -DeletedFiles $DeletedFiles -DeletedBytes $DeletedBytes -Skipped $Skipped
}

# ---- Baixar atualização (TLS do Windows; só aceita conteúdo assinado) ----
function global:Get-AppUpdate {
    if (-not $global:UpdateRepo -or -not $global:UpdateKey) { Set-UiStatus 'Atualização ainda não configurada.'; return }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $temp = Join-Path $global:UpdateDir 'novo'
        New-Item -ItemType Directory $temp -Force | Out-Null
        foreach ($name in 'manifest.json', 'manifest.sig', 'app.ps1') {
            Set-UiStatus "Baixando $name..."
            Invoke-WebRequest "https://github.com/$($global:UpdateRepo)/releases/latest/download/$name" -OutFile (Join-Path $temp $name) -UseBasicParsing -TimeoutSec 30
        }
        $build = Test-Update ([IO.File]::ReadAllBytes((Join-Path $temp 'manifest.json'))) ([IO.File]::ReadAllBytes((Join-Path $temp 'manifest.sig'))) ([IO.File]::ReadAllBytes((Join-Path $temp 'app.ps1')))
        Copy-Item (Join-Path $temp '*') $global:UpdateDir -Force
        Set-UiStatus "Atualização $build verificada. Reiniciando..."
        Restart-App
    } catch {
        if ($_.Exception.Message -match 'versão mais nova') { Set-UiStatus 'Você já está na versão mais recente. Verificação concluída.' }
        elseif ($_.Exception.Message -match '404') { Set-UiStatus 'Nenhuma atualização publicada ainda (o repositório de versões não foi encontrado).' }
        else { Set-UiStatus "Não foi possível atualizar: $($_.Exception.Message)" }
    }
}
$global:ToolsSec = ${function:Show-ToolsView}
function global:Show-ToolsView {
    $wrap = New-Wrap
    [void](New-Tile $wrap 'Atualizar o app' "Versão interna $global:AppBuild" 'Só instala pacotes com a assinatura do projeto.' @(@{T='Procurar atualização'; A={ Get-AppUpdate }}))
    & $global:ToolsSec
}

# ---- Trocar tema e idioma sem reabrir ----
function global:Update-Shell([scriptblock]$Color, [scriptblock]$Text) {
    $queue = New-Object Collections.Queue; $queue.Enqueue($global:Win)
    $changes = New-Object Collections.ArrayList
    while ($queue.Count) {
        $node = $queue.Dequeue()
        if ($Color) {
            foreach ($prop in 'Background', 'Foreground', 'BorderBrush', 'Fill', 'Stroke') {
                $brush = $node.$prop
                if ($brush -is [Windows.Media.SolidColorBrush]) { $new = & $Color $brush.Color.ToString(); if ($new) { [void]$changes.Add(@($node, $prop, $new)) } }
            }
        }
        if ($Text) {
            foreach ($prop in 'Text', 'Content', 'ToolTip') {
                if ($node -is [Windows.Controls.TextBox]) { break }
                $value = $node.$prop
                if ($value -is [string]) { $new = & $Text $value; if ($new) { [void]$changes.Add(@($node, $prop, $new)) } }
            }
        }
        foreach ($child in [Windows.LogicalTreeHelper]::GetChildren($node)) { if ($child -is [Windows.DependencyObject]) { $queue.Enqueue($child) } }
    }
    foreach ($c in $changes) { $target = $c[0]; $target.($c[1]) = $c[2] }
}
function global:Set-Theme([string]$Name) {
    $old = $global:Map; $new = Get-ThemeMap $Name
    $back = @{}; foreach ($k in $old.Keys) { $back[$old[$k]] = $k }
    $global:Map = $new
    Update-Shell -Color {
        param($hex)
        $rgb = $hex.Substring(3); $base = if ($back[$rgb]) { $back[$rgb] } else { $rgb }
        $to = if ($new[$base]) { $new[$base] } else { $base }
        if ($to -ne $rgb) { $hex.Substring(0, 3) + $to }
    }.GetNewClosure()
    Set-Content -LiteralPath $global:ThemeFile $Name
    Show-Page $global:Page
    Set-UiStatus "Tema $Name aplicado."
}
function global:Set-Words([string]$Code) {
    $global:Lang = $Code; $global:Words = @{}
    if ($Code -eq 'pt') { return }
    $col = if ($Code -eq 'en') { 1 } else { 2 }
    foreach ($line in $global:Table -split "`n") { $f = $line.Trim() -split '\|'; if ($f.Count -eq 3) { $global:Words[$f[0]] = $f[$col] } }
}
function global:Set-Language([string]$Code) {
    $back = @{}; foreach ($k in $global:Words.Keys) { $back[$global:Words[$k]] = $k }
    Set-Words $Code
    Update-Shell -Text {
        param($value)
        $pt = if ($back.ContainsKey($value)) { $back[$value] } else { $value }
        $to = Tr $pt
        if ($to -cne $value) { $to }
    }.GetNewClosure()
    Set-Content -LiteralPath $global:LangFile $Code
    Show-Page $global:Page
}

# Fagulhas subindo ao fundo
$sky = $Win.FindName('Sky'); $rnd = New-Object Random
if ($global:Motion) {
    foreach ($i in 1..30) {
        $dot = New-Object Windows.Shapes.Ellipse
        $dot.Width = $dot.Height = $rnd.Next(3, 8); $dot.Fill = (Col '#E2B45C'); $dot.Opacity = 0.45
        [Windows.Controls.Canvas]::SetLeft($dot, $rnd.Next(0, 1900))
        [void]$sky.Children.Add($dot)
        Start-Anim $dot ([Windows.Controls.Canvas]::TopProperty) 1100 -20 ($rnd.Next(9, 22)) -Loop -Delay ($rnd.Next(0, 9))
        [Windows.Controls.Canvas]::SetTop($dot, 1100)
    }
}

try { $global:Cpu = New-Object Diagnostics.PerformanceCounter('Processor', '% Processor Time', '_Total') } catch {}
$global:Tick = 0
$global:Clock = New-Object Windows.Threading.DispatcherTimer
$global:Clock.Interval = [TimeSpan]::FromMilliseconds(40)
$global:Clock.Add_Tick({
    if (++$global:Tick % 40 -eq 0) { Update-Goals }
    foreach ($g in $global:Gauges) {
        $g.Now += ($g.Goal - $g.Now) * $(if ($global:Motion) { 0.09 } else { 1 })
        $dash = New-Object Windows.Media.DoubleCollection
        $dash.Add([Math]::Max(0, $g.Now) / 100 * 35.8); $dash.Add(100)
        $g.Ring.StrokeDashArray = $dash
        $g.Text.Text = '{0:N0}%' -f $g.Now
    }
})

# Barra de título preta (Windows 11; no Windows 10 usa o modo escuro)
$Win.Icon = [Windows.Media.Imaging.BitmapFrame]::Create([Uri](Join-Path $PSScriptRoot 'assets\icon.ico'), [Windows.Media.Imaging.BitmapCreateOptions]::None, [Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
$Win.Add_SourceInitialized({
    try {
        Add-Type -Namespace Cebep -Name Dwm -MemberDefinition '[DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr h, int attr, ref int value, int size);'
        $handle = (New-Object Windows.Interop.WindowInteropHelper($global:Win)).Handle
        foreach ($pair in @(@(20, 1), @(35, 0), @(36, 0xFFFFFF))) {
            $v = [int]$pair[1]
            [void][Cebep.Dwm]::DwmSetWindowAttribute($handle, $pair[0], [ref]$v, 4)
        }
    } catch {}
})
$Win.Add_StateChanged({ if ($global:Win.WindowState -eq 'Minimized') { $global:Win.Hide() } })
$Win.Add_Closing({ param($s, $e)
    if ($global:IsBusy) {
        if ([Windows.MessageBox]::Show('Há um download em andamento. Sair?', 'CEBEP', 'YesNo') -ne 'Yes') { $e.Cancel = $true } else { $global:CancelOperation = $true }
    }
})
$Win.Dispatcher.Add_UnhandledException({ param($s, $e) $e.Handled = $true; if (-not $global:Restarting) { Show-Notice 'Essa ação não funcionou' 'O app continua aberto. Se repetir, envie os detalhes ao suporte.' $e.Exception.Message } })
# ---- Monitor: a coleta roda em segundo plano, a tela só desenha ----
$global:SamplerScript = @'
param($sync)
$ErrorActionPreference = 'SilentlyContinue'
function num($text) { $v = 0.0; if ([double]::TryParse("$text".Trim(), [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$v)) { $v } }
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$threads = [Environment]::ProcessorCount
$video = Get-CimInstance Win32_VideoController | Where-Object { $_.Name -notmatch 'Basic|Virtual|Remote|Parsec' } | Select-Object -First 1
$vramTotal = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0*' | ForEach-Object { $_.'HardwareInformation.qwMemorySize' } | Measure-Object -Maximum).Maximum
$smi = (Get-Command nvidia-smi.exe | Select-Object -First 1).Source
$sync.health = (Get-PhysicalDisk | ForEach-Object { "$($_.FriendlyName): $($_.HealthStatus)" }) -join "`n"
$sync.sheet = @(
    "Windows: $((Get-CimInstance Win32_OperatingSystem).Caption)"
    "CPU: $($cpu.Name)"
    "Placa-mãe: $(Get-CimInstance Win32_BaseBoard | ForEach-Object { "$($_.Manufacturer) $($_.Product)" })"
    "BIOS: $((Get-CimInstance Win32_BIOS).SMBIOSBIOSVersion)"
    "RAM: $([Math]::Round((Get-CimInstance Win32_PhysicalMemory | Measure-Object Capacity -Sum).Sum / 1GB)) GB"
    "GPU: $($video.Name)") -join "`n"
$temps = @(); $hwView = $null
$oldDown = $null; $oldUp = $null; $watch = [Diagnostics.Stopwatch]::StartNew(); $tick = 0; $top = @(); $volumes = @()
while ($sync.run) {
    $start = $watch.Elapsed.TotalMilliseconds
    $d = @{ cpuName = "$($cpu.Name)".Trim(); threads = $threads; cores = @() }
    $info = @(Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation)
    $total = $info | Where-Object { $_.Name -eq '_Total' }
    if ($total) {
        $d.cpu = [Math]::Min(100.0, [double]$total.PercentProcessorUtility)
        $d.clock = [double]$cpu.MaxClockSpeed * $total.PercentProcessorPerformance / 100000
        $d.cores = @($info | Where-Object { $_.Name -notmatch '_Total' } | Sort-Object { [int]($_.Name -split ',')[0] }, { [int]($_.Name -split ',')[1] } | ForEach-Object { [Math]::Min(100.0, [double]$_.PercentProcessorUtility) })
    }
    $os = Get-CimInstance Win32_OperatingSystem
    if ($os) {
        $d.ramTotal = [double]$os.TotalVisibleMemorySize * 1KB; $d.ramUsed = $d.ramTotal - [double]$os.FreePhysicalMemory * 1KB
        $d.uptime = (Get-Date) - $os.LastBootUpTime
    }
    $d.gpuName = "$($video.Name)"
    $line = if ($smi) { & $smi --query-gpu=name,temperature.gpu,utilization.gpu,memory.used,memory.total,clocks.gr,power.draw,fan.speed,temperature.memory --format=csv,noheader,nounits | Select-Object -First 1 }
    if ($line) {
        $f = $line -split ','
        $d.gpuName = $f[0].Trim(); $d.temp = num $f[1]; $d.gpu = num $f[2]; $d.clockGpu = num $f[5]; $d.power = num $f[6]; $d.fan = num $f[7]; $d.vramTemp = num $f[8]
        $d.vramUsed = (num $f[3]) * 1MB; $d.vramTotal = (num $f[4]) * 1MB
    } else {
        # AMD e Intel: contadores do próprio Windows (sem temperatura)
        $engines = @(Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine)
        if ($engines) { $d.gpu = [Math]::Min(100.0, [double]($engines | Group-Object { $_.Name -replace '.*engtype_' } | ForEach-Object { ($_.Group | Measure-Object UtilizationPercentage -Sum).Sum } | Measure-Object -Maximum).Maximum) }
        $mem = Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUAdapterMemory | Measure-Object DedicatedUsage -Maximum
        if ($mem -and $vramTotal) { $d.vramUsed = [double]$mem.Maximum; $d.vramTotal = [double]$vramTotal }
    }
    [long]$down = 0; [long]$up = 0
    foreach ($n in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
        if ($n.OperationalStatus -eq 'Up' -and $n.NetworkInterfaceType -ne 'Loopback' -and $n.GetIPProperties().GatewayAddresses.Count) { $st = $n.GetIPv4Statistics(); $down += $st.BytesReceived; $up += $st.BytesSent }
    }
    $at = $watch.Elapsed.TotalSeconds
    if ($null -ne $oldDown) { $sec = [Math]::Max(0.1, $at - $oldAt); $d.down = [Math]::Max(0.0, ($down - $oldDown) / $sec); $d.up = [Math]::Max(0.0, ($up - $oldUp) / $sec) }
    $oldDown = $down; $oldUp = $up; $oldAt = $at
    if ($tick % 3 -eq 0) {
        $top = @(Get-CimInstance Win32_PerfFormattedData_PerfProc_Process | Where-Object { $_.Name -notmatch '^(_Total|Idle)$' } | ForEach-Object { [pscustomobject]@{ Name = ($_.Name -replace '#\d+$'); Cpu = [double]$_.PercentProcessorTime / $threads; Ram = [double]$_.WorkingSetPrivate } } | Group-Object Name | ForEach-Object { [pscustomobject]@{ Name = $_.Name; Cpu = ($_.Group | Measure-Object Cpu -Sum).Sum; Ram = ($_.Group | Measure-Object Ram -Sum).Sum } })
        $volumes = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | Where-Object Size)
    }
    $d.topCpu = @($top | Sort-Object Cpu -Descending | Select-Object -First 6)
    $d.topRam = @($top | Sort-Object Ram -Descending | Select-Object -First 6)
    $io = @(Get-CimInstance Win32_PerfFormattedData_PerfDisk_LogicalDisk)
    $d.disks = @(foreach ($v in $volumes) {
        $c = $io | Where-Object { $_.Name -eq $v.DeviceID }
        @{ name = $v.DeviceID; size = [double]$v.Size; free = [double]$v.FreeSpace; busy = [Math]::Max(0.0, [Math]::Min(100.0, 100.0 - [double]$c.PercentIdleTime)); read = [double]$c.DiskReadBytesPersec; write = [double]$c.DiskWriteBytesPersec }
    })
    # temperatura do processador e dos discos: vem do leitor do próprio CEBEP (memória compartilhada)
    $hw = $null; $d.hwError = $null
    try {
        if (-not $hwView) { $hwView = [IO.MemoryMappedFiles.MemoryMappedFile]::OpenExisting("Local\CEBEP-Temp-$PID").CreateViewAccessor() }
        $length = $hwView.ReadInt32(0)
        if ($length -gt 0 -and $length -lt 8000) {
            $bytes = New-Object byte[] $length; [void]$hwView.ReadArray(4, $bytes, 0, $length)
            $message = [Text.Encoding]::UTF8.GetString($bytes) | ConvertFrom-Json
            if ($message.error) { $d.hwError = $message.error }
            elseif (([DateTime]::UtcNow.Ticks - [long]$message.t) -lt 100000000) { $hw = $message }
        }
    } catch {}
    if ($tick % 3 -eq 0 -or $hw) {
        $temps = @()
        if ($hw) { $temps += @{ name = 'Processador'; value = [double]$hw.cpu } }
        else {
            # sem o leitor: zona térmica do Windows (aproximada; nem todo PC informa)
            $zones = @(Get-CimInstance Win32_PerfFormattedData_Counters_ThermalZoneInformation | ForEach-Object { [double]$_.Temperature - 273.15 } | Where-Object { $_ -gt 1 -and $_ -lt 125 })
            if ($zones) { $temps += @{ name = 'Zona térmica do Windows (aproximada)'; value = [double]($zones | Measure-Object -Maximum).Maximum } }
        }
        if ($null -ne $d.temp) { $temps += @{ name = $d.gpuName; value = [double]$d.temp } }
        if ($hw) { foreach ($disk in @($hw.disks)) { if ($disk) { $temps += @{ name = "$($disk.name)"; value = [double]$disk.value } } } }
    }
    $d.temps = @($temps)
    $d.hw = [bool]$hw
    $d.card = @{ cpu = $hw.cpu; gpu = $d.temp; ram = $null; vram = $d.vramTemp }
    $tick++; $d.id = $tick
    $sync.data = $d
    Start-Sleep -Milliseconds ([int][Math]::Max(100, 1000 - ($watch.Elapsed.TotalMilliseconds - $start)))
}
'@
$global:DashXaml = @'
<Viewbox xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Stretch="Uniform">
<Grid Width="1240" Height="874" Background="#0B080D" TextElement.Foreground="#F5EFE6" TextElement.FontFamily="Bahnschrift, Segoe UI">
<Grid.RowDefinitions><RowDefinition Height="46"/><RowDefinition Height="310"/><RowDefinition Height="178"/><RowDefinition Height="220"/><RowDefinition Height="120"/></Grid.RowDefinitions>
<Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
<TextBlock Grid.ColumnSpan="6" Text="★ CEBEP  |  MONITOR" FontSize="24" FontWeight="Bold" Foreground="#E2B45C" Margin="14,8,0,0"/>
<TextBlock x:Name="Clock" Grid.Column="6" Grid.ColumnSpan="6" FontSize="18" HorizontalAlignment="Right" Margin="0,12,14,0"/><Border Grid.Row="1" Grid.Column="0" Grid.ColumnSpan="3" Margin="6" Padding="14,10" CornerRadius="14" Background="#F2141016" BorderBrush="#40E2B45C" BorderThickness="1">
<StackPanel><TextBlock Text="PROCESSADOR" Foreground="#E2B45C" FontSize="14" FontWeight="Bold"/><Grid Width="156" Height="156" Margin="0,8,0,6">
<Ellipse Stroke="#2AFFFFFF" StrokeThickness="14"/>
<Ellipse x:Name="CpuRing" Stroke="#3DDC84" StrokeThickness="14" StrokeDashArray="0,1000" RenderTransformOrigin="0.5,0.5"><Ellipse.RenderTransform><RotateTransform Angle="-90"/></Ellipse.RenderTransform></Ellipse>
<TextBlock x:Name="CpuValue" Text="--" FontSize="40" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/></Grid>
<TextBlock x:Name="CpuTemp" Text="Temperatura: --" FontSize="21" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,0,0,4"/>
<TextBlock x:Name="CpuInfo" Text="Lendo..." FontSize="17" HorizontalAlignment="Center"/>
<TextBlock x:Name="CpuSub" Text=" " FontSize="12" Foreground="#B9AFA8" HorizontalAlignment="Center" TextTrimming="CharacterEllipsis"/></StackPanel></Border><Border Grid.Row="1" Grid.Column="3" Grid.ColumnSpan="3" Margin="6" Padding="14,10" CornerRadius="14" Background="#F2141016" BorderBrush="#40E2B45C" BorderThickness="1">
<StackPanel><TextBlock Text="PLACA DE VÍDEO" Foreground="#E2B45C" FontSize="14" FontWeight="Bold"/><Grid Width="156" Height="156" Margin="0,8,0,6">
<Ellipse Stroke="#2AFFFFFF" StrokeThickness="14"/>
<Ellipse x:Name="GpuRing" Stroke="#3DDC84" StrokeThickness="14" StrokeDashArray="0,1000" RenderTransformOrigin="0.5,0.5"><Ellipse.RenderTransform><RotateTransform Angle="-90"/></Ellipse.RenderTransform></Ellipse>
<TextBlock x:Name="GpuValue" Text="--" FontSize="40" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/></Grid>
<TextBlock x:Name="GpuTemp" Text="Temperatura: --" FontSize="21" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,0,0,4"/>
<TextBlock x:Name="GpuInfo" Text="Lendo..." FontSize="17" HorizontalAlignment="Center"/>
<TextBlock x:Name="GpuSub" Text=" " FontSize="12" Foreground="#B9AFA8" HorizontalAlignment="Center" TextTrimming="CharacterEllipsis"/></StackPanel></Border><Border Grid.Row="1" Grid.Column="6" Grid.ColumnSpan="3" Margin="6" Padding="14,10" CornerRadius="14" Background="#F2141016" BorderBrush="#40E2B45C" BorderThickness="1">
<StackPanel><TextBlock Text="MEMÓRIA RAM" Foreground="#E2B45C" FontSize="14" FontWeight="Bold"/><Grid Width="156" Height="156" Margin="0,8,0,6">
<Ellipse Stroke="#2AFFFFFF" StrokeThickness="14"/>
<Ellipse x:Name="RamRing" Stroke="#3DDC84" StrokeThickness="14" StrokeDashArray="0,1000" RenderTransformOrigin="0.5,0.5"><Ellipse.RenderTransform><RotateTransform Angle="-90"/></Ellipse.RenderTransform></Ellipse>
<TextBlock x:Name="RamValue" Text="--" FontSize="40" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/></Grid>
<TextBlock x:Name="RamTemp" Text=" " FontSize="21" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,0,0,4"/>
<TextBlock x:Name="RamInfo" Text="Lendo..." FontSize="17" HorizontalAlignment="Center"/>
<TextBlock x:Name="RamSub" Text=" " FontSize="12" Foreground="#B9AFA8" HorizontalAlignment="Center" TextTrimming="CharacterEllipsis"/></StackPanel></Border><Border Grid.Row="1" Grid.Column="9" Grid.ColumnSpan="3" Margin="6" Padding="14,10" CornerRadius="14" Background="#F2141016" BorderBrush="#40E2B45C" BorderThickness="1">
<StackPanel><TextBlock Text="MEMÓRIA DE VÍDEO" Foreground="#E2B45C" FontSize="14" FontWeight="Bold"/><Grid Width="156" Height="156" Margin="0,8,0,6">
<Ellipse Stroke="#2AFFFFFF" StrokeThickness="14"/>
<Ellipse x:Name="VramRing" Stroke="#3DDC84" StrokeThickness="14" StrokeDashArray="0,1000" RenderTransformOrigin="0.5,0.5"><Ellipse.RenderTransform><RotateTransform Angle="-90"/></Ellipse.RenderTransform></Ellipse>
<TextBlock x:Name="VramValue" Text="--" FontSize="40" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/></Grid>
<TextBlock x:Name="VramTemp" Text=" " FontSize="21" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,0,0,4"/>
<TextBlock x:Name="VramInfo" Text="Lendo..." FontSize="17" HorizontalAlignment="Center"/>
<TextBlock x:Name="VramSub" Text=" " FontSize="12" Foreground="#B9AFA8" HorizontalAlignment="Center" TextTrimming="CharacterEllipsis"/></StackPanel></Border><Border Grid.Row="2" Grid.Column="0" Grid.ColumnSpan="4" Margin="6" Padding="14,10" CornerRadius="14" Background="#F2141016" BorderBrush="#40E2B45C" BorderThickness="1">
<StackPanel><TextBlock Text="PROCESSADOR: ÚLTIMOS 2 MINUTOS" Foreground="#E2B45C" FontSize="14" FontWeight="Bold"/><TextBlock x:Name="CpuGText" Text=" " FontSize="13" Margin="0,2,0,4"/>
<Border Background="#14FFFFFF" CornerRadius="6"><Canvas Width="380" Height="100" ClipToBounds="True">
<Line X1="0" X2="380" Y1="25" Y2="25" Stroke="#18FFFFFF"/><Line X1="0" X2="380" Y1="50" Y2="50" Stroke="#18FFFFFF"/><Line X1="0" X2="380" Y1="75" Y2="75" Stroke="#18FFFFFF"/>
<Polyline x:Name="CpuGLine" Stroke="#E2B45C" StrokeThickness="2"/></Canvas></Border></StackPanel></Border><Border Grid.Row="2" Grid.Column="4" Grid.ColumnSpan="4" Margin="6" Padding="14,10" CornerRadius="14" Background="#F2141016" BorderBrush="#40E2B45C" BorderThickness="1">
<StackPanel><TextBlock Text="PLACA DE VÍDEO: ÚLTIMOS 2 MINUTOS" Foreground="#E2B45C" FontSize="14" FontWeight="Bold"/><TextBlock x:Name="GpuGText" Text=" " FontSize="13" Margin="0,2,0,4"/>
<Border Background="#14FFFFFF" CornerRadius="6"><Canvas Width="380" Height="100" ClipToBounds="True">
<Line X1="0" X2="380" Y1="25" Y2="25" Stroke="#18FFFFFF"/><Line X1="0" X2="380" Y1="50" Y2="50" Stroke="#18FFFFFF"/><Line X1="0" X2="380" Y1="75" Y2="75" Stroke="#18FFFFFF"/>
<Polyline x:Name="GpuGLine" Stroke="#E2B45C" StrokeThickness="2"/></Canvas></Border></StackPanel></Border><Border Grid.Row="2" Grid.Column="8" Grid.ColumnSpan="4" Margin="6" Padding="14,10" CornerRadius="14" Background="#F2141016" BorderBrush="#40E2B45C" BorderThickness="1">
<StackPanel><TextBlock Text="REDE" Foreground="#E2B45C" FontSize="14" FontWeight="Bold"/><TextBlock x:Name="NetText" Text=" " FontSize="13" Margin="0,2,0,4"/>
<Border Background="#14FFFFFF" CornerRadius="6"><Canvas Width="380" Height="100" ClipToBounds="True">
<Line X1="0" X2="380" Y1="25" Y2="25" Stroke="#18FFFFFF"/><Line X1="0" X2="380" Y1="50" Y2="50" Stroke="#18FFFFFF"/><Line X1="0" X2="380" Y1="75" Y2="75" Stroke="#18FFFFFF"/>
<Polyline x:Name="NetLine" Stroke="#E2B45C" StrokeThickness="2"/><Polyline x:Name="NetUp" Stroke="#4DA3FF" StrokeThickness="2"/></Canvas></Border></StackPanel></Border><Border Grid.Row="3" Grid.Column="0" Grid.ColumnSpan="4" Margin="6" Padding="14,10" CornerRadius="14" Background="#F2141016" BorderBrush="#40E2B45C" BorderThickness="1">
<StackPanel><TextBlock Text="NÚCLEOS E THREADS" Foreground="#E2B45C" FontSize="14" FontWeight="Bold"/><UniformGrid x:Name="Cores" Rows="1" Height="160" Margin="0,8,0,0"/></StackPanel></Border><Border Grid.Row="3" Grid.Column="4" Grid.ColumnSpan="4" Margin="6" Padding="14,10" CornerRadius="14" Background="#F2141016" BorderBrush="#40E2B45C" BorderThickness="1">
<StackPanel><TextBlock Text="DISCOS" Foreground="#E2B45C" FontSize="14" FontWeight="Bold"/><StackPanel x:Name="Disks" Margin="0,4,0,0"/></StackPanel></Border><Border Grid.Row="3" Grid.Column="8" Grid.ColumnSpan="4" Margin="6" Padding="14,10" CornerRadius="14" Background="#F2141016" BorderBrush="#40E2B45C" BorderThickness="1">
<StackPanel><TextBlock Text="PROGRAMAS QUE MAIS USAM" Foreground="#E2B45C" FontSize="14" FontWeight="Bold"/><Grid Margin="0,6,0,0"><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions><TextBlock x:Name="TopCpu" FontSize="13" LineHeight="21"/><TextBlock x:Name="TopRam" Grid.Column="1" FontSize="13" LineHeight="21"/></Grid></StackPanel></Border><Border Grid.Row="4" Grid.Column="0" Grid.ColumnSpan="12" Margin="6" Padding="14,10" CornerRadius="14" Background="#F2141016" BorderBrush="#40E2B45C" BorderThickness="1">
<StackPanel><TextBlock Text="TEMPERATURAS" Foreground="#E2B45C" FontSize="14" FontWeight="Bold"/><WrapPanel x:Name="Temps" Margin="0,8,0,0"/></StackPanel></Border>
</Grid></Viewbox>
'@
$global:DashViews = @(); $global:DashWindow = $null; $global:Sync = $null; $global:Closing = $false
$global:DashHist = @{ cpu = @(); gpu = @(); down = @(); up = @() }; $global:DashId = 0

function global:Start-Sampler {
    if ($global:Sync -and $global:Sync.run) { return }
    $global:Sync = [hashtable]::Synchronized(@{ run = $true })
    $global:DashId = 0
    if ($global:DashShell) { $global:DashShell.Dispose() }
    $global:DashShell = [PowerShell]::Create()
    [void]$global:DashShell.AddScript($global:SamplerScript).AddArgument($global:Sync)
    [void]$global:DashShell.BeginInvoke()
    if (-not $global:DashTimer) {
        $global:DashTimer = New-Object Windows.Threading.DispatcherTimer
        $global:DashTimer.Interval = [TimeSpan]::FromMilliseconds(400)
        $global:DashTimer.Add_Tick({ try { Update-Dashboards } catch {} })
    }
    $global:DashTimer.Start()
}
function global:New-Dashboard { [Windows.Markup.XamlReader]::Parse($global:DashXaml) }
function global:Get-LoadColor([double]$v) { if ($v -ge 90) { '#FF4D4D' } elseif ($v -ge 70) { '#F5A524' } else { '#3DDC84' } }
function global:Set-Ring($View, [string]$Name, $Value, [string]$Info, [string]$Sub) {
    $ring = $View.FindName("${Name}Ring"); $dash = New-Object Windows.Media.DoubleCollection
    $v = if ($null -eq $Value) { 0.0 } else { [Math]::Max(0.0, [Math]::Min(100.0, [double]$Value)) }
    $dash.Add($v / 100 * [Math]::PI * 142 / 14); $dash.Add(1000); $ring.StrokeDashArray = $dash
    $ring.Stroke = Get-LoadColor $v
    $View.FindName("${Name}Value").Text = if ($null -eq $Value) { '--' } else { '{0:N0}%' -f $v }
    $View.FindName("${Name}Info").Text = $Info; $View.FindName("${Name}Sub").Text = $Sub
}
function global:Set-Line($Line, $Values, [double]$Max) {
    $points = New-Object Windows.Media.PointCollection; $list = @($Values); $n = $list.Count
    for ($i = 0; $i -lt $n; $i++) { $points.Add((New-Object Windows.Point((380 - ($n - 1 - $i) * 380 / 119), (99 - [Math]::Min(1.0, $list[$i] / $Max) * 97)))) }
    $Line.Points = $points
}
function global:Update-Dashboards {
    $global:DashViews = @($global:DashViews | Where-Object { $_.Parent })
    if (-not $global:DashViews.Count) { $global:Sync.run = $false; $global:DashTimer.Stop(); return }
    $d = $global:Sync.data
    if (-not $d -or $d.id -eq $global:DashId) { return }
    $global:DashId = $d.id
    foreach ($k in 'cpu', 'gpu', 'down', 'up') { $global:DashHist[$k] = @($global:DashHist[$k] + [double]$d[$k] | Select-Object -Last 120) }
    $peak = [double](@($global:DashHist.down + $global:DashHist.up + 102400) | Measure-Object -Maximum).Maximum
    foreach ($view in $global:DashViews) {
        $up = if ($d.uptime) { '{0}d {1:00}h{2:00}' -f $d.uptime.Days, $d.uptime.Hours, $d.uptime.Minutes } else { '--' }
        $view.FindName('Clock').Text = "PC ligado há $up     $(Get-Date -Format 'HH:mm:ss')"
        Set-Ring $view 'Cpu' $d.cpu $(if ($d.clock) { '{0:N2} GHz' -f $d.clock } else { ' ' }) "$($d.cpuName)"
        $gpuInfo = @($(if ($null -ne $d.power) { '{0:N0} W' -f $d.power }), $(if ($null -ne $d.clockGpu) { '{0:N0} MHz' -f $d.clockGpu }), $(if ($null -ne $d.fan) { 'Fan {0:N0}%' -f $d.fan })) | Where-Object { $_ }
        Set-Ring $view 'Gpu' $d.gpu $(if ($gpuInfo) { $gpuInfo -join '  ·  ' } else { ' ' }) "$($d.gpuName)"
        if ($d.ramTotal) { Set-Ring $view 'Ram' (100 * $d.ramUsed / $d.ramTotal) "$(Format-Bytes $d.ramUsed) de $(Format-Bytes $d.ramTotal)" "Livre: $(Format-Bytes ($d.ramTotal - $d.ramUsed))" }
        if ($d.vramTotal) { Set-Ring $view 'Vram' (100 * $d.vramUsed / $d.vramTotal) "$(Format-Bytes $d.vramUsed) de $(Format-Bytes $d.vramTotal)" "Livre: $(Format-Bytes ($d.vramTotal - $d.vramUsed))" }
        else { Set-Ring $view 'Vram' $null 'Indisponível' 'O driver não informa este dado' }
        Set-Line $view.FindName('CpuGLine') $global:DashHist.cpu 100
        Set-Line $view.FindName('GpuGLine') $global:DashHist.gpu 100
        foreach ($k in @(@('Cpu', 'cpu'), @('Gpu', 'gpu'))) {
            $m = $global:DashHist[$k[1]] | Measure-Object -Average -Maximum
            $view.FindName("$($k[0])GText").Text = 'Média {0:N0}%   Pico {1:N0}%' -f $m.Average, $m.Maximum
        }
        Set-Line $view.FindName('NetLine') $global:DashHist.down $peak
        Set-Line $view.FindName('NetUp') $global:DashHist.up $peak
        $view.FindName('NetText').Text = "▼ $(Format-Bytes ([double]$d.down))/s (dourado)    ▲ $(Format-Bytes ([double]$d.up))/s (azul)"
        $cores = $view.FindName('Cores'); $loads = @($d.cores)
        if ($cores.Children.Count -ne $loads.Count) {
            $cores.Children.Clear()
            foreach ($x in $loads) { [void]$cores.Children.Add((New-Object Windows.Controls.Border -Property @{ VerticalAlignment = 'Bottom'; Margin = '1,0'; CornerRadius = '3,3,0,0'; Height = 3 })) }
        }
        for ($i = 0; $i -lt $loads.Count; $i++) { $cores.Children[$i].Height = 3 + $loads[$i] * 1.55; $cores.Children[$i].Background = Get-LoadColor $loads[$i] }
        $disks = $view.FindName('Disks'); $disks.Children.Clear()
        $disks.ToolTip = "$($global:Sync.health)"
        $many = @($d.disks).Count -gt 4
        foreach ($disk in @($d.disks) | Select-Object -First 6) {
            $used = 100 - 100 * $disk.free / $disk.size
            $text = "$($disk.name)  $(Format-Bytes $disk.free) livres de $(Format-Bytes $disk.size)  ·  ativo $([int]$disk.busy)%"
            if (-not $many) { $text += "`nLendo $(Format-Bytes $disk.read)/s   Gravando $(Format-Bytes $disk.write)/s" }
            [void]$disks.Children.Add((New-Object Windows.Controls.TextBlock -Property @{ Text = $text; FontSize = 12; Margin = '0,3,0,2' }))
            $track = New-Object Windows.Controls.Border -Property @{ Width = 370; Height = 6; CornerRadius = 3; Background = '#2AFFFFFF'; HorizontalAlignment = 'Left' }
            $track.Child = New-Object Windows.Controls.Border -Property @{ Width = (370 * $used / 100); CornerRadius = 3; Background = (Get-LoadColor $used); HorizontalAlignment = 'Left' }
            [void]$disks.Children.Add($track)
        }
        $view.FindName('TopCpu').Text = "PROCESSADOR`n" + (($d.topCpu | ForEach-Object { '{0:N1}%  {1}' -f $_.Cpu, $(if ($_.Name.Length -gt 16) { $_.Name.Substring(0, 16) } else { $_.Name }) }) -join "`n")
        $view.FindName('TopRam').Text = "MEMÓRIA`n" + (($d.topRam | ForEach-Object { "$(Format-Bytes $_.Ram)  $(if ($_.Name.Length -gt 14) { $_.Name.Substring(0, 14) } else { $_.Name })" }) -join "`n")
    }
}
function global:Show-SecondScreen {
    if ($global:DashWindow) { $global:DashWindow.Activate(); return }
    $w = New-Object Windows.Window
    $w.Title = 'CEBEP | Monitor'; $w.Background = '#0B080D'; $w.WindowStyle = 'None'; $w.Width = 1240; $w.Height = 720; $w.Icon = $global:Win.Icon
    $view = New-Dashboard; $w.Content = $view
    $screen = [System.Windows.Forms.Screen]::AllScreens | Where-Object { -not $_.Primary } | Select-Object -First 1
    if ($screen) {
        $scale = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds.Width / [Windows.SystemParameters]::PrimaryScreenWidth
        $w.WindowStartupLocation = 'Manual'; $w.Left = $screen.WorkingArea.Left / $scale + 20; $w.Top = $screen.WorkingArea.Top / $scale + 20
    }
    $w.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Escape') { $s.Close() } })
    $w.Add_MouseDoubleClick({ param($s, $e) $s.WindowState = if ($s.WindowState -eq 'Maximized') { 'Normal' } else { 'Maximized' } })
    $w.Add_MouseLeftButtonDown({ param($s, $e) if ($s.WindowState -eq 'Normal' -and $e.ClickCount -eq 1) { $s.DragMove() } })
    $w.Add_Closed({ $global:DashViews = @($global:DashViews | Where-Object { $_ -ne $global:DashWindow.Content }); $global:DashWindow = $null; if (-not $global:Closing) { Set-Pref 'painel2' 0 } })
    $global:DashWindow = $w; $global:DashViews += $view
    Start-Sampler
    $w.Show(); $w.WindowState = 'Maximized'
    Set-Pref 'painel2' 1
}
function global:Show-MonitorView {
    $bar = New-Object Windows.Controls.WrapPanel; $bar.Margin = '0,0,0,10'; [void]$global:Body.Children.Add($bar)
    [void](New-Btn $bar 'Tela cheia no 2º monitor' { Show-SecondScreen } (Col '#B3132B'))
    [void](New-Btn $bar 'Temperatura' { Set-AdminMode })
    [void](New-Btn $bar 'Copiar ficha do PC' { if ($global:Sync.sheet) { [Windows.Clipboard]::SetText($global:Sync.sheet); Set-UiStatus 'Ficha copiada.' } })
    [void](New-Btn $bar 'Exportar ficha' { if ($global:Sync.sheet) { $global:Sync.sheet | Set-Content -LiteralPath (Join-Path ([Environment]::GetFolderPath('Desktop')) 'ficha-do-pc.txt') -Encoding UTF8; Set-UiStatus 'Salva na Área de Trabalho.' } })
    [void](New-Text $global:Body 'Na tela cheia: duplo clique alterna o tamanho e Esc fecha. Passe o mouse nos discos para ver a saúde.' 12 (Col '#C9B8AE'))
    $view = New-Dashboard; [void]$global:Body.Children.Add($view); $global:DashViews += $view
    $global:DashId = 0
    Start-Sampler
}
$Win.Add_Closing({ param($s, $e) if (-not $e.Cancel) { $global:Closing = $true; if ($global:DashWindow) { $global:DashWindow.Close() }; if ($global:Sync) { $global:Sync.run = $false } } })
$Win.Add_ContentRendered({ if ("$(Get-Pref 'painel2')" -eq '1' -and ($global:IsAdmin -or -not $global:Cfg.off.monitor)) { Show-SecondScreen } })

# ---- Jogos: todas as lojas, todos os discos, com capas ----
function global:Get-Games {
    $found = New-Object Collections.ArrayList; $seen = @{}
    $add = {
        param($Name, $Store, $Path, $Id)
        if (-not $Name -or -not $Path) { return }
        $clean = "$Path".Trim('"').Replace('/', '\').TrimEnd('\')
        if ($clean.Length -lt 4 -or $seen[$clean] -or -not (Test-Path -LiteralPath $clean)) { return }
        if ($Name -match 'Redistributable|Steamworks|Proton|Steam Linux|SteamVR|Soundtrack|Launcher$|^Battle\.net$|^EA app$|Social Club|Riot Client') { return }
        $seen[$clean] = $true
        [void]$found.Add(@{ Name = "$Name"; Store = $Store; Path = $clean; Id = "$Id" })
    }
    $drives = @([IO.DriveInfo]::GetDrives() | Where-Object { $_.IsReady -and $_.DriveType -in 'Fixed', 'Removable' } | ForEach-Object { $_.RootDirectory.FullName })
    # Steam: bibliotecas registradas e qualquer pasta steamapps até dois níveis em cada disco
    $libs = @()
    try {
        $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction Stop).SteamPath
        $libs += $steam
        $libs += [regex]::Matches((Get-Content -Raw "$steam\steamapps\libraryfolders.vdf" -ErrorAction Stop), '"path"\s+"([^"]+)"') | ForEach-Object { $_.Groups[1].Value.Replace('\\', '\') }
    } catch {}
    foreach ($drive in $drives) { $libs += Get-Item "${drive}steamapps", "${drive}*\steamapps", "${drive}*\*\steamapps" -ErrorAction SilentlyContinue | ForEach-Object { $_.Parent.FullName } }
    foreach ($lib in $libs | ForEach-Object { "$_".Replace('/', '\').TrimEnd('\') } | Where-Object { $_ } | Sort-Object -Unique) {
        foreach ($f in Get-ChildItem "$lib\steamapps\appmanifest_*.acf" -ErrorAction SilentlyContinue) {
            $t = Get-Content -Raw -Encoding UTF8 $f.FullName
            $name = [regex]::Match("$t", '"name"\s+"([^"]+)"').Groups[1].Value
            $dir = [regex]::Match("$t", '"installdir"\s+"([^"]+)"').Groups[1].Value
            if ($dir) { & $add $name 'Steam' "$lib\steamapps\common\$dir" ($f.BaseName -replace 'appmanifest_') }
        }
    }
    foreach ($f in Get-ChildItem "$env:ProgramData\Epic\EpicGamesLauncher\Data\Manifests\*.item" -ErrorAction SilentlyContinue) {
        try { $j = Get-Content -Raw -Encoding UTF8 $f.FullName | ConvertFrom-Json; & $add $j.DisplayName 'Epic' $j.InstallLocation } catch {}
    }
    foreach ($store in @(@('GOG', 'GOG.com\Games', 'path'), @('EA', 'EA Games', 'Install Dir'), @('Ubisoft', 'Ubisoft\Launcher\Installs', 'InstallDir'), @('Rockstar', 'Rockstar Games', 'InstallFolder'))) {
        foreach ($key in Get-ChildItem "HKLM:\SOFTWARE\WOW6432Node\$($store[1])" -ErrorAction SilentlyContinue) {
            $v = Get-ItemProperty $key.PSPath
            $path = "$($v.($store[2]))"
            if ($path) { & $add $(if ($v.gameName) { $v.gameName } elseif ($store[0] -eq 'Rockstar') { $key.PSChildName } else { Split-Path ($path.TrimEnd('\', '/')) -Leaf }) $store[0] $path }
        }
    }
    foreach ($app in Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue) {
        if ($app.Publisher -match 'Blizzard|Riot Games|Rockstar|Electronic Arts|Ubisoft') { & $add $app.DisplayName ($app.Publisher -replace ',?\s*(Entertainment|Games|Inc\.?).*') $app.InstallLocation }
    }
    foreach ($drive in $drives) {
        foreach ($dir in Get-Item "${drive}XboxGames\*" -ErrorAction SilentlyContinue | Where-Object PSIsContainer) { & $add $dir.Name 'Xbox' $dir.FullName }
        foreach ($dir in Get-Item "${drive}Games\*", "${drive}Jogos\*" -ErrorAction SilentlyContinue | Where-Object PSIsContainer) {
            if ((Test-Path -LiteralPath (Join-Path $dir.FullName 'steamapps')) -or -not (Get-ChildItem -LiteralPath $dir.FullName -Filter '*.exe' -Recurse -Depth 1 -ErrorAction SilentlyContinue | Select-Object -First 1)) { continue }
            & $add $dir.Name 'Pasta' $dir.FullName
        }
    }
    foreach ($path in @(Get-Pref 'jogos_manuais')) { if ($path) { & $add (Split-Path $path -Leaf) 'Manual' $path } }
    $found | Sort-Object { $_.Name }
}
$global:CoverScript = @'
param($sync, $games, $folder, $steamCache)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
function plain($text) { ("$text".ToLowerInvariant() -replace '[^\p{L}\p{Nd}]', '') }
foreach ($g in $games) {
    $file = Join-Path $folder "$($g.Key).jpg"
    if (Test-Path -LiteralPath $file) { continue }
    try {
        $id = $g.Id
        if (-not $id) {
            $hit = (Invoke-RestMethod "https://store.steampowered.com/api/storesearch/?term=$([Uri]::EscapeDataString($g.Name))&cc=us&l=en" -TimeoutSec 10).items | Where-Object { (plain $_.name) -eq (plain $g.Name) } | Select-Object -First 1
            $id = $hit.id
        }
        if (-not $id) { continue }
        if ($steamCache) {
            $local = @(Get-Item "$steamCache\${id}_library_600x900.jpg" -ErrorAction SilentlyContinue) + @(Get-ChildItem "$steamCache\$id" -Recurse -Filter 'library_600x900.jpg' -ErrorAction SilentlyContinue) | Select-Object -First 1
            if ($local) { Copy-Item -LiteralPath $local.FullName -Destination $file; continue }
        }
        $urls = @("https://cdn.cloudflare.steamstatic.com/steam/apps/$id/library_600x900.jpg", "https://shared.cloudflare.steamstatic.com/store_item_assets/steam/apps/$id/library_600x900.jpg", "https://cdn.cloudflare.steamstatic.com/steam/apps/$id/header.jpg")
        $ok = $false
        foreach ($url in $urls) { try { Invoke-WebRequest $url -OutFile "$file.tmp" -UseBasicParsing -TimeoutSec 10; $ok = $true; break } catch {} }
        if (-not $ok) {
            $url = (Invoke-RestMethod "https://store.steampowered.com/api/appdetails?appids=$id&filters=basic" -TimeoutSec 10)."$id".data.header_image
            if ($url) { Invoke-WebRequest $url -OutFile "$file.tmp" -UseBasicParsing -TimeoutSec 10; $ok = $true }
        }
        if ($ok) { Move-Item -LiteralPath "$file.tmp" -Destination $file -Force }
    } catch {}
}
'@
function global:Set-Cover($Image, [string]$File) {
    try {
        if (-not (Test-Path -LiteralPath $File)) { return $false }
        $bmp = New-Object Windows.Media.Imaging.BitmapImage
        $bmp.BeginInit(); $bmp.CacheOption = 'OnLoad'; $bmp.DecodePixelWidth = 300; $bmp.UriSource = [Uri]$File; $bmp.EndInit()
        $Image.Source = $bmp; return $true
    } catch { Remove-Item -LiteralPath $File -Force -ErrorAction SilentlyContinue; return $false }
}
function global:New-GameCard($Parent, $Game, [string]$File) {
    $card = New-Object Windows.Controls.Border -Property @{ Width = 164; Margin = '0,0,12,12'; Padding = '6'; CornerRadius = 10; Background = (Col '#F0261014'); BorderThickness = 1; BorderBrush = '#30FFFFFF' }
    $stack = New-Object Windows.Controls.StackPanel; $card.Child = $stack
    $art = New-Object Windows.Controls.Grid -Property @{ Width = 150; Height = 225; Background = '#FF17131A' }
    [void]$art.Children.Add((New-Object Windows.Controls.TextBlock -Property @{ Text = $Game.Name; Foreground = '#E2B45C'; FontSize = 17; TextWrapping = 'Wrap'; TextAlignment = 'Center'; VerticalAlignment = 'Center'; Margin = '8' }))
    $image = New-Object Windows.Controls.Image -Property @{ Stretch = 'Uniform' }
    $back = New-Object Windows.Controls.Border; $back.Child = $image; [void]$art.Children.Add($back)
    [void]$stack.Children.Add($art)
    [void]$stack.Children.Add((New-Object Windows.Controls.TextBlock -Property @{ Text = $Game.Name; Foreground = '#F5EFE6'; FontSize = 13; TextTrimming = 'CharacterEllipsis'; Margin = '0,6,0,0'; ToolTip = "$($Game.Name)`n$($Game.Path)" }))
    [void]$stack.Children.Add((New-Object Windows.Controls.TextBlock -Property @{ Text = "$($Game.Store)  ·  $($Game.Path.Substring(0, 2))"; Foreground = '#C9B8AE'; FontSize = 11 }))
    $row = New-Object Windows.Controls.WrapPanel; [void]$stack.Children.Add($row)
    $path = $Game.Path; $id = $Game.Id
    if ($Game.Store -eq 'Steam') { [void](New-Btn $row 'Jogar' { Start-Process "steam://rungameid/$id" }.GetNewClosure() (Col '#B3132B')) }
    else { [void](New-Btn $row 'Abrir' { Start-Process explorer.exe "`"$path`"" }.GetNewClosure()) }
    [void](New-Btn $row 'Runtimes' { $global:TargetPath = $path; Show-Page 'runtimes' }.GetNewClosure())
    if ($Game.Store -eq 'Steam') {
        $shader = Join-Path (Split-Path (Split-Path $path)) "shadercache\$id"
        [void](New-Btn $row 'Shaders' { if (Ask "Apagar o cache de shaders?`n$shader") { [int64]$n = 0; [int64]$s = 0; [int64]$k = 0; Clear-FolderContentsSafe -Path $shader -DeletedFiles ([ref]$n) -DeletedBytes ([ref]$s) -Skipped ([ref]$k); Set-UiStatus "Removidos: $n arquivo(s) de shader." } }.GetNewClosure())
    }
    [void](New-Btn $row 'Ocultar' { Set-Pref 'jogos_ocultos' @(@(Get-Pref 'jogos_ocultos') + $path); Show-Page 'games' }.GetNewClosure())
    [void]$Parent.Children.Add($card)
    if (-not (Set-Cover $image $File)) { $global:PendingCovers += @{ Image = $image; File = $File } }
}
function global:Show-GamesView {
    if ($null -eq $global:GameList) { Set-UiStatus 'Procurando jogos em todos os discos...'; $global:GameList = @(Get-Games) }
    $hidden = @(Get-Pref 'jogos_ocultos')
    $games = @($global:GameList | Where-Object { $hidden -notcontains $_.Path })
    $bar = New-Object Windows.Controls.WrapPanel; $bar.Margin = '0,0,0,12'; [void]$global:Body.Children.Add($bar)
    [void](New-Btn $bar 'Procurar de novo' { $global:GameList = $null; Show-Page 'games' } (Col '#B3132B'))
    [void](New-Btn $bar 'Adicionar pasta de jogo' {
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        if ($dlg.ShowDialog() -eq 'OK') { Set-Pref 'jogos_manuais' @(@(Get-Pref 'jogos_manuais') + $dlg.SelectedPath); $global:GameList = $null; Show-Page 'games' }
    })
    [void](New-Btn $bar 'Mostrar ocultos' { Set-Pref 'jogos_ocultos' ''; Show-Page 'games' })
    [void](New-Text $global:Body "$($games.Count) jogo(s) encontrado(s). As capas são baixadas da Steam pelo nome ou código do jogo." 13 (Col '#C9B8AE'))
    $grid = New-Wrap
    $folder = Join-Path $global:AppData 'capas'; New-Item -ItemType Directory $folder -Force | Out-Null
    $global:PendingCovers = @(); $jobs = @()
    foreach ($game in $games) {
        $key = if ($game.Store -eq 'Steam') { "steam_$($game.Id)" } else { 'nome_' + ($game.Name -replace '[^\p{L}\p{Nd}]', '_') }
        New-GameCard $grid $game (Join-Path $folder "$key.jpg")
        $jobs += @{ Key = $key; Name = $game.Name; Id = $(if ($game.Store -eq 'Steam') { $game.Id }) }
    }
    if ($global:PendingCovers.Count -and (-not $global:CoverTask -or $global:CoverTask.IsCompleted)) {
        $cache = try { "$((Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction Stop).SteamPath)\appcache\librarycache" } catch { '' }
        $shell = [PowerShell]::Create()
        [void]$shell.AddScript($global:CoverScript).AddArgument($null).AddArgument($jobs).AddArgument($folder).AddArgument($cache)
        $global:CoverTask = $shell.BeginInvoke()
    }
    if (-not $global:CoverTimer) {
        $global:CoverTimer = New-Object Windows.Threading.DispatcherTimer
        $global:CoverTimer.Interval = [TimeSpan]::FromMilliseconds(700)
        $global:CoverTimer.Add_Tick({
            $global:PendingCovers = @($global:PendingCovers | Where-Object { -not (Set-Cover $_.Image $_.File) })
            if (-not $global:PendingCovers.Count -or $global:CoverTask.IsCompleted) { $global:CoverTimer.Stop() }
        })
    }
    if ($global:PendingCovers.Count) { $global:CoverTimer.Start() }
    $top = New-Wrap
    [void](New-Tile $top 'Restaurar DLLs originais' 'Usa o backup da pasta escolhida' "$global:TargetPath" @(@{T='Restaurar'; A={ Restore-Backups }}))
    [void](New-Tile $top 'Versões novas' 'Consulta o GitHub (usa poucos dados)' 'Compara DLSS, FSR e XeSS com o catálogo. Não atualiza sozinho.' @(@{T='Verificar'; A={
        $report = foreach ($c in @(@('dlss', 'NVIDIA/DLSS'), @('fsr', 'GPUOpen-LibrariesAndSDKs/FidelityFX-SDK'), @('xess', 'intel/xess'))) {
            $have = ($global:Packages | Where-Object { $_.Id -eq $c[0] }).Title
            try { "$have  |  último lançamento: $((Invoke-RestMethod "https://api.github.com/repos/$($c[1])/releases/latest" -Headers @{'User-Agent'='CEBEP'} -TimeoutSec 10).tag_name)" } catch { "$have  |  não foi possível consultar" }
        }
        [void][Windows.MessageBox]::Show(($report -join "`n"), 'Versões') }}))
    [void](New-Tile $top 'Drivers de vídeo' 'Sites oficiais' '' @(
        @{T='NVIDIA'; A={ Show-OpenUrl 'https://www.nvidia.com/Download/index.aspx' }},
        @{T='AMD'; A={ Show-OpenUrl 'https://www.amd.com/en/support/download/drivers.html' }}))
}

# ---- Login (Firebase Authentication + Realtime Database) ----
function global:Invoke-Fire([string]$Method, [string]$Url, $Body) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $call = @{ Method = $Method; Uri = $Url; TimeoutSec = 20; ContentType = 'application/json; charset=utf-8' }
    if ($null -ne $Body) { $call.Body = [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $Body -Compress)) }
    Invoke-RestMethod @call
}
function global:Invoke-Account([string]$Action, $Body) { Invoke-Fire 'Post' "https://identitytoolkit.googleapis.com/v1/accounts:$($Action)?key=$global:FirebaseKey" $Body }
function global:Invoke-Db([string]$Method, [string]$Path, $Body) {
    $result = Invoke-Fire $Method "$global:FirebaseDb/$Path.json?auth=$($global:Session.idToken)" $Body
    if ($result -is [string] -and $result.Trim() -eq 'null') { return $null }
    return $result
}

function global:Get-FireError($Problem) {
    $body = "$($Problem.ErrorDetails.Message)"
    if (-not $body) { try { $stream = $Problem.Exception.Response.GetResponseStream(); $stream.Position = 0; $body = (New-Object IO.StreamReader($stream)).ReadToEnd() } catch {} }
    $code = [regex]::Match($body, '"message"\s*:\s*"([^"]+)"').Groups[1].Value
    switch -Regex ($code) {
        'OPERATION_NOT_ALLOWED|CONFIGURATION_NOT_FOUND|PASSWORD_LOGIN_DISABLED' { return 'Ative o login por E-mail/senha no Firebase (Authentication > Método de login).' }
        'EMAIL_EXISTS' { return 'Este e-mail já tem conta. Use Entrar ou Esqueci a senha.' }
        'INVALID_LOGIN_CREDENTIALS|INVALID_PASSWORD|EMAIL_NOT_FOUND' { return 'E-mail ou senha incorretos.' }
        'INVALID_EMAIL' { return 'E-mail inválido.' }
        'WEAK_PASSWORD|PASSWORD_DOES_NOT_MEET' { return 'Senha fraca para as regras do Firebase. Use uma maior, com números e símbolos.' }
        'TOO_MANY_ATTEMPTS' { return 'Muitas tentativas. Aguarde alguns minutos.' }
    }
    if ($code) { return "Firebase: $code" }
    return $Problem.Exception.Message
}
function global:Register-User([string]$Email, [string]$Name, [string]$Password, [string]$Invite) {
    $Invite = Format-Invite $Invite
    if ($Name -notmatch '^[A-Za-z0-9_]{3,20}$') { throw 'Username: 3 a 20 letras, números ou _.' }
    if ($Password.Length -lt 8) { throw 'A senha precisa de pelo menos 8 caracteres.' }
    $Email = $Email.ToLowerInvariant()
    $login = @{ email = $Email; password = $Password; returnSecureToken = $true }
    $fresh = $true
    try { $global:Session = Invoke-Account 'signUp' $login }
    catch {
        $reason = Get-FireError $_
        if ($reason -notmatch 'já tem conta') { throw $reason }
        # conta criada pela metade numa tentativa anterior: completa o cadastro
        try { $global:Session = Invoke-Account 'signInWithPassword' $login } catch { throw $reason }
        $fresh = $false
        if (Invoke-Db 'Get' "users/$($global:Session.localId)") { Use-Invite $Invite; return }
    }
    # confere o código antes de criar o perfil, para não deixar cadastro pela metade
    try { [void](Get-Invite $Invite) }
    catch {
        if ($fresh) { Invoke-Account 'delete' @{ idToken = $global:Session.idToken } | Out-Null }
        throw
    }
    try { Invoke-Db 'Put' "usernames/$($Name.ToLower())" $global:Session.localId | Out-Null } catch {}
    try { Invoke-Db 'Put' "users/$($global:Session.localId)" @{ username = $Name; email = $Email } | Out-Null }
    catch {
        if ($fresh) { Invoke-Account 'delete' @{ idToken = $global:Session.idToken } | Out-Null }
        throw 'Username em uso, ou as regras do banco não foram publicadas.'
    }
    Use-Invite $Invite
}
# ---- Códigos de convite ----
function global:Format-Invite([string]$Invite) {
    $c = "$Invite".Trim().ToUpperInvariant()
    if ($c -notmatch '^CEBEP_URSS_CODIGO_[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$') { throw 'Informe o código de convite completo (começa com CEBEP_URSS_CODIGO_).' }
    return $c
}
function global:Get-Invite([string]$Invite) {
    $info = Invoke-Db 'Get' "invites/$Invite"
    if (-not $info) { throw 'Código de convite inválido.' }
    if ($info.usedBy -and $info.usedBy -ne $global:Session.localId) { throw 'Este código já foi usado.' }
    return $info
}
function global:Use-Invite([string]$Invite) {
    $Invite = Format-Invite $Invite
    $id = $global:Session.localId
    # não gasta o código de quem já tem acesso ou está bloqueado
    $until = "$(Invoke-Db 'Get' "access/$id")"
    if ($until -eq 'vitalicio' -or ($until -and [long]$until -gt [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds())) { return }
    if ($until -eq '0') { throw 'Conta bloqueada. Fale com um administrador.' }
    $info = Get-Invite $Invite
    if (-not $info.usedBy) {
        Invoke-Db 'Patch' "invites/$Invite" @{ usedBy = $id; usedAt = @{ '.sv' = 'timestamp' } } | Out-Null
        $info = Get-Invite $Invite
    }
    Invoke-Db 'Put' "claims/$id" $Invite | Out-Null
    $value = if ([int]$info.days -eq 0) { 'vitalicio' } else { [long]$info.usedAt + [long]$info.days * 86400000 }
    Invoke-Db 'Put' "access/$id" $value | Out-Null
}
function global:Test-Access {
    $id = $global:Session.localId
    $global:IsAdmin = (Invoke-Db 'Get' "admins/$id") -eq $true
    if ($global:IsAdmin) { $global:Until = 'vitalicio'; return $true }
    $until = Invoke-Db 'Get' "access/$id"
    $global:Until = "$until"
    if ("$until" -eq 'vitalicio') { return $true }
    return ([int64]$until -gt [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds())
}
# ---- Login memorizado (criptografado pelo Windows para este usuário) ----
function global:Protect-Text([string]$Text) { if ($Text) { ConvertTo-SecureString $Text -AsPlainText -Force | ConvertFrom-SecureString } }
function global:Unprotect-Text([string]$Text) { if ($Text) { [Net.NetworkCredential]::new('', (ConvertTo-SecureString $Text)).Password } }
# muda quando o PC é desligado, reiniciado ou o usuário sai do Windows
function global:Get-WindowsSession {
    $me = (Get-Process -Id $PID).SessionId
    "$((Get-Process explorer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $me } | Sort-Object StartTime | Select-Object -First 1).StartTime.Ticks)"
}
function global:Get-SavedLogin { try { Get-Content -Raw -LiteralPath (Join-Path $global:AppData 'login.json') | ConvertFrom-Json } catch {} }
function global:Save-Login([string]$Email, [string]$Password, [bool]$Remember) {
    try {
        $data = @{ email = $Email; pass = $(if ($Remember) { Protect-Text $Password }); token = (Protect-Text $global:Session.refreshToken); windows = (Get-WindowsSession) }
        New-Item -ItemType Directory $global:AppData -Force | Out-Null
        $data | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $global:AppData 'login.json') -Encoding UTF8
    } catch {}
}
function global:Restore-Session {
    try {
        $saved = Get-SavedLogin
        if (-not $saved.token -or $saved.windows -ne (Get-WindowsSession)) { return $false }
        $r = Invoke-RestMethod -Method Post -TimeoutSec 20 -Uri "https://securetoken.googleapis.com/v1/token?key=$global:FirebaseKey" -Body @{ grant_type = 'refresh_token'; refresh_token = (Unprotect-Text $saved.token) }
        $global:Session = @{ idToken = $r.id_token; localId = $r.user_id; refreshToken = $r.refresh_token }
        return [bool](Test-Access)
    } catch { return $false }
}
function global:Show-Login {
    if (Restore-Session) { return $true }
    [xml]$x = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="CEBEP | Entrar" Width="380" SizeToContent="Height" ResizeMode="NoResize" WindowStartupLocation="CenterScreen" Background="#14080B" FontFamily="Bahnschrift, Segoe UI" FontSize="14">
 <Window.Resources><Style TargetType="TextBlock"><Setter Property="Foreground" Value="#F5EFE6"/><Setter Property="Margin" Value="0,10,0,4"/><Setter Property="TextWrapping" Value="Wrap"/></Style><Style TargetType="Button"><Setter Property="Padding" Value="10,8"/><Setter Property="Margin" Value="0,10,0,0"/></Style></Window.Resources>
 <StackPanel Margin="26">
  <TextBlock Text="★ CEBEP" FontSize="30" Foreground="#E2B45C"/>
  <TextBlock Text="E-mail"/><TextBox x:Name="Email" Padding="6"/>
  <TextBlock Text="Username (só para criar conta)"/><TextBox x:Name="Name" Padding="6"/>
  <TextBlock Text="Senha"/><PasswordBox x:Name="Pass" Padding="6"/>
  <TextBlock Text="Código de convite (para criar conta ou liberar acesso)"/><TextBox x:Name="Invite" Padding="6"/>
  <CheckBox x:Name="Keep" Content="Lembrar e-mail e senha neste PC" Foreground="#F5EFE6" Margin="0,12,0,0" IsChecked="True"/>
  <Button x:Name="Enter" Content="Entrar" IsDefault="True"/><Button x:Name="Create" Content="Criar conta"/><Button x:Name="Reset" Content="Esqueci a senha"/>
  <TextBlock x:Name="Msg"/>
 </StackPanel>
</Window>
'@
    $ui = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $x))
    $email = $ui.FindName('Email'); $name = $ui.FindName('Name'); $pass = $ui.FindName('Pass'); $ui.Icon = $global:Win.Icon
    $msg = $ui.FindName('Msg'); $keep = $ui.FindName('Keep'); $invite = $ui.FindName('Invite')
    $saved = Get-SavedLogin
    if ($saved) { $email.Text = $saved.email; try { $pass.Password = Unprotect-Text $saved.pass } catch {} }
    $finish = {
        if (Test-Access) { Save-Login $email.Text.Trim() $pass.Password ([bool]$keep.IsChecked); $ui.DialogResult = $true }
        else { $msg.Text = 'Conta criada, mas sem acesso liberado. Peça a um administrador e entre de novo.' }
    }.GetNewClosure()
    $ui.FindName('Enter').Add_Click({ try {
        $global:Session = Invoke-Account 'signInWithPassword' @{ email = $email.Text.Trim(); password = $pass.Password; returnSecureToken = $true }
        if ($invite.Text.Trim()) { Use-Invite $invite.Text }
        & $finish } catch { $msg.Text = Get-FireError $_ } }.GetNewClosure())
    $ui.FindName('Create').Add_Click({ try { Register-User $email.Text.Trim() $name.Text.Trim() $pass.Password $invite.Text; & $finish } catch { $msg.Text = Get-FireError $_ } }.GetNewClosure())
    $ui.FindName('Reset').Add_Click({ try { Invoke-Account 'sendOobCode' @{ requestType = 'PASSWORD_RESET'; email = $email.Text.Trim() } | Out-Null; $msg.Text = 'Se o e-mail existir, o link foi enviado.' } catch { $msg.Text = 'Informe um e-mail válido.' } }.GetNewClosure())
    return ($ui.ShowDialog() -eq $true)
}
function global:Set-Access([string]$Id, $Value) {
    try { Invoke-Db 'Put' "access/$Id" $Value | Out-Null; Show-Page 'admin' } catch { Set-UiStatus 'Não autorizado ou sessão expirada. Abra o app de novo.' }
}
function global:Show-AdminView {
    [void](New-Text $global:Body 'Painel admin' 26)
    $wrap = New-Wrap
    try {
        $users = Invoke-Db 'Get' 'users'; $access = Invoke-Db 'Get' 'access'
        foreach ($u in $users.PSObject.Properties) {
            $id = $u.Name; $until = "$($access.$id)"
            $state = if ($until -eq 'vitalicio') { 'Vitalício' } elseif ($until -and [int64]$until -gt 0) { 'Até ' + [DateTimeOffset]::FromUnixTimeMilliseconds([int64]$until).LocalDateTime.ToString('dd/MM/yyyy') } else { 'Sem acesso' }
            [void](New-Tile $wrap $u.Value.username $state $u.Value.email @(
                @{T='30 dias'; A={ Set-Access $id ([DateTimeOffset]::UtcNow.AddDays(30).ToUnixTimeMilliseconds()) }.GetNewClosure()},
                @{T='Vitalício'; A={ Set-Access $id 'vitalicio' }.GetNewClosure()},
                @{T='Bloquear'; A={ Set-Access $id 0 }.GetNewClosure()}))
        }
    } catch { Set-UiStatus 'Não foi possível carregar os usuários.' }
}
$global:PageAuth = ${function:Show-Page}
function global:Show-Page {
    param([string]$Page)
    if ($global:IsBusy -or ($Page -eq 'admin' -and -not $global:IsAdmin)) { return }
    & $global:PageAuth $Page
    if ($Page -eq 'admin') { Show-AdminView }
}
# ---- Tempo de acesso, em RGB, abaixo do nome ----
function global:Get-AccessText([string]$Until, [long]$Now) {
    if ($Until -eq 'vitalicio') { return "ACESSO`nVITALÍCIO" }
    $left = [TimeSpan]::FromMilliseconds([Math]::Max([long]0, [long]$Until - $Now))
    if ($left.TotalMinutes -lt 1) { return "ACESSO`nEXPIRADO" }
    if ($left.TotalDays -ge 1) { return "ACESSO`n$($left.Days) d $($left.Hours) h" }
    return "ACESSO`n$($left.Hours) h $($left.Minutes) min"
}
function global:Show-AccessBadge {
    $rainbow = New-Object Windows.Media.LinearGradientBrush
    $rainbow.StartPoint = '0,0'; $rainbow.EndPoint = '1,0'; $rainbow.SpreadMethod = 'Repeat'
    $i = 0
    foreach ($hex in '#FF2D55', '#FFCC00', '#34E36F', '#00D5FF', '#B45CFF', '#FF2D55') {
        $rainbow.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.ColorConverter]::ConvertFromString($hex), ($i / 5)))); $i++
    }
    $flow = New-Object Windows.Media.TranslateTransform; $rainbow.RelativeTransform = $flow
    Start-Anim $flow ([Windows.Media.TranslateTransform]::XProperty) 0 1 3 -Loop
    $label = New-Object Windows.Controls.TextBlock
    $label.FontSize = 17; $label.FontWeight = 'Bold'; $label.TextAlignment = 'Center'; $label.Foreground = $rainbow
    $label.Text = Get-AccessText $global:Until ([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds())
    $box = New-Object Windows.Controls.Border
    $box.Background = '#E6000000'; $box.BorderBrush = $rainbow; $box.BorderThickness = '2'; $box.CornerRadius = '6'; $box.Padding = '6'; $box.Margin = '0,4,0,12'
    $box.Child = $label
    $global:Badge = $box
    $title = $global:Side.Children | Where-Object { $_ -is [Windows.Controls.TextBlock] -and $_.Text -match 'CEBEP' } | Select-Object -First 1
    $global:Side.Children.Insert($global:Side.Children.IndexOf($title) + 1, $box)
    $global:BadgeTimer = New-Object Windows.Threading.DispatcherTimer
    $global:BadgeTimer.Interval = [TimeSpan]::FromSeconds(30)
    $global:BadgeTimer.Add_Tick({ $label.Text = Get-AccessText $global:Until ([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()) }.GetNewClosure())
    $global:BadgeTimer.Start()
}
# ---- Contas, painel, suporte e extras ----
$global:News = "• Faxina CEBEP: ajustes de privacidade e remoção de apps do Windows`n• Opção de abrir sempre como administrador, com a temperatura ligando sozinha`n• Temperatura do processador lida pelo próprio CEBEP, sem outro programa aberto`n• Temperatura dentro de cada cartão do Monitor, com ativação em um clique`n• Atualização com tela própria e avisos de erro mais claros`n• Temperaturas no Monitor: placa de vídeo, processador ou zona térmica e discos`n• Instale vários programas de uma vez, com pacotes prontos`n• Atualizar tudo, mostrando a lista antes`n• Resumo do PC na tela inicial`n• Alerta de temperatura e histórico de 1 hora no Monitor`n• Antes e depois das otimizações`n• Limpeza semanal opcional e tamanho antes de limpar`n• Saúde dos discos em Ferramentas"
function global:Items($Obj) { if ($Obj) { $Obj.PSObject.Properties } }
function global:Now-Ms { [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() }
function global:Ask-Text([string]$Prompt, [string]$Default = '') { [Microsoft.VisualBasic.Interaction]::InputBox($Prompt, 'CEBEP', $Default) }
function global:Get-Pref([string]$Name) { Get-Content -LiteralPath (Join-Path $global:AppData "$Name.txt") -ErrorAction SilentlyContinue }
function global:Set-Pref([string]$Name, $Value) { New-Item -ItemType Directory $global:AppData -Force | Out-Null; Set-Content -LiteralPath (Join-Path $global:AppData "$Name.txt") $Value }

# 2, 3, 7, 9: verificações no login (se as regras novas faltarem, não trava o app)
$global:Access15 = ${function:Test-Access}
function global:Test-Access {
    $ok = & $global:Access15
    $id = $global:Session.localId
    $global:Cfg = $null; try { $global:Cfg = Invoke-Db 'Get' 'config' } catch {}
    if (-not $global:IsAdmin) {
        if ($global:Cfg.maintenance) { [void][Windows.MessageBox]::Show('App em manutenção. Tente mais tarde.', 'CEBEP'); return $false }
        try {
            if (-not (Invoke-Account 'lookup' @{ idToken = $global:Session.idToken }).users[0].emailVerified) {
                if ([Windows.MessageBox]::Show('Confirme seu e-mail (veja o spam). Reenviar o link?', 'CEBEP', 'YesNo') -eq 'Yes') { Invoke-Account 'sendOobCode' @{ requestType = 'VERIFY_EMAIL'; idToken = $global:Session.idToken } | Out-Null }
                return $false
            }
        } catch {}
    }
    if (-not $ok) { return $false }
    try {
        if (-not (Get-Pref 'pc')) { Set-Pref 'pc' ([guid]::NewGuid().ToString('N')) }
        $pc = "$(Get-Pref 'pc')"
        if (-not $global:IsAdmin) {
            $a = Invoke-Db 'Get' "devices/$id/1"; $b = Invoke-Db 'Get' "devices/$id/2"
            if ($a -ne $pc -and $b -ne $pc) {
                if ($a -and $b) { [void][Windows.MessageBox]::Show('Limite de 2 PCs atingido. Peça a um admin para liberar.', 'CEBEP'); return $false }
                Invoke-Db 'Put' "devices/$id/$(if ($a) { 2 } else { 1 })" $pc | Out-Null
            }
        }
        Invoke-Db 'Post' "history/$id" @{ at = (Now-Ms); pc = $env:COMPUTERNAME } | Out-Null
    } catch {}
    return $true
}
$global:SetAccess15 = ${function:Set-Access}
function global:Set-Access([string]$Id, $Value) {
    try { Invoke-Db 'Post' 'audit' @{ at = (Now-Ms); admin = $global:Session.localId; user = $Id; value = "$Value" } | Out-Null } catch {}
    & $global:SetAccess15 $Id $Value
}
function global:Set-Config([string]$Path, $Value) {
    try { Invoke-Db 'Put' "config/$Path" $Value | Out-Null; $global:Cfg = Invoke-Db 'Get' 'config'; Show-Page 'admin' } catch { Set-UiStatus 'Não foi possível salvar. Confira as regras do banco.' }
}
function global:Format-When($Ms) { [DateTimeOffset]::FromUnixTimeMilliseconds([long]$Ms).LocalDateTime.ToString('dd/MM HH:mm') }

# 4, 8, 9, 10, 11, 12: painel admin
$global:Admin15 = ${function:Show-AdminView}
function global:Show-AdminView {
    $search = New-Object Windows.Controls.TextBox; $search.Padding = '8'; $search.Margin = '0,0,16,12'
    & $global:Admin15
    $list = $global:Body.Children[$global:Body.Children.Count - 1]
    try { $users = Invoke-Db 'Get' 'users'; $access = Invoke-Db 'Get' 'access' } catch { return }
    $all = @(Items $users); $life = 0; $active = 0
    foreach ($u in $all) { $v = "$($access.($u.Name))"; if ($v -eq 'vitalicio') { $life++ } elseif ($v -and [long]$v -gt (Now-Ms)) { $active++ } }
    $global:Body.Children.Insert($global:Body.Children.IndexOf($list), $search)
    $global:Body.Children.Insert($global:Body.Children.IndexOf($search), (New-Object Windows.Controls.TextBlock -Property @{ Text = "Usuários: $($all.Count)  |  Vitalícios: $life  |  Ativos: $active  |  Sem acesso: $($all.Count - $life - $active)    Buscar abaixo:"; Foreground = '#F5EFE6'; Margin = '0,0,0,6' }))
    $search.Add_TextChanged({ foreach ($card in $list.Children) { $line = "$($card.Tag) $($card.Child.Children[2].Text)"; $card.Visibility = if ($line.IndexOf($search.Text, [StringComparison]::OrdinalIgnoreCase) -ge 0) { 'Visible' } else { 'Collapsed' } } }.GetNewClosure())
    foreach ($card in $list.Children) {
        $u = $all | Where-Object { $_.Value.username -eq $card.Tag } | Select-Object -First 1
        if (-not $u) { continue }
        $id = $u.Name; $row = New-Object Windows.Controls.WrapPanel; [void]$card.Child.Children.Add($row)
        [void](New-Btn $row 'Histórico' { $h = @(Items (Invoke-Db 'Get' "history/$id") | Sort-Object { $_.Value.at } -Descending | Select-Object -First 15 | ForEach-Object { "$(Format-When $_.Value.at)  $($_.Value.pc)" }); [void][Windows.MessageBox]::Show(($h -join "`n"), 'Acessos') }.GetNewClosure())
        [void](New-Btn $row 'Liberar PCs' { try { Invoke-Db 'Delete' "devices/$id" | Out-Null; Set-UiStatus 'PCs liberados.' } catch { Set-UiStatus 'Não autorizado.' } }.GetNewClosure())
    }
    $tools = New-Wrap
    [void](New-Tile $tools 'Aviso para todos' 'Aparece ao abrir o app' "$($global:Cfg.message)" @(@{T='Escrever'; A={ $m = Ask-Text 'Aviso (até 300 letras):'; if ($m) { Set-Config 'message' $m } }}, @{T='Apagar'; A={ Set-Config 'message' '' }}))
    [void](New-Tile $tools 'Manutenção' $(if ($global:Cfg.maintenance) { 'LIGADA' } else { 'desligada' }) 'Só admins entram enquanto estiver ligada.' @(@{T='Ligar/desligar'; A={ Set-Config 'maintenance' (-not [bool]$global:Cfg.maintenance) }}))
    [void](New-Tile $tools 'Funções desativadas' 'Sem lançar versão nova' ((Items $global:Cfg.off | Where-Object Value | ForEach-Object Name) -join ', ') @(foreach ($p in 'runtimes', 'cleanup', 'optimize', 'games', 'tools', 'monitor') { @{T=$p; A={ Set-Config "off/$p" (-not [bool]$global:Cfg.off.$p) }.GetNewClosure()} }))
    $audit = @(); try { $audit = @(Items (Invoke-Db 'Get' 'audit') | Sort-Object { $_.Value.at } -Descending | Select-Object -First 10 | ForEach-Object { "$(Format-When $_.Value.at)  $($users.($_.Value.admin).username) → $($users.($_.Value.user).username): $($_.Value.value)" }) } catch {}
    [void](New-Tile $tools 'Registro de liberações' 'Últimas 10' ($audit -join "`n") @() 760)
    $mail = @(); try { $mail = @(Items (Invoke-Db 'Get' 'reports') | Where-Object { "$($_.Value.text)" -notmatch '^\[(versao|auto)\]' } | Sort-Object { $_.Value.at } -Descending | Select-Object -First 10 | ForEach-Object { "$(Format-When $_.Value.at)  $($users.($_.Value.uid).username) [$($_.Value.type)] $($_.Value.text)" }) } catch {}
    [void](New-Tile $tools 'Suporte e erros recebidos' 'Últimos 10' ($mail -join "`n`n") @() 760)
}

# Admin: códigos de convite
function global:New-Invite([int]$Days) {
    $abc = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'
    $bytes = New-Object byte[] 12
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    $r = -join ($bytes | ForEach-Object { $abc[$_ % 32] })
    $invite = "CEBEP_URSS_CODIGO_$($r.Substring(0, 4))-$($r.Substring(4, 4))-$($r.Substring(8, 4))"
    try {
        Invoke-Db 'Put' "invites/$invite" @{ days = $Days; at = (Now-Ms); by = $global:Session.localId } | Out-Null
        Set-Clipboard $invite
        Show-Page 'admin'
        Set-UiStatus "Código criado e copiado: $invite"
    } catch { Set-UiStatus 'Não foi possível criar o código. Confira as regras do banco.' }
}
function global:Show-Invites {
    $wrap = New-Wrap
    $stack = New-Tile $wrap 'Códigos de convite' 'Cada código vale para uma conta' 'O código novo é copiado automaticamente.' @(
        @{T='Criar 30 dias'; A={ New-Invite 30 }}, @{T='Criar vitalício'; A={ New-Invite 0 }}) 760
    try { $all = @(Items (Invoke-Db 'Get' 'invites') | Sort-Object { $_.Value.at } -Descending); $users = Invoke-Db 'Get' 'users' }
    catch { Set-UiStatus 'Não foi possível carregar os códigos.'; return }
    foreach ($item in $all | Where-Object { -not $_.Value.usedBy }) {
        $invite = $item.Name
        $line = New-Object Windows.Controls.WrapPanel; [void]$stack.Children.Add($line)
        [void](New-Text $line "$invite  ($(if ([int]$item.Value.days -eq 0) { 'vitalício' } else { "$($item.Value.days) dias" }))" 13 '#F5EFE6' '0,10,12,0')
        [void](New-Btn $line 'Copiar' { Set-Clipboard $invite; Set-UiStatus 'Código copiado.' }.GetNewClosure())
        [void](New-Btn $line 'Apagar' { try { Invoke-Db 'Delete' "invites/$invite" | Out-Null; Show-Page 'admin' } catch { Set-UiStatus 'Não autorizado.' } }.GetNewClosure())
    }
    $used = @($all | Where-Object { $_.Value.usedBy } | Select-Object -First 10 | ForEach-Object { "$(Format-When $_.Value.usedAt)  $($users.($_.Value.usedBy).username): $($_.Name)" })
    if ($used) { [void](New-Text $stack ("Usados recentemente:`n" + ($used -join "`n")) 12 '#F5EFE6' '0,12,0,0') }
}
$global:AdminInvites = ${function:Show-AdminView}
function global:Show-AdminView { & $global:AdminInvites; Show-Invites }

# 6, 22, 23, 24, 26, 28, 30, 21: minha conta
$global:Avatars = @(@(0x2694, '#B3132B'), @(0x265E, '#2D5BD6'), @(0x2620, '#333333'), @(0x26A1, '#C98A00'), @(0x2638, '#127C71'), @(0x2668, '#C2410C'), @(0x262F, '#6B21A8'), @(0x2605, '#0F766E'), @(0x265B, '#9D174D'), @(0x2622, '#3F6212'))
function global:Send-Report([string]$Type, [string]$Text) {
    if (-not $Text) { return }
    if ($Text.Length -gt 1500) { $Text = $Text.Substring(0, 1500) }
    try { Invoke-Db 'Post' 'reports' @{ at = (Now-Ms); uid = $global:Session.localId; type = $Type; text = $Text } | Out-Null; Set-UiStatus 'Mensagem enviada. Envio concluído.' } catch { Set-UiStatus 'Não foi possível enviar.' }
}
function global:Set-Startup([bool]$On) {
    $key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
    if ($On) { New-ItemProperty $key -Name 'CEBEP' -PropertyType String -Force -Value "powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -STA -File `"$(Join-Path $PSScriptRoot 'CEBEP-URSS-Store.ps1')`"" | Out-Null; Set-UiStatus 'Iniciar com o Windows ativado.' }
    else { Remove-ItemProperty $key -Name 'CEBEP' -ErrorAction SilentlyContinue; Set-UiStatus 'Removido da inicialização. Alteração salva.' }
}
function global:Show-Diagnosis {
    $checks = [ordered]@{
        'Banco de dados' = { [void](Invoke-Db 'Get' 'config'); $true }
        'Atualização configurada' = { [bool]($global:UpdateRepo -and $global:UpdateKey) }
        'Pasta de dados grava' = { Set-Pref 'teste' 1; $true }
        'Ícone do app' = { Test-Path (Join-Path $PSScriptRoot 'assets\icon.ico') }
        'Steam encontrada' = { Test-Path 'HKCU:\Software\Valve\Steam' }
        'NVIDIA (nvidia-smi)' = { [bool](Get-Command nvidia-smi.exe -ErrorAction SilentlyContinue) }
        'winget' = { [bool](Get-Command winget.exe -ErrorAction SilentlyContinue) }
    }
    $lines = foreach ($c in $checks.GetEnumerator()) { $r = $false; try { $r = & $c.Value } catch {}; "$(if ($r) { '✔' } else { '✖' })  $($c.Key)" }
    [void][Windows.MessageBox]::Show(($lines -join "`n"), 'Autodiagnóstico')
}
function global:Show-Avatar {
    $pick = $global:Avatars[[int](Get-Pref 'avatar') % $global:Avatars.Count]
    $global:AvatarText.Text = [string][char]$pick[0]; $global:AvatarBox.Background = $pick[1]
}
function global:Show-AccountView {
    [void](New-Text $global:Body 'Minha conta' 26)
    $wrap = New-Wrap
    $stack = New-Tile $wrap 'Avatar' 'Escolha o seu' '' @() 760
    $row = New-Object Windows.Controls.WrapPanel; [void]$stack.Children.Add($row)
    foreach ($i in 0..($global:Avatars.Count - 1)) { [void](New-Btn $row ([string][char]$global:Avatars[$i][0]) { Set-Pref 'avatar' $i; Show-Avatar }.GetNewClosure() $global:Avatars[$i][1]) }
    [void](New-Tile $wrap 'Senha' '' 'Mínimo de 8 caracteres.' @(@{T='Trocar senha'; A={
        if ([Windows.MessageBox]::Show('Enviar por e-mail um link seguro para trocar a senha?', 'CEBEP', 'YesNo') -ne 'Yes') { return }
        try { $mail = (Invoke-Account 'lookup' @{ idToken = $global:Session.idToken }).users[0].email; Invoke-Account 'sendOobCode' @{ requestType = 'PASSWORD_RESET'; email = $mail } | Out-Null; Set-UiStatus 'Link enviado. Envio concluído.' } catch { Set-UiStatus 'Não foi possível enviar. Entre novamente.' } }}))
    $pix = New-Tile $wrap 'Pagamento por Pix' 'Em breve' 'A liberação automática ainda não está disponível.' @()
    $pay = New-Btn $pix 'Pagar com Pix' {}; $pay.IsEnabled = $false
    [void](New-Tile $wrap 'Sons' '' 'Toque discreto nos avisos.' @(@{T='Ligar/desligar'; A={ $off = "$(Get-Pref 'mudo')" -eq '1'; Set-Pref 'mudo' $(if ($off) { 0 } else { 1 }); Set-UiStatus 'Preferência de som salva.' }}))
    [void](New-Tile $wrap 'Iniciar com o Windows' '' '' @(@{T='Ativar'; A={ Set-Startup $true }}, @{T='Desativar'; A={ Set-Startup $false }}))
    [void](New-Tile $wrap 'Suporte' 'Chega ao painel admin' '' @(@{T='Enviar mensagem'; A={ Send-Report 'suporte' (Ask-Text 'Sua mensagem:') }}, @{T='Relatar erro'; A={
        $text = "build $global:AppBuild | $([Environment]::OSVersion.Version) | $(@($global:Error | Select-Object -First 3) -join ' / ')"
        if ([Windows.MessageBox]::Show("Enviar estes dados aos admins?`n`n$text", 'CEBEP', 'YesNo') -eq 'Yes') { Send-Report 'erro' $text } }}))
    [void](New-Tile $wrap 'Autodiagnóstico' '' 'Verifica o que está funcionando.' @(@{T='Verificar'; A={ Show-Diagnosis }}))
    $times = (Items (Get-PlayTime) | Sort-Object Value -Descending | ForEach-Object { "$($_.Name): $([Math]::Floor($_.Value / 60)) h $($_.Value % 60) min" }) -join "`n"
    [void](New-Tile $wrap 'Tempo jogado' 'Conta só com o app aberto' $times @() 760)
}
function global:Get-PlayTime { try { "$(Get-Pref 'tempo')" | ConvertFrom-Json } catch {} }
function global:Add-PlayMinute {
    if ($null -eq $global:GameList) { $global:GameList = @(Get-Games) }
    $paths = @(Get-Process | ForEach-Object { try { $_.Path } catch {} })
    $total = @{}; foreach ($p in Items (Get-PlayTime)) { $total[$p.Name] = [int]$p.Value }
    $hit = $false
    foreach ($g in $global:GameList) {
        $root = "$($g.Path)".TrimEnd('\', '/').Replace('/', '\') + '\'
        if ($root.Length -gt 4 -and ($paths | Where-Object { $_ -and $_.StartsWith($root, [StringComparison]::OrdinalIgnoreCase) })) { $total[$g.Name] = 1 + $total[$g.Name]; $hit = $true }
    }
    if ($hit) { Set-Pref 'tempo' ($total | ConvertTo-Json -Compress) }
}
$global:Toast15 = ${function:Show-Toast}
function global:Show-Toast([string]$Text, [string]$Color = '#2E9E5B') { & $global:Toast15 $Text $Color; if ("$(Get-Pref 'mudo')" -ne '1') { [Media.SystemSounds]::Asterisk.Play() } }
$global:Page15 = ${function:Show-Page}
function global:Show-Page {
    param([string]$Page)
    if ($global:IsBusy) { return }
    if (-not $global:IsAdmin -and $global:Cfg.off.$Page) { Show-Toast 'Função desativada temporariamente.' '#F5A524'; return }
    & $global:Page15 $Page
    if ($Page -eq 'account') { Show-AccountView }
}
# depois do login: avatar, avisos, novidades e tempo jogado
$Win.Add_ContentRendered({
    if ($global:Session) {
        $global:AvatarText = New-Object Windows.Controls.TextBlock -Property @{ FontSize = 28; Foreground = '#FFFFFF'; HorizontalAlignment = 'Center'; VerticalAlignment = 'Center' }
        $global:AvatarBox = New-Object Windows.Controls.Border -Property @{ Width = 52; Height = 52; CornerRadius = 26; Cursor = 'Hand'; ToolTip = 'Minha conta'; Margin = '0,0,0,6'; Child = $global:AvatarText }
        $global:AvatarBox.Add_MouseLeftButtonUp({ Show-Page 'account' })
        $at = if ($global:Badge) { $global:Side.Children.IndexOf($global:Badge) } else { 1 }
        $global:Side.Children.Insert($at, $global:AvatarBox); Show-Avatar
        # Conta e Sair lado a lado, para caberem na janela
        $exit = $global:Side.Children | Where-Object { $_ -is [Windows.Controls.Button] -and $_.Content -eq (Tr 'Sair da conta') } | Select-Object -First 1
        $pair = New-Object Windows.Controls.WrapPanel; $pair.HorizontalAlignment = 'Center'
        [void](New-Btn $pair 'Conta' { Show-Page 'account' })
        if ($exit) { $global:Side.Children.Remove($exit); $exit.Content = 'Sair'; [void]$pair.Children.Add($exit) }
        [void]$global:Side.Children.Add($pair)
        if ($global:Cfg.message) { [void][Windows.MessageBox]::Show("$($global:Cfg.message)", 'Aviso') }
        if ($global:Until -ne 'vitalicio') { $left = [long]$global:Until - (Now-Ms); if ($left -gt 0 -and $left -lt 259200000) { Show-Toast 'Seu acesso vence em menos de 3 dias.' '#F5A524' } }
    }
    if ("$(Get-Pref 'novidades')" -ne "$global:AppVersion") { Set-Pref 'novidades' $global:AppVersion; [void][Windows.MessageBox]::Show($global:News, "Novidades da versão $global:AppVersion") }
    $global:PlayTimer = New-Object Windows.Threading.DispatcherTimer; $global:PlayTimer.Interval = [TimeSpan]::FromMinutes(1)
    $global:PlayTimer.Add_Tick({ try { Add-PlayMinute } catch {} }); $global:PlayTimer.Start()
})
$global:IsAdmin = $false
Remove-Item -LiteralPath (Join-Path $global:UpdateDir 'testando.txt') -Force -ErrorAction SilentlyContinue
if ($global:FirebaseKey) {
    if (-not (Show-Login)) { $global:Tray.Visible = $false; $global:Tray.Dispose(); return }
    Show-AccessBadge
    [void](New-Btn $global:Side 'Sair da conta' {
        Remove-Item -LiteralPath (Join-Path $global:AppData 'login.json') -Force -ErrorAction SilentlyContinue
        $global:Win.Close()
    })
    if ($global:IsAdmin) {
        $row = New-Object Windows.Controls.StackPanel; $row.Orientation = 'Horizontal'
        $mark = New-Object Windows.Controls.TextBlock; $mark.Text = [string][char]0x2605; $mark.FontSize = 20; $mark.Width = 24; $mark.Margin = '0,0,10,0'; $mark.Foreground = (Col '#E2B45C')
        $label = New-Object Windows.Controls.TextBlock; $label.Text = 'Admin'; $label.Foreground = '#F5EFE6'
        [void]$row.Children.Add($mark); [void]$row.Children.Add($label)
        $adm = New-Btn $global:Nav ' ' { Show-Page 'admin' }
        $adm.Content = $row; $adm.Tag = 'admin'; $adm.Margin = '0,0,0,6'; $adm.HorizontalContentAlignment = 'Left'
    }
}
# ---- Aviso de atualização abaixo do acesso ----
function global:Start-AppAgain {
    $start = Join-Path $PSScriptRoot 'CEBEP-URSS-Store.ps1'
    Remove-Item Env:CEBEP_UPDATED -ErrorAction SilentlyContinue
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -File `"$start`""
}
function global:New-Splash {
    $xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Width="420" Height="230" WindowStyle="None" AllowsTransparency="True" Background="Transparent" Topmost="True" ShowInTaskbar="False" WindowStartupLocation="CenterScreen" FontFamily="Bahnschrift, Segoe UI">
 <Border Background="#14080B" BorderBrush="#E2B45C" BorderThickness="2" CornerRadius="16">
  <StackPanel VerticalAlignment="Center" Margin="30">
   <TextBlock Text="&#x2605;" FontSize="56" Foreground="#E2B45C" HorizontalAlignment="Center"/>
   <TextBlock Text="Atualizando o CEBEP" FontSize="24" Foreground="#F5EFE6" HorizontalAlignment="Center"/>
   <TextBlock Text="O app vai reabrir sozinho." FontSize="14" Foreground="#C9B8AE" HorizontalAlignment="Center" Margin="0,4,0,18"/>
   <ProgressBar IsIndeterminate="True" Height="5" Foreground="#E2B45C" Background="#3A171D" BorderThickness="0"/>
  </StackPanel>
 </Border>
</Window>
"@
    [Windows.Markup.XamlReader]::Parse($xaml)
}
function global:Restart-App {
    if ($global:Restarting) { return }
    $global:Restarting = $true
    # só reinicia depois que a janela terminou de abrir
    [void]$global:Win.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::ApplicationIdle, [Action]{
        try { $global:Splash = New-Splash; $global:Splash.Show(); $global:Win.Hide() } catch {}
        try { Start-AppAgain }
        catch {
            $global:Restarting = $false
            if ($global:Splash) { $global:Splash.Close() }
            $global:Win.Show()
            Show-Notice 'A atualização não reiniciou' 'Feche o app e abra de novo.' $_.Exception.Message
            return
        }
        $global:RestartTimer = New-Object Windows.Threading.DispatcherTimer
        $global:RestartTimer.Interval = [TimeSpan]::FromSeconds(3)
        $global:RestartTimer.Add_Tick({
            $global:RestartTimer.Stop()
            if ($global:Splash) { $global:Splash.Close() }
            $global:Win.Close()
        })
        $global:RestartTimer.Start()
    })
}
# aviso no lugar da caixa cinza do Windows
function global:Show-Notice([string]$Title, [string]$Text, [string]$Details) {
    if ($global:NoticeOpen) { return }
    $global:NoticeOpen = $true
    try {
        $xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="CEBEP" Width="460" SizeToContent="Height" ResizeMode="NoResize" WindowStartupLocation="CenterScreen" Topmost="True" Background="#14080B" FontFamily="Bahnschrift, Segoe UI">
 <Border BorderBrush="#E2B45C" BorderThickness="0,4,0,0" Padding="26">
  <StackPanel>
   <TextBlock x:Name="Head" FontSize="22" Foreground="#E2B45C" TextWrapping="Wrap"/>
   <TextBlock x:Name="Body" FontSize="14" Foreground="#F5EFE6" TextWrapping="Wrap" Margin="0,8,0,14"/>
   <Expander Header="Ver detalhes" Foreground="#C9B8AE">
    <TextBox x:Name="Details" IsReadOnly="True" TextWrapping="Wrap" MaxHeight="140" VerticalScrollBarVisibility="Auto" Background="#1D0B0F" Foreground="#C9B8AE" BorderThickness="0" Padding="8" Margin="0,8,0,0"/>
   </Expander>
   <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,18,0,0">
    <Button x:Name="Copy" Content="Copiar detalhes" Padding="14,7" Margin="0,0,8,0"/>
    <Button x:Name="Again" Content="Reabrir o app" Padding="14,7" Margin="0,0,8,0"/>
    <Button x:Name="Ok" Content="Fechar" Padding="14,7" IsDefault="True" IsCancel="True"/>
   </StackPanel>
  </StackPanel>
 </Border>
</Window>
"@
        $ui = [Windows.Markup.XamlReader]::Parse($xaml)
        $ui.FindName('Head').Text = $Title; $ui.FindName('Body').Text = $Text
        $ui.FindName('Details').Text = "build $global:AppBuild`r`n$Details"
        $ui.FindName('Ok').Add_Click({ $ui.Close() }.GetNewClosure())
        $ui.FindName('Copy').Add_Click({ Set-Clipboard $ui.FindName('Details').Text }.GetNewClosure())
        $ui.FindName('Again').Add_Click({ $ui.Close(); Start-AppAgain; $global:Win.Close() }.GetNewClosure())
        [void]$ui.ShowDialog()
    } catch { [void][Windows.MessageBox]::Show("$Title`n`n$Details", 'CEBEP') }
    finally { $global:NoticeOpen = $false }
}
function global:Show-UpdateBox([string]$Text, [string]$Color, [bool]$Restart) {
    $stack = New-Object Windows.Controls.StackPanel
    $t = New-Object Windows.Controls.TextBlock; $t.Text = $Text; $t.TextWrapping = 'Wrap'; $t.TextAlignment = 'Center'; $t.Foreground = '#FFFFFF'
    [void]$stack.Children.Add($t)
    if ($Restart) {
        [void](New-Btn $stack 'Reiniciar agora' { Restart-App })
    }
    $box = New-Object Windows.Controls.Border
    $box.Background = '#E6000000'; $box.BorderBrush = $Color; $box.BorderThickness = '2'; $box.CornerRadius = '6'; $box.Padding = '8'; $box.Margin = '0,0,0,10'; $box.Child = $stack
    $index = if ($global:Badge) { $global:Side.Children.IndexOf($global:Badge) + 1 } else { $global:Side.Children.IndexOf($global:Nav) }
    $global:Side.Children.Insert($index, $box)
    Start-Anim $box ([Windows.UIElement]::OpacityProperty) 0 1 0.8
}
function global:Find-Update {
    $seen = Join-Path $global:AppData 'build.txt'
    $last = [int](Get-Content -LiteralPath $seen -ErrorAction SilentlyContinue)
    if ($last -and $global:AppBuild -gt $last) { Show-UpdateBox "✔ App atualizado para a versão $global:AppVersion (build $global:AppBuild)" '#2E9E5B' $false }
    try { New-Item -ItemType Directory $global:AppData -Force | Out-Null; Set-Content -LiteralPath $seen $global:AppBuild } catch {}
    if (-not $global:UpdateRepo -or -not $global:UpdateKey) { return }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $temp = Join-Path $global:UpdateDir 'novo'
        New-Item -ItemType Directory $temp -Force | Out-Null
        $base = "https://github.com/$($global:UpdateRepo)/releases/latest/download"
        Invoke-WebRequest "$base/manifest.json" -OutFile "$temp\manifest.json" -UseBasicParsing -TimeoutSec 8
        $info = Get-Content -Raw "$temp\manifest.json" | ConvertFrom-Json
        if ([int]$info.build -le $global:AppBuild -or "$($info.build)" -eq "$(Get-Content (Join-Path $global:UpdateDir 'ruim.txt') -ErrorAction SilentlyContinue)") { return }
        $pct = 33
        foreach ($name in 'manifest.sig', 'app.ps1') { Set-UiStatus "Baixando atualização: $name" $pct; Invoke-WebRequest "$base/$name" -OutFile "$temp\$name" -UseBasicParsing -TimeoutSec 20; $pct += 33 }
        Set-UiStatus 'Atualização baixada.' 100
        [void](Test-Update ([IO.File]::ReadAllBytes("$temp\manifest.json")) ([IO.File]::ReadAllBytes("$temp\manifest.sig")) ([IO.File]::ReadAllBytes("$temp\app.ps1")))
        Copy-Item "$temp\*" $global:UpdateDir -Force
        # reinicia sozinho, uma vez por versão; se falhar, sobra o botão (evita reiniciar sem parar)
        $tried = Join-Path $global:UpdateDir 'tentado.txt'
        if (-not $global:IsBusy -and "$(Get-Content -LiteralPath $tried -ErrorAction SilentlyContinue)" -ne "$($info.build)") {
            Set-Content -LiteralPath $tried $info.build
            Restart-App
        } elseif (-not $global:UpdateShown) {
            $global:UpdateShown = $true
            Show-UpdateBox "Nova versão $($info.version) (build $($info.build)) pronta!" '#FFCC00' $true
        }
    } catch {}
}
$Win.Add_ContentRendered({ Find-Update })
# procura de novo a cada 30 minutos, só com a janela em uso (não interrompe jogos)
$global:UpdateTimer = New-Object Windows.Threading.DispatcherTimer
$global:UpdateTimer.Interval = [TimeSpan]::FromMinutes(30)
$global:UpdateTimer.Add_Tick({ if ($global:Win.IsActive -and -not $global:IsBusy) { Find-Update } })
$global:UpdateTimer.Start()
# ================= Extras 1.9.0 =================

# ---- 2 e 3: instalar vários e pacotes prontos | 5: aviso de versão nova ----
$global:Catalog = @(
    @('Steam','Valve.Steam'), @('Discord','Discord.Discord'), @('Epic Games','EpicGames.EpicGamesLauncher'), @('OBS Studio','OBSProject.OBSStudio'),
    @('7-Zip','7zip.7zip'), @('VLC','VideoLAN.VLC'), @('Google Chrome','Google.Chrome'), @('Firefox','Mozilla.Firefox'),
    @('LibreOffice','TheDocumentFoundation.LibreOffice'), @('Notepad++','Notepad++.Notepad++'), @('SumatraPDF','SumatraPDF.SumatraPDF'), @('Zoom','Zoom.Zoom'),
    @('VS Code','Microsoft.VisualStudioCode'), @('Git','Git.Git'), @('PowerToys','Microsoft.PowerToys'), @('ShareX','ShareX.ShareX'))
$global:Packs = [ordered]@{
    'Gamer' = @('Valve.Steam','Discord.Discord','EpicGames.EpicGamesLauncher','OBSProject.OBSStudio','7zip.7zip')
    'Estudo' = @('TheDocumentFoundation.LibreOffice','SumatraPDF.SumatraPDF','Zoom.Zoom','Notepad++.Notepad++','Google.Chrome')
    'Pós-formatação' = @('7zip.7zip','VideoLAN.VLC','Google.Chrome','SumatraPDF.SumatraPDF','ShareX.ShareX')
}

function global:Test-Winget {
    if (Get-Command winget.exe -ErrorAction SilentlyContinue) { return $true }
    [void][Windows.MessageBox]::Show('O winget não foi encontrado. Atualize o "Instalador de Aplicativo" pela Microsoft Store.', 'CEBEP')
    return $false
}

# consulta em segundo plano, para a janela não travar; $Done recebe o texto do winget
function global:Invoke-WingetQuery([scriptblock]$Done) {
    $out = Join-Path $env:TEMP "cebep-winget-$([guid]::NewGuid().ToString('N')).txt"
    try { $proc = Start-Process winget.exe -ArgumentList 'upgrade --accept-source-agreements' -RedirectStandardOutput $out -WindowStyle Hidden -PassThru }
    catch { & $Done ''; return }
    $state = @{ Ticks = 0 }
    $timer = New-Object Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(500)
    $timer.Add_Tick({
        $state.Ticks++
        if (-not $proc.HasExited -and $state.Ticks -lt 240) { return }
        $timer.Stop()
        if (-not $proc.HasExited) { try { $proc.Kill() } catch {} }
        $text = "$(Get-Content -LiteralPath $out -Raw -Encoding UTF8 -ErrorAction SilentlyContinue)"
        Remove-Item -LiteralPath $out -Force -ErrorAction SilentlyContinue
        & $Done $text
    }.GetNewClosure())
    $timer.Start()
}

function global:Show-Batch {
    if (-not (Test-Winget)) { return }
    $global:Body.Children.Clear(); $global:Gauges = $null
    [void](New-Text $global:Body 'Instalar vários programas' 26)
    [void](New-Text $global:Body 'Marque o que quiser ou escolha um pacote pronto. A instalação abre em uma janela própria.' 13 (Col '#C9B8AE'))
    $bar = New-Wrap
    $list = New-Wrap; $list.Margin = '0,14,0,14'
    $boxes = @(foreach ($app in $global:Catalog) {
        $box = New-Object Windows.Controls.CheckBox
        $box.Content = $app[0]; $box.Tag = $app[1]; $box.Width = 250; $box.Margin = '0,0,8,10'; $box.Foreground = (Col '#F5EFE6'); $box.FontSize = 15
        [void]$list.Children.Add($box); $box
    })
    foreach ($name in $global:Packs.Keys) {
        $ids = $global:Packs[$name]
        [void](New-Btn $bar "Pacote $name" { foreach ($b in $boxes) { $b.IsChecked = $ids -contains $b.Tag } }.GetNewClosure())
    }
    [void](New-Btn $bar 'Limpar seleção' { foreach ($b in $boxes) { $b.IsChecked = $false } }.GetNewClosure())
    $note = New-Text $global:Body 'Verificando se há versões novas...' 13 (Col '#E2B45C')
    $actions = New-Wrap
    [void](New-Btn $actions 'Instalar selecionados' {
        $ids = @($boxes | Where-Object { $_.IsChecked } | ForEach-Object { $_.Tag })
        if (-not $ids.Count) { Set-UiStatus 'Marque pelo menos um programa.'; return }
        if (-not (Ask "Instalar $($ids.Count) programa(s) pelo winget?")) { return }
        $line = ($ids | ForEach-Object { "winget install --id $_ -e --accept-source-agreements --accept-package-agreements" }) -join ' & '
        Start-Process cmd.exe "/k $line"
    }.GetNewClosure() (Col '#B3132B'))
    [void](New-Btn $actions 'Voltar' { Show-Page 'windows' })
    Invoke-WingetQuery {
        param($text)
        $count = 0
        foreach ($b in $boxes) {
            if ($text -match ('\s' + [regex]::Escape($b.Tag) + '\s')) { $b.Content = "$($b.Content)  (versão nova)"; $b.Foreground = (Col '#E2B45C'); $count++ }
        }
        $note.Text = if (-not $text) { 'Não foi possível consultar versões novas.' } elseif ($count) { "$count programa(s) desta lista têm versão nova." } else { 'Nenhum programa desta lista com versão nova.' }
    }.GetNewClosure()
}

# ---- 4: atualizar tudo, mostrando a lista antes ----
function global:Show-Updates {
    if (-not (Test-Winget)) { return }
    $global:Body.Children.Clear(); $global:Gauges = $null
    [void](New-Text $global:Body 'Atualizar tudo' 26)
    $note = New-Text $global:Body 'Consultando o winget, pode levar um minuto...' 14 (Col '#E2B45C')
    $output = New-Text $global:Body '' 12
    $output.FontFamily = 'Consolas'; $output.TextWrapping = 'NoWrap'
    $actions = New-Wrap
    $go = New-Btn $actions 'Atualizar tudo' {
        if (Ask 'Atualizar todos os programas da lista? Salve seu trabalho antes.') { Start-Process cmd.exe '/k winget upgrade --all --accept-source-agreements --accept-package-agreements' }
    } (Col '#B3132B')
    $go.IsEnabled = $false
    [void](New-Btn $actions 'Voltar' { Show-Page 'windows' })
    Invoke-WingetQuery {
        param($text)
        $lines = @($text -split "`r?`n" | ForEach-Object { ($_ -split "`r")[-1] } | Where-Object { $_.Trim().Length -gt 3 })
        $output.Text = $lines -join "`n"
        $note.Text = if ($lines.Count) { 'Confira a lista antes de atualizar.' } else { 'Não foi possível consultar o winget.' }
        $go.IsEnabled = [bool]$lines.Count
    }.GetNewClosure()
}

# ---- 13: alerta de temperatura | 14: histórico de 1 hora ----
$global:Long = @{ cpu = @(); mem = @(); temp = @() }
$global:SampleCount = 0; $global:LastTemp = $null; $global:LastAlert = [datetime]::MinValue
$global:HasSmi = [bool](Get-Command nvidia-smi.exe -ErrorAction SilentlyContinue)
$global:Warned.gpu = $true   # o aviso antigo (uma vez só) dá lugar ao alerta configurável

function global:Get-TempLimit { $v = "$(Get-Pref 'temp_limite')"; if ($v -match '^\d+$') { [int]$v } else { 85 } }
function global:Set-TempLimit([int]$Value) {
    Set-Pref 'temp_limite' $Value
    Set-UiStatus $(if ($Value) { "Alerta de temperatura em $Value °C." } else { 'Alerta de temperatura desligado.' })
}

$global:GoalsX = ${function:Update-Goals}
function global:Update-Goals {
    & $global:GoalsX
    $global:SampleCount++
    if ($global:SampleCount % 6 -ne 0) { return }   # uma amostra a cada 10 segundos, mais ou menos
    if ($global:HasSmi) {
        try { $global:LastTemp = [int](@(& nvidia-smi.exe --query-gpu=temperature.gpu --format=csv,noheader,nounits)[0]) } catch { $global:LastTemp = $null }
    }
    $global:Long.cpu = @($global:Long.cpu + [double]$global:Hist.cpu[-1] | Select-Object -Last 360)
    $global:Long.mem = @($global:Long.mem + [double]$global:Hist.mem[-1] | Select-Object -Last 360)
    $global:Long.temp = @($global:Long.temp + [double]$global:LastTemp | Select-Object -Last 360)
    $limit = Get-TempLimit
    if ($limit -and $global:LastTemp -ge $limit -and ((Get-Date) - $global:LastAlert).TotalMinutes -ge 10) {
        $global:LastAlert = Get-Date
        Show-Toast "Placa de vídeo quente: $($global:LastTemp) °C" '#F5A524'
        if (-not $global:Win.IsVisible) { $global:Tray.ShowBalloonTip(5000, 'CEBEP', "Placa de vídeo quente: $($global:LastTemp) °C", 'Warning') }
    }
}

function global:Show-History {
    $global:Body.Children.Clear(); $global:Gauges = $null; $global:Mon = $null
    [void](New-Text $global:Body 'Histórico de uso (última hora com o app aberto)' 24)
    $graphs = @(@('Processador (%)', 'cpu'), @('Memória RAM (%)', 'mem'))
    if ($global:HasSmi) { $graphs += , @('Temperatura da placa de vídeo (°C)', 'temp') }
    foreach ($g in $graphs) {
        $values = @($global:Long[$g[1]])
        $info = 'Coletando dados...'
        if ($values.Count) { $m = $values | Measure-Object -Average -Maximum; $info = 'Média {0:N0}   Pico {1:N0}' -f $m.Average, $m.Maximum }
        [void](New-Text $global:Body "$($g[0])   |   $info" 14 (Col '#E2B45C') '0,10,0,4')
        $frame = New-Object Windows.Controls.Border; $frame.Background = '#33000000'; $frame.HorizontalAlignment = 'Left'
        $canvas = New-Object Windows.Controls.Canvas; $canvas.Width = 720; $canvas.Height = 100; $frame.Child = $canvas
        $line = New-Object Windows.Shapes.Polyline; $line.Stroke = (Col '#E2B45C'); $line.StrokeThickness = 2
        $points = New-Object Windows.Media.PointCollection
        for ($i = 0; $i -lt $values.Count; $i++) { $points.Add((New-Object Windows.Point(($i * 720 / 359), (99 - [Math]::Min(100.0, $values[$i]) * 0.98)))) }
        $line.Points = $points; [void]$canvas.Children.Add($line); [void]$global:Body.Children.Add($frame)
    }
    $actions = New-Wrap; $actions.Margin = '0,12,0,0'
    [void](New-Btn $actions 'Atualizar gráfico' { Show-History })
    [void](New-Btn $actions 'Voltar' { Show-Page 'monitor' })
}

# ---- 16: antes e depois das otimizações ----
function global:Get-Snapshot {
    $info = New-Object Microsoft.VisualBasic.Devices.ComputerInfo
    $disk = New-Object IO.DriveInfo($env:SystemDrive)
    $run = @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run')
    $startup = 0; foreach ($k in $run) { try { $startup += @((Get-Item $k).GetValueNames() | Where-Object { $_ }).Count } catch {} }
    @{ when = (Get-Date).ToString('dd/MM HH:mm'); ram = [Math]::Round(($info.TotalPhysicalMemory - $info.AvailablePhysicalMemory) / 1GB, 2)
       procs = @(Get-Process).Count; free = [Math]::Round($disk.AvailableFreeSpace / 1GB, 2); startup = $startup }
}
function global:Save-Snapshot {
    Set-Pref 'antes' (Get-Snapshot | ConvertTo-Json -Compress)
    Set-UiStatus 'Medição salva. Faça as otimizações, reinicie o PC e clique em Comparar.'
}
function global:Compare-Snapshot {
    $old = $null; try { $old = "$(Get-Pref 'antes')" | ConvertFrom-Json } catch {}
    if (-not $old) { Set-UiStatus 'Primeiro clique em Medir agora.'; return }
    $now = Get-Snapshot
    $text = "Medição anterior: $($old.when)`n`n" +
        "RAM em uso: $($old.ram) GB  ->  $($now.ram) GB`n" +
        "Processos abertos: $($old.procs)  ->  $($now.procs)`n" +
        "Programas na inicialização: $($old.startup)  ->  $($now.startup)`n" +
        "Espaço livre no disco do sistema: $($old.free) GB  ->  $($now.free) GB`n`n" +
        "Não é um teste de FPS. Para comparar direito, meça com os mesmos programas abertos."
    [void][Windows.MessageBox]::Show($text, 'Antes e depois')
}

# ---- 18: limpeza semanal agendada (só arquivos temporários com mais de 7 dias) ----
$global:CleanTask = 'CEBEP Limpeza Semanal'
$global:CleanCode = @'
$limit = (Get-Date).AddDays(-7)
$stack = New-Object Collections.Stack
$stack.Push((Get-Item -LiteralPath (Join-Path $env:LOCALAPPDATA 'Temp') -Force))
while ($stack.Count) {
    foreach ($item in Get-ChildItem -LiteralPath $stack.Pop().FullName -Force -ErrorAction SilentlyContinue) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        if ($item.PSIsContainer) { $stack.Push($item) }
        elseif ($item.LastWriteTime -lt $limit -and $item.CreationTime -lt $limit) { Remove-Item -LiteralPath $item.FullName -Force -ErrorAction SilentlyContinue }
    }
}
'@
function global:Set-CleanTask([bool]$On) {
    try {
        if ($On) {
            New-Item -ItemType Directory $global:AppData -Force | Out-Null
            $file = Join-Path $global:AppData 'limpeza-semanal.ps1'
            Set-Content -LiteralPath $file -Value $global:CleanCode -Encoding UTF8
            $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$file`""
            $trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At '12:00'
            $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable
            Register-ScheduledTask -TaskName $global:CleanTask -Action $action -Trigger $trigger -Settings $settings -Force -ErrorAction Stop | Out-Null
            Set-UiStatus 'Limpeza semanal agendada para domingo, 12h.'
        } else {
            Unregister-ScheduledTask -TaskName $global:CleanTask -Confirm:$false -ErrorAction Stop
            Set-UiStatus 'Limpeza semanal desativada.'
        }
    } catch { Set-UiStatus "Não foi possível alterar o agendamento: $($_.Exception.Message)" }
}

# ---- 21: saúde dos discos ----
function global:Show-DiskHealth {
    try {
        $lines = @(Get-PhysicalDisk -ErrorAction Stop | ForEach-Object {
            $state = switch ("$($_.HealthStatus)") { 'Healthy' { 'Saudável' } 'Warning' { 'ATENÇÃO: faça backup' } 'Unhealthy' { 'COM PROBLEMA: faça backup agora' } default { 'Estado desconhecido' } }
            "$($_.FriendlyName)  ($($_.MediaType), $(Format-Bytes $_.Size))`n    $state"
        })
        [void][Windows.MessageBox]::Show(($lines -join "`n`n"), 'Saúde dos discos')
    } catch { Set-UiStatus 'O Windows não informou o estado dos discos. Use Detalhes (administrador).' }
}
function global:Show-DiskDetails {
    $code = "Get-PhysicalDisk | ForEach-Object { `$c = `$_ | Get-StorageReliabilityCounter; [pscustomobject]@{ Disco = `$_.FriendlyName; Estado = `$_.HealthStatus; TempC = `$c.Temperature; DesgastePct = `$c.Wear; HorasLigado = `$c.PowerOnHours; ErrosLeitura = `$c.ReadErrorsTotal } } | Format-List"
    try { Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -NoExit -Command `"$code`"" }
    catch { Set-UiStatus 'Permissão de administrador não concedida.' }
}

# ---- 22: resumo do PC na tela inicial ----
function global:Add-HomeSummary {
    $tips = @(); $facts = @()
    try {
        $disk = New-Object IO.DriveInfo($env:SystemDrive); $free = [Math]::Round(100 * $disk.AvailableFreeSpace / $disk.TotalSize)
        $facts += "Disco do sistema: $free% livre"
        if ($free -lt 15) { $tips += 'Pouco espaço no disco: vale fazer uma limpeza.' }
    } catch {}
    try {
        $info = New-Object Microsoft.VisualBasic.Devices.ComputerInfo; $used = [Math]::Round(100 - 100 * $info.AvailablePhysicalMemory / $info.TotalPhysicalMemory)
        $facts += "RAM em uso: $used%"
        if ($used -ge 85) { $tips += 'Memória quase cheia: veja no Monitor o que está consumindo.' }
    } catch {}
    try {
        $days = [int][Math]::Floor(((Get-Date) - (Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).LastBootUpTime).TotalDays)
        $facts += "Ligado há $days dia(s)"
        if ($days -ge 7) { $tips += 'O PC está há muitos dias sem reiniciar.' }
    } catch {}
    if ($global:LastTemp) { $facts += "Placa de vídeo: $($global:LastTemp) °C" }
    if (-not $tips) { $tips = @('Tudo certo por aqui.') }
    $wrap = New-Object Windows.Controls.WrapPanel
    $global:Body.Children.Insert([Math]::Min(1, $global:Body.Children.Count), $wrap)
    [void](New-Tile $wrap 'Resumo do PC' ($facts -join '   |   ') ($tips -join "`n") @(
        @{T='Limpeza'; A={ Show-Page 'cleanup' }}, @{T='Monitor'; A={ Show-Page 'monitor' }}, @{T='Ver atualizações'; A={ Show-Updates }}) 760)
}

# ---- cartões novos em cada aba ----
$global:PageX = ${function:Show-Page}
function global:Show-Page {
    param([string]$Page)
    if ($global:IsBusy) { return }
    $blocked = -not $global:IsAdmin -and $global:Cfg.off.$Page
    & $global:PageX $Page
    if ($blocked) { return }
    switch ($Page) {
        'home' { Add-HomeSummary }
        'windows' {
            $wrap = New-Wrap; $global:Body.Children.Remove($wrap); $global:Body.Children.Insert([Math]::Min(1, $global:Body.Children.Count), $wrap)
            [void](New-Tile $wrap 'Instalar vários' 'Com pacotes Gamer, Estudo e Pós-formatação' 'Marque os programas e instale de uma vez.' @(@{T='Escolher'; A={ Show-Batch }}))
            [void](New-Tile $wrap 'Atualizar tudo' 'Via winget' 'Mostra a lista antes de atualizar.' @(@{T='Ver atualizações'; A={ Show-Updates }}))
        }
        'monitor' {
            $bar = New-Object Windows.Controls.WrapPanel; $bar.Margin = '0,0,0,10'
            $global:Body.Children.Insert(0, $bar)
            [void](New-Btn $bar 'Histórico de 1 hora' { Show-History } (Col '#B3132B'))
            [void](New-Text $bar 'Alerta de temperatura (NVIDIA):' 13 (Col '#C9B8AE') '12,16,8,0')
            foreach ($t in 75, 80, 85, 90) { [void](New-Btn $bar "$t °C" { Set-TempLimit $t }.GetNewClosure()) }
            [void](New-Btn $bar 'Desligar alerta' { Set-TempLimit 0 })
        }
        'optimize' {
            $wrap = New-Wrap
            [void](New-Tile $wrap 'Antes e depois' 'Compare o efeito das otimizações' 'RAM, processos, inicialização e espaço livre.' @(@{T='Medir agora'; A={ Save-Snapshot }}, @{T='Comparar'; A={ Compare-Snapshot }}))
        }
        'cleanup' {
            $wrap = New-Wrap
            [void](New-Tile $wrap 'Limpeza semanal' 'Domingo às 12h, mesmo com o app fechado' 'Apaga só arquivos temporários do seu usuário com mais de 7 dias.' @(@{T='Ativar'; A={ Set-CleanTask $true }}, @{T='Desativar'; A={ Set-CleanTask $false }}))
        }
        'tools' {
            $wrap = New-Wrap
            [void](New-Tile $wrap 'Saúde dos discos' 'Estado informado pelo Windows' 'Detalhes mostra temperatura e desgaste, se o disco informar.' @(@{T='Verificar'; A={ Show-DiskHealth }}, @{T='Detalhes (administrador)'; A={ Show-DiskDetails }}))
            # 15: o painel flutuante só abre sozinho se o usuário pedir
            [void](New-Tile $wrap 'Painel flutuante ao abrir' 'Opcional' 'Mostra CPU, RAM e GPU por cima das janelas.' @(
                @{T='Ativar'; A={ Set-Pref 'hud_auto' 1; Move-Hud ([System.Windows.Forms.Screen]::PrimaryScreen); Set-UiStatus 'O painel vai abrir junto com o app.' }},
                @{T='Desativar'; A={ Set-Pref 'hud_auto' 0; $global:Hud.Hide(); Set-UiStatus 'Painel flutuante desativado.' }}))
        }
        'account' {
            $wrap = New-Wrap
            $on = "$(Get-Pref 'telemetria')" -eq '1'
            [void](New-Tile $wrap 'Ajudar a melhorar o app' $(if ($on) { 'Ligado' } else { 'Desligado' }) 'Envia aos admins, ligado à sua conta: versão do app, versão do Windows e mensagens de erro.' @(
                @{T='Ligar'; A={ Set-Pref 'telemetria' 1; Show-Page 'account' }}, @{T='Desligar'; A={ Set-Pref 'telemetria' 0; Show-Page 'account' }}))
        }
    }
}

# ---- 28: versões em uso e erros comuns (só com consentimento) ----
$global:AutoErrors = 0
function global:Send-Quiet([string]$Text) {
    if (-not $global:Session -or "$(Get-Pref 'telemetria')" -ne '1') { return $false }
    $clean = $Text
    foreach ($secret in $env:USERPROFILE, $env:USERNAME, $env:COMPUTERNAME) { if ($secret) { $clean = $clean -replace [regex]::Escape($secret), '***' } }
    if ($clean.Length -gt 500) { $clean = $clean.Substring(0, 500) }
    try { Invoke-Db 'Post' 'reports' @{ at = (Now-Ms); uid = $global:Session.localId; type = 'erro'; text = $clean } | Out-Null; return $true } catch { return $false }
}
$Win.Dispatcher.Add_UnhandledException({
    param($s, $e)
    if ($global:AutoErrors -lt 3) { $global:AutoErrors++; [void](Send-Quiet "[auto] build $global:AppBuild | $($e.Exception.Message)") }
})

$global:AdminX = ${function:Show-AdminView}
function global:Show-AdminView {
    & $global:AdminX
    try { $all = @(Items (Invoke-Db 'Get' 'reports') | ForEach-Object { $_.Value }) } catch { return }
    $versions = @($all | Where-Object { "$($_.text)".StartsWith('[versao]') } | Group-Object uid | ForEach-Object { $_.Group | Sort-Object at | Select-Object -Last 1 } |
        Group-Object text | Sort-Object Count -Descending | ForEach-Object { "$($_.Count) usuário(s): $($_.Name.Substring(9))" })
    $errors = @($all | Where-Object { "$($_.text)".StartsWith('[auto]') } | Group-Object text | Sort-Object Count -Descending | Select-Object -First 8 |
        ForEach-Object { "$($_.Count)x  $($_.Name.Substring(7))" })
    $wrap = New-Wrap
    [void](New-Tile $wrap 'Versões em uso' 'Só de quem permitiu o envio' $(if ($versions) { $versions -join "`n" } else { 'Sem dados ainda.' }) @() 760)
    [void](New-Tile $wrap 'Erros mais comuns' 'Enviados automaticamente' $(if ($errors) { $errors -join "`n`n" } else { 'Nenhum erro recebido.' }) @() 760)
}

# ---- ao abrir: 15, 27 e 28 ----
$Win.Add_ContentRendered({
    if ("$(Get-Pref 'hud_auto')" -eq '1') { Move-Hud ([System.Windows.Forms.Screen]::PrimaryScreen) }
    if (-not $global:Session) { return }
    # 27: aviso diário na última semana de acesso
    if ($global:Until -ne 'vitalicio') {
        $left = [TimeSpan]::FromMilliseconds([long]$global:Until - (Now-Ms))
        $today = (Get-Date).ToString('yyyy-MM-dd')
        if ($left.TotalMinutes -gt 0 -and $left.TotalDays -le 7 -and "$(Get-Pref 'aviso_venc')" -ne $today) {
            Set-Pref 'aviso_venc' $today
            [void][Windows.MessageBox]::Show("Seu acesso vence em $($left.Days) dia(s) e $($left.Hours) hora(s).`n`nPeça um novo código de convite a um administrador.", 'CEBEP')
        }
    }
    if ("$(Get-Pref 'telemetria')" -eq '') {
        $yes = [Windows.MessageBox]::Show("Quer ajudar a melhorar o app?`n`nSerão enviados aos admins, ligados à sua conta: versão do app, versão do Windows e mensagens de erro.`nVocê pode mudar isso em Minha conta.", 'CEBEP', 'YesNo') -eq 'Yes'
        Set-Pref 'telemetria' $(if ($yes) { 1 } else { 0 })
    }
    if ("$(Get-Pref 'telemetria_build')" -ne "$global:AppBuild") {
        if (Send-Quiet "[versao] $global:AppVersion (build $global:AppBuild), Windows $([Environment]::OSVersion.Version.Build)") { Set-Pref 'telemetria_build' $global:AppBuild }
    }
})

# ---- Temperaturas no Monitor ----
$global:DashX = ${function:Update-Dashboards}
function global:Update-Dashboards {
    $before = $global:DashId
    & $global:DashX
    if ($global:DashId -eq $before) { return }
    $temps = @($global:Sync.data.temps)
    foreach ($view in $global:DashViews) {
        $data = $global:Sync.data
        foreach ($k in 'Cpu', 'Gpu', 'Ram', 'Vram') {
            $label = $view.FindName("${k}Temp"); $value = $data.card[$k.ToLower()]
            if ($null -ne $value) { $label.Text = '{0:N0} °C' -f $value; $label.Foreground = (Get-LoadColor $value) }
            else {
                $label.Text = switch ($k) { 'Cpu' { if ($data.hw) { 'Sem leitura' } else { 'Temperatura desligada' } } 'Gpu' { 'A placa não informa' } default { ' ' } }
                $label.Foreground = '#8C837D'
            }
            $label.FontSize = $(if ($null -ne $value -or $k -in 'Ram', 'Vram') { 21 } else { 13 })
        }
        $panel = $view.FindName('Temps'); $panel.Children.Clear()
        foreach ($t in $temps) {
            $text = New-Object Windows.Controls.TextBlock
            $text.Text = '{0}:  {1:N0} °C' -f $t.name, $t.value
            $text.FontSize = 17; $text.Margin = '0,0,32,6'; $text.Foreground = (Get-LoadColor $t.value)
            [void]$panel.Children.Add($text)
        }
        if ($data.hwError) {
            [void]$panel.Children.Add((New-Object Windows.Controls.TextBlock -Property @{ Text = "$($data.hwError)"; FontSize = 15; Foreground = '#F5A524' }))
        }
        if (-not $temps) {
            $text = New-Object Windows.Controls.TextBlock; $text.FontSize = 15; $text.Foreground = '#B9AFA8'
            $text.Text = 'Clique no botão Temperatura para ler o processador e os discos.'
            [void]$panel.Children.Add($text)
        }
    }
}
# ---- Leitura própria de temperatura: driver PawnIO (assinado) + leitor mínimo, sem outro app aberto ----
# Os dois blocos abaixo são os módulos oficiais assinados de namazso/PawnIO.Modules 0.2.12 (LGPL-2.1), compactados.
$global:TempModules = @{
    amd = 'H4sIAAAAAAACA+1aC0yTVxS+LcWCqFRFLAyVh0gzQXDTicy5MZWBiDIjWOMmYHm04gMRI2p8bT6IiugQYb7GNp24OB+MZDgZIcY5onOaAdr5nJFpiW4WRrJuKh3Scww9cv3bWtwj/gk5/e5/7z333POde8+9P0zM2PJwL13yIcfVQVWNc6ZOGaR2DprJel1o6h6d6j6/KWhifFlETcokmWtBnKZgwcaujQNGhFWOXh6t66Mdq1w8fZr02o9NLzdM2L0x8cro64blvWvuNJ9SGjLiD97yXe+YUBue/1lQQ3zcLwfOTJtfNH3z6CvFhRdL/Fx7DQrW1oZ0cXvtyEq3gGuL04ff3JUSv+5SoseogP5ZeXmfXKodeN5/VXbqqmGeBYn+t2/UTNyd8EfFT2uuOlbc3skkK8Kj74pqRm6dODckvVfN0djlm0QZMVN//Tg4f8dJj133JL8pjfIXGtIaLowdot2a32gsLN1Smvvu3bp174W/FFtYsrTgrcLCEUvqjx78fe2Y7H5lZ6TThv6VN3BG15hS5dlVE1LdJ+9VndhSFR+5bdvu9ctG5u6NK5Z6nFWEnVs2qXJyUe814brw/ZWHL624+3aue9zg4bM8qmcYpcfEB6Lf7+n96nnnC5VL/fcPeT3wvnpD7Yk7O5qlFxXrSyIymypUxXknv4n+Yc8p9/U9y5IamvX6xGHveMR+Wr9q5HjfyzVh6cYrh5YpfIZ+1c/oefBc7aVr+fvGnN/WmPDFlMKvVbI9jdrTN3SVPpcjqjdPiNqwpe7F7uNd0mLCagPH1f+ZG1unDVkxXH+1PvhzB7+Dx7d+P664h2+D1kuUFNb8nXzJ9qTRxYqZN/K+jZxel1Mw6d5HeWeUUdr95VMXxRcFMHa90cWFMScmFzG2chBjD8uK9jFW7MPYKMbYlNa/jR38nevN2KZWqfVkbFerzO7L2AFmeipAHgd5GmQdyNsgxSKTdGmVA5hmniprdkJmSlJywpwFme3hgjlzAS7K1GSltL1WZSzUJLPWX21V2n60vWQZKk2Cat7cVE2aqXHyonmZye1LTX2YitNSshKSMlVqlpwyc2FaQkamZm4WY2OY+dMfZBRIB5DeIN1JuRxkV5BGkENAeoIMAdmD9MfToyDSXaCeE9EXaGE7qY3tHG1sJ7GxnYjTTkLqBxJsb39ifWeQMlLuA7LqgbHtEeof/TbITnojQa/d7DfaNo7NLZbZL+PZb6NeecuT7fcC+bOpmtGZxH838v5NTry6kHpyMj7GGTevXE7Kx5H6XpxxYHt/P9/V9TubTrtzxkf5Fkji39L5LSe85umRP6WeWAv1yJ5Sj+6+qT86v/9W/ojszB8sN8A46LikJC4Z07u2j0ssdyNxzPPbY/25msc55WkAZ93HfVQL/dpuj2uH+rvZaI+edWyPhGNPMLHn3FPa40r0Y7/VpF8HMn8KTpw4kHHx8g20ow9ph3qDiT2hFu7TFu8XxG5r+3XqpH5bG1Q9FCMB+oFUC+27fqZ2I0i7EM564EvGR9cRbK93eHL803Y9yHu6fhk469dikWXr8DhihxeZDwWxqyvBAY/Fs+nB+R4I8g3OvknXRycL10ln4l8JGXcQiQdq/2Ayv3pOfGI5jUcD2Qd5544+ZD78rJwPmcB5RS6w/kRgPsjRJxLQh7xWiGwbL7bXgRxP1vdymEfsRw0Yx6UELMb8GjDaHwoY/a8AjOcjOeAuyC/AyDNDizmfdC3mftUCfrSOA8Z5Lm8xz19kAn5Cf2QI+IPOX474yfNP6yvF5vPtR/aDDdgvYFwvsgEvEZn7Y6nI3B+3mCnu0B86wKGP/Cmqau8PCWD0Rx/A6I8kwOgPFWD0RzJg9EcKYPRHKmD0RxrgEsBqwEWANYBzAM8CnA04HbAa8HzASsAfiE04EnA+4FDA2wArAH8IGM9H2wE7Ad4B2AB592HAOsBHAGsBlwKuBvwlYDwflAEuwfOoDOwH7AM4B7Av4GzAgwGrH5ivizze9e8k3heJrOO9WmTOezfCe+RlDuFlNuEl8h55h7xH3iHvkXfI+zTCezXhvYbwfhbhfTrhPfJMS3iFvEdeIO+RB8h75AHyHnmAvEceIO+RB8h75AHy3loeUP/y8i+aX2D94XbKvzAPqbZyXCHPaFwhnPe89iKOfjrv3VvX5fb3Mbx8isar9LH7INMePUQgL6X5Ec0/nTj3AKHNpvpC+aIv2GNzviiQ9/HOe3qSZwvZaW2ejePRCeShEpKX8/IN7IfqsXecip9RnDIr45Q9j9NOiVNvQ+fGqdD9AO+e0dZ4FAvEo9C5kHfueb4P/jfjy9L7F94+YbDT9whryxUcfjuQ8YZYye/Ouv+xNI6ihO5djB3f9/rKOuYnb706RtYrS+9deN87Ev8hf0v+Z/5WkPlG+5Ofx5Nd5tfWfYxx5seRc59r6b7Bi0tvC8fx6Pv3dfN1osv7a5MaIxqqnlav0H7x2P8D3DC/PxTaR2zNyyJvmuvRd5KeUKJHx/kuoSP7IO8cRedPbuF31S4C31Upv5EHfUG+QuJJLdDOk3w3s1e+Yul+JOfYybuHp/XDQcaAHEvu5ZJAzgGpATkbvyeBHAoSv4uFET2pVvZH2/uDzCbl2M88sv6nkH6F+qPr6t8gECqEnCkAAA=='
    intel = 'H4sIAAAAAAACA+2Xf1BUVRTHL8vCLruCELguwUBgFBAxGAIrMPEjwwVSwFhZiiBaQHBANn4kWjSL4Aj5I2v9gQTpIDjKBMViRVGJQg2Y2IRNEpCxwcCKlLIaPwzZEM514uZ1F0T/amfenP28d+4959x3vu/dhxgIObCtcpyiQ5L3Xq27sF8QVVNTZJVrEb+xovj6yTqG2nlQ5WTWpXzzNXFgudfaXdIk9vuGp8afFSGZW4LscHQ7L6rahyXZk90md/E/GivaFrIjfiJZ8HRri9MNVzO154kqUaVBS3t7akz55wbOLw51/Cht5dYOr7AR3wyLtNhfsmnVlhpF/VchRtyVGqeji37YuFX2c/+76hOuHn/G+XlUvd3GuBgjWrqUV29u2dLvwPywxO5Vk2+MPgjYEtpsIPEsCvrtVMMjvgFCduWFhu86vy4IKtFcryoSdIq7y895NfFWTRaMRzWnnpN3NXlV3bwVvP5A9qVER2VTDke5vXOPemf6x965Z2Q31IecFFcWVy6vsUtgXVbsrrPS29ob9O1Z98iYrLdkF/UP5aUubhdwIn55Uth8RNSVz1WmZeav+Htk7ZnQ9DcK82IU6et+OqgazGz947K3e2X/4Prfzd3rGjWv50X3HPZzYXZk+CQNLU/i+E1UsEUjrFjfvoqIbvuKfX3h8hTbsiBW7uC4scc7dds9NO9J13WclimGeJlpA9cKui/1lhfZDlp8VOD6Gdtqc++SK5YxA6MHCn4te5kbrRzuesZTdHpflc1op9x+JIa3bXSyKvcV2RgzYonfp9UGXmsOro58alwYfPL8eP5fdpLru8InXHdcLQ0T+AfEimU9GxiJX4SWvZSkUXwpNEdIOczlIsRGnyCEbvP0IUdIaoaQ79S5F6aO1LscRzgIbbo9xgShXDTz2w1WDrYU7LGpwxalpEuyUuMyEuMT4tIyMwA3Z6RkJU6zRJqdkoCm/k27TP+Zvog2JGbFxWdIkhF6Ds3+2YANBqsP9jGwPOI8HywHrAasK9hHwbqBNSHmo8VxJCxPix+biOei4zjWPMcZzHMcc57j9CjjmIS/C8ELfT+xvxFYU+K8HdjGW5rpn7b58X17YoHiCiHugtWvmV8eeyd1q9+UVv884/In712/NdieGTeNEaH/RcT1QIpeuYQfn8gPUfKmnecT558n/K0peeDxDsvsC/pK1d/zKPmR/eZC6F/X9a0n+poWh3+fccJ1jGN6n3FUEzPzkeurTT+4viCwUsp90SPmswd7nHF3f0TxzwH/EHy/wbbAejgDFwLvxOOAzwMnAw8Ai4FV+PkBHA6JC4CLgR2BS4H5wOXAbOAK4DHQYzWwCrgWuANYzxDqATYErgdmAR8HZgMXA5sCFwKbAecAmwMnA1sAi4H5wEJgS2ABsBWwI7C1IfG8AWYD2wGPQR8LgFXAK4E7gL1x/cA+hrP15o/rBw7A9QMH4vqB1+D6gcNw/cDhuH7gWsPZ7w9tffmgdDGG5qaLFjRbFxxCF7iPC4k+zSH6FOsC9ynWBe5LrAvch1gXuA+xLnAfYl3c6QvN7HXHupjrOpPrtwzrmvJ+5xD+HsQ4N8q89sQ8ZH6PE+uva15uDykvN8p12ng9Snxy3Y2ntnb/3l+Q+4oxuM+kHlj/2d/M7HBcie8CPJ7UFT5PvtfYtPfn+Iw/Xg9/Sj32UI81MZ+2+sh1xflfI/Inx3EJP76OdZpS9kd6RBw+kY+Ksp44PpP4zjClPNfwPGSchdYp4yHpFM1Rp+h/nT4QnTaOLaxOtX1n0vbJ89Ufg6I/Wp42Wt7v5Pz6lPl0fX+QcRoofUHL4859Gp793XFM3nZ2RLraeKHj4uv/AC5SDlxMFQAA'
}
# roda elevado, só lê sensores e fecha junto com o CEBEP
$global:TempHelper = @'
$ErrorActionPreference = 'Stop'
$env:PSModulePath = "$PSHOME\Modules"
try {
    $view = [IO.MemoryMappedFiles.MemoryMappedFile]::OpenExisting($map).CreateViewAccessor()
} catch { exit 1 }
function send($o) {
    $o.t = [DateTime]::UtcNow.Ticks
    $bytes = [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json $o -Compress -Depth 4))
    if ($bytes.Length -lt 8000) { $view.Write(0, [int]$bytes.Length); $view.WriteArray(4, $bytes, 0, $bytes.Length) }
}
try {
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class CebepIo {
    [DllImport("kernel32", CharSet = CharSet.Unicode)] public static extern IntPtr LoadLibrary(string path);
    [DllImport("PawnIOLib.dll")] public static extern int pawnio_open(out IntPtr handle);
    [DllImport("PawnIOLib.dll")] public static extern int pawnio_load(IntPtr handle, byte[] blob, IntPtr size);
    [DllImport("PawnIOLib.dll", CharSet = CharSet.Ansi)] public static extern int pawnio_execute(IntPtr handle, string name, ulong[] input, IntPtr inputSize, ulong[] output, IntPtr outputSize, out IntPtr returned);
}
"@
    $dir = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\PawnIO' -ErrorAction SilentlyContinue).InstallLocation
    if (-not $dir) { $dir = Join-Path $env:ProgramFiles 'PawnIO' }
    if ([CebepIo]::LoadLibrary((Join-Path $dir.Trim('"') 'PawnIOLib.dll')) -eq [IntPtr]::Zero) { throw 'Driver PawnIO não encontrado.' }
    $packed = New-Object IO.MemoryStream(, [Convert]::FromBase64String($module))
    $plain = New-Object IO.MemoryStream
    (New-Object IO.Compression.GZipStream($packed, [IO.Compression.CompressionMode]::Decompress)).CopyTo($plain)
    $blob = $plain.ToArray()
    $handle = [IntPtr]::Zero
    if ([CebepIo]::pawnio_open([ref]$handle) -ne 0) { throw 'O driver PawnIO não abriu. Reinicie o PC.' }
    if ([CebepIo]::pawnio_load($handle, $blob, [IntPtr]$blob.Length) -ne 0) { throw 'Este processador não é compatível com a leitura.' }
    function read([string]$call, [uint64]$address) {
        $in = [uint64[]]@($address); $result = [uint64[]]@(0); $count = [IntPtr]::Zero
        if ([CebepIo]::pawnio_execute($handle, $call, $in, [IntPtr]1, $result, [IntPtr]1, [ref]$count) -ne 0) { throw 'O sensor do processador não respondeu.' }
        $result[0]
    }
    $lock = $null
    if ($vendor -eq 'amd') { try { $lock = New-Object Threading.Mutex($false, 'Global\Access_PCI') } catch {} }
    $disks = @(); $tick = 0
    while ((Get-Process -Id $parent -ErrorAction SilentlyContinue) -and $view.ReadByte(8191) -eq 0) {
        $cpu = $null
        if ($vendor -eq 'amd') {
            $held = $false
            if ($lock) { try { $held = $lock.WaitOne(200) } catch [Threading.AbandonedMutexException] { $held = $true } }
            if ($held -or -not $lock) {
                try { $raw = read 'ioctl_read_smn' 0x59800 } finally { if ($held) { $lock.ReleaseMutex() } }
                $cpu = (($raw -shr 21) -band 0x7FF) * 0.125
                if (($raw -band 0x80000) -or ($raw -band 0x30000) -eq 0x30000) { $cpu -= 49 }
                $cpu -= $offset
            }
        } else {
            $max = ((read 'ioctl_read_msr' 0x1A2) -shr 16) -band 0xFF
            $cpu = $max - (((read 'ioctl_read_msr' 0x1B1) -shr 16) -band 0x7F)
        }
        if ($cpu -le 0 -or $cpu -ge 125) { $cpu = $null }
        if ($tick % 15 -eq 0) {
            $disks = @(Get-PhysicalDisk -ErrorAction SilentlyContinue | ForEach-Object { $disk = $_; $c = $disk | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue; if ($c.Temperature -gt 0) { @{ name = "$($disk.FriendlyName)"; value = [int]$c.Temperature } } })
        }
        $tick++
        if ($null -ne $cpu) { send @{ cpu = [Math]::Round($cpu, 1); disks = $disks } }
        Start-Sleep -Seconds 2
    }
} catch { send @{ error = "$($_.Exception.Message)" } }
'@
$global:TempMap = [IO.MemoryMappedFiles.MemoryMappedFile]::CreateOrOpen("Local\CEBEP-Temp-$PID", 8192)

function global:Test-PawnIo {
    $dir = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\PawnIO' -ErrorAction SilentlyContinue).InstallLocation
    if (-not $dir) { $dir = Join-Path $env:ProgramFiles 'PawnIO' }
    Test-Path -LiteralPath (Join-Path $dir.Trim('"') 'PawnIOLib.dll')
}
function global:Install-PawnIo {
    if (-not (Ask "Instalar o driver PawnIO 2.2.0?`n`n- É um driver assinado, de código aberto, não é feito pela CEBEP.`n- Não abre janela nem deixa programa rodando.`n- O Windows vai pedir permissão de administrador.")) { return }
    $global:IsBusy = $true; $global:CancelOperation = $false
    $workDir = Join-Path $global:TempRoot ([guid]::NewGuid().ToString('N'))
    try {
        New-Item -ItemType Directory -Path $workDir -Force | Out-Null
        $setup = Join-Path $workDir 'PawnIO_setup.exe'
        Receive-File -Url 'https://github.com/namazso/PawnIO.Setup/releases/download/2.2.0/PawnIO_setup.exe' -Destination $setup -DisplayName 'PawnIO'
        if (-not (Test-Sha256 -Path $setup -Expected '1f519a22e47187f70a1379a48ca604981c4fcf694f4e65b734aaa74a9fba3032')) { throw 'Falha de integridade SHA-256. Nada foi instalado.' }
        $process = Start-Process -FilePath $setup -PassThru
        while (-not $process.HasExited) { Set-UiStatus 'Instalando o driver...' 100; Start-Sleep -Milliseconds 200 }
    } catch {
        [void][Windows.MessageBox]::Show($_.Exception.Message, 'CEBEP', 'OK', 'Error')
    } finally {
        Remove-Item -LiteralPath $workDir -Recurse -Force -ErrorAction SilentlyContinue
        $global:IsBusy = $false; Set-UiStatus 'Pronto.' 0
    }
}
function global:Enable-Temperatures {
    if ($global:IsBusy) { return }
    if (-not (Test-PawnIo)) { Install-PawnIo; if (-not (Test-PawnIo)) { return } }
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    if ($cpu.Manufacturer -match 'AMD') { $vendor = 'amd' } elseif ($cpu.Manufacturer -match 'Intel') { $vendor = 'intel' } else { Set-UiStatus 'Processador não compatível.'; return }
    # alguns Ryzen antigos informam um valor deslocado
    $offset = if ($cpu.Name -match '(1600X|1700X|1800X)') { 20 } elseif ($cpu.Name -match '2700X') { 10 } elseif ($cpu.Name -match 'Threadripper (19|29)') { 27 } else { 0 }
    $view = $global:TempMap.CreateViewAccessor()
    try {
        $view.Write(8191, [byte]0); $view.Write(0, [int]0)
        $head = "`$parent = $PID; `$map = 'Local\CEBEP-Temp-$PID'; `$vendor = '$vendor'; `$offset = $offset; `$module = '$($global:TempModules[$vendor])'`n"
        $code = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($head + $global:TempHelper))
        Start-Process (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') -Verb RunAs -WindowStyle Hidden -ArgumentList "-NoProfile -EncodedCommand $code"
        Set-UiStatus 'Ativando. A temperatura aparece em alguns segundos.'
    } catch { Set-UiStatus 'Permissão de administrador não concedida. Nada foi ativado.' }
    finally { $view.Dispose() }
}
# com o CEBEP elevado, abre os outros programas como usuário comum
function global:Start-AsUser([string]$Path) {
    if ($global:IsElevated) { Start-Process explorer.exe "`"$Path`"" } else { Start-Process -FilePath $Path }
}
function global:Set-AdminMode {
    if ($global:IsBusy) { return }
    if ($null -eq (Get-Pref 'admin_sempre')) { Set-Pref 'admin_sempre' 0 }
    if ("$(Get-Pref 'admin_sempre')" -eq '1' -and $global:IsElevated) {
        if (Ask "Parar de abrir o CEBEP como administrador?`n`nVale a partir da próxima abertura.") { Set-Pref 'admin_sempre' 0; Show-Page 'monitor' }
        return
    }
    $answer = [Windows.MessageBox]::Show("Abrir o CEBEP sempre como administrador?`n`nSIM: o app reabre agora e a temperatura liga sozinha. O Windows ainda pede uma confirmação a cada abertura.`n`nNÃO: liga a temperatura só desta vez.`n`nTudo o que o app abrir ou instalar também terá mais permissões.", 'CEBEP', 'YesNoCancel', 'Question')
    if ($answer -eq 'No') { Enable-Temperatures; return }
    if ($answer -ne 'Yes') { return }
    if (-not (Test-PawnIo)) { Install-PawnIo; if (-not (Test-PawnIo)) { return } }
    Set-Pref 'admin_sempre' 1
    if ($global:IsElevated) { Enable-Temperatures; Show-Page 'monitor'; return }
    try { Start-AsAdmin } catch { Set-Pref 'admin_sempre' 0; Set-UiStatus 'Permissão não concedida. Nada mudou.'; return }
    $global:Restarting = $true
    $global:Win.Close()
}
function global:Disable-Temperatures {
    $view = $global:TempMap.CreateViewAccessor()
    try { $view.Write(8191, [byte]1); $view.Write(0, [int]0) } finally { $view.Dispose() }
    Set-UiStatus 'Leitura de temperatura desligada.'
}

$global:PageT = ${function:Show-Page}
function global:Show-Page {
    param([string]$Page)
    if ($global:IsBusy) { return }
    & $global:PageT $Page
    if ($Page -ne 'monitor' -or (-not $global:IsAdmin -and $global:Cfg.off.monitor)) { return }
    # pergunta uma única vez; depois fica no botão "Temperatura"
    if ($null -eq (Get-Pref 'admin_sempre')) {
        [void]$global:Win.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::ApplicationIdle, [Action]{ Set-AdminMode })
    }
}

try {
    Show-Page 'home'; $global:Clock.Start()
    # já elevado e com a opção ligada: a temperatura começa sozinha
    if ($global:IsElevated -and "$(Get-Pref 'admin_sempre')" -eq '1' -and (Test-PawnIo)) {
        [void]$global:Win.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::ApplicationIdle, [Action]{ Enable-Temperatures })
    }
    # se a janela já foi fechada (reinício de atualização), sai sem mostrar erro
    if (-not $global:WinClosed) {
        $global:Win.Add_Closed({ [Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown() })
        $global:Win.Show(); [Windows.Threading.Dispatcher]::Run()
    } elseif (-not $global:Restarting) {
        Show-Notice 'O app não abriu' 'Clique em Reabrir o app.' 'A janela foi fechada antes de aparecer.'
    }
}
catch {
    if (-not $global:Restarting) { Show-Notice 'O app não abriu direito' 'Clique em Reabrir o app.' ($_.Exception.Message + "`r`n" + $_.InvocationInfo.PositionMessage) }
}
finally { $global:Clock.Stop(); $global:Tray.Visible = $false; $global:Tray.Dispose() }
