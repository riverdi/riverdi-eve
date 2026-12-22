#
# Copyright (c) Riverdi Sp. z o.o. sp. k. <riverdi@riverdi.com>
# Copyright (c) Skalski Embedded Technologies <contact@lukasz-skalski.com>
#
# One Makefile for every supported platform, configured from the command line:
#
#   make PLATFORM=<platform> MODULE=<module> [EVE=<n>] [OSC=<osc>] [CALIBRATE=1]
#        [FLASH_TEST=RANDOM|FULL|FULL_AND_BOOT] [target]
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

# Test of the flash attached to a BT81x (EVE 3/4) after the logo, see
# app_layer/App_Flash_Test.c: an image test (images from test_images/, made
# with tools/test_images.py), then random data written and verified in:
#   RANDOM         5% of the sectors, picked at random, never sector 0
#   FULL           every sector but sector 0 (Bridgetek's flash driver)
#   FULL_AND_BOOT  every sector; sector 0 is backed up and restored
#   0              no flash test
FLASH_TEST ?= 0
FLASH_TEST_LEVELS = RANDOM FULL FULL_AND_BOOT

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

  SRC     += ft800.c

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
  ifneq ($(FLASH_TEST_SECTOR0),)
    $(error FLASH_TEST_SECTOR0 is gone: use FLASH_TEST=FULL_AND_BOOT)
  endif
  ifeq ($(filter $(FLASH_TEST),0 $(FLASH_TEST_LEVELS)),)
    $(error FLASH_TEST must be 0, RANDOM, FULL or FULL_AND_BOOT, got '$(FLASH_TEST)')
  endif
  ifneq ($(words $(PLATFORM) $(EVE) $(OSC) $(MODULE) $(CALIBRATE) $(FLASH_TEST)),6)
    $(error PLATFORM, EVE, OSC, MODULE, CALIBRATE and FLASH_TEST take a single value each)
  endif
  ifneq ($(FLASH_TEST),0)
    ifeq ($(filter $(EVE),3 4),)
      $(error FLASH_TEST needs a BT81x with flash: EVE=3 or EVE=4, got EVE=$(EVE))
    endif
  endif
  BUILDING = 1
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
# Flash test: the images in test_images/<n>/<width>x<height>.inc for the
# display size of MODULE, in folder order, go into a generated header
#

FT_HEADER = $(BUILD_DIR)/flash_test_images.h

FT_RES_320x240  = NTP_35 RTP_35 CTP_35 IPS_35
FT_RES_480x272  = NTP_43 RTP_43 CTP_43 IPS_43
FT_RES_800x480  = NTP_50 RTP_50 CTP_50 IPS_50 NTP_70 RTP_70 CTP_70
FT_RES_1024x600 = IPS_70
FT_RES_1280x800 = IPS_101
FT_RES = $(strip $(foreach r,320x240 480x272 800x480 1024x600 1280x800,$(if $(filter $(MODULE),$(FT_RES_$(r))),$(r))))

