"""Renders the three walls of the shift screen from the 1933 dishroom.

Builds the room with build_dishroom.py, adds the things the player uses during a shift,
then looks at each wall in turn. Run from the repository root:
  blender -b --factory-startup -P tools/blender/build_shift_walls.py -- [options]

  --out DIR      output folder (default: art/backgrounds/shift_walls)
  --walls a,b    left, center, right (default: all)
  --passes a,b   room, dark, shutter, props, depth, peephole, dish (default: all)
  --scale F      1.0 is 1920 x 1080 (default: 1.0). Use less for previews.
  --samples N    Cycles samples (default: 80)
  --threads N    CPU threads (default: 12)
  --device NAME  CPU or OPTIX (default: CPU)
  --save FILE    also save the .blend

Output:
  <wall>_room.png     lamp on, without the things that move
  <wall>_dark.png     lamp off, half size
  <wall>_depth.png    1 / distance in metres, quarter size, used while turning
  center_shutter.png  closed shutter, cropped to the hatch (and center_shutter_dark.png)
  <wall>_<prop>.png   one moving thing with a transparent background
  peephole.png        the kitchen behind the shutter
  dish_clean.png, dish_dirty.png, sponge.png  what the player holds
  layout.json         where every picture belongs on its 1920 x 1080 wall, in pixels
"""
import argparse
import json
import math
import os
import random
import sys
from types import SimpleNamespace

import bpy
import numpy as np
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

ap = argparse.ArgumentParser()
ap.add_argument("--out", default="art/backgrounds/shift_walls")
ap.add_argument("--walls", default="left,center,right")
ap.add_argument("--passes", default="room,dark,shutter,props,depth,peephole,dish")
ap.add_argument("--scale", type=float, default=1.0)
ap.add_argument("--samples", type=int, default=80)
ap.add_argument("--threads", type=int, default=12)
ap.add_argument("--device", default="CPU")
ap.add_argument("--save", default="")
args = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])

# Build the room without rendering anything.
ROOM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "build_dishroom.py")
sys.argv = ["blender", "--", "--passes", "", "--region", "0,0,1,1", "--samples", str(args.samples), "--threads", str(args.threads), "--device", args.device]
_g = {"__name__": "build_dishroom", "__file__": ROOM}
with open(ROOM, encoding="utf-8") as fh:
    exec(compile(fh.read(), ROOM, "exec"), _g)
B = SimpleNamespace(**_g)
scene, r, cy = B.scene, B.r, B.cy
R = random.uniform
XL, XR, H, SZ, SY = B.XL, B.XR, B.H, B.SZ, B.SY
W, HT = 1920, 1080

# Camera per wall: position, turn around Z in degrees, focal length and horizon in pixels.
VIEWS = {
    "left": {"pos": (XL + 3.15, -1.75, 1.40), "turn": 90, "focal": 1237, "horizon": 450, "wall": 3.15},
    "center": {"pos": (0.0, -3.90, 2.00), "turn": 0, "focal": 1560, "horizon": 260, "wall": 3.90},
    "right": {"pos": (XR - 3.15, -2.20, 1.40), "turn": -90, "focal": 1237, "horizon": 480, "wall": 3.15},
}


# --------------------------------------------------------------------------
# Bookkeeping
# --------------------------------------------------------------------------
def everything():
    return {o.name for o in bpy.data.objects}


def since(before):
    return [o for o in bpy.data.objects if o.name not in before]


def middle(o):
    pts = [o.matrix_world @ Vector(c) for c in o.bound_box]
    return sum(pts, Vector()) / 8


def pick(x, y, z, names=None):
    """Objects whose centre lies in a box."""
    out = []
    for o in bpy.data.objects:
        if o.type not in ("MESH", "CURVE") or (names and not o.name.startswith(names)):
            continue
        c = middle(o)
        if x[0] <= c.x <= x[1] and y[0] <= c.y <= y[1] and z[0] <= c.z <= z[1]:
            out.append(o)
    return out


bpy.context.view_layer.update()
SINK = pick((-1.5, 1.5), (-1.12, -0.02), (0.02, 1.16))
CRATES = pick((1.0, 2.13), (-2.5, -1.7), (0.0, 0.95), ("crate", "tube"))
MOP = pick((1.3, 2.0), (-1.2, 0.0), (0.0, 0.8), ("bucket", "broom", "tube", "ring"))
# The gameplay props take these places.
replaced = {o.name for o in (
    pick((1.70, 2.12), (-1.46, -0.10), (1.10, 2.10), ("plate", "pot", "tube", "pan", "ring", "lathe", "cyl"))
    + pick((1.95, 2.12), (-2.72, -1.60), (1.55, 1.95))
    + pick((XL, XL + 0.12), (-1.92, -1.74), (1.27, 1.47))
    + pick((-1.30, -0.98), (-0.85, -0.50), (0.78, 0.95), ("plate",)))}
SINK = [o for o in SINK if o.name not in replaced]
for name in replaced:
    bpy.data.objects.remove(bpy.data.objects[name])

MOVING = {"left": {}, "center": {}, "right": {}}


def moving(wall, name, before):
    MOVING[wall][name] = since(before)


