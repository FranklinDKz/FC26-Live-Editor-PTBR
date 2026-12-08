# FC 26 Live Editor PT-BR - funções de instalação e backup (sem interface)
Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'

$script:Repo = Split-Path $PSScriptRoot -Parent
$script:Dados = 'C:\FC 26 Live Editor\ptbr'
$script:Saves = Join-Path $env:LOCALAPPDATA 'EA SPORTS FC 26\settings'
$script:ConfigEditor = 'C:\FC 26 Live Editor\le_config.json'
$script:Processos = @('FC26', 'FC26_Trial', 'FC26_Showcase')
$script:Utf8 = New-Object Text.UTF8Encoding($false)
# Só carreiras e elencos. Perfil, controles e arquivos do patch nunca são tocados.
$script:PadraoSave = '^(Cm[A-Za-z]+|Squads)\d{14,}$'
$script:Linha = New-Object Text.RegularExpressions.Regex('^(\s*"([^"\\]+)"\s*:\s*)"((?:[^"\\]|\\.)*)"(\s*,?\s*)$')

function Set-PtCaminhos([string]$Dados, [string]$Saves, [string]$ConfigEditor, [string[]]$Processos) {
    $script:Dados = $Dados; $script:Saves = $Saves; $script:ConfigEditor = $ConfigEditor; $script:Processos = $Processos
}
function Get-PtPasta { $script:Dados }

function Write-PtLog([string]$Texto, [string]$Nivel = 'INFO') {
    $pasta = Join-Path $script:Dados 'logs'
    [void][IO.Directory]::CreateDirectory($pasta)
    $l = "{0}`t{1}`t{2}`n" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Nivel, ($Texto -replace '[\r\n]+', ' | ')
    [IO.File]::AppendAllText((Join-Path $pasta 'ptbr.log'), $l, $script:Utf8)
}

function Test-PtJogoAberto { [bool](Get-Process -Name $script:Processos -ErrorAction SilentlyContinue) }
function Assert-PtJogoFechado { if (Test-PtJogoAberto) { throw 'Feche o EA FC 26 antes de continuar.' } }

# Grava em arquivo temporário e só então substitui: uma queda de energia não deixa arquivo pela metade
function Write-PtArquivo([string]$Caminho, [string]$Texto) {
    [void][IO.Directory]::CreateDirectory((Split-Path $Caminho -Parent))
    $tmp = "$Caminho.ptbr.tmp"
    [IO.File]::WriteAllText($tmp, $Texto, $script:Utf8)
    if ([IO.File]::ReadAllText($tmp, $script:Utf8) -cne $Texto) { throw "A verificação de $Caminho falhou." }
    if (Test-Path -LiteralPath $Caminho) { [IO.File]::Replace($tmp, $Caminho, [NullString]::Value) } else { [IO.File]::Move($tmp, $Caminho) }
}

function Test-PtEditor([string]$Pasta) {
    if (-not $Pasta) { return $false }
    (Test-Path -LiteralPath (Join-Path $Pasta 'FCLiveEditor.DLL')) -and
    (Test-Path -LiteralPath (Join-Path $Pasta 'loc\eng_us\localize.json')) -and
    (Test-Path -LiteralPath (Join-Path $Pasta 'lua\libs\v2\imports\t3db\table.lua'))
}

function Find-PtEditor {
    $c = @()
    $salvo = Join-Path $script:Dados 'editor.txt'
    if (Test-Path -LiteralPath $salvo) { $c += [IO.File]::ReadAllText($salvo).Trim() }
    $reg = Get-ItemProperty 'HKLM:\SOFTWARE\Live Editor\FC 26' -ErrorAction SilentlyContinue
    if ($reg -and $reg.PSObject.Properties['Install Dir']) { $c += $reg.'Install Dir' }
    $c += (Join-Path (Split-Path $script:Repo -Parent) 'FCM 26\Live Editor')
    foreach ($p in $c) { if (Test-PtEditor $p) { return $p } }
}

function Read-PtTraducao {
    $r = New-Object 'Collections.Generic.Dictionary[string,string]'
    foreach ($l in [IO.File]::ReadAllLines((Join-Path $script:Repo 'traducao\pt_br.json'), $script:Utf8)) {
        $m = $script:Linha.Match($l)
        if ($m.Success) { $r[$m.Groups[2].Value] = $m.Groups[3].Value }
    }
    if ($r.Count -lt 3000) { throw 'O arquivo de tradução está incompleto. Baixe o projeto novamente.' }
    , $r
}

