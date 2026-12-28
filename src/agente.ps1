# BlockRan - agente. Roda como SYSTEM pela tarefa agendada "BlockRan".
# Compativel com o Windows PowerShell 5.1 (ja vem no Windows Home e Pro).
param([switch]$SomenteFuncoes)

$ErrorActionPreference = 'Stop'
$Pasta      = Split-Path -Parent $MyInvocation.MyCommand.Path
$ArqConfig  = Join-Path $Pasta 'config.json'
$ArqLista   = Join-Path $Pasta 'lista.json'
$ArqLog     = Join-Path $Pasta 'agente.log'
$Navegadores = @('HKLM:\SOFTWARE\Policies\Google\Chrome', 'HKLM:\SOFTWARE\Policies\Microsoft\Edge')

# O agente roda como SYSTEM: estes processos nunca sao encerrados, mesmo se entrarem na lista por engano.
$Protegidos = @('system','idle','registry','smss','csrss','wininit','winlogon','services','lsass','svchost',
    'explorer','dwm','fontdrvhost','sihost','taskhostw','spoolsv','msmpeng','powershell','conhost',
    'whatsapp','whatsapp.root','msedgewebview2')

function Write-Log([string]$Texto) {
    try {
        if ((Test-Path $ArqLog) -and (Get-Item $ArqLog).Length -gt 1MB) { Move-Item $ArqLog "$ArqLog.antigo" -Force }
        Add-Content -Path $ArqLog -Value ('{0:yyyy-MM-dd HH:mm:ss}  {1}' -f (Get-Date), $Texto) -Encoding UTF8
    } catch { }
}

# "https://www.Site.com/abc" -> "site.com/abc". Retorna $null se nao parecer um endereco.
function ConvertTo-Endereco([string]$Texto) {
    $t = $Texto.Trim().ToLowerInvariant() -replace '^[a-z]+://', '' -replace '^www\.', '' -replace '/+$', ''
    if ($t -match '^[a-z0-9-]+(\.[a-z0-9-]+)+(/[^\s"]*)?$') { return $t }
    return $null
}

function ConvertTo-Palavra([string]$Texto) {
    $t = $Texto.Trim().ToLowerInvariant()
    if ($t -match '^[a-z0-9.-]{3,}$') { return $t }
    return $null
}

function ConvertTo-Programa([string]$Texto) {
    $t = $Texto.Trim().ToLowerInvariant() -replace '\.exe$', ''
    if ($t -match '^[a-z0-9 ._-]+$' -and $Protegidos -notcontains $t) { return $t }
    return $null
}

function ConvertTo-Itens($Itens, [string]$Conversor, [string]$Rotulo, $Ignorados) {
    foreach ($item in @($Itens)) {
        if ([string]::IsNullOrWhiteSpace([string]$item)) { continue }
        $v = & $Conversor ([string]$item)
        if ($v) { $v } else { [void]$Ignorados.Add("${Rotulo}: $item") }
    }
}

