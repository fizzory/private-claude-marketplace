#!/usr/bin/env python3
"""pagekit.py: the code behind previewing's assemble.sh and check-page.sh (stdlib only).

    pagekit.py assemble REVIEW_DIR [--plan PLAN.md]   write REVIEW_DIR/review.html
    pagekit.py check PAGE_OR_DIR                      print OK/BAD lines, exit 1 on any BAD
    pagekit.py counts PAGE_OR_DIR                     print the per-layer mark counts

assemble reads REVIEW_DIR/_ids.md, the plan copy REVIEW_DIR/_plan.md (or --plan) and the authored
parts under REVIEW_DIR/_parts/, and writes every scaffold part itself: head, sidebar, change strip,
title line, use-case headings, card shells, To review, footer. The rules it follows are
references/page-contract.md; the counting rule is page-contract §2.
"""
import datetime, hashlib, html, os, re, sys
sys.dont_write_bytecode = True
from html.parser import HTMLParser

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(os.path.dirname(HERE), 'assets')
G = {'add': '+', 'del': '−', 'chg': 'Δ'}
STATES = ('add', 'del', 'chg')
VOID = {'area', 'base', 'br', 'col', 'embed', 'hr', 'img', 'input', 'link', 'meta', 'source', 'track', 'wbr'}


# ---------------------------------------------------------------- tree
class Node:
    __slots__ = ('tag', 'attrs', 'kids', 'parent', 'sub')

    def __init__(self, tag, attrs, parent):
        self.tag, self.attrs, self.kids, self.parent, self.sub = tag, attrs, [], parent, None

    def cls(self):
        return set(self.attrs.get('class', '').split())

    def tokens(self, a):
        return set(self.attrs.get(a, '').split())


