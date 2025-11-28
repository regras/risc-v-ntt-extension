riscv64-unknown-elf-gcc -march=rv32im -mabi=ilp32   -nostdlib -ffreestanding -Wl,-T,linker2.ld   -o teste.elf ../rotinas/<rotina>.S

riscv64-unknown-elf-objcopy -O binary teste.elf teste.bin
python3 ./makehex.py teste.bin 4096 > firmware.hex
iverilog -g2012 -o sim ../quartus/picorv32.v ../quartus/crypto.v system.v <testbench_correspondente>.v
vvp sim
