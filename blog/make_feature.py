#!/usr/bin/env python3
"""Feature image (1200x630) in the Als How To card style + ProxCenter -> cluster motif."""
from PIL import Image, ImageDraw, ImageFont
ORANGE=(0xE1,0x76,0x50); CHAR=(0x22,0x27,0x2D); GRID=(0x2B,0x31,0x38)
WHITE=(255,255,255); MUTED=(0x8A,0x95,0xA0); PANEL=(0x2E,0x35,0x3D); GREEN=(0x6F,0xCF,0x97)
B="/usr/share/fonts/opentype/urw-base35/NimbusSans-Bold.otf"
R="/usr/share/fonts/opentype/urw-base35/NimbusSans-Regular.otf"
M="/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"
W,H=1200,630
f=lambda p,s: ImageFont.truetype(p,s)

im=Image.new("RGB",(W,H),CHAR); d=ImageDraw.Draw(im)
for i in range(0,W,48): d.line([(i,0),(i,H)],fill=GRID)
for j in range(0,H,48): d.line([(0,j),(W,j)],fill=GRID)
d.rectangle([0,0,18,H],fill=ORANGE)
# monogram + brand
d.rounded_rectangle([88,60,176,148],radius=19,fill=ORANGE)
fa=f(B,63); bb=d.textbbox((0,0),"A",font=fa)
d.text((132-(bb[2]-bb[0])/2-bb[0],104-(bb[3]-bb[1])/2-bb[1]),"A",font=fa,fill=WHITE)
d.text((200,80),"Als How To",font=f(B,50),fill=WHITE)
# title (left column, must end before x=660)
LEFT_MAX=650
y=205; ft=f(B,56)
for ln in ["ProxCenter","on Proxmox,","Done Safely"]:
    assert d.textlength(ln,font=ft)<=LEFT_MAX-88, ln
    d.text((88,y),ln,font=ft,fill=WHITE); y+=68
tag=f(R,25); tl="Ansible · Vault · verified TLS"
assert d.textlength(tl,font=tag)<=LEFT_MAX-88+20, d.textlength(tl,font=tag)
d.text((88,y+16),tl,font=tag,fill=ORANGE)
d.rectangle([88,H-104,1112,H-98],fill=ORANGE)
d.text((88,H-78),"alshowto.com",font=f(B,32),fill=MUTED)

# motif: ProxCenter console box -> three Proxmox nodes, lock on the link
mono=f(M,17); lab=f(B,21)
px,py,pw,ph=700,170,190,96
d.rounded_rectangle([px,py,px+pw,py+ph],radius=12,fill=PANEL,outline=ORANGE,width=3)
d.text((px+pw/2,py+30),"ProxCenter",font=lab,fill=WHITE,anchor="mm")
d.text((px+pw/2,py+60),"VLAN 7 · :443",font=mono,fill=MUTED,anchor="mm")
# lock badge on the link
lx,ly=px+pw/2,py+ph+46
d.line([(lx,py+ph),(lx,ly+40)],fill=ORANGE,width=3)
d.rounded_rectangle([lx-15,ly-6,lx+15,ly+18],radius=4,fill=ORANGE)
d.arc([lx-10,ly-20,lx+10,ly+2],start=180,end=360,fill=ORANGE,width=4)
d.text((lx+26,ly+6),"token + CA",font=mono,fill=GREEN,anchor="lm")
nodes=["pve01","pve04","+2"]; nw,nh=128,62; ny=ly+70
xs=[px+pw/2-nw*1.5-18, px+pw/2-nw/2, px+pw/2+nw/2+18]
d.line([(xs[0]+nw/2,ny-14),(xs[2]+nw/2,ny-14)],fill=ORANGE,width=3)
d.line([(lx,ly+40),(lx,ny-14)],fill=ORANGE,width=3)
for x,n in zip(xs,nodes):
    d.line([(x+nw/2,ny-14),(x+nw/2,ny)],fill=ORANGE,width=3)
    d.rounded_rectangle([x,ny,x+nw,ny+nh],radius=10,fill=PANEL,outline=MUTED,width=2)
    d.text((x+nw/2,ny+21),n,font=lab,fill=WHITE,anchor="mm")
    d.text((x+nw/2,ny+45),":8006" if n!="+2" else "nodes",font=mono,fill=MUTED,anchor="mm")
im.save("feature-proxcenter-on-proxmox.png",optimize=True)
print("ok")
