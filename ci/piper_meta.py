# Piper voice -> sherpa-onnx form: metadata in the onnx file and tokens.txt
import json, sys, onnx
onnx_path, json_path, tokens_path = sys.argv[1:4]
cfg = json.load(open(json_path, encoding='utf-8'))
with open(tokens_path, 'w', encoding='utf-8') as f:
    for s, i in cfg['phoneme_id_map'].items():
        # sherpa-onnx reads one sound per line as a single letter; espeak gives
        # the letters one by one anyway, so the joined ones (like "aɪ") are left out
        if len(s) != 1:
            print('skip', repr(s))
            continue
        f.write(f"{s} {i[0]}\n")
m = onnx.load(onnx_path)
meta = {
    'model_type': 'vits', 'comment': 'piper',
    'language': cfg['language']['name_english'], 'voice': cfg['espeak']['voice'],
    'has_espeak': 1, 'n_speakers': cfg['num_speakers'], 'sample_rate': cfg['audio']['sample_rate'],
}
for k, v in meta.items():
    p = m.metadata_props.add(); p.key = k; p.value = str(v)
onnx.save(m, onnx_path)
print(meta)
