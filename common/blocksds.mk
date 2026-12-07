#---------------------------------------------------------------------------------
# blocksds.mk -- build rules for the Swift NDS examples on the BlocksDS SDK.
#
# common.mk includes this file instead of its devkitPro rules when BLOCKSDS is
# set in the environment (the BlocksDS docker images set it). The example
# Makefile interface is the same: TARGET, NDS_TITLE, NDS_SUBTITLE, GRAPHICS,
# DATA. BlocksDS only: NITROFSDIR and NITROFS_DEPS.
#
# Differences from the devkitPro build:
#   - libnds is the BlocksDS fork (no calico), and the C library is picolibc.
#   - Swift sources are compiled with -D BLOCKSDS, C sources with -D__BLOCKSDS__.
#   - The ARM7 binary is a prebuilt BlocksDS core (ARM7ELF).
#   - The Wifi overlay is not ported (the dswifi API differs).
#   - ARM7_SRC and ASM_ASSETS are not supported yet.
#---------------------------------------------------------------------------------
.SUFFIXES:

WONDERFUL_TOOLCHAIN	?=	/opt/wonderful
ARM_NONE_EABI		?=	$(WONDERFUL_TOOLCHAIN)/toolchain/gcc-arm-none-eabi

SWIFTC		?=	swiftc

