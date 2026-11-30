"""Remove the subway kiosk from the V2 arcade gateway (owner ruling 2026-11-30).

The kiosk was the F01 street cell's stair entrance, turned onto the opposite
sidewalk in front of the Harukiya by tools/build_v2_passage_gateway.py, which
wrote its moved vertices to passage_gateway_subway.bin. That builder no longer
reproduces the committed gateway (its source cell was re-exported since), so
this edits the committed glTF in place: in the six kiosk-bearing primitives
every triangle wholly inside the relocated kiosk envelope is dropped (visual
and -col collision alike), positions and normals go back to the untouched
source accessors, and the unreferenced kiosk buffer, views and accessors are
compacted away. Each primitive must lose exactly the triangle and vertex
counts the relocation recorded; nothing else in the file changes.

Usage: python tools/remove_v2_subway_kiosk.py
"""
from pathlib import Path
import hashlib
import json
import struct

ROOT = Path(__file__).resolve().parents[1]
GLTF = ROOT / 'game/assets/building/orison_v2/exterior/passage_gateway.gltf'
KIOSK_BIN = GLTF.with_name('passage_gateway_subway.bin')
INDEX_BIN = GLTF.with_name('passage_gateway_indices.bin')
MANIFEST = ROOT / 'art/data/orison_v2/exterior/passage_gateway_source.json'
WIDTH = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}
CODE = {5123: 'H', 5125: 'I', 5126: 'f'}


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def inside(p):
    # build_v2_passage_gateway.py's source envelope, carried through its turn:
    # x' = 2.5 + (z - 30.525), z' = 25.795 - (x - 19.375).
    return -0.2751 <= p[0] <= 5.2751 and -1.35 <= p[1] <= 3.72 and 24.9599 <= p[2] <= 26.6701


