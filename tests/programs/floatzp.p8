; Variables in the zero page of a program with floating point: the routines that do the
; arithmetic (on a Commodore the ROM's) must not write to a cell that the compiler gave to a
; variable.  As many byte variables as a zero page may hold get values, the floating point
; library works, and the variables must still have their values.  (The C64's list of free
; cells had $07, $0d, $14-$15, $47 and $4e-$52 in it, which the ROM writes to.)
%import textio
%import floats

main {
    ubyte @zp v0
    ubyte @zp v1
    ubyte @zp v2
    ubyte @zp v3
    ubyte @zp v4
    ubyte @zp v5
    ubyte @zp v6
    ubyte @zp v7
    ubyte @zp v8
    ubyte @zp v9
    ubyte @zp v10
    ubyte @zp v11
    ubyte @zp v12
    ubyte @zp v13
    ubyte @zp v14
    ubyte @zp v15
    ubyte @zp v16
    ubyte @zp v17
    ubyte @zp v18
    ubyte @zp v19
    ubyte @zp v20
    ubyte @zp v21
    ubyte @zp v22
    ubyte @zp v23
    ubyte @zp v24
    ubyte @zp v25
    ubyte @zp v26
    ubyte @zp v27
    ubyte @zp v28
    ubyte @zp v29
    ubyte @zp v30
    ubyte @zp v31
    ubyte @zp v32
    ubyte @zp v33
    ubyte @zp v34
    ubyte @zp v35
    ubyte @zp v36
    ubyte @zp v37
    ubyte @zp v38
    ubyte @zp v39
    ubyte @zp v40
    ubyte @zp v41
    ubyte @zp v42
    ubyte @zp v43
    ubyte @zp v44
    ubyte @zp v45
    ubyte @zp v46
    ubyte @zp v47
    ubyte @zp v48
    ubyte @zp v49
    ubyte @zp v50
    ubyte @zp v51
    ubyte @zp v52
    ubyte @zp v53
    ubyte @zp v54
    ubyte @zp v55
    ubyte @zp v56
    ubyte @zp v57
    ubyte @zp v58
    ubyte @zp v59
    ubyte @zp v60
    ubyte @zp v61
    ubyte @zp v62
    ubyte @zp v63
    ubyte @zp v64
    ubyte @zp v65
    ubyte @zp v66
    ubyte @zp v67
    ubyte @zp v68
    ubyte @zp v69
    ubyte @zp v70
    ubyte @zp v71

    sub start() {
        float a = 2.5
        float b = -7.25
        float c
        ubyte ub = 200
        uword uw = 50000
        word sw = -1234
        ubyte wrong = 0

        v0 = 11
        v1 = 48
        v2 = 85
        v3 = 122
        v4 = 159
        v5 = 196
        v6 = 233
        v7 = 19
        v8 = 56
        v9 = 93
        v10 = 130
        v11 = 167
        v12 = 204
        v13 = 241
        v14 = 27
        v15 = 64
        v16 = 101
        v17 = 138
        v18 = 175
        v19 = 212
        v20 = 249
        v21 = 35
        v22 = 72
        v23 = 109
        v24 = 146
        v25 = 183
        v26 = 220
        v27 = 6
        v28 = 43
        v29 = 80
        v30 = 117
        v31 = 154
        v32 = 191
        v33 = 228
        v34 = 14
        v35 = 51
        v36 = 88
        v37 = 125
        v38 = 162
        v39 = 199
        v40 = 236
        v41 = 22
        v42 = 59
        v43 = 96
        v44 = 133
        v45 = 170
        v46 = 207
        v47 = 244
        v48 = 30
        v49 = 67
        v50 = 104
        v51 = 141
        v52 = 178
        v53 = 215
        v54 = 1
        v55 = 38
        v56 = 75
        v57 = 112
        v58 = 149
        v59 = 186
        v60 = 223
        v61 = 9
        v62 = 46
        v63 = 83
        v64 = 120
        v65 = 157
        v66 = 194
        v67 = 231
        v68 = 17
        v69 = 54
        v70 = 91
        v71 = 128

        c = (ub as float) + (uw as float) + (sw as float)
        c = c * a / b - a
        ub = a as ubyte
        uw = (a * 1000) as uword
        sw = (b * 100) as word
        c = floats.sin(a) + floats.cos(a) + floats.tan(a) + floats.atan(a)
        c += floats.ln(a) + floats.log2(a) + sqrt(a) + floats.pow(a, 3.0)
        c += floats.floor(b) + floats.ceil(b) + floats.round(b) + abs(b)
        c += floats.rad(a) + floats.deg(a)
        c += floats.parse("3.14159")
        if a < b or a == b
            c += 1
        txt.print_f(floats.floor(c * 100))
        txt.nl()
        txt.print_ub(ub)
        txt.spc()
        txt.print_uw(uw)
        txt.spc()
        txt.print_w(sw)
        txt.nl()

        if v0 != 11
            wrong++
        if v1 != 48
            wrong++
        if v2 != 85
            wrong++
        if v3 != 122
            wrong++
        if v4 != 159
            wrong++
        if v5 != 196
            wrong++
        if v6 != 233
            wrong++
        if v7 != 19
            wrong++
        if v8 != 56
            wrong++
        if v9 != 93
            wrong++
        if v10 != 130
            wrong++
        if v11 != 167
            wrong++
        if v12 != 204
            wrong++
        if v13 != 241
            wrong++
        if v14 != 27
            wrong++
        if v15 != 64
            wrong++
        if v16 != 101
            wrong++
        if v17 != 138
            wrong++
        if v18 != 175
            wrong++
        if v19 != 212
            wrong++
        if v20 != 249
            wrong++
        if v21 != 35
            wrong++
        if v22 != 72
            wrong++
        if v23 != 109
            wrong++
        if v24 != 146
            wrong++
        if v25 != 183
            wrong++
        if v26 != 220
            wrong++
        if v27 != 6
            wrong++
        if v28 != 43
            wrong++
        if v29 != 80
            wrong++
        if v30 != 117
            wrong++
        if v31 != 154
            wrong++
        if v32 != 191
            wrong++
        if v33 != 228
            wrong++
        if v34 != 14
            wrong++
        if v35 != 51
            wrong++
        if v36 != 88
            wrong++
        if v37 != 125
            wrong++
        if v38 != 162
            wrong++
        if v39 != 199
            wrong++
        if v40 != 236
            wrong++
        if v41 != 22
            wrong++
        if v42 != 59
            wrong++
        if v43 != 96
            wrong++
        if v44 != 133
            wrong++
        if v45 != 170
            wrong++
        if v46 != 207
            wrong++
        if v47 != 244
            wrong++
        if v48 != 30
            wrong++
        if v49 != 67
            wrong++
        if v50 != 104
            wrong++
        if v51 != 141
            wrong++
        if v52 != 178
            wrong++
        if v53 != 215
            wrong++
        if v54 != 1
            wrong++
        if v55 != 38
            wrong++
        if v56 != 75
            wrong++
        if v57 != 112
            wrong++
        if v58 != 149
            wrong++
        if v59 != 186
            wrong++
        if v60 != 223
            wrong++
        if v61 != 9
            wrong++
        if v62 != 46
            wrong++
        if v63 != 83
            wrong++
        if v64 != 120
            wrong++
        if v65 != 157
            wrong++
        if v66 != 194
            wrong++
        if v67 != 231
            wrong++
        if v68 != 17
            wrong++
        if v69 != 54
            wrong++
        if v70 != 91
            wrong++
        if v71 != 128
            wrong++
        txt.print_ub(wrong)
        txt.print(" variables changed\n")
    }
}
