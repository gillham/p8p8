%import textio
%zeropage basicsafe

main
{
	const ubyte WIDTH=40   ; the width
    &ubyte border = $d020
    ubyte[] data = [1,2,3,
           4,5,6]
    ^^Node head
    struct Node {
       ubyte value
       ^^Node next
    }
    enum Color { RED,
      GREEN, BLUE }

    sub start ()
    {

        ubyte x=-1+data[ 2 ]*3
        if x==3 and not(x>4)
            txt.print("a;b")  ; say it
        else
            txt.print( iso:"no" )
        if x<5 {
            x++
        }
        else if x>7
            x--
        else {
            x = x %3 + %101
        }
        when x {
            -1 -> x=0
            1,2 -> {
               x=5
            }
            else -> x = 9
        }
        for x in 0 to 10 step -2 { txt.chrout('a') }
        head^^.value = @($c000) + lsb(&data) as ubyte
        repeat { }
        x = foo(1,
                2)
        %asm {{
            lda  #0
    label:  rts
        }}


    }
    asmsub foo(ubyte a @ A, uword b @XY) clobbers (A) -> ubyte @A {
        %asm {{ rts }}
    }
}
