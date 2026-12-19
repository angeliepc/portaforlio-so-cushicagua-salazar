# Memoria de comandos: Semana 6 (Taller 1 y 2)

Comandos de la Semana 6 (tablero de procesos, estados, prioridades y entorno; señales, temporizadores y procesos especiales), organizados por bloque. Los de Linux se ejecutan en **Bash** (AlmaLinux) y los de Windows en **PowerShell**, sin sudo ni administrador.

## Tabla resumen

| Bloque | Linux (Bash) | Windows (PowerShell) |
|---|---|---|
| **T1 · Tablero de procesos** | `ps -e` · `nproc` · `ps -o pid,ppid,user,stat,ni,comm` | `(Get-Process).Count` · `$env:NUMBER_OF_PROCESSORS` |
| **T1 · Mi propia ficha** | `echo $$` · `/proc/$$/status` · `/proc/self/status` | `$PID` · `Get-Process -Id $PID` · `Win32_Process` |
| **T1 · Padres y ancestros** | `pstree -p -s $$` · `ps -o pid,ppid,comm -p 1,2` | `Win32_Process` (`ParentProcessId`) |
| **T1 · Estados** | `ps -o pid,stat,wchan:22,comm` · `jobs -l` · `bg` · `fg` | `(Get-Process -Id $p.Id).Threads` (`ThreadState`, `WaitReason`) |
| **T1 · Zombi y huérfano** | `bash -c 'sleep 2 & exec sleep 120' &` · `bash -c 'sleep 300 & echo $!'` | `Start-Process cmd ... ping` · `Get-Process -Id <PPID>` |
| **T1 · Prioridad y entorno** | `nice` · `renice` · `taskset -c 0` · `export` · `env` | `$q.PriorityClass` · `$env:PLATO` · `Get-ChildItem env:` |
| **T2 · Señales** | `kill -l` · `kill -HUP` · `kill -9` · `trap` | `CloseMainWindow()` · `Stop-Process` · `try ... finally` |
| **T2 · Relojes** | `timeout` · `systemd-run --user` · `systemctl list-timers` · `crontab -l` | `Start-Job` · `Wait-Job -Timeout` · `Get-ScheduledTask` |
| **T2 · Platos de la casa** | `systemctl status` · `ps -C sshd,crond` · `systemctl --failed` | `Get-Service` · `Win32_Service` · `tasklist /svc` |
| **Deber 6 · Radiografía** | `./radiografia_procesos.sh` | `.\radiografia_procesos.ps1` |

---

## 1. Taller 1 · A. Leer el tablero

Cuántos platos (procesos) hay, cuántos cocineros (CPU), cuál es la ficha del propio shell y de quién es hijo cada proceso. Anotar los conteos, el PID/PPID y las cadenas de ancestros en la hoja de resultados.

| Sistema | Comando | ¿Qué hace? |
|---|---|---|
| Linux | `ps -e --no-headers` | Lista todos los procesos sin encabezado; con `wc -l` se cuentan (150 a 350 en una VM con escritorio). |
| Linux | `nproc` | Número de CPU lógicas (los cocineros). |
| Linux | `echo $$` | PID del shell actual. `$!` es el PID del último proceso lanzado en segundo plano. |
| Linux | `ps -o pid,ppid,user,stat,ni,comm` | Ficha resumida del shell y del propio `ps` (su PPID es `$$`, estado R). |
| Linux | `/proc/$$/status` | La ficha (PCB) del shell: `Name`, `State`, `Pid`, `PPid`, `Uid`, `Threads`, `voluntary_ctxt_switches`. |
| Linux | `/proc/self/status` | La ficha de quien la lee: sale `Name: grep` y un `PPid` igual a `$$`. |
| Linux | `pstree -p -s $$` | Cadena de padres desde `systemd(1)` hasta el shell. |
| Linux | `ps -o pid,ppid,comm -p 1,2` | El PID 1 es `systemd` y el 2 es `kthreadd`, ambos con PPID 0. |
| Windows | `(Get-Process).Count` | Número de procesos (150 a 300). |
| Windows | `$env:NUMBER_OF_PROCESSORS` | Núcleos lógicos. |
| Windows | `$PID` | PID de la consola actual (equivale a `$$`). |
| Windows | `Win32_Process` | `ProcessId`, `ParentProcessId` y `Name`; el padre puede ser un proceso que ya no existe. |
| Windows | `Get-Process -IncludeUserName` | Dueño de cada proceso; sin administrador falla con *requires elevated user rights* (es lo esperado). |

Linux:

```bash
ps -e --no-headers | wc -l
nproc

echo $$
ps -o pid,ppid,user,stat,ni,comm
grep -E '^(Name|State|Pid|PPid|Uid|Threads|voluntary_ctxt_switches)' /proc/$$/status
grep -E '^(Name|Pid|PPid)' /proc/self/status

pstree -p -s $$
ps -o pid,ppid,comm -p 1,2

# Tareas del administrador (hilos del núcleo, entre corchetes)
ps -eo pid,ppid,user,args | awk '$4 ~ /^\[/' | head -5
ps -eo args | grep -c '^\['
ps -eo ppid,args | awk '$2 ~ /^\[/ {print $1}' | sort | uniq -c   # casi todas con PPID 2 (kthreadd)
```

Windows:

```powershell
(Get-Process).Count
$env:NUMBER_OF_PROCESSORS

$PID
Get-Process -Id $PID | Select-Object Id, ProcessName, StartTime, CPU, @{n='Hilos';e={$_.Threads.Count}}
Get-CimInstance Win32_Process -Filter "ProcessId=$PID" | Select-Object ProcessId, ParentProcessId, Name

# Ancestros: sube de padre en padre hasta que el padre ya no existe
$p = $PID; while ($p) { $c = Get-CimInstance Win32_Process -Filter "ProcessId=$p"
  if (-not $c) { "  $p (ya no existe)"; break }; "{0,6} {1}" -f $c.ProcessId, $c.Name; $p = $c.ParentProcessId }

# Dueño de los procesos (laptop con administrador, o la muestra de la guía)
Get-Process -IncludeUserName | Group-Object UserName | Sort-Object Count -Descending | Select-Object Count, Name
```

Resultados esperados: en Linux, una cadena que empieza en `systemd(1)` y termina en `bash(PID)───pstree`; por SSH pasa por `sshd` y `sshd-session`. En Windows, `powershell.exe` → `WindowsTerminal.exe` → `explorer.exe` → un padre que ya no existe: Windows no reasigna el padre cuando este termina.

## 2. Taller 1 · B. Estados en vivo

Se provoca cada estado de un proceso y se reconoce en `ps`. Esta parte se hace en Linux (Windows no tiene estados por proceso ni zombis), y en paralelo el integrante de Windows hace W5 y W6.

| Sistema | Comando | ¿Qué hace? |
|---|---|---|
| Linux | `sleep 300 &` | Plato bloqueado: espera su reloj. `STAT` S y `WCHAN` `hrtimer_nanosleep` o `do_nanosleep`. |
| Linux | `yes > /dev/null &` | Plato que siempre quiere cocinero: `STAT` R y `%CPU` cerca de 100. |
| Linux | `Ctrl+Z` · `jobs -l` · `bg %N` · `fg` | Pausa el plato en primer plano (estado T, apartado) y lo retoma en segundo plano. |
| Linux | `bash -c 'sleep 2 & exec sleep 120' &` | Fabrica un zombi: el hijo termina a los 2 s y su padre nunca hace `wait`. |
| Linux | `ps -o pid,ppid,stat,cmd --ppid $!` | Muestra al zombi: `STAT` Z y `[sleep] <defunct>`. |
| Linux | `bash -c 'sleep 300 & echo "hijo: $!"'` | Fabrica un huérfano: el padre termina enseguida. |
| Windows | `(Get-Process -Id $p.Id).Threads` | El estado está en los hilos: casi todos en `Wait` (`UserRequest`, `DelayExecution`...). |
| Windows | `Win32_Process -Filter "Name='PING.EXE'"` | `ParentProcessId` del ping huérfano. |
| Windows | `Get-Process -Id <ParentProcessId>` | Falla: el padre (`cmd`) ya terminó y nadie adoptó al hijo. |

Linux:

```bash
# B1 · Plato bloqueado
sleep 300 &
ps -o pid,stat,wchan:22,comm -p $!
grep -E '^(Name|State|PPid)' /proc/$!/status

# B2 · Plato que siempre quiere cocinero
yes > /dev/null &
ps -o pid,stat,pcpu,comm -p $!
top -b -n 1 | head -12

# B3 · Apartar y retomar
sleep 400                 # en primer plano; pulsar Ctrl+Z
jobs -l
ps -o pid,stat,comm -C sleep      # el sleep 400 está en T
bg %3                              # usar el número que muestre jobs
ps -o pid,stat,comm -C sleep      # vuelve a S

# B4 · Zombi (tienen 120 s)
bash -c 'sleep 2 & exec sleep 120' &
sleep 3; ps -o pid,ppid,stat,cmd --ppid $!     # STAT Z
kill -9 <PID del zombi>                         # no hace nada: ya está muerto

# B5 · Huérfano
bash -c 'sleep 300 & echo "hijo: $!"'
ps -o pid,ppid,stat,comm -p <PID del hijo>      # PPID nuevo: 1 (o el systemd de su usuario)
ps -o pid,comm -p <PPID que salió>
```

