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


    .equ INVERSE_SCALAR, 2807  # to_mont(2^-1,q)
    .equ N,     256               # tamanho do vetor de teste
    .equ Q,     3329
    .equ R2MODQ,1353
    .equ QPRIME,3327 
    .equ RLOG, 16 
    .equ RMASK, 0xFFFF


_start:
    li   sp, 16*1024                                     

    li   s11, Q
    li   a4, RMASK
    li   a2, QPRIME 
    li   s8, R2MODQ
    li   s9,  1
    li   a6, INVERSE_SCALAR

    la      t5, A            # t5 = &A[0]
    li      t6, N            # contador




conv_loop:
    lw      t0, 0(t5)        # t0 = A[i]
    xmulq   t0, t0, s8       # t0 = A[i] * R^2  (-> A[i]*R)
    sw      t0, 0(t5)        # A[i] <- t0
    addi    t5, t5, 4        # avança p/ próximo coeficiente (.word = 4 bytes)
    addi    t6, t6, -1
    bnez    t6, conv_loop


    # Bases fixas
    la      s5, A            # &A[0]
    la      s6, ZETAS        # &ZETAS[0]

    # Estágio inicial
    li      s0, 2            # meio
    li      s1, 4            # len
    li      s2, 64            # blocos
    li      s10, 2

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

    xaddq  t5, t0, t1     
    xmulq  t5, t5, a6       # a = (a+b)*2^-1
    xsubq  t6, t0, t1
    xmulq  t6, t6, a5       # b = (a-b)*2^-1*zeta^-1

    sw      t5, 0(t3)        # a[j] = a
    sw      t6, 0(t4)        # a[j+meio] = b

    addi    s7, s7, 1           # atualiza indice
    blt     s7, s0, pair_loop   # loop enquanto indice < meio 

    addi    s3, s3, 1           # atualiza bloco

    blt     s3, s2, block_loop  # loop enquanto bloco < quantidade de blocos

    # Próximo estágio
    slli    s0, s0, 1        # meio >>= 1
    slli    s1, s1, 1        # len  >>= 1
    srli    s2, s2, 1        # blocos <<= 1
    addi    s10, s10, 1

    # para n=8: roda com meio=4 e depois meio=2; quando meio=1, encerra
    li      t0, N
    blt     s0, t0, stage_loop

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
    .word 3184, 1311, 322, 728, 858, 2422, 1987, 896, 1154, 808, 2369, 2452, 2720, 1008, 2982, 2486, 563, 2610, 791, 2456, 1883, 2482, 650, 3037, 652, 3019, 1856, 1977, 1656, 1712, 593, 3073, 2235, 780, 118, 975, 372, 1276, 1010, 387, 2022, 419, 2650, 2293, 2319, 2828, 1948, 2364, 1138, 1699, 1258, 2543, 1210, 2619, 2178, 2429, 1739, 2624, 1145, 1063, 1732, 2509, 3176, 3091, 1649, 3310, 3247, 1900, 2572, 739, 2476, 1101, 1293, 247, 3073, 755, 108, 2538, 1135, 3008, 2673, 799, 1947, 2279, 3139, 817, 1393, 2611, 2750, 338, 1214, 1024, 2088, 2904, 2998, 533, 2447, 1901, 2491, 1736, 856, 2501, 778, 1519, 2540, 1995, 460, 2478, 593, 1774, 1100, 210, 1567, 416, 1159, 130, 3247, 2332, 768, 114, 1180, 2634, 1105, 2122, 383, 3263, 340, 2210, 2030, 395, 2313, 2522, 280, 76, 2814, 2157, 263, 3012, 724, 2772, 2654, 2333, 2275, 1080, 2829, 335, 2305, 1919, 2972, 1660, 2821, 521, 369, 2781, 125, 2671, 863, 2217, 1577, 2803, 53, 1821, 2945, 1965, 1397, 505, 297, 3025, 3309, 685, 1737, 852, 2093, 2876, 1275, 2209, 2299, 2356, 1550, 2484, 126, 1672, 2076, 2734, 2298, 2793, 701, 1909, 264, 2187, 560, 597, 3147, 1061, 1928, 74, 1046, 38, 3263, 3134, 509, 3152, 2883, 2024, 1897, 1206, 1564, 1378, 2629, 1469, 875, 1643, 1780, 2040, 799, 1015, 1562, 3093, 3156, 3217, 2604, 113, 2386, 1578, 2198, 385, 1494, 3029, 2759, 1368, 1797, 3140, 2955, 1702, 1834, 1682, 3142, 2522, 833, 949, 265, 508, 2718, 2815, 2132, 860, 2959, 2664, 2589, 1090, 2904, 1848, 164, 2186, 2907, 2337
    
ZETAS:
    .word 2515, 2568, 730, 2850, 1169, 2831, 154, 54, 3090, 435, 427, 755, 2932, 639, 765, 2257, 2494, 2258, 3219, 437, 2332, 2720, 68, 2272, 3137, 2397, 2307, 2668, 3024, 1363, 1116, 1256, 1702, 78, 1500, 3120, 1490, 436, 3007, 795, 1105, 301, 923, 2053, 1738, 1085, 2940, 123, 838, 2542, 230, 1810, 1782, 1576, 1371, 3118, 1612, 2554, 1229, 2290, 1243, 1387, 3114, 2216, 2302, 1326, 2197, 3105, 2027, 754, 1184, 199, 2140, 1788, 2375, 1611, 2914, 1800, 45, 2091, 930, 3266, 581, 809, 333, 160, 4, 3071, 772, 141, 919, 2311, 1157, 276, 3003, 1053, 2450, 1767, 1459, 771, 3025, 2963, 1156, 2005, 65, 801, 2600, 2079, 1473, 3197, 2327, 1378, 2595, 737, 601, 2848, 3238, 876, 3018, 1750, 3228, 1521, 2618, 918, 2423, 1844, 379