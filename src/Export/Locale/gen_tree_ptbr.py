#!/usr/bin/env python3
"""Generate src/Locale/pt-BR/Tree.lua: passive tree names, stat lines, reminder and flavour texts in pt-BR.

The texts are the official game translations, taken from the RePoE (repoe-fork) exports of the game files.
Stat lines are rendered from the stat ids of each passive in English and Portuguese with the game's stat
descriptions; a pair is only kept when the English rendering equals the line in PoB's tree data.
Lines that cannot be paired by passive (masteries, other tree versions) are matched against the English
descriptions in reverse to recover the stat values, then rendered in Portuguese.

The result is display-only: PoB keeps parsing the English text for calculations.

Usage (from the repository root, needs network access and LuaJIT):
    python3 src/Export/Locale/gen_tree_ptbr.py [treeVersion]   (default 3_30)
"""
import json, math, os, re, subprocess, sys, urllib.request

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
TREE_VERSION = sys.argv[1] if len(sys.argv) > 1 else '3_30'
CACHE = os.path.join(os.environ.get('TMPDIR', '/tmp'), 'pob-locale-cache')
REPOE = 'https://raw.githubusercontent.com/repoe-fork/repoe-fork.github.io/master/data/'
FILES = {
    'stat_value_handlers.json': 'stat_value_handlers.json',
    'en_passive.json': 'stat_translations/passive_skill.json',
    'en_passive_skill_aura.json': 'stat_translations/passive_skill_aura.json',
    'en_passive_skill_variant.json': 'stat_translations/passive_skill_variant.json',
    'en_stat_translations.json': 'stat_translations.json',
    'pt_passive.json': 'Portuguese/stat_translations/passive_skill.json',
    'pt_passive_skill_aura.json': 'Portuguese/stat_translations/passive_skill_aura.json',
    'pt_passive_skill_variant.json': 'Portuguese/stat_translations/passive_skill_variant.json',
    'pt_stat_translations.json': 'Portuguese/stat_translations.json',
    'en_tree_Default.json': 'passive_skill_trees/Default.json',
    'tree_Default.json': 'Portuguese/passive_skill_trees/Default.json',
}
os.makedirs(CACHE, exist_ok=True)
for name, path in FILES.items():
    dest = os.path.join(CACHE, name)
    if not os.path.exists(dest):
        print('Downloading', path)
        urllib.request.urlretrieve(REPOE + path, dest)
R = CACHE + '/'

# Dump PoB's tree (node names, stat lines, reminder/flavour texts, mastery effects) to JSON with LuaJIT
DUMP_LUA = r'''
local t = dofile(arg[1])
local function esc(s) return (s:gsub('\\', '\\\\'):gsub('"', '\\"'):gsub('\n', '\\n'):gsub('\t', '\\t')) end
local function list(l) local o = {} for i, s in ipairs(l or {}) do o[i] = '"' .. esc(s) .. '"' end return '[' .. table.concat(o, ',') .. ']' end
local out = {}
for id, n in pairs(t.nodes) do
	if n.skill then
		local m = {}
		for i, e in ipairs(n.masteryEffects or {}) do m[i] = '{"effect":' .. e.effect .. ',"stats":' .. list(e.stats) .. '}' end
		out[#out + 1] = '{"id":' .. n.skill .. ',"dn":"' .. esc(n.name or '') .. '","sd":' .. list(n.stats) .. ',"rt":' .. list(n.reminderText) .. ',"fl":' .. list(n.flavourText) .. ',"m":[' .. table.concat(m, ',') .. ']}'
	end
end
io.write('[' .. table.concat(out, ',') .. ']')
'''
dumpFile = os.path.join(CACHE, 'dump_tree.lua')
open(dumpFile, 'w').write(DUMP_LUA)
pob = json.loads(subprocess.check_output(['luajit', dumpFile, os.path.join(ROOT, 'src', 'TreeData', TREE_VERSION, 'tree.lua')]))
pob.sort(key=lambda n: n['id'])  # stable output
H = json.load(open(R + 'stat_value_handlers.json'))

def load_index(paths, lang):
    idx = {}
    for p in paths:
        for e in json.load(open(p)):
            tr = e.get(lang)
            if not tr: continue
            key = tuple(e['ids'])
            for sid in e['ids']:
                idx.setdefault(sid, (key, tr))  # first file wins
    return idx

def apply_handler(v, name):
    h = H.get(name)
    if name == 'negate': return -v, None
    if not h or h['type'] != 'int': return v, None
    if h.get('multiplier'): v = v * h['multiplier']
    if h.get('divisor'): v = v / h['divisor']
    if h.get('addend'): v = v + h['addend']
    return v, h.get('precision')

