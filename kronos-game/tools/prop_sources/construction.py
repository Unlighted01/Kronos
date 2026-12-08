"""Native-size looping construction vignette using the downloaded sprite sheets."""
from pathlib import Path
import sys
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
assets = Path('D:/Downloads/Game assets')
older = next(assets.glob('*v1.03*')) / 'Characters(100x100)'
newer = next(assets.glob('*Pack 02*')) / 'Characters(100x100 split)'
clips = {}
for actor in ['Soldier', 'Orc', 'Demon_A', 'Blood Monster_A']:
    pack, separator = (older, '-') if actor in ('Soldier','Orc') else (newer, '_')
    for action in ('Idle','Walk'):
        sheet = Image.open(pack/actor/actor/(actor+separator+action+'.png')).convert('RGBA')
        assert sheet.height == 100 and sheet.width % 100 == 0
        cells = [sheet.crop((x,0,x+100,100)) for x in range(0,sheet.width,100)]
        assert all(cell.getbbox() for cell in cells)
        clips[actor,action] = cells

finished = Image.open(HERE/'cottage.png').convert('RGBA')
site = Image.new('RGBA', finished.size)
pen = ImageDraw.Draw(site)
for x,y in [(12,65),(52,68),(78,63)]:
    pen.line((x,y-4,x,y),'#b99b70',2)
stages = [site.copy()]
pen.polygon([(12,61),(40,57),(79,59),(79,64),(52,69),(12,66)],fill='#95847b',outline='#393139')
for x in range(16,75,8):
    y=64 if x<51 else 63
    pen.line((x,y-2,x+1,y+1),'#5c5353')
stages.append(site.copy())
def beam(start,end):
    pen.line([start,end],fill='#533f39',width=3)
    pen.line([start,end],fill='#c49767',width=1)
for x,y,h in [(14,64,39),(51,66,41),(77,62,36),(39,58,34)]:
    beam((x,y),(x,h))
for a,b in [((14,39),(51,41)),((51,41),(77,36)),((14,62),(49,42)),((52,63),(76,37)),((14,39),(32,16)),((32,16),(53,41)),((32,16),(61,12)),((61,12),(78,36))]:
    beam(a,b)
stages.append(site.copy())
# Completed walls under exposed rafters; clip the side wall along its eave.
mask=Image.new('L',site.size)
ImageDraw.Draw(mask).polygon([(13,42),(50,46),(79,39),(79,69),(12,69)],fill=255)
site.paste(finished,(0,0),mask)
stages.extend([site.copy(),finished])
background=Image.new('RGB',(320,144),'#434d53')
ImageDraw.Draw(background).rectangle((0,104,319,143),fill='#596152')
def render(t):
    frame=background.copy()
    def actor(name,action,x,ground,flip=False):
        cells=clips[name,action]
        cel=cells[(t//2)%len(cells)]
        if flip: cel=cel.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        baseline=max(c.getbbox()[3] for c in clips[name,'Idle'])
        frame.paste(cel,(x-50,ground-baseline),cel)
    for name,center,offset in [('Demon_A',239,0),('Blood Monster_A',287,32)]:
        p=(t+offset)%96
        actor(name,'Walk',center+(p if p<48 else 96-p)//4,104,p>=48)
    actor('Orc','Idle',63,102)
    start=76
    swing=12
    hits=max(0,(t-start-6)//swing+1)
    stage=min(4,hits//3)
    frame.paste(stages[stage],(120,39),stages[stage])
    x=min(128,14+t*1.5)
    actor('Soldier','Walk' if t<start else 'Idle',round(x),109)
    if t>=start and stage<4:
        beat=(t-start)%swing
        end=[(130,91),(131,90),(133,91),(135,93),(137,96),(139,99),(140,101),(140,101),(138,99),(136,97),(134,95),(132,93)][beat]
        hand=(132,100)
        d=ImageDraw.Draw(frame)
        d.line([hand,end],fill='#b78458',width=2)
        d.rectangle((end[0]-2,end[1]-1,end[0]+2,end[1]+1),fill='#bac4ba',outline='#4d5054')
        if beat in (6,7):
            d.point((142,98),fill='#e4bc7b')
            d.point((143,101),fill='#e4bc7b')
    return frame
period=278
if '--live' in sys.argv:
    import tkinter as tk
    from PIL import ImageTk
    win=tk.Tk()
    win.title('Kronos | Cottage construction')
    win.resizable(False,False)
    label=tk.Label(win,borderwidth=0,highlightthickness=0)
    label.pack()
    def tick(t):
        label.image=ImageTk.PhotoImage(render(t))
        label.configure(image=label.image)
        win.after(65,tick,(t+1)%period)
    tick(0)
    win.mainloop()
else:
    frames=[render(t) for t in range(0,period,2)]
    frames[0].save(HERE/'construction.gif',save_all=True,append_images=frames[1:],duration=130,loop=0)
    print('Rendered',len(frames),'frames with',len(stages),'construction states.')