Windows:

```powershell
# W5 · El estado está en los hilos
$p = Start-Process powershell -ArgumentList '-NoProfile','-Command','Start-Sleep 300' -WindowStyle Minimized -PassThru
Start-Sleep 2; (Get-Process -Id $p.Id).Threads | Group-Object ThreadState, WaitReason | Select-Object Count, Name

# W6 · Un huérfano que nadie adopta
Start-Process cmd -ArgumentList '/c','start','/min','ping','-n','120','127.0.0.1' -WindowStyle Hidden
Start-Sleep 2; Get-CimInstance Win32_Process -Filter "Name='PING.EXE'" | Select-Object ProcessId, ParentProcessId
Get-Process -Id <ParentProcessId>
Stop-Process -Id $p.Id; Stop-Process -Name PING
```

Ideas clave: `sleep` espera su reloj (no hay E/S), por eso está en S; el zombi es la ficha por retirar de un hijo muerto (no usa CPU y `kill -9` no le hace nada); un huérfano en Linux lo adopta siempre `systemd` (PID 1, o el `systemd` de la sesión gráfica); en Windows el `ParentProcessId` queda apuntando a la nada.

## 3. Taller 1 · C. Prioridad y entorno, y reto final

Se mide cómo reparte un cocinero entre dos platos con distinto `nice` y se comprueba que las variables de entorno se heredan en copia.

| Sistema | Comando | ¿Qué hace? |
|---|---|---|
| Linux | `taskset -c 0 yes > /dev/null &` | Ata el plato al cocinero 0. |
| Linux | `taskset -c 0 nice -n 10 yes > /dev/null &` | Segundo plato en el mismo core, con `nice` 10 (menos prioridad). |
| Linux | `top -b -n 2 -d 3` | La segunda lectura da los porcentajes: `NI` 0 ≈ 90 % y `NI` 10 ≈ 10 %. |
| Linux | `renice -n 15 -p PID` | Subir el `nice` (ceder) siempre se puede. |
| Linux | `renice -n 0 -p PID` | Bajarlo (pedir más prioridad) da *Permission denied* sin privilegios. |
| Linux | `kill -TERM 1` | Da *Operation not permitted*: no se le manda un recado a un plato ajeno. |
| Linux | `export PLATO=lentejas` · `env` | Variable exportada, heredada por los hijos; `env` lista todas. |
| Windows | `$q.PriorityClass = 'BelowNormal'` | Baja la prioridad (`BasePriority` 6). |
| Windows | `$q.PriorityClass = 'RealTime'` | Sin administrador no se concede: queda en `High` (`BasePriority` 13), sin mostrar error. |
| Windows | `$env:PLATO = 'lentejas'` · `Get-ChildItem env:` | Variable de entorno y su lista completa. |

Linux:

```bash
# C1 · Dos yes en un mismo cocinero
kill %2                                   # el yes de B2
taskset -c 0 yes > /dev/null &
taskset -c 0 nice -n 10 yes > /dev/null &
top -b -n 2 -d 3 | grep -w yes | tail -2  # ≈ 90 % (NI 0) y ≈ 10 % (NI 10)

# C2 · Pedir más sin el llavero
renice -n 15 -p <PID del yes con nice 10>   # funciona
renice -n 0 -p <el mismo PID>               # Permission denied
kill -TERM 1                                # Operation not permitted
pkill -x yes

# C3 · Indicaciones para el hijo
export PLATO=lentejas
bash -c 'echo "hijo ve: $PLATO"; PLATO=menestra; echo "hijo cambia: $PLATO"'
echo "padre sigue: $PLATO"
env | wc -l                                  # unas 30 a 60 variables
```

Windows:

```powershell
# W7 · Prioridad
$q = Start-Process powershell -ArgumentList '-NoProfile','-Command','while($true){}' -WindowStyle Minimized -PassThru
$q.PriorityClass = 'BelowNormal'; $q.Refresh(); $q | Select-Object Id, PriorityClass, BasePriority
$q.PriorityClass = 'RealTime'; $q.Refresh(); $q | Select-Object Id, PriorityClass, BasePriority
Stop-Process -Id $q.Id

# W8 · Indicaciones para el hijo
$env:PLATO = 'lentejas'
powershell -NoProfile -Command { "hijo ve: $env:PLATO"; $env:PLATO = 'menestra'; "hijo cambia: $env:PLATO" }
"padre sigue: $env:PLATO"
(Get-ChildItem env:).Count
```