def fmt_num(v, prec):
    if prec is not None:
        s = ('%.' + str(prec) + 'f') % v
        if '.' in s: s = s.rstrip('0').rstrip('.')
        return s
    if abs(v - round(v)) < 1e-9: return str(int(round(v)))
    s = ('%.2f' % v).rstrip('0').rstrip('.')
    return s

def cond_ok(c, v):
    lo, hi, neg = c.get('min'), c.get('max'), c.get('negated')
    ok = (lo is None or v >= lo) and (hi is None or v <= hi)
    return (not ok) if neg else ok

def render(ids, tr, stats, dec=None):
    vals = [stats.get(i, 0) for i in ids]
    for t in tr:
        if all(cond_ok(c, v) for c, v in zip(t['condition'], vals)):
            s = t['string']
            for i, (v, f, hs) in enumerate(zip(vals, t['format'], t['index_handlers'])):
                if f == 'ignore': continue
                prec = None
                for h in hs:
                    v, p = apply_handler(v, h)
                    if p is not None: prec = p
                txt = fmt_num(v, prec)
                if f.startswith('+') and v > 0: txt = '+' + txt
                s = s.replace('{%d}' % i, txt)
            return s
    return None

def render_stats(idx, stats):
    out, done = [], set()
    for sid in stats:
        if sid in done or sid not in idx: continue
        ids, tr = idx[sid]
        done.update(ids)
        r = render(ids, tr, stats)
        if r: out.append((ids, r))
    return out
def load_entries(paths, lang):
    entries, byid = [], {}
    for fi, p in enumerate(paths):
        for e in json.load(open(p)):
            tr = e.get(lang)
            if not tr: continue
            i = len(entries); entries.append((e['ids'], tr, fi))
            for sid in e['ids']:
                byid.setdefault(sid, []).append(i)
    return entries, byid
def render_stats(DB, stats):
    entries, byid = DB
    cand = sorted({i for s in stats for i in byid.get(s, [])})
    used, out = set(), []
    for i in cand:
        ids, tr, fi = entries[i]
        if any(s in used for s in ids if s in stats): continue
        if not any(s in stats for s in ids): continue
        used.update(s for s in ids if s in stats)
        r = render(ids, tr, stats)
        out.append(((fi, tuple(ids)), r))
    return out
MK = re.compile(r'\[([^\]|]*)\|([^\]]*)\]|\[([^\]|]*)\]')
def unmark(s):
    if s: s = s.replace('\u3164', '').replace('\xa0', ' ').replace('\u2026', '...')
    return MK.sub(lambda m: m.group(2) if m.group(2) is not None else m.group(3), s) if s else s
EN = load_entries([R+'en_passive.json', R+'en_passive_skill_aura.json', R+'en_passive_skill_variant.json', R+'en_stat_translations.json'], 'English')
PT = load_entries([R+'pt_passive.json', R+'pt_passive_skill_aura.json', R+'pt_passive_skill_variant.json', R+'pt_stat_translations.json'], 'Portuguese')
ptByIds = {}
for ids, tr, fi in PT[0]:
    ptByIds.setdefault((fi, tuple(ids)), tr)

# ---- reverse matcher
NUM = r'([+-]?\d+(?:\.\d+)?)'
rev = []  # (regex, ids, tr_en, variant_index)
for ids, tr, fi in EN[0]:
    for vi, t in enumerate(tr):
        s = unmark(t['string'])
        pat = re.escape(s)
        idxs = []
        def sub(m):
            idxs.append(int(m.group(1))); return NUM
        pat = re.sub(r'\\\{(\d+)\\\}', sub, pat)
        if not idxs and len(ids) > 3: pass
        rev.append((re.compile('^' + pat + '$'), idxs, (fi, tuple(ids)), tr, vi))
def invert(v, hs):
    for h in reversed(hs):
        if h == 'negate': v = -v; continue
        d = H.get(h)
        if not d or d['type'] != 'int': continue
        if d.get('addend'): v = v - d['addend']
        if d.get('divisor'): v = v * d['divisor']
        if d.get('multiplier'): v = v / d['multiplier']
    return v
def guess(c):
    lo, hi, neg = c.get('min'), c.get('max'), c.get('negated')
    if neg: return (hi + 1) if hi is not None else ((lo - 1) if lo is not None else 0)
    if lo is not None: return lo
    if hi is not None: return hi
    return 1
