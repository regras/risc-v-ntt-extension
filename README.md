# README

## Introdução

Este projeto implementa uma extensão do conjunto base de instruções do RISC-V 
para otimizar a operação de NTT (Number Theoretic Transform).

## Simulação

Para simular o sistema, é necessário possuir o seguinte ambiente instalado:

- RISC-V GNU Toolchain
- Icarus Verilog

Em seguida:

1. No arquivo de simulação, altere todos os campos que contêm `<>` pelos nomes:
   - do testbench desejado;
   - da rotina (programa) que será executada.

2. Na raiz do projeto, execute os comandos:

```
   cd ./sim
   chmod +x ./run_sh
   ./run_sh
```

A partir disso, a simulação será executada utilizando o testbench e a rotina
configurados.

## Implementação em FPGA

A implementação foi realizada em uma placa DE2i-150.

Para rodar a implementação desenvolvida em FPGA, siga os passos:

1. Instale o Quartus II 13.0.0 no computador.

2. Adicione o diretório `bin` do Quartus à variável de ambiente `QUARTUS_ROOTDIR`.

3. Acesse o arquivo `sof_download.bat`, localizado no diretório:

   quartus/download/sof_download.bat

4. Nesse arquivo, altere o valor que contém `<>` para o nome da imagem (`.sof`) 
   que será descarregada na FPGA.

5. Após a configuração, execute o arquivo `sof_download.bat`.  
   A imagem será programada na FPGA.

6. Garanta que o driver PCIe disponibilizado pela fabricante da placa esteja 
   instalado no host da placa de desenvolvimento.

7. Em seguida, mova o arquivo `app.c`, localizado em:

   quartus/linux_app/app.c

   para o host da placa de desenvolvimento.

8. No host, compile o arquivo `app.c` utilizando o `makefile` disponível no 
   mesmo diretório, executando o comando:

   make

9. Após a compilação, o executável gerado permitirá a interação com a FPGA por 
   meio da interface PCIe, utilizando o código-fonte presente em `app.c`.
