# email-validation.org Objective-C SDK. Plain make with Apple clang (Xcode or the Command Line Tools), macOS only.
#
#   make           the static library build/libEmailValidationObjC.a
#   make clean

VERSION := 1.0.0
CC := xcrun clang
BUILD ?= build
MIN_MACOS ?= 11.0

WARN := -Wall -Wextra -Wpedantic -Wshadow -Wstrict-prototypes -Wmissing-prototypes -Wconversion \
        -Wno-sign-conversion -Wformat=2 -Wundef -Wimplicit-fallthrough \
        -Wobjc-missing-property-synthesis -Wno-objc-missing-property-synthesis -Wobjc-property-no-attribute \
        -Wno-gnu-conditional-omitted-operand -Wno-gnu-statement-expression-from-macro-expansion -Wincomplete-implementation -Wprotocol -Wundeclared-selector -Wunguarded-availability-new \
        -Wnon-modular-include-in-framework-module -Wdeprecated-declarations
OBJCFLAGS := -x objective-c -std=gnu11 -fobjc-arc -fmodules -mmacosx-version-min=$(MIN_MACOS) $(WARN) -Iinclude -Isrc
LIBS := -framework Foundation

SRC := $(wildcard src/*.m)
HEADERS := $(wildcard include/EmailValidationObjC/*.h) src/EVAInternal.h
OBJ := $(SRC:src/%.m=$(BUILD)/obj/%.o)

.PHONY: all lib clean

all: lib

lib: $(BUILD)/libEmailValidationObjC.a

$(BUILD)/obj/%.o: src/%.m $(HEADERS)
	@mkdir -p $(dir $@)
	$(CC) $(OBJCFLAGS) -O2 -g -c $< -o $@

$(BUILD)/libEmailValidationObjC.a: $(OBJ)
	rm -f $@
	ar rcs $@ $^

clean:
	rm -rf $(BUILD)

# The tests and the format check (make test, make check-format) live in tests/, which the release does not carry.
-include tests/tests.mk
