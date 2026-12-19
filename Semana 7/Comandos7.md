# Hilos, CPU, afinidad y prioridades: comandos útiles

Práctica con `cocina_hilos.c` (Linux) y PowerShell (Windows).

---

## 🐧 Linux

### Compilar y ejecutar

| Comando | Para qué sirve |
|---|---|
| `gcc -O2 -pthread -o cocina_hilos cocina_hilos.c` | Compila el programa con soporte de hilos POSIX (`-pthread`) y optimización `-O2`. |
| `./cocina_hilos -n 4 -e 30 & P=$!` | Ejecuta con 4 hilos en segundo plano (`&`) y guarda su PID en `$P`. |

### Ver hilos de un proceso

| Comando | Para qué sirve |
|---|---|
| `ps -o pid,nlwp,comm -p $P` | Muestra cuántos hilos tiene el proceso (`nlwp` = number of lightweight processes). |
| `ps -L -o pid,tid,psr,stat,comm -p $P` | Lista cada hilo (`-L`) con su TID, el CPU donde corre (`psr`) y su estado (`stat`). |
| `ls /proc/$P/task` | Cada carpeta es un hilo del proceso (el nombre es su TID). |
| `ps -eo nlwp,pid,comm --sort=-nlwp \| head -6` | Top 5 de procesos del sistema con más hilos. |
| `top -H -b -n 1 -p $P \| head -14` | `top` en modo hilos (`-H`): uso de CPU por hilo, en una sola captura. |

### Comparar rendimiento (concurrencia vs. paralelismo)

| Comando | Para qué sirve |
|---|---|
| `for n in 1 2 4; do ./cocina_hilos -n $n \| grep TOTAL; done` | Prueba con 1, 2 y 4 hilos para ver cómo cambia el tiempo total. |
| `taskset -c 0 ./cocina_hilos -n 4 \| grep TOTAL` | Obliga a los 4 hilos a usar solo el CPU 0: concurrencia sin paralelismo real. |
| `taskset -c 0 ./cocina_hilos -n 4 -t 8000 & P=$!; sleep 1` <br> `ps -L -o tid,psr,pcpu -p $P; kill $P` | Con afinidad a un CPU, los hilos se reparten ese único núcleo (cada uno con poco `pcpu`). |
| `./cocina_hilos -n 4 -t 8000 & P=$!; sleep 1` <br> `ps -L -o tid,psr,pcpu -p $P; kill $P` | Sin restricción, los hilos se distribuyen entre varios núcleos (`psr` distinto). |

### Afinidad de CPU

| Comando | Para qué sirve |
|---|---|
| `taskset -p $$` | Máscara de afinidad (en hex) de la shell actual. |
| `taskset -cp $$` | Lo mismo pero en formato de lista de CPUs (ej. `0-7`). |
| `taskset -c 0 <comando>` | Lanza un comando restringido al CPU 0. |

### Información del hardware y carga

| Comando | Para qué sirve |
|---|---|
| `nproc` | Número de CPUs lógicas disponibles. |
| `lscpu \| grep -E '^CPU\(s\)\|per core\|per socket'` | CPUs totales, hilos por núcleo y núcleos por socket. |
| `cat /proc/loadavg` | Carga promedio (1, 5 y 15 min) y procesos en ejecución. |
| `vmstat 1 5` | Estadísticas cada 1 s, 5 veces: cola de ejecución (`r`), cambios de contexto (`cs`), CPU. |

### Cambios de contexto

| Comando | Para qué sirve |
|---|---|
| `sleep 60 & S=$!` | Proceso que casi no usa CPU (duerme). |
| `yes > /dev/null & Y=$!` | Proceso que consume CPU al 100 %. |
| `grep ctxt /proc/$S/status /proc/$Y/status` | Compara cambios de contexto: *voluntarios* (el proceso cede CPU, típico del que duerme) vs. *involuntarios* (el planificador lo expulsa, típico del que consume CPU). |
| `kill $Y $S` | Termina ambos procesos. |

### Competencia por un mismo CPU

| Comando | Para qué sirve |
|---|---|
| `taskset -c 0 yes > /dev/null &` (varias veces) | Lanza varios procesos que compiten por el CPU 0. |
| `ps -o pid,psr,pcpu,comm -C yes` | Muestra en qué CPU corre cada `yes` y su % de CPU. |
| `top -b -n 2 -d 3 \| grep -w yes \| tail -3` | Reparto del CPU entre los procesos (cada uno obtiene una fracción). |
| `P=$(pgrep -n yes)` | Guarda el PID del `yes` más reciente. |
| `a=$(awk '/^nonvol/{print $2}' /proc/$P/status); sleep 5` <br> `b=$(awk '/^nonvol/{print $2}' /proc/$P/status); echo $(( (b - a) / 5 ))` | Calcula cambios de contexto involuntarios **por segundo** del proceso. |
| `vmstat 1 3` | Verifica `cs` (context switches) del sistema mientras compiten. |
| `pkill -x yes` | Mata todos los procesos llamados `yes`. |

---

## 🪟 Windows (PowerShell)

### Ver hilos de procesos