# --------------------------------------------------------------------------
# Extra materials
# --------------------------------------------------------------------------
RED = B.metal_mat("red_paint", (0.30, 0.030, 0.018), (0.17, 0.018, 0.012), 0.34, 0.38, 0.15, False, (0.075, 0.035, 0.022))
ENAMEL = B.metal_mat("enamel", (0.52, 0.48, 0.38), (0.40, 0.36, 0.27), 0.30, 0.25, 0.0, True, (0.13, 0.058, 0.026))
INK = B.plain_mat("ink", (0.022, 0.018, 0.015), 0.45)
BOILER = B.metal_mat("boiler", (0.085, 0.080, 0.070), (0.050, 0.046, 0.040), 0.46, 0.46, 0.7, True, (0.115, 0.050, 0.026))
GLASS = B.plain_mat("dark_glass", (0.010, 0.011, 0.012), 0.06, Specular_IOR_Level=0.8)
VOID = B.plain_mat("void", (0.002, 0.002, 0.002), 1.0, Specular_IOR_Level=0.0)
RUBBER = B.plain_mat("rubber", (0.030, 0.022, 0.018), 0.65)
STRAW = B.rough_mat("straw", (0.33, 0.23, 0.10), (0.20, 0.13, 0.055), (0.07, 0.042, 0.02), 26, 0.95, 0.8, 120)
WRAP = B.rough_mat("wrap", (0.34, 0.30, 0.22), (0.24, 0.20, 0.14), (0.10, 0.075, 0.05), 9, 0.97, 0.7, 150)
RAG = B.rough_mat("rag", (0.135, 0.125, 0.075), (0.070, 0.062, 0.036), (0.030, 0.025, 0.015), 8, 0.80, 0.6, 150)
LINEN = B.rough_mat("linen", (0.44, 0.40, 0.32), (0.30, 0.265, 0.20), (0.13, 0.10, 0.065), 7, 0.97, 0.5, 170)
APRON = B.rough_mat("apron", (0.27, 0.235, 0.17), (0.15, 0.125, 0.085), (0.10, 0.030, 0.018), 3.0, 0.97, 0.5, 150)
PAPER = B.rough_mat("dial_paper", (0.60, 0.54, 0.40), (0.48, 0.42, 0.29), (0.26, 0.19, 0.10), 9, 0.6, 0.1, 40)
MURK = B.plain_mat("murk", (0.050, 0.044, 0.024), 0.05, Specular_IOR_Level=0.8)
FIRE = B.emit_mat("fire", (1.0, 0.25, 0.045), 2.2)
BAR = B.emit_mat("bar", (1.0, 0.22, 0.04), 2.6)
BAR_OFF = B.plain_mat("bar_off", (0.10, 0.075, 0.06), 0.8)


def dirty_plate_mat():
    """A plate straight from the dining room: sauce, crust and a grease film."""
    m = B.Mat("dirty_plate")
    base = m.mix(m.step(m.noise(6, 6, seed=1), 0.35, 0.7), (0.44, 0.39, 0.29), (0.23, 0.17, 0.095))
    film = m.step(m.noise(10, 5, 0.55, seed=11), 0.40, 0.66)
    base = m.mix(m.math("MULTIPLY", film, 0.75), base, (0.15, 0.10, 0.045))
    sauce = m.step(m.noise(11, 3, 0.45, seed=8, distort=0.2), 0.555, 0.60)
    base = m.mix(sauce, base, m.mix(m.noise(38, 5, seed=3), (0.105, 0.036, 0.013), (0.050, 0.022, 0.010)))
    crust = m.math("MULTIPLY", m.step(m.noise(62, 5, 0.7, seed=5), 0.57, 0.62), m.step(m.noise(9, 3, seed=6), 0.42, 0.58))
    base = m.mix(m.math("MULTIPLY", crust, 0.9), base, (0.085, 0.050, 0.020))
    m.set(Base_Color=base, Roughness=m.step(sauce, 0, 1, 0.45, 0.18))
    return m.bump(m.math("ADD", m.math("MULTIPLY", sauce, 0.6), m.math("MULTIPLY", crust, 0.4)), 0.9, 0.003).mat


def clean_plate_mat():
    m = B.Mat("clean_plate")
    c = m.mix(m.step(m.noise(9, 6, seed=1), 0.4, 0.75, 0, 0.35), (0.66, 0.63, 0.54), (0.48, 0.43, 0.33))
    crack = m.math("MULTIPLY", m.cracks(16, 0.010, 2.0), 0.35)
    m.set(Base_Color=m.mix(crack, c, (0.24, 0.18, 0.11)), Roughness=0.12, Specular_IOR_Level=0.6)
    return m.mat


DIRTY, CLEAN = dirty_plate_mat(), clean_plate_mat()


# --------------------------------------------------------------------------
# Small builders
# --------------------------------------------------------------------------
def rivet(p, n, s=0.010, mat=None):
    q = Vector((0, 0, 1)).rotation_difference(Vector(n))
    ob = B.lathe([(0, 0.7 * s), (0.7 * s, 0.5 * s), (s, 0), (s, -0.4 * s)], mat or B.IRON, p, segs=14, name="rivet")
    ob.rotation_mode = "QUATERNION"
    ob.rotation_quaternion = q
    return ob


def drape(top, u, n, width, length, mat, seed, folds=17.0, gather=0.35, depth=0.014, bib=0.0):
    """Cloth hanging from one point. u runs along the wall, n points into the room.
    With bib set it is an apron instead: a chest piece of that width above the full skirt."""
    top, u, n = Vector(top), Vector(u), Vector(n)
    nu, nv, v = 46, 40, []
    for j in range(nv + 1):
        q = j / nv
        w = width * (gather + (1 - gather) * (1 - math.exp(-q * 4.6)))
        if bib:
            t = min(1.0, max(0.0, (q - 0.24) / 0.16))
            w = bib + (width - bib) * t * t * (3 - 2 * t)
        for i in range(nu + 1):
            p = i / nu
            fold = depth * (0.7 + 0.8 * q) * (math.sin(p * folds + seed + 1.2 * math.sin(q * 3 + seed)) + 0.45 * math.sin(p * folds * 1.8 + seed * 2 + q * 2))
            hem = 0.05 * length * math.sin(p * 5 + seed) + 0.09 * length * abs(p - 0.5)
            arch = 0.10 * length * math.sin(math.pi * p) * (1 - q)
            if bib:
                hem *= 0.3
                arch = 0.0
            else:
                # The corners of a square cloth hang lower than its middle
                hem += 0.20 * length * abs(math.sin(p * math.tau + 0.4 * seed))
            v.append(top + u * ((p - 0.5) * w) + n * (depth * 2.0 + fold) - Vector((0, 0, q * (length + hem) - arch)))
    f = [(j * (nu + 1) + i, j * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i) for j in range(nv) for i in range(nu)]
    ob = B.mesh("drape", v, f, mat, smooth=180)
    ob.modifiers.new("thick", "SOLIDIFY").thickness = 0.004
    return ob


def disc(center, normal, radius, mat, thick=0.004):
    c, n = Vector(center), Vector(normal).normalized()
    return B.cyl(c, c + n * thick, radius, mat, "disc")


