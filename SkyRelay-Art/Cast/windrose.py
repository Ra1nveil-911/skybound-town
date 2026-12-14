"""Windrose Isle. From the project root run Blender -b --factory-startup -P this_script."""
from pathlib import Path
import math
import random
import sys

import bpy
from mathutils import Vector
from math import atan2, cos, hypot, pi, sin, tau

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'SkyRelay-Art' / 'Gale'))
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.view.use_translate_new_dataname = False
import palette as ink
from palette import Model, c, light, local, brass, cream, gold, paper, teal, navy, walnut, oak, cedar, red, sky, aqua

X, Y, Z = -130, 1.6, 185
STATIONS = [(-10, -8), (10, -8), (12, 6), (-11, 8)]
rng = random.Random(1743)
u = rng.uniform
choose = rng.choice
parts = []
ink.group('Windrose | Shores')


def brush(name, origin=(0, 0, 0), yaw=0, lit=False):
    x, y, z = origin
    part = Model(name, (X+x, Y+y, Z+z), yaw, lit)
    parts.append(part)
    return part


def smooth(a, b, t):
    k = min(1, max(0, (t-a)/(b-a)))
    return k*k*(3-2*k)


def shore(a):
    line = 25.7 + 1.52*cos(3*a+.51) + 1.14*sin(5*a-.27) + .65*cos(8*a+.52)
    channel = smooth(.86, .98, sin(a))
    return line*(1-channel) + channel*26/max(.8, sin(a))


def bed(x, z):
    radius = hypot(x, z)
    angle = atan2(z, x)
    rim = shore(angle)
    normal = (radius-17.3)/(rim-17.3)
    slope = (z-14.5)/11.5
    beach = smooth(.83, .96, sin(angle))
    depth = max(0, normal*(1-beach) + beach*slope)
    ripple = (.12*sin(.66*x+.31*z) + .105*cos(.47*z-.16*x))
    return -4.6*depth + ripple*smooth(13.8, 19.4, radius)*(1-beach)


bank = brush('WindroseBank')
# The swash line is an actual mesh ring so the wave texture can follow it.
samples = 112
rows = []
for j in range(50):
    row = []
    for i in range(samples):
        a = tau*i/samples
        if j <= 30:
            radius = .08+17.1*j/30
        elif j <= 44:
            radius = 17.18 + (shore(a)-17.18)*(j-30)/14
        else:
            radius = shore(a)+(j-44)*1.1
        x, z = radius*cos(a), radius*sin(a)
        row.append((x, bed(x, z), z))
    rows.append(row)
bank.part(rows[0], [list(range(samples))], c('87b860'))
for j, (a, b) in enumerate(zip(rows, rows[1:])):
    for i in range(samples):
        k = (i+1) % samples
        x,y,z = a[i]
        tint = .96 + .045*sin(.39*x + .43*z) + .066*cos(.7*x - .19*z)
        palette = ['86bc59', '8fbc53', '83b44f', '99bc58', '97bd5c']
        tone = c(palette[int(2 + 1.25*sin(x*.43+z*.23) + .7*sin(z*.91))])
        bank.part([a[i], a[k], b[k], b[i]], [(0,1,2),(2,3,0)], light(tone,tint))


def shore_wash(obj):
    # A broad pigment transition at the tide line, varied on the same scale as the ring road.
    layer = obj.data.color_attributes['Paint'].data
    for loop in obj.data.loops:
        x, v, y = obj.data.vertices[loop.vertex_index].co
        z = -v
        lum = .98 + .084*sin(.38*x+.43*z) + .063*cos(.71*x-.195*z) + .044*sin(2*x-z)
        edge = y + .23*cos(x*.91) + .16*sin(z*1.9)
        def fade(a,b,t):
            return tuple(m+(n-m)*t for m,n in zip(a,b))
        rgb = fade(c('75ad4d'), c('adca5b'), smooth(-1.4,1.4,sin(x*.49)+cos(z*.62)))
        rgb = fade(rgb,c('cecb68'),1-smooth(-1.25,-.11,edge))
        rgb = fade(rgb,c('ffe1a1'),1-smooth(-2.13,-.88,edge))
        rgb = fade(rgb,c('d2a471'),1-smooth(-4.53,-3.9,y))
        layer[loop.index].color = (*light(rgb,lum), 1.)

