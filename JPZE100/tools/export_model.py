"""Exports "Jagdpanzer E 100.blend" to Source engine model sources.

Run through tools/build.ps1, or by hand:
    blender -b "Jagdpanzer E 100.blend" -P tools/export_model.py -- <build dir> <addon dir> [model|textures]

Writes to <build dir>:   *.smd, jpze100_tank.qc and TGA textures
Writes to <addon dir>:   lua/jpze100/sh_geometry.lua (pivots and muzzles)

The .blend itself is never saved.
"""

import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

arguments = sys.argv[sys.argv.index("--") + 1:]
BUILD_DIR, ADDON_DIR = arguments[:2]
STAGE = arguments[2] if len(arguments) > 2 else "all"  # the stages are independent and can run in parallel
PROJECT_DIR = os.path.dirname(bpy.data.filepath)

# Blender -> Source: 1 Blender unit = 1 m = 39.37 Source units, front -X -> +X. The ground is at Z = 0 in both.
SCALE = 39.37
TO_SOURCE = Matrix.Scale(SCALE, 4) @ Matrix.Rotation(math.pi, 4, "Z")

MODEL_PATH = "jpze100/jpze100_tank.mdl"
MATERIAL_DIR = "models/jpze100"
# Material in Blender -> material of the game. Each has its own set of baked textures.
MATERIALS = {"JPZE100_Hull": "jpze100_hull", "JPZE100_Top": "jpze100_top"}
TRACK_MATERIAL = {"L": "jpze100_track_l", "R": "jpze100_track_r"}

SIDES = ("L", "R")
WHEELS = range(1, 9)
WHEEL_RADIUS = 0.45         # Blender units
WHEEL_TRAVEL = 4.5          # Source units, up and down; the inner wheels reach the hull at 4.9
IDLER_TURN = 420            # degrees per turn of a road wheel; has to fit its six spokes
GUN_YAW = 5                 # degrees to both sides. The limits are those of the bones in the .blend
GUN_PITCH = (-3, 15)        # positive = up
MG_PITCH = (-4, 20)
RECOIL_DISTANCE = 0.9 * SCALE

TRACK_LINKS = 58            # pairs of a shoe and a connector
LINKS_PER_TILE = 2          # pairs covered by one repeat of the track texture
TRACK_SAMPLE_STEP = 4       # loop vertices per exported track segment
TRACK_HALF_WIDTH = 0.5
TRACK_OUTER, TRACK_INNER = 0.047, -0.030
TRACK_CLEARANCE = 0.32      # height of the collision model above the ground
APPROACH_ANGLE = 40         # steepest slope the underside of the collision model leaves room for, in degrees
MASS_CENTER_HEIGHT = 45     # of the physics model, in Source units

COLLECTION_TO_BODY = {
    "JPZE100 Hull": "hull",
    "JPZE100 Side Skirts": "hull",
    "JPZE100 Superstructure": "hull",
    "JPZE100 Machine Gun": "hull",
    "JPZE100 Gun": "gun",
    "JPZE100 Running Gear": "gear",
    "JPZE100 Fine Details": "gear",
}

# --- Level of detail. All levels together must stay below 65536 vertices, or the game cannot draw decals
# on the model. Vertices that two levels have in common count once, so the first LOD only leaves parts out.

# Only these big parts keep their chamfers. On the others the worn edges of the texture have to do.
CHAMFERED = ("JPZE100_Hull", "JPZE100_Superstructure", "JPZE100_Gun_Housing", "JPZE100_Skirts",
             "JPZE100_Mantlet", "JPZE100_Gun_Sleeve")

