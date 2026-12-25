#!/usr/bin/env python3
"""cat.metal -> cat.hlsl: the same cat for Windows. The Metal file stays the only one to edit."""
import pathlib, re, sys
here = pathlib.Path(__file__).parent; s = (here / '../src/cat.metal').read_text()
s = s[:s.index('kernel void paint')]
s = re.sub(r'#include <metal_stdlib>\n|using namespace metal;\n', '', s)
s = re.sub(r'constant (Cat|Coat)& \w+, ?', '', s); s = re.sub(r'constant (Cat|Coat)& \w+\)', ')', s)          # the cat and its coat become global
fn = r'\b(toHead|toEar|earShape|torso|leg|fanned|tailShape|headShape|noseZ|things|fuzz|nearest|shape|normalAt|paintBody|paintHead|paintThing|look)\('
s = re.sub(fn + r'c, k, ', r'\1(', s); s = re.sub(fn + r'c, ', r'\1(', s); s = re.sub(fn + r'k, ', r'\1(', s); s = re.sub(fn + r'k\)', r'\1()', s)
s = re.sub(r'\bthread (float\d?)& ', r'inout \1 ', s); s = re.sub(r'(?m)^constant (float3 SKULL)', r'static const \1', s); s = re.sub(r'(?m)^static (?!const)', '', s)
for a, b in {'fract': 'frac', 'mix': 'lerp', 'in': 'fill', 'out': 'outw', 'line': 'thin', 'noise': 'fog', 'lit': 'bright', 'M_PI_F': '3.14159265', 'set': 'root_', 'look': 'view_', 'half_': 'halfw'}.items(): s = re.sub(rf'\b{a}\b', b, s)
s = re.sub(r'\bfloat3\((-?[\d.]+)\)', r'float3(\1, \1, \1)', s); s = re.sub(r'c\.view_', 'c.look', s); s = s.replace('float4 view_; ', 'float4 look; ')
i = s.index('float3 normalAt('); j = s.index('\n', i)                                                                # as a loop: far less code for the compiler
s = s[:i] + 'float3 normalAt(float3 p) { float3 n = 0; [loop] for (int i = 0; i < 4; i++) { float3 d = i == 0 ? float3(1, -1, -1) : i == 1 ? float3(-1, -1, 1) : i == 2 ? float3(-1, 1, -1) : float3(1, 1, 1); n += d * shape(p + d * 0.2, 0.25); } return normalize(n); }' + s[j:]
s = s.replace('for (int i = 0; i < 90; i++)', '[loop] for (int i = 0; i < 90; i++)')
k = s.index('float hash('); s = s[:k] + 'cbuffer A : register(b0) { Cat c; }\ncbuffer B : register(b1) { Coat k; }\nRWStructuredBuffer<uint> pixels : register(u0);\n\n' + s[k:]
s += '''
[numthreads(8, 8, 1)]
void paint(uint3 g : SV_DispatchThreadID) {
  if (g.x >= uint(c.frame.z) || g.y >= uint(c.frame.w)) return;
  int n = int(c.cam.w); float4 sum = 0; [loop] for (int m = 0; m < n * n; m++) sum += view_(float2(c.frame.x + (g.x + (m % n + 0.5) / n) / c.cam.z, c.frame.y - (g.y + (m / n + 0.5) / n) / c.cam.z));
  uint4 o = uint4(round(saturate(sum / (n * n)) * 255)); pixels[g.y * uint(c.frame.z) + g.x] = o.b | o.g << 8 | o.r << 16 | o.a << 24;
}
'''
left = re.findall(r'\b(thread|constant|fract|mix|kernel|device)\b', s); assert not left, left
(here / 'cat.hlsl').write_text(s); print('cat.hlsl', len(s.splitlines()), 'lines')