ifneq ($(filter $(FLASH_TEST),$(FLASH_TEST_LEVELS)),)
  DEFS += -DAPP_FLASH_TEST
  ifeq ($(FLASH_TEST),RANDOM)
    DEFS += -DAPP_FLASH_TEST_RANDOM
  endif
  ifeq ($(FLASH_TEST),FULL_AND_BOOT)
    DEFS += -DAPP_FLASH_TEST_SECTOR0
  endif
  SRC_FLASH_TEST = app_layer/App_Flash_Test.c
  FT_INCS := $(shell for f in test_images/*/$(FT_RES).inc; do \
               [ -f "$$f" ] || continue; \
               n=`dirname "$$f"`; n=`basename "$$n"`; \
               case "$$n" in (''|*[!0-9]*|0?*) continue ;; esac; \
               [ -L "test_images/$$n" ] && continue; \
               echo "$$n $$f"; \
             done | sort -n | cut -d' ' -f2)
  ifneq ($(BUILDING),)
    ifeq ($(FT_INCS),)
      $(warning FLASH_TEST: no test images for $(FT_RES) in test_images/, the image test is skipped; add some with tools/test_images.py)
    endif
  endif
  # the images live in the MCU's flash: explain a link failure
  ifneq ($(FT_INCS),)
    FT_LINK_HINT = || { echo "FLASH_TEST: $(words $(FT_INCS)) test image(s) for $(FT_RES) may not fit in ROM; remove some from test_images/ or rerun tools/test_images.py with a smaller --max-bytes" >&2; exit 1; }
  endif
endif

#
# Sources common to all platforms
#

SRC     := $(PROJECT).c $(SRC)
SRC     += eve_layer/Gpu_Hal.c
SRC     += eve_layer/CoPro_Cmds.c
SRC     += eve_layer/Hal_Utils.c
SRC     += app_layer/App_Common.c
SRC     += $(SRC_FLASH_TEST)

INCDIRS := . $(INCDIRS)
INCDIRS += eve_layer
INCDIRS += app_layer
INCDIRS += riverdi_modules
ifneq ($(SRC_FLASH_TEST),)
  INCDIRS += $(BUILD_DIR)
endif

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

# Flags for the clangd language server (editor highlighting and navigation).
# clangd reads the compile_flags.txt nearest to a file: the one in the
# project root, matching the last build, serves the shared code, and each
# platform's folder in host_layer/ has its own, so that every platform's files
# are read with that platform's flags. The current platform's is kept up to
# date; the others are made by running make for that platform, when missing
# or older than this makefile.
CLANGD_FLAGS = compile_flags.txt

ifneq ($(IS_STM32),)
  CLANGD_TARGET = --target=arm-none-eabi
endif
ifeq ($(PLATFORM),win32)
  CLANGD_TARGET = --target=x86_64-w64-mingw32
  # the C library headers only from a MinGW compiler, not the host's
  CLANGD_CC_MATCH = mingw
endif

PLATFORM_DIR_rpi     = host_layer/raspberry_pi
PLATFORM_DIR_stm32f0 = host_layer/stm32f0
PLATFORM_DIR_stm32f4 = host_layer/stm32f4
PLATFORM_DIR_win32   = host_layer/ft232h_mingw
CLANGD_HOST_FLAGS    = $(foreach p,$(PLATFORMS),$(PLATFORM_DIR_$(p))/$(CLANGD_FLAGS))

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
	$(CC) $(OBJS) $(LDFLAGS) -o $@ $(FT_LINK_HINT)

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

# The list of test images; rewritten only when it changes. The images
# themselves are tracked through the dependency files.
$(BUILD_DIR)/app_layer/App_Flash_Test.o: $(FT_HEADER)

$(FT_HEADER): FORCE
	@mkdir -p $(@D)
	@{ \
	  echo '/* Generated by make from test_images/ for $(FT_RES), do not edit */'; \
	  echo '#define FT_IMAGE_SIZE  "$(FT_RES)"'; \
	  echo '#define FT_IMAGE_W     $(word 1,$(subst x, ,$(FT_RES)))'; \
	  echo '#define FT_IMAGE_H     $(word 2,$(subst x, ,$(FT_RES)))'; \
	  echo '#define FT_IMAGE_COUNT $(words $(FT_INCS))'; \
	  i=0; \
	  for f in $(FT_INCS); do \
	    echo "static const uint16_t ft_image_$$i[] = {"; \
	    echo "#include \"$$f\""; \
	    echo "};"; \
	    i=$$((i + 1)); \
	  done; \
	  if [ $$i -gt 0 ]; then \
	    printf 'static const uint16_t *const ft_images[] = {'; \
	    j=0; while [ $$j -lt $$i ]; do printf ' ft_image_%d,' $$j; j=$$((j + 1)); done; \
	    echo ' };'; \
	  fi; \
	} > $@.new
	@cmp -s $@.new $@ || { cp $@.new $@; echo "Updated $@: $(words $(FT_INCS)) test image(s) for $(FT_RES)"; }

