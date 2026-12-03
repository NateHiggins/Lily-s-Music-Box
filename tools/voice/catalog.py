"""Freeze authored speech and its runtime identities without changing dialogue."""
from __future__ import annotations
import hashlib
import json
from pathlib import Path

import intake


# Only authored JSON and GDScript use Git-portable text hashes. Freeze artifacts,
# audio, reference files and any other binding retain byte-for-byte identity.
SOURCE_HASH_MODE = 'authored-lf-v1'
PROFILE_SOURCE = 'game/data/voice/voice_profiles.json'


def source_digest(path: Path) -> str:
    if path.suffix not in {'.json', '.gd'}:
        return intake.fingerprint(path)
    return hashlib.sha256(path.read_bytes().replace(b'\r\n', b'\n')).hexdigest()


def text_hash(text):
    return hashlib.sha256(text.encode('utf-8')).hexdigest()


def pointer_token(value):
    return str(value).replace('~', '~0').replace('/', '~1')


def safe_node(value):
    # Keep authored safe IDs readable. Encode punctuation injectively; never
    # collapse distinct runtime IDs by replacing every separator with '_'.
    if intake.TOKEN.fullmatch(value) and not value.startswith('encoded_'):
        return value
    return 'encoded_' + value.encode('utf-8').hex()


def apply_speech_projection(row, entry):
    text = row['text']
    if entry['text_sha256'] != row['text_sha256'] or entry['length'] != len(text):
        raise ValueError(f'Stale speech projection: {row["line_id"]}')
    spans = [(turn['start'], turn['end']) for turn in entry['turns']]
    gaps = [(gap['start'], gap['end']) for gap in entry['gaps']]
    cursor = 0
    for start, end in sorted(spans + gaps):
        if type(start) is not int or type(end) is not int or not start == cursor < end <= len(text):
            raise ValueError(f'Invalid speech projection partition: {row["line_id"]}')
        cursor = end
    if cursor != len(text) or spans != sorted(spans):
        raise ValueError(f'Incomplete speech projection: {row["line_id"]}')
    if any(gap.get('kind') not in ('stage_direction', 'separator') for gap in entry['gaps']):
        raise ValueError('Unknown speech projection gap')
    row['segments'] = [dict(part_id=row['line_id'] if len(spans) == 1 else row['line_id'] + f'_speech_{i:03d}',
        profile_id=row['profile_id'], text=text[start:end], start_char=start, end_char=end)
        for i, (start, end) in enumerate(spans)]
    row['stage_directions'] = entry['gaps']
    if not spans:
        row['state'] = 'silent'


