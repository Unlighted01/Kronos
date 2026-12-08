"""A mossy slate-and-timber cottage, drawn on an integer pixel grid."""
from pathlib import Path
from PIL import Image, ImageDraw

out = Path(__file__).parent
house = Image.new('RGBA',(91,73))
d = ImageDraw.Draw(house)
ink = '#383039'
wood = '#795342'
lightwood = '#b78458'
plaster = '#e4c198'
def poly(points, fill, outline=None):
    d.polygon(points, fill=fill, outline=outline)
def rect(box, fill):
    d.rectangle(box, fill=fill)
def line(points, fill):
    d.line(points, fill=fill)

# Stone footing, warm limewash and a recessed right-hand bay.
poly([(12,38),(52,32),(80,35),(80,64),(52,69),(12,66)], ink)
poly([(14,38),(51,34),(51,64),(14,62)],plaster)
poly([(53,36),(78,34),(78,60),(53,64)],'#b18d74')
for x,y,w in [(14,63,8),(23,64,7),(31,64,8),(41,65,9),(54,64,7),(63,62,7),(72,61,6)]:
    rect((x,y,x+w-1,y+2),'#95827b')
    line([(x+1,y),(x+w-2,y)],'#c4aa90')
# Gable plaster, stocks and braces.
poly([(12,39),(33,13),(54,39),(52,47),(13,44)],plaster)
for x,y,bottom in [(14,39,63),(49,40,66),(76,37,61)]:
    rect((x,y,x+2,bottom),wood)
    line([(x,y+2),(x,bottom-1)],lightwood)
line([(14,43),(50,46)],wood)
line([(14,44),(50,47)],wood)
line([(34,18),(34,42)],wood)
line([(35,20),(35,42)],lightwood)
line([(20,37),(29,43)],wood)
line([(46,38),(40,44)],wood)
# Door inset, lintel, hinges and threshold.
poly([(31,65),(31,50),(33,46),(40,46),(43,49),(43,65)],ink)
poly([(33,64),(33,51),(35,48),(39,48),(41,50),(41,64)],'#986044')
line([(36,49),(36,64)],wood)
line([(39,50),(39,64)],wood)
rect((33,53,36,54),'#51454a')
rect((33,60,36,61),'#51454a')
d.point((40,56),fill='#ffd282')
poly([(29,65),(43,65),(45,67),(30,67)],'#b4a399',ink)
# Small windows: deep upper panes, amber lower panes, projecting sill.
def window(x,y):
    rect((x,y,x+8,y+10),ink)
    rect((x+1,y+1,x+7,y+8),'#be8453')
    rect((x+1,y+4,x+7,y+8),'#ffcf7b')
    line([(x+4,y+1),(x+4,y+8)],wood)
    line([(x+1,y+4),(x+7,y+4)],wood)
    rect((x-1,y+10,x+9,y+11),wood)
    rect((x-1,y+10,x+8,y+10),lightwood)
window(19,48)
window(59,44)
# Chimney behind ridge, individually offset stone courses.
poly([(55,24),(55,8),(58,6),(65,7),(65,23)],'#92807c',ink)
rect((56,10,59,12),'#c2aaa0')
rect((60,14,64,16),'#b49c8f')
rect((56,17,59,19),'#bd9e8c')
poly([(53,6),(57,4),(66,5),(66,9),(62,10),(53,9)],'#897878',ink)
line([(55,6),(59,5),(64,6)],'#d0b8a2')
# Sloping slate plane. Course ends follow the rake, never the canvas axes.
poly([(31,15),(62,12),(84,34),(84,37),(54,43)],'#405558',ink)
slates=['#647977','#70837c','#596f70','#80918a','#657e7a']
for row in range(5):
    for col in range(5):
        u=col*6
        v=row*4
        x=34+u+v
        y=16+v-(u//10)
        color=slates[(row*3+col*2+row*col)%len(slates)]
        poly([(x,y),(x+5,y-1),(x+8,y+2),(x+3,y+3)],color)
        line([(x+3,y+3),(x+7,y+2)],'#465f60')
# Ridge, front fascia and a muted moss patch.
poly([(29,14),(61,10),(65,12),(34,17)],'#71847b',ink)
line([(32,14),(61,11)],'#a6aa83')
poly([(7,40),(29,13),(33,12),(57,40),(56,44),(53,44),(31,19),(11,44),(7,44)],wood,ink)
line([(9,40),(30,15),(32,15),(54,40)],'#d0a276')
line([(57,41),(82,36)],'#ad956d')
for x,y in [(51,22),(53,21),(56,21),(58,20),(68,30),(70,29),(72,29)]:
    line([(x,y),(x+2,y)],'#8f9b68')
# Hanging lantern beside the entry.
line([(46,46),(46,49),(44,49)],ink)
poly([(44,49),(47,49),(48,51),(47,55),(44,55),(43,51)],ink)
rect((45,51,46,53),'#ffd480')
house.save(out/'cottage.png')
scene=Image.new('RGB',(320,144),'#434d53')
g=ImageDraw.Draw(scene)
g.rectangle((0,107,319,143),fill='#596152')
scene.paste(house,(115,39),house)
root=next(Path('D:/Downloads/Game assets').glob('*v1.03*'))
sheet=Image.open(root/'Characters(100x100)/Soldier/Soldier/Soldier-Idle.png').convert('RGBA')
hero=sheet.crop((0,0,100,100))
scene.paste(hero,(64,107-hero.getbbox()[3]),hero)
scene.save(out/'cottage-at-game-size.png')
house.resize((364,292),Image.Resampling.NEAREST).save(out/'detail.png')
