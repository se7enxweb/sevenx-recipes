import os,socketserver,sys
F=sys.argv[1]; os.umask(0o022); open(F,"w").close()
class H(socketserver.StreamRequestHandler):
    def handle(self):
        w=lambda x:self.wfile.write(x.encode()+b"\r\n"); w("220 sink"); data=False; to=[]; body=[]
        for l in self.rfile:
            l=l.rstrip(b"\r\n"); u=l.upper()
            if data:
                if l==b".":
                    data=False; w("250 ok")
                    with open(F,"a") as f: f.write(" ".join(to)+"\n")
                    open(F+".mail","ab").write(b"\n".join(body)+b"\n"); body=[]; to=[]
                else: body.append(l)
                continue
            if u==b"DATA": data=True; w("354 go")
            elif u==b"QUIT": w("221 bye"); return
            else:
                if u.startswith(b"RCPT TO:"): to.append(l[8:].split(b">")[0].strip(b" <").decode())
                w("250 ok")
socketserver.ThreadingTCPServer.allow_reuse_address=True
socketserver.ThreadingTCPServer(("127.0.0.1",25),H).serve_forever()
