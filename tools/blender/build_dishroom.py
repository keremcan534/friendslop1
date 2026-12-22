"""Builds the 1933 dishroom in Blender and renders the layers used by the game.

Run from the repository root:
  blender -b --factory-startup -P tools/blender/build_dishroom.py -- [options]

  --out DIR        output folder (default: art/backgrounds/dishroom)
  --passes a,b     any of the layers below (default: all)
  --width N        full frame width in pixels (default: 2800, aspect 7:3)
  --samples N      Cycles samples (default: 96)
  --threads N      CPU threads (default: 12)
  --device NAME    CPU or OPTIX (default: CPU)
  --save FILE      also save the .blend
  --region a,b,c,d render only this crop (0..1, from the top left), for close-ups

Layers:
  room          lamp on, shutter rolled up
  shutter       lamp on, only the closed shutter, cropped to the hatch
  room_dark     lamp off, half size
  shutter_dark  lamp off, half size, cropped to the hatch
  depth         1 / distance in metres, quarter size, used for parallax
  layout.json   where the hatch and the props are in the picture (0..1)

Units are metres. X is right, Y goes into the room, Z is up. The back wall is Y = 0.
Every material is procedural, so no external textures are needed.
"""
import argparse
import json
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

ap = argparse.ArgumentParser()
ap.add_argument("--out", default="art/backgrounds/dishroom")
ap.add_argument("--passes", default="room,shutter,room_dark,shutter_dark,depth")
ap.add_argument("--width", type=int, default=2800)
ap.add_argument("--samples", type=int, default=96)
ap.add_argument("--threads", type=int, default=12)
ap.add_argument("--device", default="CPU")
ap.add_argument("--save", default="")
ap.add_argument("--region", default="", help="x0,y0,x1,y1 as 0..1 from the top left, renders only that crop")
args = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])

random.seed(1933)
R = random.uniform

# Room bounds
XL, XR, YF, H = -1.85, 2.13, -5.2, 2.9
CAM_Y, CAM_Z = -4.46, 1.40
# Service hatch opening in the back wall: x0, x1, z0, z1
HATCH = (-0.82, 0.83, 1.18, 2.24)
# Doorway in the left wall: y0, y1, height
DOOR = (-1.65, -0.61, 2.08)
# Bulb position
LAMP = (0.0, -1.20, 2.33)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
root = scene.collection


# --------------------------------------------------------------------------
# Material helper
# --------------------------------------------------------------------------
class Mat:
    def __init__(self, name):
        self.mat = bpy.data.materials.new(name)
        self.mat.use_nodes = True
        self.nt = self.mat.node_tree
        self.nt.nodes.clear()
        self.out = self.nt.nodes.new("ShaderNodeOutputMaterial")
        self.b = self.nt.nodes.new("ShaderNodeBsdfPrincipled")
        self.nt.links.new(self.b.outputs[0], self.out.inputs[0])
        self.pos = self.nt.nodes.new("ShaderNodeNewGeometry").outputs["Position"]

    def put(self, sock, val):
        if hasattr(val, "links"):
            self.nt.links.new(val, sock)
        elif isinstance(val, (tuple, list)) and len(val) == 3 and sock.type == "RGBA":
            sock.default_value = (*val, 1.0)
        else:
            sock.default_value = val

    def set(self, **kw):
        for k, v in kw.items():
            self.put(self.b.inputs[k.replace("_", " ")], v)
        return self

    def noise(self, scale, detail=6.0, rough=0.6, stretch=(1, 1, 1), seed=0.0, distort=0.0):
        m = self.nt.nodes.new("ShaderNodeMapping")
        m.inputs["Scale"].default_value = stretch
        m.inputs["Location"].default_value = (seed * 3.7, seed * 1.9, seed * 5.3)
        self.nt.links.new(self.pos, m.inputs["Vector"])
        n = self.nt.nodes.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        n.inputs["Distortion"].default_value = distort
        self.nt.links.new(m.outputs[0], n.inputs["Vector"])
        return n.outputs[0]

    def cracks(self, scale, width, seed=0.0):
        m = self.nt.nodes.new("ShaderNodeMapping")
        m.inputs["Location"].default_value = (seed, seed * 2.0, seed * 3.0)
        warp = self.nt.nodes.new("ShaderNodeTexNoise")
        warp.inputs["Scale"].default_value = scale * 2.2
        warp.inputs["Detail"].default_value = 6.0
        self.nt.links.new(self.pos, warp.inputs["Vector"])
        shift = self.nt.nodes.new("ShaderNodeVectorMath")
        shift.operation = "MULTIPLY_ADD"
        shift.inputs[1].default_value = (0.5 / scale,) * 3
        self.nt.links.new(warp.outputs["Color"], shift.inputs[0])
        self.nt.links.new(self.pos, shift.inputs[2])
        self.nt.links.new(shift.outputs[0], m.inputs["Vector"])
        v = self.nt.nodes.new("ShaderNodeTexVoronoi")
        v.feature = "DISTANCE_TO_EDGE"
        v.inputs["Scale"].default_value = scale
        self.nt.links.new(m.outputs[0], v.inputs["Vector"])
        return self.step(v.outputs[0], width, 0.0)

    def step(self, val, lo, hi, a=0.0, b=1.0):
        n = self.nt.nodes.new("ShaderNodeMapRange")
        n.interpolation_type = "SMOOTHSTEP"
        for sock, v in zip(n.inputs[1:5], (lo, hi, a, b)):
            sock.default_value = v
        self.nt.links.new(val, n.inputs[0])
        return n.outputs[0]

    def math(self, op, a, b=0.0):
        n = self.nt.nodes.new("ShaderNodeMath")
        n.operation = op
        n.use_clamp = op in ("ADD", "SUBTRACT", "MULTIPLY")
        self.put(n.inputs[0], a)
        self.put(n.inputs[1], b)
        return n.outputs[0]

    def mix(self, f, a, b):
        n = self.nt.nodes.new("ShaderNodeMix")
        n.data_type = "RGBA"
        self.put(n.inputs[0], f)
        self.put(n.inputs[6], a)
        self.put(n.inputs[7], b)
        return n.outputs[2]

    def axis(self, i):
        s = self.nt.nodes.new("ShaderNodeSeparateXYZ")
        self.nt.links.new(self.pos, s.inputs[0])
        return s.outputs[i]

    def crevice(self, dist=0.06):
        """1 in corners and gaps, 0 on open surfaces."""
        n = self.nt.nodes.new("ShaderNodeAmbientOcclusion")
        n.samples = 4
        n.inputs["Distance"].default_value = dist
        return self.step(n.outputs["AO"], 0.85, 0.25)

    def attr(self, name):
        n = self.nt.nodes.new("ShaderNodeAttribute")
        n.attribute_name = name
        return n.outputs["Fac"]

    def bump(self, h, strength=0.3, dist=0.004):
        n = self.nt.nodes.new("ShaderNodeBump")
        n.inputs["Strength"].default_value = strength
        n.inputs["Distance"].default_value = dist
        self.nt.links.new(h, n.inputs["Height"])
        self.nt.links.new(n.outputs[0], self.b.inputs["Normal"])
        return self


def tile_mat():
    m = Mat("tile")
    rnd = m.attr("rnd")
    base = m.mix(rnd, (0.37, 0.365, 0.325), (0.58, 0.575, 0.52))
    base = m.mix(m.step(m.noise(1.3, 5, seed=1), 0.40, 0.66, 0, 0.75), base, (0.235, 0.205, 0.145))
    streak = m.math("MULTIPLY", m.step(m.noise(1.0, 7, 0.65, (9, 9, 0.55), 2), 0.47, 0.68),
                    m.step(m.noise(1.1, 3, seed=3), 0.40, 0.60))
    base = m.mix(m.math("MULTIPLY", streak, 0.88), base, (0.115, 0.082, 0.048))
    low = m.math("MULTIPLY", m.step(m.axis(2), 0.75, 0.0), m.step(m.noise(3.2, 6, seed=9), 0.3, 0.62))
    base = m.mix(m.math("MULTIPLY", low, 0.85), base, (0.07, 0.052, 0.032))
    top = m.math("MULTIPLY", m.step(m.axis(2), 2.05, 2.9), m.step(m.noise(1.0, 8, 0.65, (6, 6, 0.8), 11), 0.34, 0.62))
    base = m.mix(m.math("MULTIPLY", top, 0.9), base, (0.075, 0.062, 0.042))
    blotch = m.step(m.noise(6.5, 9, 0.72, seed=12), 0.50, 0.66)
    base = m.mix(m.math("MULTIPLY", blotch, 0.62), base, (0.165, 0.125, 0.075))
    crack = m.math("MULTIPLY", m.cracks(3.4, 0.004, 4.0), m.step(m.noise(1.7, 2, seed=5), 0.60, 0.64))
    base = m.mix(crack, base, (0.03, 0.022, 0.015))
    specks = m.step(m.noise(46, 3, 0.7, seed=6), 0.645, 0.71)
    base = m.mix(m.math("MULTIPLY", specks, 0.85), base, (0.12, 0.08, 0.045))
    dirt = m.crevice(0.03)
    base = m.mix(m.math("MULTIPLY", dirt, 0.95), base, (0.05, 0.038, 0.025))
    grime = m.math("ADD", streak, low)
    rough = m.math("ADD", m.step(grime, 0, 1, 0.13, 0.6), m.step(m.noise(7, 5, seed=7), 0.4, 0.75, 0, 0.28))
    m.set(Base_Color=base, Roughness=rough, Specular_IOR_Level=0.55)
    m.bump(m.math("SUBTRACT", m.noise(5.5, 3, 0.5, seed=8), m.math("MULTIPLY", crack, 0.6)), 0.35, 0.006)
    return m.mat


def rough_mat(name, c1, c2, stain, scale=2.0, rough=0.9, bump=0.6, bscale=22.0):
    m = Mat(name)
    c = m.mix(m.step(m.noise(scale, 8, 0.65, seed=1), 0.35, 0.68), c1, c2)
    c = m.mix(m.step(m.noise(scale * 0.55, 6, seed=2, distort=0.6), 0.5, 0.68, 0, 0.85), c, stain)
    m.set(Base_Color=c, Roughness=rough)
    return m.bump(m.noise(bscale, 8, 0.7, seed=3), bump, 0.01).mat


