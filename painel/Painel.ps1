# FC 26 Live Editor PT-BR - painel (aplicativo separado: não altera a inicialização do jogo nem do patch)
param([string]$Foto)
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms
$modulo = Join-Path $PSScriptRoot 'Nucleo.psm1'
Import-Module $modulo -Force

$texto = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Janela.xaml'))
$w = [Windows.Markup.XamlReader]::Parse($texto)
$ui = @{}
foreach ($m in [regex]::Matches($texto, 'x:Name="(\w{2,})"')) { $n = $m.Groups[1].Value; $ui[$n] = $w.FindName($n) }
$estado = @{ Editor = (Find-PtEditor); Trabalho = $null }
$certo = [string][char]0x2714; $errado = [string][char]0x2716

function Aplicar-Visual {
    $c = if ($ui.CkContraste.IsChecked) { '#000000', '#000000', '#FFFFFF', '#FFFFFF', '#FFFFFF', '#FFFF00', '#000000' }
    else { '#14201B', '#1E2E27', '#6F8A7E', '#F2F7F4', '#B9CCC2', '#F5D547', '#14201B' }
    $i = 0
    foreach ($k in 'Fundo', 'Caixa', 'Borda', 'Texto', 'Suave', 'Acao', 'SobreAcao') {
        $w.Resources[$k] = [Windows.Media.SolidColorBrush]::new([Windows.Media.ColorConverter]::ConvertFromString($c[$i])); $i++
    }
    $e = if ($ui.CkGrande.IsChecked) { 1.3 } else { 1.0 }
    $ui.Raiz.LayoutTransform = New-Object Windows.Media.ScaleTransform $e, $e
}