Resultado esperado de C3 y W8: «hijo ve: lentejas», «hijo cambia: menestra», «padre sigue: lentejas». El hijo recibe una fotocopia de las variables; lo que cambie queda en su copia.

Reto final del Taller 1: hacer desaparecer el zombi de B4 sin mandarle nada al zombi. Se averigua quién es su padre y se termina el padre, para que `systemd` adopte al zombi y retire su ficha:

```bash
ps -o pid,ppid,stat,cmd -p <PID del zombi>    # el PPID es el padre
kill <PPID>                                    # terminar al padre
ps -o pid,ppid,stat,cmd -p <PID del zombi>    # ya no está
```

## 4. Taller 2 · A. Recados (señales)

Una señal es un recado numerado que se le entrega a un plato. En Windows no hay señales: lo más parecido a TERM es pedir que cierre la ventana, y lo más parecido a KILL es `Stop-Process`.

| Sistema | Comando | ¿Qué hace? |
|---|---|---|
| Linux | `kill -l` | Lista las señales numeradas (1) SIGHUP, 2) SIGINT, 3) SIGQUIT...). |
| Linux | `kill -l 1 2 9 15 18 19 20` | Traduce números a nombres: HUP INT KILL TERM CONT STOP TSTP. |
| Linux | `kill PID` | Manda TERM (15) por defecto: «termina, por favor». |
| Linux | `kill -HUP PID` | Manda HUP (1): «se cortó tu terminal»; un demonio relee su configuración. |
| Linux | `kill -9 PID` | Manda KILL: no se puede atrapar ni ignorar. |
| Linux | `trap 'órdenes' SEÑAL` | Manejador: qué hacer si llega ese recado (KILL y STOP no pasan por la receta). |
| Linux | `echo $?` | Código de salida del último comando (128 + N si lo mató la señal N). |
| Windows | `$n.CloseMainWindow()` | Pide que cierre: el programa decide (puede preguntar si guardar). |
| Windows | `Stop-Process -Id ID` | Termina al instante, sin avisar (como KILL). |
| Windows | `try { ... } finally { ... }` | Limpia al pulsar Ctrl+C; no corre si se usa `Stop-Process`. |

Plato de prueba: `cocina.sh` (se crea con `nano cocina.sh` y se le da permiso con `chmod +x cocina.sh`):

```bash
#!/bin/bash
# cocina.sh · Taller 2 · un plato que cocina en una olla temporal
tmp=$(mktemp /tmp/olla.XXXX)

limpiar() {
    echo "[$$] recado $1: limpio $tmp y termino"
    rm -f "$tmp"
    exit 0
}

trap 'limpiar TERM' TERM
trap 'limpiar INT' INT
trap 'echo "[$$] recado HUP: releo la receta y sigo"' HUP

echo "[$$] cocinando en $tmp"
while true; do date >> "$tmp"; sleep 1; done
```

Linux:

```bash
# A2 · Un plato que atrapa recados
./cocina.sh &
kill -HUP %1          # «releo la receta y sigo»; jobs dice que sigue ejecutándose
jobs
kill %1               # TERM: «limpio ... y termino»
ls /tmp/olla.*        # No existe el fichero: la olla se borró

# A3 · Un recado que no se atrapa
./cocina.sh &
kill -9 %1            # «Killed»: no sale el mensaje del trap
ls /tmp/olla.*        # queda la olla: basura
rm -f /tmp/olla.*

# A4 · Ctrl+C
./cocina.sh           # esperar 2 s y pulsar Ctrl+C
echo $?               # 0 (lo puso exit 0 en limpiar)
ls /tmp/olla.*        # no queda olla
```

Windows:

```powershell
# W1 · Pedir que termine frente a terminar ya
$n = Start-Process notepad -PassThru
$n.CloseMainWindow()                         # el Bloc de notas decide (pregunta si guardar)
$n = Start-Process notepad -PassThru
Stop-Process -Id $n.Id                       # se cierra al instante, sin preguntar

# W2 · Limpiar si pulsan Ctrl+C
$PID
try { while ($true) { Get-Date | Out-File -Append "$env:TEMP\olla.txt"; Start-Sleep 1 } }
finally { Remove-Item "$env:TEMP\olla.txt" -ErrorAction SilentlyContinue; 'limpié la olla' }
Test-Path "$env:TEMP\olla.txt"               # False

# W3 · Terminar sin limpieza: relanzar el bucle y, desde otra ventana,
#       Stop-Process -Id <PID de la primera ventana>; luego Test-Path: True
```

