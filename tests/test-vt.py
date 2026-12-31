"""Test on the unoccupied RK3528 console. Restore the original VT and HDMI detection."""
import os, time, fcntl, subprocess, hashlib
from pathlib import Path
def check(ok,what):
    if not ok: raise RuntimeError(what)
def text(name):
    return Path(name).read_text().strip()
def wait(cond, timeout=8):
    stop=time.monotonic()+timeout
    while time.monotonic()<stop:
        if cond(): return True
        time.sleep(.15)
    return False
def active(): return text('/sys/class/tty/tty0/active')
def getty(i):
    return subprocess.run(['systemctl','is-active','--quiet',f'getty@tty{i}.service']).returncode==0
def readfb():
    fb=Path('/sys/class/graphics/fb0')
    w,h=map(int,text(fb/'virtual_size').split(','))
    stride=int(text(fb/'stride'))
    with open('/dev/fb0','rb',buffering=0) as f:
        frame=f.read(stride*h)
    check(len(frame)==stride*h and len(set(frame))>1, 'framebuffer uniform or incomplete')
    return hashlib.sha256(frame).hexdigest()[:16]
def select(i):
    fcntl.ioctl(fd,0x5606,i)
    check(wait(lambda:active()==f'tty{i}'), 'VT_ACTIVATE failed')
def ready(i):
    return getty(i) and b'login:' in Path(f'/dev/vcs{i}').read_bytes()
hdmi=Path('/sys/class/drm/card0-HDMI-A-1/status')
check(active()=='tty1' and getty(1),'tty1 getty pending')
check('tty0' in text('/sys/class/tty/console/active').split(),'tty0 not a kernel console')
check(not Path('/run/rk-hdmi').exists(),'legacy renderer still present')
check(not any(' tty' in l for l in subprocess.check_output(['who'],text=True).splitlines()),'local user present')
fd=os.open('/dev/tty0',os.O_RDWR|os.O_NOCTTY)
force=text(hdmi)=='disconnected'
print('HDMI initial:',text(hdmi), 'software test:',force,flush=True)
try:
    if force: hdmi.write_text('on\n')
    bound=wait(lambda:Path('/dev/fb0').exists() and any('frame buffer' in text(p).lower() and text(p.parent/'bind')=='1' for p in Path('/sys/class/vtconsole').glob('*/name')))
    print('fbcon bound:',bound, 'fb:',text('/proc/fb'))
    if bound:
        print('framebuffer:',text('/sys/class/graphics/fb0/virtual_size'), text('/sys/class/graphics/fb0/bits_per_pixel'),'bpp')
    seen=set()
    for i in [1,2,3,4,5,6,1]:
        select(i)
        prompt=wait(lambda:ready(i),12)
        check(prompt,"getty login prompt missing")
        time.sleep(.3)
        frame=readfb() if bound else '-'
        seen.add(frame)
        print(active(),'getty',getty(i),'prompt',prompt,'frame',frame,flush=True)
        check(prompt,'getty login prompt missing')
    check(bound and len(seen)>1,'framebuffer did not show VT changes')
finally:
    try: select(1)
    finally:
        if force:
            hdmi.write_text('detect\n')
            time.sleep(1)
        print('HDMI final:',text(hdmi),'foreground:',active())
        os.close(fd)
