"""Native pixel resource props, lit from the upper left."""
from pathlib import Path
from PIL import Image, ImageDraw
out=Path(__file__).parent
ink='#39343b'
def surface(size):
    im=Image.new('RGBA',size)
    return im,ImageDraw.Draw(im)
tree,d=surface((68,75))
def poly(points,color,outline=None): d.polygon(points,fill=color,outline=outline)
def line(points,color,width=1): d.line(points,fill=color,width=width)
poly([(26,42),(32,46),(39,39),(46,37),(44,42),(37,49),(36,57),(37,65),(43,69),(38,70),(34,68),(32,71),(28,71),(29,67),(23,70),(19,69),(26,64),(28,55),(26,50),(19,46),(18,42)],'#895c44',ink)
poly([(30,48),(33,50),(32,58),(31,64),(27,67),(30,60)],'#bf8956')
line([(35,53),(34,61),(35,65)],'#61483e')
# Overlapping irregular boughs. Preserve deep recesses between the lit leaves.
def bough(x,y,w,h,tones):
    contour=[(0,6),(2,5),(2,3),(4,2),(6,2),(7,0),(10,0),(12,2),(15,2),(16,4),(18,5),(18,8),(16,9),(15,11),(12,11),(10,12),(7,11),(5,12),(3,10),(1,10),(0,8)]
    def pts(coords):return [(x+round(a*w/18),y+round(b*h/12)) for a,b in coords]
    poly(pts(contour),tones[0],ink)
    poly(pts([(1,6),(3,5),(3,3),(6,3),(8,1),(10,1),(12,3),(15,3),(15,5),(17,6),(15,8),(12,8),(10,10),(8,9),(6,10),(5,8),(2,8)]),tones[1])
    poly(pts([(2,6),(4,4),(6,4),(8,2),(10,2),(12,4),(10,4),(9,6),(6,5),(5,7),(3,7)]),tones[2])
moss=('#3d5544','#647e4c','#95a35c')
sun=('#4e6845','#88954f','#b5b968')
bough(8,27,27,23,moss);bough(31,27,30,23,moss)
bough(2,19,29,22,moss);bough(38,16,26,23,moss)
bough(15,8,33,26,sun);bough(32,8,23,19,moss)
bough(9,14,26,21,sun);bough(23,2,23,20,sun)
bough(21,23,29,23,moss)
for x,y in [(18,19),(27,11),(11,26),(31,27),(35,29),(48,21)]:
    line([(x,y+1),(x+2,y)],'#bac477')
tree.save(out/'oak.png')

rocks,d=surface((44,30))
def rock(x,y,w,h):
    def pts(p):return [(x+round(a*w/12),y+round(b*h/10)) for a,b in p]
    poly(pts([(0,7),(1,4),(4,1),(8,0),(11,3),(12,7),(10,9),(5,10),(1,9)]),'#61636d',ink)
    poly(pts([(1,6),(2,4),(5,2),(8,1),(10,3),(7,5),(4,5),(3,7)]),'#a9aca4')
    poly(pts([(4,6),(7,5),(10,4),(10,6),(8,8),(5,9),(2,8)]),'#82888a')
    line(pts([(2,4),(5,2),(7,2)]),'#cbc9af')
rock(3,9,19,16);rock(15,2,24,23);rock(30,18,12,9);rock(8,21,10,7)
for x,y in [(22,12),(26,10),(23,16)]:
    poly([(x,y),(x+2,y-1),(x+3,y),(x+1,y+2)],'#b48257')
    d.point((x+1,y),fill='#e4b777')
rocks.save(out/'stone-deposit.png')

mine,d=surface((81,56))
poly([(2,47),(5,39),(10,36),(12,26),(17,24),(20,14),(28,11),(34,5),(44,3),(51,5),(56,10),(64,13),(66,19),(70,22),(71,31),(76,36),(79,46),(66,49),(49,48),(34,51),(16,50)],'#626873',ink)
poly([(7,39),(14,27),(18,26),(22,16),(31,13),(36,7),(45,5),(48,7),(43,13),(32,16),(28,23),(21,25),(18,33),(14,34),(11,40)],'#969b92')
poly([(45,7),(51,9),(55,13),(63,15),(65,21),(58,20),(53,15),(44,14),(40,16)],'#818b86')
poly([(62,23),(68,26),(69,34),(74,38),(75,43),(67,41),(62,36)],'#777f7f')
for pts in [[(9,40),(15,38),(17,34)],[(52,11),(49,11),(46,9)],[(67,38),(62,36),(60,32)]]:
    line(pts,'#505662')
poly([(22,46),(23,27),(28,21),(39,18),(49,20),(55,25),(58,46)],'#303039',ink)
poly([(31,44),(31,29),(35,25),(45,25),(50,29),(51,45)],'#21262e')
for x in (22,54):
    poly([(x,23),(x+5,23),(x+5,46),(x,47)],'#825d46',ink)
    line([(x+2,26),(x+2,44)],'#bb9265')
poly([(19,22),(55,19),(61,20),(61,25),(20,28)],'#946e50',ink)
line([(21,23),(56,20),(59,21)],'#c3996b')
for x,y in [(24,25),(56,23)]:d.point((x,y),fill=ink)
for y in (43,47,51):
    line([(35-(y-43)//2,y),(47+(y-43)//2,y)],'#876b51',2)
for x,delta in [(37,-7),(45,6)]:
    line([(x,40),(x+delta,54)],'#373b41',2)
    line([(x,40),(x+delta,53)],'#a4a59a')
line([(59,26),(63,26),(63,30)],ink)
d.rectangle((61,30,65,35),fill='#c69553',outline=ink)
d.rectangle((62,31,64,33),fill='#ffd892')
mine.save(out/'mine-entrance.png')
scene=Image.new('RGB',(320,144),'#49565b');g=ImageDraw.Draw(scene)
g.rectangle((0,102,319,143),fill='#596452')
for x,width in [(18,45),(107,30),(204,73)]:
    g.ellipse((x,101,x+width,107),fill='#495647')
for im,x,y in [(tree,8,34),(rocks,101,79),(mine,201,55)]:
    scene.paste(im,(x,y),im)
pack=next(Path('D:/Downloads/Game assets').glob('*v1.03*'))
hero=Image.open(pack/'Characters(100x100)/Soldier/Soldier/Soldier-Idle.png').convert('RGBA').crop((0,0,100,100))
scene.paste(hero,(112,107-hero.getbbox()[3]),hero)
scene.save(out/'woodland-320x144.png')
scene.resize((960,432),Image.Resampling.NEAREST).save(out/'woodland-detail.png')
