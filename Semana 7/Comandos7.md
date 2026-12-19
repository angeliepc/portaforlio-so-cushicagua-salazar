# Memoria de comandos: Semana 7 (Taller 1 y 2)

Comandos de la Semana 7 (cambio de contexto, planificación, hilos y varios cores), organizados por bloque. Los de Linux se ejecutan en **Bash** (AlmaLinux) y los de Windows en **PowerShell**, sin administrador.

## Tabla resumen

| Bloque | Linux (Bash) | Windows (PowerShell) |
|---|---|---|
| **T1 · Cocineros y carga** | `nproc` · `lscpu` · `cat /proc/loadavg` | `Get-CimInstance Win32_Processor` · `$env:NUMBER_OF_PROCESSORS` |
| **T1 · Cambios de contexto** | `vmstat 1 5` · `grep ctxt /proc/PID/status` | `Win32_PerfFormattedData_PerfOS_System` · `Win32_PerfFormattedData_PerfProc_Thread` |
| **T1 · Afinidad y reparto** | `taskset -c 0` · `ps -o pid,psr,pcpu,comm -C yes` · `top -b -n 2 -d 3` | `$p.ProcessorAffinity = 1` · `Win32_PerfFormattedData_PerfProc_Process` |
| **T1 · Prioridad** | `nice` (campo NI de `ps`) | `$c.PriorityClass = 'BelowNormal'` |
| **T2 · Hilos** | `ps -o pid,nlwp,comm -p PID` · `ps -L` · `ls /proc/PID/task` | `(Get-Process -Id $PID).Threads.Count` · `.Threads` |
| **T2 · Paralelismo real** | `./cocina_hilos -n N` · `taskset -c 0` | `Measure-Command` · `Start-Job` |
| **T2 · Afinidad** | `taskset -p $$` · `taskset -cp $$` | `$p.ProcessorAffinity` (máscara binaria) |
| **Deber 7 · Informe** | `./informe_jefe_cocina.sh` | `.\informe_jefe_cocina.ps1` |

---

## 1. Taller 1 · A. Observar los turnos

Cuántos cocineros (CPU) hay, cuánta carga tienen y cuántas veces el planificador cambia de plato. Anotar `nproc`, la carga de 1 minuto y los contadores de cambios de contexto en la hoja de resultados.

| Sistema | Comando | ¿Qué hace? |
|---|---|---|
| Linux | `nproc` | Da el número de CPU lógicas (los cocineros de la VM). |
| Linux | `lscpu` | Resume el procesador; se filtran núcleos, hilos por core y sockets. |
| Linux | `cat /proc/loadavg` | Carga promedio de 1, 5 y 15 min, tareas en ejecución/total y último PID. Si la de 1 min supera `nproc`, hay fila. |
| Linux | `vmstat 1 5` | Cinco lecturas: `r` (hilos que cocinan o esperan), `in` (interrupciones) y `cs` (cambios de contexto por segundo). |
| Linux | `grep ctxt /proc/PID/status` | Cambios de contexto voluntarios e involuntarios de un proceso. |
| Windows | `Get-CimInstance Win32_Processor` | Cores físicos (`NumberOfCores`) y procesadores lógicos (`NumberOfLogicalProcessors`). |
| Windows | `$env:NUMBER_OF_PROCESSORS` | Número de procesadores lógicos. |
| Windows | `Win32_PerfFormattedData_PerfOS_System` | `ProcessorQueueLength` (cola de listos), `ContextSwitchesPersec` y `Threads`. |
| Windows | `Win32_PerfFormattedData_PerfProc_Thread` | Porcentaje de CPU y cambios por segundo de cada hilo de un proceso. |

Variantes en Linux:

```bash
lscpu | grep -E '^CPU\(s\)|per core|per socket'

sleep 60 & S=$!
yes > /dev/null & Y=$!
sleep 5; grep ctxt /proc/$S/status /proc/$Y/status
kill $Y $S
```

Resultado esperado: `sleep` casi solo tiene cambios voluntarios (cede el cocinero al esperar); `yes` casi solo involuntarios (el jefe de cocina se lo quita al acabarse su turno). Si lo miden pocos segundos y hay un core libre, los involuntarios de `yes` salen bajos.

Variantes en Windows:

```powershell
1..5 | ForEach-Object { Get-CimInstance Win32_PerfFormattedData_PerfOS_System |
  Select-Object ProcessorQueueLength, ContextSwitchesPersec, Threads; Start-Sleep 1 }

$b = Start-Process powershell -ArgumentList '-NoProfile','-Command','while($true){}' -WindowStyle Minimized -PassThru
Start-Sleep 3
Get-CimInstance Win32_PerfFormattedData_PerfProc_Thread -Filter "IDProcess=$($b.Id)" |
  Sort-Object PercentProcessorTime -Descending |
  Select-Object -First 3 Name, PercentProcessorTime, ContextSwitchesPersec, ThreadState
```

No cierren `$b`: se usa en la parte B. Si sale *Invalid class*, el equipo tiene los contadores de rendimiento deshabilitados: usen `Get-Process` y la columna `CPU`.

## 2. Taller 1 · B. Más platos que cocineros

Varios procesos que solo calculan compiten por un mismo core. Linux los reparte por pesos (con el mismo `nice`, en partes iguales); Windows siempre elige el hilo más urgente.

| Sistema | Comando | ¿Qué hace? |
|---|---|---|
| Linux | `taskset -c 0 yes > /dev/null &` | Lanza un plato que solo puede usar el cocinero 0 (afinidad). |
| Linux | `ps -o pid,psr,pcpu,comm -C yes` | `PSR` es el core donde está cada `yes`; `%CPU` lo que recibe. |
| Linux | `top -b -n 2 -d 3` | `top` en modo lote; la segunda lectura da los porcentajes reales de cada `yes`. |
| Linux | `/proc/PID/status` | Campo `nonvoluntary_ctxt_switches`: turnos que le quitaron al plato. |
| Linux | `pkill -x yes` | Detiene todos los `yes`. Hacerlo al terminar. |
| Windows | `$p.ProcessorAffinity = 1` | Máscara de bits: 1 = solo el procesador 0, 3 = el 0 y el 1. |
| Windows | `Win32_PerfFormattedData_PerfProc_Process` | `PercentProcessorTime` de cada proceso (porcentaje de un procesador). |
| Windows | `$c.PriorityClass = 'BelowNormal'` | Baja la prioridad de un proceso propio. |
| Windows | `(Get-Process -Name spoolsv).PriorityClass = 'High'` | Falla con *Acceso denegado* (proceso ajeno): es el resultado esperado. |

Linux: tres platos en un cocinero y duración del turno.

```bash
taskset -c 0 yes > /dev/null &
taskset -c 0 yes > /dev/null &
taskset -c 0 yes > /dev/null &
top -b -n 2 -d 3 | grep -w yes | tail -3          # cada uno ~ 33 %

P=$(pgrep -n yes)
a=$(awk '/^nonvol/{print $2}' /proc/$P/status); sleep 5
b=$(awk '/^nonvol/{print $2}' /proc/$P/status); echo $(( (b - a) / 5 ))
vmstat 1 3                                        # r ~ 3
pkill -x yes
```

Si `top` imprime los decimales con coma (Linux en español), el valor sigue siendo el mismo: 32,1 es 32.1 %.

Windows: dos platos en un procesador y prioridad estricta.

```powershell
$c = Start-Process powershell -ArgumentList '-NoProfile','-Command','while($true){}' -WindowStyle Minimized -PassThru
$b.ProcessorAffinity = 1; $c.ProcessorAffinity = 1
Start-Sleep 5
Get-CimInstance Win32_PerfFormattedData_PerfProc_Process |
  Where-Object { $_.IDProcess -in $b.Id, $c.Id } | Select-Object Name, IDProcess, PercentProcessorTime

$c.PriorityClass = 'BelowNormal'; Start-Sleep 5      # $b recibe casi todo
$c.PriorityClass = 'RealTime'; $c.PriorityClass       # sin administrador queda en High
$b, $c | Stop-Process
```

Resultados esperados: dos bucles con ≈ 50 % cada uno en el procesador 0; con `BelowNormal`, `$b` ≈ 95–100 % y `$c` ≈ 0–5 % (el resto es el rescate anti-inanición de Windows).

## 3. Taller 1 · C. Laboratorio del jefe de cocina y reto final

La parte C se hace en pareja con `Laboratorio_JefeCocina.html` (doble clic, sin internet), pestaña 1. Se cambia el algoritmo con los botones y se leen los indicadores y la tabla «Comparar algoritmos». Llegada, ráfaga y turno se miden en unidades de tiempo (ms).