Concepto: tras `kill -9` el shell anota 137 = 128 + 9. `bash` ejecuta el `trap` cuando termina el comando que está corriendo (aquí `sleep 1`), por eso el mensaje puede tardar hasta un segundo.

## 5. Taller 2 · B. Relojes

| Sistema | Comando | ¿Qué hace? |
|---|---|---|
| Linux | `timeout 3 sleep 10` | Corta el comando a los 3 s con TERM y devuelve el código **124** (se acabó el tiempo). |
| Linux | `timeout -s KILL 3 sleep 10` | Lo corta con KILL: código **137** (128 + 9). |
| Linux | `systemd-run --user --unit=taller6-hola --on-active=60 /usr/bin/touch "$HOME/hola_timer"` | Crea al vuelo un timer de usuario (sin sudo) que corre un comando a los 60 s. |
| Linux | `systemctl --user list-timers --no-pager` | Lista los timers del usuario con `NEXT` y `LEFT`. |
| Linux | `journalctl --user -u taller6-hola --no-pager` | Bitácora del servicio del timer (*Finished taller6-hola.service*). |
| Linux | `systemctl list-timers --no-pager` | Agenda del sistema (dnf-makecache, logrotate, systemd-tmpfiles-clean...). |
| Linux | `systemctl cat dnf-makecache.timer` | Muestra la unidad: `OnBootSec=`, `OnUnitInactiveSec=`. |
| Linux | `crontab -l` | Agenda clásica del usuario («no crontab for usuario»). |
| Linux | `ls /etc/cron.d` | Tareas del sistema (`0hourly`). |
| Windows | `Start-Job { Start-Sleep 10 }` | Lanza un trabajo en segundo plano. |
| Windows | `Wait-Job $j -Timeout 3` | Espera hasta 3 s y devuelve sin nada si no terminó (estado `Running`). |
| Windows | `Stop-Job $j` · `Remove-Job $j` | Detiene (`Stopped`) y elimina el trabajo. |
| Windows | `Get-ScheduledTask` | Tareas programadas; `Ready` = habilitada y esperando su hora. |
| Windows | `Get-ScheduledTaskInfo` | Última y próxima ejecución de una tarea. |

Linux:

```bash
timeout 3 sleep 10; echo "código: $?"          # 124
timeout -s KILL 3 sleep 10; echo "código: $?"  # 137

systemd-run --user --unit=taller6-hola --on-active=60 /usr/bin/touch "$HOME/hola_timer"
systemctl --user list-timers --no-pager        # LEFT de unos 58 s
# Pasado el minuto:
ls -l ~/hola_timer
journalctl --user -u taller6-hola --no-pager | tail -3

systemctl list-timers --no-pager
systemctl cat dnf-makecache.timer
crontab -l
ls /etc/cron.d
```

Windows:

```powershell
$j = Start-Job { Start-Sleep 10 }
Wait-Job $j -Timeout 3; $j.State               # sigue en Running
Stop-Job $j; $j.State; Remove-Job $j           # Stopped

(Get-ScheduledTask | Where-Object State -eq 'Ready').Count
Get-ScheduledTask | Where-Object State -eq 'Ready' | Select-Object -First 5 | Get-ScheduledTaskInfo |
  Select-Object TaskName, LastRunTime, NextRunTime

# W6 · Crear una tarea (laptop o muestra: en el laboratorio puede dar «Access is denied»)
$a = New-ScheduledTaskAction -Execute 'cmd.exe' -Argument '/c echo hola > %TEMP%\hola_tarea.txt'
$t = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1)
Register-ScheduledTask -TaskName 'Taller6-Hola' -Action $a -Trigger $t
# un minuto después:
Get-Content $env:TEMP\hola_tarea.txt
Unregister-ScheduledTask -TaskName 'Taller6-Hola' -Confirm:$false
```

Timer frente a cron: `cron` lee líneas minuto hora día mes día-de-semana orden, y si el equipo estaba apagado a esa hora la tarea se pierde. Un timer de systemd puede decir `Persistent=true` (recupera lo perdido al encender), deja todo en el journal y puede depender de otras unidades. En AlmaLinux conviven; lo nativo son los timers. El timer de usuario necesita iniciar sesión con su usuario, no con `su`.

## 6. Taller 2 · C. Platos de la casa

Un demonio (servicio) no tiene terminal (TT «?»), lo arrancó `systemd` al abrir el local y `systemd` lo vigila. En Windows el gerente de los servicios es `services.exe` y los servicios corren en la sesión 0, aislada y sin escritorio.