def ceiling_mat():
    m = Mat("ceiling")
    peel = m.step(m.noise(2.1, 9, 0.62, seed=4, distort=0.5), 0.52, 0.56)
    paint = m.mix(m.step(m.noise(1.1, 6, seed=1), 0.35, 0.7), (0.30, 0.275, 0.215), (0.12, 0.095, 0.06))
    under = m.mix(m.noise(9, 6, seed=2), (0.085, 0.068, 0.045), (0.20, 0.17, 0.125))
    m.set(Base_Color=m.mix(peel, paint, under), Roughness=0.88)
    h = m.math("SUBTRACT", m.math("MULTIPLY", m.noise(14, 6, seed=3), 0.35), m.math("MULTIPLY", peel, 0.35))
    m.b.inputs["Specular IOR Level"].default_value = 0.25
    return m.bump(m.math("ADD", h, 0.5), 0.8, 0.02).mat


def floor_mat():
    m = Mat("floor")
    c = m.mix(m.step(m.noise(1.6, 8, 0.65, seed=1), 0.35, 0.7), (0.070, 0.060, 0.045), (0.170, 0.148, 0.112))
    worn = m.math("MULTIPLY", m.step(m.noise(2.0, 12, 0.74, seed=2, distort=0.35), 0.47, 0.64), m.step(m.noise(24, 6, 0.7, seed=9), 0.30, 0.62))
    c = m.mix(m.math("MULTIPLY", worn, 0.80), c, (0.27, 0.25, 0.20))
    c = m.mix(m.math("MULTIPLY", m.cracks(1.1, 0.005, 2.0), 0.8), c, (0.008, 0.006, 0.005))
    wet = m.step(m.noise(1.05, 5, 0.5, seed=5, distort=0.3), 0.40, 0.52)
    wet = m.math("MULTIPLY", wet, m.step(worn, 0, 1, 1, 0.35))
    m.set(Base_Color=m.mix(m.math("MULTIPLY", wet, 0.45), c, (0.020, 0.017, 0.012)),
          Roughness=m.step(wet, 0, 1, 0.72, 0.06), Specular_IOR_Level=0.6)
    dry = m.math("SUBTRACT", 1.0, wet)
    return m.bump(m.math("MULTIPLY", m.math("ADD", m.noise(17, 8, 0.7, seed=6), 0.05), m.math("ADD", dry, 0.06)), 0.55, 0.012).mat


def metal_mat(name, c1, c2, rust=0.5, rough=0.42, metallic=0.9, streaks=False, rust_c=(0.17, 0.062, 0.022)):
    """rust: 0 is clean, 1 is fully rusted."""
    m = Mat(name)
    c = m.mix(m.step(m.noise(6, 7, seed=1), 0.35, 0.7), c1, c2)
    t = 0.74 - rust * 0.42
    r = m.step(m.noise(5.5, 9, 0.68, seed=2), t, t + 0.12)
    if streaks:
        r = m.math("ADD", r, m.math("MULTIPLY", m.step(m.noise(1.0, 8, 0.65, (13, 13, 1.1), 3), 0.5, 0.68), 0.8))
    r = m.math("ADD", r, m.math("MULTIPLY", m.crevice(0.05), 0.55))
    dark_rust = tuple(v * 0.32 for v in rust_c)
    rc = m.mix(m.step(m.noise(21, 6, seed=4), 0.35, 0.68), dark_rust, rust_c)
    m.set(Base_Color=m.mix(r, c, rc),
          Metallic=m.step(r, 0, 1, metallic, 0.0),
          Roughness=m.math("ADD", m.step(r, 0, 1, rough, 0.85), m.step(m.noise(13, 5, seed=5), 0.4, 0.7, 0, 0.12)))
    return m.bump(m.math("ADD", m.math("MULTIPLY", m.noise(34, 6, 0.7, seed=6), 0.5), m.math("MULTIPLY", r, 0.3)), 0.35, 0.004).mat


def wood_mat(name, axis, c1, c2, rough=0.8, paint=None):
    m = Mat(name)
    st = [26.0, 26.0, 26.0]
    st[axis] = 1.6
    g = m.noise(1.0, 9, 0.68, tuple(st), 1, 0.4)
    c = m.mix(m.step(g, 0.32, 0.68), c1, c2)
    c = m.mix(m.step(m.noise(2.6, 5, seed=2), 0.45, 0.75, 0, 0.75), c, tuple(v * 0.25 for v in c1))
    h = g
    if paint:
        st2 = [9.0, 9.0, 9.0]
        st2[axis] = 2.6
        chip = m.step(m.noise(1.0, 9, 0.7, tuple(st2), 4), 0.55, 0.57)
        p = m.mix(m.step(m.noise(3, 6, seed=5), 0.4, 0.72), paint, tuple(v * 0.38 for v in paint))
        c = m.mix(chip, p, c)
        h = m.math("SUBTRACT", m.math("MULTIPLY", g, 0.3), m.math("MULTIPLY", chip, 0.3))
        h = m.math("ADD", h, 0.4)
    c = m.mix(m.math("MULTIPLY", m.crevice(0.05), 0.8), c, (0.012, 0.009, 0.006))
    m.set(Base_Color=c, Roughness=rough)
    return m.bump(h, 0.6, 0.006).mat


def ceramic_mat():
    m = Mat("ceramic")
    c = m.mix(m.step(m.noise(9, 7, 0.65, seed=1), 0.46, 0.68, 0, 0.9), (0.56, 0.52, 0.42), (0.19, 0.13, 0.07))
    c = m.mix(m.step(m.noise(27, 5, seed=3), 0.62, 0.70, 0, 0.8), c, (0.10, 0.055, 0.02))
    m.set(Base_Color=c, Roughness=m.step(m.noise(8, 4, seed=2), 0.35, 0.7, 0.14, 0.5))
    return m.mat


def plain_mat(name, color, rough=0.6, metallic=0.0, **kw):
    m = Mat(name)
    m.set(Base_Color=color, Roughness=rough, Metallic=metallic, **kw)
    return m.mat


def sponge_mat():
    m = Mat("sponge")
    holes = m.step(m.noise(60, 4, 0.6, seed=1), 0.56, 0.64)
    c = m.mix(m.noise(12, 5, seed=2), (0.42, 0.245, 0.075), (0.25, 0.125, 0.035))
    m.set(Base_Color=m.mix(holes, c, (0.055, 0.025, 0.006)), Roughness=0.95)
    return m.bump(m.math("SUBTRACT", 1.0, holes), 1.0, 0.012).mat


def cloth_mat():
    m = Mat("cloth")
    c = m.mix(m.step(m.noise(5, 6, seed=1), 0.38, 0.7), (0.30, 0.265, 0.20), (0.11, 0.085, 0.055))
    m.set(Base_Color=c, Roughness=0.97)
    return m.bump(m.noise(190, 2, seed=2), 0.5, 0.002).mat


def shade_inner_mat():
    m = Mat("shade_inner")
    c = m.mix(m.step(m.noise(16, 7, 0.65, seed=1), 0.40, 0.62), (1.0, 0.80, 0.50), (0.42, 0.24, 0.10))
    m.set(Base_Color=(0, 0, 0), Specular_IOR_Level=0.0, Roughness=1.0, Emission_Color=c)
    d = m.nt.nodes.new("ShaderNodeVectorMath")
    d.operation = "DISTANCE"
    m.nt.links.new(m.pos, d.inputs[0])
    d.inputs[1].default_value = LAMP
    m.put(m.b.inputs["Emission Strength"], m.step(d.outputs["Value"], 0.05, 0.235, 2.4, 0.16))
    return m.mat


def emit_mat(name, color, strength):
    m = Mat(name)
    m.set(Base_Color=(0, 0, 0), Emission_Color=color, Emission_Strength=strength)
    return m.mat


T = tile_mat()
GROUT = rough_mat("grout", (0.040, 0.032, 0.023), (0.085, 0.070, 0.050), (0.018, 0.014, 0.010), 5, 0.95, 0.8, 60)
CEIL = ceiling_mat()
FLOOR = floor_mat()
STEEL = metal_mat("steel", (0.30, 0.285, 0.25), (0.13, 0.12, 0.10), 0.47, 0.36, 0.75, True, (0.105, 0.050, 0.027))
IRON = metal_mat("iron", (0.045, 0.040, 0.034), (0.085, 0.076, 0.064), 0.36, 0.42, 0.75, False, (0.080, 0.040, 0.024))
SHUT = metal_mat("shutter", (0.155, 0.158, 0.14), (0.080, 0.080, 0.070), 0.44, 0.45, 0.65, True, (0.13, 0.056, 0.030))
FRAME = metal_mat("frame", (0.042, 0.042, 0.037), (0.022, 0.021, 0.018), 0.38, 0.5, 0.6, True, (0.095, 0.044, 0.024))
RUSTY = metal_mat("rusty", (0.10, 0.075, 0.052), (0.06, 0.044, 0.03), 0.80, 0.65, 0.5, False, (0.088, 0.042, 0.024))
DUCT = metal_mat("duct", (0.17, 0.16, 0.135), (0.09, 0.083, 0.068), 0.36, 0.55, 0.55, True, (0.10, 0.052, 0.028))
BRASS = metal_mat("brass", (0.42, 0.29, 0.13), (0.20, 0.13, 0.055), 0.24, 0.32, 1.0, False, (0.075, 0.055, 0.025))
CUTLERY = metal_mat("cutlery", (0.42, 0.40, 0.34), (0.26, 0.24, 0.20), 0.2, 0.42, 0.55)
WOODX = wood_mat("wood_x", 0, (0.050, 0.034, 0.022), (0.150, 0.108, 0.072))
WOODY = wood_mat("wood_y", 1, (0.050, 0.034, 0.022), (0.150, 0.108, 0.072))
WOODZ = wood_mat("wood_z", 2, (0.050, 0.034, 0.022), (0.150, 0.108, 0.072))
PAINTZ = wood_mat("paint_z", 2, (0.07, 0.042, 0.024), (0.16, 0.10, 0.055), 0.7, (0.40, 0.375, 0.29))
PAINTY = wood_mat("paint_y", 1, (0.07, 0.042, 0.024), (0.16, 0.10, 0.055), 0.7, (0.40, 0.375, 0.29))
CERAMIC = ceramic_mat()
SPONGE = sponge_mat()
CLOTH = cloth_mat()
BLACK = plain_mat("cable", (0.012, 0.011, 0.010), 0.55)
SHADE_IN = shade_inner_mat()
FOAM = plain_mat("foam", (0.50, 0.47, 0.385), 0.42)
WATER = plain_mat("water", (0.055, 0.050, 0.034), 0.035, Specular_IOR_Level=0.7)
STREAM = plain_mat("stream", (0.62, 0.66, 0.64), 0.08, Transmission_Weight=0.55, IOR=1.33)
BRISTLE = plain_mat("bristle", (0.13, 0.095, 0.05), 0.95)
BULB = emit_mat("bulb", (1.0, 0.80, 0.55), 26.0)


