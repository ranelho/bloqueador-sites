# Instala ou atualiza o bloqueador neste computador. Use INSTALAR.cmd.
# Outra lista central: instalar.ps1 -UrlLista https://...   Lista desta pasta: instalar.ps1 -UrlLista ''
param([string]$UrlLista)
$ErrorActionPreference = 'Stop'
trap { Write-Host ''; Write-Host "ERRO: $_" -ForegroundColor Red; exit 1 }
$Destino = Join-Path $env:ProgramFiles 'BloqueadorSites'
$Tarefa  = 'BloqueadorSites'
$UrlPadrao = 'https://raw.githubusercontent.com/ranelho/bloqueador-sites/main/lista.json'
$Origem  = Split-Path -Parent $MyInvocation.MyCommand.Path

$eu = New-Object Security.Principal.WindowsPrincipal ([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $eu.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Rode como administrador (use INSTALAR.cmd).' }

. (Join-Path $Origem 'senha.ps1')
$ArqConfig = Join-Path $Destino 'config.json'
$jaInstalado = Test-Path $ArqConfig
$registroSenha = $null
if ($jaInstalado) {
    $registroSenha = ([IO.File]::ReadAllText($ArqConfig) | ConvertFrom-Json).senha
    if ($registroSenha) { Confirm-Senha $registroSenha }
} else {
    foreach ($nav in 'HKLM:\SOFTWARE\Policies\Google\Chrome', 'HKLM:\SOFTWARE\Policies\Microsoft\Edge') {
        $temProxy = (Test-Path $nav) -and (Get-ItemProperty $nav).ProxySettings
        if ((Test-Path "$nav\URLBlocklist") -or (Test-Path "$nav\URLAllowlist") -or $temProxy) {
            throw "Ja existem regras de outro programa em $nav. Nada foi alterado. Remova a outra ferramenta antes."
        }
    }
}

if (-not $PSBoundParameters.ContainsKey('UrlLista')) { $UrlLista = $UrlPadrao }
$UrlLista = $UrlLista.Trim()
if ($UrlLista -and $UrlLista -notmatch '^https://') { throw 'O endereco da lista precisa comecar com https://' }

Write-Host "Lista central: $(if ($UrlLista) { $UrlLista } else { 'arquivo desta pasta' })"
Write-Host ''
if (-not $registroSenha) { $registroSenha = New-RegistroSenha (Read-SenhaNova) }

if (Get-ScheduledTask -TaskName $Tarefa -ErrorAction SilentlyContinue) { Stop-ScheduledTask -TaskName $Tarefa }
New-Item $Destino -ItemType Directory -Force | Out-Null
Copy-Item (Join-Path $Origem 'agente.ps1') $Destino -Force
Copy-Item (Join-Path $Origem 'lista.json') $Destino -Force
[IO.File]::WriteAllText($ArqConfig, (@{ urlLista = $UrlLista; senha = $registroSenha } | ConvertTo-Json))
# So SYSTEM e administradores leem o config.json, para ninguem tentar adivinhar a senha pelo hash.
& "$env:SystemRoot\System32\icacls.exe" $ArqConfig /inheritance:r /grant:r '*S-1-5-18:F' '*S-1-5-32-544:F' | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Nao consegui proteger o config.json.' }

$acao = New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" `
    -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$Destino\agente.ps1`""
$gatilhos = @(
    (New-ScheduledTaskTrigger -AtStartup),
    (New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 1) -RepetitionDuration (New-TimeSpan -Days 3650))
)
$opcoes = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable
$opcoes.ExecutionTimeLimit = 'PT0S'
$conta = New-ScheduledTaskPrincipal -UserId 'S-1-5-18' -LogonType ServiceAccount -RunLevel Highest
Register-ScheduledTask -TaskName $Tarefa -Action $acao -Trigger $gatilhos -Settings $opcoes -Principal $conta -Force | Out-Null
Start-ScheduledTask -TaskName $Tarefa

Start-Sleep -Seconds 12
Write-Host ''
Write-Host '--- Registro do agente ---'
Get-Content (Join-Path $Destino 'agente.log') -Tail 5 -ErrorAction SilentlyContinue
$ok = Test-Path 'HKLM:\SOFTWARE\Policies\Google\Chrome\URLBlocklist'
if ($ok) { Write-Host 'INSTALADO. Confira em chrome://policy e edge://policy.' -ForegroundColor Green }
else { Write-Host 'ATENCAO: as regras ainda nao apareceram. Veja o agente.log.' -ForegroundColor Red }

$abertos = @(Get-Process -Name chrome, msedge -ErrorAction SilentlyContinue)
if ($ok -and $abertos.Count -gt 0) {
    Write-Host ''
    Write-Host 'O Chrome ou o Edge esta aberto. Paginas ja carregadas so sao bloqueadas depois de reabrir.' -ForegroundColor Yellow
    if ((Read-Host 'Salve o que estiver aberto. Fechar os dois agora? (S/N)').Trim() -match '^s') {
        $abertos | Stop-Process -Force -ErrorAction SilentlyContinue
        Write-Host 'Navegadores fechados. Pode abrir de novo.' -ForegroundColor Green
    } else { Write-Host 'Reinicie este PC para o bloqueio valer em tudo.' -ForegroundColor Yellow }
}

Write-Host ''
Write-Host 'Contas ADMINISTRADORAS deste PC (quem usa uma delas consegue desfazer o bloqueio):' -ForegroundColor Yellow
try { Get-LocalGroupMember -SID 'S-1-5-32-544' | ForEach-Object { Write-Host "  $($_.Name)" } } catch { net localgroup Administradores }
