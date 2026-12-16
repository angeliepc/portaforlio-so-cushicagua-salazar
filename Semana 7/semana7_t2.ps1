# ==============================================================================
# semana7_t2.ps1 - Taller 2, Semana 7: Hilos y varios cores (parte Windows)
# Asignatura: Sistemas Operativos (EPN) - Docente: Ruben Rumipamba
# Rol:        Integrante 1 - Windows (PowerShell, sin administrador)
# Autores:    Angelie Cushicagua - Erick Salazar
# Fecha:      2026-12-16
# Uso de IA:  Se uso Claude (Anthropic) para estructurar el script. Los comandos 
#             fueron ejecutados y comprobados por los autores en su equipo Windows.
#
# Que hace: W1-W4 de la guia: hilos de los procesos, numero de cada hilo, dos
#           trabajos en secuencia frente a dos procesos (Start-Job) y el efecto
#           de la afinidad (todo en un solo procesador logico). Guarda la salida
#           en salida_t2_s7_windows.txt y la sube a GitHub.
# Uso:      .\semana7_t2.ps1            genera el reporte y sube a GitHub
#           .\semana7_t2.ps1 -SinGit    solo genera el reporte
#           Si Windows bloquea el script (una sola vez):
#           Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
# Duracion: de 1 a 4 minutos (W3 y W4 lanzan trabajos que tardan en arrancar).
# ==============================================================================
param([switch]$SinGit)

# ------------------------------ 1. DATOS --------------------------------------
$Integrantes   = 'Angelie Cushicagua - Erick Salazar'
$Titulo        = 'SEMANA 7 - TALLER 2 - HILOS Y VARIOS CORES (WINDOWS)'
$NombreReporte = 'salida_t2_s7_windows.txt'
$Script        = 'semana7_t2.ps1'
$MensajeCommit = 'Semana 7: taller 2 hilos y varios cores (Windows)'

# ------------------------- 2. AYUDAS (no tocar) -------------------------------
$Dir = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
Set-Location $Dir

# Separa cada seccion en la salida
function Titulo($texto) { Write-Host "`n---------- $texto ----------" -ForegroundColor Cyan }

# Redondea para mostrar (2 decimales)
function Redondear($n) { [math]::Round([double]$n, 2) }

# Sube el reporte y el script a GitHub (con avisos, sin abortar)
function Subir-AGit {
    if ($SinGit) { Write-Host 'Modo -SinGit: no se sube nada.'; return }
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
        Write-Host '[AVISO] Git no esta instalado.'; return
    }
    git rev-parse --is-inside-work-tree 2>$null | Out-Null
    if ($LASTEXITCODE -ne 0) { Write-Host '[AVISO] Esta carpeta no es un repositorio Git.'; return }
    git add $NombreReporte $Script
    git diff --cached --quiet
    if ($LASTEXITCODE -eq 0) { Write-Host 'No hay cambios nuevos que subir.'; return }
    git commit -m $MensajeCommit
    git push
    if ($LASTEXITCODE -eq 0) { Write-Host 'Subido a GitHub.' }
    else { Write-Host '[AVISO] El push fallo: revise conexion o credenciales.' }
}

# --------------------------- 3. EL TALLER -------------------------------------

# --- W1: Los hilos de los procesos --------------------------------------------
# Threads.Count = hilos de un proceso. Se ordena todo el equipo por ese numero.
function Seccion-W1 {
    Titulo 'W1: Los hilos de los procesos'
    $script:misHilos = (Get-Process -Id $PID).Threads.Count
    "Hilos de esta consola PowerShell: $script:misHilos"
    $script:top5 = Get-Process | Sort-Object { $_.Threads.Count } -Descending |
        Select-Object -First 5 Name, Id, @{n='Hilos'; e={$_.Threads.Count}}
    $script:top5 | Format-Table -AutoSize | Out-Host
    "Proceso con mas hilos: $($script:top5[0].Name) ($($script:top5[0].Hilos) hilos)"
}

# --- W2: El numero de cada hilo -----------------------------------------------
# En Windows los hilos y los procesos se numeran por separado: ningun Id de hilo
# coincide con el PID (en Linux el hilo principal tiene TID = PID).
function Seccion-W2 {
    Titulo 'W2: El numero de cada hilo'
    "PID de esta consola: $PID"
    $hilos = (Get-Process -Id $PID).Threads |
        Select-Object -First 5 Id, ThreadState, PriorityLevel
    $hilos | Format-Table -AutoSize | Out-Host
    if ($hilos | Where-Object { $_.Id -eq $PID }) {
        $script:igualPid = 'SI'
        "Algun Id de hilo es igual a $PID : SI"
    } else {
        $script:igualPid = 'NO'
        "Algun Id de hilo es igual a $PID : NO (se numeran por separado)"
    }
}