# --------------------------------------------------------------------------
# Geometry helpers
# --------------------------------------------------------------------------
def add(name, data, mat=None, loc=(0, 0, 0), rot=(0, 0, 0)):
    ob = bpy.data.objects.new(name, data)
    root.objects.link(ob)
    ob.location = loc
    ob.rotation_euler = rot
    if mat:
        data.materials.append(mat)
    return ob


def mesh(name, verts, faces, mat, loc=(0, 0, 0), rot=(0, 0, 0), smooth=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.validate()
    if smooth is not None:
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        me.set_sharp_from_angle(angle=math.radians(smooth))
    me.update()
    return add(name, me, mat, loc, rot)


def box(center, size, mat, bevel=0.004, rot=(0, 0, 0), name="box"):
    x, y, z = (s / 2 for s in size)
    v = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z), (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)]
    f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    ob = mesh(name, v, f, mat, center, rot)
    if bevel:
        b = ob.modifiers.new("bevel", "BEVEL")
        b.width = min(bevel, min(size) * 0.3)
        b.segments = 2
    return ob


def span(x0, x1, y0, y1, z0, z1, mat, bevel=0.004, name="box"):
    return box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)), mat, bevel, name=name)


def lathe(profile, mat, loc=(0, 0, 0), rot=(0, 0, 0), segs=48, name="lathe", sharp=40):
    v, f = [], []
    n = len(profile)
    for i in range(segs):
        a = 2 * math.pi * i / segs
        v += [(r * math.cos(a), r * math.sin(a), z) for r, z in profile]
    for i in range(segs):
        j = (i + 1) % segs
        f += [(i * n + k, j * n + k, j * n + k + 1, i * n + k + 1) for k in range(n - 1)]
    ob = mesh(name, v, f, mat, loc, rot)
    # Merge the axis vertices so capped profiles close cleanly.
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.polygons.foreach_set("use_smooth", [True] * len(ob.data.polygons))
    ob.data.set_sharp_from_angle(angle=math.radians(sharp))
    return ob


def tube(points, r, mat, fillet=0.0, cyclic=False, name="tube", res=5):
    pts = [Vector(p) for p in points]
    if fillet and len(pts) > 2:
        out = [pts[0]]
        for a, b, c in zip(pts, pts[1:], pts[2:]):
            d1, d2 = (a - b), (c - b)
            k = min(fillet, d1.length * 0.49, d2.length * 0.49)
            p, q = b + d1.normalized() * k, b + d2.normalized() * k
            for i in range(9):
                t = i / 8
                out.append(p * (1 - t) ** 2 + b * 2 * t * (1 - t) + q * t * t)
        pts = out + [pts[-1]]
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = r
    cu.bevel_resolution = res
    cu.use_fill_caps = True
    sp = cu.splines.new("POLY")
    sp.points.add(len(pts) - 1)
    for sp_pt, p in zip(sp.points, pts):
        sp_pt.co = (*p, 1)
    sp.use_cyclic_u = cyclic
    sp.use_smooth = True
    return add(name, cu, mat)


def cyl(p0, p1, r, mat, name="cyl"):
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    L = d.length
    b = min(r * 0.2, L * 0.2, 0.006)
    ob = lathe([(0, 0), (r - b, 0), (r, b), (r, L - b), (r - b, L), (0, L)], mat, p0, segs=32, name=name, sharp=50)
    ob.rotation_mode = "QUATERNION"
    ob.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d)
    return ob


def ring(center, r, thick, mat, normal=(0, 0, 1), name="ring"):
    q = Vector((0, 0, 1)).rotation_difference(Vector(normal))
    pts = [Vector(center) + q @ Vector((r * math.cos(a), r * math.sin(a), 0)) for a in (i * math.tau / 40 for i in range(40))]
    return tube(pts, thick, mat, cyclic=True, name=name)


def valve(center, normal, r=0.075, mat=RUSTY):
    c, n = Vector(center), Vector(normal).normalized()
    q = Vector((0, 0, 1)).rotation_difference(n)
    ring(c, r, 0.010, mat, n, "valve")
    for i in range(5):
        a = i * math.tau / 5 + 0.3
        tube([c, c + q @ Vector((r * math.cos(a), r * math.sin(a), 0))], 0.006, mat, name="valve_spoke")
    cyl(c - n * 0.085, c + n * 0.018, 0.013, mat, "valve_stem")


def coupling(p, d, r, mat=IRON, L=0.07):
    p, d = Vector(p), Vector(d).normalized()
    cyl(p - d * L / 2, p + d * L / 2, r, mat, "coupling")


def tiles(origin, u, v, n, W, Ht, holes, name, missing=0.006):
    """Individually laid tiles: tiny tilts give each tile its own reflection."""
    o, u, v, n = map(Vector, (origin, u, v, n))
    tw, th, gap, t, bev = 0.215, 0.104, 0.005, 0.010, 0.0035
    vs, fs, rnd = [], [], []
    rows = int(Ht / (th + gap)) + 1
    cols = int(W / (tw + gap)) + 2
    for j in range(rows):
        off = -(tw + gap) / 2 if j % 2 else 0
        for i in range(cols):
            a0 = max(0.0, off + i * (tw + gap))
            a1 = min(W, off + i * (tw + gap) + tw)
            b0, b1 = j * (th + gap), min(Ht, j * (th + gap) + th)
            pieces = [(a0, a1, b0, b1)]
            for hx0, hx1, hy0, hy1 in holes:
                cut = []
                for p0, p1, q0, q1 in pieces:
                    if p1 <= hx0 or p0 >= hx1 or q1 <= hy0 or q0 >= hy1:
                        cut.append((p0, p1, q0, q1))
                        continue
                    if p0 < hx0:
                        cut.append((p0, hx0, q0, q1))
                    if p1 > hx1:
                        cut.append((hx1, p1, q0, q1))
                    m0, m1 = max(p0, hx0), min(p1, hx1)
                    if q0 < hy0:
                        cut.append((m0, m1, q0, hy0))
                    if q1 > hy1:
                        cut.append((m0, m1, hy1, q1))
                pieces = cut
            if R(0, 1) < missing:
                continue
            tone = min(1, max(0, random.gauss(0.55, 0.24)))
            for p0, p1, q0, q1 in pieces:
                if p1 - p0 < 0.012 or q1 - q0 < 0.012:
                    continue
                k = len(vs)
                tilt_u, tilt_v, dz = R(-0.006, 0.006), R(-0.009, 0.009), R(-0.0012, 0.0012)
                cu_, cv_ = (p0 + p1) / 2, (q0 + q1) / 2
                for inset, d in ((0, 0), (0, t - bev), (bev, t)):
                    for x, y in ((p0 + inset, q0 + inset), (p1 - inset, q0 + inset), (p1 - inset, q1 - inset), (p0 + inset, q1 - inset)):
                        dd = d + (dz + (x - cu_) * tilt_u + (y - cv_) * tilt_v if d else 0)
                        vs.append(o + u * x + v * y + n * dd)
                flip = u.cross(v).dot(n) < 0
                for ring_i in (0, 4):
                    for e in range(4):
                        q = (k + ring_i + e, k + ring_i + (e + 1) % 4, k + ring_i + 4 + (e + 1) % 4, k + ring_i + 4 + e)
                        fs.append(q[::-1] if flip else q)
                top = (k + 8, k + 9, k + 10, k + 11)
                fs.append(top[::-1] if flip else top)
                rnd += [tone] * 12
    ob = mesh(name, vs, fs, T)
    at = ob.data.attributes.new("rnd", "FLOAT", "POINT")
    at.data.foreach_set("value", rnd)
    return ob


# --------------------------------------------------------------------------
# Room shell
# --------------------------------------------------------------------------
hx0, hx1, hz0, hz1 = HATCH
dy0, dy1, dh = DOOR
W_T = 0.24  # wall thickness

# Back wall core with the hatch opening
span(XL - W_T, hx0, 0, W_T, 0, H, GROUT, 0)
span(hx1, XR + W_T, 0, W_T, 0, H, GROUT, 0)
span(hx0, hx1, 0, W_T, 0, hz0, GROUT, 0)
span(hx0, hx1, 0, W_T, hz1, H, GROUT, 0)
tiles((XL, 0, 0), (1, 0, 0), (0, 0, 1), (0, -1, 0), XR - XL, H, [(hx0 - XL, hx1 - XL, hz0, hz1)], "tiles_back")
# Left wall core with the doorway
span(XL - W_T, XL, YF, dy0, 0, H, GROUT, 0)
span(XL - W_T, XL, dy1, 0, 0, H, GROUT, 0)
span(XL - W_T, XL, dy0, dy1, dh, H, GROUT, 0)
tiles((XL, YF, 0), (0, 1, 0), (0, 0, 1), (1, 0, 0), -YF, H, [(dy0 - YF, dy1 - YF, 0, dh)], "tiles_left", 0.010)
# Right wall
span(XR, XR + W_T, YF, 0, 0, H, GROUT, 0)
tiles((XR, 0, 0), (0, -1, 0), (0, 0, 1), (-1, 0, 0), -YF, H, [], "tiles_right", 0.010)
# Wall behind the camera, floor, ceiling
span(XL, XR, YF - W_T, YF, 0, H, GROUT, 0)
span(XL - 3, XR + W_T, YF, W_T + 3, -0.2, 0, FLOOR, 0)
span(XL - W_T, XR + W_T, YF, W_T, H, H + 0.2, CEIL, 0)
# Dark plinth along the walls
span(XL, XR, -0.022, 0, 0, 0.12, GROUT)
span(XL, XL + 0.022, dy1 + 0.1, 0, 0, 0.12, GROUT)
span(XL, XL + 0.022, YF, dy0 - 0.1, 0, 0.12, GROUT)
span(XR - 0.022, XR, YF, 0, 0, 0.12, GROUT)

