# ==============================================================================
# semana06_windows.ps1 - Taller 1, Semana 06: El tablero de platos
# Asignatura: Sistemas Operativos (EPN) - Docente: Ruben Rumipamba
# Rol:        Integrante 2 - Windows (PowerShell, sin administrador)
# Autores:    Angelie Cushicagua - Erick Salazar
# Fecha:      2026-12-15
# Uso de IA:  Se uso Claude (Anthropic) para revisar el script, agregar
#             rotulos de salida y control de errores. Los comandos fueron
#              ejecutados y comprobados por los autores.
#
# Que hace: W1-W8 de la guia. Cuenta procesos y nucleos, muestra la ficha de
#           PowerShell, su arbol de ancestros, procesos por dueno, estados de
#           hilos, un proceso huerfano, prioridades y variables de entorno.
# Uso:      .\semana06_windows.ps1
#           Si Windows bloquea el script (una sola vez):
#           Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
# ==============================================================================

# Rotulo para separar cada seccion en la salida
function Titulo($texto) { Write-Host "`n---------- $texto ----------" -ForegroundColor Cyan }

# --- W1: Procesos y nucleos ---------------------------------------------------
# Get-Process lista los procesos; NUMBER_OF_PROCESSORS = procesadores logicos.
Titulo 'W1: Procesos y nucleos'
"Procesos: $((Get-Process).Count)"
"Procesadores logicos: $env:NUMBER_OF_PROCESSORS"

# --- W2: Ficha de PowerShell --------------------------------------------------
# $PID es el proceso actual; Win32_Process da su padre (ParentProcessId).
Titulo 'W2: Ficha de PowerShell'
"PID de esta consola: $PID"
Get-Process -Id $PID |
    Select-Object Id, ProcessName, StartTime, CPU, @{n='Hilos'; e={$_.Threads.Count}}
Get-CimInstance Win32_Process -Filter "ProcessId=$PID" |
    Select-Object ProcessId, ParentProcessId, Name

# --- W3: Ancestros ------------------------------------------------------------
# Sube de padre en padre hasta que el padre ya no existe (Windows no adopta
# huerfanos: el PPID puede apuntar a un proceso muerto).
Titulo 'W3: Ancestros'
$p = $PID
while ($p) {
    $c = Get-CimInstance Win32_Process -Filter "ProcessId=$p"
    if (-not $c) { "  $p (ya no existe)"; break }
    "{0,6} {1}" -f $c.ProcessId, $c.Name
    $p = $c.ParentProcessId
}

# --- W4: Dueno de los procesos ------------------------------------------------
# -IncludeUserName exige administrador: sin admin falla (error esperado, se
# silencia) y se usa la muestra de la guia.
Titulo 'W4: Procesos por dueno'
$duenos = Get-Process -IncludeUserName -ErrorAction SilentlyContinue
if ($duenos) {
    $duenos | Group-Object UserName | Sort-Object Count -Descending |
        Select-Object Count, Name
} else {
    '(Sin administrador no se puede leer el dueno: usar la muestra de la guia.)'
}

# --- W5: Estado de los hilos --------------------------------------------------
# Lanza un PowerShell que duerme 10 s y agrupa el estado de sus hilos
# (casi todos en Wait). $p se detiene al final de W6.
Titulo 'W5: Estado de los hilos'
$p = Start-Process powershell -ArgumentList '-NoProfile','-Command','Start-Sleep 10' `
        -WindowStyle Minimized -PassThru
Start-Sleep 2
(Get-Process -Id $p.Id).Threads | Group-Object ThreadState, WaitReason |
    Select-Object Count, Name

# --- W6: Huerfano sin padre adoptivo ------------------------------------------
# cmd lanza ping con "start" y termina: ping queda sin padre vivo. A diferencia
# de Linux, nadie lo adopta: su ParentProcessId apunta a un proceso inexistente.
Titulo 'W6: Huerfano sin padre adoptivo'
Start-Process cmd -ArgumentList '/c','start','/min','ping','-n','10','127.0.0.1' `
    -WindowStyle Hidden
Start-Sleep 2
$ping = Get-CimInstance Win32_Process -Filter "Name='PING.EXE'" |
    Select-Object -First 1 ProcessId, ParentProcessId
$ping
if ($ping) {
    $padre = Get-Process -Id $ping.ParentProcessId -ErrorAction SilentlyContinue
    if ($padre) { $padre } else { "El padre $($ping.ParentProcessId) ya no existe (huerfano)." }
}
# Limpieza de W5 y W6
Stop-Process -Id $p.Id -ErrorAction SilentlyContinue
Stop-Process -Name PING -ErrorAction SilentlyContinue

# --- W7: Prioridad ------------------------------------------------------------
# Proceso que gira sin parar; se cambia su clase de prioridad. Sin administrador,
# RealTime no se concede (Windows la deja en High): se compara BasePriority.
Titulo 'W7: Prioridad'
$q = Start-Process powershell -ArgumentList '-NoProfile','-Command','while($true){}' `
        -WindowStyle Minimized -PassThru
try {
    $q.PriorityClass = 'BelowNormal'; $q.Refresh()
    $q | Select-Object Id, PriorityClass, BasePriority
    $q.PriorityClass = 'RealTime'; $q.Refresh()
    $q | Select-Object Id, PriorityClass, BasePriority
} catch {
    "No se pudo cambiar la prioridad: $($_.Exception.Message)"
} finally {
    Stop-Process -Id $q.Id -ErrorAction SilentlyContinue   # siempre se detiene
}

# --- W8: Variables de entorno -------------------------------------------------
# El hijo hereda una COPIA de las variables: si la cambia, el padre no se entera.
Titulo 'W8: Variables de entorno'
$env:PLATO = 'lentejas'
powershell -NoProfile -Command { "hijo ve: $env:PLATO"; $env:PLATO = 'menestra'; "hijo cambia: $env:PLATO" }
"padre sigue: $env:PLATO"
"Variables de entorno: $((Get-ChildItem env:).Count)"
Remove-Item env:PLATO