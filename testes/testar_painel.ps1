# Testa instalação, desinstalação e saves numa pasta temporária. Uso: testar_painel.ps1 <pasta do Live Editor>
param([string]$Editor)
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\painel\Nucleo.psm1') -Force
$t = Join-Path $env:TEMP ('ptbr_' + [guid]::NewGuid().ToString('N'))
function Ok($c, $m) { if (-not $c) { throw "FALHOU: $m" }; "ok  $m" }
function Falha($bloco, $trecho, $m) { $erro = $null; try { & $bloco | Out-Null } catch { $erro = $_.Exception.Message }; Ok ($erro -like "*$trecho*") $m }
try {
    $e = "$t\Editor"; $s = "$t\saves_jogo"; $d = "$t\dados"
    foreach ($p in $s, $d, "$e\loc\eng_us", "$e\lua\scripts", "$e\player_presets") { [void][IO.Directory]::CreateDirectory($p) }
    Copy-Item "$Editor\lua\libs" "$e\lua\libs" -Recurse
    if (Test-Path "$e\lua\libs\v2\imports\ptbr") { Remove-Item "$e\lua\libs\v2\imports\ptbr" -Recurse }
    Set-Content "$e\FCLiveEditor.DLL" 'x'; Set-Content "$e\changelog.txt" 'v26.3.6:'
    $orig = 'C:\FC 26 Live Editor\ptbr\original\localize.json'
    if (-not (Test-Path $orig)) { $orig = "$Editor\loc\eng_us\localize.json" }
    $loc = "$e\loc\eng_us\localize.json"; Copy-Item $orig $loc
    Set-Content "$t\le_config.json" '{ "ui": { "font_size": 15.0 } }'
    Set-PtCaminhos $d $s "$t\le_config.json" @('processo_inexistente')

    $h = (Get-FileHash $loc).Hash
    $m = Install-PtBr $e
    Ok ((Test-PtTraduzido $e) -and $m -match '318\d textos') "instalar: $m"
    $json = Get-Content $loc -Raw -Encoding UTF8
    Ok ($json -match '"pos_25_abbr": "ATA"' -and $json -match '"pos_27_abbr": "PE"') 'posições em português'
    $n1 = (Get-FileHash $loc).Hash; [void](Install-PtBr $e)
    Ok ((Get-FileHash $loc).Hash -eq $n1) 'reinstalar dá o mesmo resultado'
    Ok (@(Get-ChildItem "$e\lua\scripts\PTBR_*").Count -eq 12) '12 scripts'
    [void](Uninstall-PtBr $e)
    Ok ((Get-FileHash $loc).Hash -eq $h) 'desinstalar devolve o original byte a byte'
    Ok (-not (Get-ChildItem "$e\lua\scripts\PTBR_*") -and -not (Test-Path "$e\lua\libs\v2\imports\ptbr")) 'desinstalar remove os scripts'
    Set-Content "$e\changelog.txt" 'v27.1.2:'
    Falha { Install-PtBr $e } 'só para o Live Editor do FC 26' 'recusa o editor do FC 27'

    Set-Content "$s\CmMgrC20261207100659026" 'carreira 1'; Set-Content "$s\Squads20261206103126224" 'elenco'
    Set-Content "$s\ProfileOptions" 'perfil'; Set-Content "$s\overrideAutodetect.lua" 'patch'
    $b = New-PtBackupSave
    Ok (@(Get-PtBackupsSave)[0].Arquivos -eq 2) 'cópia só de carreira e elenco'
    Remove-Item "$s\CmMgrC20261207100659026"; Set-Content "$s\CmMgrC20261208100659026" 'carreira 2'; Set-Content "$s\ProfileOptions" 'perfil novo'
    [void](Restore-PtBackupSave $b)
    Ok ((Get-Content "$s\CmMgrC20261207100659026") -eq 'carreira 1' -and -not (Test-Path "$s\CmMgrC20261208100659026")) 'save restaurado'
    Ok ((Get-Content "$s\ProfileOptions") -eq 'perfil novo' -and (Test-Path "$s\overrideAutodetect.lua")) 'perfil e patch intactos'
    $seg = @(Get-PtBackupsSave | Where-Object { $_.Tipo -like 'Auto*' })[0].Nome
    [void](Restore-PtBackupSave $seg)
    Ok ((Get-Content "$s\CmMgrC20261208100659026") -eq 'carreira 2') 'a restauração pode ser desfeita'
    Set-Content "$d\saves\$b\Squads20261206103126224" 'estragado'
    Falha { Restore-PtBackupSave $b } 'corrompido' 'recusa cópia corrompida'
    Ok (Test-Path "$s\CmMgrC20261208100659026") 'cópia corrompida não altera nada'

    [void](Set-PtFonteEditor 22); Ok ((Get-PtFonteEditor) -eq 22) 'fonte do editor'
    Set-PtOpcoes @{ id = '158023'; qual = 'original' }; Ok ((Get-PtOpcoes).id -eq '158023') 'opções'
    Falha { Set-PtOpcoes @{ id = 'abc' } } 'só números' 'recusa ID inválido'
    Set-PtCaminhos $d $s "$t\le_config.json" @('powershell')
    Falha { New-PtBackupSave } 'Feche o EA FC 26' 'bloqueia com o jogo aberto'
    'TODOS OS TESTES PASSARAM'
} finally { if (Test-Path $t) { Remove-Item $t -Recurse -Force } }
