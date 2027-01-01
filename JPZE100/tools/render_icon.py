"""Renders the spawn menu icon.

    blender -b "Jagdpanzer E 100.blend" --python-exit-code 1 -P tools/render_icon.py -- <addon dir>
"""

import os
import sys

import bpy
from mathutils import Vector

ADDON_DIR = sys.argv[sys.argv.index("--") + 1]
SIZE = 512

scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 48
scene.render.film_transparent = False
scene.render.resolution_x = scene.render.resolution_y = SIZE
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.view_settings.view_transform = "Standard"

for obj in list(scene.objects):
    if obj.type in {"LIGHT", "CAMERA"}:
        obj.hide_render = True

world = bpy.data.worlds.new("Icon")
background = world.node_tree.nodes["Background"]
background.inputs["Color"].default_value = (0.20, 0.23, 0.26, 1)
background.inputs["Strength"].default_value = 2.4
scene.world = world

sun = bpy.data.objects.new("Icon sun", bpy.data.lights.new("Icon sun", "SUN"))
sun.data.energy = 6
sun.rotation_euler = (0.95, 0.25, 0.35)  # from the side, so the sloped front does not mirror it
scene.collection.objects.link(sun)

camera = bpy.data.objects.new("Icon camera", bpy.data.cameras.new("Icon camera"))
camera.data.lens = 70
target = Vector((-1.75, 0, 1.45))
camera.location = target + Vector((-14.0, 13.5, 5.2))
camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
scene.collection.objects.link(camera)
scene.camera = camera

scene.render.filepath = os.path.join(ADDON_DIR, "materials", "entities", "jpze100_tank.png")
bpy.ops.render.render(write_still=True)

# Blender writes the full path of the .blend, with the name of the user, into the PNG. Only the image is kept.
with open(scene.render.filepath, "rb") as file:
    data = file.read()
kept, position = data[:8], 8
while position < len(data):
    end = position + 12 + int.from_bytes(data[position:position + 4], "big")
    if data[position + 4:position + 8] not in (b"tEXt", b"zTXt", b"iTXt"):
        kept += data[position:end]
    position = end
with open(scene.render.filepath, "wb") as file:
    file.write(kept)