; mega65_music (a song and effects a frame at a time, by what mega65_audio was last given), the frame
; pacer, mega65.randomize, and text and numbers on the tile screen.
%import textio
%import mega65_tiles
%import mega65_music
%import mega65_random
%zeropage basicsafe

main {
    ubyte[] song = [
        2, 96,
        mega65_audio.WAVE_PULSE, 12, 3,     60, 2,  64, 2,  67, 4,  0, 2,   255,
        mega65_audio.WAVE_TRIANGLE, 15, 0,  36, 8,  43, 1,              255
    ]
    ubyte[] zap = [ $00,$40,15,  $00,$30,12,  $00,$20,128+9,  $00,$10,5,  0,0,255 ]
    ubyte[] boom = [ $00,$08,128+15,  $00,$06,128+10,  0,0,255 ]
    uword[60] log
    ubyte n

    sub put(uword v) {
        log[n] = v
        n++
    }

    sub start() {
        ubyte i
        ; ---- notes
        put(mega65_audio.note(69))              ; 440 Hz: 7382
        put(mega65_audio.note(60))
        put(mega65_audio.note(57))              ; an octave below 69
        put(999)
        ; ---- the song, a frame at a time (frame() is what tick() calls for each frame that passed)
        mega65_music.init()
        mega65_music.play(&song, false)
        mega65_music.frame()                    ; the first step: both tracks start
        put(mega65_audio.pitches[0])
        put(mega65_audio.volumes[0])
        put(mega65_audio.pitches[1])
        repeat 6
            mega65_music.frame()
        put(mega65_audio.volumes[0])            ; fell by one every 3 frames
        put(mega65_audio.volumes[1])            ; held
        ; an effect over it, and one of a lower rank that has to wait
        put(mega65_music.effect(0, &zap, 5) as ubyte)
        put(mega65_music.effect(0, &boom, 2) as ubyte)
        mega65_music.frame()
        put(mega65_audio.pitches[8])
        put(mega65_audio.volumes[8])
        mega65_music.frame()
        mega65_music.frame()
        put(mega65_audio.sounding[8])           ; the third frame is noise
        mega65_music.frame()
        mega65_music.frame()
        put(mega65_music.effect_playing(0) as ubyte)
        put(mega65_audio.sounding[8])
        put(mega65_music.effect(0, &boom, 2) as ubyte)
        put(999)
        ; to the song's end: track 0 is 10 steps of 6 frames at 60 a second (5 at 50)
        ubyte frames = 0
        while mega65_music.playing and frames < 200 {
            mega65_music.frame()
            frames++
        }
        put((frames + 12 >= 50 and frames + 12 <= 61) as ubyte)
        put(mega65_audio.sounding[0] | mega65_audio.sounding[1])
        ; over and over: still playing after as long again, and tick() by the picture's frames
        mega65_music.play(&song, true)
        repeat 150
            mega65_music.frame()
        put(mega65_music.playing as ubyte)
        mega65_music.tick()
        mega65.wait_frames(3)
        mega65_music.tick()
        mega65_music.stop()
        mega65_audio.sound_off()
        put(999)
        ; ---- the pacer
        void mega65.await_frame()
        put(mega65.await_frame())               ; 1: nothing was done in between
        mega65.wait_frames(3)
        ubyte passed = mega65.await_frame()
        put((passed >= 3 and passed <= 4) as ubyte)
        ubyte ticks = 0
        repeat 50
            ticks += mega65.await_ticks()
        put(mega65.frame_rate())
        put(ticks)                              ; 60 for 50 frames at 50 a second; 50 at 60
        put(999)
        ; ---- random numbers: seeded, so two runs of numbers differ
        mega65.randomize()
        uword a = math.rndw()
        mega65.randomize()
        uword b = math.rndw()
        put((a != b) as ubyte)
        put(999)
        ; ---- text and numbers on the tile screen
        mega65_tiles.init(40, 25)
        mega65_tiles.print(2, 1, "Score", 1)
        mega65_tiles.number(8, 1, 1234, 6, sc:'0', 7)
        mega65_tiles.number(8, 2, 7, 3, sc:' ', 7)
        mega65_tiles.number(8, 3, 0, 3, sc:' ', 7)
        put(mega65_tiles.cell_get(2, 1) + mega65_tiles.FIRST_CHARACTER)
        put(mega65_tiles.cell_get(3, 1) + mega65_tiles.FIRST_CHARACTER)
        for i in 8 to 13
            put(mega65_tiles.cell_get(i, 1) + mega65_tiles.FIRST_CHARACTER)
        for i in 8 to 10
            put(mega65_tiles.cell_get(i, 2) + mega65_tiles.FIRST_CHARACTER)
        put(mega65_tiles.cell_get(10, 3) + mega65_tiles.FIRST_CHARACTER)
        mega65_tiles.done()
        txt.cls()
        for i in 0 to n-1 {
            if log[i] == 999
                txt.nl()
            else {
                txt.print_uw(log[i])
                txt.spc()
            }
        }
    }
}
