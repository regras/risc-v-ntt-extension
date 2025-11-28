#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <memory.h>
#include "PCIE.h"
#include <time.h>



static uint64_t now_ns(void){
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}

#define DEMO_PCIE_USER_BAR			PCIE_BAR0
#define DEMO_PCIE_MEM_ADDR			0x20000
#define DEMO_PCIE_TRIGGER_ADDR  	0x400    
#define DEMO_PCIE_STATUS_ADDR   	0x400  
#define DEMO_PCIE_CYCLE_LO_ADDR   (DEMO_PCIE_STATUS_ADDR + 4) 
#define DEMO_PCIE_CYCLE_HI_ADDR   (DEMO_PCIE_STATUS_ADDR + 8) 


#define MEM_SIZE			(128*1024) //128KB



typedef enum{
	MENU_TRIGGER = 0,
	MENU_READ_STATUS,
    MENU_READ_REGISTER,
	MENU_READ_DMA,
    MENU_RUN_AND_READ,
	MENU_RUN_SEQUENCE,
	MENU_QUIT = 99
}MENU_ID;

void UI_ShowMenu(void){
	printf("==============================\r\n");
	printf("[%d]: Enviar trigger \r\n", MENU_TRIGGER);
	printf("[%d]: Ler status   \r\n", MENU_READ_STATUS);
    printf("[%d]: Ler ciclos   \r\n", MENU_READ_REGISTER);
    printf("[%d]: Ler DMA \r\n", MENU_READ_DMA);
    printf("[%d]: Executar e ler rotina\r\n", MENU_RUN_AND_READ);
	printf("[%d]: Executar rotina\r\n", MENU_RUN_SEQUENCE);
	printf("[%d]: Quit\r\n", MENU_QUIT);
	printf("Please input your selection:");
}

int UI_UserSelect(void){
	int nSel;
	scanf("%d",&nSel);
	return nSel;
}

BOOL SendTrigger(PCIE_HANDLE hPCIe) {
    BOOL bPass;
    DWORD data = 1;
    const PCIE_LOCAL_ADDRESS addr = DEMO_PCIE_TRIGGER_ADDR;

    bPass = PCIE_Write32(hPCIe, DEMO_PCIE_USER_BAR, addr, data);
    if (bPass) {
        printf("Trigger enviado: addr=0x%08X, data=0x%08X\r\n",
               (unsigned)addr, (unsigned)data);
    } else {
        printf("Falha ao enviar trigger em addr=0x%08X\r\n", (unsigned)addr);
    }
    return bPass;
}

BOOL ReadStatus(PCIE_HANDLE hPCIe,  DWORD *out_status) {
    BOOL bPass;
    DWORD data = 0;
    const PCIE_LOCAL_ADDRESS addr = DEMO_PCIE_STATUS_ADDR;

    bPass = PCIE_Read32(hPCIe, DEMO_PCIE_USER_BAR, addr, &data);
    if (bPass) {
		if (out_status) *out_status = data;

    } else {
        printf("Falha ao ler STATUS em addr=0x%08X\r\n", (unsigned)addr);
    }
    return bPass;
}

BOOL PrintStatus(PCIE_HANDLE hPCIe) {
	DWORD status = 0;

	if (!ReadStatus(hPCIe, &status)) return FALSE;
    printf("STATUS lido: 0x%08X (bit0=%u)\r\n",
               (unsigned)status, (unsigned)(status & 1u));

	return TRUE;
}

BOOL ReadCycles64(PCIE_HANDLE hPCIe, uint64_t *out_cycles) {
    BOOL ok;
    DWORD lo, hi;

    ok = PCIE_Read32(hPCIe, DEMO_PCIE_USER_BAR, DEMO_PCIE_CYCLE_LO_ADDR, &lo);
    if (!ok) {
        printf("Falha ao ler CYCLES_LO\r\n");
        return FALSE;
    }

    ok = PCIE_Read32(hPCIe, DEMO_PCIE_USER_BAR, DEMO_PCIE_CYCLE_HI_ADDR, &hi);
    if (!ok) {
        printf("Falha ao ler CYCLES_HI\r\n");
        return FALSE;
    }

    *out_cycles = ((uint64_t)hi << 32) | (uint64_t)lo;
    return TRUE;
}

