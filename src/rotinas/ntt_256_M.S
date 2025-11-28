    .section .text
    .globl _start


    .macro xmulq rd, rs1, rs2
        mul   a0, \rs1, \rs2    # T=a*b

        and   a1, a0, a4 
        mul   a1, a1, a2
        and   a1, a1, a4    # m=T*s11 mod R

        mul   a1, a1, s11
        add   a1, a1, a0
        srli  a1, a1, RLOG    # t = (m*q + T) / R

        sub   a0, a1, s11

        bgeu   a1, s11, 1f
        mv  \rd, a1
        j     2f
    1:
        mv  \rd, a0
    2:
    .endm

    .macro xaddq rd, rs1, rs2
        add     \rd, \rs1, \rs2          # sum
        bltu    \rd, s11, 1f            # if sum < Q -> done
        sub     \rd, \rd, s11           # else sum -= Q
    1:
    .endm

    .macro xsubq rd, rs1, rs2
        sub     \rd, \rs1, \rs2          # diff
        bgeu    \rs1, \rs2, 1f           # if rs1 >= rs2 -> done
        add     \rd, \rd, s11           # else diff += Q
    1:
    .endm


    .equ N,     256               # tamanho do vetor de teste
    .equ Q,     3329
    .equ R2MODQ,1353
    .equ QPRIME,3327 
    .equ RLOG, 16 
    .equ RMASK, 0xFFFF

_start:

    li   sp,  16*1024                                     
    li   s11, Q
    li   a4, RMASK
    li   a2, QPRIME 
    li   s8, R2MODQ
    li   s9,  1


    la      t5, A            # t5 = &A[0]
    li      t6, N            # contador


conv_loop:
    lw      t0, 0(t5)        # t0 = A[i]
    xmulq   t0, t0, s8       # t0 = A[i] * R^2  (-> A[i]*R)
    sw      t0, 0(t5)        # A[i] <- t0
    addi    t5, t5, 4        # avança p/ próximo coeficiente (.word = 4 bytes)
    addi    t6, t6, -1
    bnez    t6, conv_loop

    # -----------------------------------------------------
    # [B] NTT reduzida (2 estágios, DIF)
    # -----------------------------------------------------
    # Bases fixas
    la      s5, A            # &A[0]
    la      s6, ZETAS        # &ZETAS[0]

    # Estágio inicial
    li      s0, 128            # meio
    li      s1, 256            # len
    li      s2, 1            # blocos
    li      s10, 8

stage_loop:
    li      s3, 0            # bi = 0..blocos-1
block_loop:
    lw      a5, 0(s6)        # zeta_bloco = ZETAS[z_base + bi]
    addi    s6, s6, 4        # prepara para o próximo bloco

    sll     s4, s3, s10       # base = bi*len
    li      s7, 0            # j = 0..meio-1

pair_loop:
    # idx = base + j
    add     t1, s4, s7       # t1 =  base + indice
    slli    t2, t1, 2        # t2 = 4*(t1) -> endereço
    add     t3, s5, t2       # pU = &A[idx] s5 = base A

    add     t1, t1, s0       # t1 = t1 + meio
    slli    t2, t1, 2        # t2 = 4*(t1)
    add     t4, s5, t2       # pV = &A[idx+meio]

    lw      t0, 0(t3)        # u t3 = endereço primeira metade
    lw      t1, 0(t4)        # v t4 = endereço segunda metade

    xmulq   t2, t1, a5       # t = v*zeta
    xaddq   t5, t0, t2       # a = u+t
    xsubq   t6, t0, t2       # b = u-t

    sw      t5, 0(t3)        # a[j] = a
    sw      t6, 0(t4)        # a[j+meio] = b

    addi    s7, s7, 1           # atualiza indice
    blt     s7, s0, pair_loop   # loop enquanto indice < meio 

    addi    s3, s3, 1           # atualiza bloco

    blt     s3, s2, block_loop  # loop enquanto bloco < quantidade de blocos

    # Próximo estágio
    srli    s0, s0, 1        # meio >>= 1
    srli    s1, s1, 1        # len  >>= 1
    slli    s2, s2, 1        # blocos <<= 1
    addi    s10, s10, -1

    # para n=8: roda com meio=4 e depois meio=2; quando meio=1, encerra
    li      t0, 1
    bne     s0, t0, stage_loop

