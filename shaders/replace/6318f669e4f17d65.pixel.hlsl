// 6318f669e4f17d65, pixel: a fullscreen post pass (three inputs, one
// render target). What the values mean is not read here; the arithmetic
// is the translation's, which is the console's.
//
// The code: the translation decompiled in two steps (dxil-spirv, then
// SPIRV-Cross), with one change to the SPIR-V between them: dxil-spirv's
// helper for a first-lane read (a ballot of the lanes that are no
// helpers, its lowest bit, a shuffle), which SPIRV-Cross cannot write,
// is OpGroupNonUniformBroadcastFirst, written WaveReadLaneFirst, the
// translation's own operation. Bindings restored as the translation
// makes them (README "Bindings"): user data b0 space0, 12 dwords, of
// which dwords 8 and 9 are read as view tables' bases (through t252);
// t252 and t253 space1; immediate samplers s0, s1 and s2; heap views
// typed as the translation's handles (ByteAddressBuffer,
// Texture2D<float4>, Buffer<float4>, Texture1D<float4>,
// Texture3D<float4>, Texture2DArray<float4>). The signature is the
// translation's, register for register: SV_Position (register 0,
// noperspective, xy used), TEXCOORD0 (1, linear, xyz used), TEXCOORD1
// (2, linear, x used); SV_Target0 xyzw.
//
// Three changes from the translation, marked where they are:
// - the decompile scalarized the translation's vector raw loads (57 of
//   its 110 rawBufferLoads read four dwords) into per-dword loads.
//   Exact consecutive patterns are recombined: 25 Load4, 3 Load3 and
//   7 Load2 in place of the scalar loads they came from. Same receiver,
//   same dwords, byte offset a multiple of 4 by construction, and
//   out-of-bounds components read 0 either way.
// - the 34 reads of the t252 slot table, which name only 27 distinct
//   (table, offset) pairs, are read once each at the top of frag_main
//   (tbl_0 to tbl_26) and reused.
// - 16 further ByteAddressBuffer loads whose receiver and address are
//   the same at every site (8 distinct loads, ld_0 to ld_7) are read
//   once beside them and reused. The table bases are user-data dwords,
//   the reads are pure, and an out-of-bounds ByteAddressBuffer load
//   returns 0, so reading each once, unconditionally, changes nothing
//   observable. The program writes nothing but its render target, so
//   no aliasing assumption is needed. Compiled: 109 rawBufferLoads
//   against the translation's 110 (the decompile alone made 212);
//   heap handles 35 in both.
//
// Everything else is the translation's. There are no manual
// float-to-half conversions in this program (no sequence marker, no
// legacyF16ToF32), no loops and no waterfall loops; the 13 first-lane
// reads are broadcasts and are kept. The zero-guarded multiplies
// (60 of 96) and the 22 divisions stay: dropping either is a
// visual-comparison change, not a bit-identical one. There are no
// manual quad derivatives here.
//
// Not established:
// - The decompile is taken to compute what the translation computes
//   (dxil-spirv and SPIRV-Cross); the results were not compared with
//   the translation's or the console's by running either. The compiled
//   samples (10 + 12 level), texture loads (7), format buffer loads
//   (5), output stores (5), first-lane reads (13) and helper-lane
//   reads (3) match the translation's in number.
// - No pipeline was made of this file offline; the signature was
//   compared part for part with the translation's (registers, masks,
//   types, interpolation modes) and matches, and the resource
//   bindings match.

#include "view_heap_layout.hlsli"

static uint _103;

cbuffer UserData : register(b0, space0) { uint4 ud[3]; };

ByteAddressBuffer _32 : register(t252, space1);   // the tables' lists of view slots
ByteAddressBuffer _33 : register(t253, space1);   // per slot, the raw view's shift
SamplerState _42 : register(s0, space0);
SamplerState _43 : register(s1, space0);
SamplerState _44 : register(s2, space0);

ByteAddressBuffer heap_bab(uint i) { ByteAddressBuffer r = ResourceDescriptorHeap[i]; return r; }
Texture2D<float4> heap_tex2d(uint i) { Texture2D<float4> r = ResourceDescriptorHeap[i]; return r; }
Buffer<float4> heap_buf4(uint i) { Buffer<float4> r = ResourceDescriptorHeap[i]; return r; }
Texture1D<float4> heap_tex1d(uint i) { Texture1D<float4> r = ResourceDescriptorHeap[i]; return r; }
Texture3D<float4> heap_tex3d(uint i) { Texture3D<float4> r = ResourceDescriptorHeap[i]; return r; }
Texture2DArray<float4> heap_tex2darray(uint i) { Texture2DArray<float4> r = ResourceDescriptorHeap[i]; return r; }

static float4 gl_FragCoord;
static float4 TEXCOORD;
static float TEXCOORD_1;
static float4 SV_Target;

struct SPIRV_Cross_Input
{
    noperspective float4 gl_FragCoord : SV_Position;
    float4 TEXCOORD : TEXCOORD0;
    float TEXCOORD_1 : TEXCOORD1;
};

struct SPIRV_Cross_Output
{
    float4 SV_Target : SV_Target0;
};

uint WaveReadFirstLane(uint _643, bool _644)
{
    return WaveReadLaneFirst(_643);
}

