"""The app's 3D pictures, built and rendered from code.

blender -b --factory-startup -P tools/art/objects.py -- <folder> [size] [samples] [names] [lock frames]

Writes PNGs; tools/art/pack.py turns them into what assets/art holds.
Blender 5.3, Cycles. Z is up, the front looks towards -Y.
"""
import math
import os
import sys

import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(args[0])
SIZE = int(args[1]) if len(args) > 1 else 240
SAMPLES = int(args[2]) if len(args) > 2 else 24
NAMES = args[3].split(",") if len(args) > 3 else ["lock", "mail", "box", "archive", "bubble", "bridge"]
FRAMES = 12  # of the lock opening
WANTED = [int(i) for i in args[4].split(",")] if len(args) > 4 else range(FRAMES)


def srgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return (*[v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in c], 1)


def material(name, color, metal=1.0, rough=.3, glow=0.0, brushed=False, coat=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nodes, links = m.node_tree.nodes, m.node_tree.links
    b = nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = srgb(color)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    b.inputs["Coat Weight"].default_value = coat
    if glow:
        b.inputs["Emission Color"].default_value = srgb(color)
        b.inputs["Emission Strength"].default_value = glow
    if brushed:
        # Fine lines along X: the finish of the envelope in the logo.
        where = nodes.new("ShaderNodeTexCoord")
        scale = nodes.new("ShaderNodeMapping")
        scale.inputs["Scale"].default_value = (1.2, 60, 60)
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 3
        span = nodes.new("ShaderNodeMapRange")
        span.inputs["To Min"].default_value = rough - .08
        span.inputs["To Max"].default_value = rough + .12
        links.new(where.outputs["Object"], scale.inputs["Vector"])
        links.new(scale.outputs["Vector"], noise.inputs["Vector"])
        links.new(noise.outputs["Fac"], span.inputs["Value"])
        links.new(span.outputs["Result"], b.inputs["Roughness"])
    return m


def new_mesh(name, verts, faces, mat, bevel=0.0, segments=5, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = smooth
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    if bevel:
        b = o.modifiers.new("Bevel", "BEVEL")
        b.width, b.segments, b.limit_method = bevel, segments, "ANGLE"
        o.modifiers.new("Normals", "WEIGHTED_NORMAL")
    return o


def prism(name, outline, y0, y1, mat, bevel=0.0, segments=5):
    """An outline in X/Z (counter-clockwise from the front), from y0 back to y1."""
    n = len(outline)
    verts = [(x, y0, z) for x, z in outline] + [(x, y1, z) for x, z in outline]
    faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    faces += [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    return new_mesh(name, verts, faces, mat, bevel, segments)


def slab(name, w, h, y0, y1, mat, radius, bevel=0.03, z=0.0):
    pts = []
    for cx, cz, a in ((1, -1, -90), (1, 1, 0), (-1, 1, 90), (-1, -1, 180)):
        for i in range(13):
            t = math.radians(a + 90 * i / 12)
            pts.append((cx * (w / 2 - radius) + radius * math.cos(t), z + cz * (h / 2 - radius) + radius * math.sin(t)))
    return prism(name, pts, y0, y1, mat, bevel)


def tube(name, points, radius, mat, closed=False):
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions, cu.bevel_depth, cu.bevel_resolution, cu.use_fill_caps = "3D", radius, 10, True
    s = cu.splines.new("POLY")
    s.points.add(len(points) - 1)
    for p, co in zip(s.points, points):
        p.co = (*co, 1)
    s.use_cyclic_u, s.use_smooth = closed, True
    cu.materials.append(mat)
    o = bpy.data.objects.new(name, cu)
    bpy.context.scene.collection.objects.link(o)
    return o


def lathe(name, profile, mat, steps=96):
    verts, faces = [], []
    for i in range(steps):
        a = math.tau * i / steps
        verts += [(r * math.cos(a), r * math.sin(a), z) for r, z in profile]
    n = len(profile)
    for i in range(steps):
        j = (i + 1) % steps
        faces += [(i * n + k, j * n + k, j * n + k + 1, i * n + k + 1) for k in range(n - 1)]
    return new_mesh(name, verts, faces, mat)


def ball(name, radius, at, mat):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=96, ring_count=48, radius=radius, location=at)
    o = bpy.context.object
    o.name = name
    o.data.materials.append(mat)
    bpy.ops.object.shade_smooth()
    return o


def light(at, size, power, color="#ffffff", look=(0, 0, 0)):
    d = bpy.data.lights.new("softbox", "AREA")
    d.energy, d.color = power, srgb(color)[:3]
    d.shape, d.size, d.size_y = "RECTANGLE", *size
    o = bpy.data.objects.new("softbox", d)
    o.location = at
    o.rotation_euler = (Vector(look) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(o)


def scene(camera, look, width, world=("#5a6796", "#f2f6ff"), strength=1.0, clear=True):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.samples, s.cycles.use_denoising = SAMPLES, True
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        prefs.compute_device_type = "OPTIX"
        prefs.get_devices()
        for d in prefs.devices:
            d.use = d.type == "OPTIX"
        s.cycles.device = "GPU"
    except Exception as e:
        print("on the processor:", e)
    s.render.resolution_x = s.render.resolution_y = SIZE
    s.render.film_transparent = clear
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"
    s.view_settings.view_transform = "Standard"

    # Dark below, bright above: something for the metal to mirror.
    w = bpy.data.worlds.new("World")
    s.world = w
    w.use_nodes = True
    n, l = w.node_tree.nodes, w.node_tree.links
    where, split, ramp = n.new("ShaderNodeTexCoord"), n.new("ShaderNodeSeparateXYZ"), n.new("ShaderNodeValToRGB")
    span = n.new("ShaderNodeMapRange")
    span.inputs["From Min"].default_value = -1
    ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[0].color = .3, srgb(world[0])
    ramp.color_ramp.elements[1].position, ramp.color_ramp.elements[1].color = .8, srgb(world[1])
    l.new(where.outputs["Generated"], split.inputs[0])
    l.new(split.outputs["Z"], span.inputs["Value"])
    l.new(span.outputs["Result"], ramp.inputs["Fac"])
    l.new(ramp.outputs["Color"], n["Background"].inputs["Color"])
    n["Background"].inputs["Strength"].default_value = strength

    c = bpy.data.cameras.new("Camera")
    o = bpy.data.objects.new("Camera", c)
    s.collection.objects.link(o)
    o.location = camera
    way = Vector(look) - Vector(camera)
    o.rotation_euler = way.to_track_quat("-Z", "Y").to_euler()
    c.sensor_width = 36
    c.lens = 36 * way.length / width
    s.camera = o


def studio():
    light((-4, -5, 5), (3, 3), 420)
    light((5, -3, 2), (1, 5), 200, "#cfe0ff")
    light((0, 3, 5), (5, 1.5), 260)
    light((-1, -8, -1.5), (6, 3), 95, "#dfe6ff")


def finishes():
    return dict(
        silver=material("silver", "#d3d8e2", rough=.27, brushed=True),
        polished=material("polished", "#e2e6ee", rough=.13),
        navy=material("navy", "#24367f", metal=.75, rough=.3, coat=.6),
        cyan=material("cyan", "#3fe0f5", metal=0, rough=.4, glow=2.2),
        dark=material("dark", "#0b1230", metal=0, rough=.5),
    )


def shoot(name):
    bpy.context.scene.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)


def lock():
    scene((1.9, -7.4, 2.0), (0.03, 0, .57), 2.95)
    studio()
    f = finishes()
    slab("body", 1.7, 1.36, -.36, .36, f["silver"], .3, .09)
    slab("panel", 1.3, .96, -.40, -.3, f["navy"], .2, .025)
    tube("ring", [(.27 * math.cos(math.tau * i / 72), -.405, .27 * math.sin(math.tau * i / 72)) for i in range(72)],
         .028, f["cyan"], True)
    hole = [(.085 * math.cos(math.radians(a)), .045 + .085 * math.sin(math.radians(a))) for a in range(-55, 236, 10)]
    prism("keyhole", [(.075, -.15)] + hole + [(-.075, -.15)], -.412, -.38, f["cyan"])
    bend = [(.47 * math.cos(math.radians(a)), 0, 1.0 + .47 * math.sin(math.radians(a))) for a in range(0, 181, 5)]
    # Its own origin is the leg that stays in the body, and turns there.
    points = [(.47, 0, .5)] + bend + [(-.47, 0, -.2)]
    shackle = tube("shackle", [(x + .47, y, z) for x, y, z in points], .125, f["polished"])
    for x in (-.47, .47):
        o = lathe("collar", [(.0, .66), (.2, .66), (.2, .71), (.18, .73), (.0, .73)], f["polished"])
        o.location.x = x
    for i in WANTED:
        t = i / (FRAMES - 1)
        up = min(1, t / .55)
        turn = max(0, (t - .35) / .65)
        up, turn = 1 - (1 - up) ** 3, turn * turn * (3 - 2 * turn)
        shackle.location = (-.47, 0, .27 * up)
        shackle.rotation_euler.z = math.radians(-48 * turn)
        shoot(f"lock_{i:02d}")


def mail():
    scene((-2.2, -7.6, 1.9), (.1, 0, -.04), 2.75)
    studio()
    f = finishes()
    slab("envelope", 2.2, 1.5, -.1, .1, f["silver"], .13, .04)
    for x in (-1, 1):  # the two side folds
        prism("fold", [(x * 1.06, -.66), (x * 1.06, .6), (x * .12, -.02)][::x], -.125, -.08, f["silver"], .015)
    prism("front", [(-.98, -.71), (.98, -.71), (.1, .06), (-.1, .06)], -.15, -.08, f["silver"], .02)
    prism("flap", [(-1.0, .71), (-.13, -.12), (-.05, -.16), (.05, -.16), (.13, -.12), (1.0, .71)], -.2, -.08, f["polished"], .025)
    tube("light", [(-1.02, -.165, .65), (-.14, -.165, -.17), (0, -.165, -.225), (.14, -.165, -.17), (1.02, -.165, .65)],
         .02, f["cyan"])
    profile = [(0, .56), (.1, .555), (.19, .52), (.25, .45), (.285, .33), (.31, .15), (.36, .02), (.44, -.07),
               (.47, -.1), (.47, -.15), (.44, -.17), (.36, -.16), (.0, -.14)]
    parts = [lathe("bell", profile, f["navy"]), ball("clapper", .1, (0, 0, -.19), f["cyan"])]
    parts.append(lathe("rim", [(.44, -.075), (.485, -.09), (.495, -.125), (.485, -.16), (.44, -.175)], f["polished"]))
    parts.append(tube("loop", [(.075 * math.cos(math.tau * i / 48), 0, .62 + .075 * math.sin(math.tau * i / 48))
                               for i in range(48)], .028, f["polished"], True))
    turn = bpy.data.objects.new("turn", None)
    bpy.context.scene.collection.objects.link(turn)
    for p in parts:
        p.parent = turn
    turn.location, turn.rotation_euler = (.68, -.72, -.42), (math.radians(8), math.radians(14), 0)
    shoot("mail")


def box(letters=False):
    scene((2.6, -6.0, 3.9), (0, 0, .12 if letters else -.02), 3.0)
    studio()
    f = finishes()
    w, d, h, t = 1.5, 1.2, .95, .05
    for name, size, at in (
        ("front", (w, t, h), (0, -d / 2, 0)), ("back", (w, t, h), (0, d / 2, 0)),
        ("left", (t, d, h), (-w / 2, 0, 0)), ("right", (t, d, h), (w / 2, 0, 0)),
    ):
        x, y, z = (v / 2 for v in size)
        v = [(a, b, c) for a in (-x, x) for b in (-y, y) for c in (-z, z)]
        o = new_mesh(name, v, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], f["silver"], .015)
        o.location = at
    lining = t / 2 + .004
    x, y, z = w / 2 - lining, d / 2 - lining, h / 2
    new_mesh("inside", [(-x, -y, -z + t), (x, -y, -z + t), (x, y, -z + t), (-x, y, -z + t),
                        (-x, -y, z - .02), (x, -y, z - .02), (x, y, z - .02), (-x, y, z - .02)],
             [(0, 1, 2, 3), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], f["navy"], smooth=False)
    tube("light", [(-x + .06, -y + .06, -z + .08), (x - .06, -y + .06, -z + .08), (x - .06, y - .06, -z + .08), (-x + .06, y - .06, -z + .08)],
         .022, f["cyan"], True)
    # The four lids, folded outwards.
    for angle, reach, half, off in ((0, .36, w / 2, d / 2), (180, .36, w / 2, d / 2), (90, .36, d / 2, w / 2), (-90, .36, d / 2, w / 2)):
        s = half - .02
        o = new_mesh("lid", [(-s, 0, -.02), (s, 0, -.02), (s - .05, -reach, -.02), (-s + .05, -reach, -.02),
                             (-s, 0, .02), (s, 0, .02), (s - .05, -reach, .02), (-s + .05, -reach, .02)],
                     [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], f["polished"], .012)
        a = math.radians(angle)
        o.location = (math.sin(a) * off, -math.cos(a) * off, h / 2 + .01)
        o.rotation_euler = (math.radians(28), 0, a)
    if letters:
        for i, (x, y, z, lean) in enumerate(((-.12, .3, .5, -5), (.1, .02, .36, 6), (-.08, -.26, .22, -3))):
            parts = [slab("letter", 1.12, .8, -.03, .03, f["polished" if i % 2 else "silver"], .07, .012)]
            parts.append(tube("fold", [(-.52, -.036, .36), (0, -.036, -.06), (.52, -.036, .36)], .014, f["cyan"]))
            for p in parts:
                p.location, p.rotation_euler = (x, y, z), (0, math.radians(lean), 0)
    shoot("archive" if letters else "box")


def archive():
    box(letters=True)


def bubble():
    # Only what the glass mirrors, on black: pack.py makes the brightness the
    # opacity, so that one picture lies over a bubble of any colour.
    scene((0, -8, 0), (0, 0, 0), 2.02, world=("#8d93a0", "#ffffff"), strength=.9, clear=False)
    # Near the rim: the middle belongs to the app's icon.
    light((-4.2, -.4, 4.6), (3.4, 3.4), 330)
    light((4.4, .6, -4.2), (4, 1), 150)
    glass = material("glass", "#000000", metal=0, rough=.03)
    glass.node_tree.nodes["Principled BSDF"].inputs["IOR"].default_value = 1.6
    ball("bubble", 1, (0, 0, 0), glass)
    shoot("bubble")


def bridge():
    # Twice from the same camera, dark and lit: the app lays one over the other
    # and uncovers the light as far as the pairing has come.
    for lit in (False, True):
        scene((0, -8.2, 1.3), (0, 0, 0), 3.55)
        studio()
        f = finishes()
        glow = f["cyan"] if lit else material("off", "#31448f", metal=.3, rough=.3, coat=.6)
        for side in (-1, 1):
            parts = [slab("body", 1.0, 1.9, -.08, .08, f["silver"], .17, .045),
                     slab("screen", .86, 1.76, -.1, -.06, f["navy"], .11, .012),
                     slab("speaker", .2, .035, -.108, -.09, f["dark"], .017, .004, z=.79)]
            for i in range(6):  # the six digits
                digit = ball("digit", .05, ((i % 3 - 1) * .22, -.105, .11 - .22 * (i // 3)), glow)
                digit.scale.y = .5
                parts.append(digit)
            turn = bpy.data.objects.new("turn", None)
            bpy.context.scene.collection.objects.link(turn)
            for p in parts:
                p.parent = turn
            turn.location = (side * 1.17, 0, 0)
            turn.rotation_euler = (math.radians(-3), 0, math.radians(side * 13))
        # From the side of one phone to the side of the other.
        half, foot, rise = .7, -.3, .62
        arch = [(x, -.02, foot + rise * (1 - (x / half) ** 2)) for x in (half * (i / 30 - 1) for i in range(61))]
        tube("arch", arch, .034, glow)
        slab("deck", 2 * half, .07, -.11, .11, f["polished"], .03, .012, z=foot)
        for x, y, z in arch[10:-10:10]:
            tube("hanger", [(x, y, foot), (x, y, z)], .011, f["polished"])
        shoot("bridge_lit" if lit else "bridge")


for n in NAMES:
    globals()[n]()
