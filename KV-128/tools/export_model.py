"""Exports "KV-1 Tank.blend" to Source engine model sources.

Run through tools/build.ps1, or by hand:
    blender -b "KV-1 Tank.blend" -P tools/export_model.py -- <build dir> <addon dir> [model|textures]

Writes to <build dir>:   *.smd, kv128_tank.qc, kv128_cage.qc and TGA textures
Writes to <addon dir>:   lua/kv128/sh_geometry.lua (pivots and muzzles) and the spawn icon

The .blend itself is never saved.
"""

import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

arguments = sys.argv[sys.argv.index("--") + 1:]
BUILD_DIR, ADDON_DIR = arguments[:2]
STAGE = arguments[2] if len(arguments) > 2 else "all"  # the stages are independent and can run in parallel
PROJECT_DIR = os.path.dirname(bpy.data.filepath)

# Blender -> Source: 1.30 Blender units = 1 m = 39.37 Source units, front -X -> +X, ground at Z = 0.
SCALE = 39.37 / 1.30
CENTER_X = 1.5
GROUND_Z = -2.733
TO_SOURCE = (
    Matrix.Scale(SCALE, 4)
    @ Matrix.Rotation(math.pi, 4, "Z")
    @ Matrix.Translation((-CENTER_X, 0, -GROUND_Z))
)

MODEL_PATH = "kv128/kv128_tank.mdl"
CAGE_MODEL_PATH = "kv128/kv128_cage.mdl"
MATERIAL_DIR = "models/kv128"
TANK_MATERIAL = "kv128_tank"
TRACK_MATERIAL = {"L": "kv128_track_l", "R": "kv128_track_r"}

SIDES = ("L", "R")
WHEELS = range(1, 7)
WHEEL_TRAVEL = 6.0          # Source units, up and down
GUN_PITCH = (-4, 20)        # degrees, positive = up
MG42_PITCH = (-10, 30)
HULL_MG_ARC = 12
RECOIL_DISTANCE = 18.0

TRACK_LINKS = 92
LINKS_PER_TILE = 4          # links covered by one repeat of the track texture
TRACK_SAMPLE_STEP = 5       # loop vertices per exported track segment
TRACK_HALF_WIDTH = 0.45
TRACK_OUTER, TRACK_INNER = 0.052, -0.031

# Radius and height (Blender units) of the lower and upper end of the turret in the collision model.
TURRET_COLLISION = ((1.7, -0.85), (1.25, 0.93))

# (switch distance, share of triangles kept in the running gear, smallest part kept elsewhere in m)
# Armour plates are never decimated, because that tears their texture; only bolts and the like go.
# All levels together must stay below 65536 vertices, or the game cannot draw decals on the model.
LODS = ((30, 0.4, 0.15), (70, 0.12, 0.45))

COLLECTION_TO_BODY = {
    "KV-1 Hull": "hull",
    "KV-1 Side Skirts": "hull",
    "KV-1 Turret": "turret",
    "KV-1 Turret Cage": "turret",
    "KV-1 MG42": "turret",
    "KV-1 Running Gear": "gear",
}

rig = bpy.data.objects["KV1_Rig"]
depsgraph = bpy.context.evaluated_depsgraph_get()


# --- Skeleton -------------------------------------------------------------------------------------

def bone_head(name):
    """Position of a Blender bone in Source space."""
    return TO_SOURCE @ rig.matrix_world @ rig.data.bones[name].head_local


class Skeleton:
    """Game skeleton. Every bone rests with zero rotation, so all axes are the model axes."""

    def __init__(self):
        self.names, self.parents, self.heads = [], [], []

    def add(self, name, parent, head):
        self.names.append(name)
        self.parents.append(self.names.index(parent) if parent else -1)
        self.heads.append(Vector(head))

    def index(self, name):
        return self.names.index(name)

    def local(self, i):
        parent = self.parents[i]
        return self.heads[i] - (self.heads[parent] if parent >= 0 else Vector())


