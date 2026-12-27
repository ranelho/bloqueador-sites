# Senha do bloqueador, usada pelo instalador e pelo desinstalador.
# A senha nunca e gravada: o config.json guarda so um hash com sal (PBKDF2).
$IteracoesSenha = 200000

function Get-HashSenha([string]$Senha, [byte[]]$Sal, [int]$Iteracoes) {
    $kdf = New-Object Security.Cryptography.Rfc2898DeriveBytes -ArgumentList $Senha, $Sal, $Iteracoes
    try { return [Convert]::ToBase64String($kdf.GetBytes(20)) } finally { $kdf.Dispose() }
}

function New-RegistroSenha([string]$Senha) {
    $sal = New-Object byte[] 16
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($sal) } finally { $rng.Dispose() }
    return @{
        sal = [Convert]::ToBase64String($sal)
        iteracoes = $IteracoesSenha
        hash = Get-HashSenha $Senha $sal $IteracoesSenha
    }
}

function Test-Senha([string]$Senha, $Registro) {
    $h = Get-HashSenha $Senha ([Convert]::FromBase64String($Registro.sal)) ([int]$Registro.iteracoes)
    return $h -ceq $Registro.hash
}

function Read-Senha([string]$Pergunta) {
    $s = Read-Host $Pergunta -AsSecureString
    return (New-Object Net.NetworkCredential '', $s).Password
}

# Pede uma senha nova, duas vezes.
function Read-SenhaNova {
    Write-Host 'Crie a senha do bloqueador. Ela nao aparece na tela enquanto voce digita.' -ForegroundColor Cyan
    while ($true) {
        $a = Read-Senha 'Senha nova (minimo 8 caracteres)'
        if ($a.Length -lt 8) { Write-Host 'Senha curta demais.' -ForegroundColor Yellow; continue }
        if ($a -cne (Read-Senha 'Repita a senha')) { Write-Host 'As senhas nao conferem.' -ForegroundColor Yellow; continue }
        return $a
    }
}

# Tres tentativas. Interrompe o script chamador se errar todas.
function Confirm-Senha($Registro) {
    for ($i = 1; $i -le 3; $i++) {
        if (Test-Senha (Read-Senha 'Senha do bloqueador') $Registro) { return }
        Write-Host "Senha incorreta ($i de 3)." -ForegroundColor Red
        Start-Sleep -Seconds 2
    }
    throw 'Senha incorreta. Nada foi alterado.'
}