# Start of the object name -> share of triangles kept up close, and far away. The first match wins.
# Armour plates and their details are never decimated, because that tears their texture.
# The even wheels are the outer ones. The bolts of the inner ones are hidden most of the time.
DECIMATION = (
    *((f"JPZE100_Wheel_Bolts_{side}_{i}", 0 if i % 2 else 0.26, 0) for side in SIDES for i in WHEELS),
    *((f"JPZE100_Wheel_{side}_{i}", 0.34 if i % 2 else 0.5, 0.1) for side in SIDES for i in WHEELS),
    ("JPZE100_Sprocket", 0.7, 0.15),
    ("JPZE100_Idler", 0.6, 0.15),
    ("JPZE100_Suspension_Mounts", 0.25, 0),
    ("JPZE100_Suspension", 1, 0.3),
    ("JPZE100_Muzzle_Brake", 0.5, 0.5),
)
# (switch distance, smallest part kept in m, far version of the decimated parts, objects left out)
LODS = (
    (30, 0.16, False, ("JPZE100_Wheel_Bolts",)),
    (70, 0.45, True, ("JPZE100_Wheel_Bolts", "JPZE100_Suspension_Mounts", "JPZE100_MG_Gun")),
)

VISIBILITY_RAYS = 48        # per point, to find faces that nobody can see

rig = bpy.data.objects["JPZE100_Rig"]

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
    s.add("gun_yaw", "hull", bone_head("Gun_Yaw"))
    s.add("gun", "gun_yaw", bone_head("Gun_Pitch"))
    s.add("barrel", "gun", bone_head("Barrel_Recoil"))
    s.add("mg_yaw", "hull", bone_head("MG_Yaw"))
    s.add("mg_pitch", "mg_yaw", bone_head("MG_Pitch"))
    for side in SIDES:
        low = side.lower()
        for i in WHEELS:
            s.add(f"arm_{low}{i}", "hull", bone_head(f"Suspension_{side}_{i}"))
            s.add(f"wheel_{low}{i}", f"arm_{low}{i}", bone_head(f"Wheel_{side}_{i}"))
            s.add(f"track_{low}{i}", "hull", bone_head(f"Wheel_{side}_{i}"))
        s.add(f"idler_{low}", "hull", bone_head(f"Idler_{side}"))
        s.add(f"sprocket_{low}", "hull", bone_head(f"Sprocket_{side}"))
    return s


def game_bone(blender_bone):
    """Name of the game bone that carries parts parented to a Blender bone."""
    fixed = {"Hull": "hull", "Gun_Yaw": "gun_yaw", "Gun_Pitch": "gun", "Barrel_Recoil": "barrel",
             "MG_Yaw": "mg_yaw", "MG_Pitch": "mg_pitch"}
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


