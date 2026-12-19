# Comandos del Taller 1: procesos, hilos y códigos de salida

## Linux

### 1. Compilación

| Comando | Qué hace |
|---|---|
| `gcc -Wall -o platos_fork platos_fork.c` | Compila el programa mostrando todas las advertencias (`-Wall`). `-o` define el nombre del ejecutable. |
| `gcc -Wall -o paso3_wait paso3_wait.c` | Igual, para el programa del paso 3 (uso de `wait`). |
| `gcc -Wall -o paso4_lanzador paso4_lanzador.c` | Igual, para el lanzador del paso 4. |
| `gcc -Wall -pthread -o proceso_o_hilo proceso_o_hilo.c` | Compila enlazando la biblioteca de hilos POSIX (`-pthread`). |
| `gcc -Wall -O2 -pthread -o cocina_hilos cocina_hilos.c` | Igual, y además activa optimización nivel 2 (`-O2`). |

### 2. Contar y ver la jerarquía de procesos

| Comando | Qué hace |
|---|---|
| `./platos_fork N 0 \| wc -l` (con N = 1, 2, 3) | Ejecuta el programa y cuenta cuántas líneas imprime. Sirve para comprobar cuántos procesos crea cada `fork` al variar N. |
| `./platos_fork 3 30 &` | Lanza el programa en segundo plano; el `30` lo mantiene vivo para poder inspeccionarlo. |
| `pstree -p $!` | Muestra el árbol de procesos (con PID) a partir del último proceso en segundo plano (`$!`). |
| `ps -o pid,ppid,stat,comm -C platos_fork` | Lista los procesos llamados `platos_fork` con PID, PID del padre, estado (`Z` = zombi) y nombre. |
| `kill $!` | Termina el último proceso lanzado en segundo plano. |

### 3. Llamadas al sistema (strace)

| Comando | Qué hace |
|---|---|
| `strace -f -e trace=clone,execve,wait4 ./paso3_wait 2>&1 \| grep -v SIGCHLD` | Sigue al proceso y a sus hijos (`-f`) y muestra solo las llamadas `clone` (fork), `execve` (ejecutar programa) y `wait4` (esperar al hijo). El `grep -v` oculta el ruido de las señales `SIGCHLD`. |
| `strace -f -e trace=execve ./paso4_lanzador tareas_linux.txt 2>&1 \| grep -c 'execve("/bin/sh"'` | Cuenta cuántas veces el lanzador ejecuta `/bin/sh`, es decir, cuántas tareas lanza. |

### 4. Códigos de salida (`$?`)

| Comando | Qué hace |
|---|---|
| `./paso3_wait; echo "código: $?"` | Ejecuta el programa e imprime su código de salida (0 = éxito). |
| `false; echo "código: $?"` | `false` siempre falla: el código es 1. |
| `sleep 30 & kill $!; wait $!; echo "código: $?"` | Mata un proceso con `kill` y recoge su estado con `wait`. El código es 143 (128 + 15, señal SIGTERM). |

### 5. Procesos vs. hilos

| Comando | Qué hace |
|---|---|
| `./proceso_o_hilo proceso` / `./proceso_o_hilo hilo` | Ejecuta el programa en modo proceso (`fork`) o modo hilo (`pthread`). |
| `./proceso_o_hilo hilo 20 &` | Modo hilo, en segundo plano, durante 20 s para inspeccionarlo. |
| `ps -L -o pid,tid,stat,comm -p $!` | Muestra los hilos (`-L`) del proceso: un mismo PID con varios TID. |
| `./proceso_o_hilo proceso 20 &` | Modo proceso, en segundo plano. |
| `ps -o pid,ppid,stat,comm --ppid $!` | Lista los hijos del proceso: cada uno con su propio PID y `PPID` igual al del padre. |
| `./cocina_hilos -n 4 -e 20 &` | Lanza el programa con 4 hilos durante 20 s en segundo plano. |
| `ps -L -o pid,tid,comm -p $!` | Muestra los hilos de `cocina_hilos`. |
| `ls /proc/$!/task \| wc -l` | Cuenta los hilos del proceso: cada hilo es una carpeta en `/proc/<PID>/task`. |

---

## Windows (PowerShell)

### 1. Crear y destruir procesos

| Comando | Qué hace |
|---|---|
| `$n = Start-Process ping -ArgumentList '-n','60','127.0.0.1' -PassThru -WindowStyle Minimized` | Lanza `ping` (60 repeticiones, unos 60 s) minimizado y guarda el objeto del proceso en `$n` (`-PassThru`). |
| `$n.Id` | Muestra el PID del proceso lanzado. |
| `$PID` | Variable automática con el PID de la sesión de PowerShell actual. |
| `(Get-CimInstance Win32_Process -Filter "ProcessId=$($n.Id)").ParentProcessId` | Consulta el PID del padre de `ping`; debe coincidir con `$PID`. |
| `Stop-Process -Id $n.Id` | Termina el proceso por su PID (equivalente a `kill`). |

### 2. Códigos de salida

| Comando | Qué hace |
|---|---|
| `$p = Start-Process pwsh -ArgumentList '-NoProfile','-Command','exit 7' -NoNewWindow -PassThru -Wait` | Lanza otra instancia de PowerShell que termina con código 7 y espera a que acabe (`-Wait`). |
| `$p.ExitCode` | Lee el código de salida guardado: 7. |
| `pwsh -NoProfile -Command 'exit 4'; $LASTEXITCODE` | Ejecuta un programa externo directamente y lee su código con `$LASTEXITCODE`: 4. |
| `Get-Item C:\carpeta\inexistente; $?` | `$?` indica solo éxito o fallo (`True`/`False`) del último comando; aquí da `False`. No guarda un número. |

### 3. Procesos vs. hilos

| Comando | Qué hace |
|---|---|
| `Receive-Job (Start-Job { $PID }) -Wait -AutoRemoveJob` | `Start-Job` ejecuta el bloque en un **proceso nuevo**: imprime un PID distinto al de la sesión. |
| `Receive-Job (Start-ThreadJob { $PID }) -Wait -AutoRemoveJob` | `Start-ThreadJob` lo ejecuta en un **hilo del mismo proceso**: imprime el mismo PID que la sesión. |

---

## Equivalencias rápidas

| Acción | Linux | Windows (PowerShell) |
|---|---|---|
| PID propio | `$$` | `$PID` |
| PID del último proceso lanzado | `$!` | `$n.Id` (con `-PassThru`) |
| Código de salida | `$?` | `$LASTEXITCODE` / `$p.ExitCode` |
| Terminar un proceso | `kill <PID>` | `Stop-Process -Id <PID>` |
| Lanzar en segundo plano | `comando &` | `Start-Process` |
| Proceso nuevo vs. hilo | `fork` / `pthread` | `Start-Job` / `Start-ThreadJob` |

---

## Comandos descartados

- `cd <carpeta del Taller 1>`: es solo un marcador de posición, no un comando real.
- Las repeticiones de `./platos_fork 1 0`, `2 0` y `3 0`: se resumen en una sola fila, porque solo cambia el argumento.
- `kill $!` y `$PID` sueltos al final de cada bloque: ya están explicados en las secciones donde se usan.