def rev_translate(line):
    for rx, idxs, ids, tr, vi in rev:
        m = rx.match(line)
        if not m: continue
        t = tr[vi]
        vals = [guess(c) for c in t['condition']]
        for g, i in zip(m.groups(), idxs):
            v = float(g)
            vals[i] = invert(v, t['index_handlers'][i])
            if abs(vals[i] - round(vals[i])) < 1e-6: vals[i] = int(round(vals[i]))
        stats = dict(zip(ids[1], vals))
        if unmark(render(list(ids[1]), tr, stats)) != line: continue
        ptr = ptByIds.get(ids)
        if not ptr: return None
        r = render(list(ids[1]), ptr, stats)
        return unmark(r) if r else None
    return None
en = json.load(open(R+'en_tree_Default.json'))['passives']
pt = json.load(open(R+'tree_Default.json'))['passives']
names, stats, misc = {}, {}, {}
miss = []
multimiss = []
def pair_node(h):
    pairs = {}
    if h not in en or h not in pt: return pairs
    st = en[h]['stats']
    for ids, r in render_stats(EN, st):
        if not r: continue
        ptr = ptByIds.get(ids)
        if not ptr: continue
        p = render(list(ids[1]), ptr, st)
        if not p: continue
        r, p = unmark(r), unmark(p)
        pairs[r] = p
        rl, pl = r.split('\n'), p.split('\n')
        if len(rl) == len(pl) and len(rl) > 1:
            for a, b in zip(rl, pl): pairs[a] = b
    return pairs
total = 0
for n in pob:
    h = str(n['id'])
    if h in pt and h in en and en[h]['name'] == n['dn'] and pt[h]['name'] and pt[h]['name'] != n['dn']:
        names[n['dn']] = pt[h]['name']
    pairs = pair_node(h)
    lines = list(n['sd']) + [s for m in n['m'] for s in m['stats']]
    for s in lines:
        total += 1
        if s in stats: continue
        p = pairs.get(s)
        if p is None:
            if '\n' in s:
                parts = [pairs.get(x) or rev_translate(x) for x in s.split('\n')]
                p = None if None in parts else '\n'.join(parts)
                if p is None: p = rev_translate(s)
            else:
                p = rev_translate(s)
        if p is None: miss.append(s)
        else:
            stats[s] = p
            if '\n' in s:
                sl, pl = s.split('\n'), p.split('\n')
                if len(sl) == len(pl):
                    for x, y in zip(sl, pl): stats.setdefault(x, y)
                else:
                    # different line wrapping: spread the translation over the English lines, extra lines empty
                    multimiss.append(s)
                    if len(pl) > len(sl): pl = pl[:len(sl) - 1] + [' '.join(pl[len(sl) - 1:])]
                    pl = pl + [''] * (len(sl) - len(pl))
                    for x, y in zip(sl, pl): stats.setdefault(x, y)
    # reminder text
    if h in pt and h in en:
        ert = [unmark(x[1]) for x in en[h].get('reminder_text') or []]
        prt = [unmark(x[1]) for x in pt[h].get('reminder_text') or []]
        if len(ert) == len(prt):
            for a, b in zip(ert, prt): misc[a] = b
print('multi-line count mismatch', len(multimiss))
print('lines', total, 'translated keys', len(stats), 'untranslated', len(set(miss)), 'names', len(names))
for line in sorted(set(miss)): print('  untranslated:', line)

# flavour text (keystones / ascendancy notables), keyed by English text joined with \n
flav = {}
for n in pob:
    h = str(n['id'])
    if not n['fl'] or h not in pt or h not in en: continue
    e = unmark(en[h].get('flavour_text') or '').replace('\r', '')
    p = unmark(pt[h].get('flavour_text') or '').replace('\r', '')
    joined = '\n'.join(n['fl'])
    if p and e.strip() == joined.strip():
        flav[joined] = p.strip()
print('flavour', len(flav), 'of', sum(1 for n in pob if n['fl']))

def lstr(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n').replace('\t', '\\t') + '"'
with open(os.path.join(ROOT, 'src', 'Locale', 'pt-BR', 'Tree.lua'), 'w', encoding='utf-8', newline='\n') as f:
    f.write('-- This file is automatically generated, do not edit!\n')
    f.write('-- Passive tree texts in pt-BR (official game translations), keyed by the English text.\n')
    f.write('-- Generated from RePoE (repoe-fork) Portuguese exports; see src/Export/Locale/gen_tree_ptbr.py\n')
    f.write('-- Game data (c) Grinding Gear Games\n\nreturn {\n')
    for sec, dd in (('names', names), ('stats', stats), ('misc', misc), ('flavour', flav)):
        f.write('\t%s = {\n' % sec)
        for k in sorted(dd):
            f.write('\t\t[%s] = %s,\n' % (lstr(k), lstr(dd[k])))
        f.write('\t},\n')
    f.write('}\n')