class TreeBuilder(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.root = Node('#root', {}, None)
        self.cur = self.root

    def _node(self, tag, attrs):
        n = Node(tag, {k: (v if v is not None else '') for k, v in attrs}, self.cur)
        self.cur.kids.append(n)
        return n

    def handle_starttag(self, tag, attrs):
        n = self._node(tag, attrs)
        if tag not in VOID:
            self.cur = n

    def handle_startendtag(self, tag, attrs):
        self._node(tag, attrs)

    def handle_endtag(self, tag):
        x = self.cur
        while x is not self.root and x.tag != tag:
            x = x.parent
        if x is not self.root:
            self.cur = x.parent

    def handle_data(self, d):
        self.cur.kids.append(d)


def parse(text):
    tb = TreeBuilder()
    tb.feed(text)
    tb.close()
    for n in walk(tb.root):
        if n.tag == 'iframe' and 'srcdoc' in n.attrs:
            n.sub = parse(n.attrs['srcdoc'])
    return tb.root


def walk(n, into_sub=False, skip=None):
    """Element nodes under n in document order; into_sub follows srcdoc frames; skip(node) prunes."""
    for k in n.kids:
        if isinstance(k, str):
            continue
        if skip and skip(k):
            continue
        yield k
        yield from walk(k, into_sub, skip)
        if into_sub and k.sub is not None:
            yield from walk(k.sub, into_sub, skip)


def text_of(n, skip=None):
    out = []
    for k in n.kids:
        if isinstance(k, str):
            out.append(k)
        elif not (skip and skip(k)) and k.tag not in ('style', 'script'):
            out.append(text_of(k, skip))
    return ''.join(out)


def by_id(root, i):
    for n in walk(root):
        if n.attrs.get('id') == i:
            return n
    return None


def inside(n, pred):
    p = n.parent
    while p is not None:
        if pred(p):
            return True
        p = p.parent
    return False


# ---------------------------------------------------------------- counting (page-contract §2)
def cell_marks(cell):
    """States of the marks a cell draws: every [data-d] in it, srcdoc frames included, the glyph list excluded."""
    out = []
    for n in walk(cell, into_sub=True, skip=lambda k: k.tag == 'ul' and 'pv-diffs' in k.cls()):
        if n.attrs.get('data-d') in STATES:
            out.append(n.attrs['data-d'])
    return out


def first_variant(cell):
    vr = cell.attrs.get('data-vr')
    return vr is None or '1' in vr.split()


def layer_counts(root):
    c = {k: dict.fromkeys(STATES, 0) for k in ('ui', 'seq', 'data')}
    ui = by_id(root, 'sec-ui')
    if ui is not None:
        for cell in walk(ui):
            if 'pv-v' not in cell.cls() or not first_variant(cell):
                continue
            t, m = cell.tokens('data-view'), cell_marks(cell)
            if 'after' in t:
                c['ui']['add'] += m.count('add')
                c['ui']['chg'] += m.count('chg')
            if 'before' in t:
                c['ui']['del'] += m.count('del')
    for key, sid in (('seq', 'sec-seq'), ('data', 'sec-data')):
        sec = by_id(root, sid)
        if sec is not None:
            for n in walk(sec, into_sub=True):
                if n.attrs.get('data-d') in STATES:
                    c[key][n.attrs['data-d']] += 1
    return c


def fmt_counts(d):
    return ' '.join(f'{G[s]}{d[s]}' for s in STATES)


# ---------------------------------------------------------------- _ids.md and the plan
def parse_ids(path):
    ids = {'slug': '', 'head': {}, 'usecases': [], 'scenarios': {}, 'order': [], 'flows': [], 'questions': [], 'bad': []}
    sec, cur, sub = None, None, None
    for raw in open(path, encoding='utf-8').read().splitlines():
        line = raw.rstrip()
        m = re.match(r'^# Preview ids — (.+)$', line)
        if m:
            ids['slug'] = m.group(1).strip()
            continue
        m = re.match(r'^## (.+)$', line)
        if m:
            sec, cur, sub = m.group(1).strip().lower(), None, None
            continue
        if sec is None:
            m = re.match(r'^([a-z-]+): (.*)$', line)
            if m:
                ids['head'][m.group(1)] = m.group(2).strip()
            continue
        if sec == 'use cases':
            m = re.match(r'^- (\S+) · "([^"]+)"', line)
            if m:
                ids['usecases'].append((m.group(1), m.group(2)))
        elif sec == 'flows':
            m = re.match(r'^- (seq-[a-z0-9-]+) · (.*)$', line)
            if line.startswith('- ') and not m:
                ids['bad'].append(line)
            if m:
                rest = m.group(2)
                t = re.search(r'"([^"]+)"', rest)
                cards = []
                for k in ('owner', 'also'):
                    for v in re.findall(k + r'=([A-Za-z0-9,]+)', rest):
                        cards += [x for x in v.split(',') if x and x != 'none']
                ids['flows'].append({'id': m.group(1), 'title': t.group(1) if t else m.group(1), 'cards': cards})
        elif sec == 'questions':
            m = re.match(r'^- (Q\d+) · (.+)$', line)
            if m:
                ids['questions'].append((m.group(1), m.group(2).strip()))
        elif sec == 'scenarios':
            m = re.match(r'^### (S\d+[a-z]?) — (.+)$', line)
            if m:
                cur = {'id': m.group(1), 'title': m.group(2).strip(), 'kv': {}, 'hops': [], 'variants': []}
                ids['scenarios'][cur['id']] = cur
                ids['order'].append(cur['id'])
                sub = None
                continue
            if cur is None:
                continue
            if line in ('hops:', 'variants:'):
                sub = line[:-1]
                continue
            m = re.match(r'^- (h\d+) · ([^ ]+)(.*)$', line)
            if sub == 'hops' and m:
                cur['hops'].append({'id': m.group(1), 'surface': m.group(2), 'rest': m.group(3)})
                continue
            if sub == 'variants' and line.startswith('- '):
                for v in re.finditer(r'([a-z0-9-]+) "([^"]+)"', line):
                    cur['variants'].append((v.group(1), v.group(2)))
                continue
            if line.startswith('trigger: '):
                cur['kv']['trigger'] = line[len('trigger: '):].strip()
                sub = None
                continue
            for part in line.split(' · '):
                kv = re.match(r'^([a-z_-]+): (.*)$', part.strip())
                if kv:
                    cur['kv'][kv.group(1)] = kv.group(2).strip()
                    sub = None
    return ids


def plan_sha(text):
    return hashlib.sha256(re.sub(r' *✅', '', text).encode('utf-8')).hexdigest()


def split_row(line):
    s = line.strip()
    s = s[1:] if s.startswith('|') else s
    s = s[:-1] if s.endswith('|') else s
    return [c.strip().replace('\x00', '|') for c in re.split(r'\s\|\s', ' ' + s.replace('\\|', '\x00') + ' ')]


def decision_rows(plan_text):
    """Rows of the plan's ## Decision log table as dicts keyed by its header names."""
    m = re.search(r'^## Decision log[^\n]*\n(.*?)(?=^## |\Z)', plan_text, re.M | re.S)
    if not m:
        return []
    head, rows = None, []
    for line in m.group(1).splitlines():
        if not line.strip().startswith('|'):
            continue
        if re.fullmatch(r'[|:\-\s]+', line.strip()):  # separator row, spaced or not
            continue
        cells = split_row(line)
        if head is None:
            head = [c.lower() for c in cells]
            continue
        if all(re.fullmatch(r':?-+:?', c) for c in cells if c):
            continue
        if len(cells) != len(head) and len(cells) > 4:
            cells = cells[:2] + [' | '.join(cells[2:-2])] + [''] * (len(head) - 5) + cells[-2:]
        rows.append(dict(zip(head, cells)))
    return rows


def needed_rows(plan_text):
    return [r for r in decision_rows(plan_text) if r.get('review?', '').strip().lower() == 'needed']


# ---------------------------------------------------------------- assemble
def e(s):
    return html.escape(s, quote=False)


def ea(s):
    return html.escape(s, quote=True)


def cut(s, n=20):
    """The first n words of s, with an ellipsis when it was longer; a code span left open is closed."""
    w = s.split()
    if len(w) <= n:
        return s.strip()
    t = ' '.join(w[:n])
    return (t + '`' if t.count('`') % 2 else t) + '…'


def md_inline(s):
    return re.sub(r'`([^`]+)`', r'<code>\1</code>', e(s))


def part_name(sid, hid):
    m = re.match(r'^S(\d+)([a-z]?)$', sid)
    return f's{int(m.group(1)):02d}{m.group(2)}-{hid}.html'


def read(path):
    return open(path, encoding='utf-8').read()


def asset(name):
    return read(os.path.join(ASSETS, name)).rstrip('\n')


def card_html(slug, s, hop_htmls, flows, ids):
    sid, title = s['id'], s['title']
    cells = []
    for h in hop_htmls:
        for n in walk(parse(h)):
            if 'pv-v' in n.cls():
                cells.append(n)
    has_b = any('before' in c.tokens('data-view') and 'after' not in c.tokens('data-view') for c in cells)
    has_a = any('after' in c.tokens('data-view') and 'before' not in c.tokens('data-view') for c in cells)
    current = any('current' in c.tokens('data-view') for c in cells)
    axes = []
    if s['variants']:
        r = ''.join(f'<input type="radio" name="{sid}-variant" id="{sid}-variant-{v}" data-i="{i}" data-id="{v}"{" checked" if i == 1 else ""}>'
                    f'<label for="{sid}-variant-{v}">{e(lbl)}</label>' for i, (v, lbl) in enumerate(s['variants'], 1))
        axes.append(f'<fieldset class="pv-ax pv-ax-variant"><legend>Variant</legend>{r}</fieldset>')

    def tally(want):
        n = dict.fromkeys(STATES, 0)
        for c in cells:
            if first_variant(c) and want in c.tokens('data-view'):
                for st in cell_marks(c):
                    n[st] += 1
        return ' '.join(f'{G[k]}{n[k]}' for k in STATES if n[k])

    if has_b and has_a:
        a, b = tally('after'), tally('before')
        axes.append(f'<fieldset class="pv-ax pv-ax-view"><legend class="pg-sr">View</legend>'
                    f'<input type="radio" name="{sid}-view" id="{sid}-view-after" data-id="after" checked><label for="{sid}-view-after">After{" " + a if a else ""}</label>'
                    f'<input type="radio" name="{sid}-view" id="{sid}-view-before" data-id="before"><label for="{sid}-view-before">Before{" " + b if b else ""}</label></fieldset>')
    elif not current:
        a = tally('after')
        if a:
            axes.append(f'<span class="pv-count">{a}</span>')
    if any('pv-reflow' in h for h in hop_htmls):
        axes.append(f'<fieldset class="pv-ax pv-ax-width"><legend class="pg-sr">Width</legend>'
                    f'<input type="radio" name="{sid}-width" id="{sid}-width-default" data-id="default" checked><label for="{sid}-width-default">Default</label>'
                    f'<input type="radio" name="{sid}-width" id="{sid}-width-narrow" data-id="narrow"><label for="{sid}-width-narrow">360 px</label></fieldset>')
    chips = ''.join(f' <a class="pv-chip" href="#{f["id"]}">Flow · {e(f["title"])}</a>' for f in flows if sid in f['cards'])
    trig = s['kv'].get('trigger', '')
    trig = trig[:1].upper() + trig[1:]
    path = ''
    parent, same = s['kv'].get('parent'), s['kv'].get('same-as-parent')
    if len(s['hops']) > 1 or (parent and same):
        lis = []
        if parent and same:
            lis.append(f'<li><a class="pv-stub" href="#scn-{parent}">same as {parent} up to {e(same)}</a></li>')
        lis += [f'<li><a href="#scn-{sid}-{h["id"]}"><span class="pv-hop-n">{h["id"]}</span> {e(h["surface"])}</a></li>' for h in s['hops']]
        path = f'<ol class="pv-path" aria-label="Path">{"".join(lis)}</ol>'
    view_default = 'current' if current else 'after'
    return (f'<article class="pv-scn" id="scn-{sid}" data-id="{sid}" data-title="{ea(title)}" data-view-default="{view_default}" aria-labelledby="scn-{sid}-h">\n'
            f'<p class="pv-cap">{sid} · {e(title)}</p>\n'
            f'<div class="pv-scn-bar"><h4 id="scn-{sid}-h"><span class="pv-scn-id">{sid}</span>{e(title)}</h4>{"".join(axes)}</div>\n'
            f'<p class="pv-trig">{e(trig)}{chips}</p>\n{path}'
            f'<div class="pv-stage">\n' + '\n'.join(h.strip() for h in hop_htmls) + '\n</div>\n'
            f'<details class="pv-comment"><summary>Comment on {sid}</summary><label class="pg-sr" for="{sid}-comment">Your comment on {sid}</label>'
            f'<textarea id="{sid}-comment" class="pv-ta" data-key="mentor-preview:{slug}:{sid}" rows="3"></textarea>'
            f'<button type="button" class="pv-copy" hidden>Copy</button><textarea class="pv-fallback" readonly hidden aria-label="Copy this text"></textarea></details>\n'
            f'</article>\n')


def assemble(rd, plan_path=None):
    rd = os.path.abspath(rd)
    parts = os.path.join(rd, '_parts')
    ids = parse_ids(os.path.join(rd, '_ids.md'))
    slug = ids['slug'] or os.path.basename(rd)
    plan_path = plan_path or os.path.join(rd, '_plan.md')
    plan_text = read(plan_path) if os.path.isfile(plan_path) else None
    is_plan = plan_text is not None
    title = ids['head'].get('title')
    if not title and plan_text:
        m = re.search(r'^# (.+)$', plan_text, re.M)
        title = m.group(1).strip() if m else None
    title = title or slug
    now = datetime.datetime.now().strftime('%Y-%m-%d %H:%M')
    sha = plan_sha(plan_text) if is_plan else 'none'
    missing = []
    if ids['bad']:
        print('assemble.sh: unparsed lines under ## Flows: ' + ' | '.join(ids['bad']), file=sys.stderr)
        return 1

    # UI: cards grouped by use case
    scen = scen_dir = os.path.join(parts, '20-scenarios')  # hop files and chrome style files
    styles = sorted(f for f in os.listdir(scen_dir) if f.startswith('001-style') and f.endswith('.html')) if os.path.isdir(scen_dir) else []
    uc_title = dict(ids['usecases'])
    groups = [u for u, _ in ids['usecases']]
    cards = {}
    for sid in ids['order']:
        s = ids['scenarios'][sid]
        if not s['hops']:
            continue
        hop_htmls = []
        for h in s['hops']:
            p = os.path.join(scen, part_name(sid, h['id']))
            if os.path.isfile(p):
                hop_htmls.append(read(p))
            else:
                missing.append(os.path.relpath(p, rd))
        u = s['kv'].get('use_case', '').split()[0] if s['kv'].get('use_case') else ''
        if u not in uc_title:
            u = ''
            if '' not in groups:
                groups.append('')
        cards.setdefault(u, []).append((sid, card_html(slug, s, hop_htmls, ids['flows'], ids)))
    ui = ''
    ncards = sum(len(v) for v in cards.values())
    if ncards:
        ui = '<section id="sec-ui" aria-labelledby="sec-ui-h">\n<h2 id="sec-ui-h">UI</h2>\n' + ''.join(read(os.path.join(scen_dir, f)) for f in styles)
        for u in groups:
            if u not in cards:
                continue
            ui += f'<h3 class="pv-uc" id="uc-{u or "other"}">{(u + " · " + e(uc_title[u])) if u else "Other scenarios"}</h3>\n'
            ui += ''.join(h for _, h in cards[u])
        ui += '</section>\n'

    # Sequence: architecture delta first, then one figure per flow
    seq_bits = []
    arch = os.path.join(parts, '30-architecture.html')
    if os.path.isfile(arch):
        seq_bits.append(read(arch))
    for f in ids['flows']:
        p = os.path.join(parts, f'40-{f["id"]}.html')
        if os.path.isfile(p):
            seq_bits.append(read(p))
        else:
            missing.append(os.path.relpath(p, rd))
    seq = ('<section id="sec-seq" aria-labelledby="sec-seq-h">\n<h2 id="sec-seq-h">Sequence</h2>\n' + '\n'.join(b.strip() for b in seq_bits) + '\n</section>\n') if seq_bits else ''
    datap = os.path.join(parts, '50-data.html')
    data = ('<section id="sec-data" aria-labelledby="sec-data-h">\n<h2 id="sec-data-h">Data</h2>\n' + read(datap).strip() + '\n</section>\n') if os.path.isfile(datap) else ''
    if missing:
        print('assemble.sh: missing parts: ' + ' '.join(missing), file=sys.stderr)
        return 1

    # To review
    rows = decision_rows(plan_text) if is_plan else []
    need = [r for r in rows if r.get('review?', '').strip().lower() == 'needed']
    review = ''
    if is_plan or ids['questions']:
        items = [f'<li data-q="{q}"><b>{q}</b> {md_inline(cut(t))}</li>' for q, t in ids['questions']]
        items += [f'<li data-row="{e(r.get("#", ""))}"><b>{e(r.get("#", ""))}</b> {md_inline(cut(r.get("decision", "")))}</li>' for r in need]
        review = '<section id="sec-review" aria-labelledby="sec-review-h">\n<h2 id="sec-review-h">To review</h2>\n'
        if not ids['questions']:
            review += '<p>Open questions: none.</p>\n'
        review += (f'<ol class="pv-tr">{"".join(items)}</ol>\n' if items else '<p>No decision is marked for review.</p>\n')
        if rows:
            order = [u for u, _ in ids['usecases']]
            seen = [r.get('use case', '') for r in rows]
            gorder = [u for u in order if u in seen] + [u for u in dict.fromkeys(seen) if u not in order and u.lower() != 'general'] + [u for u in dict.fromkeys(seen) if u.lower() == 'general']
            logh = ''
            for u in gorder:
                rs = [r for r in rows if r.get('use case', '') == u]
                name = f'{u} · {uc_title[u]}' if u in uc_title else (u[:1].upper() + u[1:] if u else 'Unassigned')
                logh += (f'<h3>{e(name)}</h3><table><thead><tr><th>#</th><th>decision</th><th>why</th><th>evidence</th><th>result · review?</th></tr></thead><tbody>'
                         + ''.join(f'<tr><td>{e(r.get("#", ""))}</td><td>{md_inline(r.get("decision", ""))}</td><td>{md_inline(r.get("why", ""))}</td>'
                                   f'<td>{md_inline(r.get("evidence", ""))}</td><td>{e(r.get("result", ""))} · {e(r.get("review?", ""))}</td></tr>' for r in rs)
                         + '</tbody></table>')
            review += f'<details class="pv-log"><summary>Full decision log · {len(rows)} rows by use case</summary>{logh}</details>\n'
        review += '</section>\n'

    # strip: counts from the marks the layers hold
    counts = layer_counts(parse(ui + seq + data))
    used = {st for k in counts for st in STATES if counts[k][st]}

    def row(key, label, sid, body, present):
        if not present:
            return f'<tr><th>{label}</th><td class="n">no change</td><td></td></tr>'
        n = fmt_counts(counts[key]) if is_plan else 'as is'
        return f'<tr><th><a href="#{sid}">{label}</a></th><td class="n">{n}</td><td>{body}</td></tr>'

    ui_links = f'{ncards} scenario{"s" if ncards != 1 else ""}' + ''.join(f' · <a href="#uc-{u or "other"}">{u or "other"}</a>' for u in groups if u in cards)
    seq_links = ' · '.join(([f'<a href="#sec-seq">architecture</a>'] if os.path.isfile(arch) else []) + [f'<a href="#{f["id"]}">{e(f["title"])}</a>' for f in ids['flows']])
    droot = parse(data) if data else None
    nfig = sum(1 for n in walk(droot) if n.tag == 'figure') if droot else 0
    nrow = sum(1 for n in walk(droot) if n.tag == 'tr' and inside(n, lambda p: p.tag == 'tbody')) if droot else 0
    data_links = ' · '.join(x for x in ([f'<a href="#sec-data">{nfig} diagram{"s" if nfig != 1 else ""}</a>'] if nfig else []) + ([f'{nrow} contract row{"s" if nrow != 1 else ""}'] if nrow else []))
    legend = ''.join(f'<span class="pv-sw" data-d="{st}">{G[st]}</span>{w}' for st, w in (('add', 'added, solid'), ('del', 'removed, dashed'), ('chg', 'changed, double')) if st in used)
    prov = []
    body_all = ui + seq + data
    if 'data-pv="illus"' in body_all:
        prov.append('<span class="pv-sw-illus" data-pv="illus">illustrative or sample</span>')
    if 'data-gap="untraced"' in body_all:
        prov.append('<span class="pv-sw-gap" data-gap="untraced"></span>not traced')
    if 'data-gap="unspecified"' in body_all:
        prov.append('<span class="pv-sw-gap" data-gap="unspecified"></span>left open')
    strip = ('<section id="sec-changes" aria-labelledby="sec-changes-h">\n<h2 id="sec-changes-h">Changes</h2>\n<table class="pv-strip"><tbody>'
             + row('ui', 'UI', 'sec-ui', ui_links, bool(ui)) + row('seq', 'Sequence', 'sec-seq', seq_links, bool(seq)) + row('data', 'Data', 'sec-data', data_links, bool(data))
             + '</tbody></table>\n'
             + (f'<p class="pv-legend">{legend}</p>\n' if legend else '')
             + (f'<p class="pv-legend">{" · ".join(prov)}</p>\n' if prov else '')
             + '</section>\n')

    # head and sidebar
    renderer = ids['head'].get('renderer', '') + ' ' + ids['head'].get('built-from', '')
    fonts = ('<link href="https://fonts.googleapis.com/css2?family=Geist:wght@400;600&family=Geist+Mono:wght@400;600&display=swap" rel="stylesheet">\n'
             if 'diagram-design' in renderer and (seq or data) else '')
    cdn = ''.join(f'<script src="{ea(u)}"></script>\n' for u in ids['head'].get('cdn', '').split())
    toc = ['<li><a href="#sec-changes">Changes</a></li>']
    if ui:
        sub = ''
        for u in groups:
            if u in cards:
                sub += (f'<li><a href="#uc-{u or "other"}">{(u + " · " + e(uc_title[u])) if u else "Other scenarios"}</a><ol>'
                        + ''.join(f'<li><a href="#scn-{sid}"><span class="pg-id">{sid}</span> <span>{e(ids["scenarios"][sid]["title"])}</span></a></li>' for sid, _ in cards[u]) + '</ol></li>')
        toc.append(f'<li><a href="#sec-ui">UI <span class="pg-n">{ncards}</span></a><ol>{sub}</ol></li>')
    if seq:
        toc.append('<li><a href="#sec-seq">Sequence</a></li>')
    if data:
        toc.append('<li><a href="#sec-data">Data</a></li>')
    if review:
        toc.append(f'<li><a href="#sec-review">To review <span class="pg-n">{len(need) + len(ids["questions"])}</span></a></li>')
    stamp = f'plan @ {sha[:8]} · {now}' if is_plan else f'as of {now}'
    if ids['head'].get('superseded'):
        stamp += ' · superseded by ' + ids['head']['superseded']
    head = (f'<!doctype html>\n<html lang="{ea(ids["head"].get("lang", "en"))}">\n<head>\n<meta charset="utf-8">\n'
            '<meta name="viewport" content="width=device-width, initial-scale=1">\n'
            f'<title>{e(title)} preview</title>\n<meta name="mentor-subject" content="{ea(slug)}">\n<meta name="mentor-plan-sha256" content="{sha}">\n'
            f'{cdn}{fonts}<style>\n{asset("page.css")}\n</style>\n</head>\n<body>\n<a class="pg-skip" href="#main">Skip to the page</a>\n<div class="pg">\n'
            '<aside class="pg-side">\n<details class="pg-toc" open>\n<summary><span>Contents</span><span class="pg-here"></span></summary>\n'
            f'<p class="pg-side-title">{e(title)}</p>\n<nav aria-label="Page contents"><ol>{"".join(toc)}</ol></nav>\n</details>\n'
            '<div class="pg-side-actions">\n<button type="button" class="pv-copy-all" hidden>Copy all comments</button>\n'
            '<button type="button" class="pg-theme" hidden>Switch theme</button>\n<textarea class="pv-fallback" readonly hidden aria-label="Copy this text"></textarea>\n</div>\n</aside>\n'
            f'<div class="pg-main">\n<header class="pg-head"><h1>{e(title)} <span class="pg-stamp">· {stamp}</span></h1>'
            '<p class="pv-noscript">Copy needs scripts, select the text instead.</p><p id="pv-live" class="pg-sr" aria-live="polite"></p></header>\n<main id="main">\n')
    left = [n for n, present in (('UI', ui), ('Sequence', seq), ('Data', data)) if not present]
    foot_bits = []
    if left:
        foot_bits.append(('No change: ' if is_plan else 'Not shown for this subject: ') + ', '.join(left))
    if not os.path.isfile(arch):
        foot_bits.append('no topology change' if is_plan else 'no architecture drawn')
    foot_txt = ' · '.join(foot_bits)
    foot = (f'<footer id="sec-foot"><p>{e(foot_txt[:1].upper() + foot_txt[1:])}.</p></footer>\n</main>\n</div>\n</div>\n'
            f'<script>\n{asset("page.js")}\n</script>\n</body>\n</html>\n')
    page = head + strip + ui + seq + data + review + foot
    out = os.path.join(rd, 'review.html')
    open(out, 'w', encoding='utf-8').write(page)

    # _built.md: the page line; start: is the writer's, end: is open-page.sh's
    bp = os.path.join(rd, '_built.md')
    old = read(bp).splitlines() if os.path.isfile(bp) else []
    keep = [l for l in old if not l.startswith('review.html ')]
    b = page.encode('utf-8')
    keep.append(f'review.html {len(b)} B sha={hashlib.sha256(b).hexdigest()[:12]} assemble.sh')
    open(bp, 'w', encoding='utf-8').write('\n'.join(keep) + '\n')
    print(f'review.html {len(b)} B · UI {fmt_counts(counts["ui"])} · Sequence {fmt_counts(counts["seq"])} · Data {fmt_counts(counts["data"])} · cards {ncards}')
    return 0


# ---------------------------------------------------------------- check (page-contract §8)
CHANGE_TEXT = re.compile('NEW · §|[➊-➓]|pv-newtag|plan leaves open:|not traced:')
MARK_SEL = re.compile(r'\[\s*data-(?:d|pv|gap)\b')


def css_bad(css):
    bad = []
    css = re.sub(r'/\*.*?\*/', '', css, flags=re.S)
    for sel, body in re.findall(r'([^{}]+)\{([^{}]*)\}', css):
        if not MARK_SEL.search(sel):
            continue
        for decl in body.split(';'):
            if ':' not in decl:
                continue
            p = decl.split(':', 1)[0].strip().lower()
            if not (p == 'color' or p.startswith('--') or p.startswith('outline') or p.startswith('background') or p.startswith('text-decoration')):
                bad.append(f'{sel.strip()} {{{p}}}')
    return bad


def visible_lines(root):
    """Note lines a reader sees as loaded: default view and first variant, nothing folded or hidden."""
    chosen = {}
    for card in walk(root):
        if 'pv-scn' in card.cls():
            v = i = None
            for n in walk(card):
                if n.tag == 'input' and 'checked' in n.attrs:
                    if inside(n, lambda p: 'pv-ax-view' in p.cls()):
                        v = n.attrs.get('data-id')
                    if inside(n, lambda p: 'pv-ax-variant' in p.cls()):
                        i = n.attrs.get('data-i')
            chosen[id(card)] = (v, i)

    def card_of(n):
        p = n.parent
        while p is not None and 'pv-scn' not in p.cls():
            p = p.parent
        return p

    hidden_cls = {'pg-sr', 'pv-cap', 'pv-payload', 'pv-noscript', 'pg-side'}

    def skip(n):
        if n.tag in ('style', 'script', 'svg', 'textarea', 'template', 'aside', 'iframe', 'button', 'input'):
            return True
        if n.cls() & hidden_cls or 'hidden' in n.attrs:
            return True
        if n.tag == 'figcaption' and inside(n, lambda p: 'pv-v' in p.cls()):
            return True
        if n.parent is not None and n.parent.tag == 'details' and 'open' not in n.parent.attrs and n.tag != 'summary':
            return True
        if 'pv-v' in n.cls():
            c = card_of(n)
            v, i = chosen.get(id(c), (None, None)) if c is not None else (None, None)
            if v and v not in n.tokens('data-view'):
                return True
            if i and 'data-vr' in n.attrs and i not in n.tokens('data-vr'):
                return True
        return False

    lines = []
    line_tags = {'p', 'li', 'td', 'dd', 'figcaption', 'summary', 'blockquote'}
    scope = [n for n in walk(root) if n.tag in ('main', 'footer') and not inside(n, lambda p: p.tag in ('main', 'footer'))]
    for sc in scope:
        for n in walk(sc, skip=skip):
            if n.tag in line_tags and not inside(n, lambda p: p.tag in line_tags):
                t = ' '.join(text_of(n, skip).split())
                if t:
                    lines.append(t)
    return lines


def check(target):
    page = os.path.join(target, 'review.html') if os.path.isdir(target) else target
    rd = os.path.dirname(os.path.abspath(page))
    raw = open(page, encoding='utf-8', errors='replace').read()
    out = []

    def ok(m):
        out.append('OK   ' + m)

    def bad(m):
        out.append('BAD  ' + m)

    def res(cond, good, badm):
        ok(good) if cond else bad(badm)

    root = parse(raw)
    res(raw[:64].lower().lstrip().startswith('<!doctype html'), 'doctype', 'doctype missing')
    res(raw.rstrip().lower().endswith('</html>'), 'closing </html>', 'page does not end with </html>')
    size = len(raw.encode('utf-8'))
    res(size > 0, f'size {size} B', 'empty page')
    ids = [n.attrs['id'] for n in walk(root) if 'id' in n.attrs]
    dups = sorted({i for i in ids if ids.count(i) > 1})
    res(not dups, f'ids unique ({len(ids)})', 'duplicate ids: ' + ' '.join(dups))
    idset = set(ids)
    hrefs = sorted({n.attrs['href'][1:] for n in walk(root) if n.attrs.get('href', '').startswith('#') and len(n.attrs['href']) > 1})
    dead = [h for h in hrefs if h not in idset]
    res(not dead, f'page links resolve ({len(hrefs)})', 'links with no target: ' + ' '.join(dead))
    n_assets = len(re.findall(r'/\* mentor previewing assets/page\.(?:css|js):', raw))
    res(n_assets == 2 and '{{include ' not in raw, 'assets inlined', f'assets: {n_assets} of 2 inlined')
    def mermaid_fig(n):
        f = n.parent
        while f is not None and 'pv-dd' not in f.cls():
            f = f.parent
        return f is not None and any(k.tag == 'pre' and 'mermaid' in k.cls() for k in walk(f))
    scripts = [n for n in walk(root) if n.tag == 'script' and inside(n, lambda p: 'pv-hop' in p.cls() or 'pv-dd' in p.cls()) and not mermaid_fig(n)]
    res(not scripts, 'no script in hops or diagrams', f'{len(scripts)} script tags in hops or diagrams')
    if size > 1048576:
        out.append('WARN review.html is over 1 MB (shots/ not counted)')

    is_plan = bool(re.search(r'<meta name="mentor-plan-sha256" content="[0-9a-f]{64}"', raw))
    hops = [n for n in walk(root) if 'pv-hop' in n.cls()]

    def hop_name(n):
        h = n
        while h is not None and 'pv-hop' not in h.cls():
            h = h.parent
        return h.attrs.get('id', '?') if h is not None else '?'

    # change text in hops (payloads and their srcdoc bodies)
    hits = []
    skipv = lambda k: 'data-verbatim' in k.attrs
    for h in hops:
        pays = [p for p in walk(h, skip=skipv) if 'pv-payload' in p.cls()]
        texts = [text_of(p, skipv) for p in pays] + [v for p in pays for n in [p] + list(walk(p, into_sub=True, skip=skipv)) for k, v in n.attrs.items() if k != 'srcdoc']
        texts += [text_of(f.sub, skipv) for p in pays for f in walk(p, skip=skipv) if f.sub is not None]
        for t in texts:
            m = CHANGE_TEXT.search(t)
            if m:
                hits.append(f'{h.attrs.get("id", "?")} "{m.group(0)}"')
                break
    res(not hits, 'no change text in a mockup', 'change text in a mockup: ' + ', '.join(hits))

    # marks: single-child wrappers and stand-ins with content
    wrap, full = [], []
    for h in hops:
        for n in walk(h, into_sub=True, skip=lambda k: k.tag == 'svg'):
            inpay = inside(n, lambda p: 'pv-payload' in p.cls() or p.tag == '#root' and p is not root)
            if not inpay:
                continue
            kids = [k for k in n.kids if not isinstance(k, str)]
            txt = ''.join(k for k in n.kids if isinstance(k, str)).strip()
            if 'data-d' in n.attrs and len(kids) == 1 and not txt and n.tag not in VOID:
                wrap.append(f'{h.attrs.get("id", "?")} {n.tag}[data-d] has one child')
            if 'data-gap' in n.attrs and (kids or txt):
                full.append(f'{h.attrs.get("id", "?")} {n.tag}[data-gap]')
    res(not wrap, 'no wrapper marks', 'wrapper mark: ' + '; '.join(wrap))
    res(not full, 'gap stand-ins are empty', 'gap stand-in with content: ' + '; '.join(full))

    # CSS: rules on marks set no layout
    cssbad = []
    for n in walk(root, into_sub=True):
        if n.tag == 'style':
            cssbad += css_bad(text_of(n))
    for n in walk(root, into_sub=True):
        if 'style' in n.attrs and ('data-d' in n.attrs or 'data-gap' in n.attrs or 'data-pv' in n.attrs):
            for decl in n.attrs['style'].split(';'):
                p = decl.split(':', 1)[0].strip().lower()
                if p and decl.count(':') and not (p == 'color' or p.startswith('outline') or p.startswith('background') or p.startswith('text-decoration')):
                    if not ('data-gap' in n.attrs and p in ('width', 'height', 'display', 'min-width', 'min-height', 'vertical-align')):
                        cssbad.append(f'inline style on {n.tag}[data-*] {{{p}}}')
    res(not cssbad, 'mark CSS sets no layout', 'mark CSS sets layout: ' + '; '.join(sorted(set(cssbad))))

    # cells: After marks, single cells, glyph lists
    cells = [n for n in walk(root) if 'pv-v' in n.cls()]
    nomark, single, mism = [], [], []
    for c in cells:
        t, m = c.tokens('data-view'), cell_marks(c)
        where = f'{hop_name(c)} {c.attrs.get("data-view", "")}{" vr=" + c.attrs["data-vr"] if "data-vr" in c.attrs else ""}'
        has_fig = any(n.tag == 'figure' for n in walk(c))
        if is_plan and 'after' in t and has_fig and not m:
            nomark.append(where)
        if {'before', 'after'} <= t and 'diff' not in t and ({'del', 'chg'} & set(m)):
            single.append(where)
        lists = [n for n in walk(c) if n.tag == 'ul' and 'pv-diffs' in n.cls() and not inside(n, lambda p: 'pv-payload' in p.cls())]
        items = [' '.join(text_of(li).split()) for ul in lists for li in ul.kids if not isinstance(li, str) and li.tag == 'li']
        got = {'add': sum(1 for x in items if x.startswith('+')), 'del': sum(1 for x in items if x[:1] in ('−', '-')), 'chg': sum(1 for x in items if x.startswith('Δ'))}
        want = {s: m.count(s) for s in STATES}
        if (m or lists) and got != want:
            mism.append(f'{where}: marks {fmt_counts(want)}, list {fmt_counts(got)}')
    res(not nomark, 'every After frame holds a mark' if is_plan else 'After marks not required (no plan)', 'After cell with no mark: ' + '; '.join(nomark))
    res(not single, 'single cells only add', 'single cell holds − or Δ (draw the pair): ' + '; '.join(single))
    res(not mism, 'glyph lists match their marks', 'glyph list does not match: ' + '; '.join(mism))

    # diagrams
    if is_plan:
        # a diagram: an svg.dd, any svg in Sequence or Data, or any other svg outside the UI layer holding a mark
        in_sec = lambda n, *ids: inside(n, lambda p: p.attrs.get('id') in ids)
        dd = [n for n in walk(root) if n.tag == 'svg' and not inside(n, lambda p: p.tag == 'svg')
              and ('dd' in n.cls() or in_sec(n, 'sec-seq', 'sec-data')
                   or (not in_sec(n, 'sec-ui') and any('data-d' in k.attrs for k in walk(n))))]
        flat = [n.attrs.get('aria-labelledby', '?') for n in dd if not any(k.tag == 'g' and 'data-d' in k.attrs for k in walk(n))]
        res(not flat, f'every diagram shows its delta ({len(dd)})', 'diagram with no g[data-d]: ' + ' '.join(flat))
        nong = sorted({f"{n.attrs.get('aria-labelledby', '?')} {k.tag}" for n in dd for k in walk(n) if 'data-d' in k.attrs and k.tag != 'g'})
        res(not nong, 'every diagram mark is a g group', 'diagram mark on a non-g element: ' + '; '.join(nong))
        noarrow = [n.attrs.get('aria-labelledby', '?') for n in dd if not inside(n, lambda p: p.attrs.get('id') == 'arch')
                   for g in walk(n) if g.attrs.get('data-d') == 'chg' and '→' not in text_of(g)]
        res(not noarrow, 'every changed diagram element reads old → new', 'changed diagram element without old → new: ' + ' '.join(sorted(set(noarrow))))

    # strip
    main = next((n for n in walk(root) if n.tag == 'main'), None)
    first = next((k for k in main.kids if not isinstance(k, str)), None) if main is not None else None
    strip = by_id(root, 'sec-changes')
    rows = [n for n in walk(strip) if n.tag == 'tr'] if strip is not None else []
    labels = [' '.join(text_of(next((k for k in r.kids if not isinstance(k, str) and k.tag == 'th'), r)).split()) for r in rows]
    good = first is not None and first.attrs.get('id') == 'sec-changes' and labels == ['UI', 'Sequence', 'Data']
    res(good, 'change strip first, three rows', f'change strip missing or malformed (first section {first.attrs.get("id") if first is not None else None}, rows {labels})')
    if good and is_plan:
        cnt = layer_counts(root)
        wrong = []
        for r, key in zip(rows, ('ui', 'seq', 'data')):
            n = next((k for k in walk(r) if 'n' in k.cls()), None)
            shown = ' '.join(text_of(n).split()) if n is not None else ''
            want = fmt_counts(cnt[key]) if any(cnt[key].values()) or by_id(root, {'ui': 'sec-ui', 'seq': 'sec-seq', 'data': 'sec-data'}[key]) is not None else 'no change'
            if shown != want:
                wrong.append(f'{key} shows "{shown}", marks give "{want}"')
        res(not wrong, 'strip counts equal the marks', 'strip counts: ' + '; '.join(wrong))

    # repeated visible note lines
    seen, rep = {}, []
    for t in visible_lines(root):
        if len(t) < 30:
            continue
        k = t[:60]
        seen[k] = seen.get(k, 0) + 1
        if seen[k] == 2:
            rep.append(k)
    res(not rep, 'no visible note line repeats', 'repeated visible lines: ' + ' | '.join(rep))

    # To review
    rev = by_id(root, 'sec-review')
    if rev is not None:
        lis = [n for ol in walk(rev) if ol.tag == 'ol' and 'pv-tr' in ol.cls() for n in ol.kids if not isinstance(n, str) and n.tag == 'li']
        stray = [' '.join(text_of(li).split())[:40] for li in lis if 'data-q' not in li.attrs and 'data-row' not in li.attrs]
        rows_shown = {li.attrs['data-row'] for li in lis if 'data-row' in li.attrs}
        qs_shown = {li.attrs['data-q'] for li in lis if 'data-q' in li.attrs}
        probs = [f'not a question or needed row: {s}' for s in stray]
        pp = os.path.join(rd, '_plan.md')
        if os.path.isfile(pp):
            need = {r.get('#', '') for r in needed_rows(read(pp))}
            if rows_shown != need:
                probs.append(f'rows shown {sorted(rows_shown)} but review?: needed rows are {sorted(need)}')
        ip = os.path.join(rd, '_ids.md')
        if os.path.isfile(ip):
            qs = {q for q, _ in parse_ids(ip)['questions']}
            if qs_shown != qs:
                probs.append(f'questions shown {sorted(qs_shown)} but _ids.md lists {sorted(qs)}')
        res(not probs, f'To review holds only open questions and needed rows ({len(lis)})', 'To review: ' + '; '.join(probs))

    print('\n'.join(out))
    return 1 if any(l.startswith('BAD') for l in out) else 0


def main(argv):
    if len(argv) < 2 or argv[0] not in ('assemble', 'check', 'counts'):
        print(__doc__.strip().split('\n\n')[0], file=sys.stderr)
        return 2
    cmd, target = argv[0], argv[1]
    if not os.path.exists(target):
        print(f'pagekit: no such file or directory: {target}', file=sys.stderr)
        return 2
    if cmd == 'assemble':
        plan = argv[argv.index('--plan') + 1] if '--plan' in argv else None
        return assemble(target, plan)
    if cmd == 'check':
        return check(target)
    page = os.path.join(target, 'review.html') if os.path.isdir(target) else target
    c = layer_counts(parse(read(page)))
    print(' · '.join(f'{k} {fmt_counts(c[k])}' for k in ('ui', 'seq', 'data')))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
