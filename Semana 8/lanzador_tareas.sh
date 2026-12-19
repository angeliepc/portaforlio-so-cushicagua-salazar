#!/usr/bin/env bash
# =============================================================================
#  lanzador_tareas_base.sh · Deber 8 · Sistemas Operativos · EPN
# -----------------------------------------------------------------------------
#  Lanza cada orden de una lista como un proceso hijo, las deja correr a la vez,
#  espera a cada una, anota su código de salida y su duración, e imprime un
#  veredicto.  Código de salida: 0 si todas terminaron con 0; 1 si alguna falló;
#  2 si hay un error de uso.
#  Uso:  ./lanzador_tareas_base.sh tareas_linux.txt
#  Integrantes: <apellido1> · <apellido2>
# =============================================================================

ARCHIVO="${1:-}"

# ---------------------------------------------------------------- 1 · leer la lista
echo "== 1 · Lista de tareas =="
if [ -z "$ARCHIVO" ] || [ ! -r "$ARCHIVO" ]; then
    echo "Uso: $0 <archivo de tareas>" >&2
    exit 2
fi
TAREAS=()
# Se lee línea por línea; «|| [ -n "$linea" ]» recupera la última línea si no
# termina en salto de línea.  Se quita el \r (archivos con formato Windows) y
# los espacios del inicio y del final antes de decidir si se descarta.
while IFS= read -r linea || [ -n "$linea" ]; do
    linea="${linea%$'\r'}"
    linea="${linea#"${linea%%[![:space:]]*}"}"   # recorta espacios iniciales
    linea="${linea%"${linea##*[![:space:]]}"}"   # recorta espacios finales
    case "$linea" in ''|\#*) continue ;; esac
    TAREAS+=("$linea")
done < "$ARCHIVO"

echo "Tareas leídas: ${#TAREAS[@]}"
[ "${#TAREAS[@]}" -eq 0 ] && { echo "La lista está vacía."; exit 2; }

# ------------------------------------------------- 2 · lanzar cada tarea (fork + exec)
echo
echo "== 2 · Lanzamiento (el shell hace fork + exec por cada una) =="
PIDS=()
INICIO=()
declare -A INDICE        # INDICE[PID]=i  (para saber a qué tarea pertenece cada PID)
for i in "${!TAREAS[@]}"; do
    bash -c "${TAREAS[$i]}" &
    PIDS[$i]=$!
    INICIO[$i]=$(date +%s.%N)
    INDICE[${PIDS[$i]}]=$i
    echo "[$((i + 1))] PID ${PIDS[$i]} PPID $$ ${TAREAS[$i]}"
done

# ------------------------- 3 · esperar a cada una en el orden en que terminan (wait = retirar la ficha)
echo
echo "== 3 · Espera y códigos de salida =="
CODIGOS=()
DURACION=()
for ((n = 0; n < ${#TAREAS[@]}; n++)); do
    wait -n -p TERMINO          # espera al PRÓXIMO hijo que termine; su PID queda en TERMINO
    codigo=$?                   # y su código de salida en $?
    fin=$(date +%s.%N)
    i="${INDICE[$TERMINO]}"
    CODIGOS[$i]=$codigo
    DURACION[$i]=$(awk -v a="${INICIO[$i]}" -v b="$fin" 'BEGIN { printf "%.1f", b - a }')
    echo "[$((i + 1))] PID $TERMINO terminó con código $codigo"
done

# ------------------------------------------------------------- 4 · tabla y veredicto
echo
echo "== 4 · Resumen =="
printf '%-3s %-8s %-7s %-10s %s\n' "N" "PID" "CÓDIGO" "DURACIÓN" "TAREA"
FALLAS=0
for i in "${!TAREAS[@]}"; do
    printf '%-3s %-8s %-7s %-10s %s\n' \
        "$((i + 1))" "${PIDS[$i]}" "${CODIGOS[$i]}" "${DURACION[$i]} s" "${TAREAS[$i]}"
    [ "${CODIGOS[$i]}" -ne 0 ] && FALLAS=$((FALLAS + 1))
done

echo
if [ "$FALLAS" -eq 0 ]; then
    echo "VEREDICTO: OK · las ${#TAREAS[@]} tareas terminaron con código 0"
    exit 0
else
    echo "VEREDICTO: FALLA · $FALLAS de ${#TAREAS[@]} tareas terminaron con código distinto de 0"
    exit 1
fi