# Corridor behind the doorway
span(XL - 1.9, XL - W_T, 0.25, 0.35, 0, H, GROUT, 0)
span(XL - 1.9, XL - W_T, -2.6, -2.5, 0, H, GROUT, 0)
span(XL - 2.0, XL - 1.9, -2.6, 0.35, 0, H, GROUT, 0)
span(XL - 2.0, XL - W_T, -2.6, 0.35, 2.6, 2.7, GROUT, 0)
tiles((XL - 1.9, 0.25, 0), (1, 0, 0), (0, 0, 1), (0, -1, 0), 1.66, 1.5, [], "tiles_corridor")
box((XL - 0.95, 0.10, 0.42), (0.7, 0.25, 0.04), WOODX)
box((XL - 1.25, 0.10, 0.2), (0.05, 0.2, 0.4), WOODZ)
box((XL - 0.65, 0.10, 0.2), (0.05, 0.2, 0.4), WOODZ)

# Door frame: chipped white paint
fw = 0.105
span(XL - W_T - 0.01, XL + 0.035, dy0 - fw, dy0 + 0.02, 0, dh + 0.02, PAINTZ, 0.008)
span(XL - W_T - 0.01, XL + 0.035, dy1 - 0.02, dy1 + fw, 0, dh + 0.02, PAINTZ, 0.008)
span(XL - W_T - 0.01, XL + 0.045, dy0 - fw - 0.02, dy1 + fw + 0.02, dh, dh + 0.12, PAINTY, 0.008)
span(XL - 0.12, XL - 0.09, dy0 + 0.02, dy0 + 0.05, 0, dh, PAINTZ)
span(XL - 0.12, XL - 0.09, dy1 - 0.05, dy1 - 0.02, 0, dh, PAINTZ)
for z in (0.35, 1.75):
    cyl((XL - 0.02, dy0 + 0.027, z - 0.05), (XL - 0.02, dy0 + 0.027, z + 0.05), 0.012, IRON)

# --------------------------------------------------------------------------
# Service hatch: frame, housing, guides, dark kitchen, shutter
# --------------------------------------------------------------------------
fo = 0.13
span(hx0 - fo, hx0 + 0.01, -0.085, 0.10, hz0 - 0.03, hz1 + 0.02, FRAME, 0.008)
span(hx1 - 0.01, hx1 + fo, -0.085, 0.10, hz0 - 0.03, hz1 + 0.02, FRAME, 0.008)
span(hx0 - fo - 0.03, hx1 + fo + 0.03, -0.17, 0.12, hz0 - 0.085, hz0, FRAME, 0.008)
span(hx0 - fo - 0.01, hx1 + fo + 0.01, -0.24, 0.02, hz1 - 0.01, hz1 + 0.27, FRAME, 0.012, "housing")
span(hx0 - fo - 0.02, hx1 + fo + 0.02, -0.255, 0.02, hz1 + 0.255, hz1 + 0.28, FRAME, 0.005)
span(hx0 - fo - 0.02, hx1 + fo + 0.02, -0.25, 0.02, hz1 - 0.02, hz1 + 0.005, FRAME, 0.005)
for x in (hx0 + 0.022, hx1 - 0.022):
    span(x - 0.024, x + 0.024, -0.055, -0.03, hz0, hz1, IRON, 0.003)
for x in [hx0 - 0.065, hx1 + 0.065]:
    for z in (1.28, 1.55, 1.82, 2.10):
        lathe([(0, 0.008), (0.009, 0.006), (0.012, 0), (0.012, -0.004)], IRON, (x, -0.085, z), (math.pi / 2, 0, 0), 16)
for i in range(9):
    x = hx0 - 0.07 + i * (hx1 - hx0 + 0.14) / 8
    for z in (hz1 + 0.04, hz1 + 0.21):
        lathe([(0, 0.007), (0.008, 0.005), (0.011, 0), (0.011, -0.004)], IRON, (x, -0.24, z), (math.pi / 2, 0, 0), 16)

# Kitchen beyond the hatch, only readable as shapes in the dark
span(-2.2, 2.4, 2.6, 2.7, 0, H, GROUT, 0)
span(-2.3, -2.2, W_T, 2.7, 0, H, GROUT, 0)
span(2.4, 2.5, W_T, 2.7, 0, H, GROUT, 0)
span(-2.3, 2.5, W_T, 2.7, 2.7, 2.8, CEIL, 0)
span(-1.5, 1.6, 1.5, 2.2, 0.86, 0.92, STEEL)
span(-1.3, -0.45, 1.35, 2.1, 1.95, 2.3, DUCT, 0.02)
span(-1.05, -0.70, 1.55, 1.9, 2.3, 2.7, DUCT, 0.02)
for x, r, h in ((-0.95, 0.15, 0.24), (-0.55, 0.11, 0.16), (0.55, 0.17, 0.30), (0.98, 0.10, 0.15)):
    lathe([(0, 0), (r, 0), (r, h), (r + 0.012, h), (r + 0.012, h + 0.012), (r - 0.01, h), (r - 0.01, 0.01), (0, 0.01)], IRON, (x, 1.72, 0.92))
tube([(0.15, 1.3, 2.18), (1.35, 1.3, 2.18)], 0.012, IRON)
for i, x in enumerate((0.25, 0.44, 0.62, 0.83, 1.02, 1.2)):
    L = 0.28 + 0.07 * (i % 3)
    tube([(x, 1.3, 2.17), (x, 1.3, 2.17 - L)], 0.007, CUTLERY)
    lathe([(0, -0.03), (0.035, -0.022), (0.05, 0), (0.046, 0), (0.03, -0.018), (0, -0.026)], CUTLERY, (x, 1.3, 2.17 - L), (0.5, 0, 0), 24)

# Roller shutter
shutter = []
n_slats = 19
sh = (hz1 - hz0 + 0.02) / n_slats
prof = [(-0.017 * math.sin(math.pi * t) - 0.002, t * sh * 0.90) for t in (i / 8 for i in range(9))] + [(0.004, sh * 0.94), (0.004, sh)]
for i in range(n_slats):
    x0, x1 = hx0 + 0.012, hx1 - 0.012
    jz, jy, bend = R(-0.0008, 0.0008), R(-0.0015, 0.0015), R(-0.003, 0.003)
    nseg = 14
    v, f = [], []
    for s in range(nseg + 1):
        t = s / nseg
        dent = bend * math.sin(math.pi * t) + (0.006 * math.exp(-((t - 0.62) / 0.07) ** 2) if i in (6, 7, 8) else 0)
        v += [(x0 + (x1 - x0) * t, -0.012 + y + jy + dent, hz0 + 0.004 + i * sh + z + jz) for y, z in prof]
    n = len(prof)
    for s in range(nseg):
        f += [(s * n + k, (s + 1) * n + k, (s + 1) * n + k + 1, s * n + k + 1) for k in range(n - 1)]
    shutter.append(mesh("slat", v, f, SHUT, smooth=45))
shutter.append(span(hx0 + 0.012, hx1 - 0.012, -0.034, -0.002, hz0 + 0.002, hz0 + 0.045, FRAME, 0.004, "shutter_bar"))
shutter.append(tube([(-0.09, -0.03, hz0 + 0.026), (-0.09, -0.062, hz0 + 0.026), (0.10, -0.062, hz0 + 0.026), (0.10, -0.03, hz0 + 0.026)], 0.007, IRON, 0.02))

# --------------------------------------------------------------------------
# Double sink
# --------------------------------------------------------------------------
SZ, SY = 0.80, -1.02  # rim height, front edge
SX0, SX1 = -1.38, 1.39
BAS = ((-0.80, -0.045), (0.045, 0.81))
by0, by1 = SY + 0.09, -0.20
t = 0.018
span(SX0, BAS[0][0], SY, -0.03, SZ - t, SZ, STEEL, 0.005)
span(BAS[1][1], SX1, SY, -0.03, SZ - t, SZ, STEEL, 0.005)
span(BAS[0][0], BAS[1][1], SY, by0, SZ - t, SZ, STEEL, 0.005)
span(BAS[0][0], BAS[1][1], by1, -0.03, SZ - t, SZ, STEEL, 0.005)
span(BAS[0][1], BAS[1][0], by0, by1, SZ - t, SZ + 0.004, STEEL, 0.005)
tube([(SX0, SY, SZ - 0.004), (SX1, SY, SZ - 0.004)], 0.014, STEEL)
for x in (SX0, SX1):
    tube([(x, SY, SZ - 0.004), (x, -0.03, SZ - 0.004)], 0.014, STEEL)
span(SX0 + 0.02, SX1 - 0.02, SY + 0.004, SY + 0.018, SZ - 0.075, SZ - 0.012, STEEL, 0.003)
span(SX0, SX1, -0.045, -0.014, SZ - 0.01, SZ + 0.16, STEEL, 0.006, "backsplash")
for bx0, bx1 in BAS:
    d = 0.33
    y0 = SY + 0.03
    span(bx0, bx1, y0, y0 + 0.012, SZ - d, SZ - 0.01, STEEL, 0.01)
    span(bx0, bx1, by1, by1 + 0.012, SZ - d, SZ - 0.01, STEEL, 0.01)
    span(bx0, bx0 + 0.012, y0, by1, SZ - d, SZ - 0.01, STEEL, 0.01)
    span(bx1 - 0.012, bx1, y0, by1, SZ - d, SZ - 0.01, STEEL, 0.01)
    span(bx0, bx1, y0, by1, SZ - d - 0.012, SZ - d, STEEL, 0.01)
    span(bx0, bx1, y0, by1, SZ - 0.045, SZ - 0.040, WATER, 0)
    cx = (bx0 + bx1) / 2
    cyl((cx, -0.6, SZ - d - 0.06), (cx, -0.6, SZ - d), 0.045, IRON)
