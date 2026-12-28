# BlockRan - instala, remove e confere a senha. Chamado pelo instalador, que passa a senha
# pela variavel de ambiente BLOCKRAN_SENHA (nunca pela linha de comando).
# Codigos de saida: 0 certo, 1 erro, 2 senha incorreta.
param(
    [Parameter(Mandatory = $true)][ValidateSet('VerificarSenha', 'Listar', 'Instalar', 'Remover')][string]$Acao,
    [string]$UrlLista = 'https://raw.githubusercontent.com/ranelho/bloqueador-sites/main/lista.json'
)
$ErrorActionPreference = 'Stop'
trap { Write-Output "ERRO: $_"; exit 1 }

$Nome    = 'BlockRan'
$Destino = Join-Path $env:ProgramFiles $Nome
$Origem  = Split-Path -Parent $MyInvocation.MyCommand.Path
# Versao anterior, antes do nome BlockRan. O instalador assume o lugar dela.
$NomeAntigo    = 'BloqueadorSites'
$DestinoAntigo = Join-Path $env:ProgramFiles $NomeAntigo
$Navegadores   = @('HKLM:\SOFTWARE\Policies\Google\Chrome', 'HKLM:\SOFTWARE\Policies\Microsoft\Edge')
. (Join-Path $Origem 'senha.ps1')

$Senha = [string]$env:BLOCKRAN_SENHA
$env:BLOCKRAN_SENHA = $null

function Get-Config {
    foreach ($p in $Destino, $DestinoAntigo) {
        $arq = Join-Path $p 'config.json'
        if (Test-Path $arq) { return [IO.File]::ReadAllText($arq) | ConvertFrom-Json }
    }
    return $null
}

function Get-RegistroSenha { return (Get-Config).senha }

# Servicos liberados neste PC: os desmarcados na tela do instalador ou, sem ela, os que ja valiam.
function Get-Excecoes {
    $arq = Join-Path $Origem 'excecoes.txt'
    if (Test-Path $arq) { $nomes = [IO.File]::ReadAllLines($arq, [Text.Encoding]::Unicode) } else { $nomes = (Get-Config).excecoes }
    return @($nomes | Where-Object { $_ })
}

function Test-Instalado { return (Test-Path (Join-Path $Destino 'config.json')) -or (Test-Path (Join-Path $DestinoAntigo 'config.json')) }

function Remove-Tarefa([string]$Tarefa) {
    if (Get-ScheduledTask -TaskName $Tarefa -ErrorAction SilentlyContinue) {
        Stop-ScheduledTask -TaskName $Tarefa
        Unregister-ScheduledTask -TaskName $Tarefa -Confirm:$false
        Start-Sleep -Seconds 2
    }
}

function Install-BlockRan($RegistroSenha, [string[]]$Excecoes) {
    New-Item $Destino -ItemType Directory -Force | Out-Null
    foreach ($arq in 'agente.ps1', 'setup.ps1', 'senha.ps1', 'diagnostico.ps1', 'DIAGNOSTICO.cmd', 'lista.json') {
        Copy-Item (Join-Path $Origem $arq) $Destino -Force
    }
    # So SYSTEM e administradores leem o config.json, para ninguem tentar adivinhar a senha pelo hash.
    $arqConfig = Join-Path $Destino 'config.json'
    [IO.File]::WriteAllText($arqConfig, (@{ urlLista = $UrlLista; excecoes = @($Excecoes | Where-Object { $_ }); senha = $RegistroSenha } | ConvertTo-Json))
    & "$env:SystemRoot\System32\icacls.exe" $arqConfig /inheritance:r /grant:r '*S-1-5-18:F' '*S-1-5-32-544:F' | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Nao consegui proteger o config.json.' }

    Remove-Tarefa $Nome
    Remove-Tarefa $NomeAntigo
    $acaoTarefa = New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" `
        -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$Destino\agente.ps1`""
    $gatilhos = @(
        (New-ScheduledTaskTrigger -AtStartup),
        (New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 1) -RepetitionDuration (New-TimeSpan -Days 3650))
    )
    $opcoes = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable
    $opcoes.ExecutionTimeLimit = 'PT0S'
    $conta = New-ScheduledTaskPrincipal -UserId 'S-1-5-18' -LogonType ServiceAccount -RunLevel Highest
    Register-ScheduledTask -TaskName $Nome -Action $acaoTarefa -Trigger $gatilhos -Settings $opcoes -Principal $conta `
        -Description 'BlockRan: aplica a lista de sites bloqueados da empresa.' -Force | Out-Null
    $inicio = Get-Date
    Start-ScheduledTask -TaskName $Nome

    # Espera o agente escrever "regras em vigor" depois deste inicio.
    $log = Join-Path $Destino 'agente.log'
    $marca = $inicio.AddSeconds(-1).ToString('yyyy-MM-dd HH:mm:ss')
    $ativo = $false
    while (-not $ativo -and (Get-Date) -lt $inicio.AddSeconds(60)) {
        Start-Sleep -Seconds 2
        if (-not (Test-Path $log)) { continue }
        $ativo = @(Get-Content $log -Tail 10 -Encoding UTF8 | Where-Object {
            $_ -match '^(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d)  regras em vigor' -and $Matches[1] -ge $marca }).Count -gt 0
    }
    if (-not $ativo) { throw "O agente nao confirmou o bloqueio em 60 segundos. Veja $log" }
    if (Test-Path $DestinoAntigo) { Remove-Item $DestinoAntigo -Recurse -Force }
}

