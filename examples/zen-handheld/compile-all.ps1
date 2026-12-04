# compile-all.ps1 - compiles the seven Efinity projects of the Zen handheld for the Zen R8 V1.0 R0.2 (T8F81), one after the other
# Usage (PowerShell, from this folder):  .\compile-all.ps1
# Efinity install folder; change it if yours differs
# Forward slashes on purpose: Efinity passes this path to Tcl, which eats backslashes ("C:Efinity6.1/...: no such file")
$env:EFINITY_HOME = "C:/Efinity/2026.1"
# Efinity's Python needs to know where its own library folder is (without this it stops with "No module named encodings")
# Efinity looks up its user settings folder through this variable (without it the flow stops with EFINITY_USER_DIR_INI)
$env:EFINITY_USER_DIR_INI = "$env:USERPROFILE\.efinity"
# The other Efinity tool folders that efinity.bat normally sets (EFXPT_HOME is the interface designer, EFXPGM_HOME the programmer)
$env:EFXPT_HOME  = "$env:EFINITY_HOME/pt"
$env:EFXPGM_HOME = "$env:EFINITY_HOME/pgm"
$env:EFXDBG_HOME = "$env:EFINITY_HOME/debugger"
$env:EFXIPM_HOME = "$env:EFINITY_HOME/ipmanager"
$env:PYTHONHOME = "$env:EFINITY_HOME\python311"
Remove-Item Env:PYTHONPATH -ErrorAction SilentlyContinue
# The devicedb DLL needs the other Efinity DLLs, so put the Efinity bin folder on PATH (fixes error 0x7e)
$env:PATH = "$env:EFINITY_HOME\bin;$env:EFINITY_HOME\python311;$env:EFINITY_HOME\python311\bin;$env:PATH"
$py  = "$env:EFINITY_HOME\python311\bin\python.exe"
$run = "$env:EFINITY_HOME\scripts\efx_run.py"
# Project file of every bitstream (folder and project name)
$projects = @("menu\gb-menu", "tetris\tetris-fpga", "runner\runner-fpga", "pong\pong-fpga", "chess\chess-fpga", "flight\flight-fpga", "tinyml\tinyml-fpga")
# Compile each one inside its own folder (Efinity writes outflow next to where it runs) and report the bitstream
$root = Join-Path $PSScriptRoot "fpga"
foreach ($p in $projects) {
    Write-Host "=== $p ==="
    $name = Split-Path $p -Leaf
    $dir = Join-Path $root (Split-Path $p -Parent)
    $file = Join-Path $dir "outflow\$name.hex.bin"
    # Move the old bitstream aside so a failed compile can not look like a success (it is put back when the compile fails)
    if (Test-Path $file) { Move-Item $file "$file.prev" -Force }
    Push-Location $dir
    & $py $run "$name.xml" --flow compile
    Pop-Location
    if (Test-Path $file) { Write-Host "OK   $file"; Remove-Item "$file.prev" -ErrorAction SilentlyContinue }
    else { Write-Host "FAIL $file (open the project in Efinity and check the log)"; if (Test-Path "$file.prev") { Move-Item "$file.prev" $file -Force; Write-Host "     old file kept" } }
}