rock = brush('WaveRock')
trail = brush('Paths')
tiles = brush('Mosaic')
inlay = brush('Signatures', lit=True)
shingle = brush('IsletPebbles')
wood = brush('Woodwork')
lamps = brush('Windlights', lit=True)
dock = brush('Mooring')
details = brush('Trimmings')


def lump(m, x, y, z, sx, sy, sz, color, count=7):
    # A sloping cap and a lighter sedimentary stratum keep the rocks distinct.
    angle = u(0, tau)
    p = [u(.84,1.16) for i in range(count)]
    levels = [(-.39,.81),(.0,1.),(.57,.84),(.78,.63),(.90,.31)]
    rings = []
    for h, r in levels:
        ring=[]
        for k in range(count):
            a=angle+k*tau/count
            ring.append((x+sx*(p[k]*r*cos(a)+.12*h), y+sy*(h+.09*sin(a+.7)), z+sz*(p[k]*r*sin(a)-.11*h)))
        rings.append(ring)
    for t,(a,b) in enumerate(zip(rings,rings[1:])):
        for i in range(count):
            k=(i+1)%count
            m.part([a[i], a[k], b[k], b[i]],[(0,1,2,3)],light(color,(.54,.80,.94,1.17)[t]*u(.87,1.09)))
    m.part(rings[-1], [list(range(count))], light(color,1.32))


slates = [c(s) for s in ['877c7b','8a8277','8a828d','847475','ac9582']]
for x,z,r,h in [(-5,-19,3.4,4.3),(-2,-20,3.75,7.8),(.6,-20,2.65,5.77),(3,-19,2.22,3.1),
                 (20,.3,3.7,4.1),(22,3.4,2.7,3.6),(-19,-5,3.12,3.45),(-19.8,1,3.1,5.4),
                 (11,17,2.37,2.56),(-14,16,2.4,2.65)]:
    lump(rock, x, bed(x,z)-.64, z, r,h,r*.86,choose(slates))
for i in range(68):
    a = u(0, tau)
    if sin(a)>.84:
        continue
    r = shore(a)+u(-4.5,1.25)
    x,z = r*cos(a),r*sin(a)
    size = u(.48, 2.1)
    lump(rock,x,bed(x,z)-.2,z,size,size*u(.84,1.92),size*.86,choose(slates),6)
for i in range(112):
    a = u(0,tau)
    r = shore(a)-u(.13,4.8)
    x,z = r*cos(a),r*sin(a)
    if abs(x)<3 and z>0:
        continue
    size=u(.12,.39)
    lump(shingle,x,bed(x,z),z,size,.58*size,.83*size,choose(slates),5)


def radial(a, r, y):
    return (cos(a)*r,y,sin(a)*r)


def band(m,r,width,y,col,count=72):
    for i in range(count):
        a,b=tau*i/count,tau*(i+1)/count
        m.part([radial(a,r,y),radial(b,r,y),radial(b,r+width,y),radial(a,r+width,y)],[(0,1,2,3)],col)


def pebble(x, z, sx, sz, a, col):
    pts=[]
    for index in range(7):
        angle=tau*index/7
        f=u(.87,1.06)
        dx,dz=f*sx*cos(angle),f*sz*sin(angle)
        px, pz = x+dx*cos(a)-dz*sin(a),z+dz*cos(a)+dx*sin(a)
        pts.append((px,bed(px,pz)+u(.028,.043),pz))
    lower=[(x,y-.09,z) for x,y,z in pts]
    trail.part(pts+lower, [list(range(7))]+[(k,(k+1)%7,7+(k+1)%7,k+7) for k in range(7)], lambda k: light(col,.72 if k else 1.))


chalk = [c(s) for s in ['eec786','efcf96','fce5ad','d7ad73','e6bd80']]
for i in range(126):
    a=tau*i/126
    for radius in [12.68,13.32]:
        r=radius+.43*sin(a*3)+.21*cos(a*5)
        x,z=r*cos(a),r*sin(a)
        if z>8 and abs(x)<.86:
            continue
        pebble(x,z,.341,.367,a+u(-.19,.17),choose(chalk))
