#!/usr/bin/env bash
# ==============================================================================
# semana7_t1.sh - Taller 1, Semana 7: El jefe de cocina en accion
# Asignatura: Sistemas Operativos (EPN) - Docente: Ruben Rumipamba
# Rol:        Integrante 1 - Linux (partes A, B y reto; sin sudo)
# Autores:    Angelie Cushicagua - Erick Salazar
# Fecha:      2026-12-15
# Uso de IA:  Se uso Claude (Anthropic) para estructurar el script en funciones,
#             calcular los valores derivados. Los comandos fueron ejecutados y
#             comprobados por los autores en su VM AlmaLinux.
#
# Que hace: mide cuantos cocineros (CPU) hay, la carga, los cambios de contexto
#           voluntarios e involuntarios, el reparto del core entre varios platos
#           (yes), la duracion de un turno y el reto (nproc + 1 platos).
#           Guarda la evidencia en un reporte .txt y lo sube a GitHub.
# Uso:      ./semana7_t1.sh            genera el reporte y sube a GitHub
#           ./semana7_t1.sh --sin-git  solo genera el reporte
# Duracion: unos 45 segundos. Los platos "yes" se detienen solos al terminar.
# ==============================================================================
set -u
export LC_ALL=C          # numeros con punto decimal (top en español usa coma)

# ------------------------------ 1. DATOS --------------------------------------
INTEGRANTES="Angelie Cushicagua - Erick Salazar"
TITULO="SEMANA 7 · TALLER 1 · EL JEFE DE COCINA EN ACCION (LINUX)"
REPORTE="salida_t1_s7_linux.txt"
MENSAJE_COMMIT="Semana 7: taller 1 el jefe de cocina (Linux)"
ARCHIVOS_GIT="salida_t1_s7_linux.txt semana7_t1.sh"

# ------------------------- 2. AYUDAS (no tocar) -------------------------------
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$DIR" || exit 1
LOG="$DIR/$REPORTE"
SIN_GIT=0; [ "${1:-}" = "--sin-git" ] && SIN_GIT=1
RC=0

titulo() { printf '\n---------- %s ----------\n' "$1" >> "$LOG"; }
nota()   { echo "$*" >> "$LOG"; }

# correr "cmd": ejecuta, guarda "$ cmd" y su salida; si el programa no existe, avisa.
correr() {
    local prog="${1%% *}"
    if ! command -v "$prog" >/dev/null 2>&1; then
        nota "[AVISO] '$prog' no esta instalado."; RC=127; return
    fi
    { echo "\$ $1"; eval "$1" 2>&1; RC=$?; echo; } >> "$LOG"
}

# Al salir (o con Ctrl+C) no deja platos corriendo
limpiar_todo() { pkill -x yes 2>/dev/null; kill "${S:-0}" 2>/dev/null; }
trap limpiar_todo EXIT

subir_a_git() {
    [ "$SIN_GIT" -eq 1 ] && { echo "Modo --sin-git: no se sube nada."; return; }
    command -v git >/dev/null 2>&1 || { echo "[AVISO] Git no esta instalado."; return; }
    git rev-parse --is-inside-work-tree >/dev/null 2>&1 \
        || { echo "[AVISO] Esta carpeta no es un repositorio Git."; return; }
    # shellcheck disable=SC2086
    git add $ARCHIVOS_GIT
    git diff --cached --quiet && { echo "No hay cambios nuevos que subir."; return; }
    git commit -m "$MENSAJE_COMMIT"
    git push && echo "Subido a GitHub." || echo "[AVISO] El push fallo: revise conexion o credenciales."
}

# Valores derivados (awk)
col_top()  { awk '{ print $9 }'; }                                  # %CPU de lineas de top
promedio() { awk '{ s += $1; n++ } END { if (n) printf "%.1f", s / n; else print "n/d" }'; }

# --------------------------- 3. EL TALLER -------------------------------------

