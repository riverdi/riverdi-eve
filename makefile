#
# Copyright (c) Riverdi Sp. z o.o. sp. k. <riverdi@riverdi.com>
# Copyright (c) Skalski Embedded Technologies <contact@lukasz-skalski.com>
#
# One Makefile for every supported platform, configured from the command line:
#
#   make PLATFORM=<platform> MODULE=<module> [EVE=<n>] [OSC=<osc>] [CALIBRATE=1] [target]
#
# Run 'make help' for the list of options and targets.
# Each platform builds into its own directory, build/<platform>/.
#

# Project name
PROJECT = riverdi-demo

#
# Options
#

PLATFORMS = rpi stm32f0 stm32f4 win32

MODULES   = NTP_35 RTP_35 CTP_35 IPS_35 \
            NTP_43 RTP_43 CTP_43 IPS_43 \
            NTP_50 RTP_50 CTP_50 IPS_50 \
            NTP_70 RTP_70 CTP_70 IPS_70 \
            IPS_101

# Embedded Video Engine series (Bridgetek / FTDI graphics controller):
#   1 = FT800, FT801
#   2 = FT810, FT811, FT812, FT813
#   3 = BT815, BT816
#   4 = BT817, BT817Q, BT818
EVE       ?= 4

# EVE 4 clock source: external or internal (ignored for EVE 1-3)
OSC       ?= external

# 1 = run touch screen calibration (App_Calibrate_Screen) at start-up
CALIBRATE ?= 0

# STM32 flashing tool (Texane's stlink)
ST_FLASH  ?= st-flash

BUILD_DIR  = build/$(PLATFORM)

#
# Platforms
#

ifeq ($(PLATFORM),rpi)

  OPT     ?=
  PREFIX  ?=

  DEFS     = -DRPI_PLATFORM
  DEFS    += -DRPI_PLATFORM_COCMD_BURST

  SRC      = host_layer/raspberry_pi/platform.c
  INCDIRS  = host_layer/raspberry_pi
  LIBS     = bcm2835

  COMMONFLAGS =
  TARGET   = $(BUILD_DIR)/$(PROJECT)

else ifeq ($(PLATFORM),win32)

  OPT     ?=
  PREFIX  ?=

  DEFS     = -DFT232H_MINGW_PLATFORM
  DEFS    += -DBUFFER_OPTIMIZATION

  SRC      = host_layer/ft232h_mingw/platform.c
  INCDIRS  = host_layer/ft232h_mingw
  INCDIRS += host_layer/ft232h_mingw/lib
  LIBDIRS  = host_layer/ft232h_mingw/lib
  LIBS     = MPSSE

  COMMONFLAGS =
  TARGET   = $(BUILD_DIR)/$(PROJECT).exe

else ifeq ($(PLATFORM),stm32f0)

  OPT     ?= -Os
  PREFIX  ?= arm-none-eabi-

  DEFS     = -DSTM32
  DEFS    += -DSTM32F0
  DEFS    += -DSTM32F031C6Tx
  DEFS    += -DSTM32F031x6
  DEFS    += -DUSE_HAL_DRIVER
  DEFS    += -DSTM32_PLATFORM
  DEFS    += -DSTM32_PLATFORM_COCMD_BURST

  SRC      = host_layer/stm32f0/src/syscalls.c
  SRC     += host_layer/stm32f0/src/stm32f0xx_it.c
  SRC     += host_layer/stm32f0/src/system_stm32f0xx.c
  SRC     += host_layer/stm32f0/hal/src/stm32f0xx_hal.c
  SRC     += host_layer/stm32f0/hal/src/stm32f0xx_hal_cortex.c
  SRC     += host_layer/stm32f0/hal/src/stm32f0xx_hal_rcc.c
  SRC     += host_layer/stm32f0/hal/src/stm32f0xx_hal_gpio.c
  SRC     += host_layer/stm32f0/hal/src/stm32f0xx_hal_spi.c
  SRC     += host_layer/stm32f0/platform.c

  STARTUP  = host_layer/stm32f0/startup/startup_stm32.s
  LINKER_SCRIPT = host_layer/stm32f0/linker/LinkerScript.ld

  INCDIRS  = host_layer/stm32f0
  INCDIRS += host_layer/stm32f0/inc
  INCDIRS += host_layer/stm32f0/cmsis/core
  INCDIRS += host_layer/stm32f0/cmsis/device
  INCDIRS += host_layer/stm32f0/hal/inc
  INCDIRS += host_layer/stm32f0/hal/legacy

  COMMONFLAGS = -mcpu=cortex-m0 -mthumb -mfloat-abi=soft
  TARGET   = $(BUILD_DIR)/$(PROJECT).elf

