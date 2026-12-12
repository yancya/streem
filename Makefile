TARGET = bin/streem

ifeq (Windows_NT,$(OS))
TARGET:=$(TARGET).exe
endif

TESTS=$(wildcard examples/*.strm)

.PHONY : all test clean

all clean:
	$(MAKE) -C src $@

test : all
	$(TARGET) -c $(TESTS)
ifneq (Windows_NT,$(OS))
	$(MAKE) -C src ../bin/streem-io-test
	ruby test/io.rb $(TARGET) bin/streem-io-test
endif