def build_skeleton():
    """Bones of the game model. Parents have to be added before their children."""
    s = Skeleton()
    s.add("hull", None, (0, 0, 0))
    s.add("turret", "hull", bone_head("Turret_Yaw"))
    s.add("gun", "turret", bone_head("Gun_Pitch"))
    s.add("barrel", "gun", bone_head("Barrel_Recoil"))
    s.add("mg42_yaw", "turret", bone_head("MG42_Yaw"))
    s.add("mg42_pitch", "mg42_yaw", bone_head("MG42_Pitch"))
    s.add("hullmg_yaw", "hull", bone_head("Hull_MG"))
    s.add("hullmg_pitch", "hullmg_yaw", bone_head("Hull_MG"))
    for side in SIDES:
        low = side.lower()
        for i in WHEELS:
            s.add(f"arm_{low}{i}", "hull", bone_head(f"Suspension_{side}_{i}"))
            s.add(f"wheel_{low}{i}", f"arm_{low}{i}", bone_head(f"Wheel_{side}_{i}"))
            s.add(f"track_{low}{i}", "hull", bone_head(f"Wheel_{side}_{i}"))
        for i in range(1, 4):
            s.add(f"roller_{low}{i}", "hull", bone_head(f"Roller_{side}_{i}"))
        s.add(f"idler_{low}", "hull", bone_head(f"Idler_{side}"))
        s.add(f"sprocket_{low}", "hull", bone_head(f"Sprocket_{side}"))
    return s


def game_bone(blender_bone):
    """Name of the game bone that carries parts parented to a Blender bone."""
    fixed = {
        "Hull": "hull", "Turret_Yaw": "turret", "Turret_Hatch": "turret", "Turret_Rear_MG": "turret",
        "Gun_Pitch": "gun", "Barrel_Recoil": "barrel", "MG42_Yaw": "mg42_yaw",
        "MG42_Pitch": "mg42_pitch", "Hull_MG": "hullmg_pitch",
    }
    if blender_bone in fixed:
        return fixed[blender_bone]
    kind, side, *number = blender_bone.split("_")
    kind = {"Suspension": "arm"}.get(kind, kind.lower())
    return f"{kind}_{side.lower()}{''.join(number)}"


skeleton = build_skeleton()


# --- SMD writing ----------------------------------------------------------------------------------

def smd_header():
    """Version and bone list, the same in every file of the tank."""
    lines = ["version 1", "nodes"]
    lines += [f'{i} "{n}" {p}' for i, (n, p) in enumerate(zip(skeleton.names, skeleton.parents))]
    return lines + ["end"]


def smd_pose(offsets=None, rotations=None):
    """One-frame skeleton block. Rotations are XYZ Euler angles in radians."""
    offsets, rotations = offsets or {}, rotations or {}
    lines = ["skeleton", "time 0"]
    for i, name in enumerate(skeleton.names):
        p = skeleton.local(i) + Vector(offsets.get(name, (0, 0, 0)))
        r = rotations.get(name, (0, 0, 0))
        lines.append("%d %.6f %.6f %.6f %.6f %.6f %.6f" % (i, *p, *r))
    return lines + ["end"]