else ifeq ($(PLATFORM),stm32f4)

  OPT     ?= -Os
  PREFIX  ?= arm-none-eabi-

  DEFS     = -DSTM32
  DEFS    += -DSTM32F469xx
  DEFS    += -DUSE_HAL_DRIVER
  DEFS    += -DSTM32_PLATFORM
  DEFS    += -DSTM32_PLATFORM_COCMD_BURST

  SRC      = host_layer/stm32f4/src/syscalls.c
  SRC     += host_layer/stm32f4/src/stm32f4xx_it.c
  SRC     += host_layer/stm32f4/src/system_stm32f4xx.c
  SRC     += host_layer/stm32f4/hal/src/stm32f4xx_hal_spi.c
  SRC     += host_layer/stm32f4/hal/src/stm32f4xx_hal_rcc.c
  SRC     += host_layer/stm32f4/hal/src/stm32f4xx_hal_gpio.c
  SRC     += host_layer/stm32f4/hal/src/stm32f4xx_hal_pwr.c
  SRC     += host_layer/stm32f4/hal/src/stm32f4xx_hal_pwr_ex.c
  SRC     += host_layer/stm32f4/hal/src/stm32f4xx_hal_cortex.c
  SRC     += host_layer/stm32f4/hal/src/stm32f4xx_hal.c
  SRC     += host_layer/stm32f4/hal/src/stm32f4xx_hal_exti.c
  SRC     += host_layer/stm32f4/platform.c

  STARTUP  = host_layer/stm32f4/startup/startup_stm32f469xx.s
  LINKER_SCRIPT = host_layer/stm32f4/linker/LinkerScript.ld

  INCDIRS  = host_layer/stm32f4
  INCDIRS += host_layer/stm32f4/inc
  INCDIRS += host_layer/stm32f4/cmsis/core/include
  INCDIRS += host_layer/stm32f4/cmsis/device/ST/STM32F4xx/include
  INCDIRS += host_layer/stm32f4/hal/inc
  INCDIRS += host_layer/stm32f4/hal/legacy

  COMMONFLAGS = -mcpu=cortex-m4 -mthumb -mfpu=fpv4-sp-d16 -mfloat-abi=hard
  TARGET   = $(BUILD_DIR)/$(PROJECT).elf

endif

IS_STM32 = $(filter stm32%,$(PLATFORM))

#
# Validate the options (not needed for 'help' and 'clean')
#

ifneq ($(filter-out help clean,$(or $(MAKECMDGOALS),all)),)
  ifeq ($(PLATFORM),)
    $(error PLATFORM is not set, choose one of: $(PLATFORMS). Run 'make help' for usage)
  endif
  ifeq ($(filter $(PLATFORM),$(PLATFORMS)),)
    $(error Unknown PLATFORM '$(PLATFORM)', choose one of: $(PLATFORMS))
  endif
  ifeq ($(filter $(EVE),1 2 3 4),)
    $(error Unknown EVE '$(EVE)', choose one of: 1 (FT800/FT801) 2 (FT810-FT813) 3 (BT815/BT816) 4 (BT817/BT818))
  endif
  ifeq ($(filter $(OSC),external internal),)
    $(error Unknown OSC '$(OSC)', choose one of: external internal)
  endif
  ifeq ($(MODULE),)
    $(error MODULE is not set, choose one of: $(MODULES))
  endif
  ifeq ($(filter $(MODULE),$(MODULES)),)
    $(error Unknown MODULE '$(MODULE)', choose one of: $(MODULES))
  endif
  ifeq ($(filter $(CALIBRATE),0 1),)
    $(error CALIBRATE must be 0 or 1, got '$(CALIBRATE)')
  endif
  ifneq ($(words $(PLATFORM) $(EVE) $(OSC) $(MODULE) $(CALIBRATE)),5)
    $(error PLATFORM, EVE, OSC, MODULE and CALIBRATE take a single value each)
  endif
endif

#
# Defines selected by the options
#

DEFS += -DEVE_$(EVE)

