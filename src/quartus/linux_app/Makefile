TARGET = app

CFLAGS  = -g -Wall
LDFLAGS = -g -Wall
LDLIBS  = -ldl -lrt

build: $(TARGET)

app: app.o PCIE.o
	$(CC) $(LDFLAGS) $^ -o $@ $(LDLIBS)

%.o : %.c
	$(CC) $(CFLAGS) -c $< -o $@

.PHONY: clean
clean:
	rm -f $(TARGET) *.a *.o *~
