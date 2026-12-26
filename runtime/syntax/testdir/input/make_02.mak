# Makefile conditional folding test
ifeq ($(DEBUG),1)
CFLAGS += -g
else
CFLAGS += -O2
endif

ifdef USE_SSL
  ifdef OPENSSL
    LIBS += -lssl -lcrypto
  else
    LIBS += -lgnutls
  endif
else ifndef NO_NET
  LIBS += -lnet
else
  LIBS += -lnone
endif

define greet
  @echo "hello $(1)"
endef

ifneq ($(OS),Windows_NT)
  CHECK = test
else
  CHECK = check
endif

ifeq ($(OS),Linux)
ifneq ($(ARCH),arm)
LIBS += -ldl
else
LIBS += -latomic
endif
endif

all:
	$(call greet,world)
	$(CHECK) -f config.mk
