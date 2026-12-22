"""Firestore REST documents -> plain JSON files (db/<collection>/<doc>.json) for R2."""
import json, os, sys, urllib.request, urllib.parse

BASE = 'https://firestore.googleapis.com/v1/projects/chinnari-1cc41/databases/(default)/documents'

def val(v):
    if 'nullValue' in v: return None
    if 'booleanValue' in v: return v['booleanValue']
    if 'integerValue' in v: return int(v['integerValue'])
    if 'doubleValue' in v: return v['doubleValue']
    if 'timestampValue' in v: return v['timestampValue']
    if 'stringValue' in v: return v['stringValue']
    if 'referenceValue' in v: return v['referenceValue']
    if 'geoPointValue' in v: return v['geoPointValue']
    if 'bytesValue' in v: return v['bytesValue']
    if 'arrayValue' in v: return [val(x) for x in v['arrayValue'].get('values', [])]
    if 'mapValue' in v: return {k: val(x) for k, x in v['mapValue'].get('fields', {}).items()}
    return None

def get(url):
    try:
        with urllib.request.urlopen(url, timeout=60) as r: return json.load(r)
    except Exception as e:
        print('READ FAIL', url, e); return None

out = sys.argv[1]
def save(name, fields):
    p = os.path.join(out, name + '.json'); os.makedirs(os.path.dirname(p), exist_ok=True)
    d = {k: val(x) for k, x in fields.items()}
    json.dump(d, open(p, 'w'), ensure_ascii=False, separators=(',', ':'))
    print('saved', name, os.path.getsize(p), 'bytes', 'keys:', ','.join(list(d)[:8]))

d = get(BASE + '/config/catalog')
if d and 'fields' in d: save('config/catalog', d['fields'])
else: sys.exit('catalog not readable')

v = get(BASE + '/stats/views')
if v and 'fields' in v: save('stats/views', v['fields'])

tok = ''
while True:
    r = get(BASE + '/stats?pageSize=300' + ('&pageToken=' + urllib.parse.quote(tok) if tok else ''))
    if not r: break
    for doc in r.get('documents', []):
        save('stats/' + doc['name'].rsplit('/', 1)[1], doc.get('fields', {}))
    tok = r.get('nextPageToken')
    if not tok: break