for x,z in STATIONS+[(0,13)]:
    a=atan2(z,x)
    for i in range(9):
        r=6.69+.647*i
        for offset in [-.32,.32]:
            pebble(r*cos(a)+offset*sin(a),r*sin(a)-offset*cos(a),.356,.33,a+u(-.17,.17),choose(chalk))
for r,w,p in [(4.99,.23,cream),(5.28,.52,teal),(5.85,.095,gold),(6.,.062,cream)]:
    band(tiles,r,w,.021,p)
for k in range(32):
    a=tau*k/32
    m=inlay if k%4==0 else tiles
    m.part([radial(a,5.74,.044),radial(a-.028,5.53,.044),radial(a,5.33,.044),radial(a+.028,5.53,.044)],
           [(0,1,2,3)],gold if k%4==0 else cream)
for i in range(8):
    a=i*pi/4
    r=4.62 if i%2==0 else 3.14
    for sign,tone in [(-1,gold if i%2==0 else cream),(1,c('ce7439') if i%2==0 else teal)]:
        tiles.part([(0,.027,0),radial(a,r,.027),radial(a+sign*pi/8,1.19,.027)],[(0,1,2)],tone)
band(inlay,.52,.133,.042,paper,32)
tiles.turn(0,0,0,[(.01,.53),(.044,.53)],navy,24)
tiles.turn(0,0,0,[(.04,.27),(.052,.25)],gold,20)
# The gangway follows the sand ramp instead of hovering above a flat ocean.
for i in range(20):
    z0=13.03+i*.546
    z1=z0+.546
    def deck(z):
        return bed(0,z)+.034-.12*smooth(22.7,24.,z)
    y0,y1=deck(z0),deck(z1)
    tint=light(oak,u(.86,1.26))
    dock.beam((0,y0-.07,z0),(0,y1-.07,z1),2.7,.14,tint,.023)
    for q in [-1,1]:
        details.turn(q*1.12,(y0+y1)*.5-.004,(z0+z1)*.5,[(0,.043),(.013,.034)],brass,7)
for q in [-1,1]:
    rail=[]
    for i in range(6):
        x=q*1.36
        z=13.21+2.08*i
        y=bed(0,z)
        dock.turn(x,y,z,[(-.63,.128),(.76,.134),(.88,.117)],cedar,9)
        details.turn(x,y+.64,z,[(0,.14),(.138,.142)],paper,9)
        rail.append((x,y+.66,z))
        if i in [0,3,5]:
            lamps.turn(x,y+.86,z,[(0,.107),(.29,.119)],gold,8)
            wood.turn(x,y+1.145,z,[(0,.17),(.14,.034)],teal,8)
    for p,q2 in zip(rail,rail[1:]):
        mid=(Vector(p)+Vector(q2))*.5-Vector((0,.19,0))
        wood.wire([p,mid,q2],.043,paper,6)

ink.group('Windrose | Four keepsakes')


def station(idx, name, glow, setback):
    x,z=STATIONS[idx]
    yaw=atan2(-x,-z)
    loc=(x-sin(yaw)*setback,0,z-cos(yaw)*setback)
    return brush(name,loc,yaw), brush(glow,loc,yaw,True), loc,yaw


post,wax,loc,yaw=station(0,'Postbox','WaxLight',1.93)
post.turn(0,0,0,[(-.17,.88),(.12,.86),(.23,.67),(.28,.57)],navy,12)
post.turn(0,0,0,[(.25,.48),(.44,.55),(1.81,.535),(1.93,.69),(2.06,.71),(2.34,.35),(2.43,.08)],red,16)
for y,r in [(.41,.547),(.72,.559),(1.72,.552),(1.93,.71)]:
    post.turn(0,y,0,[(0,r),(.077,r)],brass,16)
post.box(0,1.56,.533,.76,.186,.086,walnut,.03)
ink.letter(post,0,1.15,.54,.646,.382)
wax.lens(0,1.15,.599,.083,gold)
for d in [-1,1]:
    for j in range(3):
        post.beam((d*.41,1.11+j*.13,0),(d*(.88+j*.16),1.16+j*.28,0),.19,.14,paper,.046)