void frag_main()
{
    uint4 _63 = ud[2];
    uint _64 = _63.y;
    uint _116 = _63.x;
    uint tbl_0 = _32.Load(min((((_64 + 1344u) >> 5u) << 2u), 2147483584u));
    uint tbl_1 = _32.Load(min((((_64 + 1024u) >> 5u) << 2u), 2147483584u));
    uint tbl_2 = _32.Load(min((((_64 + 1216u) >> 5u) << 2u), 2147483584u));
    uint tbl_3 = _32.Load(min((((_64 + 320u) >> 5u) << 2u), 2147483584u));
    uint tbl_4 = _32.Load(min((((_64 + 128u) >> 5u) << 2u), 2147483584u));
    uint tbl_5 = _32.Load(min((((_64 + 1152u) >> 5u) << 2u), 2147483584u));
    uint tbl_6 = _32.Load(min((((_116 + 128u) >> 5u) << 2u), 2147483584u));
    uint tbl_7 = _32.Load(min(((_64 >> 5u) << 2u), 2147483584u));
    uint tbl_8 = _32.Load(min((((_64 + 256u) >> 5u) << 2u), 2147483584u));
    uint tbl_9 = _32.Load(min((((_64 + 448u) >> 5u) << 2u), 2147483584u));
    uint tbl_10 = _32.Load(min((((_64 + 1184u) >> 5u) << 2u), 2147483584u));
    uint tbl_11 = _32.Load(min((((_64 + 928u) >> 5u) << 2u), 2147483584u));
    uint tbl_12 = _32.Load(min((((_116 + 192u) >> 5u) << 2u), 2147483584u));
    uint tbl_13 = _32.Load(min((((_64 + 1312u) >> 5u) << 2u), 2147483584u));
    uint tbl_14 = _32.Load(min((((_116 + 672u) >> 5u) << 2u), 2147483584u));
    uint tbl_15 = _32.Load(min((((_64 + 1248u) >> 5u) << 2u), 2147483584u));
    uint tbl_16 = _32.Load(min((((_64 + 704u) >> 5u) << 2u), 2147483584u));
    uint tbl_17 = _32.Load(min((((_64 + 576u) >> 5u) << 2u), 2147483584u));
    uint tbl_18 = _32.Load(min((((_64 + 96u) >> 5u) << 2u), 2147483584u));
    uint tbl_19 = _32.Load(min((((_64 + 768u) >> 5u) << 2u), 2147483584u));
    uint tbl_20 = _32.Load(min((((_64 + 1120u) >> 5u) << 2u), 2147483584u));
    uint tbl_21 = _32.Load(min((((_64 + 192u) >> 5u) << 2u), 2147483584u));
    uint tbl_22 = _32.Load(min((((_64 + 992u) >> 5u) << 2u), 2147483584u));
    uint tbl_23 = _32.Load(min((((_64 + 32u) >> 5u) << 2u), 2147483584u));
    uint tbl_24 = _32.Load(min((((_64 + 160u) >> 5u) << 2u), 2147483584u));
    uint tbl_25 = _32.Load(min((((_64 + 1280u) >> 5u) << 2u), 2147483584u));
    uint tbl_26 = _32.Load(min((((_64 + 1056u) >> 5u) << 2u), 2147483584u));
    uint ld_0 = _33.Load(min((min((tbl_12), 2097151u) << 2u), 2147483584u));
    uint ld_1 = heap_bab((min(((((tbl_0) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_0)), NULL_SLOT))).Load(((min((((((tbl_0) >> 31u) != 0u) ? ((tbl_0) << 4u) : 0u) + 640u), 2147483584u) >> 2u)) << 2u);
    uint ld_2 = heap_bab((min(((((tbl_0) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_0)), NULL_SLOT))).Load(((min((((((tbl_0) >> 31u) != 0u) ? ((tbl_0) << 4u) : 0u) + 640u), 2147483584u) >> 2u) + 3u) << 2u);
    uint ld_3 = heap_bab((min(((((tbl_0) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_0)), NULL_SLOT))).Load(((min((((((tbl_0) >> 31u) != 0u) ? ((tbl_0) << 4u) : 0u) + 896u), 2147483584u) >> 2u) + 1u) << 2u);
    uint ld_4 = heap_bab((min(((((tbl_0) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_0)), NULL_SLOT))).Load(((min((((((tbl_0) >> 31u) != 0u) ? ((tbl_0) << 4u) : 0u) + 896u), 2147483584u) >> 2u) + 2u) << 2u);
    uint ld_5 = heap_bab((min(((((tbl_0) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_0)), NULL_SLOT))).Load(((min((((((tbl_0) >> 31u) != 0u) ? ((tbl_0) << 4u) : 0u) + 896u), 2147483584u) >> 2u) + 3u) << 2u);
    uint ld_6 = heap_bab((min(((((tbl_0) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_0)), NULL_SLOT))).Load(min((((((tbl_0) >> 31u) != 0u) ? ((tbl_0) << 4u) : 0u) + 912u), 2147483584u));
    uint ld_7 = heap_bab(min(((((tbl_12) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_12)), NULL_SLOT)).Load(min((((1520u + ((((tbl_12) >> 31u) != 0u) ? ((tbl_12) << 4u) : ld_0)) < ((((tbl_12) >> 31u) != 0u) ? ((tbl_12) << 4u) : ld_0)) ? 1520u : (1520u + ((((tbl_12) >> 31u) != 0u) ? ((tbl_12) << 4u) : ld_0))), 2147483584u));
    uint _85 = tbl_0;
    bool _89 = (_85 >> 31u) != 0u;
    uint _94 = _89 ? (_85 << 4u) : 0u;
    uint _95 = min((_89 ? HEAP_VIEW_SLOT : _85), NULL_SLOT);
    uint _102 = min((_94 + 1296u), 2147483584u) >> 2u;
    float4 _111 = asfloat(uint4(_103, heap_bab(_95).Load((_102 + 1u) << 2u), _103, heap_bab(_95).Load((_102 + 3u) << 2u)));
    uint _113 = asuint(_111.y);
    bool _114 = _113 != 0u;
    uint _130;
    if (_113 == 0u)
    {
        _130 = 0u;
    }
    else
    {
        _130 = (heap_bab(_95).Load(min((_94 + 1280u), 2147483584u)) != 0u) ? 4294967295u : 0u;
    }
    uint _134 = min((_94 + 784u), 2147483584u) >> 2u;
    float4 _147 = asfloat(heap_bab(_95).Load4((_134) << 2u));
    float _148 = _147.x;
    float _149 = _147.y;
    float _150 = _147.z;
    float _151 = _147.w;
    uint _175 = min(_94, 2147483584u) >> 2u;
    float4 _183 = asfloat(uint4(_103, _103, heap_bab(_95).Load((_175 + 2u) << 2u), heap_bab(_95).Load((_175 + 3u) << 2u)));
    float _184 = _183.z;
    precise float _194 = _183.w + 1.0f;
    bool _196 = heap_bab(_95).Load(min((_94 + 1040u), 2147483584u)) != 0u;
    precise float _197 = _194 - heap_tex2d(min(tbl_1, NULL_SLOT)).SampleLevel(_42, float2(TEXCOORD.x, TEXCOORD.y), 0.0f).x;
    precise float _198 = 1.0f / _197;
    precise float _199 = _184 * _198;
    float _203 = _199;
    float4 _219 = heap_tex2d(min(tbl_2, NULL_SLOT)).Sample(_43, float2(TEXCOORD.x, TEXCOORD.y));
    uint _227 = min((_94 + 656u), 2147483584u) >> 2u;
    float4 _240 = asfloat(heap_bab(_95).Load4((_227) << 2u));
    uint _248 = min((_94 + 672u), 2147483584u) >> 2u;
    float4 _261 = asfloat(heap_bab(_95).Load4((_248) << 2u));
    uint _269 = min((_94 + 688u), 2147483584u) >> 2u;
    float4 _282 = asfloat(heap_bab(_95).Load4((_269) << 2u));
    uint _290 = min((_94 + 704u), 2147483584u) >> 2u;
    float4 _303 = asfloat(heap_bab(_95).Load4((_290) << 2u));
    float _304 = _303.x;
    float _305 = _303.y;
    float _306 = _303.z;
    float _307 = _303.w;
    float4 _323 = heap_tex2d(min(tbl_3, NULL_SLOT)).SampleLevel(_44, float2(TEXCOORD.x, TEXCOORD.y), 0.0f);
    float _335 = asfloat(heap_bab(_95).Load(min((_94 + 800u), 2147483584u)));
    uint _336 = asuint(_335);
    precise float _337 = 1.0f - _323.w;
    float _338 = mad(_337, _219.x, _323.x);
    float _339 = mad(_337, _219.y, _323.y);
    float _340 = mad(_337, _219.z, _323.z);
    precise float _341 = TEXCOORD.y - _261.w;
    float _342 = clamp(_341, 0.0f, 1.0f);
    uint _353 = min(tbl_4, NULL_SLOT);
    float4 _356 = heap_tex2d(_353).Load(int3(uint2(2u, 0u), 0u));
    float _359 = _356.x;
    float _360 = _356.y;
    float _361 = _356.z;
    precise float _362 = _305 * TEXCOORD.y;
    precise float _368 = _304 * _342;
    precise float _374 = _240.w + clamp(_362, 0.0f, 1.0f);
    float _375 = clamp(_374, 0.0f, 1.0f);
    precise float _376 = clamp(_368, 0.0f, 1.0f) - _282.w;
    float _377 = clamp(_376, 0.0f, 1.0f);
    float _378 = mad(_306, _359, _240.x);
    uint _379 = asuint(_378);
    float _380 = mad(_306, _359, _240.y);
    uint _381 = asuint(_380);
    float _382 = mad(_306, _359, _240.z);
    uint _383 = asuint(_382);
    float _384 = mad(_307, _360, _261.y);
    uint _385 = asuint(_384);
    float _393 = (((_336 | _379) & 2147483647u) == 0u) ? asfloat(_336 & _379) : max(_335, _378);
    float _400 = (((_336 | _381) & 2147483647u) == 0u) ? asfloat(_336 & _381) : max(_335, _380);
    float _407 = (((_336 | _383) & 2147483647u) == 0u) ? asfloat(_336 & _383) : max(_335, _382);
    float _408 = mad(_307, _360, _261.x);
    uint _409 = asuint(_408);
    float _410 = mad(_307, _360, _261.z);
    uint _411 = asuint(_410);
    uint _415 = min((_94 + 720u), 2147483584u) >> 2u;
    float4 _428 = asfloat(heap_bab(_95).Load4((_415) << 2u));
    float _429 = _428.x;
    uint _436 = min((_94 + 736u), 2147483584u) >> 2u;
    float4 _449 = asfloat(heap_bab(_95).Load4((_436) << 2u));
    uint _457 = min((_94 + 752u), 2147483584u) >> 2u;
    float4 _470 = asfloat(heap_bab(_95).Load4((_457) << 2u));
    uint _478 = min((_94 + 768u), 2147483584u) >> 2u;
    float4 _491 = asfloat(heap_bab(_95).Load4((_478) << 2u));
    float _493 = _491.y;
    float _494 = _491.z;
    float _495 = _491.w;
    float _502 = (((_336 | _385) & 2147483647u) == 0u) ? asfloat(_336 & _385) : max(_335, _384);
    float _509 = (((_336 | _409) & 2147483647u) == 0u) ? asfloat(_336 & _409) : max(_335, _408);
    float _516 = (((_336 | _411) & 2147483647u) == 0u) ? asfloat(_336 & _411) : max(_335, _410);
    float _517 = mad(_429, _361, _282.x);
    uint _518 = asuint(_517);
    float _519 = mad(_429, _361, _282.y);
    uint _520 = asuint(_519);
    float _521 = mad(_429, _361, _282.z);
    uint _522 = asuint(_521);
    float _529 = (((_336 | _518) & 2147483647u) == 0u) ? asfloat(_336 & _518) : max(_335, _517);
    float _536 = (((_336 | _520) & 2147483647u) == 0u) ? asfloat(_336 & _520) : max(_335, _519);
    float _543 = (((_336 | _522) & 2147483647u) == 0u) ? asfloat(_336 & _522) : max(_335, _521);
    precise float _544 = _529 + _393;
    precise float _545 = _536 + _400;
    precise float _546 = _543 + _407;
    precise float _547 = (-0.0f) - _509;
    precise float _551 = (-0.0f) - _502;
    precise float _553 = (-0.0f) - _516;
    float _555 = mad(_150, mad(_544, 0.5f, _547), _509);
    float _556 = mad(_150, mad(_545, 0.5f, _551), _502);
    float _557 = mad(_150, mad(_546, 0.5f, _553), _516);
    precise float _558 = _555 - _393;
    precise float _559 = _556 - _400;
    precise float _560 = _557 - _407;
    float _561 = mad(_558, _375, _393);
    float _562 = mad(_559, _375, _400);
    float _563 = mad(_560, _375, _407);
    precise float _564 = _529 - _555;
    precise float _565 = _536 - _556;
    precise float _566 = _543 - _557;
    precise float _570 = TEXCOORD.x - _470.x;
    float _571 = clamp(_570, 0.0f, 1.0f);
    precise float _572 = mad(_564, _377, _555) - _561;
    precise float _573 = mad(_565, _377, _556) - _562;
    precise float _574 = mad(_566, _377, _557) - _563;
    precise float _575 = _493 * _571;
    float _581 = mad(_572, TEXCOORD.y, _561);
    float _582 = mad(_574, TEXCOORD.y, _563);
    float _583 = mad(_573, TEXCOORD.y, _562);
    precise float _584 = clamp(_575, 0.0f, 1.0f) - _491.x;
    float _585 = clamp(_584, 0.0f, 1.0f);
    float4 _586 = heap_tex2d(_353).Load(int3(uint2(3u, 0u), 0u));
    float _588 = _586.x;
    float _589 = _586.y;
    float _590 = _586.z;
    precise float _591 = _494 * TEXCOORD.x;
    precise float _597 = _449.x + clamp(_591, 0.0f, 1.0f);
    float _598 = clamp(_597, 0.0f, 1.0f);
    float _599 = mad(_149, _590, _470.y);
    uint _600 = asuint(_599);
    float _601 = mad(_495, _588, _428.y);
    uint _602 = asuint(_601);
    float _603 = mad(_149, _590, _470.z);
    uint _604 = asuint(_603);
    float _605 = mad(_149, _590, _470.w);
    uint _606 = asuint(_605);
    float _607 = mad(_495, _588, _428.z);
    uint _608 = asuint(_607);
    uint _616 = asuint((((_336 | _600) & 2147483647u) == 0u) ? asfloat(_336 & _600) : max(_335, _599));
    float _623 = (((_336 | _602) & 2147483647u) == 0u) ? asfloat(_336 & _602) : max(_335, _601);
    float _624 = mad(_495, _588, _428.w);
    uint _625 = asuint(_624);
    uint _633 = asuint((((_336 | _606) & 2147483647u) == 0u) ? asfloat(_336 & _606) : max(_335, _605));
    float _640 = (((_336 | _608) & 2147483647u) == 0u) ? asfloat(_336 & _608) : max(_335, _607);
    bool _641 = IsHelperLane();
    uint _655 = WaveReadFirstLane(_616, _641);
    bool _656 = IsHelperLane();
    uint _665 = asuint((((_336 | _604) & 2147483647u) == 0u) ? asfloat(_336 & _604) : max(_335, _603));
    float _666 = mad(_148, _589, _449.y);
    uint _667 = asuint(_666);
    bool _668 = IsHelperLane();
    uint _669 = WaveReadFirstLane(_633, _668);
    float _671 = mad(_148, _589, _449.z);
    uint _672 = asuint(_671);
    float _673 = asfloat(_656 ? _616 : _655);
    precise float _674 = _673 + _623;
    uint _675 = asuint(_674);
    bool _676 = IsHelperLane();
    uint _677 = WaveReadFirstLane(_665, _676);
    float _679 = mad(_148, _589, _449.w);
    uint _680 = asuint(_679);
    float _687 = (((_336 | _625) & 2147483647u) == 0u) ? asfloat(_336 & _625) : max(_335, _624);
    float _694 = (((_336 | _667) & 2147483647u) == 0u) ? asfloat(_336 & _667) : max(_335, _666);
    bool _695 = IsHelperLane();
    uint _696 = WaveReadFirstLane(_675, _695);
    float _698 = asfloat(_656 ? _665 : _677);
    precise float _699 = _698 + _640;
    uint _700 = asuint(_699);
    float _707 = (((_336 | _672) & 2147483647u) == 0u) ? asfloat(_336 & _672) : max(_335, _671);
    float _714 = (((_336 | _680) & 2147483647u) == 0u) ? asfloat(_336 & _680) : max(_335, _679);
    uint _718 = min((_94 + 80u), 2147483584u) >> 2u;
    float2 _725 = asfloat(heap_bab(_95).Load2((_718) << 2u));
    float _726 = _725.x;
    bool _729 = IsHelperLane();
    uint _730 = WaveReadFirstLane(_700, _729);
    float _732 = asfloat(_656 ? _633 : _669);
    precise float _733 = _732 + _687;
    uint _734 = asuint(_733);
    bool _735 = IsHelperLane();
    uint _736 = WaveReadFirstLane(_734, _735);
    precise float _739 = (-0.0f) - _694;
    uint _741 = asuint(mad(asfloat(_656 ? _675 : _696), 0.5f, _739));
    bool _742 = IsHelperLane();
    uint _743 = WaveReadFirstLane(_741, _742);
    precise float _746 = (-0.0f) - _707;
    uint _748 = asuint(mad(asfloat(_656 ? _700 : _730), 0.5f, _746));
    float _750 = mad(asfloat(_656 ? _741 : _743), _151, _694);
    bool _751 = IsHelperLane();
    uint _752 = WaveReadFirstLane(_748, _751);
    precise float _755 = (-0.0f) - _714;
    float _757 = mad(_151, mad(asfloat(_656 ? _734 : _736), 0.5f, _755), _714);
    precise float _758 = _750 - _623;
    uint _759 = asuint(_758);
    float _761 = mad(asfloat(_656 ? _748 : _752), _151, _707);
    precise float _763 = _732 - _757;
    bool _764 = IsHelperLane();
    uint _765 = WaveReadFirstLane(_759, _764);
    precise float _767 = _761 - _640;
    uint _768 = asuint(_767);
    float _770 = mad(asfloat(_656 ? _759 : _765), _598, _623);
    bool _771 = IsHelperLane();
    uint _772 = WaveReadFirstLane(_768, _771);
    precise float _774 = _757 - _687;
    float _775 = mad(_774, _598, _687);
    precise float _776 = _698 - _761;
    float _778 = mad(asfloat(_656 ? _768 : _772), _598, _640);
    precise float _779 = _673 - _750;
    precise float _782 = _582 * _340;
    float _786 = _782;
    precise float _788 = mad(_763, _585, _757) - _775;
    precise float _789 = mad(_776, _585, _761) - _778;
    precise float _790 = mad(_779, _585, _750) - _770;
    float _791 = mad(_788, TEXCOORD.x, _775);
    precise float _792 = _583 * _339;
    float _796 = _792;
    float _797 = mad(_789, TEXCOORD.x, _778);
    float _798 = mad(_790, TEXCOORD.x, _770);
    precise float _799 = _581 * _338;
    float _803 = _799;
    precise float _804 = _786 * _791;
    float _808 = _804;
    precise float _810 = _796 * _797;
    float _814 = _810;
    precise float _816 = _803 * _798;
    float _820 = _816;
    uint _1002;
    uint _1003;
    uint _1004;
    if (asuint(_726) == 0u)
    {
        _1002 = asuint(_820);
        _1003 = asuint(_808);
        _1004 = asuint(_814);
    }
    else
    {
        float4 _830 = asfloat(uint4(_103, _103, _103, heap_bab(_95).Load(((min((_94 + 608u), 2147483584u) >> 2u) + 3u) << 2u)));
        float _831 = _830.w;
        uint _965;
        if (asuint(_831) == 0u)
        {
            _965 = 0u;
        }
        else
        {
            uint _837 = min((_94 + 592u), 2147483584u) >> 2u;
            float4 _850 = asfloat(heap_bab(_95).Load4((_837) << 2u));
            float _853 = _850.z;
            float _854 = _850.w;
            uint _858 = min((_94 + 624u), 2147483584u) >> 2u;
            float4 _871 = asfloat(heap_bab(_95).Load4((_858) << 2u));
            float _872 = _871.x;
            float _874 = _871.z;
            uint _879 = min((_94 + 640u), 2147483584u) >> 2u;
            float4 _886 = asfloat(uint4(ld_1, _103, _103, ld_2));
            float _888 = _886.w;
            precise float _889 = TEXCOORD.x - _850.x;
            precise float _890 = TEXCOORD.y - _850.y;
            precise float _891 = _874 * _889;
            precise float _896 = _872 * _889;
            float _900 = mad(_871.w, _890, _891);
            float _901 = mad(_871.y, _890, _896);
            precise float _902 = _854 * _900;
            float _906 = _902;
            precise float _907 = _853 * _901;
            float _911 = _907;
            precise float _912 = (-0.0f) - _886.x;
            float _914 = mad(_911, _911, mad(_906, _906, _912));
            precise float _915 = _888 * _914;
            float _919 = _915;
            float _924 = ((asuint(_919) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _919);
            bool _925 = 1.0f > _924;
            precise float _926 = (-10.0f) * _924;
            precise float _933 = 1.0f - (_925 ? exp2(_925 ? (_926) : _924) : _924);
            float _934 = _925 ? _933 : _924;
            bool _935 = !_925;
            precise float _936 = (-2.0f) + _934;
            float _938 = _935 ? _936 : _914;
            precise float _939 = (-1.0f) + _934;
            float _941 = _935 ? _939 : _934;
            precise float _943 = 10.0f * _938;
            float _955 = asfloat(_935 ? (((0.0f < _941) && _935) ? asuint(_935 ? exp2(_935 ? (_943) : _914) : _914) : 0u) : asuint(_941));
            precise float _956 = 0.9980499744415283203125f + _955;
            float _958 = _935 ? _956 : _955;
            precise float _959 = _831 * _958;
            _965 = asuint(_959);
        }
        float _966 = asfloat(_965);
        float _973 = clamp(mad(clamp(((_965 & 2147483647u) == 0u) ? _966 : max(_966, _966), 0.0f, 1.0f), _725.y, _726), 0.0f, 1.0f);
        float4 _988 = heap_tex2d(min(tbl_5, NULL_SLOT)).Sample(_43, float2(TEXCOORD.x, TEXCOORD.y));
        precise float _993 = _988.x - _820;
        precise float _994 = _988.y - _814;
        precise float _995 = _988.z - _808;
        _1002 = asuint(mad(_993, _973, _820));
        _1003 = asuint(mad(_995, _973, _808));
        _1004 = asuint(mad(_994, _973, _814));
    }
    uint _1013 = tbl_6;
    bool _1015 = (_1013 >> 31u) != 0u;
    float _1035 = asfloat(heap_bab(min((_1015 ? HEAP_VIEW_SLOT : _1013), NULL_SLOT)).Load(min((_1015 ? (_1013 << 4u) : _33.Load(min((min(_1013, 2097151u) << 2u), 2147483584u))), 2147483584u)));
    float _1036 = asfloat(_1004);
    precise float _1037 = _1035 * _1036;
    float _1041 = _1037;
    float _1043 = asfloat(_1002);
    precise float _1044 = _1035 * _1043;
    float _1047 = _1044;
    float _1049 = asfloat(_1003);
    precise float _1050 = _1035 * _1049;
    float _1053 = _1050;
    precise float _1055 = 0.7153999805450439453125f * _1041;
    float _1061 = mad(0.07209999859333038330078125f, _1053, mad(0.2125000059604644775390625f, _1047, _1055));
    uint _1063 = asuint(_1061);
    float _1064 = 0.039999999105930328369140625f + _1061;
    float _1066 = 1.0f * rcp(_1064);
    float _1067 = 0.039999999105930328369140625f * _1066;
    uint _1100;
    if (_196)
    {
        _1100 = asuint(heap_buf4(min(tbl_7, NULL_SLOT)).Load(min(0u, 134217727u)).x);
    }
    else
    {
        _1100 = uint3(_103, _103, heap_bab(_95).Load(((min((_94 + 992u), 2147483584u) >> 2u) + 2u) << 2u)).z;
    }
    float _1101 = asfloat(_1100);
    float _1106 = clamp(((_1100 & 2147483647u) == 0u) ? _1101 : max(_1101, _1101), 0.0f, 1.0f);
    uint _1107 = asuint(_1106);
    uint _1133;
    if (_196)
    {
        _1133 = asuint(heap_buf4(min(tbl_7, NULL_SLOT)).Load(min(0u, 134217727u)).y);
    }
    else
    {
        _1133 = uint4(_103, _103, _103, heap_bab(_95).Load(((min((_94 + 992u), 2147483584u) >> 2u) + 3u) << 2u)).w;
    }
    float _1134 = asfloat(_1133);
    float _1139 = clamp(((_1133 & 2147483647u) == 0u) ? _1134 : max(_1134, _1134), 0.0f, 1.0f);
    uint _1140 = asuint(_1139);
    bool _1141 = IsHelperLane();
    uint _1142 = WaveReadFirstLane(_1107, _1141);
    bool _1143 = IsHelperLane();
    bool _1145 = IsHelperLane();
    uint _1146 = WaveReadFirstLane(_1140, _1145);
    uint _1634;
    if (((_1143 ? _1140 : _1146) | (_1143 ? _1107 : _1142)) == 0u)
    {
        _1634 = asuint(TEXCOORD.z);
    }
    else
    {
        float4 _1164 = heap_tex2d(min(tbl_8, NULL_SLOT)).Sample(_43, float2(TEXCOORD.x, TEXCOORD.y));
        float _1166 = _1164.x;
        float _1167 = _1164.y;
        float _1168 = _1164.z;
        uint _1172 = min((_94 + 1072u), 2147483584u) >> 2u;
        float3 _1180 = asfloat(uint3(_103, heap_bab(_95).Load((_1172 + 1u) << 2u), heap_bab(_95).Load((_1172 + 2u) << 2u)));
        float _1181 = _1180.y;
        float _1183 = _1180.z;
        float _1185 = _1035 * _1167;
        float _1188 = _1185;
        float _1189 = _1035 * _1166;
        float _1193 = _1035 * _1168;
        float _1197 = 0.7153999805450439453125f * _1188;
        float _1201 = mad(0.07209999859333038330078125f, _1193, mad(0.2125000059604644775390625f, _1189, _1197));
        float _1203 = min(_1201, _1181);
        float _1217 = ((((asuint(_1201) & 2147483647u) > 2139095040u) || ((asuint(_1181) & 2147483647u) > 2139095040u)) || ((asuint(_1183) & 2147483647u) > 2139095040u)) ? min(_1203, _1183) : max(_1203, min(max(_1201, _1181), _1183));
        uint _1218 = asuint(_1217);
        uint _1277;
        if (_196)
        {
            float _1259 = asfloat(heap_bab(_95).Load(min((_94 + 1024u), 2147483584u)));
            float _1269 = 1.0f * rcp(((((897988541u | _1218) & 2147483647u) == 0u) ? asfloat(897988541u & _1218) : max(9.9999999747524270787835121154785e-07f, _1217)));
            float _1270 = _1259 * _1269;
            _1277 = asuint(log2(_1270));
        }
        else
        {
            uint _1222 = min((_94 + 896u), 2147483584u) >> 2u;
            float4 _1233 = asfloat(uint4(_103, ld_3, ld_4, ld_5));
            float _1244 = _1233.w + _1217;
            float _1246 = log2(_1244);
            float _1247 = _1233.z + mad(asfloat(ld_6), _1217, -10.0f);
            float _1248 = 0.693147182464599609375f * _1246;
            _1277 = asuint(mad(_1233.y, _1248, _1247));
        }
        uint _1281 = min((_94 + 1008u), 2147483584u) >> 2u;
        float4 _1294 = asfloat(heap_bab(_95).Load4((_1281) << 2u));
        float _1295 = _1294.x;
        uint _1296 = asuint(_1295);
        float _1297 = _1294.y;
        uint _1298 = asuint(_1297);
        float _1299 = _1294.z;
        uint _1300 = asuint(_1299);
        float _1301 = _1294.w;
        uint _1302 = asuint(_1301);
        uint _1385;
        if (_196)
        {
            uint _1305 = min((_94 + 1024u), 2147483584u) >> 2u;
            float4 _1316 = asfloat(uint4(_103, heap_bab(_95).Load((_1305 + 1u) << 2u), heap_bab(_95).Load((_1305 + 2u) << 2u), heap_bab(_95).Load((_1305 + 3u) << 2u)));
            uint _1379;
            if (asuint(_1316.w) == 0u)
            {
                float _1322 = _1297 - _1295;
                float _1323 = asfloat(_1277);
                float _1324 = min(_1323, _1295);
                float _1338 = 1.0f * rcp(_1322);
                float _1339 = (((((_1277 & 2147483647u) > 2139095040u) || ((_1296 & 2147483647u) > 2139095040u)) || ((_1298 & 2147483647u) > 2139095040u)) ? min(_1324, _1297) : max(_1324, min(max(_1323, _1295), _1297))) - _1295;
                float _1340 = _1339 * _1338;
                float4 _1361 = heap_tex1d(min(tbl_9, NULL_SLOT)).SampleLevel(_43, _1340, 0.0f);
                float _1362 = _1361.x;
                float _1364 = min(_1362, _1299);
                _1379 = asuint(((((asuint(_1362) & 2147483647u) > 2139095040u) || ((_1300 & 2147483647u) > 2139095040u)) || ((_1302 & 2147483647u) > 2139095040u)) ? min(_1364, _1301) : max(_1364, min(max(_1362, _1299), _1301)));
            }
            else
            {
                _1379 = asuint(_1316.z);
            }
            _1385 = asuint(mad(_1316.y, asfloat(_1379), asfloat(_1277)));
        }
        else
        {
            _1385 = _1277;
        }
        uint _1389 = min((_94 + 1056u), 2147483584u) >> 2u;
        float4 _1402 = asfloat(heap_bab(_95).Load4((_1389) << 2u));
        float _1403 = _1402.x;
        float _1405 = _1402.y;
        float _1407 = _1402.z;
        float _1408 = _1402.w;
        float _1414 = asfloat(_1385);
        float _1415 = min(_1414, _1403);
        bool _1423 = (asuint(_1403) & 2147483647u) > 2139095040u;
        bool _1425 = (asuint(_1405) & 2147483647u) > 2139095040u;
        float _1428 = ((((_1385 & 2147483647u) > 2139095040u) || _1423) || _1425) ? min(_1415, _1405) : max(_1415, min(max(_1414, _1403), _1405));
        float _1437 = abs(_1428);
        float _1438 = _1408 * _1437;
        float _1446 = _1407 + mad(_1438, asfloat(((0.0f < _1428) || (0.0f > _1428)) ? (1065353216u | (2147483648u & asuint(_1428))) : 0u), _1428);
        float _1448 = min(_1446, _1403);
        float _1458 = (((((asuint(_1446) & 2147483647u) > 2139095040u) || _1423) || _1425) ? min(_1448, _1405) : max(_1448, min(max(_1446, _1403), _1405))) - TEXCOORD_1;
        float _1459 = mad(clamp(((_1107 & 2147483647u) == 0u) ? _1106 : max(_1106, _1106), 0.0f, 1.0f), _1458, TEXCOORD_1);
        uint _1587;
        if (_196)
        {
            uint _1494 = min((_94 + 1024u), 2147483584u) >> 2u;
            float4 _1507 = asfloat(heap_bab(_95).Load4((_1494) << 2u));
            float _1508 = _1507.x;
            float _1516 = 1.0f * rcp(((((897988541u | _1063) & 2147483647u) == 0u) ? asfloat(897988541u & _1063) : max(9.9999999747524270787835121154785e-07f, _1061)));
            float _1517 = _1508 * _1516;
            float _1522 = log2(_1517);
            uint _1582;
            if (asuint(_1507.w) == 0u)
            {
                float _1529 = _1297 - _1295;
                float _1530 = min(_1522, _1295);
                float _1544 = 1.0f * rcp(_1529);
                float _1545 = (((((asuint(_1522) & 2147483647u) > 2139095040u) || ((_1296 & 2147483647u) > 2139095040u)) || ((_1298 & 2147483647u) > 2139095040u)) ? min(_1530, _1297) : max(_1530, min(max(_1522, _1295), _1297))) - _1295;
                float _1546 = _1545 * _1544;
                float4 _1564 = heap_tex1d(min(tbl_9, NULL_SLOT)).SampleLevel(_43, _1546, 0.0f);
                float _1565 = _1564.x;
                float _1567 = min(_1565, _1299);
                _1582 = asuint(((((asuint(_1565) & 2147483647u) > 2139095040u) || ((_1300 & 2147483647u) > 2139095040u)) || ((_1302 & 2147483647u) > 2139095040u)) ? min(_1567, _1301) : max(_1567, min(max(_1565, _1299), _1301)));
            }
            else
            {
                _1582 = asuint(_1507.z);
            }
            _1587 = asuint(mad(_1507.y, asfloat(_1582), _1522));
        }
        else
        {
            uint _1462 = min((_94 + 896u), 2147483584u) >> 2u;
            float4 _1473 = asfloat(uint4(_103, ld_3, ld_4, ld_5));
            float _1483 = _1473.w + _1061;
            float _1484 = log2(_1483);
            float _1485 = 0.693147182464599609375f * _1484;
            float _1489 = _1473.z + mad(asfloat(ld_6), _1061, -10.0f);
            _1587 = asuint(mad(_1473.y, _1485, _1489));
        }
        float _1588 = asfloat(_1587);
        float _1589 = min(_1588, _1403);
        float _1598 = ((((_1587 & 2147483647u) > 2139095040u) || _1423) || _1425) ? min(_1589, _1405) : max(_1589, min(max(_1588, _1403), _1405));
        float _1610 = abs(_1598);
        float _1611 = _1408 * _1610;
        float _1618 = _1407 + mad(_1611, asfloat(((0.0f < _1598) || (0.0f > _1598)) ? (1065353216u | (2147483648u & asuint(_1598))) : 0u), _1598);
        float _1620 = min(_1618, _1403);
        float _1630 = (((((asuint(_1618) & 2147483647u) > 2139095040u) || _1423) || _1425) ? min(_1620, _1405) : max(_1620, min(max(_1618, _1403), _1405))) - _1459;
        _1634 = asuint(exp2(mad(clamp(((_1140 & 2147483647u) == 0u) ? _1139 : max(_1139, _1139), 0.0f, 1.0f), _1630, _1459)));
    }
    uint _1637 = min((_94 + 608u), 2147483584u) >> 2u;
    float4 _1650 = asfloat(heap_bab(_95).Load4((_1637) << 2u));
    float _1654 = _1650.w;
    uint _1791;
    uint _1792;
    uint _1793;
    if (asuint(_1654) == 0u)
    {
        _1791 = asuint(_1041);
        _1792 = asuint(_1047);
        _1793 = asuint(_1053);
    }
    else
    {
        uint _1659 = min((_94 + 592u), 2147483584u) >> 2u;
        float4 _1672 = asfloat(heap_bab(_95).Load4((_1659) << 2u));
        float _1675 = _1672.z;
        float _1676 = _1672.w;
        uint _1679 = min((_94 + 624u), 2147483584u) >> 2u;
        float4 _1692 = asfloat(heap_bab(_95).Load4((_1679) << 2u));
        float _1693 = _1692.x;
        float _1695 = _1692.z;
        uint _1699 = min((_94 + 640u), 2147483584u) >> 2u;
        float4 _1706 = asfloat(uint4(ld_1, _103, _103, ld_2));
        float _1708 = _1706.w;
        precise float _1709 = TEXCOORD.x - _1672.x;
        precise float _1710 = TEXCOORD.y - _1672.y;
        precise float _1711 = _1695 * _1709;
        precise float _1716 = _1693 * _1709;
        float _1720 = mad(_1692.w, _1710, _1711);
        float _1721 = mad(_1692.y, _1710, _1716);
        precise float _1722 = _1676 * _1720;
        float _1726 = _1722;
        precise float _1727 = _1675 * _1721;
        float _1731 = _1727;
        precise float _1732 = (-0.0f) - _1706.x;
        float _1734 = mad(_1731, _1731, mad(_1726, _1726, _1732));
        precise float _1735 = _1708 * _1734;
        float _1739 = _1735;
        float _1744 = ((asuint(_1739) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _1739);
        bool _1745 = 1.0f > _1744;
        precise float _1746 = (-10.0f) * _1744;
        precise float _1752 = 1.0f - (_1745 ? exp2(_1745 ? (_1746) : _1744) : _1744);
        float _1753 = _1745 ? _1752 : _1744;
        bool _1754 = !_1745;
        precise float _1755 = (-2.0f) + _1753;
        float _1756 = _1754 ? _1755 : _1734;
        precise float _1757 = (-1.0f) + _1753;
        float _1758 = _1754 ? _1757 : _1753;
        precise float _1760 = 10.0f * _1756;
        float _1771 = asfloat(_1754 ? (((0.0f < _1758) && _1754) ? asuint(_1754 ? exp2(_1754 ? (_1760) : _1734) : _1734) : 0u) : asuint(_1758));
        precise float _1772 = 0.9980499744415283203125f + _1771;
        float _1773 = _1754 ? _1772 : _1771;
        precise float _1774 = _1654 * _1773;
        float _1778 = _1774;
        precise float _1779 = (-0.0f) - _1047;
        precise float _1781 = (-0.0f) - _1053;
        precise float _1783 = (-0.0f) - _1041;
        _1791 = asuint(mad(mad(_1650.y, _1041, _1783), _1778, _1041));
        _1792 = asuint(mad(mad(_1650.x, _1047, _1779), _1778, _1047));
        _1793 = asuint(mad(mad(_1650.z, _1053, _1781), _1778, _1053));
    }
    uint _2845;
    uint _2846;
    uint _2847;
    if (_114)
    {
        uint _1891 = min((_94 + 960u), 2147483584u) >> 2u;
        float4 _1904 = asfloat(heap_bab(_95).Load4((_1891) << 2u));
        uint _2015;
        if (asuint(_1904.x) == 0u)
        {
            _2015 = 1065353216u;
        }
        else
        {
            float4 _1908 = heap_tex2d(_353).Load(int3(uint2(4u, 0u), 0u));
            float _1924 = log2(TEXCOORD.z);
            precise float _1925 = 9.9999999392252902907785028219223e-09f + _1061;
            float _1927 = log2(_1925);
            precise float _1928 = 9.9999999392252902907785028219223e-09f + _1908.y;
            precise float _1929 = 9.9999999392252902907785028219223e-09f + _1908.z;
            float _1930 = log2(_1928);
            precise float _1932 = log2(_1929) - _1930;
            uint _1933 = asuint(_1932);
            precise float _1934 = _1927 - _1930;
            precise float _1935 = _1924 + _1927;
            precise float _1944 = 0.96875f * _1934;
            float _1948 = 1.0f * rcp(((((841731191u | _1933) & 2147483647u) == 0u) ? asfloat(841731191u & _1933) : max(9.9999999392252902907785028219223e-09f, _1932)));
            float4 _1967 = heap_tex3d(min(tbl_10, NULL_SLOT)).Sample(_43, float3(TEXCOORD.x, TEXCOORD.y, mad(_1944, _1948, 0.015625f)));
            float _1969 = _1967.x;
            float _1970 = _1967.y;
            float4 _1985 = heap_tex2d(min(tbl_11, NULL_SLOT)).Sample(_43, float2(TEXCOORD.x, TEXCOORD.y));
            float _1987 = _1985.x;
            float _1989 = 1.0f * rcp(_1970);
            precise float _1992 = _1969 * _1989;
            float _1999 = asfloat((0.001000000047497451305389404296875f > _1970) ? asuint(_1987) : asuint(_1992));
            precise float _2000 = _1987 - _1999;
            precise float _2001 = _1999 + _1924;
            precise float _2002 = (-2.4739310741424560546875f) - _1935;
            float _2004 = mad(asfloat(heap_bab(_95).Load(min((_94 + 976u), 2147483584u))), _2000, _2001);
            precise float _2005 = 2.4739310741424560546875f + _2004;
            precise float _2007 = _1935 - _2004;
            _2015 = asuint(exp2(mad(asfloat((0.0f < _2005) ? asuint(_1904.z) : asuint(_1904.y)), _2005, mad(_1904.w, _2007, _2002))));
        }
        uint _2025 = tbl_12;
        bool _2027 = (_2025 >> 31u) != 0u;
        uint _2041 = _2027 ? (_2025 << 4u) : ld_0;
        uint _2042 = 1520u + _2041;
        uint _2057 = min((_94 + 64u), 2147483584u) >> 2u;
        float2 _2064 = asfloat(heap_bab(_95).Load2((_2057) << 2u));
        float _2065 = _2064.x;
        float _2066 = _2064.y;
        uint _2070 = min((_94 + 1312u), 2147483584u) >> 2u;
        float3 _2080 = asfloat(heap_bab(_95).Load3((_2070) << 2u));
        float _2083 = _2080.z;
        uint _2084 = 63u & uint(int(gl_FragCoord.x));
        uint _2086 = 63u & uint(int(gl_FragCoord.y));
        float _2087 = asfloat(_2015);
        float _2088 = asfloat(_1792);
        precise float _2089 = _2087 * _2088;
        float _2094 = asfloat(_1793);
        precise float _2095 = _2087 * _2094;
        uint _2107 = tbl_13;
        bool _2109 = (_2107 >> 31u) != 0u;
        uint _2113 = min((_2109 ? HEAP_VIEW_SLOT : _2107), NULL_SLOT);
        uint _2118 = min(((_2109 ? (_2107 << 4u) : 0u) + 64u), 2147483584u) >> 2u;
        float2 _2125 = asfloat(heap_bab(_2113).Load2((_2118) << 2u));
        float _2126 = _2125.x;
        float _2127 = _2125.y;
        uint _2128 = ld_7 & 31u;
        uint _2139 = min(tbl_14, NULL_SLOT);
        precise float _2149 = _2126 * _2066;
        precise float _2154 = _2127 * _2066;
        float _2163 = asfloat(_1791);
        precise float _2164 = _2087 * _2163;
        float4 _2182 = heap_tex2d(min(tbl_15, NULL_SLOT)).Sample(_44, float2(mad(_2149, mad(heap_tex2darray(_2139).Load(int4(uint3(_2084, _2086, _2128), 0u)).x, 2.0f, -1.0f), TEXCOORD.x), mad(_2154, mad(heap_tex2darray(_2139).Load(int4(uint3(_2086, _2084, _2128), 0u)).x, 2.0f, -1.0f), TEXCOORD.y)));
        float _2184 = _2182.x;
        float _2185 = _2182.y;
        float _2186 = _2182.z;
        precise float _2187 = _1035 * _2184;
        precise float _2191 = _1035 * _2185;
        precise float _2195 = _1035 * _2186;
        float _2199 = mad(_2065, _2187, _2089);
        float _2200 = mad(_2065, _2191, _2164);
        float _2201 = mad(_2065, _2195, _2095);
        precise float _2202 = _2199 * TEXCOORD.z;
        float _2206 = _2202;
        precise float _2208 = _2200 * TEXCOORD.z;
        float _2211 = _2208;
        uint _2212 = asuint(_2211);
        precise float _2213 = _2201 * TEXCOORD.z;
        float _2216 = _2213;
        float _2221 = ((asuint(_2206) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _2206);
        float _2226 = ((_2212 & 2147483647u) == 0u) ? 0.0f : max(0.0f, _2211);
        float _2231 = ((asuint(_2216) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _2216);
        uint _2284;
        uint _2285;
        uint _2286;
        if (asuint(_2080.y) == 0u)
        {
            _2284 = asuint(_2226);
            _2285 = asuint(_2221);
            _2286 = asuint(_2231);
        }
        else
        {
            float _2233 = _111.w;
            float _2234 = _2080.x;
            float _2235 = 1.0f * rcp(_2234);
            precise float _2236 = _2221 * _2235;
            precise float _2241 = _2226 * _2235;
            precise float _2245 = _2231 * _2235;
            float _2249 = log2(_2236);
            float _2250 = log2(_2241);
            float _2251 = log2(_2245);
            precise float _2252 = _2233 * _2249;
            precise float _2257 = _2233 * _2250;
            float _2261 = exp2(_2252);
            precise float _2262 = _2233 * _2251;
            float _2266 = exp2(_2257);
            float _2267 = exp2(_2262);
            precise float _2268 = _2234 * _2261;
            precise float _2274 = _2234 * _2266;
            precise float _2279 = _2234 * _2267;
            _2284 = asuint(_2274);
            _2285 = asuint(_2268);
            _2286 = asuint(_2279);
        }
        uint _2469;
        uint _2470;
        uint _2471;
        if (4294967295u == _130)
        {
            uint _2291 = min((_94 + 1328u), 2147483584u) >> 2u;
            float4 _2304 = asfloat(heap_bab(_95).Load4((_2291) << 2u));
            float _2305 = _2304.x;
            float _2306 = _2304.y;
            float _2307 = _2304.z;
            float _2308 = _2304.w;
            uint _2311 = min((_94 + 1280u), 2147483584u) >> 2u;
            float3 _2319 = asfloat(uint3(_103, heap_bab(_95).Load((_2311 + 1u) << 2u), heap_bab(_95).Load((_2311 + 2u) << 2u)));
            float _2320 = _2319.y;
            float _2321 = _2319.z;
            float _2322 = asfloat(_2285);
            bool _2323 = _2305 > _2322;
            bool _2324 = _2306 < _2322;
            uint _2350;
            uint _2351;
            if (_2324 ? false : (!_2323))
            {
                _2350 = _2285;
                _2351 = _2212;
            }
            else
            {
                uint _2330 = min((_94 + 1344u), 2147483584u) >> 2u;
                float2 _2337 = asfloat(heap_bab(_95).Load2((_2330) << 2u));
                uint _2343;
                if (_2323)
                {
                    float _2340 = _2322 - _2305;
                    _2343 = asuint(mad(_2337.x, _2340, _2307));
                }
                else
                {
                    _2343 = _2212;
                }
                uint _3663;
                uint _3664;
                if (_2324 ? _2323 : true)
                {
                    _3663 = _2343;
                    _3664 = _2343;
                }
                else
                {
                    float _2346 = _2322 - _2306;
                    uint _2348 = asuint(mad(_2337.y, _2346, _2308));
                    _3663 = _2348;
                    _3664 = _2348;
                }
                _2350 = _3663;
                _2351 = _3664;
            }
            uint _2371;
            if (_2324 || _2323)
            {
                _2371 = _2350;
            }
            else
            {
                _2371 = asuint(heap_tex1d(min(tbl_16, NULL_SLOT)).SampleLevel(_43, mad(_2320, asfloat(_2350), _2321), 0.0f).x);
            }
            float _2372 = asfloat(_2284);
            bool _2373 = _2305 > _2372;
            bool _2374 = _2306 < _2372;
            uint _2398;
            if (_2374 ? false : (!_2373))
            {
                _2398 = _2284;
            }
            else
            {
                uint _2379 = min((_94 + 1344u), 2147483584u) >> 2u;
                float2 _2386 = asfloat(heap_bab(_95).Load2((_2379) << 2u));
                uint _2392;
                if (_2373)
                {
                    float _2389 = _2372 - _2305;
                    _2392 = asuint(mad(_2386.x, _2389, _2307));
                }
                else
                {
                    _2392 = _2351;
                }
                uint _3662;
                if (_2374 ? _2373 : true)
                {
                    _3662 = _2392;
                }
                else
                {
                    float _2394 = _2372 - _2306;
                    _3662 = asuint(mad(_2386.y, _2394, _2308));
                }
                _2398 = _3662;
            }
            uint _2418;
            if (_2374 || _2373)
            {
                _2418 = _2398;
            }
            else
            {
                _2418 = asuint(heap_tex1d(min(tbl_16, NULL_SLOT)).SampleLevel(_43, mad(_2320, asfloat(_2398), _2321), 0.0f).x);
            }
            float _2419 = asfloat(_2286);
            bool _2420 = _2305 > _2419;
            bool _2421 = _2306 < _2419;
            uint _2447;
            uint _2448;
            if (_2421 ? false : (!_2420))
            {
                _2447 = _130;
                _2448 = _2286;
            }
            else
            {
                uint _2426 = min((_94 + 1344u), 2147483584u) >> 2u;
                float2 _2433 = asfloat(heap_bab(_95).Load2((_2426) << 2u));
                uint _2439;
                if (_2420)
                {
                    float _2436 = _2419 - _2305;
                    _2439 = asuint(mad(_2433.x, _2436, _2307));
                }
                else
                {
                    _2439 = _130;
                }
                uint _3660;
                uint _3661;
                if (_2421 ? _2420 : true)
                {
                    _3660 = _2439;
                    _3661 = _2286;
                }
                else
                {
                    float _2441 = _2419 - _2306;
                    _3660 = asuint(mad(_2433.y, _2441, _2308));
                    _3661 = asuint(_2441);
                }
                _2447 = _3660;
                _2448 = _3661;
            }
            uint _3657;
            uint _3658;
            uint _3659;
            if (_2421 || _2420)
            {
                _3657 = _2418;
                _3658 = _2371;
                _3659 = _2447;
            }
            else
            {
                _3657 = _2418;
                _3658 = _2371;
                _3659 = asuint(heap_tex1d(min(tbl_16, NULL_SLOT)).SampleLevel(_43, mad(_2320, asfloat(_2448), _2321), 0.0f).x);
            }
            _2469 = _3657;
            _2470 = _3658;
            _2471 = _3659;
        }
        else
        {
            _2469 = _2284;
            _2470 = _2285;
            _2471 = _2286;
        }
        float _2473 = 0.00310505204834043979644775390625f + asfloat(_2470);
        float _2476 = 0.00310505204834043979644775390625f + asfloat(_2471);
        float _2478 = 0.00310505204834043979644775390625f + asfloat(_2469);
        float4 _2501 = heap_tex3d(min(tbl_17, NULL_SLOT)).SampleLevel(_43, float3(mad(0.069264076650142669677734375f, log2(_2473), 0.5922052860260009765625f), mad(0.069264076650142669677734375f, log2(_2478), 0.5922052860260009765625f), mad(0.069264076650142669677734375f, log2(_2476), 0.5922052860260009765625f)), 0.0f);
        float _2503 = _2501.x;
        float _2505 = _2501.y;
        float _2507 = _2501.z;
        uint _2518 = tbl_18;
        bool _2520 = (_2518 >> 31u) != 0u;
        uint _2523 = min((_2520 ? HEAP_VIEW_SLOT : _2518), NULL_SLOT);
        uint _2534 = _2520 ? (_2518 << 4u) : _33.Load(min((min(_2518, 2097151u) << 2u), 2147483584u));
        uint _2776;
        uint _2777;
        uint _2778;
        if (int(heap_bab(_2523).Load(min(_2534, 2147483584u))) < int(1u))
        {
            _2776 = asuint(_2503);
            _2777 = asuint(_2505);
            _2778 = asuint(_2507);
        }
        else
        {
            float4 _2560 = heap_tex3d(min(tbl_19, NULL_SLOT)).SampleLevel(_43, float3(mad(0.96969699859619140625f, _2503, 0.01515151560306549072265625f), mad(0.96969699859619140625f, _2505, 0.01515151560306549072265625f), mad(0.96969699859619140625f, _2507, 0.01515151560306549072265625f)), 0.0f);
            uint _2565 = 16u + _2534;
            uint _2574 = 20u + _2534;
            float _2582 = asfloat(heap_bab(_2523).Load(min(((_2574 < _2534) ? 20u : _2574), 2147483584u)));
            uint _2583 = 24u + _2534;
            float _2591 = asfloat(heap_bab(_2523).Load(min(((_2583 < _2534) ? 24u : _2583), 2147483584u)));
            uint _2592 = 28u + _2534;
            uint _2601 = 32u + _2534;
            uint _2609 = 36u + _2534;
            uint _2618 = 40u + _2534;
            float _2626 = asfloat(heap_bab(_2523).Load(min(((_2618 < _2534) ? 40u : _2618), 2147483584u)));
            uint _2627 = 44u + _2534;
            float _2635 = asfloat(heap_bab(_2523).Load(min(((_2627 < _2534) ? 44u : _2627), 2147483584u)));
            float4 _2650 = heap_tex2d(min(tbl_20, NULL_SLOT)).Sample(_43, float2(TEXCOORD.x, TEXCOORD.y));
            float _2653 = _2650.y;
            float _2655 = _203 - asfloat(heap_bab(_2523).Load(min(((_2565 < _2534) ? 16u : _2565), 2147483584u)));
            float _2656 = _203 - _2591;
            float _2658 = _2655 * _2582;
            float _2665 = (-0.0f) - asfloat(heap_bab(_2523).Load(min(((_2592 < _2534) ? 28u : _2592), 2147483584u)));
            float _2666 = _2665 * _2656;
            float _2671 = (_2666) + 1.0f;
            uint _2674 = 48u + _2534;
            uint _2683 = 52u + _2534;
            float _2695 = asfloat((_2591 > _203) ? asuint(clamp(_2658, 0.0f, 1.0f)) : asuint(clamp(_2671, 0.0f, 1.0f))) + asfloat(heap_bab(_2523).Load(min(((_2601 < _2534) ? 32u : _2601), 2147483584u)));
            float _2696 = clamp(_2695, 0.0f, 1.0f);
            float _2697 = _203 - asfloat(heap_bab(_2523).Load(min(((_2609 < _2534) ? 36u : _2609), 2147483584u)));
            float _2698 = _2697 * _2626;
            float _2705 = _2560.y - _2505;
            float _2706 = _2560.x - _2503;
            float _2707 = _2560.z - _2507;
            float _2708 = mad(_2705, _2696, _2505);
            float _2709 = mad(_2706, _2696, _2503);
            float _2710 = mad(_2707, _2696, _2507);
            float _2711 = _203 - _2635;
            float _2715 = (-0.0f) - asfloat(heap_bab(_2523).Load(min(((_2674 < _2534) ? 48u : _2674), 2147483584u)));
            float _2716 = _2715 * _2711;
            float _2721 = (_2716) + 1.0f;
            float4 _2737 = heap_tex3d(min(tbl_21, NULL_SLOT)).SampleLevel(_43, float3(mad(0.96969699859619140625f, _2709, 0.01515151560306549072265625f), mad(0.96969699859619140625f, _2708, 0.01515151560306549072265625f), mad(0.96969699859619140625f, _2710, 0.01515151560306549072265625f)), 0.0f);
            float _2743 = 0.715200006961822509765625f * _2653;
            float _2748 = asfloat((_2635 > _203) ? asuint(clamp(_2698, 0.0f, 1.0f)) : asuint(clamp(_2721, 0.0f, 1.0f))) + asfloat(heap_bab(_2523).Load(min(((_2683 < _2534) ? 52u : _2683), 2147483584u)));
            float _2749 = clamp(_2748, 0.0f, 1.0f);
            float _2752 = mad(0.072200000286102294921875f, _2650.z, mad(0.2125999927520751953125f, _2650.x, _2743));
            float _2754 = _2737.y - _2708;
            float _2755 = _2737.x - _2709;
            float _2756 = _2737.z - _2710;
            float _2757 = _2754 * _2749;
            float _2762 = _2755 * _2749;
            float _2766 = _2756 * _2749;
            _2776 = asuint(mad(_2762, _2752, _2709));
            _2777 = asuint(mad(_2757, _2752, _2708));
            _2778 = asuint(mad(_2766, _2752, _2710));
        }
        float _2780 = (-0.4183773100376129150390625f) + asfloat(_2776);
        float _2783 = (-0.4183773100376129150390625f) + asfloat(_2777);
        float _2785 = (-0.4183773100376129150390625f) + asfloat(_2778);
        float _2786 = 1.0f * rcp(_2083);
        float _2787 = 14.0f * _2780;
        float _2791 = 14.0f * _2783;
        float _2794 = 14.0f * _2785;
        float _2797 = _2083 + (-1.0f);
        float _2799 = _2797 * _2786;
        float _2803 = _2799;
        float _2805 = 0.5f * _2786;
        float _2806 = _2805;
        float4 _2837 = heap_tex3d(min(tbl_22, NULL_SLOT)).SampleLevel(_43, float3(mad(_2803, mad(0.071428574621677398681640625f, log2(mad(0.180000007152557373046875f, exp2(_2787), 1.0000000116860974230803549289703e-07f)), 0.59508669376373291015625f), _2806), mad(_2803, mad(0.071428574621677398681640625f, log2(mad(0.180000007152557373046875f, exp2(_2791), 1.0000000116860974230803549289703e-07f)), 0.59508669376373291015625f), _2806), mad(_2803, mad(0.071428574621677398681640625f, log2(mad(0.180000007152557373046875f, exp2(_2794), 1.0000000116860974230803549289703e-07f)), 0.59508669376373291015625f), _2806)), 0.0f);
        _2845 = asuint(_2837.x);
        _2846 = asuint(_2837.y);
        _2847 = asuint(_2837.z);
    }
    else
    {
        uint _1804 = min(tbl_23, NULL_SLOT);
        float4 _1808 = heap_buf4(_1804).Load(min(0u, 134217727u));
        float _1809 = _1808.x;
        float _1810 = _1808.y;
        float _1811 = _1808.z;
        float _1812 = asfloat(_1793);
        float _1813 = asfloat(_1634);
        float _1814 = _1812 * _1813;
        float _1818 = _1814;
        float _1820 = asfloat(_1791);
        float _1821 = _1820 * _1813;
        float _1824 = _1821;
        float4 _1827 = heap_buf4(_1804).Load(min(1u, 134217727u));
        float _1828 = _1827.x;
        float _1829 = _1827.y;
        float _1830 = _1827.z;
        float _1832 = asfloat(_1792);
        float _1833 = _1832 * _1813;
        float _1836 = _1833;
        float _1841 = ((asuint(_1818) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _1818);
        float _1845 = ((asuint(_1824) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _1824);
        float _1849 = ((asuint(_1836) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _1836);
        float _1859 = 1.0f * rcp(mad(mad(_1845, _1809, _1810), _1845, _1830));
        float _1862 = 1.0f * rcp(mad(mad(_1849, _1809, _1810), _1849, _1830));
        float _1864 = 1.0f * rcp(mad(mad(_1841, _1809, _1810), _1841, _1830));
        float _1865 = (-0.0f) - _1827.w;
        float _1866 = mad(mad(mad(_1845, _1809, _1828), _1845, _1829), _1859, _1865);
        float _1867 = mad(mad(mad(_1849, _1809, _1828), _1849, _1829), _1862, _1865);
        float _1868 = _1866 * _1811;
        float _1875 = mad(mad(mad(_1841, _1809, _1828), _1841, _1829), _1864, _1865);
        float _1876 = _1875 * _1811;
        float _1882 = _1867 * _1811;
        _2845 = asuint(clamp(_1882, 0.0f, 1.0f));
        _2846 = asuint(clamp(_1868, 0.0f, 1.0f));
        _2847 = asuint(clamp(_1876, 0.0f, 1.0f));
    }
    uint _2851 = min((_94 + 544u), 2147483584u) >> 2u;
    float4 _2864 = asfloat(heap_bab(_95).Load4((_2851) << 2u));
    float _2865 = _2864.x;
    uint _2866 = asuint(_2865);
    float _2867 = _2864.y;
    uint _2868 = asuint(_2867);
    float _2869 = _2864.z;
    uint _2870 = asuint(_2869);
    float _2871 = _2864.w;
    uint _3123;
    uint _3124;
    uint _3125;
    if (asuint(_2871) == 0u)
    {
        _3123 = _2845;
        _3124 = _2846;
        _3125 = _2847;
    }
    else
    {
        uint _2877 = min((_94 + 528u), 2147483584u) >> 2u;
        float4 _2890 = asfloat(heap_bab(_95).Load4((_2877) << 2u));
        float _2893 = _2890.z;
        float _2894 = _2890.w;
        uint _2898 = min((_94 + 560u), 2147483584u) >> 2u;
        float4 _2911 = asfloat(heap_bab(_95).Load4((_2898) << 2u));
        float _2912 = _2911.x;
        float _2914 = _2911.z;
        uint _2918 = min((_94 + 576u), 2147483584u) >> 2u;
        float4 _2928 = asfloat(uint4(heap_bab(_95).Load((_2918) << 2u), _103, heap_bab(_95).Load((_2918 + 2u) << 2u), heap_bab(_95).Load((_2918 + 3u) << 2u)));
        float _2930 = _2928.z;
        float _2931 = _2928.w;
        float _2932 = TEXCOORD.x - _2890.x;
        float _2933 = TEXCOORD.y - _2890.y;
        float _2934 = _2914 * _2932;
        float _2939 = _2912 * _2932;
        float _2943 = mad(_2911.w, _2933, _2934);
        float _2944 = mad(_2911.y, _2933, _2939);
        float _2945 = _2894 * _2943;
        float _2949 = _2945;
        float _2950 = _2893 * _2944;
        float _2954 = _2950;
        float _2955 = (-0.0f) - _2928.x;
        float _2957 = mad(_2954, _2954, mad(_2949, _2949, _2955));
        float _2958 = _2957 * _2931;
        float4 _2978 = heap_tex1d(min(tbl_24, NULL_SLOT)).Sample(_43, clamp(_2958, 0.0f, 1.0f));
        float _2979 = _2978.w;
        bool _2981 = _2930 > 1.0f;
        float _2982 = _2871 * _2979;
        float _2986 = _2982;
        uint _3014;
        uint _3015;
        uint _3016;
        if (_2930 <= 1.0f)
        {
            _3014 = _2845;
            _3015 = _2846;
            _3016 = _2847;
        }
        else
        {
            float _2987 = asfloat(_2845);
            float _2988 = _2930 + _2987;
            float _2989 = asfloat(_2846);
            float _2990 = _2930 + _2989;
            float _2991 = asfloat(_2847);
            float _2992 = _2930 + _2991;
            float _2993 = 1.0f * rcp(_2988);
            float _2994 = 1.0f * rcp(_2990);
            float _2995 = 1.0f * rcp(_2992);
            float _2996 = _2987 * _2993;
            float _3002 = _2989 * _2994;
            float _3008 = _2991 * _2995;
            _3014 = asuint(_2996);
            _3015 = asuint(_3002);
            _3016 = asuint(_3008);
        }
        float _3017 = min(_2865, 0.0f);
        float _3026 = min(_2867, 0.0f);
        float _3035 = min(_2869, 0.0f);
        float _3048 = asfloat(_3014);
        float _3049 = asfloat(_2981 ? asuint(((_2866 & 2147483647u) > 2139095040u) ? min(_3017, 0.5f) : max(_3017, min(max(_2865, 0.0f), 0.5f))) : _2866) - _3048;
        float _3051 = asfloat(_3015);
        float _3052 = asfloat(_2981 ? asuint(((_2868 & 2147483647u) > 2139095040u) ? min(_3026, 0.5f) : max(_3026, min(max(_2867, 0.0f), 0.5f))) : _2868) - _3051;
        float _3054 = asfloat(_3016);
        float _3055 = asfloat(_2981 ? asuint(((_2870 & 2147483647u) > 2139095040u) ? min(_3035, 0.5f) : max(_3035, min(max(_2869, 0.0f), 0.5f))) : _2870) - _3054;
        float _3056 = mad(_3049, _2986, _3048);
        float _3058 = mad(_3052, _2986, _3051);
        float _3060 = mad(_3055, _2986, _3054);
        uint _3654;
        uint _3655;
        uint _3656;
        if (_2981)
        {
            float _3062 = 1.0f - _3056;
            uint _3063 = asuint(_3062);
            float _3064 = 1.0f - _3058;
            uint _3065 = asuint(_3064);
            float _3066 = 1.0f - _3060;
            uint _3067 = asuint(_3066);
            float _3068 = _2930 * _3056;
            float _3072 = _3068;
            float _3073 = _2930 * _3058;
            float _3076 = _3073;
            float _3098 = _2930 * _3060;
            float _3101 = _3098;
            float _3102 = 1.0f * rcp(((((897988541u | _3063) & 2147483647u) == 0u) ? asfloat(897988541u & _3063) : max(9.9999999747524270787835121154785e-07f, _3062)));
            float _3103 = 1.0f * rcp(((((897988541u | _3065) & 2147483647u) == 0u) ? asfloat(897988541u & _3065) : max(9.9999999747524270787835121154785e-07f, _3064)));
            float _3104 = 1.0f * rcp(((((897988541u | _3067) & 2147483647u) == 0u) ? asfloat(897988541u & _3067) : max(9.9999999747524270787835121154785e-07f, _3066)));
            float _3105 = _3072 * _3102;
            float _3111 = _3076 * _3103;
            float _3117 = _3101 * _3104;
            _3654 = asuint(_3105);
            _3655 = asuint(_3111);
            _3656 = asuint(_3117);
        }
        else
        {
            _3654 = asuint(_3056);
            _3655 = asuint(_3058);
            _3656 = asuint(_3060);
        }
        _3123 = _3654;
        _3124 = _3655;
        _3125 = _3656;
    }
    uint _3220;
    uint _3221;
    uint _3222;
    if (_114)
    {
        _3220 = _3123;
        _3221 = _3124;
        _3222 = _3125;
    }
    else
    {
        uint _3134 = tbl_25;
        bool _3136 = (_3134 >> 31u) != 0u;
        uint _3139 = _3136 ? (_3134 << 4u) : 0u;
        uint _3140 = min((_3136 ? HEAP_VIEW_SLOT : _3134), NULL_SLOT);
        float4 _3150 = asfloat(uint4(_103, _103, _103, heap_bab(_3140).Load(((min((_3139 + 32u), 2147483584u) >> 2u) + 3u) << 2u)));
        float _3151 = _3150.w;
        uint _3154 = min((_3139 + 48u), 2147483584u) >> 2u;
        float3 _3164 = asfloat(heap_bab(_3140).Load3((_3154) << 2u));
        float _3165 = _3164.x;
        float _3166 = _3164.y;
        float _3168 = asfloat(_3123);
        float _3169 = log2(_3168);
        float _3172 = asfloat(_3124);
        float _3173 = log2(_3172);
        float _3174 = asfloat(_3125);
        float _3175 = log2(_3174);
        float _3176 = _3151 * _3168;
        float _3182 = _3165 * _3169;
        float _3187 = _3165 * _3173;
        float _3191 = _3165 * _3175;
        float _3195 = _3151 * _3172;
        float _3200 = _3151 * _3174;
        float _3208 = (-0.0f) - _3164.z;
        _3220 = (0.003130800090730190277099609375f > _3168) ? asuint(_3176) : asuint(mad(exp2(_3182), _3166, _3208));
        _3221 = (0.003130800090730190277099609375f > _3172) ? asuint(_3195) : asuint(mad(exp2(_3187), _3166, _3208));
        _3222 = (0.003130800090730190277099609375f > _3174) ? asuint(_3200) : asuint(mad(exp2(_3191), _3166, _3208));
    }
    float _3223 = asfloat(_3220);
    float _3224 = 0.514900028705596923828125f * _3223;
    float _3228 = 0.265399992465972900390625f * _3223;
    float _3231 = 0.02480000071227550506591796875f * _3223;
    uint _3237 = min((_94 + 1104u), 2147483584u) >> 2u;
    float4 _3250 = asfloat(heap_bab(_95).Load4((_3237) << 2u));
    float _3254 = _3250.w;
    uint _3257 = min((_94 + 1120u), 2147483584u) >> 2u;
    float2 _3264 = asfloat(heap_bab(_95).Load2((_3257) << 2u));
    float _3267 = asfloat(_3221);
    uint _3276 = min((_94 + 1152u), 2147483584u) >> 2u;
    float4 _3289 = asfloat(heap_bab(_95).Load4((_3276) << 2u));
    float _3292 = _3289.z;
    float _3293 = _3289.w;
    float _3295 = asfloat(_3222);
    float _3296 = mad(0.1606999933719635009765625f, _3295, mad(0.324400007724761962890625f, _3267, _3224));
    uint _3298 = asuint(_3296);
    float _3299 = mad(0.06419999897480010986328125f, _3295, mad(0.67040002346038818359375f, _3267, _3228));
    float _3302 = mad(0.85039997100830078125f, _3295, mad(0.1247999966144561767578125f, _3267, _3231));
    float _3317 = ((asuint(_3299) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _3299);
    float _3322 = 1.0f * rcp(((((1008981770u | _3298) & 2147483647u) == 0u) ? asfloat(1008981770u & _3298) : max(0.00999999977648258209228515625f, _3296)));
    float _3323 = (((asuint(_3302) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _3302)) + _3317;
    float _3326 = mad(mad(_3323, _3322, 1.0f), 1.33000004291534423828125f, -1.67999994754791259765625f);
    float _3329 = _3326 * _3317;
    float _3333 = _3329;
    float _3335 = clamp(mad(_1067, _3264.x, _3264.y), 0.0f, 1.0f);
    float _3336 = _3254 * _3333;
    float _3340 = _3336;
    float _3341 = (-0.0f) - _3223;
    float _3343 = (-0.0f) - _3267;
    float _3345 = (-0.0f) - _3295;
    float _3347 = mad(mad(_3340, _3250.x, _3341), _3335, _3223);
    float _3349 = mad(mad(_3340, _3250.y, _3343), _3335, _3267);
    float _3351 = mad(mad(_3340, _3250.z, _3345), _3335, _3295);
    uint _3423;
    uint _3424;
    uint _3425;
    if (asuint(_3293) == 0u)
    {
        _3423 = asuint(_3347);
        _3424 = asuint(_3349);
        _3425 = asuint(_3351);
    }
    else
    {
        uint _3356 = min((_94 + 1168u), 2147483584u) >> 2u;
        float4 _3369 = asfloat(heap_bab(_95).Load4((_3356) << 2u));
        float _3370 = _3369.x;
        float _3373 = _3369.w;
        float _3374 = 0.5f - _3289.y;
        float _3375 = 0.5f - _3289.x;
        float _3376 = _3369.y - _3370;
        float _3377 = _3369.z - _3373;
        float _3380 = (-0.5f) + TEXCOORD.x;
        float _3382 = (-0.5f) + TEXCOORD.y;
        float _3383 = 1.0f * rcp(mad(_3376, TEXCOORD.x, _3370));
        float _3384 = _3292 * _3380;
        float _3389 = _3292 * _3382;
        float _3393 = 1.0f * rcp(mad(_3377, TEXCOORD.y, _3373));
        float4 _3409 = heap_tex2d(min(tbl_26, NULL_SLOT)).Sample(_43, float2(mad(_3384, _3393, _3375), mad(_3389, _3383, _3374)));
        float _3414 = _3409.x - _3347;
        float _3415 = _3409.y - _3349;
        float _3416 = _3409.z - _3351;
        _3423 = asuint(mad(_3293, _3414, _3347));
        _3424 = asuint(mad(_3293, _3415, _3349));
        _3425 = asuint(mad(_3293, _3416, _3351));
    }
    uint _3434 = tbl_12;
    bool _3436 = (_3434 >> 31u) != 0u;
    uint _3450 = _3436 ? (_3434 << 4u) : ld_0;
    uint _3451 = 1520u + _3450;
    uint _3473 = tbl_25;
    bool _3475 = (_3473 >> 31u) != 0u;
    uint _3494 = min((_94 + 384u), 2147483584u) >> 2u;
    float3 _3504 = asfloat(heap_bab(_95).Load3((_3494) << 2u));
    float _3523 = asfloat(_3424);
    float _3524 = 0.7153999805450439453125f * _3523;
    float _3527 = asfloat(_3423);
    float _3529 = asfloat(_3425);
    float _3530 = mad(0.07209999859333038330078125f, _3529, mad(0.2125000059604644775390625f, _3527, _3524));
    uint _3531 = asuint(_3530);
    bool _3532 = uint4(_103, _103, _103, heap_bab(min((_3475 ? HEAP_VIEW_SLOT : _3473), NULL_SLOT)).Load(((min((_3475 ? (_3473 << 4u) : 0u), 2147483584u) >> 2u) + 3u) << 2u)).w == 0u;
    float _3533 = mad(heap_tex2darray(min(tbl_14, NULL_SLOT)).Load(int4(uint3(63u & uint(gl_FragCoord.x), 63u & uint(gl_FragCoord.y), ld_7 & 31u), 0u)).x, 2.0f, -1.0f);
    uint _3534 = asuint(_3533);
    uint _3552;
    if (_3532)
    {
        _3552 = _3534;
    }
    else
    {
        float _3536 = 1.0f - abs(_3533);
        float _3544 = 1.0f - sqrt(_3536);
        float _3545 = asfloat(((0.0f < _3533) || (0.0f > _3533)) ? (1065353216u | (2147483648u & _3534)) : 0u);
        float _3546 = _3544 * _3545;
        _3552 = asuint(_3546);
    }
    float _3553 = asfloat(_3552);
    float _3554 = mad(_3504.x, _3553, _3527);
    uint _3555 = asuint(_3554);
    float _3556 = mad(_3504.y, _3553, _3523);
    uint _3557 = asuint(_3556);
    float _3558 = mad(_3504.z, _3553, _3529);
    uint _3559 = asuint(_3558);
    uint _3584;
    uint _3585;
    uint _3586;
    uint _3587;
    if (_3532)
    {
        _3584 = asuint(clamp(((_3555 & 2147483647u) == 0u) ? _3554 : max(_3554, _3554), 0.0f, 1.0f));
        _3585 = asuint(clamp(((_3531 & 2147483647u) == 0u) ? _3530 : max(_3530, _3530), 0.0f, 1.0f));
        _3586 = asuint(clamp(((_3557 & 2147483647u) == 0u) ? _3556 : max(_3556, _3556), 0.0f, 1.0f));
        _3587 = asuint(clamp(((_3559 & 2147483647u) == 0u) ? _3558 : max(_3558, _3558), 0.0f, 1.0f));
    }
    else
    {
        _3584 = _3555;
        _3585 = _3531;
        _3586 = _3557;
        _3587 = _3559;
    }
    SV_Target.x = asfloat(_3584);
    SV_Target.y = asfloat(_3586);
    SV_Target.z = asfloat(_3587);
    SV_Target.w = asfloat(_3585);
}

SPIRV_Cross_Output main(SPIRV_Cross_Input stage_input)
{
    gl_FragCoord = stage_input.gl_FragCoord;
    gl_FragCoord.w = 1.0 / gl_FragCoord.w;
    TEXCOORD = stage_input.TEXCOORD;
    TEXCOORD_1 = stage_input.TEXCOORD_1;
    frag_main();
    SPIRV_Cross_Output stage_output;
    stage_output.SV_Target = SV_Target;
    return stage_output;
}