def remove_hidden_faces(objects):
    """Deletes the faces nobody can ever see, such as the backs of parts lying on a plate.

    A face stays if a ray from it gets away into the open. Guns do not hide anything, because they move, and
    wheels are left alone, because they turn.
    """
    vertices, faces = [], []
    graph = bpy.context.evaluated_depsgraph_get()
    for obj in objects:
        if game_bone(obj.parent_bone) in ("gun_yaw", "gun", "barrel", "mg_yaw", "mg_pitch"):
            continue
        mesh = obj.evaluated_get(graph).to_mesh()
        start = len(vertices)
        vertices += [obj.matrix_world @ v.co for v in mesh.vertices]
        faces += [[i + start for i in p.vertices] for p in mesh.polygons]
    tree = BVHTree.FromPolygons(vertices, faces)

    rays = []
    for i in range(VISIBILITY_RAYS):    # evenly spread over a half sphere
        z = (i + 0.5) / VISIBILITY_RAYS
        r, a = math.sqrt(1 - z * z), 2.399963 * i
        rays.append(Vector((r * math.cos(a), r * math.sin(a), z)))

    def is_visible(points, normal):
        """Whether any ray from any of the points meets nothing."""
        turn = normal.to_track_quat("Z", "Y")
        return any(tree.ray_cast(p + normal * 0.0015, turn @ ray)[0] is None for ray in rays for p in points)

    removed = 0
    for obj in objects:
        if game_bone(obj.parent_bone).startswith(("wheel", "sprocket", "idler", "gun", "barrel", "mg")):
            continue
        # The modifiers are applied first, so that the shading of the remaining faces is kept as it is.
        mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(graph), depsgraph=graph)
        normals = [Vector(n.vector) for n in mesh.corner_normals]
        hidden = set()
        rotation = obj.matrix_world.to_3x3()
        for face in mesh.polygons:
            corners = [obj.matrix_world @ mesh.vertices[i].co for i in face.vertices]
            center = sum(corners, Vector()) / len(corners)
            points = [center] + [center.lerp(c, 0.85) for c in corners[::max(1, len(corners) // 4)]]
            if not is_visible(points, (rotation @ face.normal).normalized()):
                hidden.add(face.index)
        removed += len(hidden)
        kept = [n for face in mesh.polygons if face.index not in hidden for n in (normals[i] for i in face.loop_indices)]
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.faces[i] for i in hidden], context="FACES")
        bm.to_mesh(mesh)
        bm.free()
        mesh.normals_split_custom_set(kept)
        obj.modifiers.clear()
        obj.data = mesh
    print("CHK hidden faces removed:", removed)


def object_triangles(obj, far=False, min_size=0.0):
    """Triangles of a rigid part, in its near or far version and without its small pieces for a LOD."""
    ratio = next((values[far] for name, *values in DECIMATION if obj.name.startswith(name)), 1)
    if ratio == 0:
        return []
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
    material = MATERIALS[obj.data.materials[0].name]

    skipped = small_part_vertices(mesh, matrix, min_size) if min_size else ()

    result = []
    for tri in mesh.loop_triangles:
        if tri.area < 1e-9 or tri.vertices[0] in skipped:
            continue
        corners = []
        for vertex, loop in zip(tri.vertices, tri.loops):
            normal = (normal_matrix @ mesh.corner_normals[loop].vector).normalized()
            corners.append((matrix @ mesh.vertices[vertex].co, normal, tuple(uvs[loop].uv), weights))
        result.append((material, corners[::-1] if flipped else corners))

    evaluated.to_mesh_clear()
    if modifier:
        obj.modifiers.remove(modifier)
    return result


def export_bodies():
    """Writes hull, gun and running gear, each at full detail and once per LOD."""
    parts = {}
    for obj in bpy.context.view_layer.objects:
        body = COLLECTION_TO_BODY.get(obj.users_collection[0].name) if obj.type == "MESH" else None
        if body and not obj.name.startswith("JPZE100_Track_"):
            parts.setdefault(body, []).append(obj)
            for modifier in obj.modifiers:
                if modifier.type == "BEVEL" and obj.name not in CHAMFERED:
                    modifier.show_viewport = False
    bpy.context.view_layer.update()
    remove_hidden_faces([obj for objects in parts.values() for obj in objects])

    for body, objects in parts.items():
        for lod, (_, min_size, far, left_out) in enumerate(((0, 0.0, False, ()), *LODS)):
            triangles = [t for o in objects if not (left_out and o.name.startswith(left_out))
                         for t in object_triangles(o, far, 0 if body == "gear" else min_size * SCALE)]
            write_mesh(f"{body}_lod{lod}.smd", triangles)
            print(f"CHK mesh {body} lod{lod}: {len(triangles)} triangles")


def track_length(side):
    """Length of the track loop in Blender units."""
    points = [v.co for v in bpy.data.objects[f"JPZE100_Track_{side}"].data.vertices]
    return sum((p - q).length for p, q in zip(points, points[1:] + points[:1]))

def track_triangles(side):
    """Closed band following the track loop; its texture scrolls in game."""
    obj = bpy.data.objects[f"JPZE100_Track_{side}"]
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
    triangles = [("collision", [(v.co.copy(), (v.co - center).normalized(), (0, 0), [(0, 1.0)])
                                  for v in face.verts]) for face in bm.faces]
    bm.free()
    return triangles


def export_collision():
    """Convex pieces: hull, superstructure, gun housing, machine gun turret and both sides with track and skirt.

    The barrel has no collision, because the physics of the tank cannot turn it.
    """
    def points_of(name):
        """World positions of the plain mesh, without chamfers."""
        obj = bpy.data.objects[name]
        return [obj.matrix_world @ v.co for v in obj.data.vertices]

    def outermost(points, directions=40):
        """The few points that matter for the convex hull of a round shape."""
        found = {}
        for i in range(directions):
            z = 1 - 2 * (i + 0.5) / directions
            r, a = math.sqrt(1 - z * z), 2.399963 * i
            best = max(points, key=Vector((r * math.cos(a), r * math.sin(a), z)).dot)
            found[tuple(round(c, 3) for c in best)] = best
        return list(found.values())

    front, rear = (bpy.data.objects["JPZE100_Rig"].data.bones[f"Wheel_L_{i}"].head_local.x for i in (WHEELS[0], WHEELS[-1]))

    def lifted(p, height=0.0):
        """Raises the underside in front of the first and behind the last wheel, so the ends do not stop the tank
        at the foot of a slope before the wheels reach it."""
        overhang = max(front - p.x, p.x - rear, 0)
        return Vector((p.x, p.y, max(p.z, height, overhang * math.tan(math.radians(APPROACH_ANGLE)))))

    # The floor only has corners at its ends, so it needs points below the outer wheels to stay where it is.
    hull = points_of("JPZE100_Hull")
    hull += [Vector((min(max(p.x, front), rear), p.y, p.z)) for p in hull]
    pieces = [[lifted(p) for p in hull], points_of("JPZE100_Superstructure"),
              outermost(points_of("JPZE100_Gun_Housing")), outermost(points_of("JPZE100_MG_Turret"))]
    for side, sign in (("L", -1), ("R", 1)):
        skirt = [p for p in points_of("JPZE100_Skirts") if p.y * sign > 0]
        # The springs hold the tank up, so the piece ends well above the ground.
        track = [lifted(p, TRACK_CLEARANCE) + Vector((0, y, 0)) for p in points_of(f"JPZE100_Track_{side}")
                 for y in (-TRACK_HALF_WIDTH, TRACK_HALF_WIDTH)]
        pieces.append(outermost(skirt + track, 80))

    write_mesh("collision.smd", [
        t for points in pieces for t in convex_triangles(TO_SOURCE @ p for p in points)])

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


def spin_pose(side, share):
    """Turns all wheels of one side forward, by a share of a full turn of the road wheels."""
    low = side.lower()
    turn = (0, math.radians(360 * share), 0)
    # One turn of a road wheel moves the track by ten links, and the sprocket has ten teeth.
    rotations = dict.fromkeys([f"wheel_{low}{i}" for i in WHEELS] + [f"sprocket_{low}"], turn)
    rotations[f"idler_{low}"] = (0, math.radians(IDLER_TURN * share), 0)
    return dict(rotations=rotations)


def pose_parameters():
    """name -> (min, max, loop, [pose for each evenly spaced key])."""
    full_turn = [-180, -90, 0, 90, 180]
    params = {
        "gun_yaw": (-GUN_YAW, GUN_YAW, False, [dict(rotations={"gun_yaw": yaw(a)}) for a in (-GUN_YAW, GUN_YAW)]),
        "gun_pitch": (*GUN_PITCH, False, [dict(rotations={"gun": up(a)}) for a in GUN_PITCH]),
        "gun_recoil": (0, 1, False, [dict(offsets={"barrel": (-RECOIL_DISTANCE * k, 0, 0)}) for k in (0, 1)]),
        "mg_yaw": (-180, 180, True, [dict(rotations={"mg_yaw": yaw(a)}) for a in full_turn]),
        "mg_pitch": (*MG_PITCH, False, [dict(rotations={"mg_pitch": up(a)}) for a in MG_PITCH]),
    }
    for side in SIDES:
        low = side.lower()
        params[f"wheels_{low}"] = (0, 360, True, [spin_pose(side, k / 6) for k in range(7)])
        for i in WHEELS:
            heights = (-WHEEL_TRAVEL, 0, WHEEL_TRAVEL)
            params[f"susp_{low}{i}"] = (-WHEEL_TRAVEL, WHEEL_TRAVEL, False,
                                        [suspension_pose(side, i, h) for h in heights])
    return params


# --- Reference points -----------------------------------------------------------------------------

def reference_points():
    """Points used by the QC attachments and by the Lua code: name -> (bone, position)."""
    points = {
        "muzzle": ("barrel", (-7.17, 0, 2.366)),
        "mg": ("mg_pitch", (2.29, -0.48, 3.33)),
        "headlight": ("hull", (-3.64, 0, 1.77)),
        "exhaust": ("hull", (4.12, 1.0, 1.59)),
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
        "JPZE100.Geometry = {",
        "\tPivots = {",
    ]
    for name in ("gun_yaw", "gun", "mg_yaw", "mg_pitch"):
        lines.append(f"\t\t{name} = {vector(skeleton.heads[skeleton.index(name)])},")
    lines += ["\t},", "\tPoints = {"]
    lines += [f"\t\t{name} = {vector(p)}," for name, (_, p) in points.items()]
    lines += ["\t},", "\t-- Road wheel centres, front to back."]
    for side in SIDES:
        lines.append(f"\tWheels{side} = {{")
        lines += [f"\t\t{vector(bone_head(f'Wheel_{side}_{i}'))}," for i in WHEELS]
        lines.append("\t},")
    lines += [
        "\tWheelRadius = %.2f," % (WHEEL_RADIUS * SCALE),
        "\tWheelTravel = %.2f," % WHEEL_TRAVEL,
        "\tTrackGauge = %.2f," % abs(bone_head("Wheel_L_1").y - bone_head("Wheel_R_1").y),
        "\tTrackTileLength = %.3f," % (track_length("L") * SCALE * LINKS_PER_TILE / TRACK_LINKS),
        "}",
    ]
    path = os.path.join(ADDON_DIR, "lua", "jpze100", "sh_geometry.lua")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")

# --- QC -------------------------------------------------------------------------------------------

def write_qc(params, points):
    """Writes the build script of the tank, and one SMD per key of every pose parameter."""
    bodies = ("hull", "gun", "gear")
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
    # Left to the engine, the centre of mass follows the superstructure to the rear and the tank stands nose up.
    middle = (bone_head("Wheel_L_1").x + bone_head("Wheel_L_8").x) / 2
    qc += ["", '$collisionmodel "collision.smd" {', "\t$concave", "\t$maxconvexpieces 8",
           "\t$mass 50000",  # the most the engine allows
           "\t$masscenter %.2f 0 %.2f" % (middle, MASS_CENTER_HEIGHT), "}"]
    write_lines("ref.smd", smd_header() + smd_pose())
    write_lines("jpze100_tank.qc", qc)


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
    """Converts the baked textures of both materials: colour at full size, normal and gloss at 2048."""
    folder = os.path.join(PROJECT_DIR, "baked_texture")
    for source, target in MATERIALS.items():
        write_tga(f"{target}.tga", load_pixels(os.path.join(folder, f"{source}_Color.png"))[..., :3])
        maps = [load_pixels(os.path.join(folder, f"{source}_{n}.png"), 2048)
                for n in ("Normal_DirectX", "Roughness", "Metallic")]
        write_tga(f"{target}_normal.tga", with_gloss(*maps))

def bake_track_texture():
    """Lays links flat and bakes the outer (left half) and inner (right half) face into one tile."""
    scene = bpy.context.scene
    pitch = track_length("L") / TRACK_LINKS
    length = pitch * LINKS_PER_TILE
    collection = bpy.data.collections.new("Track bake")
    scene.collection.children.link(collection)

    sources = []
    for i in range(-2, LINKS_PER_TILE + 2):
        for name, offset in (("Shoe", 0.25), ("Connector", 0.75)):
            copy = bpy.data.objects.new("Link", bpy.data.objects[f"JPZE100_Track_Link_{name}"].data)
            copy.location = ((i + offset) * pitch, 0, 0)
            collection.objects.link(copy)
            sources.append(copy)
    half = TRACK_HALF_WIDTH
    top, bottom = 0.09, -0.17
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
    scene.render.bake.max_ray_distance = 0.25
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
    tank_nodes = bpy.data.materials["JPZE100_Top"].node_tree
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
    write_tga("jpze100_track.tga", shaded)
    write_tga("jpze100_track_normal.tga", with_gloss(normal, roughness, np.ones_like(roughness)))


# --- Main -----------------------------------------------------------------------------------------

os.makedirs(BUILD_DIR, exist_ok=True)
if STAGE in ("all", "model"):
    export_bodies()
    write_mesh("tracks.smd", [t for side in SIDES for t in track_triangles(side)])
    export_collision()
    reference = reference_points()
    parameters = pose_parameters()
    write_qc(parameters, reference)
    write_geometry_lua(reference)
    print("CHK bones", len(skeleton.names), "pose parameters", len(parameters))
if STAGE in ("all", "textures"):
    export_tank_textures()
    bake_track_texture()