# Le a lista e devolve as regras deste PC: tudo, menos os servicos em $Excecoes.
# Lista quebrada gera erro, e o agente mantem a anterior.
function Read-Lista([string]$Json, [string[]]$Excecoes = @()) {
    $bruto = $Json | ConvertFrom-Json
    if ($null -eq $bruto -or $bruto.PSObject.Properties.Name -notcontains 'servicos') { throw 'lista sem o campo "servicos"' }
    $ign = New-Object System.Collections.ArrayList
    if ($bruto.PSObject.Properties.Name -contains 'sites') { [void]$ign.Add('campo "sites" fora de "servicos"') }

    $servicos = @()
    foreach ($s in @($bruto.servicos)) {
        $nome = ([string]$s.nome -replace '\s+', ' ').Trim()
        $sites = @(ConvertTo-Itens $s.sites 'ConvertTo-Endereco' "$nome, sites" $ign)
        if (-not $nome -or $sites.Count -eq 0) { [void]$ign.Add("servico sem nome ou sem site valido: $nome"); continue }
        $servicos += [pscustomobject]@{
            nome      = $nome
            sites     = $sites
            palavras  = @(ConvertTo-Itens $s.palavras 'ConvertTo-Palavra' "$nome, palavras" $ign)
            programas = @(ConvertTo-Itens $s.programas 'ConvertTo-Programa' "$nome, programas" $ign)
            liberado  = $Excecoes -contains $nome
        }
    }
    if ($servicos.Count -eq 0) { throw 'lista sem nenhum servico valido' }

    $bloqueados = @($servicos | Where-Object { -not $_.liberado })
    $excluidos  = @($servicos | Where-Object { $_.liberado })
    return @{
        servicos  = $servicos
        sites     = @($bloqueados | ForEach-Object { $_.sites } | Select-Object -Unique)
        palavras  = @(@($bloqueados | ForEach-Object { $_.palavras }) + @(ConvertTo-Itens $bruto.palavras 'ConvertTo-Palavra' 'palavras' $ign) | Where-Object { $_ } | Select-Object -Unique)
        programas = @(@($bloqueados | ForEach-Object { $_.programas }) + @(ConvertTo-Itens $bruto.programas 'ConvertTo-Programa' 'programas' $ign) | Where-Object { $_ } | Select-Object -Unique)
        liberados = @(@($excluidos | ForEach-Object { $_.sites }) + @(ConvertTo-Itens $bruto.liberados 'ConvertTo-Endereco' 'liberados' $ign) | Where-Object { $_ } | Select-Object -Unique)
        excecoes  = @($excluidos | ForEach-Object { $_.nome })
        ignorados = @($ign)
    }
}

# Regras por palavra: um script de proxy que manda enderecos com a palavra para uma porta fechada.
# O resto sai direto, sem passar por servidor nenhum.
function New-ProxyJson($Lista) {
    if ($Lista.palavras.Count -eq 0) { return $null }
    $p = ConvertTo-Json -Compress -InputObject @($Lista.palavras)
    $l = ConvertTo-Json -Compress -InputObject @($Lista.liberados | ForEach-Object { ($_ -split '/')[0] })
    $pac = 'function FindProxyForURL(u,h){h=h.toLowerCase();var i,l=' + $l + ',p=' + $p + ';' +
        'for(i=0;i<l.length;i++){if(h===l[i]||h.slice(-l[i].length-1)==="."+l[i])return "DIRECT";}' +
        'for(i=0;i<p.length;i++){if(h.indexOf(p[i])>=0)return "PROXY 127.0.0.1:9";}return "DIRECT";}'
    $b64 = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes($pac))
    return ConvertTo-Json -Compress -InputObject ([ordered]@{
        ProxyMode = 'pac_script'
        ProxyPacUrl = "data:application/x-ns-proxy-autoconfig;base64,$b64"
        ProxyPacMandatory = $true
    })
}

function Get-ValoresLista([string]$Chave) {
    if (-not (Test-Path $Chave)) { return @() }
    $k = Get-Item $Chave
    return @($k.GetValueNames() | Sort-Object { [int]($_ -replace '\D', '0') } | ForEach-Object { [string]$k.GetValue($_) })
}

# So grava quando mudou: gravar sem necessidade faz o navegador recarregar as politicas.
function Set-ListaRegistro([string]$Chave, [string[]]$Valores) {
    $Valores = @($Valores | Where-Object { $_ })
    if (((Get-ValoresLista $Chave) -join "`n") -ceq ($Valores -join "`n")) { return $false }
    if (Test-Path $Chave) { Remove-Item $Chave -Recurse -Force }
    if ($Valores.Count -gt 0) {
        New-Item $Chave -Force | Out-Null
        for ($i = 0; $i -lt $Valores.Count; $i++) {
            New-ItemProperty $Chave -Name ([string]($i + 1)) -Value $Valores[$i] -PropertyType String -Force | Out-Null
        }
    }
    return $true
}

