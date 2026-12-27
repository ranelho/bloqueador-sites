# Gera o icone e as imagens do instalador a partir da logo Ranelho Dev. Requer: pip install cairocffi pillow
import cairocffi as c, io, os
from PIL import Image, ImageDraw
D=os.path.dirname(os.path.abspath(__file__)); CINZA=(236,236,236)
logo=Image.open(f'{D}/logo-ranelho-dev.png').convert('RGBA')
marca=logo.crop((193,0,880,568))                       # so o "RL"
limpa=marca.copy(); ImageDraw.Draw(limpa).rectangle((560,20,680,215),fill=(0,0,0,255))  # sem o "dev", ilegivel em tamanho pequeno
def larg(im,w): return im.resize((w,round(im.height*w/im.width)),Image.LANCZOS)
def icone(n):
    g=Image.new('RGBA',(n*8,n*8)); ImageDraw.Draw(g).rounded_rectangle((0,0,n*8-1,n*8-1),n*1.2,fill=(255,255,255,255))
    g=g.resize((n,n),Image.LANCZOS); m=larg(marca if n>=128 else limpa,round(n*.86)); g.alpha_composite(m,((n-m.width)//2,(n-m.height)//2)); return g
t=[16,24,32,48,64,128,256]; ims=[icone(n) for n in t]
ims[-1].save(f'{D}/blockran.ico',sizes=[(n,n) for n in t],append_images=ims[:-1],bitmap_format='bmp')
def texto(im,t,cx,y,tam,cor=(0,0,0)):
    s=c.ImageSurface(c.FORMAT_ARGB32,*im.size); x=c.Context(s); x.select_font_face('Inter',c.FONT_SLANT_NORMAL,c.FONT_WEIGHT_BOLD)
    x.set_font_size(tam); x.set_source_rgb(*cor); w=x.text_extents(t)[4]; x.move_to(cx-w/2,y); x.show_text(t)
    b=io.BytesIO(); s.write_to_png(b); im.alpha_composite(Image.open(b).convert('RGBA'))
l=Image.new('RGBA',(164,314),CINZA+(255,)); m=larg(logo,124); l.alpha_composite(m,(20,64)); texto(l,'BlockRan',82,214,27)
l.convert('RGB').save(f'{D}/lateral.bmp')
h=Image.new('RGBA',(150,57),(255,255,255,255)); m=larg(limpa,44); h.alpha_composite(m,(8,(57-m.height)//2)); texto(h,'BlockRan',102,35,18)
h.convert('RGB').save(f'{D}/topo.bmp')