| Escenario | Qué muestra | Resultado esperado |
|---|---|---|
| **A · Convoy** | L (llega 0, ráfaga 20), c1 (1, 4), c2 (2, 1), c3 (3, 2) | Espera promedio: FCFS 15,75 · SJF 14,5 · SRTF 2,5 (respuesta 0) · RR q = 2: 4,75 (respuesta 1,75). |
| **B · La hora pico** | El ejercicio de la sesión 1 | FCFS: espera 5,75 y respuesta 5,75. RR q = 2: espera 6,75 y respuesta 2. |
| **C · Turno extremo** | RR con costo de cambio s = 0,2 | q = 0,5: eficiencia 71,4 %. Anotar eficiencia y respuesta con q = 2 y q = 6. |
| **D · Inanición** | Prioridades con envejecimiento | P espera 36 sin envejecimiento; 18 con A = 4. |

Reto final en Linux: con P platos que solo calculan y C cocineros (P > C), cada uno recibe C/P de cocinero. Con P = `nproc` + 1 y sin afinidad:

```bash
for i in $(seq $(( $(nproc) + 1 ))); do yes > /dev/null & done
top -b -n 2 -d 3 | grep -w yes | tail -$(( $(nproc) + 1 ))
vmstat 1 3; pkill -x yes
```

Con `nproc` = 2: cada `yes` ≈ 66,7 %, la suma ≈ 200 % (= `nproc` × 100 %) y `r` ≈ 3 en `vmstat`.

## 4. Taller 2 · A. Ver los hilos

Un proceso puede tener varios hilos que comparten código, datos, heap y archivos abiertos; cada hilo tiene su TCB (pila, PC, registros y estado). En Linux el hilo principal tiene TID = PID; en Windows los Id de hilo y de proceso se numeran por separado.

| Sistema | Comando | ¿Qué hace? |
|---|---|---|
| Linux | `gcc -O2 -pthread -o cocina_hilos cocina_hilos.c` | Compila el programa de prueba (sin `-pthread` falla con *undefined reference to pthread_create*). |
| Linux | `ps -o pid,nlwp,comm -p PID` | `NLWP` = número de hilos. Con 4 hilos de trabajo sale 5 (el principal y cuatro). |
| Linux | `ps -L -o pid,tid,psr,stat,comm -p PID` | Una fila por hilo; el principal tiene TID = PID. La `l` en `Sl` indica varios hilos. |
| Linux | `ls /proc/PID/task` | Una carpeta por hilo (su TCB). |
| Linux | `ps -eo nlwp,pid,comm --sort=-nlwp` | Procesos ordenados por número de hilos. |
| Linux | `top -H -b -n 1 -p PID` | Muestra cada hilo del proceso con su `%CPU` y estado. |
| Windows | `(Get-Process -Id $PID).Threads.Count` | Cuenta los hilos del proceso (su PowerShell tiene unos 12 a 25). |
| Windows | `(Get-Process -Id $PID).Threads` | Lista los hilos con `Id`, `ThreadState` y `PriorityLevel`. |
| Windows | `Sort-Object { $_.Threads.Count } -Descending` | Ordena los procesos por hilos (arriba suelen estar System, explorer y el navegador). |

Linux:

```bash
cp ~/Descargas/cocina_hilos.c . && gcc -O2 -pthread -o cocina_hilos cocina_hilos.c
./cocina_hilos -n 4 -e 30 & P=$!
ps -o pid,nlwp,comm -p $P
ps -L -o pid,tid,psr,stat,comm -p $P
ls /proc/$P/task
ps -eo nlwp,pid,comm --sort=-nlwp | head -6
top -H -b -n 1 -p $P | head -14        # cuatro hilos en R (≈ nproc × 100 / 4 % cada uno)
wait
```

Windows:

```powershell
(Get-Process -Id $PID).Threads.Count
Get-Process | Sort-Object { $_.Threads.Count } -Descending |
  Select-Object -First 5 Name, Id, @{n='Hilos'; e={$_.Threads.Count}}
$PID
(Get-Process -Id $PID).Threads | Select-Object -First 5 Id, ThreadState, PriorityLevel
```

Resultado esperado en Windows: cinco `Id` distintos y ninguno igual a `$PID`; casi todos en estado `Wait`.

## 5. Taller 2 · B. Paralelismo real

Se mide cuánto se gana con 1, 2 y 4 hilos, qué pasa cuando parte del trabajo es serial y cómo dos hilos que comparten un contador pierden sumas. En Windows se compara correr dos trabajos en secuencia con lanzarlos como dos procesos (`Start-Job`).