# --------------------------------------------------------------------------
# Left wall: light switch, electric heater, apron
# --------------------------------------------------------------------------
LEVER = Vector((XL + 0.105, -1.905, 1.305))
B.span(XL + 0.008, XL + 0.085, -2.025, -1.785, 1.120, 1.490, B.IRON, 0.012, "switch_box")
B.span(XL + 0.080, XL + 0.094, -2.005, -1.805, 1.140, 1.470, B.BRASS, 0.006, "switch_plate")
B.span(XL + 0.090, XL + 0.098, -1.930, -1.880, 1.180, 1.430, VOID, 0.003, "switch_slot")
for y in (-1.985, -1.825):
    for z in (1.160, 1.450):
        rivet((XL + 0.094, y, z), (1, 0, 0), 0.010)
B.ring((XL + 0.094, -1.845, 1.420), 0.016, 0.004, B.IRON, (1, 0, 0))
for state, up in (("light_switch_on", 1), ("light_switch_off", -1)):
    before = everything()
    tip = LEVER + Vector((0.075, 0, 0.105 * up))
    B.cyl(LEVER, tip, 0.011, B.CUTLERY)
    B.lathe([(0, 0.030), (0.016, 0.026), (0.026, 0.012), (0.027, -0.004), (0.018, -0.020), (0, -0.026)], RED, tip, segs=28)
    B.cyl(LEVER - Vector((0, 0.03, 0)), LEVER + Vector((0, 0.03, 0)), 0.014, B.IRON)
    moving("left", state, before)

hy0, hy1, hz0, hz1 = -0.485, -0.060, 0.130, 0.770
B.span(XL + 0.012, XL + 0.030, hy0, hy1, hz0, hz1, B.DUCT, 0.006, "heater_back")
for y in (hy0, hy1):
    B.span(XL + 0.012, XL + 0.135, y - 0.010, y + 0.010, hz0, hz1, B.IRON, 0.006, "heater_side")
for z in (hz0, hz1):
    B.span(XL + 0.012, XL + 0.140, hy0 - 0.010, hy1 + 0.010, z - 0.012, z + 0.012, B.IRON, 0.006, "heater_rim")
heat_bars = [B.cyl((XL + 0.075, hy0 + 0.02, z), (XL + 0.075, hy1 - 0.02, z), 0.0125, BAR, "heat_bar") for z in (0.245, 0.375, 0.505, 0.635)]
for i in range(8):
    y = hy0 + 0.030 + i * (hy1 - hy0 - 0.060) / 7
    B.tube([(XL + 0.125, y, hz0), (XL + 0.150, y, hz0 + 0.05), (XL + 0.150, y, hz1 - 0.05), (XL + 0.125, y, hz1)], 0.0035, B.CUTLERY, 0.02)
for y in (hy0 + 0.03, hy1 - 0.03):
    B.cyl((XL + 0.07, y, 0), (XL + 0.07, y, hz0), 0.014, B.IRON)
B.tube([(XL + 0.03, hy0 + 0.05, hz1), (XL + 0.03, hy0 + 0.05, 0.86), (XL + 0.03, hy0 - 0.02, 0.90)], 0.007, B.BLACK, 0.03)

B.span(XL + 0.008, XL + 0.032, -3.62, -3.02, 1.86, 1.94, B.WOODY, 0.005, "coat_rail")
for y in (-3.52, -3.32, -3.12):
    B.tube([(XL + 0.03, y, 1.91), (XL + 0.085, y, 1.895), (XL + 0.095, y, 1.93)], 0.006, B.IRON, 0.012)
drape((XL + 0.062, -3.32, 1.77), (0, 1, 0), (1, 0, 0), 0.54, 0.80, APRON, 1.3, 13, 0.30, 0.016, bib=0.27)
B.tube([(XL + 0.090, -3.32 - 0.125, 1.765), (XL + 0.075, -3.32 - 0.050, 1.88), (XL + 0.085, -3.32, 1.935), (XL + 0.075, -3.32 + 0.050, 1.88), (XL + 0.090, -3.32 + 0.125, 1.765)], 0.0065, APRON, 0.03)
for side, drop in ((-1, 0.40), (1, 0.33)):
    B.tube([(XL + 0.095, -3.32 + side * 0.250, 1.45), (XL + 0.115, -3.32 + side * 0.292, 1.36), (XL + 0.105, -3.32 + side * 0.285, 1.45 - drop)], 0.0055, APRON, 0.03)

# --------------------------------------------------------------------------
# Centre wall
# --------------------------------------------------------------------------
# On the shutter: peephole and pull handle. They ride up with it.
before = everything()
PEEP = Vector((0.0, -0.030, 1.800))
B.lathe([(0.088, 0.030), (0.096, 0.036), (0.128, 0.030), (0.142, 0.012), (0.146, 0), (0.146, -0.012), (0.088, -0.012)], B.BRASS, PEEP, (math.pi / 2, 0, 0), 64, "peephole")
B.lathe([(0.076, 0.012), (0.086, 0.026), (0.092, 0.012)], B.IRON, PEEP, (math.pi / 2, 0, 0), 64, "peephole_lip")
B.lathe([(0, 0.022), (0.040, 0.019), (0.082, 0.004)], GLASS, PEEP, (math.pi / 2, 0, 0), 64, "peephole_glass", 180)
for i in range(6):
    a = math.pi / 6 + i * math.pi / 3
    rivet(PEEP + Vector((0.118 * math.cos(a), -0.033, 0.118 * math.sin(a))), (0, -1, 0), 0.011)
for x in (-0.24, 0.24):
    B.span(x - 0.035, x + 0.035, -0.036, -0.014, 1.285, 1.395, B.IRON, 0.006, "handle_foot")
    rivet((x, -0.037, 1.375), (0, -1, 0), 0.008)
    rivet((x, -0.037, 1.305), (0, -1, 0), 0.008)
    B.cyl((x, -0.030, 1.340), (x, -0.078, 1.340), 0.013, B.IRON)
B.cyl((-0.265, -0.078, 1.340), (0.265, -0.078, 1.340), 0.0185, B.BRASS)
rivet((0.44, -0.030, 1.965), (0, -1, 0), 0.016, B.BRASS)
on_shutter = since(before)
B.shutter.extend(on_shutter)

before = everything()
drape((0.44, -0.030, 1.965), (1, 0, 0), (0, -1, 0), 0.20, 0.27, LINEN, 0.4, 13, 0.16, 0.010)
moving("center", "wipe_cloth", before)