function Get-PtTextoIdioma([string]$Arquivo) {
    if ([IO.File]::ReadAllText($Arquivo, $script:Utf8) -match '(?m)^\s*"cancel"\s*:\s*"([^"]*)"') { return $Matches[1] }
}
function Test-PtTraduzido([string]$Editor) { (Get-PtTextoIdioma (Join-Path $Editor 'loc\eng_us\localize.json')) -eq 'Cancelar' }

function Install-PtBr([string]$Editor) {
    Assert-PtJogoFechado
    if (-not (Test-PtEditor $Editor)) { throw 'Esta pasta não contém o FC 26 Live Editor.' }
    $versao = Get-Content -LiteralPath (Join-Path $Editor 'changelog.txt') -TotalCount 1 -ErrorAction SilentlyContinue
    if ($versao -and $versao -notmatch '^v26\.') { throw "Este pacote é só para o Live Editor do FC 26. Versão encontrada: $versao" }

    foreach ($d in 'backups', 'logs', 'saves', 'original') { [void][IO.Directory]::CreateDirectory((Join-Path $script:Dados $d)) }
    $alvo = Join-Path $Editor 'loc\eng_us\localize.json'
    $original = Join-Path $script:Dados 'original\localize.json'
    # Em inglês = instalação nova ou editor atualizado: este passa a ser o original
    if ((Get-PtTextoIdioma $alvo) -eq 'Cancel') { Copy-Item -LiteralPath $alvo -Destination $original -Force }
    elseif (-not (Test-Path -LiteralPath $original)) { throw 'Os textos do editor já foram alterados por outra tradução. Reinstale o Live Editor original e tente de novo.' }

    $pt = Read-PtTraducao
    $n = 0; $faltam = 0
    $linhas = [IO.File]::ReadAllText($original, $script:Utf8).Split("`n")
    for ($i = 0; $i -lt $linhas.Length; $i++) {
        $m = $script:Linha.Match($linhas[$i])
        if ($m.Success) {
            $k = $m.Groups[2].Value
            if ($pt.ContainsKey($k)) { $linhas[$i] = $m.Groups[1].Value + '"' + $pt[$k] + '"' + $m.Groups[4].Value; $n++ } else { $faltam++ }
        }
    }
    if ($n -lt 2000) { throw 'O formato dos textos desta versão do editor não é reconhecido. Nada foi alterado.' }

    Copy-Item -Path (Join-Path $script:Repo 'lua\scripts\PTBR_*.lua') -Destination (Join-Path $Editor 'lua\scripts') -Force
    $lib = Join-Path $Editor 'lua\libs\v2\imports\ptbr'
    [void][IO.Directory]::CreateDirectory($lib)
    Copy-Item -LiteralPath (Join-Path $script:Repo 'lua\libs\v2\imports\ptbr\backup.lua') -Destination $lib -Force
    $csv = Join-Path $Editor 'player_presets\base_players.csv'
    if (Test-Path -LiteralPath $csv) { Copy-Item -LiteralPath $csv -Destination $script:Dados -Force }
    Write-PtArquivo $alvo ($linhas -join "`n")
    Write-PtArquivo (Join-Path $script:Dados 'editor.txt') $Editor
    $msg = "Instalado e verificado: $n textos em português."
    if ($faltam) { $msg += " $faltam textos novos do editor continuam em inglês." }
    Write-PtLog $msg
    $msg
}