BOOL PrintCycles64(PCIE_HANDLE hPCIe) {
    uint64_t cycles = 0;
    if (!ReadCycles64(hPCIe, &cycles)) return FALSE;

    printf("CYCLES (64 bits): %llu ciclos\r\n",
           (unsigned long long)cycles);

    printf("lido: 0x%016llX\n", (unsigned long long) cycles);

    return TRUE;
}


static BOOL DMA_READ(PCIE_HANDLE hPCIe){
    BOOL ok = TRUE;
    DWORD result_len = 0;
	DWORD addr;
	printf("Digite o endereço hexadecimal a ser lido: 0x");
	scanf("%x", &addr);

	result_len = 960;
    char *pHost = (char*)malloc(result_len);
    if (!pHost){ printf("malloc(%u) falhou\n", (unsigned)result_len); return FALSE; }

    ok = PCIE_DmaRead(hPCIe, addr+DEMO_PCIE_MEM_ADDR, pHost, result_len);
    if (!ok){
        printf("PCIE_DmaRead falhou (len=%u)\n", (unsigned)result_len);
        free(pHost);
        return FALSE;
    }

    {
        const unsigned max_dump = result_len;
        unsigned i;
        printf("Resultado (primeiros %u bytes):\n", max_dump);
        for (i = 0; i < max_dump; i++){
            if ((i % 16) == 0) printf("%04x: ", i);
            printf("%02x ", (unsigned char)pHost[i]);
            if ((i % 16) == 15 || i+1 == max_dump) printf("\n");
        }
        printf("DMA OK: %u bytes lidos da FPGA @0x%08x\n", (unsigned)result_len, (unsigned)DEMO_PCIE_MEM_ADDR);
    }
    free(pHost);
    return TRUE;
}


static BOOL RunSequence(PCIE_HANDLE hPCIe){
    const DWORD TARGET_DONE = 4;
    const size_t N_WORDS = 256;
    const size_t N_BYTES = N_WORDS * 4;
    uint64_t t0_ns;
    uint64_t t1_ns;

    DWORD status = 0;

    if (!ReadStatus(hPCIe, &status)) return FALSE;
    if (status == 0){
        if (!SendTrigger(hPCIe)) return FALSE;
		t0_ns = now_ns();
    } else {
        printf("STATUS inicial = 0x%08X (diferente de 0).\r\n", (unsigned)status);
		return FALSE;
    }

    {
        int spins = 0;
        BOOL ok;
        do {
            ok = ReadStatus(hPCIe, &status);
            if (!ok) return FALSE;
            if (status == TARGET_DONE) 
			{
				t1_ns = now_ns();
				break;
			}
            spins++;
        } while (1);
		double elapsed_us = (double)(t1_ns - t0_ns) / 1000.0;
		double elapsed_ms = elapsed_us / 1000.0;
    	printf("DONE recebido (STATUS==%u). Tempo decorrido: %.0f us (%.3f ms)\n",
           	(unsigned)TARGET_DONE, elapsed_us, elapsed_ms);
    }

    return TRUE;
}

