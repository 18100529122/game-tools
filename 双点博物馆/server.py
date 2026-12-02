# -*- coding: utf-8 -*-
"""双点博物馆 存档词条编辑器 - 本地 Web 服务（多存档标签页版）

多个存档同时打开、独立解析/编辑/保存；词条可跨存档复制。
用法: python server.py  浏览器打开 http://127.0.0.1:8460
"""
import os
import sys
import json
import base64
from http.server import HTTPServer, SimpleHTTPRequestHandler

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import tpm_save
from tpm_save import MPMap, trait_id_list

TRAITS_FULL = json.load(open(os.path.join(HERE, 'traits_full.json'), encoding='utf8'))
K2CN = json.load(open(os.path.join(HERE, 'loc_key2cn.json'), encoding='utf8'))
ROLES = json.load(open(os.path.join(HERE, 'roles_map.json'), encoding='utf8'))
TM_PATH = os.path.join(HERE, 'traits_map.json')
if os.path.exists(TM_PATH):
    for cn, v in json.load(open(TM_PATH, encoding='utf8')).items():
        g = str(v['guid'])
        if g not in TRAITS_FULL:
            TRAITS_FULL[g] = {'name': v['name'], 'guid': v['guid'],
                              'category': v['category'], 'cn': cn}

_state = {'tabs': {}, 'next': 1}


def _term_cn(term):
    if not isinstance(term, str):
        return ''
    t = term.split('/')[-1] if term.startswith('Names/') else term
    if t in K2CN:
        return K2CN[t]
    if term in K2CN:
        return K2CN[term]
    return ''


def staff_display_name(ch):
    nm = ch.get('CharacterName')
    if not isinstance(nm, MPMap):
        return f"#{ch.get('ID')}"
    us = nm.get('UserSpecifiedName')
    if us:
        return str(us)
    first = _term_cn(nm.get('FirstNameTerm')) or str(nm.get('FirstNameTerm', ''))
    last = _term_cn(nm.get('LastNameTerm')) or ''
    if last and 'Surname' in str(nm.get('LastNameTerm', '')):
        return f'{last}·{first}' if first else last
    return f'{first} {last}'.strip()


def role_of(entry):
    q = entry['staff'].get('QualificationsSaveData')
    spec = q.get('Specialisation') if isinstance(q, MPMap) else None
    if isinstance(spec, MPMap):
        qd = spec.get('QualificationDefinition')
        sid = str(qd.get('_id')) if isinstance(qd, MPMap) else None
        info = ROLES.get(sid or '')
        if info:
            return info['cn'].get('ShortDescription') or info['cn'].get('Name') or info['m_Name']
        return f'岗位{sid}'
    return '?'


def trait_info(g):
    v = TRAITS_FULL.get(str(g))
    if v:
        return {'guid': g, 'cn': v.get('cn', str(g)), 'desc': v.get('desc', ''),
                'category': v.get('category', 'other'), 'name': v.get('name', ''),
                'roles': v.get('roles', [])}
    return {'guid': g, 'cn': f'未知词条 {g}', 'desc': '', 'category': 'unknown',
            'name': '', 'roles': []}


def build_data(tab):
    t = _state['tabs'][tab]
    s = t['save']
    staff_out = []
    for e in s.staff_list():
        ch = e.get('char')
        traits = []
        if ch:
            for g in trait_id_list(s, e):
                traits.append(trait_info(g))
        staff_out.append({
            'id': e['id'],
            'name': staff_display_name(ch) if ch else f"#{e['id']}",
            'role': role_of(e),
            'rank': e['rank'],
            'salary': e['salary'],
            'traits': traits,
        })
    meta = s.meta.items[2]
    return {
        'filename': t['filename'],
        'balance_seg1': meta.get('Balance'),
        'balance_seg2': s.root.get('FinanceSaveData').get('Balance'),
        'staff': staff_out,
        'traits_lib': sorted(TRAITS_FULL.values(), key=lambda v: (v.get('category', ''), v.get('cn', ''))),
    }