def main():
    doc = json.loads(GLTF.read_text(encoding='utf-8'))
    manifest = json.loads(MANIFEST.read_text(encoding='utf-8'))
    moved = manifest['subway_relocation']['moved']
    kiosk_buffer = next(i for i, b in enumerate(doc['buffers']) if b['uri'] == KIOSK_BIN.name)
    blobs = {}

    def blob(buffer_id):
        if buffer_id not in blobs:
            blobs[buffer_id] = (GLTF.parent / doc['buffers'][buffer_id]['uri']).resolve().read_bytes()
        return blobs[buffer_id]

    def read(index):
        a = doc['accessors'][index]
        v = doc['bufferViews'][a['bufferView']]
        width = WIDTH[a['type']]
        code = CODE[a['componentType']]
        size = struct.calcsize('<' + code * width)
        start = v.get('byteOffset', 0) + a.get('byteOffset', 0)
        data = blob(v['buffer'])
        return [struct.unpack_from('<' + code * width, data, start + i * v.get('byteStride', size)) for i in range(a['count'])]

    def in_kiosk_buffer(index):
        return doc['bufferViews'][doc['accessors'][index]['bufferView']]['buffer'] == kiosk_buffer

    used = {i for m in doc['meshes'] for p in m['primitives'] for i in [p['indices'], *p['attributes'].values()]}
    spare = [i for i in range(len(doc['accessors'])) if i not in used and not in_kiosk_buffer(i)]
    index_data = bytearray()
    removed = {}
    for node in doc['nodes']:
        for primitive in doc['meshes'][node['mesh']]['primitives']:
            position = primitive['attributes']['POSITION']
            if not in_kiosk_buffer(position):
                continue
            normal = primitive['attributes']['NORMAL']
            assert in_kiosk_buffer(normal), node['name']
            positions = read(position)
            # The untouched source accessors the relocation replaced.
            source_position = next(i for i in spare if doc['accessors'][i]['count'] == len(positions)
                                   and doc['accessors'][i]['type'] == 'VEC3' and 'min' in doc['accessors'][i]
                                   and all(read(i)[j] == positions[j] for j in range(len(positions)) if not inside(positions[j])))
            source_normal = next(i for i in spare if i != source_position and doc['accessors'][i]['count'] == len(positions)
                                 and doc['accessors'][i]['type'] == 'VEC3' and 'min' not in doc['accessors'][i]
                                 and doc['accessors'][i]['bufferView'] != doc['accessors'][source_position]['bufferView'])
            indices = [v[0] for v in read(primitive['indices'])]
            kept, dropped, dropped_vertices = [], 0, set()
            for i in range(0, len(indices), 3):
                tri = indices[i:i + 3]
                if all(inside(positions[j]) for j in tri):
                    dropped += 1
                    dropped_vertices.update(tri)
                else:
                    kept.extend(tri)
            assert not dropped_vertices.intersection(kept), node['name']
            want = moved[node['name']]
            assert dropped == want['triangles'] and len(dropped_vertices) == want['vertices'], (node['name'], dropped, len(dropped_vertices), want)
            removed[node['name']] = {'triangles': dropped, 'vertices': len(dropped_vertices)}
            if not kept:
                # Wholly kiosk (its glass collision): the primitive goes.
                primitive['_remove'] = True
                continue
            old = doc['accessors'][primitive['indices']]
            code = CODE[old['componentType']]
            while len(index_data) % 4:
                index_data.append(0)
            offset = len(index_data)
            index_data.extend(struct.pack('<%d%s' % (len(kept), code), *kept))
            doc['bufferViews'].append({'buffer': kiosk_buffer, 'byteOffset': offset,
                                       'byteLength': len(index_data) - offset, 'target': 34963})
            doc['accessors'].append({'bufferView': len(doc['bufferViews']) - 1, 'componentType': old['componentType'],
                                     'count': len(kept), 'type': 'SCALAR'})
            primitive['indices'] = len(doc['accessors']) - 1
            primitive['attributes']['POSITION'] = source_position
            primitive['attributes']['NORMAL'] = source_normal
            spare = [i for i in spare if i not in (source_position, source_normal)]
    assert removed.keys() == moved.keys(), removed
    # Drop emptied primitives, then any node whose mesh has none left.
    for m in doc['meshes']:
        m['primitives'] = [p for p in m['primitives'] if not p.get('_remove')]
    gone_nodes = [i for i, n in enumerate(doc['nodes']) if not doc['meshes'][n['mesh']]['primitives']]
    gone_meshes = {doc['nodes'][i]['mesh'] for i in gone_nodes}
    assert all(n['mesh'] not in gone_meshes for i, n in enumerate(doc['nodes']) if i not in gone_nodes)
    mesh_map = {old: new for new, old in enumerate(i for i in range(len(doc['meshes'])) if i not in gone_meshes)}
    node_map = {old: new for new, old in enumerate(i for i in range(len(doc['nodes'])) if i not in gone_nodes)}
    removed_nodes = [doc['nodes'][i]['name'] for i in gone_nodes]
    doc['meshes'] = [m for i, m in enumerate(doc['meshes']) if i not in gone_meshes]
    doc['nodes'] = [n for i, n in enumerate(doc['nodes']) if i not in gone_nodes]
    for n in doc['nodes']:
        assert 'children' not in n
        n['mesh'] = mesh_map[n['mesh']]
    for scene in doc['scenes']:
        scene['nodes'] = [node_map[i] for i in scene['nodes'] if i in node_map]

    # Compact: drop accessors and views nothing references, keeping order.
    live_accessors = sorted({i for m in doc['meshes'] for p in m['primitives'] for i in [p['indices'], *p['attributes'].values()]})
    stale_views = {doc['accessors'][i]['bufferView'] for i in range(len(doc['accessors']))
                   if i not in live_accessors and doc['bufferViews'][doc['accessors'][i]['bufferView']]['buffer'] == kiosk_buffer}
    accessor_map = {}
    accessors = []
    for i, a in enumerate(doc['accessors']):
        if i in live_accessors or doc['bufferViews'][a['bufferView']]['buffer'] != kiosk_buffer:
            accessor_map[i] = len(accessors)
            accessors.append(a)
    view_map = {}
    views = []
    for i, v in enumerate(doc['bufferViews']):
        if i not in stale_views:
            view_map[i] = len(views)
            views.append(v)
    for a in accessors:
        a['bufferView'] = view_map[a['bufferView']]
    for image in doc.get('images', []):
        if 'bufferView' in image:
            image['bufferView'] = view_map[image['bufferView']]
    for m in doc['meshes']:
        for p in m['primitives']:
            p['indices'] = accessor_map[p['indices']]
            p['attributes'] = {k: accessor_map[v] for k, v in p['attributes'].items()}
    doc['accessors'] = accessors
    doc['bufferViews'] = views
    # Only the new index views remain on the former kiosk buffer.
    assert all(v['buffer'] != kiosk_buffer or v['target'] == 34963 for v in views)

    INDEX_BIN.write_bytes(bytes(index_data))
    doc['buffers'][kiosk_buffer] = {'uri': INDEX_BIN.name, 'byteLength': len(index_data)}
    GLTF.write_text(json.dumps(doc, separators=(',', ':')) + '\n', encoding='utf-8')
    KIOSK_BIN.unlink()
    manifest.pop('subway_relocation')
    manifest['subway_removal'] = {
        'ruling': 'Owner, 2026-11-30: the subway entrance in front of the Harukiya is removed.',
        'tool': 'tools/remove_v2_subway_kiosk.py', 'removed': removed, 'removed_nodes': removed_nodes,
        'index_buffer': INDEX_BIN.relative_to(ROOT).as_posix(), 'index_buffer_sha256': sha(INDEX_BIN)}
    manifest['output_sha256'] = sha(GLTF)
    manifest['scope'] = 'Existing gateway extraction with the subway kiosk removed; other triangles unchanged.'
    MANIFEST.write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8')
    print('Removed the subway kiosk:', removed)


if __name__ == '__main__':
    main()