post.turn(0,2.33,0,[(0,.12),(.57,.07)],brass,8)
wax.star(0,2.92,.06,.26,gold)
for i in range(12):
    a=tau*i/12
    post.turn(.52*sin(a),.515,.52*cos(a),[(0,.029),(.171,.028)],brass,5)
for sign in [-1.,1.]:
    post.turn(sign*1.1,0,.04,[(-.22,.32),(.37,.37),(.46,.41),(.51,.37)],c('b75731'),10)
    post.turn(sign*1.1,.388,.04,[(0,.409),(.044,.417)],gold,10)
    for j in range(7):
        a=tau*j/7
        x=sign*1.1+.28*cos(a)
        z=.04+.28*sin(a)
        h=u(.56,.96)
        post.beam((sign*1.1,.36,.04),(x,h,z),.095,.112,c('78a134'))
        wax.turn(x,h,z,[(0,.045),(.142,.123),(.188,.098)],choose([cream,paper,gold]),6)
bell,green,loc,yaw=station(1,'FogBell','BellLight',2.22)
for side in [-1,1]:
    x=side*1.03
    bell.box(x,1.69,0,.316,3.56,.36,cedar,.042)
    bell.box(x,.296,0,.558,.72,.59,navy,.055)
    bell.beam((x,2.18,0),(x*.21,3.19,0),.172,.196,oak,.03)
    for y in [.58,2.17,3.03]:
        bell.box(x,y,0,.384,.147,.39,brass,.032)
bell.box(0,3.18,0,3.22,.29,.449,oak,.034)
for side in [-1,1]:
    bell.beam((0,4.24,0),(side*1.83,3.18,0),1.57,.239,teal,.035)
    bell.beam((0,4.24,.78),(side*1.83,3.18,.78),.134,.145,gold,.025)
bell.box(0,2.9,0,.25,.37,.24,navy,.028)
bell.box(0,3.59,-.02,.057,.83,.058,brass)
green.star(0,3.65,.08,.39,gold)
for side in [-1,1]:
    for i in range(6):
        x=side*(.11+i*.299)
        bell.beam((x,4.37-.179*i,-.863),(x,4.37-.179*i,.871),.397,.13,light(teal,.91+i*.076),.032)
    bell.turn(side*1.41,3.16,0,[(-.48,.035),(0,.04)],brass,6)
    green.turn(side*1.41,2.49,0,[(0,.093),(.15,.172),(.27,.118)],cream,8)
    bell.turn(side*1.41,2.76,0,[(0,.19),(.11,.039)],brass,8)
chime=brush('BronzeChime',local(loc,yaw,(0,2.854,0)),yaw)
chime.turn(0,0,0,[(-1.57,.59),(-1.46,.715),(-1.39,.695),(-1.16,.528),(-.43,.432),(-.27,.292),(-.23,.133),(0,.11)],c('c38d40'),20)
chime.ball(0,-1.59,0,.166,.176,.166,navy,8)
for y,r in [(-1.45,.72),(-1.26,.595),(-.56,.48)]:
    chime.turn(0,y,0,[(0,r),(.058,r)],gold,20)
green.turn(0,0,0,[(.034,1.17),(.064,1.11)],teal,16)
green.turn(0,0,0,[(.062,.81),(.081,.79)],aqua,16)
astro,stars,loc,yaw=station(2,'Orrery','StarLight',2.33)
astro.turn(0,0,0,[(-.1,.883),(.196,.86),(.34,.57),(.49,.49),(.93,.277),(1.18,.87),(1.32,.91)],navy,12)
for y,r in [(.26,.73),(.88,.365),(1.21,.932)]:
    astro.turn(0,y,0,[(0,r),(.087,r)],brass,12)
orbit=brush('SkyRing',local(loc,yaw,(0,2.54,0)),yaw)
stars.ball(0,2.54,0,.356,.356,.356,aqua,16)
for k in range(3):
    r=.68+.231*k
    pts=[(r*cos(a),r*sin(a)*cos(k*1.06),r*sin(a)*sin(k*1.06)) for a in [i*tau/32 for i in range(33)]]
    orbit.wire(pts,.046,gold,7)
    orbit.ball(*pts[3+8*k],.125,.125,.125,[sky,red,cream][k],8)