| Sistema | Comando | ¿Qué hace? |
|---|---|---|
| Linux | `./cocina_hilos -n N` | Corre el trabajo con N hilos; la línea `TOTAL` da el tiempo. |
| Linux | `./cocina_hilos -n 2 -s 50` | Con la mitad del trabajo serial (ley de Amdahl). |
| Linux | `./cocina_hilos -c -n 4` | Contador compartido sin sincronizar: se pierden sumas. |
| Linux | `taskset -c 0 ./cocina_hilos -c -n 4` | Lo mismo con un solo core: a veces 0 sumas perdidas, a veces millones. |
| Windows | `Measure-Command { ... }` | Mide el tiempo de un bloque de PowerShell (`.TotalSeconds`). |
| Windows | `Start-Job $t` | Lanza el trabajo en un proceso nuevo de PowerShell (corre en paralelo, pero paga el arranque). |
| Windows | `Wait-Job` · `Remove-Job` | Espera a que terminen los jobs y los elimina. |

Linux:

```bash
for n in 1 2 4; do ./cocina_hilos -n $n | grep TOTAL; done
./cocina_hilos -n 2 -s 50 | grep TOTAL
./cocina_hilos -c -n 4          # repetir dos veces
taskset -c 0 ./cocina_hilos -c -n 4   # repetir dos veces
```

Windows:

```powershell
$t = { $x = 0; for ($i = 0; $i -lt 10000000; $i++) { $x++ } }
(Measure-Command { & $t; & $t }).TotalSeconds
(Measure-Command { $j = 1..2 | ForEach-Object { Start-Job $t }; $j | Wait-Job | Out-Null }).TotalSeconds
Get-Job | Remove-Job
```

Resultados esperados: con 2 CPU, tiempos como 2,1 s · 1,1 s · 1,1 s (4 hilos no mejoran a 2 si solo hay 2 cores); `-s 50` ≈ 1,6 s (S ≈ 1,33). En Windows la secuencia tarda dos veces un trabajo y `Start-Job` un trabajo más 1–2 s de arranque; con trabajos cortos los jobs pueden salir más lentos que la secuencia, y es un resultado válido que se anota tal cual.

La diferencia clave: un hilo se crea en microsegundos dentro de la memoria de su proceso, mientras que `Start-Job` crea un proceso entero, con su espacio de memoria y su arranque.

## 6. Taller 2 · C. Afinidad y D. Deber 7

Con afinidad a un solo core, varios hilos son concurrencia sin paralelismo: avanzan por turnos, nunca a la vez. La máscara de afinidad tiene un bit por CPU lógica (1 = puede usarla): 3 = binario 11 = CPU 0 y 1. Los hijos heredan la afinidad del padre.

| Sistema | Comando | ¿Qué hace? |
|---|---|---|
| Linux | `taskset -c 0 ./cocina_hilos -n 4` | Ata los cuatro hilos al core 0: el tiempo vuelve a ser ≈ T₁. |
| Linux | `ps -L -o tid,psr,pcpu -p PID` | `PSR` = core de cada hilo (con `taskset` todos en 0; sin él, repartidos y pueden migrar). |
| Linux | `taskset -p $$` | Máscara de afinidad de la terminal (con 2 CPU: `3`). |
| Linux | `taskset -cp $$` | Lo mismo como lista (con 2 CPU: `0,1`). |
| Windows | `[Convert]::ToString([int64]$p.ProcessorAffinity, 2)` | Máscara en binario: un 1 por procesador lógico (por ejemplo `11111111`). |
| Windows | `$p.ProcessorAffinity = 1` | Ata PowerShell y a sus hijos al procesador 0: los dos jobs ya no van en paralelo. |
| Windows | `$p.ProcessorAffinity = [int64][math]::Pow(2, [int]$env:NUMBER_OF_PROCESSORS) - 1` | Devuelve la máscara completa. Hacerlo siempre al terminar. |

```bash
taskset -c 0 ./cocina_hilos -n 4 | grep TOTAL
taskset -c 0 ./cocina_hilos -n 4 -t 8000 & P=$!; sleep 1
ps -L -o tid,psr,pcpu -p $P; kill $P
```

