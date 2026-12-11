#!/usr/bin/env python3
"""roblox/src から Roblox のプレイスファイル（.rbxlx）を作る。

  python3 roblox/tools/build_place.py   → roblox/build/genju.rbxlx
"""
import os
import itertools
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'src')
OUT = os.path.join(ROOT, 'build', 'genju.rbxlx')
_ref = itertools.count()


def read(rel):
    with open(os.path.join(SRC, rel), encoding='utf-8') as f:
        s = f.read()
    assert ']]>' not in s, rel
    return s


def item(cls, name, props='', children=(), source=None):
    p = f'<string name="Name">{escape(name)}</string>' + props
    if source is not None:
        p += f'<ProtectedString name="Source"><![CDATA[{source}]]></ProtectedString>'
    kids = ''.join(children)
    return f'<Item class="{cls}" referent="RBX{next(_ref):08X}"><Properties>{p}</Properties>{kids}</Item>'


def build():
    shared = [item('ModuleScript', n, source=read(f'shared/{n}.lua')) for n in ('CardData', 'Config', 'Battle', 'Images', 'Lore', 'CardEn', 'LangEn', 'Lang')]
    tree = [
        item('Workspace', 'Workspace'),
        item('Players', 'Players', '<bool name="CharacterAutoLoads">false</bool>'),
        item('ReplicatedStorage', 'ReplicatedStorage', children=[item('Folder', 'Shared', children=shared)]),
        item('ServerScriptService', 'ServerScriptService', children=[item('Script', 'Main', source=read('server/Main.server.lua'))]),
        item('StarterPlayer', 'StarterPlayer', children=[
            item('StarterPlayerScripts', 'StarterPlayerScripts', children=[item('LocalScript', 'UI', source=read('client/UI.client.lua'))]),
        ]),
    ]
    xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
           'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
           '<Meta name="ExplicitAutoJoints">true</Meta>' + ''.join(tree) + '</roblox>')
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, 'w', encoding='utf-8') as f:
        f.write(xml)
    return OUT


if __name__ == '__main__':
    out = build()
    print(out, os.path.getsize(out), 'bytes')