function Uninstall-PtBr([string]$Editor) {
    Assert-PtJogoFechado
    $original = Join-Path $script:Dados 'original\localize.json'
    if (Test-PtTraduzido $Editor) {
        if (-not (Test-Path -LiteralPath $original)) { throw 'O arquivo original em inglês não foi encontrado.' }
        Write-PtArquivo (Join-Path $Editor 'loc\eng_us\localize.json') ([IO.File]::ReadAllText($original, $script:Utf8))
    }
    foreach ($f in Get-ChildItem -Path (Join-Path $script:Repo 'lua\scripts\PTBR_*.lua')) {
        $a = Join-Path $Editor "lua\scripts\$($f.Name)"
        if (Test-Path -LiteralPath $a) { Remove-Item -LiteralPath $a }
    }
    $lib = Join-Path $Editor 'lua\libs\v2\imports\ptbr'
    if (Test-Path -LiteralPath "$lib\backup.lua") { Remove-Item -LiteralPath "$lib\backup.lua" }
    if ((Test-Path -LiteralPath $lib) -and -not (Get-ChildItem -LiteralPath $lib -Force)) { Remove-Item -LiteralPath $lib }
    Write-PtLog 'Desinstalado'
    'Editor de volta ao original em inglês. Seus backups foram mantidos.'
}

function Get-PtHash([string]$Arquivo) { (Get-FileHash -LiteralPath $Arquivo -Algorithm SHA256).Hash }
function Get-PtArquivosSave { Get-ChildItem -LiteralPath $script:Saves -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -match $script:PadraoSave } }

