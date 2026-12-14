# Launcher do Snes9x com sync de saves via Git + autosave de save state.
# Coloque este arquivo na pasta do Snes9x (a mesma que contem a pasta Saves).

$IntervaloStateMin = 2     # a cada quantos minutos salvar um save state automatico
$IntervaloGitMin   = 5     # a cada quantos minutos enviar para o GitHub
# Autosave nos slots 3, 4 e 5 (Shift+F4, Shift+F5, Shift+F6), revezando. Para carregar: F4, F5 ou F6.
$SlotsNumeros = @(3, 4, 5)
$ScanCodes    = @(0x3E, 0x3F, 0x40)   # F4, F5, F6
$NomesSlots   = @("F4", "F5", "F6")

$Pasta = $PSScriptRoot
$Saves = Join-Path $Pasta "Saves"
Start-Transcript -Path (Join-Path $Pasta "sync-log.txt") -Force | Out-Null

$Exe = Get-ChildItem -Path $Pasta -Filter "snes9x*.exe" | Select-Object -First 1

if (-not $Exe) { Write-Host "Nao achei o executavel do Snes9x em $Pasta"; Read-Host "Enter para sair"; exit 1 }
if (-not (Test-Path (Join-Path $Saves ".git"))) { Write-Host "A pasta Saves ainda nao e um repositorio Git."; Read-Host "Enter para sair"; exit 1 }

Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Win {
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [StructLayout(LayoutKind.Sequential)] struct MOUSEINPUT { public int dx, dy; public uint mouseData, dwFlags, time; public IntPtr dwExtraInfo; }
  [StructLayout(LayoutKind.Sequential)] struct KEYBDINPUT { public ushort wVk, wScan; public uint dwFlags, time; public IntPtr dwExtraInfo; }
  [StructLayout(LayoutKind.Explicit)] struct INPUTUNION { [FieldOffset(0)] public MOUSEINPUT mi; [FieldOffset(0)] public KEYBDINPUT ki; }
  [StructLayout(LayoutKind.Sequential)] struct INPUT { public uint type; public INPUTUNION u; }
  [DllImport("user32.dll", SetLastError=true)] static extern uint SendInput(uint n, INPUT[] inputs, int size);
  // Envia uma tecla pelo scan code (o que o DirectInput do emulador enxerga)
  public static void Key(ushort scan, bool up) {
    INPUT[] i = new INPUT[1];
    i[0].type = 1;
    i[0].u.ki.wScan = scan;
    i[0].u.ki.dwFlags = 0x0008u | (up ? 0x0002u : 0u);
    SendInput(1, i, Marshal.SizeOf(typeof(INPUT)));
  }
}
"@

# Atencao: o nome da funcao NAO pode ser "Git", senao ela chama a si mesma (PowerShell nao diferencia maiusculas).
function Invoke-Git { & git.exe -C $Saves @args }

function Enviar($mensagem) {
    $mudou = Invoke-Git status --porcelain
    if ($mudou) {
        Invoke-Git add -A | Out-Null
        Invoke-Git commit -m "$mensagem ($env:COMPUTERNAME $(Get-Date -Format 'yyyy-MM-dd HH:mm'))" | Out-Null
    }
    Invoke-Git push 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { Write-Host "[aviso] push falhou (sem internet?). Tento de novo depois." }
}

function DataDoState($numeroSlot) {
    $m = Get-ChildItem $Saves -Filter "*.00$numeroSlot" -ErrorAction SilentlyContinue | Measure-Object LastWriteTime -Maximum
    return $m.Maximum
}

# Aperta Shift+F(n) segurando a tecla e CONFIRMA que o arquivo do save state foi gravado.
# Tenta ate 4 vezes, segurando a tecla por mais tempo a cada tentativa.
function Salvar-Estado($idx) {
    $numero = $SlotsNumeros[$idx]
    $antes = DataDoState $numero
    for ($t = 1; $t -le 4; $t++) {
        $proc.Refresh()
        if ([Win]::GetForegroundWindow() -ne $proc.MainWindowHandle) { return $false }   # janela perdeu o foco
        [Win]::Key(0x2A, $false)                    # Shift
        Start-Sleep -Milliseconds 40
        [Win]::Key($ScanCodes[$idx], $false)        # F4/F5/F6
        Start-Sleep -Milliseconds (100 * $t)        # segura a tecla
        [Win]::Key($ScanCodes[$idx], $true)
        Start-Sleep -Milliseconds 40
        [Win]::Key(0x2A, $true)
        for ($w = 0; $w -lt 10; $w++) {             # espera ate 2 s pelo arquivo
            Start-Sleep -Milliseconds 200
            $depois = DataDoState $numero
            if ($depois -and ((-not $antes) -or ($depois -gt $antes))) { return $true }
        }
    }
    return $false
}

# 1) Guarda qualquer coisa local que sobrou de uma sessao anterior
$mudou = Invoke-Git status --porcelain
if ($mudou) {
    Invoke-Git add -A | Out-Null
    Invoke-Git commit -m "Saves locais pendentes ($env:COMPUTERNAME)" | Out-Null
}

# 2) Baixa a versao mais nova (sem sobrescrever em silencio)
Write-Host "Baixando saves do GitHub..."
Invoke-Git pull --ff-only 2>&1 | Write-Host
if ($LASTEXITCODE -ne 0) {
    Write-Host ""
    Write-Host "[ATENCAO] Nao consegui atualizar os saves (sem internet ou conflito entre os dois PCs)."
    $r = Read-Host "Abrir o jogo mesmo assim? (s/N)"
    if ($r -ne "s") { exit 1 }
}

# 3) Abre o emulador
$proc = Start-Process -FilePath $Exe.FullName -WorkingDirectory $Pasta -PassThru
Write-Host "Snes9x aberto."
Write-Host "Save state automatico a cada $IntervaloStateMin min (slots F4, F5, F6, revezando), com confirmacao."
Write-Host "Sync com o GitHub a cada $IntervaloGitMin min. Nao feche esta janela."

$slot = 0
$ultimoState = Get-Date
$ultimoGit = Get-Date

while (-not $proc.HasExited) {
    $proc.WaitForExit(15000) | Out-Null
    if ($proc.HasExited) { break }
    $agora = Get-Date

    # Save state automatico (so com a janela do Snes9x em foco; fora do foco o jogo ja esta pausado)
    if (($agora - $ultimoState).TotalMinutes -ge $IntervaloStateMin) {
        $proc.Refresh()
        if ([Win]::GetForegroundWindow() -eq $proc.MainWindowHandle) {
            if (Salvar-Estado $slot) {
                Write-Host "[$(Get-Date -Format HH:mm:ss)] Save state CONFIRMADO (Shift+$($NomesSlots[$slot]))"
                $slot = ($slot + 1) % $SlotsNumeros.Count
                $ultimoState = Get-Date
            } else {
                Write-Host "[$(Get-Date -Format HH:mm:ss)] [FALHOU] O save state nao foi gravado. Tento de novo em instantes."
            }
        }
    }

    # Envio para o GitHub
    if (($agora - $ultimoGit).TotalMinutes -ge $IntervaloGitMin) {
        Enviar "Autosave"
        Write-Host "[$(Get-Date -Format HH:mm:ss)] Saves enviados para o GitHub"
        $ultimoGit = $agora
    }
}

# 4) Envio final ao fechar o emulador
Write-Host "Snes9x fechado. Enviando saves..."
Enviar "Sessao encerrada"
Write-Host "Pronto."
Stop-Transcript | Out-Null
Start-Sleep -Seconds 3
