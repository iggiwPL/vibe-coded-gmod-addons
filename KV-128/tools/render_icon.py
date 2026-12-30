"""Renders the spawn menu icon.

    blender -b "KV-1 Tank.blend" --python-exit-code 1 -P tools/render_icon.py -- <addon dir>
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
background.inputs["Strength"].default_value = 2.2
scene.world = world

sun = bpy.data.objects.new("Icon sun", bpy.data.lights.new("Icon sun", "SUN"))
sun.data.energy = 9
sun.rotation_euler = (0.75, -0.35, 0.4)
scene.collection.objects.link(sun)

camera = bpy.data.objects.new("Icon camera", bpy.data.cameras.new("Icon camera"))
camera.data.lens = 56
target = Vector((-1.3, 0, -0.9))
camera.location = target + Vector((-13.5, 13.0, 5.5))
camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
scene.collection.objects.link(camera)
scene.camera = camera

scene.render.filepath = os.path.join(ADDON_DIR, "materials", "entities", "kv128_tank.png")
bpy.ops.render.render(write_still=True)