| Sistema | Comando | ¿Qué hace? |
|---|---|---|
| Linux | `systemctl status sshd --no-pager` | `Active`, `Main PID`, `Tasks` y el CGroup con el árbol del servicio. |
| Linux | `ps -o pid,ppid,user,tty,stat,comm -C sshd,crond,chronyd,systemd-journald` | Padre (PPID 1) y terminal (`?`) de los demonios; STAT `Ss` o `S`. |
| Linux | `systemctl list-units --type=service --state=running --no-pager --no-legend` | Servicios en marcha (unos 20 a 40; con `wc -l` se cuentan). |
| Linux | `systemctl --failed --no-pager` | Servicios que fallaron («0 loaded units listed» es lo normal). |
| Linux | `journalctl -u crond -n 5 --no-pager` | Últimas 5 líneas de la bitácora de `crond`. |
| Windows | `Get-Service` | Servicios del equipo y su estado. |
| Windows | `Win32_Service -Filter "Name='Spooler'"` | `State`, `StartMode`, `ProcessId`, `StartName` de un servicio. |
| Windows | `Get-Process -Id <ProcessId>` | Proceso del servicio y su `SessionId` (0 para los servicios). |
| Windows | `Win32_Process` (`ParentProcessId`) | Su padre es `services`. |
| Windows | `tasklist /svc /fi "PID eq N"` | Servicios que aloja un `svchost.exe`. |

Linux:

```bash
systemctl status sshd --no-pager | head -12
ps -o pid,ppid,user,tty,stat,comm -C sshd,crond,chronyd,systemd-journald
systemctl list-units --type=service --state=running --no-pager --no-legend | wc -l
systemctl --failed --no-pager
journalctl -u crond -n 5 --no-pager

# Opcional: hijos de systemd y tareas del administrador
ps -eo pid,ppid,tty,comm | grep -E '^ *[0-9]+ +1 '
ps -eo pid,ppid,comm | grep '\['
```

Windows:

```powershell
Get-Service | Group-Object Status | Select-Object Count, Name

$s = Get-CimInstance Win32_Service -Filter "Name='Spooler'"; $s | Select-Object Name, State, StartMode, ProcessId, StartName
Get-Process -Id $s.ProcessId | Select-Object Id, ProcessName, SessionId
$pp = (Get-CimInstance Win32_Process -Filter "ProcessId=$($s.ProcessId)").ParentProcessId; Get-Process -Id $pp

Get-CimInstance Win32_Service -Filter "State='Running'" | Group-Object ProcessId | Sort-Object Count -Descending |
  Select-Object -First 3 Count, Name
tasklist /svc /fi "PID eq <Name del primero>"
```

| Linux (AlmaLinux) | Windows |
|---|---|
| `systemd` (PID 1), el primer plato y gerente | `services.exe` (administrador de servicios) |
| `sshd`, `crond`, `chronyd`, `firewalld`, `NetworkManager`, `systemd-journald` | `svchost.exe` (aloja varios servicios), `spoolsv.exe`, `lsass.exe`, `MsMpEng.exe` |
| `[kthreadd]` (PID 2), `[kworker/...]`, `[ksoftirqd/N]`, `[kswapd0]` (tareas del administrador, modo núcleo) | Dentro del proceso `System` (PID 4) |

## 7. Taller 2 · D. Deber 6 (radiografía de procesos)

Cada integrante completa su script en su sistema, dentro de la carpeta `semana06/` del repositorio de la pareja, y hace su propio commit. Las secciones 1 y 5 se hacen en el taller; el resto, en casa.

```bash
cd <repositorio>; git pull; mkdir -p semana06
cp ~/Descargas/radiografia_procesos_base.sh semana06/radiografia_procesos.sh; chmod +x semana06/*.sh
./radiografia_procesos.sh -m muestras_ps_linux.txt
git add semana06/radiografia_procesos.sh semana06/radiografia_*.txt
git commit -m "Semana 6: radiografía de procesos (Linux), secciones 1 y 5"; git push
```

```powershell
cd <repositorio>; git pull; New-Item -ItemType Directory -Force semana06
Copy-Item $HOME\Downloads\radiografia_procesos_base.ps1 semana06\radiografia_procesos.ps1
.\radiografia_procesos.ps1 -Muestra .\muestras_procesos_windows.csv
```