def write_lines(filename, lines):
    """Writes a text file into the build directory."""
    with open(os.path.join(BUILD_DIR, filename), "w", encoding="ascii", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


def write_mesh(filename, triangles, skeleton_lines=None):
    """triangles: (material, 3 x (position, normal, (u, v), [(bone index, weight), ...]))."""
    lines = (skeleton_lines or smd_header() + smd_pose()) + ["triangles"]
    for material, corners in triangles:
        lines.append(material)
        for p, n, uv, weights in corners:
            links = " ".join(f"{b} {w:.4f}" for b, w in weights)
            lines.append("%d %.4f %.4f %.4f %.4f %.4f %.4f %.6f %.6f %d %s" % (
                weights[0][0], *p, *n, *uv, len(weights), links))
    write_lines(filename, lines + ["end"])


# --- Meshes ---------------------------------------------------------------------------------------

def small_part_vertices(mesh, matrix, min_size):
    """Indices of the vertices of all loose pieces smaller than min_size (Source units)."""
    parent = list(range(len(mesh.vertices)))

    def root(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    for edge in mesh.edges:
        a, b = edge.vertices
        parent[root(a)] = root(b)
    pieces = {}
    for i in range(len(parent)):
        pieces.setdefault(root(i), []).append(i)

    small = set()
    for indices in pieces.values():
        points = np.array([matrix @ mesh.vertices[i].co for i in indices])
        if np.linalg.norm(points.max(axis=0) - points.min(axis=0)) < min_size:
            small.update(indices)
    return small


def object_triangles(obj, ratio=1.0, min_size=0.0):
    """Triangles of a rigid part, optionally decimated or without its small pieces for a LOD."""
    modifier = None
    if ratio < 1:
        modifier = obj.modifiers.new("LOD", "DECIMATE")
        modifier.ratio = ratio
        bpy.context.view_layer.update()
    evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = evaluated.to_mesh()
    mesh.calc_loop_triangles()

    matrix = TO_SOURCE @ obj.matrix_world
    normal_matrix = matrix.to_3x3().inverted().transposed()
    flipped = matrix.determinant() < 0
    uvs = mesh.uv_layers["UVMap"].data
    weights = [(skeleton.index(game_bone(obj.parent_bone)), 1.0)]

    skipped = small_part_vertices(mesh, matrix, min_size) if min_size else ()

    result = []
    for tri in mesh.loop_triangles:
        if tri.area < 1e-9 or tri.vertices[0] in skipped:
            continue
        corners = []
        for vertex, loop in zip(tri.vertices, tri.loops):
            normal = (normal_matrix @ mesh.corner_normals[loop].vector).normalized()
            corners.append((matrix @ mesh.vertices[vertex].co, normal, tuple(uvs[loop].uv), weights))
        result.append((TANK_MATERIAL, corners[::-1] if flipped else corners))

    evaluated.to_mesh_clear()
    if modifier:
        obj.modifiers.remove(modifier)
    return result


def export_bodies():
    """Writes hull, turret and running gear, each at full detail and once per LOD."""
    parts = {}
    for obj in bpy.context.view_layer.objects:
        body = COLLECTION_TO_BODY.get(obj.users_collection[0].name) if obj.type == "MESH" else None
        if body and not obj.name.startswith("KV1_Track_"):
            parts.setdefault(body, []).append(obj)
    for body, objects in parts.items():
        for lod, (_, ratio, min_size) in enumerate(((0, 1.0, 0.0), *LODS)):
            options = dict(ratio=ratio) if body == "gear" else dict(min_size=min_size * 39.37)
            triangles = [t for o in objects for t in object_triangles(o, **options)]
            write_mesh(f"{body}_lod{lod}.smd", triangles)
            print(f"CHK mesh {body} lod{lod}: {len(triangles)} triangles")


def track_triangles(side):
    """Closed band following the track loop; its texture scrolls in game."""
    obj = bpy.data.objects[f"KV1_Track_{side}"]
    mesh, groups = obj.data, obj.vertex_groups
    count = len(mesh.vertices)
    rows = []
    for i in range(0, count, TRACK_SAMPLE_STEP):
        point = obj.matrix_world @ mesh.vertices[i].co
        tangent = (mesh.vertices[(i + 1) % count].co - mesh.vertices[i - 1].co).normalized()
        outward = Vector((-tangent.z, 0, tangent.x))
        weights = []
        for g in mesh.vertices[i].groups:
            if g.weight > 0.001:
                name = groups[g.group].name
                bone = "hull" if name == "Hull" else f"track_{side.lower()}{name[-1]}"
                weights.append((skeleton.index(bone), g.weight))
        total = sum(w for _, w in weights)
        rows.append((point, outward, [(b, w / total) for b, w in weights]))

    # The loop has to run so that "outward" really points away from its middle.
    middle = sum((r[0] for r in rows), Vector()) / len(rows)
    if sum((r[0] - middle).dot(r[1]) for r in rows) < 0:
        rows = [(p, -o, w) for p, o, w in rows]

    half = TRACK_HALF_WIDTH
    # Profile faces: (depth, y) start and end, texture U start and end, normal in (outward, y).
    faces = (
        ((TRACK_OUTER, -half), (TRACK_OUTER, half), 0.0, 0.5, (1, 0)),
        ((TRACK_INNER, half), (TRACK_INNER, -half), 0.5, 1.0, (-1, 0)),
        ((TRACK_OUTER, half), (TRACK_INNER, half), 0.47, 0.5, (0, 1)),
        ((TRACK_INNER, -half), (TRACK_OUTER, -half), 0.0, 0.03, (0, -1)),
    )
    normal_matrix = TO_SOURCE.to_3x3().inverted().transposed()
    repeats = TRACK_LINKS / LINKS_PER_TILE
    across = Vector((0, 1, 0))
    result = []
    for start, end, u0, u1, (normal_out, normal_y) in faces:
        for i, row in enumerate(rows):
            quad = []
            following = rows[(i + 1) % len(rows)]
            for (depth, y), u, (point, outward, weights), step in (
                (start, u0, row, i), (end, u1, row, i),
                (end, u1, following, i + 1), (start, u0, following, i + 1),
            ):
                position = TO_SOURCE @ (point + outward * depth + across * y)
                normal = (normal_matrix @ (outward * normal_out + across * normal_y)).normalized()
                quad.append((position, normal, (u, step / len(rows) * repeats), weights))
            facing = (quad[1][0] - quad[0][0]).cross(quad[2][0] - quad[0][0]).dot(quad[0][1])
            if facing < 0:
                quad.reverse()
            result += [(TRACK_MATERIAL[side], (quad[0], quad[1], quad[2])),
                       (TRACK_MATERIAL[side], (quad[0], quad[2], quad[3]))]
    return result


def convex_triangles(points):
    """Triangles of the convex hull of Source space points, ready for a collision mesh."""
    bm = bmesh.new()
    for p in points:
        bm.verts.new(p)
    hull = bmesh.ops.convex_hull(bm, input=bm.verts)
    bmesh.ops.delete(bm, geom=[g for g in hull["geom_interior"] if isinstance(g, bmesh.types.BMVert)],
                     context="VERTS")
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    center = sum((v.co for v in bm.verts), Vector()) / len(bm.verts)
    # Smooth normals: studiomdl joins triangles into a convex piece by shared vertices.
    triangles = [(TANK_MATERIAL, [(v.co.copy(), (v.co - center).normalized(), (0, 0), [(0, 1.0)])
                                  for v in face.verts]) for face in bm.faces]
    bm.free()
    return triangles


def export_collision():
    """Convex pieces: hull, two track units and a turret that fits at every yaw angle."""
    turret = rig.data.bones["Turret_Yaw"].head_local
    hull_profile = [(-2.87, -1.68), (-2.55, -2.2), (-1.72, -0.89), (5.48, -0.87), (5.91, -1.3),
                    (5.91, -1.5), (5.35, -2.2)]
    track_profile = [(-2.95, -1.95), (-2.95, -1.5), (-2.6, -1.13), (5.75, -1.13), (6.05, -1.5),
                     (6.05, -1.95), (5.6, -2.2), (4.7, -2.3), (-1.4, -2.3), (-2.4, -2.2)]
    pieces = [[(x, y, z) for x, z in hull_profile for y in (-1.65, 1.65)]]
    for low, high in ((-2.84, -1.68), (1.68, 2.84)):
        pieces.append([(x, y, z) for x, z in track_profile for y in (low, high)])
    ring = [(math.cos(a), math.sin(a)) for a in (math.radians(22.5 + 45 * k) for k in range(8))]
    pieces.append([(turret.x + c * r, s * r, z) for r, z in TURRET_COLLISION for c, s in ring])

    write_mesh("collision.smd", [
        t for points in pieces for t in convex_triangles(TO_SOURCE @ Vector(p) for p in points)])


def export_cage():
    """Collision-only model of the turret cage. Its origin is the turret pivot, so it can turn on its own.

    One convex piece spans the side and rear panels; the turret inside is solid anyway.
    """
    pivot = bone_head("Turret_Yaw")
    points = [TO_SOURCE @ obj.matrix_world @ v.co - pivot
              for obj in bpy.data.collections["KV-1 Turret Cage"].objects for v in obj.data.vertices]
    bottom, top = min(p.z for p in points), max(p.z for p in points)
    # Whoever stands on the roof has to stand on the tank itself, because only that carries people along.
    roof = (TO_SOURCE @ Vector((0, 0, TURRET_COLLISION[1][1]))).z - pivot.z - 1

    corners = []
    for edge, height in ((bottom, bottom), (top, min(top, roof))):
        level = [p for p in points if abs(p.z - edge) < 3]
        half_width = max(abs(p.y) for p in level)
        corners += [(x, y, height) for x in (min(p.x for p in level), max(p.x for p in level))
                    for y in (-half_width, half_width)]
    print("CHK cage", [tuple(round(c, 1) for c in p) for p in corners])

    skeleton_lines = ["version 1", "nodes", '0 "cage" -1', "end", "skeleton", "time 0", "0 0 0 0 0 0 0", "end"]
    write_mesh("cage.smd", convex_triangles(corners), skeleton_lines)
    write_lines("kv128_cage.qc", [
        f'$modelname "{CAGE_MODEL_PATH}"', f'$cdmaterials "{MATERIAL_DIR}"', '$surfaceprop "metal"',
        "$origin 0 0 0 -90", '$body "cage" "cage.smd"', '$sequence "idle" "cage.smd"',
        '$collisionmodel "cage.smd" {', "\t$mass 100", "}",
    ])


# --- Animations -----------------------------------------------------------------------------------

def up(degrees):
    """Rotation that lifts the front: Source pitches down for positive Y."""
    return (0, -math.radians(degrees), 0)


def yaw(degrees):
    """Rotation to the left."""
    return (0, 0, math.radians(degrees))


def suspension_pose(side, i, height):
    """Swings a suspension arm so that its wheel, and the track above it, moves up by `height`."""
    arm, wheel = bone_head(f"Suspension_{side}_{i}"), bone_head(f"Wheel_{side}_{i}")
    d = wheel - arm
    rest = math.asin(d.z / d.length)
    raised = math.asin(max(-1, min(1, (d.z + height) / d.length)))
    angle = (raised - rest) * (1 if d.x > 0 else -1)
    low = side.lower()
    return dict(offsets={f"track_{low}{i}": (0, 0, height)}, rotations={f"arm_{low}{i}": (0, -angle, 0)})


def spin_pose(side, degrees):
    """Turns all wheels of one side forward by an angle."""
    low = side.lower()
    turn = (0, math.radians(degrees), 0)
    names = [f"wheel_{low}{i}" for i in WHEELS] + [f"idler_{low}", f"sprocket_{low}"]
    rotations = dict.fromkeys(names, turn)
    # Return rollers are less than half the size, so they turn twice as fast.
    rotations.update({f"roller_{low}{i}": (0, math.radians(2 * degrees), 0) for i in range(1, 4)})
    return dict(rotations=rotations)


def pose_parameters():
    """name -> (min, max, loop, [pose for each evenly spaced key])."""
    full_turn = [-180, -90, 0, 90, 180]
    params = {
        "turret_yaw": (-180, 180, True, [dict(rotations={"turret": yaw(a)}) for a in full_turn]),
        "gun_pitch": (*GUN_PITCH, False, [dict(rotations={"gun": up(a)}) for a in GUN_PITCH]),
        "gun_recoil": (0, 1, False, [dict(offsets={"barrel": (-RECOIL_DISTANCE * k, 0, 0)}) for k in (0, 1)]),
        "mg42_yaw": (-180, 180, True, [dict(rotations={"mg42_yaw": yaw(a)}) for a in full_turn]),
        "mg42_pitch": (*MG42_PITCH, False, [dict(rotations={"mg42_pitch": up(a)}) for a in MG42_PITCH]),
        "hullmg_yaw": (-HULL_MG_ARC, HULL_MG_ARC, False,
                       [dict(rotations={"hullmg_yaw": yaw(a)}) for a in (-HULL_MG_ARC, HULL_MG_ARC)]),
        "hullmg_pitch": (-HULL_MG_ARC, HULL_MG_ARC, False,
                         [dict(rotations={"hullmg_pitch": up(a)}) for a in (-HULL_MG_ARC, HULL_MG_ARC)]),
    }
    for side in SIDES:
        low = side.lower()
        params[f"wheels_{low}"] = (0, 360, True, [spin_pose(side, a) for a in range(0, 361, 60)])
        for i in WHEELS:
            heights = (-WHEEL_TRAVEL, 0, WHEEL_TRAVEL)
            params[f"susp_{low}{i}"] = (-WHEEL_TRAVEL, WHEEL_TRAVEL, False,
                                        [suspension_pose(side, i, h) for h in heights])
    return params


# --- Reference points -----------------------------------------------------------------------------

def reference_points():
    """Points used by the QC attachments and by the Lua code: name -> (bone, position)."""
    points = {
        "muzzle": ("barrel", (-8.30, 0, 0.113)),
        "coax": ("gun", (-1.63, 0.355, 0.11)),
        "mg42": ("mg42_pitch", (0.19, 0.22, 1.503)),
        "hullmg": ("hullmg_pitch", (-2.30, -0.85, -1.075)),
        "headlight": ("hull", (-2.13, 0.85, -1.10)),
        "exhaust_l": ("hull", (4.68, -0.75, -0.775)),
        "exhaust_r": ("hull", (4.68, 0.75, -0.775)),
    }
    return {name: (bone, TO_SOURCE @ Vector(p)) for name, (bone, p) in points.items()}


def write_geometry_lua(points):
    """Passes pivots, muzzles and wheel positions on to the Lua code."""
    def vector(v):
        return "Vector(%.2f, %.2f, %.2f)" % tuple(v)

    lines = [
        "-- Generated by tools/export_model.py. Do not edit by hand.",
        "-- Model-space positions in Source units, with every pose parameter at rest.",
        "",
        "KV128.Geometry = {",
        "\tPivots = {",
    ]
    for name in ("turret", "gun", "mg42_yaw", "mg42_pitch", "hullmg_yaw"):
        lines.append(f"\t\t{name} = {vector(skeleton.heads[skeleton.index(name)])},")
    lines += ["\t},", "\tPoints = {"]
    lines += [f"\t\t{name} = {vector(p)}," for name, (_, p) in points.items()]
    lines += ["\t},", "\t-- Road wheel centres, front to back."]
    for side in SIDES:
        lines.append(f"\tWheels{side} = {{")
        lines += [f"\t\t{vector(bone_head(f'Wheel_{side}_{i}'))}," for i in WHEELS]
        lines.append("\t},")
    loop_length = 19.224 * SCALE
    lines += [
        "\tWheelRadius = %.2f," % (0.45 * SCALE),
        "\tWheelTravel = %.2f," % WHEEL_TRAVEL,
        "\tTrackGauge = %.2f," % (2 * 2.15 * SCALE),
        "\tTrackTileLength = %.3f," % (loop_length * LINKS_PER_TILE / TRACK_LINKS),
        "}",
    ]
    path = os.path.join(ADDON_DIR, "lua", "kv128", "sh_geometry.lua")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


# --- QC -------------------------------------------------------------------------------------------

def write_qc(params, points):
    """Writes the build script of the tank, and one SMD per key of every pose parameter."""
    bodies = ("hull", "turret", "gear")
    qc = [
        f'$modelname "{MODEL_PATH}"',
        f'$cdmaterials "{MATERIAL_DIR}"',
        '$surfaceprop "metal"',
        "$origin 0 0 0 -90 // cancels the default 90 degree turn of studiomdl",
        "",
    ]
    qc += [f'$body "{b}" "{b}_lod0.smd"' for b in bodies]
    qc += ['$body "tracks" "tracks.smd"', ""]
    for level, (distance, *_) in enumerate(LODS, 1):
        qc += [f"$lod {distance}", "{"]
        qc += [f'\treplacemodel "{b}_lod0.smd" "{b}_lod{level}.smd"' for b in bodies]
        qc += ["}"]
    qc.append("")
    for name, (bone, p) in points.items():
        local = p - skeleton.heads[skeleton.index(bone)]
        qc.append('$attachment "%s" "%s" %.3f %.3f %.3f rotate 0 0 0' % (name, bone, *local))
    qc += ["", '$animation "a_ref" "ref.smd" fps 1', '$sequence "idle" "a_ref" loop', ""]
    for name, (low, high, loop, keys) in params.items():
        qc.append(f"$poseparameter {name} {low} {high}" + (f" loop {high - low}" if loop else ""))
        animations = []
        for k, pose in enumerate(keys):
            smd = f"{name}_{k}.smd"
            write_lines(smd, smd_header() + smd_pose(**pose))
            qc.append(f'$animation "a_{name}_{k}" "{smd}" fps 1 subtract "a_ref" 0')
            animations.append(f'"a_{name}_{k}"')
        qc += [f'$sequence "{name}" {{', "\t" + " ".join(animations),
               f"\tblendwidth {len(keys)}", f"\tblend {name} {low} {high}", "\tdelta autoplay fps 1", "}"]
    qc += ["", '$collisionmodel "collision.smd" {', "\t$concave", "\t$maxconvexpieces 8",
           "\t$mass 20000", "}"]
    write_lines("ref.smd", smd_header() + smd_pose())
    write_lines("kv128_tank.qc", qc)


# --- Textures -------------------------------------------------------------------------------------

def load_pixels(path, size=None):
    """Raw pixels of an image as (height, width, 4), optionally scaled to a square size."""
    image = bpy.data.images.load(path, check_existing=False)
    image.colorspace_settings.name = "Non-Color"
    if size and image.size[0] != size:
        image.scale(size, size)
    pixels = np.empty(len(image.pixels), np.float32)
    image.pixels.foreach_get(pixels)
    pixels = pixels.reshape(image.size[1], image.size[0], 4)
    bpy.data.images.remove(image)
    return pixels


def write_tga(filename, pixels):
    """Uncompressed TGA, bottom row first, which is also Blender's row order."""
    data = (np.clip(pixels, 0, 1) * 255 + 0.5).astype(np.uint8)
    height, width, channels = data.shape
    header = bytearray(18)
    header[2] = 2
    header[12:14] = width.to_bytes(2, "little")
    header[14:16] = height.to_bytes(2, "little")
    header[16], header[17] = channels * 8, 8 if channels == 4 else 0
    order = [2, 1, 0, 3][:channels]
    with open(os.path.join(BUILD_DIR, filename), "wb") as f:
        f.write(bytes(header) + data[..., order].tobytes())


def with_gloss(normal, roughness, metallic):
    """Normal map with the phong mask in alpha: smooth metal shines, rough parts do not."""
    out = normal.copy()
    out[..., 3] = np.clip((1 - roughness[..., 0]) ** 1.5 * (0.35 + 0.65 * metallic[..., 0]) * 1.6, 0, 1)
    return out


def export_tank_textures():
    """Converts the baked atlas: colour at full size, normal and gloss at 2048."""
    folder = os.path.join(PROJECT_DIR, "baked_texture")
    write_tga("kv128_tank.tga", load_pixels(os.path.join(folder, "KV1_Color.png"))[..., :3])
    maps = [load_pixels(os.path.join(folder, f"KV1_{n}.png"), 2048)
            for n in ("Normal_DirectX", "Roughness", "Metallic")]
    write_tga("kv128_tank_normal.tga", with_gloss(*maps))


def bake_track_texture():
    """Lays links flat and bakes the outer (left half) and inner (right half) face into one tile."""
    scene = bpy.context.scene
    pitch = 19.224 / TRACK_LINKS
    length = pitch * LINKS_PER_TILE
    collection = bpy.data.collections.new("Track bake")
    scene.collection.children.link(collection)

    links = [bpy.data.objects[f"KV1_Track_Link_{i}"] for i in range(8)]
    sources = []
    for i in range(-2, LINKS_PER_TILE + 2):
        copy = bpy.data.objects.new("Link", links[i % LINKS_PER_TILE].data)
        copy.location = ((i + 0.5) * pitch, 0, 0)
        collection.objects.link(copy)
        sources.append(copy)

    half = TRACK_HALF_WIDTH
    top, bottom = 0.09, -0.14
    # U runs with +Y on the outer and against it on the inner face, like in track_triangles().
    vertices = [(0, -half, top), (length, -half, top), (length, half, top), (0, half, top),
                (0, half, bottom), (length, half, bottom), (length, -half, bottom), (0, -half, bottom)]
    uvs = [(0, 0), (0, 1), (0.5, 1), (0.5, 0), (0.5, 0), (0.5, 1), (1, 1), (1, 0)]
    mesh = bpy.data.meshes.new("Track tile")
    mesh.from_pydata(vertices, [], [(0, 1, 2, 3), (4, 5, 6, 7)])
    layer = mesh.uv_layers.new(name="UVMap")
    for i, uv in enumerate(uvs):
        layer.data[i].uv = uv
    target = bpy.data.objects.new("Track tile", mesh)
    collection.objects.link(target)
    assert mesh.polygons[0].normal.z > 0 > mesh.polygons[1].normal.z

    material = bpy.data.materials.new("Track tile")
    node = material.node_tree.nodes.new("ShaderNodeTexImage")
    material.node_tree.nodes.active = node
    mesh.materials.append(material)

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.render.bake.use_selected_to_active = True
    scene.render.bake.max_ray_distance = 0.2
    scene.render.bake.margin = 4
    scene.render.bake.use_pass_direct = scene.render.bake.use_pass_indirect = False
    for obj in bpy.context.view_layer.objects:
        obj.select_set(False)
    for obj in (*sources, target):
        obj.select_set(True)
    bpy.context.view_layer.objects.active = target
    # Only the tile and its links may cast occlusion.
    hidden = [c for c in scene.collection.children if c != collection]
    for c in hidden:
        c.hide_render = True

    def bake(kind, samples, background):
        """Bakes one channel of the links onto the tile and returns its pixels."""
        image = bpy.data.images.new(kind, 1024, 512, alpha=True)
        image.colorspace_settings.name = "sRGB" if kind == "DIFFUSE" else "Non-Color"
        image.generated_color = background
        node.image = image
        scene.cycles.samples = samples
        bpy.ops.object.bake(type=kind)
        pixels = np.empty(len(image.pixels), np.float32)
        image.pixels.foreach_get(pixels)
        return pixels.reshape(512, 1024, 4)

    # Metal has no diffuse colour, so switch metalness off for the colour bake.
    tank_nodes = bpy.data.materials["KV1_Tank"].node_tree
    shader = next(n for n in tank_nodes.nodes if n.type == "BSDF_PRINCIPLED")
    for link in list(shader.inputs["Metallic"].links):
        tank_nodes.links.remove(link)
    shader.inputs["Metallic"].default_value = 0

    color = bake("DIFFUSE", 4, (0.02, 0.02, 0.02, 1))
    occlusion = bake("AO", 48, (0, 0, 0, 1))[..., :1]
    normal = bake("NORMAL", 4, (0.5, 0.5, 1, 1))
    roughness = bake("ROUGHNESS", 4, (1, 1, 1, 1))
    normal[..., 1] = 1 - normal[..., 1]     # OpenGL -> DirectX
    print("CHK track bake: colour mean %.3f, occlusion mean %.3f" % (color[..., :3].mean(), occlusion.mean()))

    shaded = color[..., :3] * (0.25 + 0.75 * occlusion)
    write_tga("kv128_track.tga", shaded)
    write_tga("kv128_track_normal.tga", with_gloss(normal, roughness, np.ones_like(roughness)))


# --- Main -----------------------------------------------------------------------------------------

os.makedirs(BUILD_DIR, exist_ok=True)
if STAGE in ("all", "model"):
    export_bodies()
    write_mesh("tracks.smd", [t for side in SIDES for t in track_triangles(side)])
    export_collision()
    export_cage()
    reference = reference_points()
    parameters = pose_parameters()
    write_qc(parameters, reference)
    write_geometry_lua(reference)
    print("CHK bones", len(skeleton.names), "pose parameters", len(parameters))
if STAGE in ("all", "textures"):
    export_tank_textures()
    bake_track_texture()
