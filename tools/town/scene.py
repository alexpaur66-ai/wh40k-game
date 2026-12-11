"""The stage every faction's town is rendered on: camera, sun, ground, far hills.

Runs inside Blender's Python. The camera is the same for all four factions, so a plot
lands on the same spot of the screen in every town (decision 0019).
"""

import math
import random

import bpy  # noqa: I001  (bpy first: it makes bmesh importable)
import bmesh
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

# Render size. The game's screen is 1600 x 900; pictures are made 1.2 times larger so
# they stay sharp on a 1920 x 1080 monitor.
W, H = 1920, 1080
SCALE = W / 1600.0

CAM_POS = (0.0, 0.0, 24.0)
CAM_PITCH = 12.5  # degrees below level
CAM_LENS = 30.0


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 6
    sc.cycles.diffuse_bounces = 3
    sc.cycles.glossy_bounces = 2
    sc.cycles.transmission_bounces = 2
    sc.cycles.transparent_max_bounces = 4
    sc.cycles.use_adaptive_sampling = True
    sc.render.resolution_x = W
    sc.render.resolution_y = H
    sc.render.resolution_percentage = 100
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.image_settings.color_depth = "16"
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Punchy"
    sc.cycles.seed = 7
    return sc


def camera():
    sc = bpy.context.scene
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.lens = CAM_LENS
    cam.data.sensor_width = 36
    cam.data.sensor_fit = "HORIZONTAL"
    cam.data.clip_end = 2000
    cam.location = CAM_POS
    cam.rotation_euler = (math.radians(90 - CAM_PITCH), 0, 0)
    return cam


def lights(sun_dir: tuple, sun_color: tuple, sun_power: float, sky_color: tuple, sky_power: float):
    """A low sun (sun_dir = (azimuth, elevation) in degrees, azimuth 0 = from -Y) and a
    tinted sky for the shadows."""
    sc = bpy.context.scene
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sc.collection.objects.link(sun)
    az, el = sun_dir
    # A sun light shines along its local -Z. Point it from (az, el) towards the origin.
    d = Vector((math.sin(math.radians(az)) * math.cos(math.radians(el)), -math.cos(math.radians(az)) * math.cos(math.radians(el)), math.sin(math.radians(el))))
    sun.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    sun.data.energy = sun_power
    sun.data.color = sun_color
    sun.data.angle = math.radians(4)
    w = bpy.data.worlds.new("world")
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (*sky_color, 1)
    bg.inputs["Strength"].default_value = sky_power
    return sun


def rim_light(sun_dir: tuple, color: tuple, power: float):
    """A second sun from behind the town that edges roofs and towers in the faction's
    colour, so the rendered buildings stand out against the painted ground. Named "rim":
    make_town.py hides it while the ground is rendered."""
    sc = bpy.context.scene
    rim = bpy.data.objects.new("rim", bpy.data.lights.new("rim", "SUN"))
    sc.collection.objects.link(rim)
    az, el = sun_dir
    d = Vector((math.sin(math.radians(az)) * math.cos(math.radians(el)), -math.cos(math.radians(az)) * math.cos(math.radians(el)), math.sin(math.radians(el))))
    rim.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    rim.data.energy = power
    rim.data.color = color
    rim.data.angle = math.radians(6)
    rim.data.use_shadow = False  # it casts no second shadow on the ground
    return rim


def project(cam, p) -> tuple:
    """World point to game-screen pixels (1600 x 900 space)."""
    bpy.context.view_layer.update()
    v = world_to_camera_view(bpy.context.scene, cam, Vector(p))
    return (v.x * 1600.0, (1.0 - v.y) * 900.0, v.z)


def screen_rect(cam, obj, margin=(0, 0, 0, 0)) -> tuple:
    """Bounding box of an object's corners on the game screen: (x0, y0, x1, y1)."""
    xs, ys = [], []
    for c in obj.bound_box:
        p = obj.matrix_world @ Vector(c)
        x, y, _ = project(cam, p)
        xs.append(x)
        ys.append(y)
    return (min(xs) - margin[0], min(ys) - margin[1], max(xs) + margin[2], max(ys) + margin[3])


# --- Ground ------------------------------------------------------------------------