# Traps and drain
for s, cx in ((1, -0.42), (-1, 0.43)):
    tube([(cx, -0.6, 0.45), (cx, -0.6, 0.23), (cx + s * 0.16, -0.6, 0.23), (cx + s * 0.16, -0.6, 0.36), (0.0, -0.6, 0.36)], 0.027, IRON, 0.08)
    coupling((cx, -0.6, 0.37), (0, 0, 1), 0.037, IRON, 0.05)
    coupling((cx + s * 0.16, -0.6, 0.30), (0, 0, 1), 0.037, IRON, 0.04)
tube([(0, -0.6, 0.36), (0, -0.1, 0.34), (0, 0.02, 0.34)], 0.03, IRON, 0.05)
# Legs, braces, feet
for x in (-0.76, 0.77):
    for y in (SY + 0.06, -0.16):
        cyl((x, y, 0.03), (x, y, SZ - 0.30), 0.024, RUSTY)
        lathe([(0, 0.045), (0.028, 0.045), (0.032, 0.02), (0.045, 0.012), (0.045, 0), (0, 0)], IRON, (x, y, 0))
    s = -1 if x < 0 else 1
    tube([(x, SY + 0.10, SZ - 0.20), (x + s * 0.40, SY + 0.10, SZ - 0.03)], 0.012, IRON)
    tube([(x, -0.2, SZ - 0.24), (x + s * 0.40, -0.2, SZ - 0.03)], 0.012, IRON)
tube([(-0.76, -0.16, 0.20), (0.77, -0.16, 0.20)], 0.013, RUSTY)


def faucet(x, water):
    y, z = -0.115, SZ + 0.105
    tube([(x - 0.12, y, z), (x + 0.12, y, z)], 0.019, BRASS)
    for s in (-1, 1):
        cyl((x + s * 0.12, y, SZ - 0.005), (x + s * 0.12, y, z + 0.035), 0.021, BRASS)
        lathe([(0, 0.012), (0.026, 0.010), (0.030, 0), (0.026, -0.008), (0, -0.008)], BRASS, (x + s * 0.12, y, SZ + 0.008))
        c = Vector((x + s * 0.12, y, z + 0.05))
        for a in (0.35, 0.35 + math.pi / 2):
            d = Vector((math.cos(a), math.sin(a), 0)) * 0.042
            tube([c - d, c + d], 0.0095, BRASS)
            for q in (-1, 1):
                lathe([(0, 0.011), (0.008, 0.008), (0.011, 0), (0.008, -0.008), (0, -0.011)], BRASS, c + d * q, segs=16)
        cyl(c - Vector((0, 0, 0.012)), c + Vector((0, 0, 0.014)), 0.014, BRASS)
    pts = [(x, y, z), (x, y, z + 0.15)]
    for i in range(13):
        a = math.pi * i / 12
        pts.append((x, y - 0.10 + 0.10 * math.cos(a), z + 0.15 + 0.085 * math.sin(a)))
    pts.append((x, y - 0.20, z + 0.095))
    tube(pts, 0.0175, BRASS)
    cyl((x, y, z - 0.02), (x, y, z + 0.035), 0.027, BRASS)
    cyl((x, y - 0.20, z + 0.07), (x, y - 0.20, z + 0.10), 0.023, BRASS)
    if water:
        lathe([(0.0105, 0.0), (0.0080, -0.07), (0.0088, -0.15), (0.0150, -0.215)], STREAM, (x, y - 0.20, z + 0.072), segs=20)


faucet(-0.42, True)
faucet(0.43, True)

# Foam
ico = bpy.data.meshes.new("bubble")
import bmesh
bm = bmesh.new()
bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
for fc in bm.faces:
    fc.smooth = True
bm.to_mesh(ico)
bm.free()
ico.materials.append(FOAM)
from mathutils import noise as mnoise
for bx0, bx1 in BAS:
    fx0, fx1, fy0, fy1 = bx0 + 0.013, bx1 - 0.013, SY + 0.045, by1 - 0.002
    clumps = [(R(fx0, fx1), R(fy0, fy1), R(0.08, 0.17), R(0.5, 1.0)) for _ in range(11)]
    nx, ny = 230, 230
    v = []
    for j in range(ny + 1):
        y = fy0 + (fy1 - fy0) * j / ny
        for i in range(nx + 1):
            x = fx0 + (fx1 - fx0) * i / nx
            env = max(k * math.exp(-(((x - cx) / cr) ** 2 + ((y - cy) / (cr * 0.8)) ** 2) * 1.6) for cx, cy, cr, k in clumps)
            env += 0.22 * mnoise.noise((x * 16, y * 16, 3.0))
            cell = mnoise.voronoi((x * 75, y * 75, 1.7))[0][0]
            big = mnoise.voronoi((x * 27, y * 27, 5.1))[0][0]
            lump = (1 - min(1, cell)) * 0.0050 + (1 - min(1, big)) * 0.010
            v.append((x, y, SZ - 0.052 + max(0.0, env - 0.30) * 0.052 + (lump if env > 0.30 else 0)))
    f = [(j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i) for j in range(ny) for i in range(nx)]
    mesh("foam", v, f, FOAM, smooth=180)
    for cx, cy, cr, k in clumps:
        for _ in range(9):
            x, y = cx + R(-cr, cr), cy + R(-cr, cr) * 0.8
            rr = R(0.002, 0.0065)
            if fx0 + 0.02 < x < fx1 - 0.02 and fy0 + 0.02 < y < fy1 - 0.02:
                b = add("bubble", ico, None, (x, y, SZ - 0.040 + 0.02 * k))
                b.scale = (rr, rr, rr * 0.8)

# --------------------------------------------------------------------------
# Dishes
# --------------------------------------------------------------------------
BAND = plain_mat("band", (0.055, 0.075, 0.085), 0.3)


def plate(loc, r=0.125, rot=(0, 0, 0), mat=None):
    k = r / 0.125
    p = [(0, 0.004), (0.070, 0.004), (0.084, 0.012), (0.106, 0.0185), (0.111, 0.0197), (0.121, 0.022), (0.125, 0.022), (0.125, 0.018), (0.118, 0.015), (0.082, 0.003), (0.066, -0.002), (0, -0.002)]
    ob = lathe([(a * k, b * k) for a, b in p], mat or CERAMIC, loc, rot, 56, "plate", 60)
    ob.data.materials.append(BAND)
    for f in ob.data.polygons:
        c = f.center
        if f.normal.z > 0.3 and 0.106 * k < math.hypot(c.x, c.y) < 0.1115 * k:
            f.material_index = 1
    return ob


def pot(loc, r, h, mat, rot=(0, 0, 0), handle=0.0, angle=0.0, lid=False):
    b = 0.012
    ob = lathe([(0, 0), (r - b, 0), (r, b), (r, h), (r + 0.008, h + 0.003), (r + 0.006, h + 0.009), (r - 0.006, h + 0.004), (r - 0.007, b), (0, 0.006)], mat, loc, rot, 48, "pot")
    m = Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4()
    d = Vector((math.cos(angle), math.sin(angle), 0))
    if handle:
        tube([m @ (d * (r - 0.004) + Vector((0, 0, h * 0.82))), m @ (d * (r + handle) + Vector((0, 0, h * 0.82 + handle * 0.22)))], 0.0095, IRON)
    else:
        side = Vector((-d.y, d.x, 0))
        for s in (-1, 1):
            c = d * (r * s)
            tube([m @ (c + side * 0.035 + Vector((0, 0, h * 0.75))), m @ (c * 1.22 + side * 0.035 + Vector((0, 0, h * 0.78))),
                  m @ (c * 1.22 - side * 0.035 + Vector((0, 0, h * 0.78))), m @ (c - side * 0.035 + Vector((0, 0, h * 0.75)))], 0.006, IRON, 0.012)
    if lid:
        lathe([(0, 0.032), (r * 0.6, 0.024), (r, 0.004), (r + 0.006, 0), (0, 0)], mat, m @ Vector((0, 0, h + 0.006)), rot)
        lathe([(0, 0.03), (0.014, 0.026), (0.016, 0.016), (0.006, 0.006), (0.006, 0), (0, 0)], IRON, m @ Vector((0, 0, h + 0.036)), rot, 20)
    return ob


def cutlery(kind, tip, tail):
    tip, tail = Vector(tip), Vector(tail)
    d = (tip - tail)
    L = d.length
    q = Vector((0, 0, 1)).rotation_difference(d)
    roll = Matrix.Rotation(R(0, math.tau), 4, "Z")
    m = Matrix.Translation(tail) @ q.to_matrix().to_4x4() @ roll
    parts = []
    hw = 0.006
    parts.append(box((0, 0, L * 0.35), (hw * 1.7, 0.003, L * 0.72), CUTLERY, 0.001))
    if kind == "spoon":
        ob = lathe([(0, 1), (0.5, 0.86), (0.86, 0.5), (1, 0), (0.86, -0.5), (0.5, -0.86), (0, -1)], CUTLERY, segs=20)
        ob.scale = (0.019, 0.005, 0.031)
        ob.location = (0, 0, L * 0.70 + 0.028)
        parts.append(ob)
    elif kind == "fork":
        parts.append(box((0, 0, L * 0.74), (0.021, 0.0028, L * 0.10), CUTLERY, 0.001))
        for i in range(4):
            parts.append(box((-0.009 + i * 0.006, 0, L * 0.88), (0.0028, 0.0026, L * 0.22), CUTLERY, 0.0008))
    else:
        parts.append(box((0.002, 0, L * 0.82), (0.017, 0.0018, L * 0.38), CUTLERY, 0.0008))
    for p in parts:
        bpy.context.view_layer.update()
        p.matrix_world = m @ p.matrix_world


# Left drainboard: plate stack, utensil crock, scraps
for i in range(7):
    plate((-1.12 + R(-0.006, 0.006), -0.66 + R(-0.006, 0.006), SZ + 0.003 + i * 0.0115), 0.145 - 0.002 * (i % 2), (R(-0.012, 0.012), R(-0.012, 0.012), R(0, 6)))
crock = (-0.93, -0.42, SZ)
lathe([(0, 0), (0.062, 0), (0.072, 0.012), (0.080, 0.125), (0.084, 0.13), (0.080, 0.135), (0.074, 0.128), (0.066, 0.014), (0, 0.012)], CERAMIC, crock)
kinds = ["fork", "knife", "spoon"]
for i in range(9):
    a = i * math.tau / 9 + R(-0.2, 0.2)
    tail = Vector(crock) + Vector((-0.03 * math.cos(a), -0.03 * math.sin(a), 0.015))
    tip = Vector(crock) + Vector((R(0.07, 0.12) * math.cos(a), R(0.05, 0.09) * math.sin(a), R(0.215, 0.255)))
    cutlery(kinds[i % 3], tip, tail)