| Sección | Qué revisa (Linux · Windows) | Regla |
|---|---|---|
| 1 · Tablero por estado | Platos por letra de estado · procesos, hilos y los que no responden | Informativa (OK) |
| 2 · Por dueño | Procesos por usuario | Informativa |
| 3 · Los que más consumen | 5 por %CPU y 5 por %MEM · 5 por CPU (s) y 5 por memoria (MB) | Informativa |
| 4 · Zombis y su padre | Zombis con su padre · huérfanos y los que no responden | ALERTA si llegan al umbral (`-u` / `-Umbral`, 1 por defecto) |
| 5 · Platos de la casa | Servicios en marcha y fallidos | ALERTA si hay algún fallido |
| 6 · Agenda | Timers de systemd y crontab · tareas programadas | Informativa |
| 7 · Veredicto | OK/ALERTA por sección | Código 0 si no hay ALERTA; 1 si hay alguna |

Resultados esperados con las muestras: Linux, 36 platos (S 28, I 3, Z 2, R 2, T 1); Windows, 30 procesos, 717 hilos y 1 que no responde. Si Windows bloquea el script, una sola vez: `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`.

## 8. Conceptos clave

Los recados más usados (números de Linux x86-64). Solo KILL y STOP no se pueden atrapar:

| N.º | Señal | Qué dice | Quién lo manda | Si la receta no dice nada | ¿Se atrapa? |
|---|---|---|---|---|---|
| 1 | HUP | «Se cortó tu terminal»; en un demonio, «relee la configuración» | El núcleo, o `kill -HUP` / `systemctl reload` | Termina | Sí |
| 2 | INT | «El usuario pide interrumpir» (Ctrl+C) | El núcleo | Termina | Sí |
| 8 | FPE | Error aritmético | El núcleo | Termina (+ core) | Sí |
| 9 | KILL | «Fuera, ya» | Otro plato, o el OOM killer | Termina | **No** |
| 11 | SEGV | Memoria que no es tuya | El núcleo | Termina (+ core) | Sí |
| 14 | ALRM | Sonó tu reloj | El núcleo | Termina | Sí |
| 15 | TERM | «Termina, por favor»: deja limpiar | `kill` (por defecto), `systemctl stop` | Termina | Sí |
| 17 | CHLD | Uno de tus hijos terminó | El núcleo, al padre | Se ignora | Sí |
| 18 | CONT | «Sigue» | `fg`, `bg` | Continúa | Sí |
| 19 | STOP | «Apártate» | Otro plato | Se detiene | **No** |
| 20 | TSTP | «Pausa» (Ctrl+Z) | El núcleo | Se detiene | Sí |

Código de salida cuando un plato termina por una señal:

```math
\text{código} = 128 + N
```

Ejemplos: 137 = 128 + 9 (KILL), 143 = 128 + 15 (TERM), 139 = 128 + 11 (SEGV). `timeout` devuelve 124 cuando se vence el tiempo y manda TERM.

Reparto del cocinero con `nice` (peso 1024 para `nice` 0 y 110 para `nice` 10):

```math
\text{parte} = \frac{\text{peso}}{\text{suma de pesos}}, \qquad \frac{1024}{1024 + 110} \approx 0{,}90, \quad \frac{110}{1134} \approx 0{,}10
```

| Estado en `ps` | Significado |
|---|---|
| `S` | Bloqueado: espera algo que no es el cocinero (reloj, E/S, hijo). `WCHAN` dice en qué función del núcleo. |
| `R` | Listo o en ejecución: tiene todo y solo le falta cocinero (o lo está usando). |
| `T` | Apartado (Ctrl+Z): nadie lo cocina hasta que lo retomen con `bg` o `fg`. Estado extra de Linux. |
| `Z` | Zombi: terminó, pero su padre no ha retirado su ficha con `wait`. No usa CPU y `kill -9` no le hace nada. |
| `Ss` / `l` | `s` = líder de sesión; `l` = tiene varios hilos. |

| Concepto | Idea en una línea |
|---|---|
| Tabla de procesos | El núcleo guarda una ficha (PCB) por proceso; `ps` lee ese tablero, no «mira la CPU». |
| `/proc` | Ventana a la ficha: no está en el disco, el núcleo arma el texto al leerlo. `$$` = shell, `$!` = último hijo en segundo plano. |
| Huérfano | Si el padre termina antes, en Linux lo adopta el PID 1 (`systemd`); en Windows nadie lo adopta. |
| Variables de entorno | El hijo recibe una copia de las exportadas; lo que cambie no afecta al padre. |
| Privilegio | Ceder prioridad (`renice` hacia arriba) se puede; pedir más, o mandar un recado a un plato ajeno, pide administrador. |
| Demonio / servicio | Plato de la casa: sin terminal (TT `?` · sesión 0), lo arranca y vigila el gerente (`systemd` · `services.exe`). |
| Timer frente a cron | El timer puede recuperar lo perdido (`Persistent=true`), deja todo en el journal y depende de otras unidades. |

