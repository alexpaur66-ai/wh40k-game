"""Building blocks for the stronghold town models (decision 0019).

Runs inside Blender's Python (the `bpy` module, `pip install bpy==5.3.0`). A `Kit`
gathers geometry for one model in local coordinates, with a material slot for every
face, and turns it into one Blender object with a bevel so edges catch the light.

Units are metres, more or less: a door is 2 high, a Space Marine would be 2.5.
Z is up, the model's front faces -Y (towards the camera).
"""

import math

import bpy  # noqa: I001  (bpy first: it makes bmesh importable)
import bmesh
from mathutils import Matrix, Vector


# --- Materials -------------------------------------------------------------------

class Palette:
    """The materials of one faction's town, made once and shared by all its models.

    Every material fades into the fog colour with distance from the camera, so far
    hills and spires melt into the painted sky behind them.
    """

    def __init__(self, fog: tuple, fog_start: float, fog_end: float):
        self.fog = fog
        self.fog_start = fog_start
        self.fog_end = fog_end
        self.mats = {}

    def get(self, name: str):
        return self.mats[name]

    # Each maker returns the material and registers it under `name`.
    def masonry(self, name, base, dark, brick=(0.5, 0.25), mortar=0.035, rough=0.85, bump=0.2, ao=0.8):
        """Cut stone: bricks on walls, plain noise on flat tops."""
        m, nt, out_sh = self._start(name)
        coord = _wall_coord(nt)
        b = nt.nodes.new("ShaderNodeTexBrick")
        b.inputs["Scale"].default_value = 1.0
        b.inputs["Mortar Size"].default_value = mortar
        b.inputs["Brick Width"].default_value = brick[0]
        b.inputs["Row Height"].default_value = brick[1]
        b.offset = 0.5
        b.inputs["Color1"].default_value = (*base, 1)
        b.inputs["Color2"].default_value = (*_mix(base, dark, 0.22), 1)
        b.inputs["Mortar"].default_value = (*_mix(base, dark, 0.62), 1)
        nt.links.new(coord, b.inputs["Vector"])
        # Weathering: broad stains and fine grit over the blocks.
        n = nt.nodes.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = 0.9
        n.inputs["Detail"].default_value = 9
        n.inputs["Roughness"].default_value = 0.62
        tcn = nt.nodes.new("ShaderNodeTexCoord")
        nt.links.new(tcn.outputs["Object"], n.inputs["Vector"])
        st = nt.nodes.new("ShaderNodeMapRange")
        st.inputs["From Min"].default_value = 0.3
        st.inputs["From Max"].default_value = 0.75
        st.inputs["To Min"].default_value = 0.62
        st.inputs["To Max"].default_value = 1.12
        nt.links.new(n.outputs["Fac"], st.inputs["Value"])
        stc = nt.nodes.new("ShaderNodeCombineColor")
        for i in range(3):
            nt.links.new(st.outputs["Result"], stc.inputs[i])
        wm = nt.nodes.new("ShaderNodeMix")
        wm.data_type = "RGBA"
        wm.blend_type = "MULTIPLY"
        wm.inputs["Factor"].default_value = 1.0
        nt.links.new(b.outputs["Color"], wm.inputs["A"])
        nt.links.new(stc.outputs["Color"], wm.inputs["B"])
        col = _grime(nt, wm.outputs["Result"], dark, ao)
        bsdf = out_sh
        nt.links.new(col, bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = rough
        bm = nt.nodes.new("ShaderNodeBump")
        bm.inputs["Strength"].default_value = bump
        nt.links.new(b.outputs["Fac"], bm.inputs["Height"])
        nt.links.new(bm.outputs["Normal"], bsdf.inputs["Normal"])
        return m

    def tiles(self, name, base, dark, rough=0.7):
        """Roof slates: small offset rows."""
        return self.masonry(name, base, dark, brick=(0.4, 0.2), mortar=0.025, rough=rough, bump=0.5, ao=0.9)

    def flags(self, name, base, dark, scale=1.5, rough=0.9):
        """Worn flagstones and cobbles for yards and roads (cells of a Voronoi pattern)."""
        m, nt, bsdf = self._start(name)
        tc = nt.nodes.new("ShaderNodeTexCoord")
        v = nt.nodes.new("ShaderNodeTexVoronoi")
        v.feature = "DISTANCE_TO_EDGE"
        v.inputs["Scale"].default_value = scale
        nt.links.new(tc.outputs["Object"], v.inputs["Vector"])
        v2 = nt.nodes.new("ShaderNodeTexVoronoi")
        v2.inputs["Scale"].default_value = scale
        nt.links.new(tc.outputs["Object"], v2.inputs["Vector"])
        edge = nt.nodes.new("ShaderNodeMapRange")
        edge.inputs["From Min"].default_value = 0.0
        edge.inputs["From Max"].default_value = 0.06
        nt.links.new(v.outputs["Distance"], edge.inputs["Value"])
        cell = nt.nodes.new("ShaderNodeValToRGB")
        cell.color_ramp.elements[0].color = (*_mix(base, dark, 0.15), 1)
        cell.color_ramp.elements[1].color = (*base, 1)
        nt.links.new(v2.outputs["Color"], cell.inputs["Fac"])
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.inputs["B"].default_value = (*dark, 1)
        nt.links.new(edge.outputs["Result"], mix.inputs["Factor"])
        # Factor 0 = edge (dark), 1 = inside the stone.
        nt.links.new(cell.outputs["Color"], mix.inputs["B"])
        mix.inputs["A"].default_value = (*dark, 1)
        nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = rough
        bm = nt.nodes.new("ShaderNodeBump")
        bm.inputs["Strength"].default_value = 0.3
        nt.links.new(edge.outputs["Result"], bm.inputs["Height"])
        nt.links.new(bm.outputs["Normal"], bsdf.inputs["Normal"])
        return m

    def earth(self, name, base, dark, patch, rough=0.95):
        """Open ground: fine grit, and large darker or paler patches across it."""
        m, nt, bsdf = self._start(name)
        tc = nt.nodes.new("ShaderNodeTexCoord")
        fine = nt.nodes.new("ShaderNodeTexNoise")
        fine.inputs["Scale"].default_value = 1.4
        fine.inputs["Detail"].default_value = 10
        fine.inputs["Roughness"].default_value = 0.65
        nt.links.new(tc.outputs["Object"], fine.inputs["Vector"])
        big = nt.nodes.new("ShaderNodeTexNoise")
        big.inputs["Scale"].default_value = 0.035
        big.inputs["Detail"].default_value = 4
        nt.links.new(tc.outputs["Object"], big.inputs["Vector"])
        r1 = nt.nodes.new("ShaderNodeValToRGB")
        r1.color_ramp.elements[0].position = 0.3
        r1.color_ramp.elements[0].color = (*dark, 1)
        r1.color_ramp.elements[1].position = 0.75
        r1.color_ramp.elements[1].color = (*base, 1)
        nt.links.new(fine.outputs["Fac"], r1.inputs["Fac"])
        r2 = nt.nodes.new("ShaderNodeMapRange")
        r2.inputs["From Min"].default_value = 0.42
        r2.inputs["From Max"].default_value = 0.62
        nt.links.new(big.outputs["Fac"], r2.inputs["Value"])
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        nt.links.new(r2.outputs["Result"], mix.inputs["Factor"])
        nt.links.new(r1.outputs["Color"], mix.inputs["A"])
        mix.inputs["B"].default_value = (*patch, 1)
        nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = rough
        bm = nt.nodes.new("ShaderNodeBump")
        bm.inputs["Strength"].default_value = 0.35
        nt.links.new(fine.outputs["Fac"], bm.inputs["Height"])
        nt.links.new(bm.outputs["Normal"], bsdf.inputs["Normal"])
        return m

    def rough(self, name, base, dark, scale=3.0, rough=0.95, bump=0.6, ao=0.7):
        """Rock, earth, rust: two-tone noise with bump."""
        m, nt, bsdf = self._start(name)
        tc = nt.nodes.new("ShaderNodeTexCoord")
        n = nt.nodes.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = 8
        n.inputs["Roughness"].default_value = 0.6
        nt.links.new(tc.outputs["Object"], n.inputs["Vector"])
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].position = 0.35
        ramp.color_ramp.elements[0].color = (*dark, 1)
        ramp.color_ramp.elements[1].position = 0.7
        ramp.color_ramp.elements[1].color = (*base, 1)
        nt.links.new(n.outputs["Fac"], ramp.inputs["Fac"])
        col = _grime(nt, ramp.outputs["Color"], dark, ao)
        nt.links.new(col, bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = rough
        bm = nt.nodes.new("ShaderNodeBump")
        bm.inputs["Strength"].default_value = bump
        nt.links.new(n.outputs["Fac"], bm.inputs["Height"])
        nt.links.new(bm.outputs["Normal"], bsdf.inputs["Normal"])
        return m

    def metal(self, name, base, rough=0.35, worn=0.4):
        """Brass, gold, gunmetal: metallic with patchy wear."""
        m, nt, bsdf = self._start(name)
        tc = nt.nodes.new("ShaderNodeTexCoord")
        n = nt.nodes.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = 6
        n.inputs["Detail"].default_value = 6
        nt.links.new(tc.outputs["Object"], n.inputs["Vector"])
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].color = (*_mix(base, (0.02, 0.015, 0.01), worn), 1)
        ramp.color_ramp.elements[1].color = (*base, 1)
        nt.links.new(n.outputs["Fac"], ramp.inputs["Fac"])
        col = _grime(nt, ramp.outputs["Color"], (0.02, 0.015, 0.01), 0.8)
        nt.links.new(col, bsdf.inputs["Base Color"])
        bsdf.inputs["Metallic"].default_value = 1.0
        bsdf.inputs["Roughness"].default_value = rough
        return m

    def paint(self, name, base, rough=0.6, worn=0.25, metallic=0.3):
        """Painted armour plate or cloth: flat colour with a little wear."""
        m, nt, bsdf = self._start(name)
        tc = nt.nodes.new("ShaderNodeTexCoord")
        n = nt.nodes.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = 4
        nt.links.new(tc.outputs["Object"], n.inputs["Vector"])
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].color = (*_mix(base, (0.03, 0.02, 0.015), worn), 1)
        ramp.color_ramp.elements[1].color = (*base, 1)
        nt.links.new(n.outputs["Fac"], ramp.inputs["Fac"])
        col = _grime(nt, ramp.outputs["Color"], (0.03, 0.02, 0.015), 0.6)
        nt.links.new(col, bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metallic
        return m

    def stripes(self, name, a, b, width=0.5, rough=0.6):
        """Hazard stripes (Ork yellow and black)."""
        m, nt, bsdf = self._start(name)
        tc = nt.nodes.new("ShaderNodeTexCoord")
        w = nt.nodes.new("ShaderNodeTexWave")
        w.wave_type = "BANDS"
        w.bands_direction = "DIAGONAL"
        w.inputs["Scale"].default_value = 1.0 / width
        w.inputs["Distortion"].default_value = 0.0
        nt.links.new(tc.outputs["Object"], w.inputs["Vector"])
        mr = nt.nodes.new("ShaderNodeMath")
        mr.operation = "GREATER_THAN"
        mr.inputs[1].default_value = 0.5
        nt.links.new(w.outputs["Fac"], mr.inputs[0])
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.inputs["A"].default_value = (*a, 1)
        mix.inputs["B"].default_value = (*b, 1)
        nt.links.new(mr.outputs["Value"], mix.inputs["Factor"])
        col = _grime(nt, mix.outputs["Result"], (0.05, 0.03, 0.01), 0.9)
        nt.links.new(col, bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = 0.4
        return m

    def glow(self, name, color, strength=8.0):
        """Lit windows, fire, warp light."""
        m, nt, bsdf = self._start(name)
        bsdf.inputs["Base Color"].default_value = (*color, 1)
        bsdf.inputs["Emission Color"].default_value = (*color, 1)
        bsdf.inputs["Emission Strength"].default_value = strength
        return m

    def dark(self, name, color=(0.012, 0.01, 0.009)):
        """Doorways, pits, shadowed openings."""
        m, nt, bsdf = self._start(name)
        bsdf.inputs["Base Color"].default_value = (*color, 1)
        bsdf.inputs["Roughness"].default_value = 1.0
        return m

    def _start(self, name):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        nt = m.node_tree
        for n in list(nt.nodes):
            nt.nodes.remove(n)
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        # Fog: mix towards a flat emission of the fog colour with camera distance.
        cam = nt.nodes.new("ShaderNodeCameraData")
        mr = nt.nodes.new("ShaderNodeMapRange")
        mr.inputs["From Min"].default_value = self.fog_start
        mr.inputs["From Max"].default_value = self.fog_end
        mr.clamp = True
        nt.links.new(cam.outputs["View Distance"], mr.inputs["Value"])
        pw = nt.nodes.new("ShaderNodeMath")
        pw.operation = "POWER"
        pw.inputs[1].default_value = 1.4
        nt.links.new(mr.outputs["Result"], pw.inputs[0])
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = (*self.fog, 1)
        em.inputs["Strength"].default_value = 1.0
        mix = nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(pw.outputs["Value"], mix.inputs["Fac"])
        nt.links.new(bsdf.outputs["BSDF"], mix.inputs[1])
        nt.links.new(em.outputs["Emission"], mix.inputs[2])
        nt.links.new(mix.outputs["Shader"], out.inputs["Surface"])
        self.mats[name] = m
        return m, nt, bsdf


def _mix(a, b, t):
    return tuple(a[i] * (1 - t) + b[i] * t for i in range(3))


def _wall_coord(nt):
    """Object coordinates turned so bricks lie flat on any wall: (x, z) on walls that
    face Y, (y, z) on walls that face X, (x, y) on tops."""
    tc = nt.nodes.new("ShaderNodeTexCoord")
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    sep_p = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sep_p.inputs["Vector"])
    # Normal in object space is close enough for boxy buildings rotated about Z.
    vt = nt.nodes.new("ShaderNodeVectorTransform")
    vt.vector_type = "NORMAL"
    vt.convert_from = "WORLD"
    vt.convert_to = "OBJECT"
    nt.links.new(geo.outputs["Normal"], vt.inputs["Vector"])
    sep_n = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(vt.outputs["Vector"], sep_n.inputs["Vector"])
    ax = nt.nodes.new("ShaderNodeMath")
    ax.operation = "ABSOLUTE"
    nt.links.new(sep_n.outputs["X"], ax.inputs[0])
    ay = nt.nodes.new("ShaderNodeMath")
    ay.operation = "ABSOLUTE"
    nt.links.new(sep_n.outputs["Y"], ay.inputs[0])
    az = nt.nodes.new("ShaderNodeMath")
    az.operation = "ABSOLUTE"
    nt.links.new(sep_n.outputs["Z"], az.inputs[0])
    # Wall facing X?  |nx| > |ny|
    gx = nt.nodes.new("ShaderNodeMath")
    gx.operation = "GREATER_THAN"
    nt.links.new(ax.outputs["Value"], gx.inputs[0])
    nt.links.new(ay.outputs["Value"], gx.inputs[1])
    # Top?  |nz| > 0.7
    gz = nt.nodes.new("ShaderNodeMath")
    gz.operation = "GREATER_THAN"
    gz.inputs[1].default_value = 0.7
    nt.links.new(az.outputs["Value"], gz.inputs[0])
    vy = nt.nodes.new("ShaderNodeCombineXYZ")  # wall facing Y: (x, z)
    nt.links.new(sep_p.outputs["X"], vy.inputs["X"])
    nt.links.new(sep_p.outputs["Z"], vy.inputs["Y"])
    vx = nt.nodes.new("ShaderNodeCombineXYZ")  # wall facing X: (y, z)
    nt.links.new(sep_p.outputs["Y"], vx.inputs["X"])
    nt.links.new(sep_p.outputs["Z"], vx.inputs["Y"])
    vz = nt.nodes.new("ShaderNodeCombineXYZ")  # top: (x, y)
    nt.links.new(sep_p.outputs["X"], vz.inputs["X"])
    nt.links.new(sep_p.outputs["Y"], vz.inputs["Y"])
    m1 = nt.nodes.new("ShaderNodeMix")
    m1.data_type = "VECTOR"
    nt.links.new(gx.outputs["Value"], m1.inputs["Factor"])
    nt.links.new(vy.outputs["Vector"], m1.inputs["A"])
    nt.links.new(vx.outputs["Vector"], m1.inputs["B"])
    m2 = nt.nodes.new("ShaderNodeMix")
    m2.data_type = "VECTOR"
    nt.links.new(gz.outputs["Value"], m2.inputs["Factor"])
    nt.links.new(m1.outputs["Result"], m2.inputs["A"])
    nt.links.new(vz.outputs["Vector"], m2.inputs["B"])
    return m2.outputs["Result"]


def _grime(nt, color_socket, dark, amount):
    """Darken corners and creases (ambient occlusion) and add soot towards the ground."""
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = 1.2
    ao.samples = 8
    ramp = nt.nodes.new("ShaderNodeMapRange")
    ramp.inputs["From Min"].default_value = 0.0
    ramp.inputs["From Max"].default_value = 1.0
    ramp.inputs["To Min"].default_value = 1.0 - amount
    ramp.inputs["To Max"].default_value = 1.0
    nt.links.new(ao.outputs["AO"], ramp.inputs["Value"])
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    nt.links.new(color_socket, mix.inputs["A"])
    comb = nt.nodes.new("ShaderNodeCombineColor")
    nt.links.new(ramp.outputs["Result"], comb.inputs[0])
    nt.links.new(ramp.outputs["Result"], comb.inputs[1])
    nt.links.new(ramp.outputs["Result"], comb.inputs[2])
    nt.links.new(comb.outputs["Color"], mix.inputs["B"])
    return mix.outputs["Result"]


# --- Geometry --------------------------------------------------------------------

class Kit:
    """Geometry for one model. Every call takes local coordinates and a material name;
    `rot` turns the piece about Z (degrees) around its own centre."""

    def __init__(self, palette: Palette):
        self.pal = palette
        self.bm = bmesh.new()
        self.slots = []  # material names, index = slot
        self.fires = []  # local points where a fire burns (brazier, torch)
        self.smokes = []  # local points where smoke rises (chimneys)
        self.glows = []  # local points of a pulsing glow (warp, plasma)
        self.sparks = []  # local points where sparks fly (forges)

    # Slots ------------------------------------------------------------------
    def _slot(self, mat: str) -> int:
        if mat not in self.slots:
            self.slots.append(mat)
        return self.slots.index(mat)

    def _finish(self, verts, faces, mat, m: Matrix):
        bm = self.bm
        vs = [bm.verts.new(m @ Vector(v)) for v in verts]
        idx = self._slot(mat)
        for f in faces:
            try:
                face = bm.faces.new([vs[i] for i in f])
            except ValueError:
                continue
            face.material_index = idx
            face.smooth = False

    @staticmethod
    def _mat(pos, rot=0.0, tilt=(0.0, 0.0)):
        m = Matrix.Translation(Vector(pos))
        if rot:
            m = m @ Matrix.Rotation(math.radians(rot), 4, "Z")
        if tilt[0]:
            m = m @ Matrix.Rotation(math.radians(tilt[0]), 4, "X")
        if tilt[1]:
            m = m @ Matrix.Rotation(math.radians(tilt[1]), 4, "Y")
        return m

    # Primitives ---------------------------------------------------------------
    def box(self, pos, size, mat, rot=0.0, tilt=(0.0, 0.0)):
        """Box with its base centre at pos (x, y, z0); size (w, d, h)."""
        w, d, h = size[0] / 2, size[1] / 2, size[2]
        v = [(-w, -d, 0), (w, -d, 0), (w, d, 0), (-w, d, 0), (-w, -d, h), (w, -d, h), (w, d, h), (-w, d, h)]
        f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        self._finish(v, f, mat, self._mat(pos, rot, tilt))

    def frustum(self, pos, r0, r1, h, mat, n=12, rot=0.0, cap=True, tilt=(0.0, 0.0)):
        """Cylinder or cone (r1 = 0) standing on pos."""
        v, f = [], []
        off = math.pi / n if n <= 8 else 0.0
        for i in range(n):
            a = 2 * math.pi * i / n + off
            v.append((r0 * math.cos(a), r0 * math.sin(a), 0))
        top_pt = r1 <= 1e-4
        if top_pt:
            v.append((0, 0, h))
            for i in range(n):
                f.append((i, (i + 1) % n, n))
        else:
            for i in range(n):
                a = 2 * math.pi * i / n + off
                v.append((r1 * math.cos(a), r1 * math.sin(a), h))
            for i in range(n):
                j = (i + 1) % n
                f.append((i, j, n + j, n + i))
            if cap:
                f.append(tuple(range(2 * n - 1, n - 1, -1)))
                f[-1] = tuple(reversed(f[-1]))
        f.append(tuple(range(n - 1, -1, -1)))
        self._finish(v, f, mat, self._mat(pos, rot, tilt))

    def cyl(self, pos, r, h, mat, n=12, rot=0.0, tilt=(0.0, 0.0)):
        self.frustum(pos, r, r, h, mat, n, rot, tilt=tilt)

    def cone(self, pos, r, h, mat, n=8, rot=0.0, tilt=(0.0, 0.0)):
        self.frustum(pos, r, 0.0, h, mat, n, rot, tilt=tilt)

    def pyramid(self, pos, w, d, h, mat, rot=0.0):
        """Four-sided roof on a w x d base."""
        a, b = w / 2, d / 2
        v = [(-a, -b, 0), (a, -b, 0), (a, b, 0), (-a, b, 0), (0, 0, h)]
        f = [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (3, 2, 1, 0)]
        self._finish(v, f, mat, self._mat(pos, rot))

    def gable(self, pos, w, d, h, mat, rot=0.0, overhang=0.3):
        """Pitched roof: ridge along X, w long, d deep, h high."""
        a, b = w / 2 + overhang, d / 2 + overhang
        v = [(-a, -b, 0), (a, -b, 0), (a, b, 0), (-a, b, 0), (-a, 0, h), (a, 0, h)]
        f = [(0, 1, 5, 4), (2, 3, 4, 5), (0, 4, 3), (1, 2, 5), (3, 2, 1, 0)]
        self._finish(v, f, mat, self._mat(pos, rot))

    def prism(self, pos, outline, depth, mat, rot=0.0):
        """A flat shape in the XZ plane (outline of (x, z) points, counter-clockwise),
        given depth along Y, centred on pos's Y."""
        n = len(outline)
        d = depth / 2
        v = [(x, -d, z) for x, z in outline] + [(x, d, z) for x, z in outline]
        f = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
        for i in range(n):
            j = (i + 1) % n
            f.append((i, n + i, n + j, j))
        self._finish(v, f, mat, self._mat(pos, rot))

    def sphere(self, pos, r, mat, rings=8, segs=12, half=False, squash=1.0):
        v, f = [], []
        r_end = rings // 2 if half else rings
        for i in range(r_end + 1):
            th = math.pi * i / rings
            for j in range(segs):
                ph = 2 * math.pi * j / segs
                v.append((r * math.sin(th) * math.cos(ph), r * math.sin(th) * math.sin(ph), r * squash * math.cos(th)))
        for i in range(r_end):
            for j in range(segs):
                a = i * segs + j
                b = i * segs + (j + 1) % segs
                f.append((a + segs, b + segs, b, a))
        if half:
            f.append(tuple(r_end * segs + j for j in range(segs)))
        self._finish(v, f, mat, self._mat(pos))

    def dome(self, pos, r, mat, segs=16, squash=1.0):
        self.sphere(pos, r, mat, rings=10, segs=segs, half=True, squash=squash)

    def torus(self, pos, R, r, mat, n=16, m=6, rot=0.0, tilt=(0.0, 0.0)):
        v, f = [], []
        for i in range(n):
            a = 2 * math.pi * i / n
            for j in range(m):
                b = 2 * math.pi * j / m
                v.append(((R + r * math.cos(b)) * math.cos(a), (R + r * math.cos(b)) * math.sin(a), r * math.sin(b)))
        for i in range(n):
            for j in range(m):
                a = i * m + j
                b = ((i + 1) % n) * m + j
                c = ((i + 1) % n) * m + (j + 1) % m
                d = i * m + (j + 1) % m
                f.append((a, b, c, d))
        self._finish(v, f, mat, self._mat(pos, rot, tilt))

    # Pieces -------------------------------------------------------------------
    @staticmethod
    def _out(pos, rot, dist):
        """pos moved `dist` out of a wall that faces local -Y turned by rot."""
        r = math.radians(rot)
        return (pos[0] + math.sin(r) * dist, pos[1] - math.cos(r) * dist, pos[2])

    def lancet(self, pos, w, h, mat, depth=0.14, rot=0.0, frame=None):
        """Pointed gothic window or door on a wall (pos = bottom centre on the wall's face;
        rot 0 = the wall faces -Y, 90 = +X, -90 = -X). frame: material for a surround."""
        if frame:
            self.prism(self._out((pos[0], pos[1], pos[2] - 0.12), rot, 0.02), _lancet_outline(w + 0.34, h + 0.3), depth + 0.04, frame, rot)
        self.prism(self._out(pos, rot, 0.06), _lancet_outline(w, h), depth, mat, rot)

    def arch(self, pos, w, h, mat, depth=0.14, rot=0.0, frame=None):
        """Round-topped window or door (Marines, Chaos)."""
        if frame:
            self.prism(self._out((pos[0], pos[1], pos[2] - 0.12), rot, 0.02), _round_outline(w + 0.34, h + 0.25), depth + 0.04, frame, rot)
        self.prism(self._out(pos, rot, 0.06), _round_outline(w, h), depth, mat, rot)

    def slit(self, pos, w, h, mat, depth=0.14, rot=0.0):
        """Square window or gun slit."""
        self.prism(self._out(pos, rot, 0.06), [(-w / 2, 0), (w / 2, 0), (w / 2, h), (-w / 2, h)], depth, mat, rot)

    def disc(self, pos, r, mat, depth=0.14, rot=0.0, n=16):
        """Round window, gear or emblem on a wall."""
        out = [(r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n)) for i in range(n)]
        self.prism(self._out(pos, rot, 0.06), out, depth, mat, rot)

    def crenels(self, pos, w, d, mat, size=0.5, gap=0.5, h=0.6, rot=0.0):
        """Battlements round the top of a w x d block."""
        m = self._mat(pos, rot)
        step = size + gap
        pts = []
        nx = max(1, int(w / step))
        ny = max(1, int(d / step))
        for i in range(nx + 1):
            x = -w / 2 + w * i / nx
            pts += [(x, -d / 2), (x, d / 2)]
        for i in range(1, ny):
            y = -d / 2 + d * i / ny
            pts += [(-w / 2, y), (w / 2, y)]
        for x, y in pts:
            p = m @ Vector((x, y, 0))
            self.box((p.x, p.y, p.z), (size, size, h), mat, rot)

    def ring_crenels(self, pos, r, mat, n=10, size=0.45, h=0.55):
        for i in range(n):
            a = 2 * math.pi * i / n
            self.box((pos[0] + r * math.cos(a), pos[1] + r * math.sin(a), pos[2]), (size, size, h), mat, math.degrees(a))

    def buttress(self, pos, h, depth, mat, w=0.5, rot=0.0):
        """Wedge leaning on a wall facing -Y; pos = foot at the wall."""
        prof = [(0, 0), (depth, 0), (0.15, h), (0, h)]
        m = self._mat(pos, rot)
        v = [(-w / 2, -y, z) for y, z in prof] + [(w / 2, -y, z) for y, z in prof]
        f = [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
        self._finish(v, f, mat, m)

    def banner(self, pos, w, h, mat, pole=None, rot=0.0, tail=True):
        """Hanging banner from a crossbar; pos = top centre."""
        x0, y0, z0 = pos
        out = [(-w / 2, -h), (w / 2, -h), (w / 2, 0), (-w / 2, 0)]
        if tail:
            out = [(-w / 2, -h * 0.85), (0, -h), (w / 2, -h * 0.85), (w / 2, 0), (-w / 2, 0)]
        self.prism((x0, y0, z0), out, 0.05, mat, rot)
        if pole:
            m = self._mat((x0, y0, z0), rot)
            p = m @ Vector((0, 0, 0.05))
            self.box((p.x, p.y, p.z), (w + 0.4, 0.12, 0.12), pole, rot)

    def flag(self, pos, h, mat, pole, rot=0.0, w=1.6, fh=1.0):
        """A pole with a pennant at the top."""
        self.cyl(pos, 0.07, h, pole, n=6)
        x, y, z = pos
        out = [(0, 0), (w, -fh * 0.35), (w * 0.7, -fh * 0.5), (w, -fh * 0.7), (0, -fh)]
        self.prism((x, y, z + h), out, 0.04, mat, rot)

    def skull(self, pos, s, mat):
        """A crude skull: cranium and jaw."""
        x, y, z = pos
        self.sphere((x, y, z + s * 0.6), s * 0.5, mat, rings=6, segs=8)
        self.box((x, y - s * 0.05, z), (s * 0.6, s * 0.6, s * 0.45), mat)

    def spike_ring(self, pos, r, n, h, mat, rad=0.18, tilt_out=20.0):
        for i in range(n):
            a = 360.0 * i / n
            ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
            self.cone((pos[0] + r * ca, pos[1] + r * sa, pos[2]), rad, h, mat, n=5, rot=a, tilt=(0.0, tilt_out))

    def star8(self, pos, r, mat, t=0.18, rot=0.0):
        """Eight-pointed star of Chaos, upright, facing -Y."""
        for i in range(8):
            a = 45 * i
            self.prism_arrow(pos, r, t, mat, a, rot)
        self.cyl_y(pos, r * 0.28, t * 1.5, mat)

    def prism_arrow(self, pos, r, t, mat, angle, rot=0.0):
        """One arm of the star: a thin bar with an arrow head, in the XZ plane."""
        ca, sa = math.cos(math.radians(angle)), math.sin(math.radians(angle))
        hw = r * 0.07
        pts = [(0, -hw), (r * 0.72, -hw), (r * 0.72, -hw * 2.6), (r, 0), (r * 0.72, hw * 2.6), (r * 0.72, hw), (0, hw)]
        out = [(x * ca - z * sa, x * sa + z * ca) for x, z in pts]
        self.prism(pos, out, t, mat, rot)

    def cyl_y(self, pos, r, depth, mat, n=12):
        """Disc facing -Y (a round window, a gear, a tyre face)."""
        out = [(r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n)) for i in range(n)]
        self.prism(pos, out, depth, mat)

    # Marks for the game -------------------------------------------------------
    def fire(self, pos):
        self.fires.append(tuple(pos))

    def smoke(self, pos):
        self.smokes.append(tuple(pos))

    def glow_at(self, pos):
        self.glows.append(tuple(pos))

    def spark(self, pos):
        self.sparks.append(tuple(pos))

    # Output -------------------------------------------------------------------
    def build(self, name: str, location=(0, 0, 0), rot=0.0, bevel=0.05, scale=1.0):
        mesh = bpy.data.meshes.new(name)
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=0.0005)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for s in self.slots:
            mesh.materials.append(self.pal.get(s))
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.location = location
        obj.rotation_euler = (0, 0, math.radians(rot))
        obj.scale = (scale, scale, scale)
        if bevel > 0:
            bv = obj.modifiers.new("bevel", "BEVEL")
            bv.width = bevel
            bv.segments = 2
            bv.limit_method = "ANGLE"
            bv.angle_limit = math.radians(35)
            bv.harden_normals = False
        mw = Matrix.Translation(Vector(location)) @ Matrix.Rotation(math.radians(rot), 4, "Z") @ Matrix.Scale(scale, 4)
        obj["fires"] = [list(mw @ Vector(p)) for p in self.fires]
        obj["smokes"] = [list(mw @ Vector(p)) for p in self.smokes]
        obj["glows"] = [list(mw @ Vector(p)) for p in self.glows]
        obj["sparks"] = [list(mw @ Vector(p)) for p in self.sparks]
        return obj


def _lancet_outline(w, h, n=6):
    """Counter-clockwise (x, z) outline of a pointed arch, base at z = 0."""
    a = w / 2
    spring = max(0.0, h - w * 0.9)
    pts = [(-a, 0), (a, 0), (a, spring)]
    # Two arcs centred on the opposite jamb meet at the apex.
    R = w
    for i in range(1, n + 1):
        t = i / n * math.radians(60)
        pts.append((-a + R * math.cos(t), spring + R * math.sin(t)))
    for i in range(n - 1, 0, -1):
        t = i / n * math.radians(60)
        pts.append((a - R * math.cos(t), spring + R * math.sin(t)))
    pts.append((-a, spring))
    return pts


def _round_outline(w, h, n=8):
    a = w / 2
    spring = max(0.0, h - a)
    pts = [(-a, 0), (a, 0), (a, spring)]
    for i in range(1, n):
        t = math.pi * i / n
        pts.append((a * math.cos(t), spring + a * math.sin(t)))
    pts.append((-a, spring))
    return pts
