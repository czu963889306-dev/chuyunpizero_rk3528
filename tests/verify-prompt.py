from pathlib import Path
import fcntl,os
def check(val,msg):
    if not val: raise RuntimeError(msg)
check(Path('/sys/class/tty/tty0/active').read_text().strip()=='tty1','not tty1')
edid=Path('/sys/class/drm/card0-HDMI-A-1/edid').read_bytes()
check(len(edid)>=128 and all(sum(edid[i:i+128])%256==0 for i in range(0,len(edid),128)),'EDID')
print(len(edid),'bytes EDID, checksums OK')
tty=os.open('/dev/tty1',os.O_RDONLY|os.O_NOCTTY)
import ctypes,struct
font=bytearray(512*32*4)
op=bytearray(struct.pack('@IIIIIP',1,0,32,32,512,ctypes.addressof(ctypes.c_char.from_buffer(font))))
fcntl.ioctl(tty,0x4b72,op,True)
w,h=struct.unpack_from('@II',op,8)
print('Font size:',w,h)
check((w,h)==(8,16),'font geometry')
os.close(tty)
text=Path('/dev/vcs1').read_bytes()
rows,cols=Path('/dev/vcsa1').read_bytes()[:2]
fb=Path('/sys/class/graphics/fb0')
stride=int((fb/'stride').read_text())
print('Console:',cols,rows,'framebuffer bytes/line:',stride)
needle=os.uname().nodename.encode()+b' login:'
pos=text.rfind(needle)
check(pos>=0,'prompt not on screen')
y,x=divmod(pos,cols)
check(stride==cols*8*4 and int((fb/'bits_per_pixel').read_text())==32,'geometry')
with open('/dev/fb0','rb',buffering=0) as f:
    f.seek(y*16*stride)
    buf=f.read(16*stride)
matched=0
for i,ch in enumerate(needle):
    for j in range(16):
        start=j*stride+(x+i)*8*4
        bits=sum((v!=0)<<(7-k) for k,v in enumerate(buf[start:start+32:4]))
        matched+=int(bits==font[ch*32+j])
print('tty1 login prompt glyph rows matching framebuffer:',matched,'/',len(needle)*16)
check(matched==len(needle)*16,'pixel mismatch')
