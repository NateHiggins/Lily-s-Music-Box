"""Prepare an isolated copy of the horizon script for v4_horizon_cost.gd.
Run from project root with a fresh QA folder as the sole argument.
No replacements are made to live scripts or stock meshes.
"""
from pathlib import Path
import sys,zipfile
s=Path("game/scripts/building/orison_v2_city_horizon.gd").read_text()
def sub(a,b):
 global s
 assert s.count(a)==1,a
 s=s.replace(a,b)
sub('func _ready()','var times = {"faces":0,"build":0,"attach":0,"lod":0,"model":0,"triangles":0}\nfunc _ready()')
sub('var model: Node3D=', 'var tm = Time.get_ticks_usec()\n\t\tvar model: Node3D=')
sub('var errors:=model_failures(model,entry)', 'var errors:=model_failures(model,entry)\n\t\ttimes.model += Time.get_ticks_usec()-tm')
sub('near_surface = collision_mesh','tm = Time.get_ticks_usec()\n\t\t\t\tnear_surface = collision_mesh')
sub('replaced+=1','replaced+=1\n\t\t\t\ttimes.lod += Time.get_ticks_usec()-tm')
sub('native.set_faces(preload("res://scripts/building/orison_v2_native_faces.gd").read(collision_mesh, near_surface))',"""tm = Time.get_ticks_usec()
			var vertices = preload("res://scripts/building/orison_v2_native_faces.gd").read(collision_mesh, near_surface)
			times.faces += Time.get_ticks_usec()-tm
			times.triangles += vertices.size()/3
			tm = Time.get_ticks_usec()
			native.set_faces(vertices)
			times.build += Time.get_ticks_usec()-tm
			tm = Time.get_ticks_usec()""")
sub('collision_parts += 1','collision_parts += 1\n\t\t\ttimes.attach += Time.get_ticks_usec()-tm')
with zipfile.ZipFile(Path(sys.argv[1])/'media.zip','x') as z:
 z.writestr('probe_horizon.gd',s)