# --- W3: Dos trabajos, uno detras de otro o en dos procesos -------------------
# Start-Job crea un proceso nuevo de PowerShell por trabajo: corren en paralelo
# pero pagan el arranque de cada proceso. Un hilo no pagaria ese costo.
function Seccion-W3 {
    Titulo 'W3: Dos trabajos en secuencia o en dos procesos (Start-Job)'
    Write-Host '(Puede tardar un minuto o mas...)'
    $script:t = { $x = 0; for ($i = 0; $i -lt 10000000; $i++) { $x++ } }
    $script:tSecuencia = (Measure-Command { & $script:t; & $script:t }).TotalSeconds
    "Secuencia (uno detras de otro): $(Redondear $script:tSecuencia) s"
    $script:tJobs = (Measure-Command {
        $j = 1..2 | ForEach-Object { Start-Job $script:t }
        $j | Wait-Job | Out-Null
    }).TotalSeconds
    "Dos Start-Job (dos procesos):   $(Redondear $script:tJobs) s"
    Get-Job | Remove-Job -Force
    "Aceleracion S = secuencia / jobs = $(Redondear ($script:tSecuencia / $script:tJobs))  (si es menor que 1, los jobs fueron MAS lentos)"
}

# --- W4: Atar PowerShell (y a sus hijos) a un procesador ----------------------
# ProcessorAffinity es una mascara de bits: 1 = solo el procesador 0. Los jobs
# heredan la mascara: dejan de ir en paralelo. Siempre se restaura la mascara.
function Seccion-W4 {
    Titulo 'W4: Afinidad a un procesador'
    $p = Get-Process -Id $PID
    $original = [int64]$p.ProcessorAffinity
    $script:mascara = [Convert]::ToString($original, 2)
    "Mascara inicial: $script:mascara  ($($script:mascara.Length) procesadores logicos)"
    try {
        $p.ProcessorAffinity = 1
        "Mascara con afinidad: $([Convert]::ToString([int64]$p.ProcessorAffinity, 2))"
        Write-Host '(Puede tardar un par de minutos...)'
        $script:tAfinidad = (Measure-Command {
            $j = 1..2 | ForEach-Object { Start-Job $script:t }
            $j | Wait-Job | Out-Null
        }).TotalSeconds
        "Dos Start-Job con afinidad 1: $(Redondear $script:tAfinidad) s"
        Get-Job | Remove-Job -Force
    } finally {
        $p.ProcessorAffinity = $original      # devuelve la mascara completa
        "Mascara restaurada: $([Convert]::ToString([int64](Get-Process -Id $PID).ProcessorAffinity, 2))"
    }
    "Con afinidad tardo $(Redondear ($script:tAfinidad / $script:tJobs)) veces lo que sin ella (ya no hay paralelismo)."
}

# --- Resumen para la hoja de resultados (seccion 5) ---------------------------
function Resumen-Hoja {
    Titulo 'RESUMEN PARA LA HOJA DE RESULTADOS (seccion 5)'
    "W1 - hilos de su PowerShell: $script:misHilos - proceso con mas hilos: $($script:top5[0].Name) ($($script:top5[0].Hilos))"
    "W2 - algun Id de hilo igual a `$PID?: $script:igualPid"
    "W3 - segundos: secuencia $(Redondear $script:tSecuencia) - dos Start-Job $(Redondear $script:tJobs)"
    "W4 - mascara inicial: $script:mascara - segundos de los jobs con afinidad 1: $(Redondear $script:tAfinidad)"
}

# ------------------------ 4. PROGRAMA PRINCIPAL -------------------------------
Start-Transcript -Path (Join-Path $Dir $NombreReporte) -Force | Out-Null
Write-Host "================================================="
Write-Host "  $Titulo"
Write-Host "================================================="
"Integrantes: $Integrantes"
"Fecha y hora: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
"Equipo: $env:COMPUTERNAME   Usuario: $env:USERNAME"
"Procesadores logicos: $env:NUMBER_OF_PROCESSORS"

try {
    Seccion-W1
    Seccion-W2
    Seccion-W3
    Seccion-W4
    Resumen-Hoja
} finally {
    Get-Job -ErrorAction SilentlyContinue | Remove-Job -Force   # nunca deja jobs
    Stop-Transcript | Out-Null
}

Write-Host "Listo. Reporte en: $(Join-Path $Dir $NombreReporte)"
Subir-AGit