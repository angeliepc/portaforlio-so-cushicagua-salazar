# =============================================================================
#  lanzador_tareas_base.ps1 · Deber 8 · Sistemas Operativos · EPN
# -----------------------------------------------------------------------------
#  Lanza cada orden de una lista como un proceso hijo (pwsh -Command), las deja
#  correr a la vez, espera a cada una, anota su código de salida y su duración,
#  e imprime un veredicto. Código de salida: 0 si todas terminaron con 0;
#  1 si alguna falló; 2 si hay un error de uso. No requiere administrador.
#  Uso:  pwsh -File .\lanzador_tareas_base.ps1 .\tareas_windows.txt
#  Integrantes: <apellido1> · <apellido2>
# =============================================================================
param([string]$Archivo)

# ---------------------------------------------------------------- 1 · leer la lista
Write-Output "== 1 · Lista de tareas =="
if (-not $Archivo -or -not (Test-Path -LiteralPath $Archivo)) {
    Write-Error "Uso: pwsh -File lanzador_tareas_base.ps1 <archivo de tareas>"
    exit 2
}
# Se descartan las líneas vacías (o solo con espacios) y las que empiezan con #
$tareas = @(
    Get-Content -LiteralPath $Archivo |
        Where-Object { $_.Trim() -ne '' -and -not $_.TrimStart().StartsWith('#') } |
        ForEach-Object { $_.Trim() }
)

Write-Output "Tareas leídas: $($tareas.Count)"
if ($tareas.Count -eq 0) { Write-Output "La lista está vacía."; exit 2 }

# --------------------------------- 2 · lanzar cada tarea (CreateProcess: crear y cargar a la vez)
Write-Output ""
Write-Output "== 2 · Lanzamiento (Start-Process llama a CreateProcess por cada una) =="
$pwshExe = (Get-Process -Id $PID).Path          # el mismo pwsh que ejecuta este script
$procesos = @()
for ($i = 0; $i -lt $tareas.Count; $i++) {
    # La orden va entre comillas para que se pase completa como un solo argumento a -Command
    $orden = '"' + ($tareas[$i] -replace '"', '\"') + '"'
    $p = Start-Process -FilePath $pwshExe -ArgumentList '-NoProfile', '-Command', $orden -NoNewWindow -PassThru
    $null = $p.Handle      # sin esto, ExitCode puede quedar vacío
    $procesos += [pscustomobject]@{
        N        = $i + 1
        Proceso  = $p
        PID      = $p.Id
        Inicio   = Get-Date
        Tarea    = $tareas[$i]
        Codigo   = $null
        Duracion = $null
    }
    Write-Output "[$($i + 1)] PID $($p.Id) PPID $PID $($tareas[$i])"
}

# ------------------------------------------- 3 · esperar a cada una (wait = retirar la ficha)
Write-Output ""
Write-Output "== 3 · Espera y códigos de salida =="
$inv = [System.Globalization.CultureInfo]::InvariantCulture
$pendientes = [System.Collections.ArrayList]@($procesos)
while ($pendientes.Count -gt 0) {
    # el primero de los pendientes que ya terminó
    $listo = $pendientes | Where-Object { $_.Proceso.HasExited } | Select-Object -First 1
    if (-not $listo) { Start-Sleep -Milliseconds 50; continue }

    $listo.Proceso.WaitForExit()
    $listo.Codigo = $listo.Proceso.ExitCode
    $seg = ($listo.Proceso.ExitTime - $listo.Inicio).TotalSeconds
    $listo.Duracion = [math]::Max(0, $seg).ToString('0.0', $inv)
    Write-Output "[$($listo.N)] PID $($listo.PID) terminó con código $($listo.Codigo)"
    $pendientes.Remove($listo)
}

# ------------------------------------------------------------- 4 · tabla y veredicto
Write-Output ""
Write-Output "== 4 · Resumen =="
$procesos |
    Select-Object N, PID,
        @{ Name = 'CÓDIGO';   Expression = { $_.Codigo } },
        @{ Name = 'DURACIÓN'; Expression = { "$($_.Duracion) s" } },
        @{ Name = 'TAREA';    Expression = { $_.Tarea } } |
    Format-Table -AutoSize | Out-String | Write-Output

$fallas = @($procesos | Where-Object { $_.Codigo -ne 0 }).Count
if ($fallas -eq 0) {
    Write-Output "VEREDICTO: OK · las $($procesos.Count) tareas terminaron con código 0"
    exit 0
} else {
    Write-Output "VEREDICTO: FALLA · $fallas de $($procesos.Count) tareas terminaron con código distinto de 0"
    exit 1
}
