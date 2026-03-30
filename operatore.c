CC = gcc
CFLAGS = -std=c99 -Wpedantic -Wall -Wextra -Werror -Wvla -D_GNU_SOURCE
LDFLAGS = -lrt -pthread -lm

TARGETS = responsabile operatore cassiere utente
COMMON_OBJ = ipc_utils.o

all: $(TARGETS)

%.o: %.c common.h ipc_utils.h
	$(CC) $(CFLAGS) -c $< -o $@

responsabile: responsabile.o $(COMMON_OBJ)
	$(CC) $(CFLAGS) $^ -o $@ $(LDFLAGS)

operatore: operatore.o $(COMMON_OBJ)
	$(CC) $(CFLAGS) $^ -o $@ $(LDFLAGS)

cassiere: cassiere.o $(COMMON_OBJ)
	$(CC) $(CFLAGS) $^ -o $@ $(LDFLAGS)

utente: utente.o $(COMMON_OBJ)
	$(CC) $(CFLAGS) $^ -o $@ $(LDFLAGS)

clean:
	rm -f $(TARGETS) *.o

cleanall: clean
	ipcrm -a
	rm -f /dev/shm/mensa_*

.PHONY: all clean cleanall