# Tool board with the harmonica and the wet rag
for i, z in enumerate((1.720, 1.862, 2.004)):
    B.span(-1.72 + 0.006 * (i % 2), -1.02 - 0.005 * i, -0.040, -0.014, z, z + 0.136, B.WOODX, 0.005, "tool_board")
for x in (-1.60, -1.14):
    B.span(x - 0.025, x + 0.025, -0.052, -0.038, 1.735, 2.125, B.WOODZ, 0.004)
for x in (-1.60, -1.14):
    for z in (1.79, 2.07):
        rivet((x, -0.053, z), (0, -1, 0), 0.009)
before = everything()
hx, hz = -1.495, 1.965
B.span(hx - 0.120, hx + 0.120, -0.090, -0.050, hz + 0.016, hz + 0.040, B.CUTLERY, 0.008, "harmonica_top")
B.span(hx - 0.120, hx + 0.120, -0.090, -0.050, hz - 0.040, hz - 0.016, B.CUTLERY, 0.008, "harmonica_bottom")
B.span(hx - 0.112, hx + 0.112, -0.084, -0.052, hz - 0.017, hz + 0.017, VOID, 0.002, "harmonica_comb")
for i in range(11):
    x = hx - 0.105 + i * 0.021
    B.span(x - 0.003, x + 0.003, -0.087, -0.055, hz - 0.017, hz + 0.017, B.WOODZ, 0.0008)
for s in (-1, 1):
    B.span(hx + s * 0.108 - 0.008, hx + s * 0.108 + 0.008, -0.094, -0.050, hz - 0.036, hz + 0.036, B.BRASS, 0.003)
moving("center", "harmonica", before)
for x in (hx - 0.07, hx + 0.07):
    B.cyl((x, -0.045, hz - 0.052), (x, -0.105, hz - 0.046), 0.005, B.IRON)
rivet((-1.235, -0.046, 2.045), (0, -1, 0), 0.014, B.IRON)
before = everything()
drape((-1.235, -0.046, 2.045), (1, 0, 0), (0, -1, 0), 0.21, 0.255, RAG, 2.2, 15, 0.18, 0.013)
moving("center", "dirty_rag", before)

# Slam lever: a slotted track beside the bell
LVX = 1.605
B.span(LVX - 0.050, LVX + 0.050, -0.045, -0.012, 1.480, 2.130, B.IRON, 0.008, "lever_track")
B.span(LVX - 0.012, LVX + 0.012, -0.049, -0.040, 1.540, 2.070, VOID, 0.002, "lever_slot")
for z in (1.505, 2.105):
    rivet((LVX, -0.046, z), (0, -1, 0), 0.011)
before = everything()
B.cyl((LVX, -0.040, 2.030), (LVX, -0.105, 2.030), 0.012, B.CUTLERY)
B.lathe([(0, 0), (0.020, 0.003), (0.024, 0.016), (0.021, 0.060), (0.0215, 0.110), (0.024, 0.154), (0.020, 0.167), (0, 0.170)], RED, (LVX - 0.085, -0.110, 2.030), (0, math.pi / 2, 0), 28)
moving("center", "slam_lever", before)

# "Hush" sign in enamel, without words so it needs no translation
before = everything()
SX, SZZ = 1.900, 1.935
B.span(SX - 0.145, SX + 0.145, -0.030, -0.018, SZZ - 0.195, SZZ + 0.195, INK, 0.004, "sign_edge")
B.span(SX - 0.133, SX + 0.133, -0.034, -0.020, SZZ - 0.183, SZZ + 0.183, ENAMEL, 0.004, "sign")
B.ring((SX, -0.034, SZZ + 0.020), 0.098, 0.0050, INK, (0, 1, 0))
for s in (-1, 1):
    B.tube([(SX + s * 0.060, -0.035, SZZ + 0.062), (SX + s * 0.020, -0.035, SZZ + 0.052)], 0.0052, INK)
    B.tube([(SX + s * 0.058, -0.035, SZZ + 0.092), (SX + s * 0.022, -0.035, SZZ + 0.076)], 0.0038, INK)
B.ring((SX, -0.034, SZZ - 0.020), 0.019, 0.0050, INK, (0, 1, 0))
B.tube([(SX + 0.022, -0.034, SZZ - 0.150), (SX + 0.012, -0.038, SZZ - 0.070), (SX + 0.002, -0.038, SZZ + 0.004)], 0.0145, INK, 0.03)
B.tube([(SX + 0.022, -0.042, SZZ - 0.152), (SX + 0.012, -0.046, SZZ - 0.070), (SX + 0.002, -0.046, SZZ + 0.002)], 0.0105, ENAMEL, 0.03)
for x in (SX - 0.118, SX + 0.118):
    for z in (SZZ - 0.168, SZZ + 0.168):
        rivet((x, -0.035, z), (0, -1, 0), 0.007)
moving("center", "hush_sign", before)

# Sight glass for the water level
GX, GZ0, GZ1 = -1.130, 1.000, 1.420
B.span(GX - 0.042, GX + 0.042, -0.026, -0.012, GZ0 - 0.040, GZ1 + 0.040, B.BRASS, 0.006, "gauge_plate")
B.span(GX - 0.022, GX + 0.022, -0.030, -0.022, GZ0, GZ1, VOID, 0.002, "gauge_slot")
for z in (GZ0 - 0.012, GZ1 + 0.012):
    B.cyl((GX, -0.026, z), (GX, -0.066, z), 0.013, B.BRASS)
    B.cyl((GX, -0.050, z - 0.016), (GX, -0.050, z + 0.016), 0.027, B.BRASS)
B.tube([(GX, -0.050, GZ0 - 0.03), (GX, -0.050, SZ + 0.02)], 0.010, B.BRASS)

# Plug on its chain at the right end of the sink
before = everything()
PX, PY = 0.985, SY - 0.026
for i in range(13):
    B.lathe([(0, 0.0065), (0.0046, 0.0046), (0.0065, 0), (0.0046, -0.0046), (0, -0.0065)], B.CUTLERY, (PX + 0.002 * math.sin(i * 1.7), PY, SZ - 0.020 - i * 0.0135), segs=12)
