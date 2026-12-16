%import textio
%import rp6502_net
%import rp6502_process
%zeropage basicsafe

; rp6502_net on a Picocomputer 6502 with Wi-Fi: not part of a suite (the emulator has
; no network), to be run by hand on the machine.  It asks a web server for its front
; page over plain HTTP and prints what comes until the server closes.
;
;   load nettest.rp6502                     (example.com, port 80)
;   load nettest.rp6502 myserver.lan 8080   (another host and port)
;
; It should print "connected", the server's answer (headers, then a page), and
; "closed by the other side after N bytes".
main {
    ubyte[200] buffer
    str request = "GET / HTTP/1.0\r\nHost: "

    sub start() {
        uword host = "example.com"
        uword port = 80
        if rp6502_process.args() >= 2
            host = rp6502_process.arg(1)
        if rp6502_process.args() >= 3
            port = conv.str2uword(rp6502_process.arg(2))
        if not rp6502_net.available() {
            txt.print("no network in this machine\n")
            return
        }
        txt.print("connecting to ")
        txt.print(host)
        txt.chrout(':')
        txt.print_uw(port)
        txt.nl()
        ubyte c = rp6502_net.connect(host, port)
        if c == rp6502_net.NONE {
            txt.print("not connected: ")
            txt.print_ub(rp6502_net.last_error)
            txt.nl()
            return
        }
        txt.print("connected\n")
        bool sent = rp6502_net.send_all(c, &request, len(request))
        sent = sent and rp6502_net.send_all(c, host, strings.length(host))
        sent = sent and rp6502_net.send_all(c, "\r\n\r\n", 4)
        if not sent
            txt.print("could not send the request\n")
        uword total = 0
        uword idle = 0
        repeat {
            uword got = rp6502_net.recv(c, &buffer, 200)
            if got != 0 {
                idle = 0
                total += got
                uword k
                for k in 0 to got - 1 {
                    if buffer[k] != 13
                        txt.chrout(buffer[k])
                }
            }
            else {
                if not rp6502_net.connected(c) {
                    txt.print("\nclosed by the other side after ")
                    break
                }
                idle++
                if idle == 1200 {
                    txt.print("\nnothing more for 20 seconds, after ")
                    break
                }
                sys.waitvsync()
            }
        }
        txt.print_uw(total)
        txt.print(" bytes\n")
        rp6502_net.close(c)
    }
}