for s in [-1,1]:
    astro.beam((s*.61,1.28,0),(s*1.15,2.54,0),.128,.153,oak,.023)
    astro.lens(s*1.15,2.54,.08,.131,brass)
    stars.lens(s*1.15,2.54,.117,.084,cream)
for i in range(24):
    a=tau*i/24
    astro.beam((.91*sin(a),1.326,.91*cos(a)),(.72*sin(a),1.326,.72*cos(a)),.05,.019,gold)
astro.turn(0,1.265,0,[(0,.086),(1.2,.057)],brass,8)
stars.star(.32,3.54,.43,.21,paper)
pavilion,hearth,loc,yaw=station(3,'Pavilion','VigilLight',2.77)
for k in range(8):
    a=(k+.5)*tau/8
    x,z=1.77*cos(a),1.77*sin(a)
    pavilion.turn(x,0,z,[(-.64,.159),(3.46,.138)],cedar,8)
    for y in [0,2.72,3.19]:
        pavilion.turn(x,y,z,[(0,.196),(.21,.195)],brass if y>0 else navy,8)
    pavilion.beam((x,2.54,z),(x*.64,3.34,z*.64),.154,.187,oak,.024)
    a2 = a + pi/4
    half = a + pi/8
    fx, fz = 1.81*cos(half), 1.81*sin(half)
    pavilion.wire([(x,3.14,z),(fx,2.82,fz),(1.77*cos(a2),3.14,1.77*sin(a2))],.033,brass,5)
    pavilion.turn(fx,2.76,fz,[(0,.14),(.09,.074)],brass,8)
    hearth.turn(fx,2.49,fz,[(0,.085),(.161,.14),(.273,.12)],paper,8)
    if k in (1,2,3,4,5):
        for y in (.37,.85):
            pavilion.beam((x,y,z),(1.77*cos(a2),y,1.77*sin(a2)),.107,.103,oak,.019)
pavilion.turn(0,0,0,[(-.67,2.13),(.099,2.16)],oak,8,pi/8)
pavilion.turn(0,0,0,[(3.31,2.38),(3.54,2.41)],walnut,8,pi/8)
for layer in range(7):
    r=2.65-layer*.34
    pavilion.turn(0,3.5+layer*.30,0,[(0,r),(.12,r),(.42,r-.432)],light(teal,1+layer*.17),8,pi/8)
    pavilion.turn(0,3.5+layer*.30,0,[(0,r+.01),(.073,r+.01)],brass if layer in [0,6] else navy,8,pi/8)
pavilion.turn(0,0,0,[(5.55,.29),(5.95,.18),(7.43,.066)],brass,9)
pavilion.ball(0,7.42,0,.183,.212,.183,gold)
sails=brush('Breeze',local(loc,yaw,(0,6.57,.303)),yaw)
for k in range(6):
    a=k*tau/6
    pts=[(r*cos(a+t),r*sin(a+t)) for r,t in [(.14,0),(.72,.06),(1.36,.44),(1.08,.82),(.52,.43)]]
    sails.plate(pts,0,.055,paper if k%2 else c('db6340'))
sails.lens(0,0,.05,.24,gold)
pavilion.turn(0,0,0,[(.07,.58),(.23,.64),(.34,.453),(.93,.35),(1.13,.58)],navy,12)
hearth.turn(0,1.11,0,[(0,.44),(.79,.45),(1.01,.26)],gold,8)
pavilion.turn(0,2.07,0,[(0,.52),(.22,.136),(.42,.07)],teal,8)
for k in range(8):
    a=tau*k/8
    pavilion.turn(.46*cos(a),1.09,.46*sin(a),[(0,.031),(1.02,.031)],brass,6)