| Comando | Para qué sirve |
|---|---|
| `$PID` | PID de la sesión actual de PowerShell. |
| `(Get-Process -Id $PID).Threads.Count` | Cantidad de hilos del proceso actual. |
| `Get-Process \| Sort-Object { $_.Threads.Count } -Descending \| Select-Object -First 5 Name, Id, @{n='Hilos'; e={$_.Threads.Count}}` | Top 5 de procesos con más hilos. |
| `(Get-Process -Id $PID).Threads \| Select-Object -First 5 Id, ThreadState, PriorityLevel` | Detalle de hilos: ID, estado y nivel de prioridad. |

### Procesos vs. hilos (rendimiento)

| Comando | Para qué sirve |
|---|---|
| `$t = { $x = 0; for ($i = 0; $i -lt 10000000; $i++) { $x++ } }` | Define una tarea pesada de CPU (bucle de 10 millones). |
| `(Measure-Command { & $t; & $t }).TotalSeconds` | Tiempo de ejecutar la tarea **dos veces en secuencia**. |
| `(Measure-Command { $j = 1..2 \| ForEach-Object { Start-Job $t }; $j \| Wait-Job \| Out-Null }).TotalSeconds` | Tiempo de ejecutarla **dos veces en paralelo** (`Start-Job` crea procesos separados). |
| `Get-Job \| Remove-Job` | Limpia los jobs terminados. |

### Afinidad de CPU

| Comando | Para qué sirve |
|---|---|
| `$p = Get-Process -Id $PID; [Convert]::ToString([int64]$p.ProcessorAffinity, 2)` | Muestra la máscara de afinidad en binario (cada `1` = CPU permitido). |
| `$p.ProcessorAffinity = 1` | Restringe el proceso al CPU 0. |
| `$p.ProcessorAffinity = [int64][math]::Pow(2, [int]$env:NUMBER_OF_PROCESSORS) - 1` | Restaura la afinidad a **todos** los CPUs. |

> Tras poner `ProcessorAffinity = 1`, repite el test de `Start-Job` en paralelo: el tiempo sube porque ya no hay paralelismo real.

### Información del hardware

| Comando | Para qué sirve |
|---|---|
| `Get-CimInstance Win32_Processor \| Select-Object NumberOfCores, NumberOfLogicalProcessors` | Núcleos físicos vs. procesadores lógicos. |
| `$env:NUMBER_OF_PROCESSORS` | Número de procesadores lógicos. |

### Métricas del sistema (cola, cambios de contexto)

| Comando | Para qué sirve |
|---|---|
| `1..5 \| ForEach-Object { Get-CimInstance Win32_PerfFormattedData_PerfOS_System \| Select-Object ProcessorQueueLength, ContextSwitchesPersec, Threads; Start-Sleep 1 }` | 5 muestras: procesos esperando CPU, cambios de contexto por segundo y total de hilos. |

### Proceso que consume CPU y sus hilos

| Comando | Para qué sirve |
|---|---|
| `$b = Start-Process powershell -ArgumentList '-NoProfile','-Command','while($true){}' -WindowStyle Minimized -PassThru` | Lanza un proceso en bucle infinito (consume un núcleo) y guarda el objeto en `$b`. |
| `Get-CimInstance Win32_PerfFormattedData_PerfProc_Thread -Filter "IDProcess=$($b.Id)" \| Sort-Object PercentProcessorTime -Descending \| Select-Object -First 3 Name, PercentProcessorTime, ContextSwitchesPersec, ThreadState` | Los 3 hilos del proceso que más CPU usan, con sus cambios de contexto. |

### Competencia por CPU y prioridades

| Comando | Para qué sirve |
|---|---|
| `$c = Start-Process powershell ... -PassThru` | Segundo proceso en bucle infinito. |
| `$b.ProcessorAffinity = 1; $c.ProcessorAffinity = 1` | Ambos al mismo CPU para que compitan. |
| `Get-CimInstance Win32_PerfFormattedData_PerfProc_Process \| Where-Object { $_.IDProcess -in $b.Id, $c.Id } \| Select-Object Name, IDProcess, PercentProcessorTime` | % de CPU de cada uno (deberían repartirse ~50/50). |
| `$c.PriorityClass = 'BelowNormal'` | Baja la prioridad de `$c`: ahora `$b` obtiene más CPU. |
| `$c.PriorityClass = 'RealTime'; $c.PriorityClass` | Sube a prioridad máxima (⚠️ puede congelar el sistema; requiere admin y hay que usarlo con cuidado). |
| `(Get-Process -Name spoolsv).PriorityClass = 'High'` | Cambia la prioridad de otro proceso por nombre (aquí el spooler de impresión). |
| `$b, $c \| Stop-Process` | Termina ambos procesos de prueba. |

---

## 📌 Equivalencias rápidas

| Qué hacer | Linux | Windows |
|---|---|---|
| Contar hilos de un proceso | `ps -o nlwp -p PID` | `(Get-Process -Id PID).Threads.Count` |
| Listar hilos | `ps -L -p PID` | `(Get-Process -Id PID).Threads` |
| Número de CPUs | `nproc` | `$env:NUMBER_OF_PROCESSORS` |
| Fijar afinidad | `taskset -c 0 cmd` | `$p.ProcessorAffinity = 1` |
| Cambios de contexto | `/proc/PID/status`, `vmstat` | `Win32_PerfFormattedData_PerfOS_System` |
| Cambiar prioridad | `nice` / `renice` | `$p.PriorityClass = '...'` | '.
