# deploy.ps1 - copies the Zen Link module, the seven bitstreams and the board programs to the Zen R8 (V1.0 R0.2)
# Usage (PowerShell, from this folder, no other program using the port):  .\deploy.ps1 COM7 -FpgaMpy <path to fpga.mpy>
# fpga.mpy is the Zen Link MicroPython module from the zink-alu example (firmware\RP2350).
param([string]$Port = "COM7", [string]$FpgaMpy = "fpga.mpy", [string]$BitsDir = ".\bitstream")
# Bitstream file of every app and the name it gets in the board's flash
$bits = @(
  @("gb-menu.hex.bin",      "menu.hex.bin"),
  @("tetris-fpga.hex.bin",  "tetris.hex.bin"),
  @("runner-fpga.hex.bin",  "runner.hex.bin"),
  @("pong-fpga.hex.bin",    "pong.hex.bin"),
  @("chess-fpga.hex.bin",   "chess.hex.bin"),
  @("flight-fpga.hex.bin",  "flight.hex.bin"),
  @("tinyml-fpga.hex.bin",  "tinyml.hex.bin"))
# The link module of the Zen board
python -m mpremote connect $Port cp $FpgaMpy :fpga.mpy
# Copy every bitstream that exists
foreach ($b in $bits) {
    $src = Join-Path $BitsDir $b[0]
    if (Test-Path $src) { Write-Host "copy $($b[1])"; python -m mpremote connect $Port cp $src ":$($b[1])" } else { Write-Host "MISSING $src (compile it first)" }
}
# Board programs: loader, launchers, drawing code, game views, flight app, button test
python -m mpremote connect $Port cp mcu\loader.py mcu\launcher.py mcu\launcher_gfx.py mcu\gfx.py mcu\render.py mcu\sink_tft.py mcu\spi_display.py mcu\frame.py mcu\runner_level.py mcu\pacman_maze.py mcu\pacman_view.py mcu\doom_map.py mcu\arcade_view.py mcu\tetris_view.py mcu\runner_view.py mcu\pong_view.py mcu\chess_view.py mcu\chess_book.bin mcu\flight.py mcu\cordic.py mcu\check_board.py mcu\button_test.py mcu\tinyml_zink.py mcu\tinyml_app.py mcu\model-sensor.tml mcu\labels.txt :
# Boot file: the handheld starts at every power-up
python -m mpremote connect $Port cp mcu\boot_main_b.py :main.py
python -m mpremote connect $Port reset
Write-Host "Done. The picture appears on the TFT, no computer needed."
