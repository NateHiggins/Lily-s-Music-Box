"""Project the legacy water-main identity onto the installed V2 washer supply."""
import argparse
import json
from pathlib import Path

import numpy as np

from v2_physical_inputs import DTYPES, WIDTHS, load_document

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / 'game/data/orison_v2/acoustic_water.json'
OWNER = 'B1_washer_supply'
NODE = 'B1_WATER_MAIN'


def read(path):
    return json.loads(path.read_bytes())


def mesh_arrays(document, buffers, primitive):
    def accessor(index):
        spec = document['accessors'][index]
        view = document['bufferViews'][spec['bufferView']]
        if spec.get('normalized') or 'sparse' in spec or 'extensions' in view:
            raise ValueError('The washer supply must retain readable mesh geometry')
        dtype = np.dtype(DTYPES[spec['componentType']])
        width = WIDTHS[spec['type']]
        return np.ndarray(
            (spec['count'], width), dtype=dtype, buffer=buffers[view.get('buffer', 0)],
            offset=view.get('byteOffset', 0) + spec.get('byteOffset', 0),
            strides=(view.get('byteStride', width * dtype.itemsize), dtype.itemsize),
        )

    positions = accessor(primitive['attributes']['POSITION'])
    indices = accessor(primitive['indices']).ravel()
    return positions[indices].reshape((-1, 3, 3)).astype(float)


def radial_hits(triangles, center):
    """Intersect eight radial rays with the installed pipe at the proposed station."""
    edge_a = triangles[:, 1] - triangles[:, 0]
    edge_b = triangles[:, 2] - triangles[:, 0]
    start = center - triangles[:, 0]
    q = np.cross(start, edge_a)
    measured = []
    for angle in np.arange(8) * np.pi / 4:
        ray = np.array([0, np.cos(angle), np.sin(angle)])
        p = np.cross(ray, edge_b)
        determinant = np.einsum('ij,ij->i', edge_a, p)
        valid = np.abs(determinant) > 1e-10
        divisor = np.where(valid, determinant, 1)
        u = np.einsum('ij,ij->i', start, p) / divisor
        v = q @ ray / divisor
        distance = np.einsum('ij,ij->i', edge_b, q) / divisor
        hit = valid & (u >= -1e-7) & (v >= -1e-7) & (u + v <= 1.0000001) & (distance > 0)
        if not np.any(hit):
            raise ValueError('The proposed water-main station is outside the exported pipe')
        measured.append(float(min(distance[hit])))
    return measured


def project(root):
    plan = read(root / 'art/data/domestic_objects/source_plan.json')
    stock = read(root / 'game/data/orison_v2/domestic_objects.json')
    layout = read(root / 'game/data/orison_v2_blockout.json')
    graph = read(root / 'game/data/acoustic_graph.json')
    (anchor,) = [row for row in layout['anchors'] if row['id'] == OWNER]
    (source,) = [row for row in plan['variants'] if row['source_id'] == OWNER and row['kind'] == 'washersupply']
    (installed,) = [row for row in stock['instances'] if row['id'] == OWNER]
    if installed['variant'] != source['id'] or anchor['space'] != 'B1_LAUNDRY':
        raise ValueError('The installed washer supply does not match the authored laundry stock')
    (assembly,) = [row for row in stock['assemblies'] if row['id'] == installed['variant']]
    (cold,) = [part for part in assembly['parts'] if part['key'] == 'galv']
    (main,) = [row for row in graph['nodes'] if row['id'] == NODE and row['network'] == 'water']
    if main['room'] != anchor['space'] or not {'B1_WASHER_01', 'B1_WASHER_02'} <= set(main['connections']):
        raise ValueError('The retained main must feed both laundry washers')
    # The halfway point between the authored inlet and first tee is a straight length.
    # Height, wall offset and nominal radius are from domestic_objects_geometry.washersupply.
    dimensions = source['params']
    x = (dimensions['entry'] + min(dimensions['cold'])) / 2
    local_blender = [x, 0.035, 1.85]
    center = np.array([x, 1.85, -0.035])
    document, buffers, _ = load_document(root / 'game' / stock['asset'].removeprefix('res://'))
    (node,) = [row for row in document['nodes'] if row.get('name') == cold['name']]
    if set(node) != {'name', 'mesh'}:
        raise ValueError('The exported cold supply must remain in the assembly frame')
    (primitive,) = document['meshes'][node['mesh']]['primitives']
    hits = radial_hits(mesh_arrays(document, buffers, primitive), center)
    if any(not 0.015 <= value <= 0.017 for value in hits):
        raise ValueError(f'Unexpected galvanized pipe radius at the water-main station: {hits}')
    result = {'schema_version': 1, 'node': NODE, 'owner': OWNER, 'mesh': cold['name'],
              'position_local_blender': local_blender}
    return result, hits


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--out', type=Path, default=OUTPUT)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    result, hits = project(args.root)
    if args.check:
        if read(args.out) != result:
            raise SystemExit('The installed washer supply requires a refreshed acoustic projection')
    else:
        args.out.write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8', newline='\n')
    print('Washer-supply radial hits in metres:', [round(distance, 6) for distance in hits])


if __name__ == '__main__':
    main()