## 9. Preparar la VM, errores frecuentes y limpieza

El script común del curso deja la VM lista y termina con una verificación (se puede ejecutar varias veces). Inicien sesión directamente en la consola o por SSH con su usuario, no con `su`: el timer de usuario del Taller 2 lo necesita.

```bash
chmod +x preparar_vm_alma.sh
sudo ./preparar_vm_alma.sh 6
```

Si falta alguna herramienta por separado (`pstree` viene en `psmisc`, `crontab` en `cronie`):

```bash
sudo dnf install -y psmisc cronie
```

| Error | Qué pasa | Qué hacer |
|---|---|---|
| `pstree: command not found` | Falta el paquete `psmisc` | `sudo ./preparar_vm_alma.sh 6` (o `sudo dnf install psmisc`) |
| `ps --ppid` no muestra el zombi | No esperaron los 2 s, o ya pasaron los 120 s | Repetir B4 y esperar 3 s antes del `ps` |
| El `sleep` de B3 no se pausa con Ctrl+Z | Lo lanzaron con `&` | Lanzarlo sin `&`, en primer plano |
| Los dos `yes` de C1 salen con ≈ 100 % | No usaron `taskset -c 0` | `pkill -x yes` y repetir C1 con `taskset` |
| `renice -n 0` funcionó | Están como root o con sudo | Salir con `exit`: el taller es sin sudo |
| Tras KILL, `ls` dice que no hay olla | Usaron `kill` (TERM) en vez de `kill -9` | Repetir A3 con `-9` |
| El mensaje del `trap` tarda | Bash espera que termine el `sleep 1` | Es normal: esperar un segundo |
| *Failed to connect to bus* (B2) | Entraron con `su`: no hay gestor de usuario | Cerrar y entrar con su usuario en la consola o por `ssh usuario@localhost` |
| `journalctl --user`: *No journal files were found* | El journal de usuario no es persistente | Basta con `ls -l ~/hola_timer` |
| `crontab: command not found` | Falta `cronie` | `sudo ./preparar_vm_alma.sh 6` |
| W4: *requires elevated user rights* | Es lo esperado sin administrador | Usar la sección W4 de la muestra |
| W6 (T1): no aparece `PING.EXE` | La ventana de ping se cerró o tardó | Repetir el `Start-Process` y esperar 3 s |
| W6 (T2): *Access is denied* | Directiva del laboratorio | Usar `muestras_tareas_windows.txt` |
| *La ejecución de scripts está deshabilitada* | Directiva de ejecución de PowerShell | `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` |
| El Bloc de notas no pregunta al cerrar | Windows 11 guarda la sesión de las pestañas | Anotar lo que hizo: igual decidió el programa |

Limpieza al terminar:

```bash
pkill -x yes; pkill -x sleep
systemctl --user stop 'taller6-*'; rm -f /tmp/olla.* ~/hola_timer
```

```powershell
Stop-Process -Name PING -ErrorAction SilentlyContinue
Unregister-ScheduledTask -TaskName 'Taller6-Hola' -Confirm:$false   # si la crearon
Remove-Item $env:TEMP\hola_tarea.txt
```

## 10. Scripts de esta semana

| Sistema | Script | Genera | Cómo ejecutarlo |
|---|---|---|---|
| Linux · Taller 2 | `semana06_linux.sh` | `resultados_taller2_s6.txt` | En Bash: `chmod +x semana06_linux.sh` y luego `./semana06_linux.sh` |
| Windows · Taller 1 | `semana06_windows.ps1` | Salida en consola (W1 a W8) | En PowerShell: `.\semana06_windows.ps1` |
| Linux · Deber 6 | `radiografia_procesos.sh` | `radiografia_<equipo>_<fecha>.txt` | `./radiografia_procesos.sh` (equipo real) o con muestra: `./radiografia_procesos.sh -m muestras_ps_linux.txt` |
| Windows · Deber 6 | `radiografia_procesos.ps1` | `radiografia_<equipo>_<fecha>.txt` | `.\radiografia_procesos.ps1` o con muestra: `.\radiografia_procesos.ps1 -Muestra .\muestras_procesos_windows.csv` |

`semana06_linux.sh` acepta `--sin-git` para generar el reporte sin subirlo a GitHub. Los scripts del Deber 6 aceptan el umbral de la regla de ALERTA de la sección 4: `-u` en Linux y `-Umbral` en Windows (1 por defecto). Terminan con código 0 si ninguna sección da ALERTA y 1 si hay alguna.

Si Windows bloquea la ejecución de scripts, usar antes, en la misma ventana:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```