B.ring((PX, PY, SZ - 0.202), 0.014, 0.0032, B.CUTLERY, (0, 1, 0))
B.lathe([(0, 0.016), (0.012, 0.015), (0.014, 0.004), (0.040, 0.002), (0.043, -0.010), (0.036, -0.046), (0, -0.050)], RUBBER, (PX, PY, SZ - 0.226), segs=40)
moving("center", "drain_plug", before)

# One dirty plate, drawn as many times as there are plates waiting
before = everything()
B.plate((-1.12, -0.66, SZ + 0.003), 0.145, (0, 0, 0.4), DIRTY)
moving("center", "dirty_plate", before)

# Water over the rim of both basins
before = everything()
wx0, wx1, wy0, wy1 = B.BAS[0][0], B.BAS[1][1], SY + 0.03, B.by1
B.span(wx0, wx1, wy0, wy1, SZ - 0.004, SZ + 0.006, MURK, 0.004, "flood")
state = random.getstate()
random.seed(77)
for _ in range(46):
    x, y, k = R(wx0 + 0.06, wx1 - 0.06), R(wy0 + 0.05, wy1 - 0.05), R(0.018, 0.075)
    o = B.lathe([(0, 0.16), (0.5, 0.14), (0.85, 0.07), (1, 0)], B.FOAM, (x, y, SZ + 0.006), (0, 0, R(0, 3)), 20, "foam_island", 180)
    o.scale = (k, k * R(0.5, 0.9), 0.10)
random.setstate(state)
moving("center", "sink_water", before)

# --------------------------------------------------------------------------
# Right wall: rack, vent, broom, boiler
# --------------------------------------------------------------------------
sx = B.sx
SHELVES = (1.76, 1.17, 0.58)
B.span(sx, XR - 0.012, -1.42, -0.14, 0.58, 0.61, B.WOODY, 0.005, "shelf")
B.span(sx - 0.004, sx + 0.022, -1.42, -0.14, 0.552, 0.614, B.WOODY, 0.005, "shelf")
for y in (-1.36, -0.30):
    B.span(XR - 0.055, XR - 0.010, y - 0.026, y + 0.026, 0.28, 0.75, B.WOODZ, 0.005)
    B.box((sx + 0.155, y, 0.455), (0.34, 0.035, 0.040), B.WOODX, 0.004, (0, math.radians(-38), 0))
shelf_parts = pick((1.70, 2.13), (-1.50, -0.10), (0.25, 2.0), ("shelf", "box"))
RACK_Y = [-0.30 - i * 0.240 for i in range(5)]
before = everything()
for z in SHELVES:
    for y in RACK_Y:
        B.plate((sx + 0.150, y, z + 0.030 + 0.112), 0.112, (0, math.radians(-76), 0), CLEAN)
moving("right", "rack", before)
for z in SHELVES:
    B.tube([(sx + 0.105, -1.40, z + 0.052), (sx + 0.105, -0.16, z + 0.052)], 0.006, B.WOODY)

VY0, VY1, VZ0, VZ1 = -2.72, -1.72, 1.70, 2.32
B.span(XR - 0.014, XR - 0.010, VY0, VY1, VZ0, VZ1, VOID, 0, "vent_hole")
for z in (VZ0, VZ1):
    B.span(XR - 0.050, XR - 0.008, VY0 - 0.045, VY1 + 0.045, z - 0.045, z + 0.045, B.DUCT, 0.008, "vent_frame")
for y in (VY0, VY1):
    B.span(XR - 0.050, XR - 0.008, y - 0.045, y + 0.045, VZ0, VZ1, B.DUCT, 0.008, "vent_frame")
for y in (VY0, (VY0 + VY1) / 2, VY1):
    for z in (VZ0, VZ1):
        rivet((XR - 0.050, y, z), (-1, 0, 0), 0.012)
before = everything()
n_bars = 9
for i in range(n_bars):
    z = VZ0 + 0.045 + (i + 0.5) * (VZ1 - VZ0 - 0.090) / n_bars
    B.box((XR - 0.045, (VY0 + VY1) / 2, z), (0.034, VY1 - VY0 - 0.080, 0.006), B.STEEL, 0.001, (0, math.radians(38), 0), "vent_bar")
for y in (VY0 + 0.27, VY1 - 0.27):
    B.span(XR - 0.064, XR - 0.056, y - 0.011, y + 0.011, VZ0 + 0.03, VZ1 - 0.03, B.RUSTY, 0.002, "vent_strap")
moving("right", "vent", before)


def broom(name, wrapped):
    before = everything()
    foot, top = Vector((XR - 0.20, -1.60, 0.02)), Vector((XR - 0.045, -1.60, 1.38))
    B.cyl(foot, top, 0.0145, B.WOODZ)
    d = (top - foot).normalized()
    B.cyl(top - d * 0.02, top + d * 0.05, 0.030, RED if not wrapped else B.IRON)
    v, f = [], []
    if wrapped:
        B.lathe([(0, 0), (0.045, 0.0), (0.075, 0.05), (0.095, 0.15), (0.088, 0.24), (0.050, 0.275), (0, 0.285)], WRAP, top + d * 0.03, (0, 0.11, 0), 28, "broom_wrap", 180)
        for h, rr in ((0.06, 0.080), (0.13, 0.095), (0.20, 0.094)):
            B.ring(top + d * (0.03 + h), rr, 0.005, B.WOODX, d)
    else:
        state = random.getstate()
        random.seed(5)
        for _ in range(420):
            a, b = R(-1, 1), R(-1, 1)
            p = top + d * 0.045 + Vector((b * 0.012, a * 0.022, 0))
            B.tube([p, p + d * R(0.19, 0.25) + Vector((b * 0.022 + R(-0.006, 0.006), a * 0.095 + R(-0.010, 0.010), 0))], 0.0026, STRAW, res=1)
        random.setstate(state)
        for h, w in ((0.075, 0.040), (0.105, 0.052)):
            B.span(top.x - 0.012 + d.x * h, top.x + 0.026 + d.x * h, -1.60 - w, -1.60 + w, top.z + h - 0.004, top.z + h + 0.004, RED, 0.002)
    moving("right", name, before)


broom("broom", False)
broom("broom_wrapped", True)