def build(root: Path, registry: dict, guest_map=None, extra_rows=(), performance_map=None):
    rows, bindings = [], {}
    speakers = {p['display_name'].casefold(): key for key, p in registry['profiles'].items()}
    speakers.update(nadia='nadia_quell', adela='adela_voss', guests='transient_guests')
    guest_entries = {(row['source'], row['pointer']): row for row in (guest_map or {}).get('entries', [])}
    speech_path = root/'game/data/voice/speech_spans.json'
    if performance_map is None and speech_path.exists():
        performance_map = intake.read_json(speech_path)
    speech_entries = {(row['source'], row['pointer']): row for row in (performance_map or {}).get('entries', [])}

    def add(source, pointer, namespace, runtime_node, profile_id, text, node=None, identity=None,
            voice_profile=None):
        if not isinstance(text, str) or not text.strip():
            raise ValueError(f'Empty speech field {source}:{pointer}')
        relative = source.relative_to(root).as_posix()
        if relative not in bindings:
            bindings[relative] = source_digest(source)
        owner_resident_id = profile_id
        if node and 'speaker' in node:
            profile_id = speakers.get(node['speaker'].casefold(), 'unmapped_speaker')
        if voice_profile is not None:
            variants = registry['profiles'].get(owner_resident_id, {}).get('variants', [])
            if owner_resident_id != 'transient_guests' or voice_profile not in variants:
                raise ValueError(f'Invalid guest voice {source}:{pointer}')
            profile_id = voice_profile
        profile = registry['profiles'].get(profile_id)
        state = 'ready'
        if not any(char.isalnum() for char in text):
            state = 'silent'
        elif node and node.get('spoken') is False:
            state = 'written'
        elif node and node.get('delivery') in ('written', 'silent'):
            state = node['delivery']
        elif not profile:
            state = 'recorded_scene_required' if node and node.get('speaker') == 'THE REEL' else 'unmapped'
        elif profile['delivery'] != 'spoken':
            state = profile['delivery']
        elif not profile.get('reference') and not profile.get('variants'):
            state = 'reference_required'
        identity = identity or intake.line_id(namespace, safe_node(runtime_node))
        row = dict(line_id=identity, namespace=namespace, runtime_node_id=runtime_node,
                   profile_id=profile_id, owner_resident_id=owner_resident_id, source=relative, pointer=pointer, text=text,
                   text_sha256=text_hash(text), state=state, segments=[])
        if state == 'ready' and profile.get('variants'):
            mapped = guest_entries.get((relative, pointer))
            if mapped is None:
                row['state'] = 'turn_map_required'
            else:
                if mapped['text_sha256'] != row['text_sha256']:
                    raise ValueError(f'Stale guest turns: {identity}')
                previous_end = 0
                for i, turn in enumerate(mapped['turns']):
                    voice = turn['profile_id']
                    if voice not in profile['variants']:
                        raise ValueError(f'Unexpected guest voice: {voice}')
                    start, end = turn['start'], turn['end']
                    if type(start) is not int or type(end) is not int or not previous_end <= start < end <= len(text):
                        raise ValueError(f'Invalid guest offsets: {identity}')
                    if any(char.isalnum() for char in text[previous_end:start]):
                        raise ValueError(f'Omitted guest words: {identity}')
                    excerpt = text[turn['start']:turn['end']]
                    if not excerpt.strip():
                        raise ValueError(f'Empty guest turn: {identity}')
                    row['segments'].append(dict(part_id=identity + f'_turn_{i:03d}',
                        profile_id=voice, text=excerpt, start_char=turn['start'], end_char=turn['end']))
                    previous_end = end
                if any(char.isalnum() for char in text[previous_end:]):
                    raise ValueError(f'Omitted guest words: {identity}')
        elif state == 'ready':
            row['segments'] = [dict(part_id=identity, profile_id=profile_id, text=text,
                                    start_char=0, end_char=len(text))]
        if row['state'] == 'ready' and (relative, pointer) in speech_entries:
            if profile.get('variants'):
                raise ValueError('Mixed guest and stage-direction projections need one explicit combined map')
            apply_speech_projection(row, speech_entries[(relative, pointer)])
        row['speech_text'] = ' '.join(segment['text'].strip() for segment in row['segments'])
        row['speech_text_sha256'] = text_hash(row['speech_text'])
        rows.append(row)

    for directory, prefix in [('dialogue', ''), ('mystery', 'mystery_')]:
        for source in sorted((root/'game/data'/directory).glob('*.json')):
            doc = intake.read_json(source)
            if not isinstance(doc.get('nodes'), dict):
                continue
            profile = doc.get('meta', {}).get('resident_id', source.stem)
            for node_id, node in sorted(doc['nodes'].items()):
                if 'line' in node:
                    add(source, '/nodes/' + pointer_token(node_id) + '/line', prefix + source.stem,
                        node_id, profile, node['line'], node)
    source = root/'game/data/case01_dialogue.json'
    for node_id, node in sorted(intake.read_json(source)['nodes'].items()):
        add(source, '/nodes/' + pointer_token(node_id) + '/line', 'case01_dialogue',
            node_id, 'mina_vale', node['line'], node)
    for source in sorted((root/'game/data/opinions').glob('*.json')):
        doc = intake.read_json(source)
        profile = doc['resident_id']
        namespace = 'opinion_' + source.stem
        if doc.get('hook_line'):
            add(source, '/hook_line', namespace, 'op_menu', profile, doc['hook_line'])
        for i, opinion in enumerate(doc['opinions']):
            base = '/opinions/' + str(i)
            runtime = 'op:' + opinion['id']
            add(source, base + '/line', namespace, runtime, profile, opinion['line'])
            if opinion.get('silence_reply'):
                add(source, base + '/silence_reply', namespace, runtime + ':s', profile, opinion['silence_reply'])
            for j, choice in enumerate(opinion.get('choices', [])):
                add(source, base + '/choices/' + str(j) + '/reply', namespace,
                    runtime + ':r' + str(j), profile, choice['reply'])
    # ResidentConversations builds temporary loop_business nodes. Different
    # visits reuse the same panel IDs, so keep the authored beat in the clip ID.
    source = root/'game/data/temporal/performances.json'
    if source.exists():
        performances = intake.read_json(source)
        for resident, profile in performances['profiles'].items():
            base = '/profiles/' + pointer_token(resident)
            namespace = 'loop_profile_' + resident
            if profile['line']:
                add(source, base + '/line', namespace, 'loop_business', resident, profile['line'])
            for activity, reply in profile.get('activities', {}).items():
                add(source, base + '/activities/' + pointer_token(activity) + '/line',
                    namespace, 'loop_business', resident, reply['line'],
                    identity=intake.line_id(namespace, 'activity_' + safe_node(activity)))
        for anchor, visit in performances['anchors'].items():
            for resident, phases in visit['actors'].items():
                namespace = 'loop_visit_' + anchor + '_' + resident
                for i, phase in enumerate(phases):
                    if phase['place'] and phase['line']:
                        pointer = f'/anchors/{pointer_token(anchor)}/actors/{pointer_token(resident)}/{i}/line'
                        add(source, pointer, namespace, 'loop_business', resident, phase['line'],
                            identity=intake.line_id(namespace, f'phase_{i}'))
    source = root/'game/data/temporal/ordinary_performances.json'
    if source.exists():
        for i, encounter in enumerate(intake.read_json(source)['encounters']):
            namespace = 'loop_exchange_' + safe_node(encounter['id'].lower())
            aside_index = len(encounter['lines'])
            for j, turn in enumerate(encounter['lines']):
                runtime = 'loop_business' if j == 0 else f'loop_business_{j}'
                add(source, f'/encounters/{i}/lines/{j}/text', namespace,
                    runtime, turn['speaker'], turn['text'], voice_profile=turn.get('voice_profile'))
                for k, branch_turn in enumerate(turn.get('aside', {}).get('lines', [])):
                    add(source, f'/encounters/{i}/lines/{j}/aside/lines/{k}/text', namespace,
                        f'loop_business_{aside_index}', branch_turn['speaker'], branch_turn['text'])
                    aside_index += 1
    for row in extra_rows:
        sources = row['source_bindings']
        for binding in sources:
            source = root/binding['path']
            actual = source_digest(source)
            if actual != binding['sha256_lf']:
                raise ValueError(f'Stale supplemental speech source: {source}')
            bindings[binding['path']] = actual
        token = text_hash(row['namespace'] + '\0' + row['runtime_node_id'] + '\0' + row['text'])
        identity = intake.line_id('dynamic_' + row['profile_id'], 'entry_' + token)
        add(root/sources[0]['path'], sources[0].get('pointer', 'line:' + str(sources[0].get('line', ''))),
            row['namespace'], row['runtime_node_id'], row['profile_id'], row['text'], identity=identity)
        rows[-1]['runtime_node_is_pattern'] = row.get('runtime_node_is_pattern', False)
        rows[-1]['source_bindings'] = sources
        rows[-1]['owner_resident_id'] = row.get('owner_resident_id', row['profile_id'])
        if 'spoken_form' in row:
            if row.get('component_kind') != 'ticket' or row['text'] != str(row['component_value']):
                raise ValueError('Unverified spoken-number projection')
            import dynamic
            expected = dynamic.number_words(row['component_value'])
            if row['spoken_form'] != expected or rows[-1]['state'] != 'ready':
                raise ValueError('Spoken-number projection does not match the displayed value')
            rows[-1]['segments'] = [dict(part_id=identity, profile_id=row['profile_id'], text=expected,
                                         start_char=0, end_char=len(row['text']))]
            rows[-1]['speech_text'] = expected
            rows[-1]['speech_text_sha256'] = text_hash(expected)
        for field in ('component_kind', 'component_value', 'carrier'):
            if field in row:
                rows[-1][field] = row[field]
    identities = [row['line_id'] for row in rows]
    if len(set(identities)) != len(identities):
        raise ValueError('Duplicate production speech identity')
    return dict(schema_version=1, source_hash_mode=SOURCE_HASH_MODE, source_bindings=bindings, lines=rows)


