# Remove o bloqueador e todas as regras que ele criou. Use DESINSTALAR.cmd.
$ErrorActionPreference = 'Stop'
$Destino = Join-Path $env:ProgramFiles 'BloqueadorSites'
$Tarefa  = 'BloqueadorSites'
if (-not (Test-Path (Join-Path $Destino 'config.json'))) { throw 'O bloqueador nao esta instalado neste computador.' }
if (Get-ScheduledTask -TaskName $Tarefa -ErrorAction SilentlyContinue) {
    Stop-ScheduledTask -TaskName $Tarefa
    Unregister-ScheduledTask -TaskName $Tarefa -Confirm:$false
    Start-Sleep -Seconds 2
}
foreach ($nav in 'HKLM:\SOFTWARE\Policies\Google\Chrome', 'HKLM:\SOFTWARE\Policies\Microsoft\Edge') {
    foreach ($sub in 'URLBlocklist', 'URLAllowlist') {
        if (Test-Path "$nav\$sub") { Remove-Item "$nav\$sub" -Recurse -Force }
    }
    if ((Test-Path $nav) -and (Get-ItemProperty $nav).ProxySettings) { Remove-ItemProperty $nav -Name ProxySettings }
}
Remove-Item $Destino -Recurse -Force
Write-Host 'Bloqueador removido.' -ForegroundColor Green