```powershell
$p = Get-Process -Id $PID; [Convert]::ToString([int64]$p.ProcessorAffinity, 2)
$p.ProcessorAffinity = 1
(Measure-Command { $j = 1..2 | ForEach-Object { Start-Job $t }; $j | Wait-Job | Out-Null }).TotalSeconds
Get-Job | Remove-Job
$p.ProcessorAffinity = [int64][math]::Pow(2, [int]$env:NUMBER_OF_PROCESSORS) - 1
```

Deber 7 (parte D, secciones 1 y 3): cada integrante completa su script en su sistema, dentro de la carpeta `semana07/` del repositorio de la pareja, y hace su propio commit.

```bash
cd <repositorio>; git pull; mkdir -p semana07
cp ~/Descargas/informe_jefe_cocina_base.sh semana07/informe_jefe_cocina.sh; chmod +x semana07/*.sh
./informe_jefe_cocina.sh -m muestras_jefe_linux.txt; echo $?          # código 1
./informe_jefe_cocina.sh -m muestras_jefe_linux.txt -u 1.5; echo $?   # código 0
git add semana07/informe_jefe_cocina.sh semana07/jefe_cocina_*.txt
git commit -m "Semana 7: informe del jefe de cocina (Linux)"; git push
```

```powershell
cd <repositorio>; git pull; New-Item -ItemType Directory -Force semana07
Copy-Item $HOME\Downloads\informe_jefe_cocina_base.ps1 semana07\informe_jefe_cocina.ps1
.\informe_jefe_cocina.ps1 -Muestra .\muestras_jefe_windows.json; $LASTEXITCODE            # código 1
.\informe_jefe_cocina.ps1 -Muestra .\muestras_jefe_windows.json -Umbral 3; $LASTEXITCODE   # código 0
```

Si Windows bloquea el script, una sola vez: `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`.

Resultados esperados con las muestras: Linux, 4 CPU lógicas, 2 cores, SMT sí, 42 procesos y 200 hilos (firefox 47, dos «Isolated Web Co» 23 y 21, gnome-shell 20, Socket Process 12). Windows, 8 procesadores lógicos, 4 cores, SMT sí, 33 procesos y 927 hilos (System 236, explorer 96, Teams 62, SearchHost 52, chrome 51).

## 7. Fórmulas y conceptos clave

Aceleración medida, con P = mín(hilos, cores):

```math
S = \frac{T_1}{T_n}
```

Ley de Amdahl, con f la parte serial del trabajo (ejemplo: f = 0,5 y P = 2 da S = 1,33):

```math
S = \frac{1}{f + \frac{1 - f}{P}}
```

Parte serial efectiva, despejada de lo medido:

```math
f = \frac{P/S - 1}{P - 1}
```

Duración aproximada de un turno (quantum) en Linux:

```math
\text{turno} \approx \frac{\text{fracción de cocinero que recibe el plato}}{\text{involuntarios por segundo}}
```

Eficiencia del turno en Round Robin, con q el turno y s el costo de cada cambio:

```math
\eta = \frac{q}{q + s}
```

| Concepto | Idea en una línea |
|---|---|
| Carga promedio (Linux) | Promedio de hilos que cocinan o esperan cocinero en 1, 5 y 15 min; si la de 1 min supera `nproc`, hay fila. |
| Cola de listos (Windows) | Hilos que esperan cocinero ahora; más de 2 por procesador lógico de forma sostenida indica que faltan cocineros. |
| Cambio voluntario | El plato cede el cocinero porque espera algo (E/S, reloj). |
| Cambio involuntario | El jefe de cocina se lo quita (se acabó el turno o llegó uno más urgente): apropiación. |
| Reparto equitativo (Linux, EEVDF) | Con el mismo `nice`, cada plato recibe 1/P del core. |
| Prioridad estricta (Windows) | Siempre corre el hilo listo más urgente; el rescate anti-inanición sube un momento a los que llevan mucho esperando. |
| Condición de carrera | Dos hilos modifican el mismo dato sin sincronizarse; `contador = contador + 1` son tres instrucciones (leer, sumar, escribir). |
| Concurrencia frente a paralelismo | Con un core los hilos se turnan; con varios, pueden ejecutarse a la vez. |
| Hilo frente a proceso | Un hilo usa la memoria de su proceso y se crea en microsegundos; un proceso nuevo necesita su propio espacio y arranque. |

## 8. Preparar la VM, errores frecuentes y limpieza

La VM AlmaLinux 10 debe tener 2 CPU lógicas o más (`nproc`); con 1 CPU los tiempos con 1, 2 y 4 hilos salen iguales. Si `nproc` dice 1, apagar la VM y asignar 2 o más en VirtualBox (Configuración → Sistema → Procesador). El script común del curso deja todo listo y termina con una verificación (se puede ejecutar varias veces):