ifeq ($(EVE),4)
  ifeq ($(OSC),internal)
    DEFS += -DEVE_4_INTERNAL_OSC
  else
    DEFS += -DEVE_4_EXTERNAL_OSC
  endif
endif

DEFS += -D$(MODULE)

ifeq ($(CALIBRATE),1)
  DEFS += -DAPP_CALIBRATE_SCREEN
endif

#
# Sources common to all platforms
#

SRC     := $(PROJECT).c $(SRC)
SRC     += eve_layer/Gpu_Hal.c
SRC     += eve_layer/CoPro_Cmds.c
SRC     += eve_layer/Hal_Utils.c
SRC     += app_layer/App_Common.c

INCDIRS := . $(INCDIRS)
INCDIRS += eve_layer
INCDIRS += app_layer
INCDIRS += riverdi_modules

#
# Tools
#

CC   = $(PREFIX)gcc
GDB  = $(PREFIX)gdb
CP   = $(PREFIX)objcopy
SIZE = $(PREFIX)size
AS   = $(PREFIX)gcc -x assembler-with-cpp
HEX  = $(CP) -O ihex
BIN  = $(CP) -O binary -S

#
# Flags
#

OBJS    = $(addprefix $(BUILD_DIR)/,$(STARTUP:.s=.o) $(SRC:.c=.o))
DEPS    = $(OBJS:.o=.d)
INCDIR  = $(patsubst %,-I%, $(INCDIRS))
LIBDIR  = $(patsubst %,-L%, $(LIBDIRS))
LIB     = $(patsubst %,-l%, $(LIBS))

ASFLAGS = $(COMMONFLAGS)

ifneq ($(IS_STM32),)
  CPFLAGS = $(COMMONFLAGS) $(OPT) $(DEFS) -flto -g -Wall -ffunction-sections -fdata-sections
  LDFLAGS = $(COMMONFLAGS) -T$(LINKER_SCRIPT) -g -Wl,-Map=$(BUILD_DIR)/$(PROJECT).map -Wl,--gc-sections $(LIBDIR) $(LIB)
else
  CPFLAGS = $(COMMONFLAGS) $(OPT) $(DEFS)
  LDFLAGS = $(COMMONFLAGS) $(LIBDIR) $(LIB)
endif

# Records the compiler and flags; everything is rebuilt when they change
CONFIG_STAMP = $(BUILD_DIR)/config.stamp
CONFIG       = $(strip $(CC) $(CPFLAGS) $(INCDIR) | $(LDFLAGS))

# Flags for the clangd language server (editor highlighting and navigation),
# matching the last build. clangd reads compile_flags.txt from the project root.
CLANGD_FLAGS = compile_flags.txt

ifneq ($(IS_STM32),)
  CLANGD_TARGET = --target=arm-none-eabi
endif

#
# Makefile Rules
#

.PHONY: all clean help flash erase debug FORCE

ifneq ($(IS_STM32),)

all: $(TARGET) $(BUILD_DIR)/$(PROJECT).hex $(BUILD_DIR)/$(PROJECT).bin $(CLANGD_FLAGS)
	$(SIZE) $(TARGET)

flash: $(BUILD_DIR)/$(PROJECT).bin
	$(ST_FLASH) write $< 0x8000000

erase:
	$(ST_FLASH) erase

debug: $(TARGET)
	$(GDB) --eval-command="target remote localhost:4242" $(TARGET) -ex 'load'

else

all: $(TARGET) $(CLANGD_FLAGS)

flash erase debug:
	$(error '$@' is only available for the stm32 platforms)

endif

$(TARGET): $(OBJS) $(CONFIG_STAMP)
	$(CC) $(OBJS) $(LDFLAGS) -o $@

$(BUILD_DIR)/%.o: %.c $(CONFIG_STAMP)
	@mkdir -p $(@D)
	$(CC) -c $(CPFLAGS) $(INCDIR) -MMD -MP $< -o $@

$(BUILD_DIR)/%.o: %.s $(CONFIG_STAMP)
	@mkdir -p $(@D)
	$(AS) -c $(ASFLAGS) $< -o $@

%.hex: %.elf
	$(HEX) $< $@

%.bin: %.elf
	$(BIN) $< $@

