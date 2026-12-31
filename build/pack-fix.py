#!/usr/bin/env python3
import hashlib, struct, gzip
from pathlib import Path
TEMPLATE_SHA256="0847733dd046fced2a4c224136ed4fc0a20793fd33cf9589bd99ba37214f9bdc"
def check(x,why):
    if not x: raise ValueError(why)
def read(p): return Path(p).read_bytes()
def sha(b): return hashlib.sha256(b).hexdigest()
def sha1(b): return hashlib.sha1(b).digest()
def pad(data,align): return data+bytes(-len(data)%align)
def bootid(parts):
    h=hashlib.sha1()
    for a in (*parts,b''):
        h.update(a)
        h.update(struct.pack('<I',len(a)))
    return h.digest()
def parse_boot(b):
    check(len(b)==62914560 and b[:8]==b'ANDROID!', 'partition')
    check(struct.unpack_from('<II',b,36)==(2048,1) and struct.unpack_from('<IQI',b,1632)==(0,0,1648),'header')
    p=2048
    parts=[]
    for n in struct.unpack_from('<I4xI4xI',b,8):
        parts.append(b[p:p+n])
        p+=(n+2047)//2048*2048
    check(bootid(parts)==b[576:596] and p<=len(b),'boot id or size')
    check(parts[0][56:60]==b'ARM\x64' and b'rk3528: BL31 UART handshake verified' in gzip.decompress(parts[1]),'kernel or initrd')
    return parts
def parse_resources(r):
    check(r[:4]==b'RSCE' and r[8:11]==b'\x01'*3 and struct.unpack_from('<I',r,12)[0]==3,'RSCE')
    out=[]
    for i,name in enumerate([b'rk-kernel.dtb',b'logo.bmp',b'logo_kernel.bmp'],1):
        pos=i*512
        check(r[pos:pos+len(name)+5]==b'ENTR'+name+b'\0','entry')
        h,off,n=struct.unpack_from('<III',r,pos+256)
        x=r[off*512:off*512+n]
        check(h==20 and off>=4 and len(x)==n and sha1(x)==r[pos+224:pos+244],'entry hash')
        out.append(x)
    return out
def build(kernel,dtb):
    b=read('boot-template-6.1.img')
    check(sha(b)==TEMPLATE_SHA256,'expected the V11 #6 template')
    _,rd,resources=parse_boot(b)
    cpio=gzip.decompress(rd)
    check(b'lib/firmware/regulatory.db.p7s' in cpio and b'lib/firmware/regulatory.db\0' in cpio,'wireless regdb')
    check(b'rk-hdmi' not in cpio and b'hdmi/console' not in cpio and b'exec switch_root' in cpio and b'BL31 UART handshake verified' in cpio, 'initramfs')
    items=parse_resources(resources)
    check(dtb[:4]==bytes.fromhex('d00dfeed') and len(dtb)==struct.unpack_from('>I',dtb,4)[0] and b'rockchip,rk3528-demo4-ddr4-v11\0' in dtb,'V11 dtb')
    items[0]=dtb
    r=bytearray(resources[:2048])
    for i,item in enumerate(items,1):
        pos=i*512
        r[pos+224:pos+244]=sha1(item)
        struct.pack_into('<III',r,pos+256,20,len(r)//512,len(item))
        r.extend(pad(item,512))
    hdr=bytearray(b[:2048])
    args=bytes(hdr[64:576]).split(b'\0')[0]
    check(args.split().count(b'console=tty0')==1 and b'console=ttyFIQ0' in args.split() and b'console=tty0' in dtb,'console args')
    parts=[kernel,rd,bytes(r)]
    hdr[576:596]=bootid(parts)
    for i,item in enumerate(parts):
        struct.pack_into('<I',hdr,8+8*i,len(item))
    new=bytes(hdr)+b''.join(pad(a,2048) for a in parts)
    print('payload',len(new),'remaining',len(b)-len(new),'bytes')
    check(len(new)<=len(b),'boot overflow')
    new=new.ljust(len(b),b'\0')
    result=parse_boot(new)
    check(result==parts and parse_resources(result[2])==items,'reparse')
    return new
if __name__=='__main__':
    k=read('obj/arch/arm64/boot/Image')
    check(b'Linux version 6.1.172-rk3528-69 ' in k,'kernel version')
    out=build(k,read('v11.dtb'))
    Path('fix/boot.61.img').write_bytes(out)
    check(read('fix/boot.61.img')==out,'image write')
    print(sha(out),' boot.61.img')
