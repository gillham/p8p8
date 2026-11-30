; what the formatter leaves alone, and the lines that go on



other {
  /* a block comment
     of two lines */ ubyte x=1 /* in the middle */ +2

  ; fmt: off
  ubyte[] table = [ 1,  20,
                  300,   4 ]
  ; fmt: on
  float f=1.5e-3*-2.0
  const uword ADDRESS   = $c000     ; a comment that keeps its column
  const uword NEXT= $c001 ; one that gets two spaces
  if x==1                 ; first
                          ; and what follows it
     return
  x=a
    -b
  x = a+
      b
  if a==1
      and b==2 {
   x=3
  }
  else
  {
   x=4
  }
  do {
     x--
  }
  until x==0
  sub f()->ubyte,bool{return 1,true}
  sub g ( ubyte a ,uword b )
  {
  }
  alias p=txt.print
  on x goto(a,b)
  for i in arr via .next until i==0 { }
  n=^^Node:[1,2]
  x = if a>b then a else -b
  if x unroll 2 %asm {{
      nop
  }}
  x = a %b
  x = a%3
  call ( $c000 )
  call(x)
  @($d020)=x&$0f|lsb( ~x )<<2
  y=x as uword*2
  arr[ i+1 ]+=3
  when x {
      1 -> { }
      else -> return
  }

}