switch ($Acao) {
    'VerificarSenha' {
        $reg = Get-RegistroSenha
        if ($reg -and -not (Test-Senha $Senha $reg)) { Write-Output 'Senha incorreta.'; exit 2 }
        exit 0
    }
    # Baixa a lista central e grava lista.txt para a tela do instalador:
    # origem (central ou local) e, por servico, tres linhas: 1 bloqueado ou 0 liberado, nome, sites.
    'Listar' {
        . (Join-Path $Origem 'agente.ps1') -SomenteFuncoes
        $fonte = 'central'
        try { Update-Lista $UrlLista } catch { $fonte = 'local' }
        $lista = Read-Lista ([IO.File]::ReadAllText($ArqLista)) (Get-Excecoes)
        $linhas = @($fonte)
        foreach ($s in $lista.servicos) { $linhas += [string][int](-not $s.liberado); $linhas += $s.nome; $linhas += ($s.sites -join ', ') }
        [IO.File]::WriteAllLines((Join-Path $Origem 'lista.txt'), [string[]]$linhas, [Text.Encoding]::Unicode)
        exit 0
    }
    'Instalar' {
        $reg = Get-RegistroSenha
        if ($reg) {
            if (-not (Test-Senha $Senha $reg)) { Write-Output 'Senha incorreta. Nada foi alterado.'; exit 2 }
        } else {
            if ($Senha.Length -lt 8) { throw 'A senha precisa ter pelo menos 8 caracteres.' }
            if (-not (Test-Instalado)) {
                foreach ($nav in $Navegadores) {
                    $temProxy = (Test-Path $nav) -and (Get-ItemProperty $nav).ProxySettings
                    if ((Test-Path "$nav\URLBlocklist") -or (Test-Path "$nav\URLAllowlist") -or $temProxy) {
                        throw "Outro programa ja controla os sites deste navegador ($nav). Nada foi alterado."
                    }
                }
            }
            $reg = New-RegistroSenha $Senha
        }
        $excecoes = @(Get-Excecoes)
        Write-Output 'Instalando e aplicando as regras...'
        Install-BlockRan $reg $excecoes
        Write-Output 'Regras ativas no Chrome e no Edge.'
        Write-Output "Liberado neste PC: $(if ($excecoes.Count) { $excecoes -join ', ' } else { 'nada' })"
        Write-Output ''
        Write-Output 'Contas ADMINISTRADORAS deste PC (conseguem desfazer o bloqueio):'
        try { Get-LocalGroupMember -SID 'S-1-5-32-544' | ForEach-Object { Write-Output "   $($_.Name)" } }
        catch { Write-Output '   nao consegui listar, confira em Configuracoes, Contas' }
        exit 0
    }
    'Remover' {
        $reg = Get-RegistroSenha
        if ($reg -and -not (Test-Senha $Senha $reg)) { Write-Output 'Senha incorreta. Nada foi alterado.'; exit 2 }
        Remove-Tarefa $Nome
        foreach ($nav in $Navegadores) {
            foreach ($sub in 'URLBlocklist', 'URLAllowlist') {
                if (Test-Path "$nav\$sub") { Remove-Item "$nav\$sub" -Recurse -Force }
            }
            if ((Test-Path $nav) -and (Get-ItemProperty $nav).ProxySettings) { Remove-ItemProperty $nav -Name ProxySettings }
        }
        Write-Output 'Regras removidas do Chrome e do Edge.'
        exit 0
    }
}