BC, BR = Vector((XR - 0.42, -3.25, 0)), 0.36
B.lathe([(0, 0.10), (BR - 0.02, 0.10), (BR, 0.12), (BR, 1.98), (BR - 0.03, 2.06), (BR - 0.12, 2.14), (0.10, 2.19), (0, 2.19)], BOILER, BC, segs=96, name="boiler", sharp=60)
for z in (0.17, 0.86, 1.42, 1.96):
    B.lathe([(BR, -0.026), (BR + 0.010, -0.024), (BR + 0.010, 0.024), (BR, 0.026)], B.IRON, BC + Vector((0, 0, z)), segs=96, name="boiler_band")
    for i in range(26):
        a = i * math.tau / 26
        rivet(BC + Vector(((BR + 0.010) * math.cos(a), (BR + 0.010) * math.sin(a), z)), (math.cos(a), math.sin(a), 0), 0.010)
for a in (0.8, 2.3, 3.9, 5.4):
    B.cyl(BC + Vector((0.27 * math.cos(a), 0.27 * math.sin(a), 0)), BC + Vector((0.27 * math.cos(a), 0.27 * math.sin(a), 0.12)), 0.030, B.IRON)
B.tube([BC + Vector((0, 0, 2.15)), BC + Vector((0, 0, H))], 0.060, B.IRON)
B.coupling(BC + Vector((0, 0, 2.30)), (0, 0, 1), 0.082, B.IRON, 0.07)
B.coupling(BC + Vector((0, 0, 2.62)), (0, 0, 1), 0.075, B.RUSTY, 0.03)
B.tube([(XR - 0.42, -3.25, 1.62), (XR - 0.09, -3.80, 1.62), (XR - 0.09, -3.80, H)], 0.030, B.IRON, 0.12)
B.coupling((XR - 0.09, -3.80, 2.0), (0, 0, 1), 0.043, B.IRON, 0.07)
B.tube([(XR - 0.42, -3.25, 0.52), (XR - 0.09, -3.80, 0.52), (XR - 0.09, -4.9, 0.52)], 0.026, B.IRON, 0.12)
B.coupling((XR - 0.09, -4.1, 0.52), (0, 1, 0), 0.038, B.RUSTY, 0.05)
B.tube([(XR - 0.07, -4.05, 0), (XR - 0.07, -4.05, H)], 0.024, B.IRON)
for z in (0.9, 1.7, 2.4):
    B.coupling((XR - 0.07, -4.05, z), (0, 0, 1), 0.035, B.IRON, 0.06)
# Pressure gauge, valve stem and fire door on the side that faces the player
GA = Vector((XR - 0.855, -3.15, 1.71))
B.cyl(GA + Vector((0.12, 0, 0)), GA, 0.022, B.BRASS)
B.lathe([(0, -0.034), (0.140, -0.034), (0.158, -0.026), (0.160, 0.014), (0.150, 0.022), (0.138, 0.018), (0.136, 0.0)], B.BRASS, GA, (0, -math.pi / 2, 0), 72, "gauge")
disc(GA + Vector((0.002, 0, 0)), (-1, 0, 0), 0.138, PAPER)
for i in range(11):
    a = math.radians(225 - 27 * i)
    q = Vector((0, -math.cos(a), math.sin(a)))
    c = GA + Vector((-0.0035, 0, 0))
    B.tube([c + q * (0.098 if i % 5 == 0 else 0.108), c + q * 0.124], 0.0026, INK, res=2)
VC = Vector((XR - 0.905, -3.15, 1.10))
B.cyl(VC + Vector((0.18, 0, 0)), VC + Vector((0.02, 0, 0)), 0.026, B.IRON)
B.lathe([(0, 0), (0.062, 0), (0.066, 0.010), (0.060, 0.024), (0.034, 0.030), (0, 0.030)], B.IRON, VC + Vector((0.13, 0, 0)), (0, -math.pi / 2, 0), 32)
before = everything()
B.ring(VC, 0.150, 0.0175, RED, (1, 0, 0))
for i in range(5):
    a = i * math.tau / 5 + 0.3
    B.tube([VC, VC + Vector((0, 0.150 * math.cos(a), 0.150 * math.sin(a)))], 0.0115, RED)
B.lathe([(0, 0.022), (0.018, 0.020), (0.030, 0.006), (0.030, -0.016), (0, -0.016)], B.BRASS, VC, (0, -math.pi / 2, 0), 32)
moving("right", "valve", before)
FD = Vector((XR - 0.79, -3.15, 0.585))
B.span(FD.x - 0.02, FD.x + 0.06, FD.y - 0.150, FD.y + 0.150, FD.z - 0.115, FD.z + 0.115, B.IRON, 0.012, "fire_door")
B.span(FD.x - 0.024, FD.x - 0.018, FD.y - 0.105, FD.y + 0.105, FD.z - 0.070, FD.z + 0.070, FIRE, 0.002, "fire")
for i in range(6):
    y = FD.y - 0.0875 + i * 0.035
    B.span(FD.x - 0.036, FD.x - 0.022, y - 0.0075, y + 0.0075, FD.z - 0.080, FD.z + 0.080, B.IRON, 0.003)

# --------------------------------------------------------------------------
# Lights that belong to the new things
# --------------------------------------------------------------------------
B.light("AREA", "heater_glow", (XL + 0.24, (hy0 + hy1) / 2, 0.45), 1.7, (1.0, 0.36, 0.11), 0.40, (0, math.radians(-90), 0), lamp=True)
fire_light = B.light("POINT", "fire_glow", (FD.x - 0.16, FD.y, FD.z), 1.2, (1.0, 0.36, 0.10), 0.09)
B.light("AREA", "left_fill", (1.0, -2.9, 2.5), 11.0, (1.0, 0.88, 0.70), 1.6, (0, math.radians(58), 0), lamp=True)
B.light("AREA", "right_fill", (-0.9, -3.3, 2.5), 17.0, (1.0, 0.88, 0.70), 1.6, (0, math.radians(-58), 0), lamp=True)
bpy.context.view_layer.update()

if args.save:
    # The room script writes the file and keeps personal paths out of it.
    bpy.context.preferences.filepaths.save_version = 0
    for screen in bpy.data.screens:
        for area in screen.areas:
            for space in area.spaces:
                if space.type == "FILE_BROWSER" and space.params:
                    space.params.directory = b"/" * 400
                    space.params.directory = b"//"
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(args.save), compress=True)