for i in range(11):
    a = R(-1.27, -0.98)
    cutlery(random.choice(kinds), (a, R(-0.40, -0.26), SZ + 0.05 + 0.012 * (i % 4) + 0.08), (a + R(-0.05, 0.05), R(-0.22, -0.16), SZ + 0.012))
CRUST = rough_mat("crust", (0.36, 0.22, 0.085), (0.20, 0.105, 0.035), (0.10, 0.05, 0.02), 20, 0.9, 1.0, 70)
for loc, sc, rz in (((-0.93, -0.80, SZ + 0.013), (0.055, 0.032, 0.013), 0.4), ((-0.86, -0.90, SZ + 0.009), (0.022, 0.015, 0.009), 1.2)):
    o = lathe([(0, 1), (0.6, 0.8), (0.95, 0.3), (1, 0), (0.95, -0.4), (0.6, -0.8), (0, -1)], CRUST, loc, (0, 0, rz), 24)
    o.scale = sc
LEMON = plain_mat("lemon", (0.34, 0.26, 0.075), 0.5)
o = lathe([(0, 1), (0.5, 0.86), (0.86, 0.5), (1, 0), (0.86, -0.5), (0.5, -0.86), (0, -1)], LEMON, (-0.84, -0.30, SZ + 0.028), segs=24)
o.scale = (0.036, 0.029, 0.028)

# Sponge on the divider
sp = box((0.035, -0.66, SZ + 0.062), (0.205, 0.125, 0.066), SPONGE, 0.014, (0.10, 0.30, -0.42), "sponge")
sp.modifiers["bevel"].segments = 4

# Plates leaning in the right basin, pots on the right drainboard
plate((0.52, -0.50, SZ + 0.065), 0.145, (math.radians(66), 0, math.radians(-8)))
plate((0.665, -0.52, SZ + 0.055), 0.13, (math.radians(72), 0, math.radians(38)))
plate((0.70, -0.47, SZ + 0.055), 0.13, (math.radians(74), 0, math.radians(42)))
pot((1.03, -0.50, SZ), 0.150, 0.13, STEEL, handle=0.0, angle=0.2)
pot((1.05, -0.49, SZ + 0.135), 0.118, 0.10, STEEL, handle=0.20, angle=-0.1, lid=False)
pot((0.90, -0.26, SZ), 0.085, 0.10, IRON, handle=0.17, angle=2.6)
for i in range(15):
    a = R(-0.5, 0.5) + (math.pi if i % 2 else 0)
    c = Vector((1.08 + R(-0.13, 0.15), -0.80 + R(-0.05, 0.07), SZ + 0.006 + 0.0035 * i))
    d = Vector((math.cos(a), math.sin(a), R(-0.02, 0.05))) * 0.10
    cutlery(kinds[i % 3], c + d, c - d)

# --------------------------------------------------------------------------
# Lamp
# --------------------------------------------------------------------------
LX, LY, LZ = LAMP
tube([(LX, LY, H), (LX, LY, LZ + 0.17)], 0.007, BLACK)
lathe([(0, 0.02), (0.05, 0.015), (0.055, 0), (0, 0)], IRON, (LX, LY, H - 0.02))
cyl((LX, LY, LZ + 0.11), (LX, LY, LZ + 0.20), 0.030, IRON)
lathe([(0.030, 0.13), (0.048, 0.118), (0.075, 0.088), (0.15, 0.048), (0.215, 0.018), (0.232, 0.0), (0.236, -0.004)], IRON, (LX, LY, LZ), segs=64, name="shade")
shade_in = lathe([(0.026, 0.122), (0.044, 0.112), (0.071, 0.082), (0.146, 0.042), (0.211, 0.012), (0.231, -0.004)], SHADE_IN, (LX, LY, LZ), segs=64, name="shade_in")
bulb = lathe([(0, -0.040), (0.018, -0.036), (0.030, -0.022), (0.034, -0.004), (0.030, 0.014), (0.017, 0.040), (0.014, 0.07), (0, 0.07)], BULB, (LX, LY, LZ + 0.012), segs=32, name="bulb")
bulb.visible_shadow = False

# --------------------------------------------------------------------------
# Back wall fittings: conduit, bell, stains
# --------------------------------------------------------------------------
for i, z in enumerate((2.76, 2.70)):
    end = 1.27 - i * 0.05
    tube([(XL + 0.04, -0.045, z), (end, -0.045, z), (end, -0.045, 2.35 if i else 1.86)] if i == 0 else [(XL + 0.04, -0.045, z), (0.05, -0.045, z), (0.05, -0.045, H)], 0.0135, IRON, 0.10)
    for x in (-1.5, -0.85, -0.2) + ((0.45, 1.0) if i == 0 else ()):
        span(x - 0.012, x + 0.012, -0.064, -0.008, z - 0.022, z + 0.022, RUSTY, 0.003)
for z in (2.45, 2.1):
    span(1.27 - 0.024, 1.27 + 0.024, -0.064, -0.008, z - 0.012, z + 0.012, RUSTY, 0.003)
BX, BZ = 1.27, 1.66
lathe([(0, 0.075), (0.02, 0.073), (0.07, 0.062), (0.118, 0.036), (0.142, 0.006), (0.146, -0.004), (0.138, -0.004), (0.10, 0.028), (0, 0.05)], metal_mat("bell", (0.115, 0.066, 0.036), (0.055, 0.033, 0.020), 0.55, 0.50, 0.45, False, (0.10, 0.044, 0.024)), (BX, -0.055, BZ), (math.pi / 2, 0, 0), 56, "bell")
cyl((BX, -0.15, BZ), (BX, 0, BZ), 0.015, BRASS)
ring((BX, -0.056, BZ), 0.144, 0.0075, IRON, (0, 1, 0))
ring((BX, -0.108, BZ), 0.088, 0.0045, IRON, (0, 1, 0))
ring((BX, -0.128, BZ), 0.036, 0.0050, IRON, (0, 1, 0))
span(BX - 0.055, BX + 0.055, -0.05, 0, BZ - 0.06, BZ + 0.2, IRON, 0.008)
span(BX - 0.105, BX + 0.10, -0.095, 0, BZ - 0.385, BZ - 0.19, metal_mat("bell_box", (0.080, 0.047, 0.029), (0.045, 0.028, 0.019), 0.6, 0.55, 0.4, False, (0.085, 0.040, 0.023)), 0.014, "bell_box")
span(BX - 0.115, BX + 0.11, -0.105, -0.005, BZ - 0.215, BZ - 0.195, IRON, 0.004)
tube([(BX + 0.03, -0.05, BZ - 0.19), (BX + 0.12, -0.06, BZ - 0.12), (BX + 0.15, -0.07, BZ - 0.03)], 0.007, IRON, 0.05)
lathe([(0, 0.016), (0.012, 0.012), (0.016, 0), (0.012, -0.012), (0, -0.016)], BRASS, (BX + 0.152, -0.075, BZ - 0.02), segs=20)
tube([(BX, -0.03, BZ - 0.385), (BX, -0.03, 0.86), (BX - 0.03, -0.03, 0.4)], 0.008, BLACK, 0.05)

# --------------------------------------------------------------------------
# Left wall: pipes, valves, conduit, towel
# --------------------------------------------------------------------------
px, py = XL + 0.060, -2.46
tube([(px, py, 0), (px, py, H)], 0.023, IRON)
for z in (0.08, 0.74, 1.22, 1.52, 2.45):
    coupling((px, py, z), (0, 0, 1), 0.033, IRON, 0.065)
    coupling((px, py, z + 0.05), (0, 0, 1), 0.038, RUSTY, 0.012)
tube([(px, py - 1.6, 1.22), (px, py + 0.22, 1.22)], 0.021, IRON)
coupling((px, py + 0.13, 1.22), (0, 1, 0), 0.031, IRON, 0.07)
coupling((px, py + 0.215, 1.22), (0, 1, 0), 0.040, RUSTY, 0.02)
coupling((px, py - 0.12, 1.22), (0, 1, 0), 0.031, IRON, 0.07)
for z, r in ((1.52, 0.050), (0.70, 0.060)):
    cyl((px, py, z), (px + 0.03, py + 0.15, z), 0.016, IRON)
    valve((px + 0.045, py + 0.20, z), (0.25, 1, 0), r)
tube([(px, py + 0.02, 0.94), (px, py + 0.42, 0.94), (px, py + 0.42, 0.0)], 0.019, IRON, 0.09)
coupling((px, py + 0.10, 0.94), (0, 1, 0), 0.028, IRON, 0.06)
coupling((px, py + 0.42, 0.60), (0, 0, 1), 0.028, IRON, 0.06)
coupling((px, py + 0.42, 0.10), (0, 0, 1), 0.028, IRON, 0.06)
cyl((px, py + 0.24, 0.94), (px, py + 0.24, 1.03), 0.014, IRON)
tube([(px, py + 0.18, 1.035), (px, py + 0.33, 1.05)], 0.011, RUSTY)
span(XL, px + 0.045, py - 0.05, py + 0.05, 1.95, 1.985, RUSTY)
span(XL, px + 0.045, py - 0.05, py + 0.05, 0.40, 0.435, RUSTY)
# Conduits running up and along the ceiling to the back wall
for i, (y, z) in enumerate(((-1.86, 2.79), (-1.80, 2.72))):
    tube([(XL + 0.04, y, 1.44), (XL + 0.04, y, z), (XL + 0.04, -0.045, z)], 0.0135, IRON, 0.14)
    for zz in (1.75, 2.25):
        span(XL + 0.008, XL + 0.062, y - 0.022, y + 0.022, zz - 0.012, zz + 0.012, RUSTY, 0.003)
