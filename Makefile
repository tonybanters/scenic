.POSIX:
MAKEFLAGS += --no-builtin-rules
MAKEFLAGS += --no-print-directory

BIN := scn

CC ?= cc

# Target C library: glibc (default) or musl.
# With LIBC=musl the musl-gcc wrapper is used, unless CC was set explicitly.
LIBC ?= glibc

ifeq ($(LIBC),musl)
    ifeq ($(origin CC),default)
        CC := musl-gcc
    endif
else ifneq ($(LIBC),glibc)
    $(error unknown LIBC '$(LIBC)': expected 'glibc' or 'musl')
endif

CFLAGS := -std=c99
CFLAGS += -D_POSIX_C_SOURCE=200809L
CFLAGS += -O2

CFLAGS += -Wall -Wextra
CFLAGS += -Wpedantic
CFLAGS += -Wshadow
CFLAGS += -Wconversion
CFLAGS += -Wmissing-prototypes
CFLAGS += -Wstrict-prototypes
CFLAGS += -Wno-unused-parameter
CFLAGS += -Wstrict-aliasing=2

LDFLAGS ?=
LDLIBS += -lcurl

INCLUDES := -I include -I src -I pkgs

# libcurl: glibc uses the host pkg-config. musl must not pick up host glibc
# headers, so it needs a musl-built libcurl given via CURL_PREFIX.
ifeq ($(LIBC),glibc)
INCLUDES += $(shell pkg-config --cflags libcurl)
else
ifndef CURL_PREFIX
$(error LIBC=musl needs CURL_PREFIX=<prefix of a musl-built libcurl>, or use: nix build .#scn-musl)
endif
INCLUDES += -I$(CURL_PREFIX)/include
LDFLAGS  += -L$(CURL_PREFIX)/lib
# A TLS-enabled static libcurl needs its crypto libs; curl-config lists them.
LDLIBS   := $(shell $(CURL_PREFIX)/bin/curl-config --static-libs)
endif

PROFILE ?= release
ifeq ($(PROFILE),release)
    CFLAGS += -DNEBUG -fomit-frame-pointer
else
    CFLAGS += -g3
    CFLAGS += -DDEBUG_MODE
endif

ifdef SANITIZE
    PROFILE := sanitize
    CFLAGS  += -fsanitize=address,undefined -fno-omit-frame-pointer
    LDFLAGS += -fsanitize=address,undefined
endif

ifdef USE_LOCAL_DIRS
CFLAGS += -DUSE_LOCAL_DIRS
endif

# Separate build dirs per libc and profile, so objects never mix.
BUILD_DIR := .build/$(LIBC)/$(PROFILE)

SRC_FILES := $(shell find src -name '*.c')

PKG_FILES := $(shell find pkgs -name '*.c')
CONFIG_FILE ?= etc-example/config.c

ALL_SRCS  = $(SRC_FILES) $(PKG_FILES) $(CONFIG_FILE)
OBJ_FILES = $(patsubst %.c,$(BUILD_DIR)/%.o,$(ALL_SRCS))
DEP_FILES = $(OBJ_FILES:.o=.d)

RM ?= rm --force

.PHONY: all clean fclean re switch debug

.NOTPARALLEL: all
all: $(BIN)

$(BIN): $(OBJ_FILES)
	$(CC) $(LDFLAGS) -o $@ $^ $(LDLIBS)

$(BUILD_DIR)/%.o: %.c
	@ mkdir -p $(@D)
	$(CC) $(CFLAGS) $(INCLUDES) -MMD -MP -c -o $@ $<

-include $(DEP_FILES)

clean:
	rm -rf .build

fclean: clean
	$(RM) $(BIN)

.NOTPARALLEL: re
re: fclean all

switch: $(BIN)
	./$(BIN) switch

debug:
	$(MAKE) all SANITIZE=1 PROFILE=1
