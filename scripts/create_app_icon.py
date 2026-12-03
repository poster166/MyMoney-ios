from PIL import Image, ImageDraw, ImageFilter
import math, os
S=1024
# Deep near-black canvas with a dark emerald glass-like rounded-square field.
im=Image.new("RGB",(S,S),(3,6,5))
pix=im.load()
for y in range(S):
    for x in range(S):
        nx=(x-S/2)/(S*.72); ny=(y-S/2)/(S*.72)
        glow=max(0,1-math.sqrt((nx+.18)**2+(ny-.08)**2))
        wave=0.5+0.5*math.sin((x*.006)+(y*.003))
        edge=max(0,1-max(abs(nx),abs(ny))**2)
        g=int(4+10*glow+3*edge)
        pix[x,y]=(2,g,min(17,g+7))
# Glossy rounded-square panel with subtle emerald gradient.
panel=Image.new("RGBA",(S,S),(0,0,0,0)); pd=ImageDraw.Draw(panel)
pd.rounded_rectangle((58,58,966,966),radius=245,fill=(0,25,18,255),outline=(17,76,53,180),width=3)
pp=panel.load()
for y in range(58,967):
    for x in range(58,967):
        if panel.getpixel((x,y))[3]:
            t=(y-58)/909
            glow=max(0,1-math.sqrt(((x-300)/850)**2+((y-130)/720)**2))
            base=(int(2+2*glow),int(15+14*glow-5*t),int(11+10*glow-3*t),255)
            pp[x,y]=base
# soft abstract glass reflections
ref=Image.new("RGBA",(S,S),(0,0,0,0)); rd=ImageDraw.Draw(ref)
rd.ellipse((-250,500,560,1250),fill=(0,125,65,35))
rd.ellipse((480,-300,1250,470),fill=(0,105,60,24))
ref=ref.filter(ImageFilter.GaussianBlur(55))
panel=Image.alpha_composite(panel,ref)
im=Image.alpha_composite(im.convert("RGBA"),panel)
# Wallet outline: layered glow then crisp neon green stroke.
wallet=Image.new("RGBA",(S,S),(0,0,0,0))
d=ImageDraw.Draw(wallet)
# Wallet body with top slot line and right clasp.
d.rounded_rectangle((292,390,758,730),radius=72,outline=(26,255,127,255),width=30)
d.rounded_rectangle((292,286,720,400),radius=56,outline=(26,255,127,255),width=30)
d.line((306,400,720,400),fill=(26,255,127,255),width=28)
d.rounded_rectangle((620,490,800,610),radius=56,outline=(26,255,127,255),width=30)
# glow layers
for radius,alpha,blur in [(34,65,28),(22,95,17),(12,90,9)]:
    layer=Image.new("RGBA",(S,S),(0,0,0,0))
    ld=ImageDraw.Draw(layer)
    col=(0,255,120,alpha)
    ld.rounded_rectangle((292-radius//3,390-radius//3,758+radius//3,730+radius//3),radius=72+radius//3,outline=col,width=30+radius//2)
    ld.rounded_rectangle((292-radius//3,286-radius//3,720+radius//3,400+radius//3),radius=56+radius//3,outline=col,width=30+radius//2)
    ld.line((306,400,720,400),fill=col,width=28+radius//2)
    ld.rounded_rectangle((620-radius//3,490-radius//3,800+radius//3,610+radius//3),radius=56+radius//3,outline=col,width=30+radius//2)
    wallet=Image.alpha_composite(wallet,layer.filter(ImageFilter.GaussianBlur(blur)))
wallet=Image.alpha_composite(wallet,Image.new("RGBA",(S,S),(0,0,0,0)))
# crisp mint stroke on top
top=Image.new("RGBA",(S,S),(0,0,0,0)); td=ImageDraw.Draw(top)
td.rounded_rectangle((292,390,758,730),radius=72,outline=(60,255,151,255),width=27)
td.rounded_rectangle((292,286,720,400),radius=56,outline=(60,255,151,255),width=27)
td.line((306,400,720,400),fill=(60,255,151,255),width=25)
td.rounded_rectangle((620,490,800,610),radius=56,outline=(60,255,151,255),width=27)
wallet=Image.alpha_composite(wallet,top)
im=Image.alpha_composite(im,wallet)
os.makedirs("MyMoney/Assets.xcassets/AppIcon.appiconset",exist_ok=True)
im.convert("RGB").save("MyMoney/Assets.xcassets/AppIcon.appiconset/AppIcon.png",quality=100)