# --- Parte A · Observar los turnos --------------------------------------------
parte_A() {
    titulo "A1. CUANTOS COCINEROS Y CUANTA CARGA"
    correr "nproc"
    correr "lscpu | grep -E '^CPU\(s\)|per core|per socket'"
    correr "cat /proc/loadavg"
    local n carga
    n=$(nproc); carga=$(cut -d' ' -f1 /proc/loadavg)
    nota "nproc = $n ; carga de 1 min = $carga"
    awk -v c="$carga" -v n="$n" 'BEGIN { print (c > n) ? "-> la carga supera a los cocineros: hay fila" : "-> la carga no supera a los cocineros: sin fila" }' >> "$LOG"
    [ "$n" -lt 2 ] && nota "[AVISO] La VM tiene 1 CPU: asigne 2 o mas en VirtualBox."

    titulo "A2. EL TURNO EN VIVO (vmstat)"
    if command -v vmstat >/dev/null 2>&1; then
        local salida; salida=$(vmstat 1 5 2>&1)
        { echo '$ vmstat 1 5'; echo "$salida"; echo; } >> "$LOG"
        # promedio de cs sin la 1.a linea (esa es el promedio desde el arranque)
        local cs; cs=$(echo "$salida" | awk 'NR==2 { for (i=1;i<=NF;i++) if ($i=="cs") c=i }
                                              NR>3 && c { print $c }' | promedio)
        nota "-> cs tipico (lineas 2 a 5) = $cs cambios de contexto por segundo"
    else
        nota "[AVISO] 'vmstat' no esta instalado."
    fi

    titulo "A3. CEDER O QUE TE LO QUITEN (voluntarios / involuntarios)"
    sleep 60 & S=$!
    yes > /dev/null & Y=$!
    sleep 5
    nota "\$ grep ctxt /proc/$S/status /proc/$Y/status   (sleep = $S ; yes = $Y)"
    grep ctxt "/proc/$S/status" "/proc/$Y/status" >> "$LOG" 2>&1
    local sv sn yv yn
    sv=$(awk '/^voluntary/{print $2}'    "/proc/$S/status"); sn=$(awk '/^nonvoluntary/{print $2}' "/proc/$S/status")
    yv=$(awk '/^voluntary/{print $2}'    "/proc/$Y/status"); yn=$(awk '/^nonvoluntary/{print $2}' "/proc/$Y/status")
    nota "-> sleep: voluntarios $sv / involuntarios $sn"
    nota "-> yes:   voluntarios $yv / involuntarios $yn"
    kill "$Y" "$S" 2>/dev/null; wait "$Y" "$S" 2>/dev/null
}

# --- Parte B · Mas platos que cocineros ---------------------------------------
parte_B() {
    titulo "B1. UN PLATO SOLO EN UN COCINERO (taskset -c 0)"
    taskset -c 0 yes > /dev/null &
    sleep 2
    correr "ps -o pid,psr,pcpu,comm -C yes"
    nota "-> PSR 0 = el cocinero 0; %CPU cerca de 100"

    titulo "B2. TRES PLATOS EN UN COCINERO"
    taskset -c 0 yes > /dev/null &
    taskset -c 0 yes > /dev/null &
    local top3
    top3=$(top -b -n 2 -d 3 | grep -w yes | tail -3)
    { echo "\$ top -b -n 2 -d 3 | grep -w yes | tail -3"; echo "$top3"; echo; } >> "$LOG"
    PROMEDIO_TOP=$(echo "$top3" | col_top | promedio)
    nota "-> %CPU de los tres yes: $(echo "$top3" | col_top | tr '\n' ' ')(promedio $PROMEDIO_TOP; esperado ~33)"

    titulo "B3. CUANTO DURA UN TURNO"
    local P a b rate
    P=$(pgrep -n yes)
    a=$(awk '/^nonvol/{print $2}' "/proc/$P/status"); sleep 5
    b=$(awk '/^nonvol/{print $2}' "/proc/$P/status")
    rate=$(( (b - a) / 5 ))
    nota "\$ involuntarios por segundo del yes $P: ($b - $a) / 5 = $rate"
    correr "vmstat 1 3"
    awk -v f="$PROMEDIO_TOP" -v r="$rate" 'BEGIN {
        if (r > 0) printf "-> turno = (fraccion de cocinero) / (involuntarios por s) = (%.3f) / %d = %.1f ms\n", f/100, r, (f/100)/r*1000
        else print "-> sin involuntarios medidos: no se puede estimar el turno" }' >> "$LOG"
    pkill -x yes; sleep 1
}

# --- Reto · P = nproc + 1 platos, sin afinidad --------------------------------
reto() {
    titulo "RETO: QUE PARTE DEL COCINERO LE TOCA A CADA UNO"
    local n p
    n=$(nproc); p=$(( n + 1 ))
    awk -v n="$n" -v p="$p" 'BEGIN { printf "Prediccion: P = %d platos, C = %d cocineros -> cada yes = %.1f %% ; suma = %d %% ; r en vmstat ~ %d\n", p, n, n*100/p, n*100, p }' >> "$LOG"
    for _ in $(seq "$p"); do yes > /dev/null & done
    local lineas
    lineas=$(top -b -n 2 -d 3 | grep -w yes | tail -"$p")
    { echo "\$ top -b -n 2 -d 3 | grep -w yes | tail -$p"; echo "$lineas"; echo; } >> "$LOG"
    correr "vmstat 1 3"
    nota "Medido: %CPU de cada yes = $(echo "$lineas" | col_top | tr '\n' ' ')"
    nota "Suma medida = $(echo "$lineas" | col_top | awk '{ s += $1 } END { printf "%.0f", s }') %  (debe ser ~ nproc x 100 = $((n * 100)) %)"
    nota "Por que: los $p platos se reparten los $n cocineros en partes iguales; la suma no puede pasar de nproc x 100 %."
    pkill -x yes
}

# ------------------------ 4. PROGRAMA PRINCIPAL -------------------------------
command -v top >/dev/null 2>&1 && command -v taskset >/dev/null 2>&1 \
    || { echo "[ERROR] Faltan 'top' o 'taskset'. Ejecute: sudo ./preparar_vm_alma.sh 7"; exit 1; }

{
    echo "================================================="
    echo "  $TITULO"
    echo "================================================="
    echo "Integrantes: $INTEGRANTES"
    echo "Fecha y hora: $(date '+%Y-%m-%d %H:%M:%S')"
    echo "Equipo: $(hostname)   Usuario: $(whoami)"
} > "$LOG"
[ "$(id -u)" -eq 0 ] && nota "[AVISO] Ejecutando como root: la guia pide su usuario normal."

echo "Midiendo (unos 45 s)..."
parte_A
parte_B
reto

echo "Listo. Reporte en: $LOG"
subir_a_git