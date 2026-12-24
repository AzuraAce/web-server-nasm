main: main.o
	ld -o main main.o
main.o:
	nasm -felf64 main.asm