function Set-Politicas($Lista) {
    $proxy = New-ProxyJson $Lista
    $mudou = $false
    foreach ($nav in $Navegadores) {
        if (-not (Test-Path $nav)) { New-Item $nav -Force | Out-Null }
        if (Set-ListaRegistro "$nav\URLBlocklist" $Lista.sites) { $mudou = $true }
        if (Set-ListaRegistro "$nav\URLAllowlist" $Lista.liberados) { $mudou = $true }
        $atual = (Get-ItemProperty $nav).ProxySettings
        if ($proxy -and $atual -cne $proxy) {
            New-ItemProperty $nav -Name ProxySettings -Value $proxy -PropertyType String -Force | Out-Null
            $mudou = $true
        } elseif (-not $proxy -and $atual) {
            Remove-ItemProperty $nav -Name ProxySettings
            $mudou = $true
        }
    }
    return $mudou
}

# Baixa a lista central. So substitui a copia local depois de validar.
function Update-Lista([string]$Url) {
    if (-not $Url) { return }
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $wc = New-Object Net.WebClient
    try {
        $texto = [Text.Encoding]::UTF8.GetString($wc.DownloadData($Url)).TrimStart([char]0xFEFF)
    } finally { $wc.Dispose() }
    [void](Read-Lista $texto)
    [IO.File]::WriteAllText($ArqLista, $texto, (New-Object Text.UTF8Encoding $false))
}

function Stop-Programas($Lista) {
    if ($Lista.programas.Count -eq 0) { return }
    foreach ($proc in @(Get-Process | Where-Object { $Lista.programas -contains $_.ProcessName.ToLowerInvariant() })) {
        try { Stop-Process -Id $proc.Id -Force; Write-Log "programa encerrado: $($proc.ProcessName)" } catch { }
    }
}

if ($SomenteFuncoes) { return }

Write-Log 'agente iniciado'
$lista = $null
$proxima = Get-Date
$ultimoErro = ''
$ultimosIgnorados = ''
$ultimoResumo = ''
$config = $null
while ($true) {
    if ((Get-Date) -ge $proxima -or $proxima -gt (Get-Date).AddMinutes(10)) {
        $erro = ''
        try {
            $config = [IO.File]::ReadAllText($ArqConfig) | ConvertFrom-Json
            Update-Lista $config.urlLista
        } catch { $erro = "nao atualizou a lista, mantendo a ultima valida: $($_.Exception.Message)" }
        try {
            $lista = Read-Lista ([IO.File]::ReadAllText($ArqLista)) @($config.excecoes | Where-Object { $_ })
            $mudou = Set-Politicas $lista
            $resumo = '{0} sites, {1} palavras, {2} programas; liberado neste PC: {3}' -f $lista.sites.Count, $lista.palavras.Count,
                $lista.programas.Count, $(if ($lista.excecoes.Count) { $lista.excecoes -join ', ' } else { 'nada' })
            # O instalador espera esta linha para confirmar que o bloqueio esta ativo.
            if ($mudou -or $resumo -ne $ultimoResumo) { Write-Log "regras em vigor: $resumo" }
            $ultimoResumo = $resumo
            $ign = $lista.ignorados -join '; '
            if ($ign -and $ign -ne $ultimosIgnorados) { Write-Log "itens invalidos ignorados: $ign" }
            $ultimosIgnorados = $ign
        } catch { $erro += " falha ao aplicar: $($_.Exception.Message)" }
        if ($erro -and $erro -ne $ultimoErro) { Write-Log $erro }
        $ultimoErro = $erro
        $proxima = (Get-Date).AddMinutes(5)
    }
    if ($lista) { try { Stop-Programas $lista } catch { } }
    Start-Sleep -Seconds 5
}