stage_end:  

    # -----------------------------------------------------
    # [C] (opcional) sair de Montgomery p/ inspecionar
    # -----------------------------------------------------
    la      t5, A
    li      t6, N

inverse_conv_loop:
    lw      t0, 0(t5)
    xmulq   t0, t0, s9
    sw      t0, 0(t5)
    addi    t5, t5, 4
    addi    t6, t6, -1
    bnez    t6, inverse_conv_loop

    ebreak

    .section .data
    .org 0x00000800
    .globl A
A:
    .word 297, 2576, 2179, 1461, 1441, 2858, 286, 2321, 670, 313, 1752, 3247, 2449, 2533, 2388, 2616, 1708, 426, 2795, 1499, 1665, 1234, 607, 3085, 2601, 2143, 1339, 2738, 1815, 1476, 1499, 756, 306, 1846, 2955, 212, 2857, 2755, 921, 2102, 550, 2523, 2332, 1180, 226, 3231, 1483, 2973, 2256, 2591, 2529, 647, 1211, 1553, 1657, 145, 1819, 513, 2474, 2273, 3071, 2479, 1220, 3220, 1367, 1084, 3014, 1233, 254, 1563, 2648, 630, 1541, 432, 2285, 1583, 1099, 755, 1879, 2229, 3130, 1455, 534, 2771, 2096, 2331, 323, 1039, 2556, 2770, 1448, 2679, 2801, 1289, 2989, 959, 797, 2272, 2119, 465, 2772, 665, 2679, 24, 2652, 2619, 2597, 2213, 1569, 2347, 922, 2599, 1849, 1527, 1683, 1893, 124, 465, 817, 381, 1463, 2225, 2178, 1568, 2846, 1881, 263, 2546, 1912, 2112, 1882, 1842, 301, 1861, 2646, 1011, 2006, 102, 1156, 1453, 3271, 714, 920, 1359, 3304, 2840, 115, 778, 2735, 194, 2848, 936, 3054, 977, 1445, 2203, 420, 1854, 1681, 2609, 3316, 2211, 1362, 1352, 1391, 2709, 1069, 555, 1112, 75, 353, 299, 2568, 2404, 2319, 1537, 2387, 536, 2998, 1667, 3122, 507, 1655, 2318, 1649, 1485, 553, 1268, 794, 1003, 2276, 2098, 2021, 1204, 3194, 291, 1140, 392, 1128, 3202, 1219, 3024, 1648, 2329, 1522, 885, 2544, 3226, 877, 2592, 869, 2386, 2626, 1495, 2453, 906, 263, 320, 1488, 3004, 424, 1517, 2343, 673, 2402, 1018, 2692, 1928, 1820, 588, 1542, 2851, 64, 2525, 1640, 2395, 2208, 1438, 1027, 2088, 466, 1944, 315, 2163, 2093, 281, 2521, 1384, 2619, 138, 597, 1644, 626, 1098, 2199, 481


ZETAS:
    .word 2571, 2970, 1812, 1493, 1422, 287, 202, 3158, 622, 1577, 182, 962, 2127, 1855, 1468, 573, 2004, 264, 383, 2500, 1458, 1727, 3199, 2648, 1017, 732, 608, 1787, 411, 3124, 1758, 1223, 652, 2777, 1015, 2036, 1491, 3047, 1785, 516, 3321, 3009, 2663, 1711, 2167, 126, 1469, 2476, 3239, 3058, 830, 107, 1908, 3082, 2378, 2931, 961, 1821, 2604, 448, 2264, 677, 2054, 2226, 430, 555, 843, 2078, 871, 1550, 105, 422, 587, 177, 3094, 3038, 2869, 1574, 1653, 3083, 778, 1159, 3182, 2552, 1483, 2727, 1119, 1739, 644, 2457, 349, 418, 329, 3173, 3254, 817, 1097, 603, 610, 1322, 2044, 1864, 384, 2114, 3193, 1218, 1994, 2455, 220, 2142, 1670, 2144, 1799, 2051, 794, 1819, 2475, 2459, 478, 3221, 3021, 996, 991, 958, 1869, 1522, 1628