# --------------------------------------------------------------------------
# Rendering
# --------------------------------------------------------------------------
out = os.path.abspath(args.out)
os.makedirs(out, exist_ok=True)
layout_path = os.path.join(out, "layout.json")
layout = {"walls": {}, "pictures": {}}
if os.path.exists(layout_path):
    with open(layout_path) as fh:
        layout = json.load(fh)
passes, walls = args.passes.split(","), args.walls.split(",")
S = args.scale
all_moving = [o for group in MOVING.values() for objs in group.values() for o in objs]
solid = [o for o in bpy.data.objects if o.type in ("MESH", "CURVE")]


def aim(view):
    v = VIEWS[view]
    cam = B.cam
    cam.lens = 36.0 * v["focal"] / W
    cam.shift_y = -(540 - v["horizon"]) / W
    B.cam_ob.location = v["pos"]
    B.cam_ob.rotation_euler = (math.pi / 2, 0, math.radians(v["turn"]))
    bpy.context.view_layer.update()


def pixel(p):
    c = world_to_camera_view(scene, B.cam_ob, Vector(p))
    return c.x * W, (1 - c.y) * HT


def bounds(objs, pad=4):
    deps = bpy.context.evaluated_depsgraph_get()
    xs, ys = [], []
    for o in objs:
        e = o.evaluated_get(deps)
        for c in e.bound_box:
            x, y = pixel(e.matrix_world @ Vector(c))
            xs.append(x)
            ys.append(y)
    return [max(0, math.floor(min(xs)) - pad), max(0, math.floor(min(ys)) - pad),
            min(W, math.ceil(max(xs)) + pad), min(HT, math.ceil(max(ys)) + pad)]


def depth_at(objs):
    """1 / distance of the middle of a prop, on the same scale as the depth picture."""
    c = sum((middle(o) for o in objs), Vector()) / len(objs)
    return 1.0 / (B.cam_ob.matrix_world.inverted() @ c).z * -1.0


def lamp(on):
    for o in B.lamp_lights + [B.bulb]:
        o.hide_render = not on
    B.shade_in.data.materials[0] = B.SHADE_IN if on else B.IRON
    for o in heat_bars:
        o.data.materials[0] = BAR if on else BAR_OFF
    scene.view_settings.exposure = B.EXPOSURE + (0.0 if on else 1.4)


def show(objs, on):
    for o in objs:
        o.hide_render = not on


def shoot(name, div=1.0, crop=None, alpha=False):
    r.resolution_x, r.resolution_y = round(W * S / div), round(HT * S / div)
    r.use_border = False
    if crop:
        B.border(crop[0] / W, crop[1] / HT, crop[2] / W, crop[3] / HT)
    r.film_transparent = alpha
    r.image_settings.color_mode = "RGBA" if alpha else "RGB"
    path = os.path.join(out, name + ".png")
    r.filepath = path
    bpy.ops.render.render(write_still=True)
    print("rendered", name, flush=True)
    return path


def record(name, rect, **extra):
    layout["pictures"][name] = {"rect": [round(v) for v in rect], **extra}


def only_camera(objs):
    """The camera sees just these; everything else still lights and shadows them."""
    keep = set(o.name for o in objs)
    for o in solid:
        if o.name in bpy.data.objects:
            o.visible_camera = o.name in keep


def cut(path, pieces):
    """Splits one transparent picture into a file per prop."""
    im, a = B.load_pixels(path)
    h, w = a.shape[:2]
    for name, rect in pieces.items():
        x0, y0, x1, y1 = (round(v * S) for v in rect)
        part = a[h - y1:h - y0, x0:x1].copy()
        new = bpy.data.images.new(name, x1 - x0, y1 - y0, alpha=True)
        new.pixels.foreach_set(part.ravel())
        new.filepath_raw = os.path.join(out, name + ".png")
        new.file_format = "PNG"
        new.save()
        bpy.data.images.remove(new)
    bpy.data.images.remove(im)
    os.remove(path)


