# Mostra se o bloqueador esta ativo neste PC. So le, nao altera nenhuma regra. Use DIAGNOSTICO.cmd.
$Pasta = Split-Path -Parent $MyInvocation.MyCommand.Path
$Saida = Join-Path $Pasta 'diagnostico.txt'
$Destino = Join-Path $env:ProgramFiles 'BloqueadorSites'
& {
    "Data: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')   PowerShell: $($PSVersionTable.PSVersion)"
    try { "Windows: $((Get-CimInstance Win32_OperatingSystem).Caption)" } catch { "Windows: $_" }
    "Agente instalado: $(Test-Path (Join-Path $Destino 'agente.ps1'))"
    foreach ($nav in 'HKLM:\SOFTWARE\Policies\Google\Chrome', 'HKLM:\SOFTWARE\Policies\Microsoft\Edge') {
        ''
        "== $nav"
        foreach ($sub in 'URLBlocklist', 'URLAllowlist') {
            if (Test-Path "$nav\$sub") {
                $k = Get-Item "$nav\$sub"
                "${sub}: " + (($k.GetValueNames() | ForEach-Object { $k.GetValue($_) }) -join ', ')
            } else { "${sub}: (nao existe)" }
        }
        "ProxySettings: $(if (Test-Path $nav) { (Get-ItemProperty $nav).ProxySettings })"
    }
    ''
    '== Navegadores e WhatsApp abertos agora'
    Get-Process | Where-Object { $_.ProcessName -match '^(chrome|msedge|firefox|opera|brave|vivaldi|whatsapp.*|telegram)$' } |
        Group-Object ProcessName | ForEach-Object {
            $p = $_.Group | Sort-Object StartTime | Select-Object -First 1
            "$($_.Name)  x$($_.Count)  aberto desde $($p.StartTime)  versao $($p.FileVersion)"
        }
    ''
    '== Ultimas linhas do agente.log'
    Get-Content (Join-Path $Destino 'agente.log') -Tail 20 -ErrorAction SilentlyContinue
} 2>&1 | Out-String -Width 400 | Set-Content $Saida -Encoding UTF8
Get-Content $Saida -Encoding UTF8
Write-Host ''
Write-Host "Salvo em $Saida" -ForegroundColor Green