function New-PtBackupSave([string]$Motivo = 'manual') {
    Assert-PtJogoFechado
    $arquivos = @(Get-PtArquivosSave)
    if (-not $arquivos) { throw "Nenhum save encontrado em $script:Saves" }
    $nome = (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss-fff') + "_$Motivo"
    $tmp = Join-Path $script:Dados "saves\_incompleto_$nome"
    [void][IO.Directory]::CreateDirectory($tmp)
    $lista = foreach ($a in $arquivos) {
        $d = Join-Path $tmp $a.Name
        Copy-Item -LiteralPath $a.FullName -Destination $d
        $h = Get-PtHash $a.FullName
        if ((Get-PtHash $d) -ne $h) { throw "A cópia de $($a.Name) falhou na verificação." }
        "$h $($a.Name)"
    }
    [IO.File]::WriteAllLines((Join-Path $tmp 'verificacao.sha256'), [string[]]$lista, $script:Utf8)
    Rename-Item -LiteralPath $tmp -NewName $nome
    Write-PtLog "Backup de saves criado: $nome ($($arquivos.Count) arquivos)"
    $nome
}

function Get-PtBackupsSave {
    $raiz = Join-Path $script:Dados 'saves'
    if (-not (Test-Path -LiteralPath $raiz)) { return }
    Get-ChildItem -LiteralPath $raiz -Directory | Where-Object { $_.Name -match '^\d{4}-\d\d-\d\d_\d\d-\d\d-\d\d-\d{3}_\w+$' } | Sort-Object Name -Descending | ForEach-Object {
        $p = $_.Name.Split('_')
        $arq = @(Get-ChildItem -LiteralPath $_.FullName -File | Where-Object { $_.Name -match $script:PadraoSave })
        $bytes = 0; foreach ($a in $arq) { $bytes += $a.Length }
        [pscustomobject]@{
            Nome     = $_.Name
            Data     = [datetime]::ParseExact($p[0] + ' ' + $p[1].Substring(0, 8), 'yyyy-MM-dd HH-mm-ss', [Globalization.CultureInfo]::InvariantCulture).ToString('dd/MM/yyyy HH:mm:ss')
            Tipo     = $(if ($p[2] -eq 'manual') { 'Criada por você' } else { 'Automática, antes de restaurar' })
            Arquivos = $arq.Count
            Tamanho  = '{0:N1} MB' -f ($bytes / 1MB)
        }
    }
}

function Restore-PtBackupSave([string]$Nome) {
    Assert-PtJogoFechado
    if ($Nome -notmatch '^\d{4}-[\w-]+$') { throw 'Backup inválido.' }
    $pasta = Join-Path $script:Dados "saves\$Nome"
    $lista = @(foreach ($l in [IO.File]::ReadAllLines((Join-Path $pasta 'verificacao.sha256'), $script:Utf8)) {
        $h, $n = $l.Split(' ')
        if ($h -notmatch '^[0-9A-F]{64}$' -or $n -notmatch $script:PadraoSave) { throw 'A lista de verificação do backup é inválida.' }
        [pscustomobject]@{ Hash = $h; Nome = $n }
    })
    if (-not $lista) { throw 'O backup está vazio.' }
    foreach ($i in $lista) { if ((Get-PtHash (Join-Path $pasta $i.Nome)) -ne $i.Hash) { throw "O arquivo $($i.Nome) do backup está corrompido. Nada foi alterado." } }

    # Guarda o estado atual antes de trocar qualquer coisa
    $seguranca = 'nenhum (não havia saves)'
    if (@(Get-PtArquivosSave)) { $seguranca = New-PtBackupSave 'antes' }
    foreach ($i in $lista) {
        $d = Join-Path $script:Saves $i.Nome
        Copy-Item -LiteralPath (Join-Path $pasta $i.Nome) -Destination $d -Force
        if ((Get-PtHash $d) -ne $i.Hash) { throw "Falha ao restaurar $($i.Nome). O estado anterior está em $seguranca." }
    }
    $nomes = @($lista | ForEach-Object { $_.Nome })
    # Saves mais novos que o backup já estão na cópia de segurança
    foreach ($a in @(Get-PtArquivosSave)) { if ($nomes -notcontains $a.Name) { Remove-Item -LiteralPath $a.FullName } }
    Write-PtLog "Saves restaurados de $Nome. Estado anterior: $seguranca"
    "Saves restaurados e verificados ($($lista.Count) arquivos). O estado anterior também foi guardado."
}

function Get-PtOpcoes {
    $r = @{ id = '0'; qual = 'ultimo'; contraste = '0'; escala = '1' }
    $f = Join-Path $script:Dados 'opcoes.txt'
    if (Test-Path -LiteralPath $f) {
        foreach ($l in [IO.File]::ReadAllLines($f)) { if ($l -match '^(\w+)=([\w.]+)$' -and $r.ContainsKey($Matches[1])) { $r[$Matches[1]] = $Matches[2] } }
    }
    $r
}
function Set-PtOpcoes([hashtable]$Novas) {
    $r = Get-PtOpcoes
    foreach ($k in $Novas.Keys) { $r[$k] = [string]$Novas[$k] }
    if ($r.id -notmatch '^\d{1,7}$') { throw 'O ID do jogador deve ter só números.' }
    Write-PtArquivo (Join-Path $script:Dados 'opcoes.txt') ((($r.Keys | Sort-Object | ForEach-Object { "$_=$($r[$_])" }) -join "`n") + "`n")
}

function Get-PtElenco {
    $f = Join-Path $script:Dados 'elenco.csv'
    if (Test-Path -LiteralPath $f) { Import-Csv -LiteralPath $f -Delimiter ';' -Encoding UTF8 }
}

$script:RxFonte = '("font_size"\s*:\s*)(\d+(?:\.\d+)?)'
function Get-PtFonteEditor {
    if ((Test-Path -LiteralPath $script:ConfigEditor) -and ([IO.File]::ReadAllText($script:ConfigEditor) -match $script:RxFonte)) {
        [double]::Parse($Matches[2], [Globalization.CultureInfo]::InvariantCulture)
    }
}
function Set-PtFonteEditor([int]$Tamanho) {
    Assert-PtJogoFechado
    if ($Tamanho -lt 12 -or $Tamanho -gt 32) { throw 'Use um tamanho entre 12 e 32.' }
    if ($null -eq (Get-PtFonteEditor)) { throw 'Abra o Live Editor ao menos uma vez antes de mudar a fonte.' }
    $copia = Join-Path $script:Dados 'original\le_config.json'
    [void][IO.Directory]::CreateDirectory((Split-Path $copia -Parent))
    if (-not (Test-Path -LiteralPath $copia)) { Copy-Item -LiteralPath $script:ConfigEditor -Destination $copia }
    $t = [IO.File]::ReadAllText($script:ConfigEditor, $script:Utf8)
    Write-PtArquivo $script:ConfigEditor ([regex]::Replace($t, $script:RxFonte, "`${1}$Tamanho.0"))
    Write-PtLog "Fonte do editor: $Tamanho"
    "Fonte do Live Editor salva: $Tamanho."
}

function Get-PtLog([int]$Linhas = 300) {
    $f = Join-Path $script:Dados 'logs\ptbr.log'
    if (-not (Test-Path -LiteralPath $f)) { return 'Nenhum registro ainda.' }
    (Get-Content -LiteralPath $f -Tail $Linhas -Encoding UTF8) -join "`r`n"
}

Export-ModuleMember -Function *-Pt*