hx0_, hx1_, hz0_, hz1_ = B.HATCH
for wall in walls:
    aim(wall)
    layout["walls"][wall] = {"depth": round(1.0 / VIEWS[wall]["wall"], 4)}
    groups = MOVING[wall]
    show(all_moving, False)
    show([o for objs in groups.values() for o in objs], True)
    # Things that would stand between the player and the wall
    for o in solid:
        o.visible_camera = True
    for o in (SINK if wall != "center" else []) + (CRATES if wall == "left" else []) + (MOP if wall != "center" else []):
        o.visible_camera = False
    hidden = [o for o in solid if not o.visible_camera]
    for objs in groups.values():
        for o in objs:
            o.visible_camera = False
    # These two share a place with their twin, and high water is not always there.
    twins = [o for n in ("light_switch_off", "broom_wrapped", "sink_water") for o in groups.get(n, [])]
    show(twins, False)
    # These leave their place during play, so they must not leave a shadow on the wall.
    loose = [o for n in ("rack", "broom", "dirty_plate", "dirty_rag", "wipe_cloth") for o in groups.get(n, [])]
    show(loose, False)

    if wall == "center":
        x0, y0 = pixel((hx0_ + 0.046, -0.03, hz1_ - 0.02))
        x1, y1 = pixel((hx1_ - 0.046, -0.03, hz0_))
        hatch = [round(x0 / 4) * 4, round(y0 / 4) * 4, round(x1 / 4) * 4, round(y1 / 4) * 4]
        layout["walls"][wall]["hatch"] = hatch
        spots = {
            "peephole": [*pixel(PEEP + Vector((0, -0.03, 0))), 0.076 * VIEWS[wall]["focal"] / 3.84],
            "gauge_low": pixel((GX, -0.03, GZ0)), "gauge_high": pixel((GX, -0.03, GZ1)),
            "lamp": pixel((B.LX, B.LY, B.LZ)), "sink_front": pixel((0, SY, SZ)),
        }
    elif wall == "left":
        a, b = pixel((XL, B.dy0, B.dh)), pixel((XL, B.dy1, 0))
        spots = {"doorway": [*a, *b], "lever": pixel(LEVER), "jewel": pixel((XL + 0.094, -1.845, 1.420)), "pipe_foot": pixel((XL + 0.06, -2.46, 0.05))}
    else:
        a, b = pixel((XR - 0.012, VY1 - 0.045, VZ1 - 0.045)), pixel((XR - 0.012, VY0 + 0.045, VZ0 + 0.045))
        spots = {"vent_hole": [*a, *b], "gauge": [*pixel(GA), 0.138 * VIEWS[wall]["focal"] / (3.15 - 0.855)], "valve": pixel(VC),
                 "boiler_top": pixel(BC + Vector((0, 0, 2.2))), "broom_foot": pixel((XR - 0.20, -1.60, 0.02))}
    layout["walls"][wall]["spots"] = {k: [round(float(v), 1) for v in p] for k, p in spots.items()}

    for dark in (False, True):
        if ("dark" if dark else "room") in passes:
            lamp(not dark)
            show(B.shutter, False)
            path = shoot(f"{wall}_{'dark' if dark else 'room'}", 2 if dark else 1)
            if not dark:
                im, a = B.load_pixels(path)
                glow = B.lamp_glow(a) * (1.0 if wall == "center" else 0.55)
                B.add_glow(im, a, glow, path)
        if "shutter" in passes and wall == "center":
            lamp(not dark)
            show(B.shutter, True)
            shoot("center_shutter" + ("_dark" if dark else ""), 2 if dark else 1, hatch)
            show(B.shutter, False)
            record("center_shutter", hatch)

    if "props" in passes:
        lamp(True)
        show(loose, True)
        show(B.shutter, wall == "center")
        for i, batch in enumerate(([n for n in groups if n not in ("light_switch_off", "broom_wrapped", "sink_water")],
                                   [n for n in ("light_switch_off", "broom_wrapped", "sink_water") if n in groups])):
            show(twins, i == 1)
            for n in ("light_switch_on", "broom"):
                show(groups.get(n, []), i == 0)
            objs = [o for n in batch for o in groups[n]]
            only_camera(objs)
            for o in shelf_parts:
                o.is_holdout = True
                o.visible_camera = wall == "right"
            path = shoot(f"_{wall}_props", alpha=True)
            pieces = {}
            for n in batch:
                rect = bounds(groups[n])
                pieces[f"{wall}_{n}"] = rect
                record(f"{wall}_{n}", rect, depth=round(depth_at(groups[n]), 4))
            cut(path, pieces)
            for o in shelf_parts:
                o.is_holdout = False
        for o in solid:
            o.visible_camera = o not in hidden
        show(twins, False)
        if wall == "right":
            cells = []
            for z in reversed(SHELVES):
                for y in RACK_Y:
                    x_, y_ = pixel((sx + 0.150, y, z + 0.142))
                    cells.append([round(x_), round(y_)])
            layout["walls"][wall]["spots"]["rack_cells"] = [v for c in cells for v in c]

    if "depth" in passes:
        lamp(True)
        show(B.shutter, wall == "center")
        view_layer = bpy.context.view_layer
        view_layer.material_override = B.depth_material()
        keep = scene.view_settings.view_transform, scene.view_settings.look, cy.samples
        scene.view_settings.view_transform, scene.view_settings.look = "Raw", "None"
        scene.view_settings.exposure = 0.0
        cy.use_denoising, cy.samples = False, 16
        shoot(f"{wall}_depth", 4)
        view_layer.material_override = None
        scene.view_settings.view_transform, scene.view_settings.look, cy.samples = keep
        cy.use_denoising = True
        show(B.shutter, False)

for o in solid:
    o.visible_camera = True
show(all_moving, False)

if "peephole" in passes:
    lamp(True)
    show(B.shutter, False)
    B.cam.lens, B.cam.shift_y = 24.0, 0.0
    B.cam_ob.location = (0.05, 0.02, 1.62)
    B.cam_ob.rotation_euler = (math.pi / 2, 0, 0)
    a = B.light("AREA", "kitchen_key", (0.1, 1.2, 2.66), 55, (1.0, 0.80, 0.56), 1.2)
    b = B.light("AREA", "kitchen_back", (0.1, 0.5, 2.0), 26, (1.0, 0.86, 0.66), 1.4, (math.radians(75), 0, 0))
    shoot("peephole", 1920 / 1280)
    a.hide_render = b.hide_render = True

if "dish" in passes:
    # Held up in front of the player, lit softly from the front.
    lamp(True)
    B.cam.lens, B.cam.shift_y = 36.0 * 1560 / W, 0.0
    B.cam_ob.location = (0, -3.9, 1.5)
    B.cam_ob.rotation_euler = (math.pi / 2, 0, 0)
    key = B.light("AREA", "dish_key", (-0.7, -3.5, 2.35), 9, (1.0, 0.86, 0.66), 0.7)
    key.rotation_euler = (Vector((0, -2.5, 1.5)) - key.location).to_track_quat("-Z", "Y").to_euler()
    fill = B.light("AREA", "dish_fill", (0.8, -3.6, 1.2), 2.2, (0.75, 0.86, 0.90), 0.9)
    fill.rotation_euler = (Vector((0, -2.5, 1.5)) - fill.location).to_track_quat("-Z", "Y").to_euler()
    for name, mat in (("dish_clean", CLEAN), ("dish_dirty", DIRTY)):
        before = everything()
        B.plate((0, -2.5, 1.5), 0.140, (math.pi / 2, 0, 0.3), mat)
        objs = since(before)
        solid += objs
        bpy.context.view_layer.update()
        only_camera(objs)
        path = shoot("_dish", alpha=True)
        rect = [W / 2 - 168, HT / 2 - 168, W / 2 + 168, HT / 2 + 168]
        cut(path, {name: rect})
        record(name, rect)
        show(objs, False)
    before = everything()
    sp = B.box((0, -2.55, 1.5), (0.100, 0.034, 0.064), B.SPONGE, 0.010, (0.25, 0.18, 0.2), "hand_sponge")
    sp.modifiers["bevel"].segments = 4
    objs = since(before)
    solid += objs
    bpy.context.view_layer.update()
    only_camera(objs)
    rect = bounds(objs, 6)
    path = shoot("_sponge", alpha=True)
    cut(path, {"sponge": rect})
    record("sponge", rect)

with open(layout_path, "w", newline="\n") as fh:
    json.dump(layout, fh, indent="\t")
    fh.write("\n")
print("done", flush=True)