class Handler(SimpleHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def _json(self, obj, code=200):
        body = json.dumps(obj, ensure_ascii=False).encode('utf-8')
        self.send_response(code)
        self.send_header('Content-Type', 'application/json; charset=utf-8')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path in ('/', '/index.html'):
            body = open(os.path.join(HERE, 'index.html'), 'rb').read()
            self.send_response(200)
            self.send_header('Content-Type', 'text/html; charset=utf-8')
            self.send_header('Content-Length', str(len(body)))
            self.end_headers()
            self.wfile.write(body)
        elif self.path.startswith('/api/data'):
            from urllib.parse import urlparse, parse_qs
            qs = parse_qs(urlparse(self.path).query)
            tab = qs.get('tab', [''])[0]
            if tab not in _state['tabs']:
                self._json({'error': '标签页不存在或已关闭'}, 400)
            else:
                self._json(build_data(tab))
        else:
            self.send_error(404)

    def do_POST(self):
        ln = int(self.headers.get('Content-Length', 0))
        try:
            req = json.loads(self.rfile.read(ln).decode('utf-8')) if ln else {}
        except Exception as e:
            self._json({'error': f'请求解析失败: {e}'}, 400)
            return
        route = self.path
        try:
            if route == '/api/load':
                data = base64.b64decode(req['content'])
                s = tpm_save.Save(data)
                key = 'T%d' % _state['next']
                _state['next'] += 1
                _state['tabs'][key] = {'save': s, 'filename': req.get('name', 'save.sav')}
                self._json({'ok': True, 'tab': key, 'data': build_data(key)})
            elif route == '/api/edit':
                tab = req.get('tab', '')
                s = _state['tabs'].get(tab, {}).get('save')
                if s is None:
                    self._json({'error': '标签页不存在'}, 400)
                    return
                by_id = {e['id']: e for e in s.staff_list()}
                n = 0
                for op in req.get('ops', []):
                    e = by_id.get(op.get('staffId'))
                    if not e:
                        continue
                    ch = e.get('char')
                    tl = s.traits_of(ch) if ch else None
                    if tl is None:
                        continue
                    for g in op.get('remove', []):
                        if g in tl.items:
                            tl.items.remove(g)
                            n += 1
                    for g in op.get('add', []):
                        if g not in tl.items:
                            tl.items.append(g)
                            n += 1
                if req.get('balance') is not None:
                    b = int(req['balance'])
                    s.meta.items[2].set('Balance', b)
                    s.root.get('FinanceSaveData').set('Balance', b)
                    n += 1
                self._json({'ok': True, 'changed': n, 'data': build_data(tab)})
            elif route == '/api/save':
                tab = req.get('tab', '')
                t = _state['tabs'].get(tab)
                if not t:
                    self._json({'error': '标签页不存在'}, 400)
                    return
                data = t['save'].serialize()
                path = req.get('path')
                if path:
                    if os.path.exists(path):
                        bak_dir = os.path.join(HERE, 'backups')
                        os.makedirs(bak_dir, exist_ok=True)
                        bak = os.path.join(bak_dir, 'pre_' + os.path.basename(path))
                        with open(bak, 'wb') as f:
                            f.write(open(path, 'rb').read())
                    with open(path, 'wb') as f:
                        f.write(data)
                    self._json({'ok': True, 'written': len(data), 'path': path,
                                'size_check': os.path.getsize(path) == len(data)})
                else:
                    self._json({'ok': True, 'filename': t['filename'],
                                'content': base64.b64encode(data).decode()})
            elif route == '/api/close':
                tab = req.get('tab', '')
                _state['tabs'].pop(tab, None)
                self._json({'ok': True})
            else:
                self.send_error(404)
        except PermissionError:
            self._json({'error': '写入被拒绝（文件被占用？游戏可能开着，或该目录不允许写入）'}, 409)
        except Exception as e:
            self._json({'error': str(e)}, 500)


if __name__ == '__main__':
    srv = HTTPServer(('127.0.0.1', 8460), Handler)
    print('UI: http://127.0.0.1:8460')
    srv.serve_forever()