def verify_sources(root: Path, document):
    fingerprint = intake.fingerprint
    if 'source_hash_mode' in document:
        if document['source_hash_mode'] != SOURCE_HASH_MODE:
            raise ValueError('Unsupported voice source hash mode')
        fingerprint = source_digest
    for relative, digest in document['source_bindings'].items():
        if fingerprint(root/relative) != digest:
            raise ValueError(f'Frozen speech source changed: {relative}')


def verify_profile_snapshot(case: Path, document):
    if 'source_hash_mode' in document:
        if document['source_hash_mode'] != SOURCE_HASH_MODE:
            raise ValueError('Unsupported voice source hash mode')
        expected = document.get('profile_snapshot_sha256')
        if not expected or PROFILE_SOURCE not in document['source_bindings']:
            raise ValueError('Missing frozen profile snapshot binding')
    else:
        expected = document.get('source_bindings', {}).get(PROFILE_SOURCE)
    if expected and intake.fingerprint(case/'profiles.json') != expected:
        raise ValueError('Frozen profile snapshot changed')


def freeze(root: Path, case: Path, extra_rows=()):
    profiles_path = root/PROFILE_SOURCE
    profile_bytes = profiles_path.read_bytes()
    registry = intake.load_profiles(profiles_path)
    guest_path = root/'game/data/voice/guest_turns.json'
    guests = intake.read_json(guest_path) if guest_path.exists() else None
    document = build(root, registry, guests, extra_rows)
    if profiles_path.read_bytes() != profile_bytes:
        raise ValueError('Voice profiles changed during freeze')
    document['source_bindings'][PROFILE_SOURCE] = hashlib.sha256(profile_bytes.replace(b'\r\n', b'\n')).hexdigest()
    document['profile_snapshot_sha256'] = hashlib.sha256(profile_bytes).hexdigest()
    if guests:
        document['source_bindings']['game/data/voice/guest_turns.json'] = source_digest(guest_path)
    speech_path = root/'game/data/voice/speech_spans.json'
    if speech_path.exists():
        document['source_bindings']['game/data/voice/speech_spans.json'] = source_digest(speech_path)
    case.mkdir(parents=True, exist_ok=True)
    target = case/'catalog.json'
    if target.exists():
        raise ValueError(f'Frozen catalog already exists: {target}')
    target.write_text(json.dumps(document, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    (case/'profiles.json').write_bytes(profile_bytes)
    return document