span(XL + 0.008, XL + 0.085, -1.90, -1.76, 1.29, 1.45, IRON, 0.010, "junction_box")
span(XL + 0.08, XL + 0.092, -1.89, -1.77, 1.30, 1.44, RUSTY, 0.006)
# Towel on a small rail beside the door
span(XL + 0.008, XL + 0.035, -0.42, -0.14, 1.42, 1.49, WOODY, 0.004)
for y in (-0.35, -0.21):
    tube([(XL + 0.03, y, 1.46), (XL + 0.075, y, 1.445), (XL + 0.082, y, 1.475)], 0.005, IRON, 0.012)
v, f = [], []
nu, nv = 60, 50
for j in range(nv + 1):
    q = j / nv
    w = 0.05 + 0.15 * (1 - math.exp(-q * 3.2))
    for i in range(nu + 1):
        p = i / nu
        amp = 0.016 + 0.016 * q
        fold = amp * math.sin(p * 21 + 1.2 * math.sin(q * 3)) + 0.5 * amp * math.sin(p * 37 + 2.0 + q * 2)
        hem = 0.018 * math.sin(p * 5.0) + 0.05 * p
        v.append((XL + 0.080 + fold, -0.345 + (p - 0.4) * w, 1.455 - q * (0.60 + hem)))
f = [(j * (nu + 1) + i, j * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i) for j in range(nv) for i in range(nu)]
tw = mesh("towel", v, f, CLOTH, smooth=180)
tw.modifiers.new("thick", "SOLIDIFY").thickness = 0.004

# --------------------------------------------------------------------------
# Right wall: shelves, pans, hook rail, duct
# --------------------------------------------------------------------------
sx = XR - 0.31
for z, y_front in ((1.76, -1.42), (1.17, -1.42)):
    span(sx, XR - 0.012, y_front, -0.14, z, z + 0.030, WOODY, 0.005, "shelf")
    span(sx - 0.004, sx + 0.022, y_front, -0.14, z - 0.028, z + 0.034, WOODY, 0.005)
    for y in (y_front + 0.06, -0.30):
        span(XR - 0.055, XR - 0.010, y - 0.026, y + 0.026, z - 0.30, z + 0.17, WOODZ, 0.005)
        box((sx + 0.155, y, z - 0.125), (0.34, 0.035, 0.040), WOODX, 0.004, (0, math.radians(-38), 0))
# Plates standing in a rack, pot, on the upper shelf
for i in range(6):
    plate((sx + 0.15, -0.34 - i * 0.046, 1.79 + 0.125), 0.125, (math.radians(84), 0, math.radians(8 + i)))
for y in (-0.28, -0.62):
    tube([(sx + 0.04, y, 1.795), (sx + 0.04, y, 1.89), (sx + 0.27, y, 1.89), (sx + 0.27, y, 1.795)], 0.005, IRON, 0.02)
for x in (sx + 0.04, sx + 0.27):
    tube([(x, -0.28, 1.80), (x, -0.62, 1.80)], 0.005, IRON)
pot((sx + 0.155, -0.92, 1.79), 0.125, 0.125, STEEL, angle=0.9, lid=True)
plate((sx + 0.15, -1.22, 1.795), 0.115)
plate((sx + 0.15, -1.22, 1.806), 0.115)
# Wire rack on the lower shelf
for i in range(9):
    y = -0.24 - i * 0.052
    tube([(sx + 0.05, y, 1.20), (sx + 0.05, y, 1.325), (sx + 0.26, y, 1.325), (sx + 0.26, y, 1.20)], 0.0038, CUTLERY, 0.018)
for x in (sx + 0.05, sx + 0.26):
    tube([(x, -0.23, 1.208), (x, -0.67, 1.208)], 0.0045, CUTLERY)
pot((sx + 0.15, -0.83, 1.20), 0.075, 0.09, STEEL, handle=0.0, angle=1.2)


def pan(y, r, z_hook, L=0.21):
    x = sx + 0.055
    zc = z_hook - L - r
    lathe([(0, 0), (r - 0.022, 0), (r, 0.034), (r + 0.003, 0.036), (r - 0.004, 0.036), (r - 0.024, 0.005), (0, 0.005)], IRON, (x + 0.02, y, zc), (0, math.radians(-90), 0), 48, "pan")
    tube([(x + 0.004, y, zc + r - 0.004), (x - 0.006, y, z_hook)], 0.009, IRON)
    ring((x - 0.006, y, z_hook + 0.012), 0.014, 0.0045, IRON, (1, 0, 0))
    tube([(x - 0.006, y, z_hook + 0.022), (x - 0.006, y, z_hook + 0.05)], 0.004, IRON)


pan(-0.98, 0.115, 1.70, 0.20)
pan(-1.24, 0.125, 1.70, 0.22)
# Hook rail
span(XR - 0.040, XR - 0.008, -2.66, -1.66, 1.80, 1.875, RUSTY, 0.005, "hook_rail")
for i in range(6):
    y = -1.74 - i * 0.155
    x = XR - 0.056
    pts = [(x + 0.02, y, 1.865), (x - 0.004, y, 1.878), (x - 0.022, y, 1.85), (x - 0.018, y, 1.77)]
    L = 0.055 if i % 2 else 0.03
    for k in range(11):
        a = math.pi * k / 10
        pts.append((x - 0.018 - 0.034 + 0.034 * math.cos(a), y - 0.012 * k / 10, 1.72 - L - 0.034 * math.sin(a)))
    pts.append((pts[-1][0] - 0.004, y - 0.013, 1.76 - L))
    tube(pts, 0.0075, IRON, 0.014, name="hook")
# Ventilation duct along the ceiling
span(XR - 0.50, XR, -5.0, -0.62, H - 0.42, H, DUCT, 0.012, "duct")
span(XR - 0.30, XR, -0.62, 0, H - 0.34, H, DUCT, 0.012, "duct2")
for y in (-0.64, -1.45, -2.3, -3.2):
    span(XR - 0.525, XR, y - 0.018, y + 0.018, H - 0.445, H, DUCT, 0.004)
span(XR - 0.512, XR - 0.50, -1.30, -0.80, H - 0.34, H - 0.10, IRON, 0.004, "vent")
for i in range(9):
    box((XR - 0.518, -1.05, H - 0.325 + i * 0.026), (0.02, 0.46, 0.004), RUSTY, 0.001, (0, 0.6, 0))

# --------------------------------------------------------------------------
# Floor props: bucket, broom, crates, drain, debris
# --------------------------------------------------------------------------
bx, byy = 1.52, -0.88
lathe([(0, 0.012), (0.115, 0.012), (0.12, 0), (0.127, 0.012), (0.168, 0.30), (0.176, 0.304), (0.174, 0.312), (0.162, 0.306), (0.121, 0.02), (0, 0.02)], STEEL, (bx, byy, 0), segs=48, name="bucket")
for z, r in ((0.09, 0.139), (0.21, 0.156)):
    ring((bx, byy, z), r, 0.004, RUSTY)
tube([(bx - 0.170, byy, 0.285)] + [(bx + 0.182 * math.cos(math.pi - a), byy - 0.185 * math.sin(a), 0.285 - 0.10 * math.sin(a)) for a in (i * math.pi / 14 for i in range(1, 14))] + [(bx + 0.170, byy, 0.285)], 0.0045, IRON)
tube([(bx + 0.02, byy + 0.02, 0.06), (1.72, -0.05, 1.32)], 0.0135, WOODZ, name="broom")
for i in range(90):
    a, d = R(0, math.tau), R(0, 0.075)
    q = Vector((bx + 0.03 + d * math.cos(a), byy + 0.03 + d * math.sin(a), 0.20))
    tube([q, q + Vector((d * math.cos(a) * 0.9 + R(-0.02, 0.02), d * math.sin(a) * 0.9 + R(-0.02, 0.02), R(0.11, 0.17)))], 0.0022, BRISTLE, res=1)


def crate(cx, cy, cz, w, d, h, rz, slats=4):
    m = Matrix.Translation((cx, cy, cz)) @ Matrix.Rotation(rz, 4, "Z")

    def plank(c, s, mat):
        o = box((0, 0, 0), s, mat, 0.004, name="crate")
        o.matrix_world = m @ Matrix.Translation(c) @ Euler((R(-0.012, 0.012), R(-0.012, 0.012), R(-0.008, 0.008))).to_matrix().to_4x4()

    th = 0.016
    ph = h / slats
    for i in range(slats):
        z = ph * (i + 0.5)
        hh = ph * R(0.80, 0.88)
        for s in (-1, 1):
            plank((0, s * d / 2, z), (w, th, hh), WOODX)
            plank((s * w / 2, 0, z), (th, d, hh), WOODY)
    for sx_ in (-1, 1):
        for sy_ in (-1, 1):
            plank((sx_ * (w / 2 - 0.028), sy_ * (d / 2 - 0.028), h / 2), (0.038, 0.038, h * 0.99), WOODZ)
    for i in range(5):
        plank((0, -d / 2 + d * (i + 0.5) / 5, 0.012), (w, d / 5 * 0.88, 0.014), WOODX)


crate(1.765, -2.12, 0.0, 0.60, 0.56, 0.36, 0.05)
crate(1.780, -2.10, 0.365, 0.58, 0.54, 0.34, -0.045)
crate(1.27, -1.98, 0.0, 0.30, 0.38, 0.22, 0.08, 3)
for i in range(5):
    pts = [(1.58 + i * 0.08, -2.22, 0.42), (1.60 + i * 0.08 + R(-0.03, 0.03), -2.10, 0.66 + R(0, 0.04))]
    tube(pts, 0.022, plain_mat("bottle%d" % i, (0.018, 0.022, 0.010), 0.12))
# Floor drain
span(0.56, 0.84, -1.60, -1.36, 0.0, 0.006, IRON, 0.002)
for i in range(9):
    span(0.585 + i * 0.0275, 0.595 + i * 0.0275, -1.58, -1.38, 0.006, 0.012, RUSTY, 0.001)
cutlery("knife", (0.98, -1.33, 0.008), (0.82, -1.40, 0.008))
# Fallen tile chips and dirt
CHIP = plain_mat("chip", (0.36, 0.34, 0.27), 0.4)
for _ in range(120):
    side = random.random()
    x, y = (XL + abs(random.gauss(0, 0.16)) + 0.03, R(-3.4, -0.1)) if side < 0.45 else ((R(XL, XR), -abs(random.gauss(0, 0.14)) - 0.03) if side < 0.8 else (R(XL, XR), R(-3, 0)))
    s = R(0.004, 0.018)
    box((x, y, s * 0.25), (s * R(0.7, 2.0), s, s * 0.45), CHIP if random.random() < 0.4 else GROUT, 0.001, (R(-0.3, 0.3), R(-0.3, 0.3), R(0, 3)))

