# Senha do BlockRan, usada na instalacao e na remocao.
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