# Rewritten only when the configuration differs from the previous build
$(CONFIG_STAMP): FORCE
	@mkdir -p $(@D)
	@if [ "`cat $@ 2>/dev/null`" != '$(CONFIG)' ]; then echo '$(CONFIG)' > $@; fi

FORCE:

# One flag per line: the build's target, defines and include directories,
# plus the compiler's C library headers. The compiler's own lib/gcc headers
# are left out, clangd brings its own. Under WSL each library directory is
# also given as a Windows path, for a clangd running on the Windows side;
# clangd skips whichever of the two does not exist.
$(BUILD_DIR)/$(CLANGD_FLAGS): $(CONFIG_STAMP)
	@printf '%s\n' $(CLANGD_TARGET) $(COMMONFLAGS) $(DEFS) $(INCDIR) > $@
	@$(CC) -xc -E -v /dev/null 2>&1 | sed -n '/^#include <\.\.\.>/,/^End of search/s/^ //p' | \
	while read -r dir; do \
	  dir=`realpath "$$dir"`; \
	  case "$$dir" in */lib/gcc/*) continue ;; esac; \
	  printf '%s\n' "-idirafter$$dir"; \
	  if command -v wslpath >/dev/null 2>&1; then printf '%s\n' "-idirafter`wslpath -w "$$dir"`"; fi; \
	done >> $@

# Shared by all platforms, so updated from the platform just built
$(CLANGD_FLAGS): $(BUILD_DIR)/$(CLANGD_FLAGS) FORCE
	@cmp -s $< $@ || { cp $< $@; echo "Updated $@ for clangd ($(PLATFORM), $(MODULE))"; }

clean:
ifneq ($(PLATFORM),)
	-rm -rf $(BUILD_DIR)
else
	-rm -rf build $(CLANGD_FLAGS)
endif

help:
	@echo 'Usage: make PLATFORM=<platform> MODULE=<module> [option=value ...] [target]'
	@echo ''
	@echo 'Options:'
	@echo '  PLATFORM   $(PLATFORMS)  (required)'
	@echo '  EVE        EVE series: 1 2 3 4  (default: 4)'
	@echo '               1 = FT800, FT801'
	@echo '               2 = FT810, FT811, FT812, FT813'
	@echo '               3 = BT815, BT816'
	@echo '               4 = BT817, BT817Q, BT818'
	@echo '  OSC        EVE 4 clock source: external internal  (default: external)'
	@echo '  MODULE     Riverdi display module  (required)'
	@echo '             $(wordlist 1,9,$(MODULES))'
	@echo '             $(wordlist 10,99,$(MODULES))'
	@echo ''
	@echo '  Supported EVE / MODULE combinations (see riverdi_modules/modules.h):'
	@echo ''
	@echo '                        EVE 1   EVE 2   EVE 3   EVE 4'
	@echo '    NTP_35 RTP_35 CTP_35  x               x'
	@echo '    NTP_43 RTP_43 CTP_43  x               x'
	@echo '    NTP_50 RTP_50 CTP_50          x       x'
	@echo '    NTP_70 RTP_70 CTP_70          x       x'
	@echo '    IPS_35                                        x'
	@echo '    IPS_43                                        x'
	@echo '    IPS_50                                        x'
	@echo '    IPS_70                                        x'
	@echo '    IPS_101                                       x'
	@echo ''
	@echo '  CALIBRATE  1 = run touch screen calibration at start-up  (default: 0)'
	@echo '  OPT        optimisation flags  (default: -Os for stm32, none otherwise)'
	@echo '  PREFIX     toolchain prefix  (default: arm-none-eabi- for stm32, none otherwise)'
	@echo '  ST_FLASH   stlink flashing tool  (default: st-flash)'
	@echo ''
	@echo 'Targets:'
	@echo '  all        build into build/<platform>/ and update compile_flags.txt  (default)'
	@echo '  compile_flags.txt'
	@echo '             only update the clangd flags, without building'
	@echo '  clean      remove build/<platform>/, or build/ and compile_flags.txt without PLATFORM'
	@echo '  flash      write the firmware with st-flash  (stm32 only)'
	@echo '  erase      erase the flash with st-flash  (stm32 only)'
	@echo '  debug      load the firmware with gdb over st-util  (stm32 only)'
	@echo ''
	@echo 'Example:'
	@echo '  make PLATFORM=stm32f4 MODULE=IPS_50 CALIBRATE=1 flash'

-include $(DEPS)