# --------------------------------------------------------------------------
# Lights and camera
# --------------------------------------------------------------------------
lamp_lights = []


def light(kind, name, loc, power, color, size, rot=(0, 0, 0), lamp=False, **kw):
    li = bpy.data.lights.new(name, kind)
    li.energy = power
    li.color = color
    if kind == "AREA":
        li.size = size
    else:
        li.shadow_soft_size = size
    for k, val in kw.items():
        setattr(li, k, val)
    ob = add(name, li, None, loc, rot)
    if lamp:
        lamp_lights.append(ob)
    return ob


light("POINT", "lamp", (LX, LY, LZ - 0.018), 70, (1.0, 0.87, 0.69), 0.03, lamp=True)
light("AREA", "ceiling_bounce", (0.0, -1.6, 1.9), 6.0, (1.0, 0.88, 0.70), 2.4, (math.pi, 0, 0), lamp=True)
light("AREA", "front_bounce", (0.1, -4.3, 0.75), 15.0, (1.0, 0.90, 0.75), 2.2, (math.radians(82), 0, 0), lamp=True)
light("AREA", "fill", (0.1, -4.2, 2.6), 9.0, (0.74, 0.86, 0.90), 1.8, (math.radians(38), 0, 0))
light("AREA", "corridor", (XL - 1.2, -0.7, 2.45), 1.1, (0.50, 0.72, 0.90), 0.4)
light("AREA", "kitchen", (0.9, 2.3, 2.5), 1.4, (0.60, 0.74, 0.72), 0.5, (math.radians(-20), 0, 0))
world = bpy.data.worlds.new("world")
scene.world = world
world.use_nodes = True
for nd in world.node_tree.nodes:
    if nd.type == "BACKGROUND":
        nd.inputs[0].default_value = (0, 0, 0, 1)

cam = bpy.data.cameras.new("camera")
cam.lens = 36.0 * 700 / 1493
cam.shift_y = -30 / 1493
cam.clip_start = 0.02
cam_ob = add("camera", cam, None, (0, CAM_Y, CAM_Z), (math.pi / 2, 0, 0))
scene.camera = cam_ob

# --------------------------------------------------------------------------
# Render
# --------------------------------------------------------------------------
r = scene.render
r.engine = "CYCLES"
r.resolution_percentage = 100
r.image_settings.file_format = "PNG"
r.image_settings.color_mode = "RGB"
r.image_settings.color_depth = "8"
r.threads_mode = "FIXED"
r.threads = args.threads
r.use_persistent_data = True
cy = scene.cycles
cy.device = "CPU"
if args.device != "CPU":
    prefs = bpy.context.preferences.addons["cycles"].preferences
    prefs.compute_device_type = args.device
    prefs.get_devices()
    for d in prefs.devices:
        d.use = d.type == args.device
    cy.device = "GPU"
cy.samples = args.samples
cy.use_adaptive_sampling = True
cy.adaptive_threshold = 0.02
cy.use_denoising = True
cy.denoiser = "OPENIMAGEDENOISE"
cy.max_bounces = 7
cy.diffuse_bounces = 4
cy.glossy_bounces = 4
cy.caustics_reflective = False
cy.caustics_refractive = False
cy.sample_clamp_indirect = 4.0
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Medium High Contrast"
EXPOSURE = 0.22


def depth_material():
    """White at 1 m from the camera, falling as 1 / distance."""
    m = bpy.data.materials.new("depth")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    c = nt.nodes.new("ShaderNodeCameraData")
    dv = nt.nodes.new("ShaderNodeMath")
    dv.operation = "DIVIDE"
    dv.inputs[0].default_value = 1.0
    nt.links.new(c.outputs["View Z Depth"], dv.inputs[1])
    e = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(dv.outputs[0], e.inputs[0])
    o = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(e.outputs[0], o.inputs[0])
    return m


if args.save:
    bpy.context.preferences.filepaths.save_version = 0
    # File browser areas remember the user's home folder. Keep that out of the shared file.
    for screen in bpy.data.screens:
        for area in screen.areas:
            for space in area.spaces:
                if space.type == "FILE_BROWSER" and space.params:
                    space.params.directory = b"/" * 400  # overwrites the old text in the buffer
                    space.params.directory = b"//"
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(args.save), compress=True)
    print("saved", args.save)

W, HT = args.width, round(args.width * 3 / 7)


def uv(x, y, z):
    """World point to picture position, 0..1 from the top left."""
    f = 700 / 1493 / (y - CAM_Y)
    return 0.5 + x * f, 0.5 - (z - CAM_Z) * f * 7 / 3 + cam.shift_y * 7 / 3


def rect(*points):
    u, v = zip(*(uv(*p) for p in points))
    return [max(0.0, min(u)), max(0.0, min(v)), min(1.0, max(u)), min(1.0, max(v))]


# The visible part of the shutter, snapped so full and half size crops both land on whole pixels.
q = rect((hx0 + 0.046, -0.03, hz1 - 0.02), (hx1 - 0.046, -0.03, hz0))
q = [round(q[0] * W / 4) * 4, round(q[1] * HT / 4) * 4, round(q[2] * W / 4) * 4, round(q[3] * HT / 4) * 4]
HATCH_UV = [q[0] / W, q[1] / HT, q[2] / W, q[3] / HT]
layout = {
    "size": [W, HT],
    "shutter": HATCH_UV,
    "lamp": list(uv(LX, LY, LZ)),
    "props": {
        "bell": rect((BX - 0.16, -0.06, BZ + 0.16), (BX + 0.16, -0.06, BZ - 0.39)),
        "door": rect((XL, dy0, dh), (XL, dy1, 0.0)),
        "sink": rect((SX0, SY, SZ + 0.17), (SX1, SY, SZ - 0.33)),
        "valve_upper": rect((px + 0.045, py + 0.13, 1.59), (px + 0.045, py + 0.27, 1.45)),
        "valve_lower": rect((px + 0.045, py + 0.12, 0.78), (px + 0.045, py + 0.28, 0.62)),
        "junction_box": rect((XL + 0.09, -1.90, 1.47), (XL + 0.09, -1.76, 1.28)),
        "shelves": rect((XR - 0.31, -0.14, 2.0), (XR - 0.31, -1.45, 1.75), (XR, -1.45, 0.95)),
        "hook_rail": rect((XR - 0.05, -1.64, 1.90), (XR - 0.05, -2.66, 1.62)),
        "duct": rect((XR - 0.5, -0.62, H), (XR - 0.5, -0.62, H - 0.45), (XR, -2.0, H - 0.45)),
        "crates": rect((1.48, -1.84, 0.71), (2.08, -2.40, 0.0)),
    },
}


def load_pixels(path):
    im = bpy.data.images.load(path)
    w, h = im.size
    a = np.empty(w * h * 4, np.float32)
    im.pixels.foreach_get(a)
    return im, a.reshape(h, w, 4)


def add_glow(im, a, glow, path):
    a[:, :, :3] = 1 - (1 - a[:, :, :3]) * (1 - glow)
    im.pixels.foreach_set(a.ravel())
    im.filepath_raw = path
    im.file_format = "PNG"
    im.save()
    bpy.data.images.remove(im)


def lamp_glow(a):
    """Soft halo around the lamp, taken from the brightest pixels."""
    h, w = a.shape[:2]
    glow = np.zeros((h, w, 3), np.float32)
    hot = np.clip(a[:, :, :3] - 0.78, 0, 1) * 4.0
    fy, fx = np.fft.fftfreq(h)[:, None], np.fft.fftfreq(w)[None, :]
    for sigma, gain in ((0.006, 0.55), (0.028, 0.85), (0.085, 1.0)):
        g = np.exp(-2 * (np.pi * sigma * w) ** 2 * (fx ** 2 + fy ** 2))
        for c in range(3):
            glow[:, :, c] += gain * np.fft.ifft2(np.fft.fft2(hot[:, :, c]) * g).real
    return np.clip(glow * np.array([1.0, 0.86, 0.64], np.float32), 0, 0.85)


def border(x0, y0, x1, y1):
    r.use_border = r.use_crop_to_border = True
    r.border_min_x, r.border_max_x, r.border_min_y, r.border_max_y = x0, x1, 1 - y1, 1 - y0


out = os.path.abspath(args.out)
os.makedirs(out, exist_ok=True)
glow = None
for p in [p for p in args.passes.split(",") if p]:
    is_shutter, dark = p.startswith("shutter"), p.endswith("dark")
    for o in shutter:
        o.hide_render = not (is_shutter or p == "depth")
    for o in lamp_lights + [bulb]:
        o.hide_render = dark
    shade_in.data.materials[0] = IRON if dark else SHADE_IN
    scene.view_settings.exposure = EXPOSURE + (1.4 if dark else 0.0)
    div = 2 if dark else 1
    r.use_border = False
    if is_shutter:
        border(*HATCH_UV)
    if args.region:
        border(*map(float, args.region.split(",")))
    if p == "depth":
        div = 4
        bpy.context.view_layer.material_override = depth_material()
        scene.view_settings.view_transform = "Raw"
        scene.view_settings.look = "None"
        scene.view_settings.exposure = 0.0
        cy.use_denoising = False
        cy.samples = 16
        r.image_settings.color_mode = "BW"
    r.resolution_x, r.resolution_y = W // div, HT // div
    path = os.path.join(out, p + ".png")
    r.filepath = path
    bpy.ops.render.render(write_still=True)
    if p == "room" and not args.region:
        im, a = load_pixels(path)
        glow = lamp_glow(a)
        add_glow(im, a, glow, path)
    elif p == "shutter" and glow is not None:
        im, a = load_pixels(path)
        # Blender stores rows from the bottom up.
        add_glow(im, a, glow[HT - q[3]:HT - q[1], q[0]:q[2]], path)
    print("rendered", p)

if not args.region:
    with open(os.path.join(out, "layout.json"), "w", newline="\n") as fh:
        json.dump(json.loads(json.dumps(layout), parse_float=lambda v: round(float(v), 5)), fh, indent="\t")
        fh.write("\n")