def ground(pal, flat_center=(0.0, 85.0), flat_r=62.0, size=(520, 520), res=(200, 160), hill=6.0, seed=3, mat="ground", far_mat="hills"):
    """Ground: flat where the town stands, rolling into hills and ridges beyond.
    Returns the near ground object and the far hills object."""
    rnd = random.Random(seed)
    phases = [(rnd.uniform(0, 6.28), rnd.uniform(0, 6.28), rnd.uniform(0.6, 1.4)) for _ in range(6)]

    def height(x, y):
        dx, dy = x - flat_center[0], (y - flat_center[1]) * 1.25
        d = math.sqrt(dx * dx + dy * dy)
        t = max(0.0, min(1.0, (d - flat_r) / 60.0))
        t = t * t * (3 - 2 * t)
        h = 0.0
        for i, (px, py, a) in enumerate(phases):
            f = 0.012 * (i + 1) ** 1.35
            h += a * math.sin(x * f + px) * math.cos(y * f * 0.8 + py) / (i + 1) ** 0.7
        far = max(0.0, (y - 200) / 160.0)
        small = 0.04 * math.sin(x * 0.7 + phases[0][0]) * math.sin(y * 0.6)
        return small * (1 - t) + t * hill * (1.0 + h) * (0.6 + far)

    objs = []
    for name, y0, y1, rx, m in (("ground", 20, 190, res, mat), ("far", 180, 520, (160, 70), far_mat)):
        bm = bmesh.new()
        nx, ny = rx
        x0, x1 = -size[0] / 2, size[0] / 2
        verts = []
        for j in range(ny + 1):
            row = []
            y = y0 + (y1 - y0) * j / ny
            for i in range(nx + 1):
                x = x0 + (x1 - x0) * i / nx
                row.append(bm.verts.new((x, y, height(x, y))))
            verts.append(row)
        for j in range(ny):
            for i in range(nx):
                f = bm.faces.new((verts[j][i], verts[j][i + 1], verts[j + 1][i + 1], verts[j + 1][i]))
                f.smooth = True
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        me.materials.append(pal.get(m))
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        objs.append(ob)
    return objs[0], objs[1], height


def plaza(pal, center, radius, mat, seed=1, squash=1.0):
    """A paved yard: a flat many-sided slab just above the ground."""
    bm = bmesh.new()
    n = 48
    rnd = random.Random(seed)
    vs = []
    for i in range(n):
        a = 2 * math.pi * i / n
        r = radius * (1 + rnd.uniform(-0.04, 0.04))
        vs.append(bm.verts.new((center[0] + r * math.cos(a), center[1] + r * math.sin(a) * squash, 0.16)))
    bm.faces.new(vs)
    me = bpy.data.meshes.new("plaza")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(pal.get(mat))
    ob = bpy.data.objects.new("plaza", me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def road(pal, pts, width, mat, name="road", z=0.2):
    """A flat strip along a polyline of (x, y) points."""
    bm = bmesh.new()
    left, right = [], []
    for i, p in enumerate(pts):
        a = Vector(pts[max(0, i - 1)])
        b = Vector(pts[min(len(pts) - 1, i + 1)])
        d = (b - a).normalized()
        nrm = Vector((-d.y, d.x))
        left.append(bm.verts.new((p[0] + nrm.x * width / 2, p[1] + nrm.y * width / 2, z)))
        right.append(bm.verts.new((p[0] - nrm.x * width / 2, p[1] - nrm.y * width / 2, z)))
    for i in range(len(pts) - 1):
        bm.faces.new((left[i], right[i], right[i + 1], left[i + 1]))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(pal.get(mat))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


# --- Rendering -------------------------------------------------------------------------

def render(path: str, samples: int, border=None):
    """Render the visible objects to a PNG. border = (x0, y0, x1, y1) in game pixels
    renders only that part (the PNG keeps the full frame size, transparent elsewhere)."""
    sc = bpy.context.scene
    sc.cycles.samples = samples
    if border:
        x0, y0, x1, y1 = border
        sc.render.use_border = True
        sc.render.use_crop_to_border = False
        sc.render.border_min_x = max(0.0, x0 / 1600.0)
        sc.render.border_max_x = min(1.0, x1 / 1600.0)
        sc.render.border_min_y = max(0.0, 1.0 - y1 / 900.0)
        sc.render.border_max_y = min(1.0, 1.0 - y0 / 900.0)
    else:
        sc.render.use_border = False
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def only(visible: list, catchers: list = ()):
    """Show just these objects; `catchers` take shadows but are not drawn themselves."""
    keep = set(o.name for o in visible) | set(o.name for o in catchers)
    for o in bpy.context.scene.objects:
        if o.type in ("CAMERA", "LIGHT"):
            continue
        o.hide_render = o.name not in keep
        o.is_shadow_catcher = o.name in set(c.name for c in catchers)