# One flag per line: the build's target, defines and include directories,
# plus the compiler's C library headers. The compiler's own lib/gcc headers
# are left out, clangd brings its own. Under WSL each library directory is
# also given as a Windows path, for a clangd running on the Windows side;
# clangd skips whichever of the two does not exist.
$(BUILD_DIR)/$(CLANGD_FLAGS): $(CONFIG_STAMP)
	@printf '%s\n' $(CLANGD_TARGET) $(COMMONFLAGS) $(DEFS) $(INCDIR) > $@
	@[ -z '$(CLANGD_CC_MATCH)' ] || $(CC) -dumpmachine 2>/dev/null | grep -q '$(CLANGD_CC_MATCH)' || exit 0; \
	$(CC) -xc -E -v /dev/null 2>&1 | sed -n '/^#include <\.\.\.>/,/^End of search/s/^ //p' | \
	while read -r dir; do \
	  dir=`realpath "$$dir"`; \
	  case "$$dir" in */lib/gcc/*) continue ;; esac; \
	  printf '%s\n' "-idirafter$$dir"; \
	  if command -v wslpath >/dev/null 2>&1; then printf '%s\n' "-idirafter`wslpath -w "$$dir"`"; fi; \
	done >> $@

# Shared by all platforms, so updated from the platform just built. With
# FLASH_TEST it names $(BUILD_DIR), so the generated header must exist.
$(CLANGD_FLAGS): $(BUILD_DIR)/$(CLANGD_FLAGS) FORCE
	@cmp -s $< $@ || { cp $< $@; echo "Updated $@ for clangd ($(PLATFORM), $(MODULE))"; }
ifneq ($(SRC_FLASH_TEST),)
$(CLANGD_FLAGS): $(FT_HEADER)
endif

ifneq ($(PLATFORM),)
$(CLANGD_FLAGS): $(CLANGD_HOST_FLAGS)

# This platform's: the same flags, with relative paths made relative to
# host_layer/<folder>/
$(PLATFORM_DIR_$(PLATFORM))/$(CLANGD_FLAGS): $(BUILD_DIR)/$(CLANGD_FLAGS) FORCE
	@sed 's|^-I\([^/]\)|-I../../\1|' $< | cmp -s - $@ || \
	{ sed 's|^-I\([^/]\)|-I../../\1|' $< > $@; echo "Updated $@ for clangd ($(PLATFORM))"; }

# The other platforms': made by make for that platform, with the same module
define CLANGD_OTHER_PLATFORM
$(PLATFORM_DIR_$(1))/$(CLANGD_FLAGS): makefile
	@$(MAKE) --no-print-directory PLATFORM=$(1) MODULE=$(MODULE) EVE=$(EVE) OSC=$(OSC) \
	  CALIBRATE=0 FLASH_TEST=0 $$@ || echo "No clangd flags for $(1), see above"
endef
$(foreach p,$(filter-out $(PLATFORM),$(PLATFORMS)),$(eval $(call CLANGD_OTHER_PLATFORM,$(p))))
endif

clean:
ifneq ($(PLATFORM),)
	-rm -rf $(BUILD_DIR)
else
	-rm -rf build $(CLANGD_FLAGS) $(CLANGD_HOST_FLAGS)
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
	@echo '  FLASH_TEST test the flash of a BT81x after the logo  (EVE 3/4, default: 0 = off)'
	@echo '             image test with test_images/ (see tools/test_images.py), then random'
	@echo '             data written and verified per 4 KB sector; stops on failure:'
	@echo '               RANDOM         5% of the sectors at random, not sector 0'
	@echo '               FULL           every sector but sector 0 (flash driver)'
	@echo '               FULL_AND_BOOT  every sector, sector 0 backed up and restored'
	@echo '  OPT        optimisation flags  (default: -Os for stm32, none otherwise)'
	@echo '  PREFIX     toolchain prefix  (default: arm-none-eabi- for stm32, none otherwise)'
	@echo '  ST_FLASH   stlink flashing tool  (default: st-flash)'
	@echo ''
	@echo 'Targets:'
	@echo '  all        build into build/<platform>/ and update compile_flags.txt  (default)'
	@echo '  compile_flags.txt'
	@echo '             only update the clangd flags (here and in host_layer/*/), without building'
	@echo '  clean      remove build/<platform>/, or build/ and compile_flags.txt without PLATFORM'
	@echo '  flash      write the firmware with st-flash  (stm32 only)'
	@echo '  erase      erase the flash with st-flash  (stm32 only)'
	@echo '  debug      load the firmware with gdb over st-util  (stm32 only)'
	@echo ''
	@echo 'Examples:'
	@echo '  make PLATFORM=stm32f4 MODULE=IPS_50 CALIBRATE=1 flash'
	@echo '  make PLATFORM=stm32f0 MODULE=IPS_43 FLASH_TEST=RANDOM flash'

-include $(DEPS)