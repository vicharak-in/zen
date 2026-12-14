.. _zen-home:

Zen Developer Guide
===================

Build digital hardware on Zen, then control it from the onboard microcontroller. Zen pairs an
Efinix Trion FPGA with a Raspberry Pi RP2350B microcontroller. The FPGA runs
your circuit; the microcontroller loads the circuit and can talk to it over
Zen Link.

.. image:: ../assets/zen.jpg
   :alt: Vicharak Zen development board
   :width: 600px
   :align: center

Your first session
------------------

1. **Connect.** Identify your board and set up MicroPython, Arduino, or the Pico SDK.
2. **Load.** Choose the prebuilt LED/button image for your FPGA and watch the LEDs respond on the board.
3. **Build.** Simulate the LED blinker, build it in Efinity, then change its blink rate and rebuild.
4. **Connect software to hardware.** On R4, use MicroPython, Arduino, or the Raspberry Pi Pico SDK to set LED brightness and read the output of an FPGA arithmetic unit.

Start with :doc:`getting_started`. You can reach the first blinking LED without
installing Efinity or writing Verilog. If you've arrived with a specific problem,
skip straight to :doc:`troubleshooting`.

.. toctree::
   :maxdepth: 1
   :caption: Learn by doing

   getting_started
   generating_your_first_bitstream
   micropython_and_zen_link
   custom_zen_link

.. toctree::
   :maxdepth: 1
   :caption: Build on Zen

   introduction
   examples
   example_compatibility
   verilog_style_guide
   tools_setup_guide

.. toctree::
   :maxdepth: 1
   :caption: Hardware & Interfaces

   hardware_overview
   pinouts
   zep
   zen_link

.. toctree::
   :maxdepth: 1
   :caption: Support & Resources

   troubleshooting
   board_recovery
   board_validation
   reading_list