ink.group('Windrose | Garden')
bark=brush('CliffPines')
leaf=brush('PineBranches')
petals=brush('Petals')
grass=brush('MarshGrass')
for x,z,h in [(-13,-14,6.87),(-16,-10,4.48),(-8,-16,4.7),(5.8,-17.5,6),(8.3,-15,3.66),(17,-10.5,5.84),(17,2,4.16),(16,13,6.6),(8,15,5.44),(-6,16,4.45),(-17,9,5),(-16,1,3.7)]:
    y=bed(x,z)-.21
    bark.turn(x,y,z,[(-.34,.32),(.83,.221),(h*.88,.054)],cedar,8)
    sweep=u(-.59,.59)
    color=choose([c('377e58'),c('539459'),c('428663')])
    for j in range(4):
        r=h*(.289-.033*j)
        base=y+h*(.27+.158*j)
        for m in range(3):
            amp=r*[1.,.68,.39][m]
            a0=m*tau/3+j*.37
            ring=[]
            tip=(x+sweep*(j+1)*.27,base+h*.33,z)
            for step in range(12):
                a=a0+step*tau/12
                length=amp*(1. if step%2 else .8)
                ring.append((x+cos(a)*length+sweep*j*.27,base+.28*m+.18*(step%2),z+sin(a)*length))
            leaf.part(ring+[tip],[(i,(i+1)%12,12) for i in range(12)]+[list(reversed(range(12)))],
                      lambda k: light(color,(.65+.34*j+.22*m)*(.82 if k%2 else 1.19)))
for k in range(370):
    a=u(0,tau)
    r=choose([u(8,11),u(14.9,17.8)])
    x,z=r*cos(a),r*sin(a)
    if z>0 and abs(x)<2.2:continue
    if min(abs(x*tz-z*tx)/hypot(tx,tz) for tx,tz in STATIONS)<1.31:continue
    y=bed(x,z)
    for j in range(6):
        dx,dz=x+u(-.41,.41),z+u(-.41,.41)
        h=u(.16,.42)
        grass.part([(dx-.126,y-.07,dz),(dx+.12,y-.07,dz+.069),(dx+u(-.13,.13),y+h,dz-.09)],[(0,1,2)],choose([c('629233'),c('8ac04c'),c('d0da5d')]))
    if k%2:
        tint=choose([c('ffe48e'),c('ec7451'),c('8b84eb'),c('f5eee5')])
        for j in range(4):
            dx,dz=x+u(-.32,.32),z+u(-.32,.32)
            h=u(.24,.52)
            petals.beam((dx,y,dz),(dx,y+h,dz),.024,.024,c('609340'))
            petals.turn(dx,y+h,dz,[(0,.036),(.086,.123),(.102,.046)],tint,6)
            petals.turn(dx,y+h+.099,dz,[(0,.046),(.023,.041)],gold,5)

for k in range(8):
    # Leave south open for the player and boat.
    angle=(k+.29)*tau/8
    if sin(angle)>.86: continue
    x,z=12*cos(angle),12*sin(angle)
    if min(hypot(x-sx,z-sz) for sx,sz in STATIONS)<3.3:continue
    wood.turn(x,0,z,[(-.121,.128),(.123,.145),(.262,.094),(1.315,.074)],cedar,8)
    wood.turn(x,1.239,z,[(0,.207),(.143,.222)],brass,8)
    lamps.turn(x,1.38,z,[(0,.146),(.342,.192)],cream,8)
    wood.turn(x,1.717,z,[(0,.286),(.145,.106),(.266,.035)],teal,8)
for j in range(2):
    direction = -1 if j==0 else 1
    rope=[]
    for k in range(3):
        x,z=direction*(2.83+2.38*k),-15.06+.37*k*k
        top=3.37-.245*k
        wood.turn(x,0,z,[(-.156,.073),(top,.057)],oak,7)
        lamps.ball(x,top+.043,z,.097,.097,.097,cream,6)
        rope.append(Vector((x,top-.21,z)))
    for start,end in zip(rope,rope[1:]):
        mid=(start+end)*.5-Vector((0,.32,0))
        details.wire([start,mid,end],.032,paper,5)
        for k in range(5):
            t=(k+.5)/5
            top=start.lerp(end,t)-Vector((0,.32*(1-abs(2*t-1)),0))
            details.part([top+Vector((-.18,0,0)),top+Vector((.18,0,0)),top+Vector((.12,-.58,.127))],
                         [(0,1,2)], [c('db5b44'),paper,teal,paper,gold][k])

ink.photo_view((X,Y,Z),(X+12,Y+36,Z+49),58)
objects=[part.finish() for part in parts if part.faces]
shore_wash(objects[0])
print('WINDROSE', [(obj.name,len(obj.data.polygons)) for obj in objects])
bpy.context.view_layer.update()
ink.publish('Windrose','windrose')