function Mostrar($t) {
    $ui.Status.Text = $t
    # Leitores de tela anunciam a mudança (exige .NET 4.7.1 ou mais novo)
    try {
        [Windows.Automation.AutomationProperties]::SetLiveSetting($ui.Status, 'Assertive')
        $p = [Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($ui.Status)
        $p.RaiseAutomationEvent([Windows.Automation.Peers.AutomationEvents]::LiveRegionChanged)
    } catch { }
}

function Atualizar {
    if ($estado.Editor) {
        $pt = Test-PtTraduzido $estado.Editor
        $ui.Estado.Text = if ($pt) { 'O Live Editor está em português' } else { 'O Live Editor está em inglês' }
        $ui.Pasta.Text = $estado.Editor
        $ui.BtRemover.IsEnabled = $pt; $ui.BtInstalar.IsEnabled = $true
        $ui.BtInstalar.Content = if ($pt) { 'Rei_nstalar português' } else { 'I_nstalar português' }
    } else {
        $ui.Estado.Text = 'Live Editor não encontrado'; $ui.Pasta.Text = 'Escolha a pasta que contém FCLiveEditor.DLL.'
        $ui.BtInstalar.IsEnabled = $false; $ui.BtRemover.IsEnabled = $false
    }
    $ui.Lista.ItemsSource = @(Get-PtBackupsSave)
    $ui.Elenco.ItemsSource = @(Get-PtElenco)
    $ui.TxLog.Text = Get-PtLog; $ui.TxLog.ScrollToEnd()
}

# Executa fora da janela, para ela não travar, e sempre termina mostrando sucesso ou erro
$relogio = New-Object Windows.Threading.DispatcherTimer
$relogio.Interval = [TimeSpan]::FromMilliseconds(150)
function Executar($andamento, $codigo, $arg) {
    if ($estado.Trabalho) { return }
    $ui.Abas.IsEnabled = $false; $ui.Barra.Visibility = 'Visible'; Mostrar $andamento
    $ps = [PowerShell]::Create()
    [void]$ps.AddScript("param(`$m,`$a) `$ErrorActionPreference='Stop'; Import-Module `$m; try { $codigo } catch { Write-PtLog `$_.Exception.Message 'ERRO'; throw }").AddArgument($modulo).AddArgument($arg)
    $estado.Trabalho = @{ PS = $ps; R = $ps.BeginInvoke() }
    $relogio.Start()
}
$relogio.Add_Tick({
    $t = $estado.Trabalho
    if (-not $t -or -not $t.R.IsCompleted) { return }
    $relogio.Stop()
    try { $s = @($t.PS.EndInvoke($t.R)); $m = "$certo $($s[-1])  ($(Get-Date -Format 'HH:mm:ss'))" }
    catch { $e = $_.Exception; while ($e.InnerException) { $e = $e.InnerException }; $m = "$errado Não foi concluído: $($e.Message)" }
    $t.PS.Dispose(); $estado.Trabalho = $null
    $ui.Abas.IsEnabled = $true; $ui.Barra.Visibility = 'Hidden'
    try { Atualizar } catch { $m += " (a tela não pôde ser atualizada: $($_.Exception.Message))" }
    Mostrar $m
})
function Tentar($fn) { try { & $fn } catch { Mostrar "$errado $($_.Exception.Message)" } }
function Confirmar($t) { [Windows.MessageBox]::Show($w, $t, 'Live Editor PT-BR', 'YesNo', 'Question', 'No') -eq 'Yes' }
function Abrir-Pasta($nome) { $p = Join-Path (Get-PtPasta) $nome; [void][IO.Directory]::CreateDirectory($p); Start-Process explorer.exe "`"$p`"" }

$ui.BtInstalar.Add_Click({ Executar 'Instalando...' 'Install-PtBr $a' $estado.Editor })
$ui.BtRemover.Add_Click({
    if (Confirmar 'Voltar o Live Editor para o inglês e remover os scripts PTBR? Seus backups serão mantidos.') { Executar 'Removendo...' 'Uninstall-PtBr $a' $estado.Editor }
})
$ui.BtPasta.Add_Click({
    $d = New-Object Windows.Forms.FolderBrowserDialog; $d.Description = 'Pasta que contém FCLiveEditor.DLL'
    if ($d.ShowDialog() -eq 'OK') {
        if (Test-PtEditor $d.SelectedPath) { $estado.Editor = $d.SelectedPath; Atualizar; Mostrar 'Pasta reconhecida.' }
        else { Mostrar "$errado Esta pasta não contém o FC 26 Live Editor." }
    }
})
$ui.BtSalvar.Add_Click({ Executar 'Salvando e verificando a cópia...' '$null = New-PtBackupSave; "Cópia salva e verificada."' $null })
$ui.BtRestaurar.Add_Click({
    $s = $ui.Lista.SelectedItem
    if (-not $s) { Mostrar 'Selecione uma cópia na lista.'; return }
    if (Confirmar "Voltar carreiras e elencos para $($s.Data)?`n`nO progresso feito depois disso sai do jogo, mas uma cópia do estado atual será guardada antes.") {
        Executar 'Restaurando...' 'Restore-PtBackupSave $a' $s.Nome
    }
})
$ui.BtOpcoes.Add_Click({ Tentar {
    $id = $ui.TxId.Text.Trim(); if (-not $id) { $id = '0' }
    Set-PtOpcoes @{ id = $id; qual = $(if ($ui.RbOriginal.IsChecked) { 'original' } else { 'ultimo' }) }
    Mostrar "$certo Escolhas salvas. Agora execute o script no jogo."
} })
$ui.BtElenco.Add_Click({ Tentar { $ui.Elenco.ItemsSource = @(Get-PtElenco); Mostrar "Jogadores na lista: $($ui.Elenco.Items.Count)." } })
$ui.Elenco.Add_SelectionChanged({ if ($ui.Elenco.SelectedItem) { $ui.TxId.Text = $ui.Elenco.SelectedItem.ID } })
$ui.SlFonte.Add_ValueChanged({ $ui.TxFonte.Text = "Tamanho da fonte: $([int]$ui.SlFonte.Value)" })
$ui.BtFonte.Add_Click({ Executar 'Salvando...' 'Set-PtFonteEditor $a' ([int]$ui.SlFonte.Value) })
$visual = {
    Aplicar-Visual
    Tentar {
        Set-PtOpcoes @{ contraste = [int][bool]$ui.CkContraste.IsChecked; escala = $(if ($ui.CkGrande.IsChecked) { '1.3' } else { '1' }) }
        Mostrar "$certo Preferência salva."
    }
}
$ui.CkContraste.Add_Click($visual); $ui.CkGrande.Add_Click($visual)
$ui.BtLog.Add_Click({ Tentar { $ui.TxLog.Text = Get-PtLog; $ui.TxLog.ScrollToEnd(); Mostrar 'Logs atualizados.' } })
$ui.BtCopiar.Add_Click({ Tentar { [Windows.Clipboard]::SetText($ui.TxLog.Text); Mostrar "$certo Logs copiados." } })
$ui.BtAbrirLog.Add_Click({ Tentar { Abrir-Pasta 'logs' } })
$ui.BtAbrirSaves.Add_Click({ Tentar { Abrir-Pasta 'saves' } })
$w.Add_Closing({ if ($estado.Trabalho) { $_.Cancel = $true; Mostrar 'Aguarde o fim da operação para fechar.' } })

$o = Get-PtOpcoes
if ($o.id -ne '0') { $ui.TxId.Text = $o.id }
$ui.RbOriginal.IsChecked = $o.qual -eq 'original'; $ui.RbUltimo.IsChecked = $o.qual -ne 'original'
$ui.CkContraste.IsChecked = ($o.contraste -eq '1') -or [Windows.SystemParameters]::HighContrast
$ui.CkGrande.IsChecked = $o.escala -eq '1.3'
$f = Get-PtFonteEditor
$ui.SlFonte.Value = $(if ($f) { $f } else { 15 }); $ui.TxFonte.Text = "Tamanho da fonte: $([int]$ui.SlFonte.Value)"; $ui.BtFonte.IsEnabled = $null -ne $f
Aplicar-Visual; Atualizar

if ($Foto) {
    # Usado nos testes: grava uma imagem de cada aba e sai
    $w.ShowActivated = $false; $w.Show()
    for ($i = 0; $i -le $ui.Abas.Items.Count; $i++) {
        if ($i -eq $ui.Abas.Items.Count) { $ui.CkContraste.IsChecked = $true; $ui.CkGrande.IsChecked = $true; Aplicar-Visual; $ui.Abas.SelectedIndex = 2 } else { $ui.Abas.SelectedIndex = $i }
        $w.Dispatcher.Invoke([Action] { }, [Windows.Threading.DispatcherPriority]::ApplicationIdle)
        $b = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int]$ui.Raiz.ActualWidth), ([int]$w.ActualHeight), 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
        $b.Render($w)
        $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder; $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($b))
        $fs = [IO.File]::Create((Join-Path $Foto "aba$i.png")); $enc.Save($fs); $fs.Close()
    }
    $w.Close()
} else { [void]$w.ShowDialog() }
