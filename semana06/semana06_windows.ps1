# Taller 1 - Semana 06: El tablero de platos (Integrante 2 - Windows)
# Integrantes: Angelie Cushicagua - Erick Salazar
# Fecha: 2026-12-11

# W1: Procesos y nucleos
(Get-Process).Count
$env:NUMBER_OF_PROCESSORS

# W2: Ficha de PowerShell
$PID
Get-Process -Id $PID | Select-Object Id, ProcessName, StartTime, CPU, @{n='Hilos';e={$_.Threads.Count}}
Get-CimInstance Win32_Process -Filter "ProcessId=$PID" | Select-Object ProcessId, ParentProcessId, Name

# W3: Ancestros
$p = $PID; while ($p) { $c = Get-CimInstance Win32_Process -Filter "ProcessId=$p"
  if (-not $c) { "  $p (ya no existe)"; break }; "{0,6} {1}" -f $c.ProcessId, $c.Name; $p = $c.ParentProcessId }

# W4: Dueno de procesos (sin admin devuelve error esperado; ver muestra)
Get-Process -IncludeUserName -ErrorAction SilentlyContinue | Group-Object UserName | Sort-Object Count -Descending | Select-Object Count, Name

# W5: Estado en los hilos
$p = Start-Process powershell -ArgumentList '-NoProfile','-Command','Start-Sleep 10' -WindowStyle Minimized -PassThru
Start-Sleep 2; (Get-Process -Id $p.Id).Threads | Group-Object ThreadState, WaitReason | Select-Object Count, Name

# W6: Huerfano sin padre adoptivo
Start-Process cmd -ArgumentList '/c','start','/min','ping','-n','10','127.0.0.1' -WindowStyle Hidden
Start-Sleep 2; $ping = Get-CimInstance Win32_Process -Filter "Name='PING.EXE'" | Select-Object -First 1 ProcessId, ParentProcessId
$ping
Get-Process -Id $ping.ParentProcessId -ErrorAction SilentlyContinue
Stop-Process -Id $p.Id -ErrorAction SilentlyContinue; Stop-Process -Name PING -ErrorAction SilentlyContinue

# W7: Prioridad
$q = Start-Process powershell -ArgumentList '-NoProfile','-Command','while($true){}' -WindowStyle Minimized -PassThru
$q.PriorityClass = 'BelowNormal'; $q.Refresh(); $q | Select-Object Id, PriorityClass, BasePriority
$q.PriorityClass = 'RealTime'; $q.Refresh(); $q | Select-Object Id, PriorityClass, BasePriority
Stop-Process -Id $q.Id -ErrorAction SilentlyContinue

# W8: Variables de entorno
$env:PLATO = 'lentejas'
powershell -NoProfile -Command { "hijo ve: $env:PLATO"; $env:PLATO = 'menestra'; "hijo cambia: $env:PLATO" }
"padre sigue: $env:PLATO"
(Get-ChildItem env:).Count
