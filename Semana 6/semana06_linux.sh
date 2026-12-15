#!/usr/bin/env bash
# ==============================================================================
# semana06_linux.sh - Taller 2, Semana 6: Recados, relojes y platos de la casa
# Asignatura: Sistemas Operativos (EPN) - Docente: Ruben Rumipamba
# Autores:    Angelie Cushicagua - Erick Salazar
# Fecha:      2026-12-15
# Uso de IA:  Se uso Claude (Anthropic) para ordenar el script base en funciones,
#             agregar comentarios y avisos de error. Los comandos y los resultados
#             fueron revisados y ejecutados por los autores.
#
# Que hace: ejecuta los pasos de Linux de la guia (A1-A4, B1-B3, C1-C3 y el reto)
#           y guarda la evidencia en un reporte .txt que sube a GitHub.
# PLANTILLA DE TALLER (Linux): ejemplo ya llenado con la Semana 6 · Taller 2.
# Uso:    ./semana06_linux.sh            genera el reporte y lo sube a GitHub
#         ./semana06_linux.sh --sin-git  solo genera el reporte
#
# PARA UNA PRACTICA NUEVA: copie este archivo, cambie la seccion 1 (DATOS) y
# reemplace las funciones de la seccion 3 (EL TALLER). La seccion 2 no se toca.
# ==============================================================================
set -u

# ------------------------------ 1. DATOS --------------------------------------
INTEGRANTES="Angelie Cushicagua - Erick Salazar"
TITULO="SEMANA 6 · TALLER 2 · RECADOS, RELOJES Y PLATOS DE LA CASA"
REPORTE="salidas_taller2_s6.txt"            # archivo con la evidencia
MENSAJE_COMMIT="Semana 6: taller 2 (Linux)"
ARCHIVOS_GIT="salidas_taller2_s6.txt semana06_linux.sh"

# ------------------------- 2. AYUDAS (no tocar) -------------------------------
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$DIR" || exit 1
LOG="$DIR/$REPORTE"
SIN_GIT=0; [ "${1:-}" = "--sin-git" ] && SIN_GIT=1
RC=0

# Hay systemd? (muchos pasos lo necesitan)
SYSTEMD=0
command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ] && SYSTEMD=1

# titulo "texto"  -> abre una seccion en el reporte
titulo() { printf '\n---------- %s ----------\n' "$1" >> "$LOG"; }

# nota "texto"    -> escribe una linea libre en el reporte
nota() { echo "$*" >> "$LOG"; }

# correr "cmd"    -> ejecuta, guarda "$ cmd" y su salida; deja el codigo en RC.
#                    Si el programa no existe, avisa y sigue.
correr() {
    local prog="${1%% *}"
    if ! command -v "$prog" >/dev/null 2>&1; then
        nota "[AVISO] '$prog' no esta instalado."; RC=127; return
    fi
    { echo "\$ $1"; eval "$1" 2>&1; RC=$?; echo; } >> "$LOG"
}

# necesita_systemd -> si no hay systemd avisa y devuelve error (para saltar el paso)
necesita_systemd() {
    [ "$SYSTEMD" -eq 1 ] && return 0
    nota "[AVISO] Se omite: no hay systemd."; return 1
}

# limpieza al salir (tambien con Ctrl+C)
limpiar_todo() { pkill -f "$DIR/cocina.sh" 2>/dev/null; rm -f /tmp/olla.*; }
trap limpiar_todo EXIT

# subir_a_git -> add, commit y push de ARCHIVOS_GIT (con avisos, sin abortar)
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

# --------------------------- 3. EL TALLER -------------------------------------

# Crea cocina.sh (el plato de la guia + el reto: avisa a la bitacora con logger)
crear_cocina() {
    cat > cocina.sh <<'COCINA'
#!/bin/bash
# cocina.sh · un plato que cocina en una olla temporal
tmp=$(mktemp /tmp/olla.XXXX)

limpiar() {
    echo "[$$] recado $1: limpio $tmp y termino"
    logger -t cocina "recibí $1, limpié $tmp"    # reto: constancia en la bitacora
    rm -f "$tmp"
    exit 0
}

trap 'limpiar TERM' TERM
trap 'limpiar INT'  INT
trap 'echo "[$$] recado HUP: releo la receta y sigo"' HUP

echo "[$$] cocinando en $tmp"
while true; do date >> "$tmp"; sleep 1; done
COCINA
    chmod +x cocina.sh
}

# Lanza cocina.sh en segundo plano, espera 1 s y deja el PID en $PLATO
lanzar_plato() { ./cocina.sh >> "$LOG" 2>&1 & PLATO=$!; sleep 1; }

