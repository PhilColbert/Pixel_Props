# Mimics ESP-IDF gen_esp32part.py binary output
import struct, hashlib, sys
def build(entries, md5=True):
    b=b''
    for t,st,off,sz,lab in entries:
        b+=struct.pack('<2sBBLL16sL',b'\xAA\x50',t,st,off,sz,lab.encode(),0)
    if md5: b+=b'\xEB\xEB'+b'\xFF'*14+hashlib.md5(b).digest()
    return b+b'\xFF'*(0xC00-len(b))
old=[(1,2,0x9000,0x4000,'nvs'),(1,0,0xd000,0x2000,'otadata'),(1,1,0xf000,0x1000,'phy_init'),
     (0,0x10,0x10000,0x15E000,'ota_0'),(0,0x11,0x170000,0x15E000,'ota_1'),(1,0x82,0x2CE000,0x132000,'storage')]
new=[(1,2,0x9000,0x4000,'nvs'),(1,0,0xd000,0x2000,'otadata'),(1,1,0xf000,0x1000,'phy_init'),
     (0,0x10,0x10000,0x1C0000,'ota_0'),(0,0x11,0x1D0000,0x1C0000,'ota_1'),(1,0x82,0x390000,0x70000,'storage')]
for md5 in (True,False):
    open(f'old_{int(md5)}.bin','wb').write(build(old,md5))
    open(f'new_{int(md5)}.bin','wb').write(build(new,md5))

fac=new[:3]+[(0,0x00,0x10000,0x90000,'factory'),(0,0x10,0xA0000,0x1C0000,'ota_0')]
for mb,st in ((8,0x5A0000),(16,0xDA0000)):
    t=fac+[(1,0x82,0x260000,st,'storage')]
    open(f'new{mb}_1.bin','wb').write(build(t,True))