static BOOL RunAndReadSequence(PCIE_HANDLE hPCIe){
    const DWORD TARGET_DONE = 4;
    const size_t N_WORDS = 256;
    const size_t N_BYTES = N_WORDS * 4;
    uint64_t t0_ns;
    uint64_t t1_ns;

    DWORD status = 0;
    DWORD addr = 0;

    printf("Digite o endereco dos dados: 0x");
    if (scanf("%x", &addr) != 1){
        printf("Entrada inválida.\n");
        return FALSE;
    }

    if (!ReadStatus(hPCIe, &status)) return FALSE;
    if (status == 0){
        if (!SendTrigger(hPCIe)) return FALSE;
		t0_ns = now_ns();
    } else {
        printf("STATUS inicial = 0x%08X (diferente de 0).\r\n", (unsigned)status);
		return FALSE;
    }

    {
        int spins = 0;
        BOOL ok;
        do {
            ok = ReadStatus(hPCIe, &status);
            if (!ok) return FALSE;
            if (status == TARGET_DONE) 
			{
				t1_ns = now_ns();
				break;
			}
            spins++;
        } while (1);
		double elapsed_us = (double)(t1_ns - t0_ns) / 1000.0;
		double elapsed_ms = elapsed_us / 1000.0;
    	printf("DONE recebido (STATUS==%u). Tempo decorrido: %.0f us (%.3f ms)\n",
           	(unsigned)TARGET_DONE, elapsed_us, elapsed_ms);
    }

    uint8_t *buf = (uint8_t*)malloc(N_BYTES);
    if (!buf){
        printf("malloc(%zu) falhou\n", N_BYTES);
        return FALSE;
    }

    {
        BOOL ok = PCIE_DmaRead(hPCIe, addr + DEMO_PCIE_MEM_ADDR, (void*)buf, (DWORD)N_BYTES);
        if (!ok){
            printf("PCIE_DmaRead falhou (len=%u) @0x%08X\n", (unsigned)N_BYTES, (unsigned)(addr + DEMO_PCIE_MEM_ADDR));
            free(buf);
            return FALSE;
        }
    }

    printf("Leitura de %zu palavras de 32 bits (addr efetivo 0x%08X):\n",
           N_WORDS, (unsigned)(addr + DEMO_PCIE_MEM_ADDR));
    size_t i;
    for (i = 0; i < N_WORDS; i++){
        uint32_t w =  ((uint32_t)buf[4*i + 0])
                    | ((uint32_t)buf[4*i + 1] << 8)
                    | ((uint32_t)buf[4*i + 2] << 16)
                    | ((uint32_t)buf[4*i + 3] << 24);
        printf("[%03zu] 0x%08X (%10u)   ", i, w, w);
        if(i%4 == 0){
            printf("\n");
        }
    }

    free(buf);
    return TRUE;
}



int main(void)
{
	void *lib_handle;
	PCIE_HANDLE hPCIE;
	BOOL bQuit = FALSE;
	int nSel;

	printf("== Terasic: PCIe Demo Program ==\r\n");

	lib_handle = PCIE_Load();
	if (!lib_handle){
		printf("PCIE_Load failed!\r\n");
		return 0;
	}

	hPCIE = PCIE_Open(0,0,0);
	if (!hPCIE){
		printf("PCIE_Open failed\r\n");
	}else{
		while(!bQuit){
			UI_ShowMenu();
			nSel = UI_UserSelect();
			switch(nSel){	
                case MENU_TRIGGER:
                    SendTrigger(hPCIE);
                    break;
                case MENU_READ_STATUS:
                    PrintStatus(hPCIE);
                    break;
                case MENU_READ_REGISTER:
                    PrintCycles64(hPCIE);
                    break;
				case MENU_READ_DMA:
					DMA_READ(hPCIE);
					break;
                case MENU_RUN_AND_READ:
                    RunAndReadSequence(hPCIE);
                    break;
                case MENU_RUN_SEQUENCE:
                    RunSequence(hPCIE);
                    break;
				case MENU_QUIT:
					bQuit = TRUE;
					printf("Bye!\r\n");
					break;
				default:
					printf("Invalid selection\r\n");
			} 

		}

		PCIE_Close(hPCIE);

	}


	PCIE_Unload(lib_handle);
	return 0;
}