parte_A_recados() {
    titulo "A1. LISTA DE RECADOS"
    correr "kill -l | head -4"
    correr "kill -l 1 2 9 15 18 19 20"

    titulo "A2. HUP Y TERM (el plato atrapa los recados)"
    lanzar_plato
    kill -HUP "$PLATO"; sleep 1.5
    kill -0 "$PLATO" 2>/dev/null && nota "-> tras HUP sigue vivo (PID $PLATO)"
    kill "$PLATO"; sleep 1.5                       # sin numero = TERM (15)
    correr "ls /tmp/olla.*"                        # esperado: no existe

    titulo "A3. KILL (no se puede atrapar)"
    lanzar_plato
    kill -9 "$PLATO"; wait "$PLATO" 2>/dev/null
    nota "-> codigo de salida: $? (128 + 9 = 137), sin mensaje del trap"
    correr "ls /tmp/olla.*"                        # esperado: queda la olla
    rm -f /tmp/olla.*

    titulo "A4. Ctrl+C (simulado con SIGINT a los 2 s)"
    timeout -s INT --preserve-status 2 ./cocina.sh >> "$LOG" 2>&1
    nota "-> echo \$? = $? (esperado 0)"
    correr "ls /tmp/olla.*"                        # esperado: no existe
}

parte_B_relojes() {
    titulo "B1. timeout"
    correr 'timeout 3 sleep 10; echo "código: $?"'             # esperado 124
    correr 'timeout -s KILL 3 sleep 10; echo "código: $?"'     # esperado 137

    titulo "B2. TIMER DE USUARIO (sin sudo)"
    TIMER_INICIO=0
    if necesita_systemd; then
        correr "systemd-run --user --unit=taller6-hola --on-active=60 /usr/bin/touch $HOME/hola_timer"
        if [ "$RC" -eq 0 ]; then TIMER_INICIO=$(date +%s)
        else nota "[AVISO] Fallo: entre con su usuario (no con su)."; fi
        correr "systemctl --user list-timers --no-pager"
    fi

    titulo "B3. AGENDA DEL SISTEMA"
    if necesita_systemd; then
        correr "systemctl list-timers --no-pager"
        correr "systemctl cat dnf-makecache.timer"
    fi
    correr "crontab -l"
    correr "ls /etc/cron.d"
}

parte_C_platos() {
    titulo "C1. UN SERVICIO POR DENTRO (sshd)"
    necesita_systemd && correr "systemctl status sshd --no-pager | head -12"

    titulo "C2. PADRE Y TERMINAL DE LOS DEMONIOS"
    correr "ps -o pid,ppid,user,tty,stat,comm -C sshd,crond,chronyd,systemd-journald"

    titulo "C3. EN MARCHA Y FALLIDOS"
    if necesita_systemd; then
        correr "systemctl list-units --type=service --state=running --no-pager --no-legend | wc -l"
        correr "systemctl --failed --no-pager"
        correr "journalctl -u crond -n 5 --no-pager"
    fi
}

# Termina de comprobar el timer de B2 (hay que esperar a que pasen los 60 s)
comprobar_timer() {
    titulo "B2 (continuacion). EL TIMER YA SONO"
    if [ "${TIMER_INICIO:-0}" -eq 0 ]; then nota "[AVISO] Se omite: no se creo el timer."; return; fi
    local falta=$(( 62 - ($(date +%s) - TIMER_INICIO) ))
    [ "$falta" -gt 0 ] && { echo "Esperando ${falta} s al timer de B2..."; sleep "$falta"; }
    correr "ls -l ~/hola_timer"
    correr "journalctl --user -u taller6-hola --no-pager | tail -3"
}

reto_bitacora() {
    titulo "RETO: CONSTANCIA EN LA BITACORA"
    command -v logger >/dev/null 2>&1 || { nota "[AVISO] 'logger' no esta instalado."; return; }
    contar() { journalctl -t cocina --since '-10 min' --no-pager -o cat 2>/dev/null | grep -c . || true; }
    local antes con_term con_kill
    antes=$(contar)
    lanzar_plato; kill "$PLATO"; sleep 1.5;                 con_term=$(contar)
    lanzar_plato; kill -9 "$PLATO"; wait "$PLATO" 2>/dev/null; con_kill=$(contar)
    nota "Lineas nuevas con TERM: $((con_term - antes))  (esperado 1)"
    nota "Lineas nuevas con KILL: $((con_kill - con_term))  (esperado 0: KILL no pasa por el trap)"
    correr "journalctl -t cocina --since '-10 min' --no-pager"
}

# ------------------------ 4. PROGRAMA PRINCIPAL -------------------------------
{
    echo "================================================="
    echo "  $TITULO"
    echo "================================================="
    echo "Integrantes: $INTEGRANTES"
    echo "Fecha y hora: $(date '+%Y-%m-%d %H:%M:%S')"
    echo "Equipo: $(hostname)   Usuario: $(whoami)"
} > "$LOG"

# Restos de corridas anteriores
if [ "$SYSTEMD" -eq 1 ]; then
    systemctl --user stop 'taller6-*' >/dev/null 2>&1
    systemctl --user reset-failed     >/dev/null 2>&1
fi
rm -f /tmp/olla.* "$HOME/hola_timer"

crear_cocina
parte_A_recados
parte_B_relojes
parte_C_platos
comprobar_timer
reto_bitacora

# Limpieza final (la de la guia)
[ "$SYSTEMD" -eq 1 ] && systemctl --user stop 'taller6-*' >/dev/null 2>&1
rm -f /tmp/olla.* "$HOME/hola_timer"

echo "Listo. Reporte en: $LOG"
subir_a_git