```bash
chmod +x preparar_vm_alma.sh
sudo ./preparar_vm_alma.sh 7
```

Si falta alguna herramienta por separado (`vmstat`, `top`, `ps` y `nproc` ya vienen con `procps-ng`; `taskset` y `chrt` con `util-linux`; `mpstat` y `pidstat` con `sysstat`):

```bash
sudo dnf install -y gcc sysstat procps-ng util-linux
```

| Error | Qué pasa | Qué hacer |
|---|---|---|
| `gcc: command not found` | Falta el compilador | `sudo ./preparar_vm_alma.sh 7` |
| `undefined reference to pthread_create` | Faltó `-pthread` al compilar | `gcc -O2 -pthread -o cocina_hilos cocina_hilos.c` |
| `taskset: failed to set pid ... affinity` | Pidieron un core que la VM no tiene | Usar `0` (o `0,1` si hay dos) |
| `top` no muestra los `yes` | Faltaron `-b` o `-n 2` | `top -b -n 2 -d 3 \| grep -w yes` |
| Los tiempos con 1, 2 y 4 hilos son iguales | La VM tiene 1 CPU | Asignar 2 o más CPU en VirtualBox y repetir |
| `Invalid class` en PowerShell | Contadores de rendimiento deshabilitados | Usar `Get-Process` y anotar «sin contadores» |
| *Acceso denegado* al cambiar la prioridad de `spoolsv` | Es un proceso del sistema, no es suyo | Es lo esperado: anotarlo como resultado |
| *La ejecución de scripts está deshabilitada* | Directiva de ejecución de PowerShell | `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` |
| PowerShell no responde | El bucle `while($true){}` quedó en primer plano | `Stop-Process -Name powershell -Confirm` desde otra ventana |
| La VM se pone lenta | Quedaron `yes` corriendo | `pkill -x yes` |

Limpieza al terminar:

```bash
pkill -x yes; pkill -x cocina_hilos
```

```powershell
Get-Job | Remove-Job -Force
Get-Process powershell | Where-Object { $_.Id -ne $PID -and $_.MainWindowTitle -eq '' } | Stop-Process
$p.ProcessorAffinity = [int64][math]::Pow(2, [int]$env:NUMBER_OF_PROCESSORS) - 1
```

## 9. Scripts de esta semana

| Sistema | Script | Genera | Cómo ejecutarlo |
|---|---|---|---|
| Linux · Taller 1 | `semana7_t1.sh` | `salida_t1_s7_linux.txt` | En Bash: `chmod +x semana7_t1.sh` y luego `./semana7_t1.sh` |
| Linux · Taller 2 | `semana07_linux.sh` | `resultados_taller2_s7.txt` | En Bash: `chmod +x semana07_linux.sh` y luego `./semana07_linux.sh` (necesita `cocina_hilos.c` en la misma carpeta) |
| Windows · Taller 2 | `semana7_t2.ps1` | `salida_t2_s7_windows.txt` | En PowerShell: `.\semana7_t2.ps1` |
| Linux · Deber 7 | `informe_jefe_cocina.sh` | `jefe_cocina_<equipo>_<fecha>.txt` | `./informe_jefe_cocina.sh` (equipo real) o con muestra: `./informe_jefe_cocina.sh -m muestras_jefe_linux.txt` |
| Windows · Deber 7 | `informe_jefe_cocina.ps1` | `jefe_cocina_<equipo>_<fecha>.txt` | `.\informe_jefe_cocina.ps1` o con muestra: `.\informe_jefe_cocina.ps1 -Muestra .\muestras_jefe_windows.json` |

Los scripts de los talleres aceptan una opción para generar el reporte sin subirlo a GitHub: `--sin-git` en Linux y `-SinGit` en Windows. Los del Deber 7 aceptan el umbral de la regla de ALERTA: `-u` en Linux (carga por CPU lógica, 1.0 por defecto) y `-Umbral` en Windows (cola por procesador lógico, 2 por defecto). Terminan con código 0 si ninguna sección da ALERTA y 1 si hay alguna.

Si Windows bloquea la ejecución de scripts, usar antes, en la misma ventana:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```

Los entregables del Deber 7 van en la carpeta `Semana 7/` del repositorio de la pareja, junto con un informe de ejemplo de cada script.