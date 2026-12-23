OVERVIEW
--------
![alt text](http://circuitcellar.com/wp-content/uploads/2016/10/FTDI-Img.png "riverdi-logo")

*riverdi-eve* is an easy-to-use library and example app (good starting poiny for you own projects) for [*Riverdi Intelligent Display*](https://riverdi.com/product-category/intelligent-displays/bt817q/) driven by [*Bridgetek EVE graphics controllers*](http://brtchip.com/eve/):

- __EVE 1__ series: FT800 and FT801,
- __EVE 2__ series: FT810, FT811, FT812 and FT813,
- __EVE 3__ series: BT815 and BT816,
- __EVE 4__ series: BT817 and BT818

The library contains support for the most popular hardware/software platforms like:

* __Raspberry Pi__ (and other linux-based Single Board Computers),
* __STM32__ (with full support for [*Riverdi STM32 Evaluation Board*](https://riverdi.com/product/stm32-evaluation-board/) ('stm32f4') and *Riverdi Revelation Board*) ('stm32f0'),
* __Windows__ (with FT232H USB-SPI converters - FT232H USB-SPI converter is a part of [*Riverdi STM32 Evaluation Board*](https://riverdi.com/product/stm32-evaluation-board/)),
* __Arduino__ (source code available as a separate GitHub repository - [*riverdi-eve-arduino*](https://github.com/riverdi/riverdi-eve-arduino)).

Library supports instructions in a similar format to the [*FT80x and FT81x Series Programmers Guides*](https://brtchip.com/wp-content/uploads/Support/Documentation/Programming_Guides/ICs/EVE/FT81X_Series_Programmer_Guide.pdf), [*BT81X Series Programming Guide*](https://brtchip.com/wp-content/uploads/2022/12/BRT_AN_033_BT81X-Series-Programming-Guide.pdf) and the [*EVE Screen Editor*](https://brtchip.com/ese-2/).

__Note:__ *this repository contains library code fully integrated with example app (and a Makefile for various platforms) - if you need only library, please check [*riverdi-eve-lib*](https://github.com/riverdi/riverdi-eve-lib) repository and examples of library integration for such platforms like: [*RP2040*](https://github.com/riverdi/riverdi-eve-demo-rp2040), [*ESP32*](https://github.com/riverdi/riverdi-eve-demo-esp32) or [*Raspberry Pi*](https://github.com/riverdi/riverdi-eve-demo-rpi)*

LIBRARY ARCHITECTURE
--------------------

#### Example App

The *riverdi-demo.c* file can be edited to produce the final application, calling the functions from the underlying layers. Build it with `CALIBRATE=1` to run the touch screen calibration before the demo starts.

#### API Layer

This layer is designed to allow the main application to use syntax close to that of the *FT80X/FT81X Programmers Guide* and make it more user friendly. The functions provided in this layer handle co-processor operation and assist with creating and executing co-processor lists as well as keeping track of the offset within the FIFO for each command and sending parameters of commands such as text strings.

#### EVE Layer

This layer translates the calls from the API layer above into a series of SPI byte transfers formatted for the protocol used by the FT8XX. It includes a series of functions which send the register address as well as for reading and writing 8/16/32-bit values. It also has functions for checking the read and write pointers of the RAM_CMD FIFO and for checking the free space available, which are used by the layers above.

#### Host Layer

This layer provides an interface to the hardware. It takes the SPI transfers from the EVE layer and translates them into the low-level operations (SPI and GPIO operations for chip select and power down).

If porting the provided code to another type of hardware/software platform, the code in *host_layer* directory should be customized to match the peripheral API of the chosen platform whilst keeping the same syntax for calls to this layer from the EVE layer above.

COMPILING LIBRARY
-----------------

The *riverdi-eve* project uses a single Makefile and GNU make to build the source files for all supported platforms. The build is configured from the command line, so there is no need to edit the Makefile:

```
make PLATFORM=<platform> MODULE=<module> [EVE=<n>] [OSC=<osc>] [CALIBRATE=1] [FLASH_TEST=<level>] [target]
```

| Option | Values | Default |
|---|---|---|
| `PLATFORM` | `rpi`, `stm32f0` (*Riverdi Revelation Board*), `stm32f4` (*Riverdi STM32 Evaluation Board*), `win32` (FT232H) | required |
| `MODULE` | Riverdi display module, see the table below | required |
| `EVE` | `1`, `2`, `3`, `4` - Embedded Video Engine series | `4` |
| `OSC` | `external`, `internal` - EVE 4 clock source | `external` |
| `CALIBRATE` | `1` runs touch screen calibration at start-up | `0` |
| `FLASH_TEST` | `RANDOM`, `FULL`, `FULL_AND_BOOT` - tests the flash of a BT81x (`EVE` `3` or `4`) before the demo, see [Flash test](#flash-test) | `0` (off) |
| `OPT` | optimisation flags | `-Os` for STM32, none otherwise |
| `PREFIX` | toolchain prefix | `arm-none-eabi-` for STM32, none otherwise |
| `ST_FLASH` | stlink flashing tool | `st-flash` |

EVE series and their graphics controllers:

| `EVE` | Controllers |
|---|---|
| `1` | FT800, FT801 |
| `2` | FT810, FT811, FT812, FT813 |
| `3` | BT815, BT816 |
| `4` | BT817, BT817Q, BT818 |

Supported `EVE` / `MODULE` combinations:

| `MODULE` | EVE 1 | EVE 2 | EVE 3 | EVE 4 |
|---|:---:|:---:|:---:|:---:|
| `NTP_35`, `RTP_35`, `CTP_35` | x | | x | |
| `NTP_43`, `RTP_43`, `CTP_43` | x | | x | |
| `NTP_50`, `RTP_50`, `CTP_50` | | x | x | |
| `NTP_70`, `RTP_70`, `CTP_70` | | x | x | |
| `IPS_35`, `IPS_43`, `IPS_50`, `IPS_70`, `IPS_101` | | | | x |

For a custom display, edit its timings in the *riverdi_modules/modules.h* file.

The available targets are `all` (default), `clean` and, for STM32 only, `flash`, `erase` and `debug`. Build output goes to the *build/&lt;platform&gt;/* directory, and changing any option rebuilds the project automatically. Run `make help` for the full list of options.

__Note:__ *choose the `PLATFORM` that matches your board. A firmware built for the wrong STM32 family flashes without errors, but does not run.*

#### Raspberry Pi / Linux SBCs

1. Install the [*bcm2835 library*](https://www.airspayce.com/mikem/bcm2835/), which the Raspberry Pi platform uses for SPI and GPIO.
2. Clone the repository (if you haven't done so already):
```
git clone https://github.com/riverdi/riverdi-eve.git
```
3. Change directory to the repository folder:
```
cd riverdi-eve
```
4. Build *riverdi-eve* project, for example for a 10.1" IPS display:
```
make PLATFORM=rpi MODULE=IPS_101
```
The application is built as *build/rpi/riverdi-demo*.

#### Windows

For Windows OS, *riverdi-eve* project can be easily compiled under *MinGW* (minimalist development environment for native Microsoft Windows applications). Please visit official [*MinGW project website*](http://www.mingw.org/) for detailed tutorials. Build the project from an MSYS shell:
```
make PLATFORM=win32 MODULE=IPS_101
```
The application is built as *build/win32/riverdi-demo.exe*.

#### STM32 (cross-compilation under GNU/Linux OS)

1. Before building, please install the GNU compiler toolchain on your Linux platform. You can easily use toolchain shipped with recent Debian and Ubuntu versions:
```
sudo apt-get install gcc-arm-none-eabi binutils-arm-none-eabi
```
2. To flash your device with `make flash`, install the *stlink* tools:
```
sudo apt-get install stlink-tools
```
3. Clone the repository:
```
git clone https://github.com/riverdi/riverdi-eve.git
```
4. Change directory to the repository folder:
```
cd riverdi-eve
```
5. Build *riverdi-eve* project, for example for the *Riverdi STM32 Evaluation Board* with a 4.3" IPS display:
```
make PLATFORM=stm32f4 MODULE=IPS_43
```
6. Flash your device:
```
make PLATFORM=stm32f4 MODULE=IPS_43 flash
```

The firmware is built as *build/&lt;platform&gt;/riverdi-demo.elf*, *.hex* and *.bin*. For the *Riverdi Revelation Board*, use `PLATFORM=stm32f0` instead.

#### STM32 (cross-compilation under Windows and SW4STM32 IDE)

1. Clone the repository:
```
git clone https://github.com/riverdi/riverdi-eve.git
```
2. Start *SW4STM32 IDE* and import *riverdi-eve* project by choosing:
```
File -> New -> Other -> C/C++ -> Makefile Project with Existing Code
```
3. In *Project Properties*, replace the default build command *make* with the command for your board and display, for example *make PLATFORM=stm32f4 MODULE=IPS_43*

4. Now you can build project by choosing:
```
Project -> Build All [Ctrl+B]
```

FLASH TEST
----------

Built with `FLASH_TEST=<level>`, the firmware tests the SPI flash attached to the BT81x (EVE 3 and EVE 4) once, after the logo and before the demo. It needs no debugger or PC:

1. It detects the flash and shows its JEDEC ID and size, and tries full-speed mode. A missing or foreign flash driver only means the test runs in basic mode; a damaged driver (`CMD_FLASHFAST` error 0xE003) or a failed full-speed test (0xE005, usually wiring) is a failure.
2. **Image test:** each image in *test_images/* for the display's size is written to the flash, read back and compared, then shown full-screen for 3 seconds (touch to skip). With Bridgetek's flash driver (BLOB) in sector 0 the flash runs in full-speed mode and the image is drawn straight from the flash; otherwise it is drawn from a copy in RAM_G, as its caption says.
3. **Flash test:** sectors are written with random data (different on every boot), then each 4 KB sector is read back and checked, with a progress bar. How much is tested depends on the level:

   | Level | Sectors tested | Sector 0 (boot sector, Bridgetek's flash driver) |
   |---|---|---|
   | `RANDOM` | 5%: one picked at random in every 20, spread over the whole chip; a quick check (well under a minute on a 16 MB chip) | left alone |
   | `FULL` | all of them; several minutes on a 32 MB chip | left alone |
   | `FULL_AND_BOOT` | all of them, as `FULL`, then sector 0 | afterwards, in basic mode: backed up, written, verified and restored, and the flash driver has to start again (also restored after a failure, if its backup in RAM_G survived); while it is overwritten the display warns not to power off |

   Without full-speed mode, only the first 16 MB of a larger chip is tested, because basic mode may not reach past 16 MB; the summary says so.

   Every level writes sector by sector with `CMD_FLASHUPDATE`. None uses `CMD_FLASHERASE`, as some chips, such as Micron's MT25QL512, ignore the chip erase command it sends.

When everything passes, a summary is shown for 5 seconds before the demo starts. Any failure stops on a red *FAILURE* screen with the reason, for example *Failed flash integrity test at sector #n*, until reset.

For example, for the *Riverdi Revelation Board* with a 4.3" IPS display:
```
make PLATFORM=stm32f0 MODULE=IPS_43 FLASH_TEST=RANDOM flash
```

#### Test images

The images are made with *tools/test_images.py* (needs Python 3 and Pillow: `sudo apt install python3-pil`) from *.png* and *.jpg* files, or folders of them:
```
tools/test_images.py set image0.png image1.png    # replace all test images
tools/test_images.py add photos/                  # add more
```
Each image goes into a numbered folder, *test_images/&lt;n&gt;/*, with one version per display size. It is cropped to fill the screen and shrunk so that it fits the firmware (about 4 KB per image); the firmware enlarges it again by repeating pixels, so the display shows a mosaic. The *.png* next to each *.inc* file shows how it looks. Two images fit next to the test on the *Riverdi Revelation Board* (`stm32f0`, 32 KB of flash); more images make the link fail with "region ROM overflowed". Run `tools/test_images.py --help` for the options, such as `--dry-run`.

GETTING HELP
------------

Please contact Riverdi support - [*<contact@riverdi.com>*](contact@riverdi.com)

LICENSE
-------

See *LICENSE.txt* file for details.