COMMON		:=	$(dir $(lastword $(MAKEFILE_LIST)))
PACKAGE		:=	$(COMMON)..
CNDS_DIR	:=	$(PACKAGE)/Sources/CNDS
NDS_DIR		:=	$(PACKAGE)/Sources/NDS
NDS_SRC		:=	$(wildcard $(NDS_DIR)/*.swift)

TARGET		?=	$(notdir $(CURDIR))
NDS_TITLE	?=	$(TARGET)
NDS_SUBTITLE	?=	swift-nds
BUILD		:=	build

# Swift sources of the program. The default is the single source/main.swift of
# an example. A larger project sets SWIFT_SRC to a list of files before it
# includes this makefile. All files compile together as one module, and the
# file with the name main.swift has the entry point.
SWIFT_SRC	?=	source/main.swift
SWIFT_MODULE	?=	main

# Optimization level of the Swift code. Don't use -Osize: for armv5te it
# compiles string appends incorrectly. A string that got the text of an integer
# loses the text that is appended after it, and later appends corrupt memory.
SWIFT_OPT	?=	-O

LIBNDS		:=	$(BLOCKSDS)/libs/libnds
DSWIFI		:=	$(BLOCKSDS)/libs/dswifi
SPECS		:=	$(BLOCKSDS)/sys/crts/ds_arm9.specs
ARM7ELF		?=	$(BLOCKSDS)/sys/arm7/main_core/arm7_maxmod.elf
NDS_ICON	?=	$(BLOCKSDS)/sys/icon.bmp

PREFIX		:=	$(ARM_NONE_EABI)/bin/arm-none-eabi-
CC		:=	$(PREFIX)gcc
LD		:=	$(PREFIX)gcc
GRIT		:=	$(BLOCKSDS)/tools/grit/grit
BIN2C		:=	$(BLOCKSDS)/tools/bin2c/bin2c
NDSTOOL		:=	$(BLOCKSDS)/tools/ndstool/ndstool

#---------------------------------------------------------------------------------
# code generation -- ARM946E-S / armv5te, soft float, no FPU.
#---------------------------------------------------------------------------------
ARCH		:=	-mthumb -mcpu=arm946e-s+nofp

INCLUDES	:=	-I$(CNDS_DIR) -I$(LIBNDS)/include -I$(DSWIFI)/include

CFLAGS		:=	-g -Wall -O2 -ffunction-sections -fdata-sections $(ARCH) \
			-specs=$(SPECS) $(INCLUDES)

# Recent toolchains keep the Embedded Swift allocator hooks (_swift_allocate,
# ...) in a platform library next to the Embedded standard library. The POSIX
# variant sits on posix_memalign / free / putchar, which picolibc provides.
SWIFT_BIN	:=	$(dir $(realpath $(shell command -v $(SWIFTC))))
SWIFT_EMBEDDED	?=	$(SWIFT_BIN)../lib/swift/embedded/armv5te-none-none-eabi
SWIFT_LIBS	?=	-L$(SWIFT_EMBEDDED) -lswiftEmbeddedPlatformPOSIX

LIBS		?=	-lnds9 -lc

# --no-enum-size-warning: the prebuilt Swift platform library uses 32-bit
# enums, but it shares no enum types with the C code.
LDFLAGS		:=	$(ARCH) -g -specs=$(SPECS) -Wl,-Map,$(TARGET).map \
			-Wl,--no-enum-size-warning \
			-L$(LIBNDS)/lib -L$(DSWIFI)/lib

#---------------------------------------------------------------------------------
# Embedded Swift flags. Embedded clang is pointed at picolibc + libnds + dswifi
# + our module map.
#---------------------------------------------------------------------------------
#
# -fshort-enums: arm-none-eabi-gcc packs enums into the smallest integer type,
# and libnds is built that way. Clang must use the same enum layout, or structs
# with enum fields get a different layout in Swift than in libnds.
SWIFTFLAGS	:=	-target armv5te-none-none-eabi \
			-enable-experimental-feature Embedded \
			-wmo $(SWIFT_OPT) \
			-D BLOCKSDS \
			-Xcc -DARM9 -Xcc -D__NDS__ -Xcc -D__BLOCKSDS__ \
			-Xcc -march=armv5te -Xcc -mfloat-abi=soft \
			-Xcc -fshort-enums -Xcc -Wno-c23-extensions \
			-Xcc -isystem -Xcc $(ARM_NONE_EABI)/arm-none-eabi/include \
			-Xcc -I$(CNDS_DIR) \
			-Xcc -I$(LIBNDS)/include \
			-Xcc -I$(DSWIFI)/include \
			-Xcc -fmodule-map-file=$(CNDS_DIR)/module.modulemap \
			-I$(BUILD)

OFILES		:=	$(BUILD)/main.swift.o $(BUILD)/NDS.o $(BUILD)/shim.o

#---------------------------------------------------------------------------------
# Optional asset pipelines (see common.mk for the description).
#
#   GRAPHICS -- <name>.png/.bmp/.tga + <name>.grit pairs, converted with grit.
#   DATA     -- <name>.bin / <name>.pcx blobs, embedded with bin2c as
#               <name>_bin / <name>_pcx.
#---------------------------------------------------------------------------------
GRAPHICS	?=
DATA		?=
ASSET_H		:=
ASSET_O		:=

ifneq ($(strip $(GRAPHICS)),)
vpath %.png  $(GRAPHICS)
vpath %.bmp  $(GRAPHICS)
vpath %.tga  $(GRAPHICS)
vpath %.grit $(GRAPHICS)
PNGFILES	:=	$(foreach dir,$(GRAPHICS),$(notdir $(wildcard $(dir)/*.png)))
BMPFILES	:=	$(foreach dir,$(GRAPHICS),$(notdir $(wildcard $(dir)/*.bmp)))
TGAFILES	:=	$(foreach dir,$(GRAPHICS),$(notdir $(wildcard $(dir)/*.tga)))
GFXBASES	:=	$(PNGFILES:.png=) $(BMPFILES:.bmp=) $(TGAFILES:.tga=)
ASSET_H		+=	$(addprefix $(BUILD)/,$(addsuffix .h,$(GFXBASES)))
ASSET_O		+=	$(addprefix $(BUILD)/,$(addsuffix .o,$(GFXBASES)))
endif

ifneq ($(strip $(DATA)),)
vpath %.bin  $(DATA)
BINFILES	:=	$(foreach dir,$(DATA),$(notdir $(wildcard $(dir)/*.bin)))
vpath %.pcx  $(DATA)
PCXFILES	:=	$(foreach dir,$(DATA),$(notdir $(wildcard $(dir)/*.pcx)))
ASSET_H		+=	$(addprefix $(BUILD)/,$(BINFILES:.bin=_bin.h)) $(addprefix $(BUILD)/,$(PCXFILES:.pcx=_pcx.h))
ASSET_O		+=	$(addprefix $(BUILD)/,$(BINFILES:.bin=_bin.o)) $(addprefix $(BUILD)/,$(PCXFILES:.pcx=_pcx.o))
endif

# NITROFSDIR -- a folder that goes into the ROM as its NitroFS file system
#               (read it with NitroFS.initialize() and Filesystem.read).
# NITROFS_DEPS -- the files that make must build before it packs the ROM.
#               Set both before the include of this makefile.
NITROFSDIR	?=
NITROFS_DEPS	?=
NDSTOOL_FS	:=
ifneq ($(strip $(NITROFSDIR)),)
NDSTOOL_FS	:=	-d $(NITROFSDIR)
endif

EXTRA_HEADERS	?=

ASSET_FLAGS	:=
ifneq ($(strip $(ASSET_H))$(strip $(EXTRA_HEADERS)),)
ASSETS_H	:=	$(BUILD)/assets.h
OFILES		+=	$(ASSET_O)
ASSET_FLAGS	:=	-Xcc -I$(BUILD) -import-objc-header $(ASSETS_H)
SWIFTDEPS	:=	$(ASSETS_H) $(ASSET_H) $(EXTRA_HEADERS)
endif

#---------------------------------------------------------------------------------
.PHONY: all clean ide-flags ide-sources print-swift-opt

all: $(TARGET).nds

# Print the Swift flags of this example for the language server (see
# docker/ide-setup.sh). The asset headers are generated first, because the
# bridging header includes them. IDE_DIR holds the shared NDS.swiftmodule.
ide-flags: $(SWIFTDEPS)
	@echo $(filter-out -I$(BUILD),$(SWIFTFLAGS)) $(ASSET_FLAGS) -I$(IDE_DIR)

# Print the absolute paths of the Swift sources of this program, also for the
# language server.
ide-sources:
	@echo $(abspath $(SWIFT_SRC))

# Print the optimization level, for the runtime tests (tests/runtime).
print-swift-opt:
	@echo $(SWIFT_OPT)

$(BUILD):
	@mkdir -p $@

# grit: image (+ .grit options) -> assembly data + extern header
$(BUILD)/%.s $(BUILD)/%.h: %.png %.grit | $(BUILD)
	@echo grit $(notdir $<)
	$(GRIT) $< -fts -o$(BUILD)/$*

$(BUILD)/%.s $(BUILD)/%.h: %.bmp %.grit | $(BUILD)
	@echo grit $(notdir $<)
	$(GRIT) $< -fts -o$(BUILD)/$*

$(BUILD)/%.s $(BUILD)/%.h: %.tga %.grit | $(BUILD)
	@echo grit $(notdir $<)
	$(GRIT) $< -fts -o$(BUILD)/$*

# bin2c: raw blob -> C data + extern header (<name>_bin.c / <name>_bin.h)
$(BUILD)/%_bin.c $(BUILD)/%_bin.h: %.bin | $(BUILD)
	@echo bin2c $(notdir $<)
	$(BIN2C) $< $(BUILD)

$(BUILD)/%_pcx.c $(BUILD)/%_pcx.h: %.pcx | $(BUILD)
	@echo bin2c $(notdir $<)
	$(BIN2C) $< $(BUILD)

# generated data -> object
$(BUILD)/%.o: $(BUILD)/%.s
	@echo $(notdir $<)
	$(CC) $(CFLAGS) -x assembler-with-cpp -c $< -o $@

$(BUILD)/%_bin.o: $(BUILD)/%_bin.c
	@echo $(notdir $<)
	$(CC) $(CFLAGS) -c $< -o $@

$(BUILD)/%_pcx.o: $(BUILD)/%_pcx.c
	@echo $(notdir $<)
	$(CC) $(CFLAGS) -c $< -o $@

# Bridging header for Swift with an nds_asset_<name>() accessor for each array
# (see common.mk).
$(ASSETS_H): $(ASSET_H) $(EXTRA_HEADERS) | $(BUILD)
	@printf '#ifndef SWIFT_NDS_ASSETS_H\n#define SWIFT_NDS_ASSETS_H\n' > $@
	@for h in $(notdir $(ASSET_H)); do printf '#include "%s"\n' "$$h" >> $@; done
	@for h in $(EXTRA_HEADERS); do printf '#include "%s"\n' "$(CURDIR)/$$h" >> $@; done
	@for h in $(ASSET_H) $(EXTRA_HEADERS); do \
	  grep -E '^(extern )?const .*\[[0-9]*\]' $$h | \
	  sed -E 's/^.*[^A-Za-z0-9_]([A-Za-z_][A-Za-z0-9_]*)\[[0-9]*\].*$$/static inline const void *nds_asset_\1(void) { return \1; }/' >> $@; \
	done
	@printf '#endif\n' >> $@

# NDS overlay module -> object (+ NDS.swiftmodule byproduct).
$(BUILD)/NDS.o: $(NDS_SRC) $(CNDS_DIR)/module.modulemap $(CNDS_DIR)/nds_umbrella.h $(CNDS_DIR)/shim.h | $(BUILD)
	@echo compiling NDS module
	$(SWIFTC) $(SWIFTFLAGS) -module-name NDS -parse-as-library \
		-emit-module -emit-module-path $(BUILD)/NDS.swiftmodule \
		-c $(NDS_SRC) -o $@

$(BUILD)/main.swift.o: $(SWIFT_SRC) $(BUILD)/NDS.o $(SWIFTDEPS) | $(BUILD)
	@echo compiling $(notdir $(SWIFT_SRC))
	$(SWIFTC) $(SWIFTFLAGS) $(ASSET_FLAGS) -module-name $(SWIFT_MODULE) -c $(SWIFT_SRC) -o $@
	@touch $@

$(BUILD)/shim.o: $(CNDS_DIR)/shim.c $(CNDS_DIR)/shim.h | $(BUILD)
	@echo $(notdir $<)
	$(CC) $(CFLAGS) -c $< -o $@

$(TARGET).elf: $(OFILES)
	@echo linking $(notdir $@)
	$(LD) $(LDFLAGS) $(OFILES) -Wl,--start-group $(SWIFT_LIBS) $(LIBS) -Wl,--end-group -o $@

$(TARGET).nds: $(TARGET).elf $(ARM7ELF) $(NITROFS_DEPS)
	@echo packaging $(notdir $@)
	$(NDSTOOL) -c $@ -9 $(TARGET).elf -7 $(ARM7ELF) \
		-b $(NDS_ICON) "$(NDS_TITLE);$(NDS_SUBTITLE);swift-nds" $(NDSTOOL_FS)

clean:
	@echo clean ...
	@rm -fr $(BUILD) $(TARGET).elf $(TARGET).nds $(TARGET).map
