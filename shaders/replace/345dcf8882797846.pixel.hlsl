// 345dcf8882797846, pixel: a material program (six render targets, twenty-one
// inputs), sibling of 3b8e20bfbc47af72. What the values mean is not read here;
// the arithmetic is the translation's, which is the console's.
//
// The code: the translation decompiled in two steps (dxil-spirv, then
// SPIRV-Cross), with one change to the SPIR-V between them: dxil-spirv's helper
// for a first-lane read (a ballot of the lanes that are no helpers, its lowest
// bit, a shuffle), which SPIRV-Cross cannot write, is
// OpGroupNonUniformBroadcastFirst, written WaveReadLaneFirst, the
// translation's own operation. Bindings restored as the translation makes them
// (README "Bindings"): user data b0 space0, 16 dwords, of which dwords 8, 9
// and 10 are read as view tables' bases (through t252) and dword 14 as a byte
// offset into constant data; t252 and t253 space1; no immediate samplers
// (samplers come from the sampler heap); heap views typed as the
// translation's handles (ByteAddressBuffer, Texture2D<float4>,
// Texture2DArray<float4>, SamplerState). The signature is the translation's,
// register for register: SV_Position (register 0, noperspective), COLOR0 (1),
// COLOR1 (2), COLOR3, TEXCOORD20 and SV_IsFrontFace packed in register 3
// (nointerpolation), TEXCOORD0 (4), TEXCOORD1 and TEXCOORD2 (5), TEXCOORD3
// (6), TEXCOORD4 (7), TEXCOORD13 (8), TEXCOORD5 (9), TEXCOORD6 (10),
// TEXCOORD7 (11), TEXCOORD8 (12), TEXCOORD10 (13), TEXCOORD11 (14),
// TEXCOORD12 (15), TEXCOORD19 (16), TEXCOORD23 (17, nointerpolation);
// SV_Target0 to SV_Target5 (SV_Target4 xy). Unlike 3b8e there is no lone
// float for dxc to backfill, and no register differs.
//
// Two changes from the translation, marked where they are:
// - the 51 reads of the t252 slot table, which name only 17 distinct
//   (table, offset) pairs, are read once each at the top of frag_main
//   (tbl_0 to tbl_16) and reused.
// - 62 further ByteAddressBuffer loads whose receiver and address are the
//   same at every site (16 distinct loads, ld_0 to ld_15, mostly t253 shift
//   reads) are read once beside them and reused. Only groups whose
//   declaration is a single load are hoisted: address expansion duplicates
//   nested loads when a local is referenced more than once, and hoisting
//   those 18 groups made the compiled load count go up, so they stay.
//   The table bases are user-data dwords, the reads are pure, and an
//   out-of-bounds ByteAddressBuffer load returns 0, so reading each once,
//   unconditionally, changes nothing observable. The program writes
//   nothing but its render targets, so no aliasing assumption is needed.
//   Compiled: 335 rawBufferLoads against the translation's 413 (t252 reads
//   51 to 17, t253 reads 49 to 15, heap loads 313 to 303), heap handles
//   92 to 86.
//
// Visual-comparison round (approved by Drake; his in-game eyeball is the
// verdict, the bit-identical version is kept beside the notes):
// - the zero-guarded multiplies are plain multiplies: every
//   `(a == 0 || b == 0) ? 0 : a * b` select (761 sites, constant-factor
//   guards included) is the product alone, so 0 * inf/NaN now gives NaN
//   where the console gives 0. Watch for NaN speckle.
// - the 27 manual float-to-half conversions are f32tof16(). As in 3b8e
//   the sequence truncated and saturated (overflow clamps to the largest
//   finite half, 31743, where only an exact infinity gives 31744);
//   f32tof16() rounds to nearest even and overflows to infinity: checked
//   in software over 200,019 values, the two differ in 52.4% of cases,
//   never by more than one half ulp. Watch highlight overflow.
// - the manual quad derivatives are ddx()/ddy(): the 39 QuadReadLaneAt
//   sites formed 13 lane0/1/2 triples whose lane1-lane0 and lane2-lane0
//   differences are the coarse derivatives; one lane0 read stays because
//   its value also feeds later code. Watch for shimmer.
// Fdiv round (approved by Drake): the 72 divisions are rcp() and the
// reciprocal declarations are not precise. That alone changes almost
// nothing compiled: dxc back-propagates precise from consumers to the
// definition, so a reciprocal feeding precise operations still compiles
// to exact fdiv; 1 of 72 becomes fdiv fast (the approximate form). The
// notes quantify dropping precise everywhere, which is a separate,
// larger change and is not done here. There are no loops and no
// waterfall loops in this
// program; the first-lane reads are kept.
//
// Not established:
// - The decompile is taken to compute what the translation computes
//   (dxil-spirv and SPIRV-Cross); the results were not compared with the
//   translation's or the console's by running either. The compiled samples
//   (30 + 3 level), output stores (22), quad ops (22), first-lane reads
//   (22) and helper-lane reads (14) match the translation's in number;
//   the visual round above is the deliberate exception (quad reads 39 to
//   1, derivatives and half conversions in their place). The decompile
//   alone made two extra heap loads (415 against 413); the dedup above
//   more than covers them.
// - No pipeline was made of this file offline; the signature was compared
//   part for part with the translation's (registers, masks, types,
//   interpolation modes) and matches, and the resource bindings match.

#include "view_heap_layout.hlsli"

static uint _1520;

cbuffer UserData : register(b0, space0) { uint4 ud[4]; };

ByteAddressBuffer _7 : register(t252, space1);   // the tables' lists of view slots
ByteAddressBuffer _8 : register(t253, space1);   // per slot, the raw view's shift

ByteAddressBuffer heap_bab(uint i) { ByteAddressBuffer r = ResourceDescriptorHeap[i]; return r; }
Texture2D<float4> heap_tex2d(uint i) { Texture2D<float4> r = ResourceDescriptorHeap[i]; return r; }
Texture2DArray<float4> heap_tex2darray(uint i) { Texture2DArray<float4> r = ResourceDescriptorHeap[i]; return r; }
SamplerState heap_sampler(uint i) { SamplerState r = SamplerDescriptorHeap[i]; return r; }

static float4 gl_FragCoord;
static float4 COLOR;
static float4 COLOR_1;
static uint COLOR_3;
static uint TEXCOORD_20;
static float4 TEXCOORD;
static float2 TEXCOORD_1;
static float2 TEXCOORD_2;
static float3 TEXCOORD_3;
static float3 TEXCOORD_4;
static float3 TEXCOORD_13;
static float4 TEXCOORD_5;
static float4 TEXCOORD_6;
static float3 TEXCOORD_7;
static float3 TEXCOORD_8;
static float3 TEXCOORD_10;
static float3 TEXCOORD_11;
static float3 TEXCOORD_12;
static float4 TEXCOORD_19;
static float4 TEXCOORD_23;
static float4 SV_Target;
static float4 SV_Target_1;
static float4 SV_Target_2;
static float4 SV_Target_3;
static float2 SV_Target_4;
static float4 SV_Target_5;

struct SPIRV_Cross_Input
{
    noperspective float4 gl_FragCoord : SV_Position;
    float4 COLOR : COLOR0;
    float4 COLOR_1 : COLOR1;
    nointerpolation uint COLOR_3 : COLOR3;
    nointerpolation uint TEXCOORD_20 : TEXCOORD20;
    nointerpolation bool SV_IsFrontFace : SV_IsFrontFace;
    float4 TEXCOORD : TEXCOORD0;
    float2 TEXCOORD_1 : TEXCOORD1;
    float2 TEXCOORD_2 : TEXCOORD2;
    float3 TEXCOORD_3 : TEXCOORD3;
    float3 TEXCOORD_4 : TEXCOORD4;
    float3 TEXCOORD_13 : TEXCOORD13;
    float4 TEXCOORD_5 : TEXCOORD5;
    float4 TEXCOORD_6 : TEXCOORD6;
    float3 TEXCOORD_7 : TEXCOORD7;
    float3 TEXCOORD_8 : TEXCOORD8;
    float3 TEXCOORD_10 : TEXCOORD10;
    float3 TEXCOORD_11 : TEXCOORD11;
    float3 TEXCOORD_12 : TEXCOORD12;
    float4 TEXCOORD_19 : TEXCOORD19;
    nointerpolation float4 TEXCOORD_23 : TEXCOORD23;
};

struct SPIRV_Cross_Output
{
    float4 SV_Target : SV_Target0;
    float4 SV_Target_1 : SV_Target1;
    float4 SV_Target_2 : SV_Target2;
    float4 SV_Target_3 : SV_Target3;
    float2 SV_Target_4 : SV_Target4;
    float4 SV_Target_5 : SV_Target5;
};

float2 spvUnpackHalf2x16(uint value)
{
    return f16tof32(uint2(value & 0xffff, value >> 16));
}

uint WaveReadFirstLane(uint _18905, bool _18906)
{
    return WaveReadLaneFirst(_18905);
}

void frag_main()
{
    uint4 _1819 = ud[2];
    uint _1820 = _1819.y;
    uint4 _1823 = ud[3];
    uint _1824 = _1823.z;
    uint _1874 = _1819.x;
    uint tbl_0 = _7.Load(min((((_1820 + 32u) >> 5u) << 2u), 2147483584u));
    uint tbl_1 = _7.Load(min((((_1874 + 2752u) >> 5u) << 2u), 2147483584u));
    uint tbl_2 = _7.Load(min((((_1820 + 416u) >> 5u) << 2u), 2147483584u));
    uint tbl_3 = _7.Load(min(((_1819.z >> 5u) << 2u), 2147483584u));
    uint tbl_4 = _7.Load(min((((_1874 + 2848u) >> 5u) << 2u), 2147483584u));
    uint tbl_5 = _7.Load(min((((_1820 + 96u) >> 5u) << 2u), 2147483584u));
    uint tbl_6 = _7.Load(min((((_1874 + 1472u) >> 5u) << 2u), 2147483584u));
    uint tbl_7 = _7.Load(min((((_1874 + 1600u) >> 5u) << 2u), 2147483584u));
    uint tbl_8 = _7.Load(min((((_1874 + 448u) >> 5u) << 2u), 2147483584u));
    uint tbl_9 = _7.Load(min((((_1820 + 352u) >> 5u) << 2u), 2147483584u));
    uint tbl_10 = _7.Load(min((((_1874 + 2720u) >> 5u) << 2u), 2147483584u));
    uint tbl_11 = _7.Load(min((((_1874 + 2560u) >> 5u) << 2u), 2147483584u));
    uint tbl_12 = _7.Load(min((((_1820 + 192u) >> 5u) << 2u), 2147483584u));
    uint tbl_13 = _7.Load(min((((_1874 + 1344u) >> 5u) << 2u), 2147483584u));
    uint tbl_14 = _7.Load(min((((_1874 + 1760u) >> 5u) << 2u), 2147483584u));
    uint tbl_15 = _7.Load(min((((_1820 + 224u) >> 5u) << 2u), 2147483584u));
    uint tbl_16 = _7.Load(min((((_1874 + 1312u) >> 5u) << 2u), 2147483584u));
    uint ld_0 = _8.Load(min((min((tbl_11), 2097151u) << 2u), 2147483584u));
    uint ld_1 = _8.Load(min((min((tbl_13), 2097151u) << 2u), 2147483584u));
    uint ld_2 = _8.Load(min((min((tbl_6), 2097151u) << 2u), 2147483584u));
    uint ld_3 = _8.Load(min((min((tbl_5), 2097151u) << 2u), 2147483584u));
    uint ld_4 = _8.Load(min((min((tbl_8), 2097151u) << 2u), 2147483584u));
    uint ld_5 = _8.Load(min((min((tbl_16), 2097151u) << 2u), 2147483584u));
    uint ld_6 = _8.Load(min((min((tbl_9), 2097151u) << 2u), 2147483584u));
    uint ld_7 = _8.Load(min((min((tbl_10), 2097151u) << 2u), 2147483584u));
    uint ld_8 = _8.Load(min((min((tbl_14), 2097151u) << 2u), 2147483584u));
    uint ld_9 = heap_bab((min(((((tbl_3) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_3)), NULL_SLOT))).Load(((min((((((tbl_3) >> 31u) != 0u) ? ((tbl_3) << 4u) : 0u) + 320u), 2147483584u) >> 2u) + 1u) << 2u);
    uint ld_10 = heap_bab((min(((((tbl_14) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_14)), NULL_SLOT))).Load(min((((1660u + ((((tbl_14) >> 31u) != 0u) ? ((tbl_14) << 4u) : ld_8)) < ((((tbl_14) >> 31u) != 0u) ? ((tbl_14) << 4u) : ld_8)) ? 1660u : (1660u + ((((tbl_14) >> 31u) != 0u) ? ((tbl_14) << 4u) : ld_8))), 2147483584u));
    uint ld_11 = heap_bab((min(((((tbl_14) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_14)), NULL_SLOT))).Load(min((((1664u + ((((tbl_14) >> 31u) != 0u) ? ((tbl_14) << 4u) : ld_8)) < ((((tbl_14) >> 31u) != 0u) ? ((tbl_14) << 4u) : ld_8)) ? 1664u : (1664u + ((((tbl_14) >> 31u) != 0u) ? ((tbl_14) << 4u) : ld_8))), 2147483584u));
    uint ld_12 = heap_bab((min(((((tbl_14) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_14)), NULL_SLOT))).Load(min((((1568u + ((((tbl_14) >> 31u) != 0u) ? ((tbl_14) << 4u) : ld_8)) < ((((tbl_14) >> 31u) != 0u) ? ((tbl_14) << 4u) : ld_8)) ? 1568u : (1568u + ((((tbl_14) >> 31u) != 0u) ? ((tbl_14) << 4u) : ld_8))), 2147483584u));
    uint ld_13 = heap_bab(min(((((tbl_16) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_16)), NULL_SLOT)).Load(min((((4u + ((((tbl_16) >> 31u) != 0u) ? ((tbl_16) << 4u) : ld_5)) < ((((tbl_16) >> 31u) != 0u) ? ((tbl_16) << 4u) : ld_5)) ? 4u : (4u + ((((tbl_16) >> 31u) != 0u) ? ((tbl_16) << 4u) : ld_5))), 2147483584u));
    uint ld_14 = heap_bab(min(((((tbl_5) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_5)), NULL_SLOT)).Load(min((((((((COLOR_3 >> 8u) & 255u) * 16u) + 4u) + ((((tbl_5) >> 31u) != 0u) ? ((tbl_5) << 4u) : ld_3)) < ((((tbl_5) >> 31u) != 0u) ? ((tbl_5) << 4u) : ld_3)) ? ((((COLOR_3 >> 8u) & 255u) * 16u) + 4u) : (((((COLOR_3 >> 8u) & 255u) * 16u) + 4u) + ((((tbl_5) >> 31u) != 0u) ? ((tbl_5) << 4u) : ld_3))), 2147483584u));
    uint ld_15 = heap_bab(min(((((tbl_9) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_9)), NULL_SLOT)).Load(min((((1024u + ((((tbl_9) >> 31u) != 0u) ? ((tbl_9) << 4u) : ld_6)) < ((((tbl_9) >> 31u) != 0u) ? ((tbl_9) << 4u) : ld_6)) ? 1024u : (1024u + ((((tbl_9) >> 31u) != 0u) ? ((tbl_9) << 4u) : ld_6))), 2147483584u));
    uint _1825 = _1824 + 48u;
    uint _1826 = _1824 + 12u;
    uint _1827 = _1824 + 16u;
    uint _1828 = _1824 + 32u;
    uint _1829 = _1824 + 40u;
    uint _1830 = _1824 + 52u;
    uint _1831 = _1824 + 68u;
    uint _1832 = _1824 + 20u;
    uint _1833 = _1824 + 36u;
    uint _1834 = _1824 + 60u;
    uint _1835 = _1824 + 80u;
    uint _1836 = _1824 + 84u;
    uint _1837 = _1824 + 92u;
    uint _1847 = tbl_0;
    bool _1849 = (_1847 >> 31u) != 0u;
    uint _1864 = _1849 ? (_1847 << 4u) : _8.Load(min((min(_1847, 2097151u) << 2u), 2147483584u));
    uint _1865 = 20u + _1864;
    uint _1873 = heap_bab(min((_1849 ? HEAP_VIEW_SLOT : _1847), NULL_SLOT)).Load(min(((_1865 < _1864) ? 20u : _1865), 2147483584u));
    uint _1883 = tbl_1;
    bool _1885 = (_1883 >> 31u) != 0u;
    uint _1888 = min((_1885 ? HEAP_VIEW_SLOT : _1883), NULL_SLOT);
    uint _1899 = _1885 ? (_1883 << 4u) : _8.Load(min((min(_1883, 2097151u) << 2u), 2147483584u));
    uint _1900 = _1825 + _1899;
    uint _1909 = _1824 + _1899;
    uint _1918 = _1826 + _1899;
    uint _1927 = _1827 + _1899;
    uint _1936 = _1828 + _1899;
    uint _1945 = _1829 + _1899;
    uint _1954 = _1830 + _1899;
    uint _1963 = _1831 + _1899;
    uint _1980 = tbl_2;
    bool _1982 = (_1980 >> 31u) != 0u;
    uint _1994 = heap_bab(min((_1982 ? HEAP_VIEW_SLOT : _1980), NULL_SLOT)).Load(min((_1982 ? (_1980 << 4u) : 0u), 2147483584u));
    uint _2003 = tbl_3;
    bool _2005 = (_2003 >> 31u) != 0u;
    uint _2008 = _2005 ? (_2003 << 4u) : 0u;
    uint _2009 = min((_2005 ? HEAP_VIEW_SLOT : _2003), NULL_SLOT);
    uint _2013 = min(_2008, 2147483584u) >> 2u;
    float4 _2021 = asfloat(uint4(_1520, _1520, heap_bab(_2009).Load((_2013 + 2u) << 2u), heap_bab(_2009).Load((_2013 + 3u) << 2u)));
    uint _2023 = asuint(_2021.z);
    float _2024 = _2021.w;
    uint _2044 = _1832 + _1899;
    uint _2053 = _1833 + _1899;
    uint _2062 = _1834 + _1899;
    uint _2071 = _1835 + _1899;
    uint _2080 = _1836 + _1899;
    uint _2089 = _1873 * 48u;
    uint _2090 = _1837 + _1899;
    uint _2099 = _2089 + 36u;
    uint _2109 = tbl_4;
    bool _2111 = (_2109 >> 31u) != 0u;
    uint _2114 = min((_2111 ? HEAP_VIEW_SLOT : _2109), NULL_SLOT);
    uint _2125 = _2111 ? (_2109 << 4u) : _8.Load(min((min(_2109, 2097151u) << 2u), 2147483584u));
    uint _2126 = _2099 + _2125;
    uint _2135 = heap_bab(_1888).Load(min(((_1918 < _1899) ? _1826 : _1918), 2147483584u)) << 5u;
    uint _2138 = asuint(TEXCOORD.x);
    uint _2141 = asuint(TEXCOORD.y);
    uint _2144 = asuint(TEXCOORD.z);
    uint _2147 = asuint(TEXCOORD.w);
    uint _2148 = heap_bab(_1888).Load(min(((_1927 < _1899) ? _1827 : _1927), 2147483584u)) << 5u;
    uint _2149 = heap_bab(_1888).Load(min(((_1936 < _1899) ? _1828 : _1936), 2147483584u)) << 5u;
    uint _2150 = heap_bab(_1888).Load(min(((_1945 < _1899) ? _1829 : _1945), 2147483584u)) << 5u;
    uint _2154 = _2089 | 12u;
    uint _2155 = heap_bab(_2114).Load(min(((_2126 < _2125) ? _2099 : _2126), 2147483584u)) >> 16u;
    bool _2156 = uint2(_1520, heap_bab(_2009).Load(((min((_2008 + 16u), 2147483584u) >> 2u) + 1u) << 2u)).y == 1065353216u;
    uint _2159 = asuint(TEXCOORD_6.w);
    uint _2164 = asuint(TEXCOORD_5.x);
    uint _2167 = asuint(TEXCOORD_8.x);
    uint _2197 = asuint(TEXCOORD_8.y);
    uint _2203 = min(75u, 2047u);
    float _2206 = asfloat(_2156 ? _2138 : _2144);
    float _2207 = asfloat(_2156 ? _2141 : _2147);
    float4 _2210 = heap_tex2d(min(min(((heap_bab(_1888).Load(min(((_1900 < _1899) ? _1825 : _1900), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_2203), float2(_2206, _2207));
    uint _2239 = (f32tof16(asfloat(_2164)) & 65535u);
    uint _2242 = asuint(TEXCOORD_8.z);
    float2 _2243 = spvUnpackHalf2x16((f32tof16(asfloat(_2159)) & 65535u));
    float _2244 = _2243.x;
    uint _2248 = asuint(TEXCOORD_7.x);
    uint _2251 = asuint(TEXCOORD_7.z);
    uint _2254 = asuint(TEXCOORD_6.z);
    uint _2257 = asuint(TEXCOORD_5.y);
    uint _2264 = min(67u, 2047u);
    float4 _2269 = heap_tex2d(min(min(((heap_bab(_1888).Load(min(((_1954 < _1899) ? _1830 : _1954), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_2264), float2(_2206, _2207));
    float4 _2278 = heap_tex2d(min(min(((heap_bab(_1888).Load(min(((_1909 < _1899) ? _1824 : _1909), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_2203), float2(_2206, _2207));
    float _2279 = _2278.x;
    float _2280 = _2278.y;
    float _2281 = _2278.z;
    float4 _2289 = heap_tex2d(min(min(((heap_bab(_1888).Load(min(((_1963 < _1899) ? _1831 : _1963), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_2264), float2(_2206, _2207));
    float _2290 = _2289.x;
    float _2291 = _2289.y;
    float _2292 = _2289.z;
    uint _2293 = asuint(_2292);
    uint _2295 = _2154 + _2125;
    uint _2306 = asuint(TEXCOORD_5.z);
    uint _2309 = asuint(TEXCOORD_7.y);
    uint _2312 = asuint(TEXCOORD_6.x);
    uint _2315 = asuint(TEXCOORD_6.y);
    precise float _40 = (-0.0f) - trunc(mad(_2244, 0.5f, 0.0f));
    float _2316 = mad(_2244, 0.5f, _40);
    uint _2322 = asuint(TEXCOORD_11.y);
    uint _2325 = asuint(TEXCOORD_11.z);
    uint _2328 = asuint(TEXCOORD_2.x);
    uint _2331 = asuint(TEXCOORD_2.y);
    uint _2334 = asuint(TEXCOORD_1.x);
    uint _2337 = asuint(TEXCOORD_1.y);
    uint _2365 = (f32tof16(asfloat(_2167)) & 65535u);
    uint _2392 = (f32tof16(asfloat(_2197)) & 65535u);
    uint _2419 = (f32tof16(asfloat(_2242)) & 65535u);
    uint _2446 = (f32tof16(asfloat(_2248)) & 65535u);
    uint _2475 = (_2242 & 4294901760u) | ((f32tof16(asfloat(_2312)) & 65535u));
    uint _2478 = asuint(TEXCOORD_5.w);
    uint _2505 = (f32tof16(asfloat(_2257)) & 65535u);
    uint _2534 = (_2197 & 4294901760u) | ((f32tof16(asfloat(_2309)) & 65535u));
    uint _2561 = (f32tof16(asfloat(_2306)) & 65535u);
    uint _2588 = (f32tof16(asfloat(_2251)) & 65535u);
    uint _2617 = (_2167 & 4294901760u) | ((f32tof16(asfloat(_2315)) & 65535u));
    uint _2644 = (f32tof16(asfloat(_2254)) & 65535u);
    uint _2645 = _1994 & 8u;
    uint _2675 = (_2312 & 4294901760u) | ((f32tof16(asfloat(_2478)) & 65535u));
    uint _2678 = 255u & COLOR_3;
    uint _2680 = (COLOR_3 >> 8u) & 255u;
    float2 _2682 = spvUnpackHalf2x16(_2239 & 65535u);
    float _2683 = _2682.x;
    float2 _2686 = spvUnpackHalf2x16(_2505 & 65535u);
    float _2687 = _2686.x;
    float2 _2690 = spvUnpackHalf2x16(_2561 & 65535u);
    float _2691 = _2690.x;
    float2 _2694 = spvUnpackHalf2x16(_2475 & 65535u);
    float _2695 = _2694.x;
    float2 _2698 = spvUnpackHalf2x16(_2617 & 65535u);
    float _2699 = _2698.x;
    float2 _2702 = spvUnpackHalf2x16(_2644 & 65535u);
    float _2703 = _2702.x;
    float2 _2706 = spvUnpackHalf2x16(_2446 & 65535u);
    float _2707 = _2706.x;
    float2 _2709 = spvUnpackHalf2x16(_2534 & 65535u);
    float _2710 = _2709.x;
    float2 _2712 = spvUnpackHalf2x16(_2588 & 65535u);
    float _2713 = _2712.x;
    float2 _2715 = spvUnpackHalf2x16(_2365 & 65535u);
    float _2716 = _2715.x;
    float2 _2718 = spvUnpackHalf2x16(_2392 & 65535u);
    float _2719 = _2718.x;
    bool _2720 = _2645 == 0u;
    precise float _41 = (-0.00196078442968428134918212890625f) + _2210.x;
    precise float _42 = (-0.00196078442968428134918212890625f) + _2210.y;
    precise float _43 = _2316 - round(_2316);
    float _2725 = (_2316 == 0.0f) ? _2316 : _43;
    precise float _44 = _2725 * 6.283185482025146484375f;
    float _2727 = abs(_2725);
    float _2729 = (_2727 == 0.5f) ? 0.0f : sin(_44);
    float _2730 = mad(clamp(_41, 0.0f, 1.0f), 2.0f, -1.0f);
    float _2731 = mad(clamp(_42, 0.0f, 1.0f), 2.0f, -1.0f);
    float _2734 = (_2727 == 0.25f) ? 0.0f : cos(_44);
    uint _2735 = asuint(_2734);
    float2 _2737 = spvUnpackHalf2x16(_2419 & 65535u);
    float _2738 = _2737.x;
    precise float _45 = _2024 * _2730;
    float _2743 = (_45);
    uint _2744 = asuint(_2743);
    precise float _46 = _2024 * _2731;
    float _2747 = (_46);
    uint _2748 = asuint(_2747);
    uint _2759 = asuint(COLOR_1.x);
    uint _2762 = asuint(COLOR_1.y);
    uint _2765 = asuint(COLOR_1.z);
    uint _2768 = asuint(COLOR.x);
    uint _2771 = asuint(COLOR.y);
    uint _2774 = asuint(COLOR.z);
    uint _2777 = asuint(TEXCOORD_3.z);
    uint _2780 = asuint(TEXCOORD_3.y);
    uint _2783 = asuint(TEXCOORD_3.x);
    uint _2792 = asuint(COLOR.w);
    uint _2795 = asuint(TEXCOORD_4.z);
    uint _2798 = asuint(TEXCOORD_4.x);
    uint _2801 = asuint(TEXCOORD_4.y);
    uint _2860;
    uint _2861;
    uint _2862;
    uint _2863;
    uint _2864;
    if (_2645 != 0u)
    {
        _2860 = 0u;
        _2861 = 0u;
        _2862 = 0u;
        _2863 = 0u;
        _2864 = 0u;
    }
    else
    {
        precise float _47 = TEXCOORD_12.y * TEXCOORD_12.y;
        float _2814 = abs(rsqrt(mad(TEXCOORD_12.z, TEXCOORD_12.z, mad(TEXCOORD_12.x, TEXCOORD_12.x, _47))));
        float _2815 = abs(TEXCOORD_12.x);
        precise float _48 = _2814 * _2815;
        float _2819 = (_48);
        float _2820 = abs(TEXCOORD_12.y);
        precise float _49 = _2814 * _2820;
        float _2823 = (_49);
        float _2824 = abs(TEXCOORD_12.z);
        precise float _50 = _2814 * _2824;
        float _2827 = (_50);
        precise float _51 = _2819 * _2819;
        precise float _52 = _2823 * _2823;
        precise float _53 = _2827 * _2827;
        bool _2829 = _2823 > _2827;
        precise float _54 = _51 * _51;
        uint _2831 = _2829 ? _2325 : _2322;
        precise float _55 = _52 * _52;
        bool _2833 = (_2819 > _2827) && (_2819 > _2823);
        float _2835 = mad(_53, _53, mad(_52, _52, _54));
        uint _2836 = asuint(_2835);
        precise float _56 = _53 * _53;
        float _57 = rcp(((((925353388u | _2836) & 2147483647u) == 0u) ? asfloat(925353388u & _2836) : max(9.9999997473787516355514526367188e-06f, _2835)));
        precise float _58 = _56 * _57;
        precise float _59 = _57 * _55;
        uint _2853 = asuint((_59));
        precise float _60 = _57 * _54;
        _2860 = _2831;
        _2861 = _2853;
        _2862 = _2833 ? _2322 : _2831;
        _2863 = _2833 ? _2325 : asuint(TEXCOORD_11.x);
        _2864 = _2833 ? asuint((_60)) : (_2829 ? _2853 : asuint((_58)));
    }
    uint _2867 = heap_bab(_2114).Load(min(((_2295 < _2125) ? _2154 : _2295), 2147483584u)) >> 16u;
    uint _3232;
    uint _3233;
    uint _3234;
    uint _3235;
    if ((_1994 & 8192u) != 0u)
    {
        _3232 = 0u;
        _3233 = 0u;
        _3234 = _2860;
        _3235 = _2861;
    }
    else
    {
        uint _2877 = _2680 * 16u;
        uint _2878 = _2877 + 8u;
        uint _2887 = tbl_5;
        bool _2889 = (_2887 >> 31u) != 0u;
        uint _2900 = _2889 ? (_2887 << 4u) : ld_3;
        uint _2901 = _2878 + _2900;
        uint _2904 = min((_2889 ? HEAP_VIEW_SLOT : _2887), NULL_SLOT);
        uint _2913 = heap_bab(_2904).Load(min(((_2901 < _2900) ? _2878 : _2901), 2147483584u)) >> 16u;
        uint _3062;
        uint _3063;
        uint _3064;
        uint _3065;
        if (0u != _2913)
        {
            uint _2918 = _2913 * 64u;
            uint _2919 = _2918 + 36u;
            uint _2928 = tbl_6;
            bool _2930 = (_2928 >> 31u) != 0u;
            uint _2941 = _2930 ? (_2928 << 4u) : ld_2;
            uint _2942 = _2919 + _2941;
            uint _2945 = min((_2930 ? HEAP_VIEW_SLOT : _2928), NULL_SLOT);
            uint _2953 = heap_bab(_2945).Load(min(((_2942 < _2941) ? _2919 : _2942), 2147483584u));
            uint _3058;
            uint _3059;
            uint _3060;
            uint _3061;
            if (0u != _2953)
            {
                uint _2958 = _2918 + _2941;
                uint _2966 = heap_bab(_2945).Load(min(((_2958 < _2941) ? _2918 : _2958), 2147483584u));
                uint _2969 = (_2966 << 24u) >> 24u;
                bool _2970 = _2969 > 2u;
                bool _2972 = (_2969 > 3u) && _2970;
                uint _2976 = _2970 ? (_2972 ? _2331 : _2337) : _2966;
                bool _2980 = !_2970;
                bool _2982 = (((_2976 << 24u) >> 24u) == 1u) && (_2970 ? false : true);
                uint _2984 = _2980 ? (_2982 ? _2138 : _2144) : (_2970 ? (_2972 ? _2328 : _2334) : 0u);
                uint _2987 = _2918 + 8u;
                uint _2988 = _2987 + _2941;
                uint _2996 = heap_bab(_2945).Load(min(((_2988 < _2941) ? _2987 : _2988), 2147483584u));
                uint _2997 = _2918 + 4u;
                uint _2998 = _2997 + _2941;
                uint _3006 = heap_bab(_2945).Load(min(((_2998 < _2941) ? _2997 : _2998), 2147483584u));
                uint _3007 = _2918 + 12u;
                uint _3008 = _3007 + _2941;
                uint _3016 = heap_bab(_2945).Load(min(((_3008 < _2941) ? _3007 : _3008), 2147483584u));
                precise float _61 = 1.0f - asfloat(_2984);
                float _3021 = asfloat(_2980 ? (_2982 ? _2141 : _2147) : _2976);
                float _3027 = mad(_3021, spvUnpackHalf2x16(_2996 >> 16u).x, spvUnpackHalf2x16(_3006).x);
                float _3036 = asfloat((1.0f == TEXCOORD_23.z) ? asuint(_61) : _2984);
                float4 _3050 = heap_tex2d(NonUniformResourceIndex(min(min(((_2953 << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(64u, 2047u))), float2(mad(_3036, spvUnpackHalf2x16(_2996).x, _3027), mad(_3036, spvUnpackHalf2x16(_3016).x, mad(_3021, spvUnpackHalf2x16(_3016 >> 16u).x, spvUnpackHalf2x16(_3006 >> 16u).x))));
                _3058 = asuint(mad(_3050.y, 2.0f, -1.0f));
                _3059 = asuint(mad(_3050.x, 2.0f, -1.0f));
                _3060 = _3006;
                _3061 = asuint(_3027);
            }
            else
            {
                _3058 = 0u;
                _3059 = 0u;
                _3060 = _2860;
                _3061 = _2861;
            }
            _3062 = _3058;
            _3063 = _3059;
            _3064 = _3060;
            _3065 = _3061;
        }
        else
        {
            _3062 = 0u;
            _3063 = 0u;
            _3064 = _2860;
            _3065 = _2861;
        }
        uint _3066 = _2877 + _2900;
        uint _3075 = heap_bab(_2904).Load(min(((_3066 < _2900) ? _2877 : _3066), 2147483584u)) >> 16u;
        uint _3227;
        uint _3228;
        uint _3229;
        uint _3230;
        if (0u != _3075)
        {
            uint _3080 = _3075 * 64u;
            uint _3081 = _3080 + 36u;
            uint _3090 = tbl_6;
            bool _3092 = (_3090 >> 31u) != 0u;
            uint _3103 = _3092 ? (_3090 << 4u) : ld_2;
            uint _3104 = _3081 + _3103;
            uint _3107 = min((_3092 ? HEAP_VIEW_SLOT : _3090), NULL_SLOT);
            uint _3115 = heap_bab(_3107).Load(min(((_3104 < _3103) ? _3081 : _3104), 2147483584u));
            uint _3223;
            uint _3224;
            uint _3225;
            uint _3226;
            if (0u != _3115)
            {
                uint _3120 = _3080 + _3103;
                uint _3128 = heap_bab(_3107).Load(min(((_3120 < _3103) ? _3080 : _3120), 2147483584u));
                uint _3131 = (_3128 << 24u) >> 24u;
                bool _3132 = _3131 > 2u;
                bool _3134 = (_3131 > 3u) && _3132;
                uint _3138 = _3132 ? (_3134 ? _2331 : _2337) : _3128;
                bool _3142 = !_3132;
                bool _3144 = (((_3138 << 24u) >> 24u) == 1u) && (_3132 ? false : true);
                uint _3146 = _3142 ? (_3144 ? _2138 : _2144) : (_3132 ? (_3134 ? _2328 : _2334) : _3064);
                uint _3149 = _3080 + 8u;
                uint _3150 = _3149 + _3103;
                uint _3158 = heap_bab(_3107).Load(min(((_3150 < _3103) ? _3149 : _3150), 2147483584u));
                uint _3159 = _3080 + 4u;
                uint _3160 = _3159 + _3103;
                uint _3168 = heap_bab(_3107).Load(min(((_3160 < _3103) ? _3159 : _3160), 2147483584u));
                uint _3169 = _3080 + 12u;
                uint _3170 = _3169 + _3103;
                uint _3178 = heap_bab(_3107).Load(min(((_3170 < _3103) ? _3169 : _3170), 2147483584u));
                precise float _65 = 1.0f - asfloat(_3146);
                float _3183 = asfloat(_3142 ? (_3144 ? _2141 : _2147) : _3138);
                float _3197 = asfloat((1.0f == TEXCOORD_23.z) ? asuint(_65) : _3146);
                float4 _3211 = heap_tex2d(NonUniformResourceIndex(min(min(((_3115 << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(64u, 2047u))), float2(mad(_3197, spvUnpackHalf2x16(_3158).x, mad(_3183, spvUnpackHalf2x16(_3158 >> 16u).x, spvUnpackHalf2x16(_3168).x)), mad(_3197, spvUnpackHalf2x16(_3178).x, mad(_3183, spvUnpackHalf2x16(_3178 >> 16u).x, spvUnpackHalf2x16(_3168 >> 16u).x))));
                float _3212 = _3211.x;
                float _3214 = _3211.y;
                precise float _69 = (-1.0f) + asfloat(_3063);
                precise float _70 = (-1.0f) + asfloat(_3062);
                _3223 = asuint(mad(2.0f, _3214, _70));
                _3224 = asuint(mad(2.0f, _3212, _69));
                _3225 = asuint(_3212);
                _3226 = asuint(_3214);
            }
            else
            {
                _3223 = _3062;
                _3224 = _3063;
                _3225 = _3064;
                _3226 = _3065;
            }
            _3227 = _3223;
            _3228 = _3224;
            _3229 = _3225;
            _3230 = _3226;
        }
        else
        {
            _3227 = _3062;
            _3228 = _3063;
            _3229 = _3064;
            _3230 = _3065;
        }
        _3232 = _3227;
        _3233 = _3228;
        _3234 = _3229;
        _3235 = _3230;
    }
    float _71 = 1.0f - asfloat(uint3(_1520, _1520, heap_bab(_2009).Load(((min((_2008 + 224u), 2147483584u) >> 2u) + 2u) << 2u))).z;
    float _72 = 1.0f - _2289.w;
    float _73 = _71 - _2269.w;
    float _3237 = clamp(_73, 0.0f, 1.0f);
    uint _3238 = asuint(_3237);
    uint _3265 = (f32tof16(asfloat(_2759)) & 65535u);
    uint _3274 = tbl_7;
    bool _3276 = (_3274 >> 31u) != 0u;
    uint _3290 = _3276 ? (_3274 << 4u) : _8.Load(min((min(_3274, 2097151u) << 2u), 2147483584u));
    uint _3291 = 308u + _3290;
    float _3298 = asfloat(heap_bab(min((_3276 ? HEAP_VIEW_SLOT : _3274), NULL_SLOT)).Load(min(((_3291 < _3290) ? 308u : _3291), 2147483584u)));
    uint _3299 = asuint(_3298);
    uint _4396;
    uint _4397;
    uint _4398;
    uint _4399;
    uint _4400;
    if ((_1994 & 65556u) == 65556u)
    {
        _4396 = _3235;
        _4397 = 0u;
        _4398 = 0u;
        _4399 = 0u;
        _4400 = 0u;
    }
    else
    {
        uint _3306 = (_2680 * 16u) + 4u;
        uint _3315 = tbl_5;
        bool _3317 = (_3315 >> 31u) != 0u;
        uint _3328 = _3317 ? (_3315 << 4u) : ld_3;
        uint _3329 = _3306 + _3328;
        uint _3341 = 65535u & ld_14;
        uint _3342 = _3341 * 64u;
        uint _3351 = tbl_6;
        bool _3353 = (_3351 >> 31u) != 0u;
        uint _3364 = _3353 ? (_3351 << 4u) : ld_2;
        uint _3365 = _3342 + _3364;
        uint _3368 = min((_3353 ? HEAP_VIEW_SLOT : _3351), NULL_SLOT);
        uint _3376 = heap_bab(_3368).Load(min(((_3365 < _3364) ? _3342 : _3365), 2147483584u));
        uint _3378 = (_3376 << 24u) >> 24u;
        bool _3379 = _3378 > 2u;
        bool _3381 = (_3378 > 3u) && _3379;
        uint _3383 = _3379 ? (_3381 ? _2328 : _2334) : _3376;
        bool _3389 = !_3379;
        bool _3390 = (((_3383 << 24u) >> 24u) == 1u) && _3389;
        uint _3396 = (_2867 << 5u) | 24u;
        uint _3405 = tbl_8;
        bool _3407 = (_3405 >> 31u) != 0u;
        uint _3421 = _3407 ? (_3405 << 4u) : ld_4;
        uint _3422 = _3396 + _3421;
        uint _3511;
        if ((heap_bab(min((_3407 ? HEAP_VIEW_SLOT : _3405), NULL_SLOT)).Load(min(((_3422 < _3421) ? _3396 : _3422), 2147483584u)) & 131072u) == 0u)
        {
            _3511 = 0u;
        }
        else
        {
            uint _3444 = tbl_9;
            bool _3446 = (_3444 >> 31u) != 0u;
            uint _3460 = _3446 ? (_3444 << 4u) : ld_6;
            uint _3461 = 1024u + _3460;
            uint _3472 = ((ld_15 + _2678) * 100u) + 48u;
            uint _3481 = tbl_10;
            bool _3483 = (_3481 >> 31u) != 0u;
            uint _3494 = _3483 ? (_3481 << 4u) : ld_7;
            uint _3495 = _3472 + _3494;
            _3511 = (1u == (1u & (heap_bab(min((_3483 ? HEAP_VIEW_SLOT : _3481), NULL_SLOT)).Load(min(((_3495 < _3494) ? _3472 : _3495), 2147483584u)) >> 3u))) ? 4294967295u : 0u;
        }
        uint _3512 = _2155 * 1580u;
        uint _3513 = _3512 + 484u;
        uint _3522 = tbl_11;
        bool _3524 = (_3522 >> 31u) != 0u;
        uint _3527 = min((_3524 ? HEAP_VIEW_SLOT : _3522), NULL_SLOT);
        uint _3538 = _3524 ? (_3522 << 4u) : ld_0;
        uint _3539 = _3513 + _3538;
        float _3546 = asfloat(heap_bab(_3527).Load(min(((_3539 < _3538) ? _3513 : _3539), 2147483584u)));
        precise float _74 = _3546 * TEXCOORD_23.w;
        float _3550 = (_74);
        precise float _75 = _3550 * TEXCOORD.z;
        precise float _76 = _3550 * TEXCOORD.w;
        float4 _3565 = heap_tex2d(min(min(((heap_bab(_1888).Load(min(((_2071 < _1899) ? _1835 : _2071), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_2264), float2((_75), (_76)));
        float _3566 = _3565.x;
        float _3567 = _3565.y;
        float _3568 = _3565.z;
        uint _3569 = _1994 & 65536u;
        float2 _3631 = spvUnpackHalf2x16(((_2762 & 4294901760u) | ((f32tof16(asfloat(_2762)) & 65535u))) & 65535u);
        float _3632 = _3631.x;
        float2 _3634 = spvUnpackHalf2x16(((_2765 & 4294901760u) | ((f32tof16(asfloat(_2765)) & 65535u))) & 65535u);
        float _3635 = _3634.x;
        uint _3672;
        uint _3673;
        uint _3674;
        if (_3569 != 0u)
        {
            _3672 = 0u;
            _3673 = 0u;
            _3674 = 0u;
        }
        else
        {
            uint _3639 = _3512 + 488u;
            uint _3640 = _3639 + _3538;
            float _3647 = asfloat(heap_bab(_3527).Load(min(((_3640 < _3538) ? _3639 : _3640), 2147483584u)));
            precise float _77 = _3647 * TEXCOORD_23.w;
            float _3650 = (_77);
            precise float _78 = _3650 * TEXCOORD_1.x;
            precise float _79 = _3650 * TEXCOORD_1.y;
            float4 _3665 = heap_tex2d(min(min(((heap_bab(_1888).Load(min(((_2053 < _1899) ? _1833 : _2053), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_2264), float2((_78), (_79)));
            _3672 = asuint(_3665.x);
            _3673 = asuint(_3665.y);
            _3674 = asuint(_3665.z);
        }
        uint _3675 = _1994 & 4u;
        uint _3695;
        uint _3696;
        uint _3697;
        if (_3675 != 0u)
        {
            _3695 = 0u;
            _3696 = 0u;
            _3697 = 0u;
        }
        else
        {
            float4 _3688 = heap_tex2d(min(min(((heap_bab(_1888).Load(min(((_2044 < _1899) ? _1832 : _2044), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_2264), float2(TEXCOORD_2.x, TEXCOORD_2.y));
            _3695 = asuint(_3688.x);
            _3696 = asuint(_3688.y);
            _3697 = asuint(_3688.z);
        }
        uint _3698 = _3512 + 504u;
        uint _3699 = _3512 + 860u;
        uint _3700 = _3698 + _3538;
        float _3707 = asfloat(heap_bab(_3527).Load(min(((_3700 < _3538) ? _3698 : _3700), 2147483584u)));
        uint _3708 = _3698 + 4u;
        uint _3709 = _3708 + _3538;
        uint _3717 = _3698 + 8u;
        uint _3718 = _3717 + _3538;
        float _3725 = asfloat(heap_bab(_3527).Load(min(((_3718 < _3538) ? _3717 : _3718), 2147483584u)));
        uint _3726 = _3698 + 12u;
        uint _3727 = _3726 + _3538;
        uint _3735 = _3698 + 16u;
        uint _3736 = _3735 + _3538;
        float _3743 = asfloat(heap_bab(_3527).Load(min(((_3736 < _3538) ? _3735 : _3736), 2147483584u)));
        uint _3744 = _3698 + 20u;
        uint _3745 = _3744 + _3538;
        uint _3753 = _3698 + 24u;
        uint _3754 = _3753 + _3538;
        float _3761 = asfloat(heap_bab(_3527).Load(min(((_3754 < _3538) ? _3753 : _3754), 2147483584u)));
        uint _3762 = _3698 + 28u;
        uint _3763 = _3762 + _3538;
        uint _3771 = _3512 + 828u;
        uint _3772 = _3699 + _3538;
        float _3779 = asfloat(heap_bab(_3527).Load(min(((_3772 < _3538) ? _3699 : _3772), 2147483584u)));
        uint _3780 = _3699 + 4u;
        uint _3781 = _3780 + _3538;
        float _3788 = asfloat(heap_bab(_3527).Load(min(((_3781 < _3538) ? _3780 : _3781), 2147483584u)));
        uint _3789 = _3771 + _3538;
        float _3796 = asfloat(heap_bab(_3527).Load(min(((_3789 < _3538) ? _3771 : _3789), 2147483584u)));
        uint _3797 = _3771 + 4u;
        uint _3798 = _3797 + _3538;
        float _3805 = asfloat(heap_bab(_3527).Load(min(((_3798 < _3538) ? _3797 : _3798), 2147483584u)));
        uint _3806 = _3771 + 8u;
        uint _3807 = _3806 + _3538;
        float _3814 = asfloat(heap_bab(_3527).Load(min(((_3807 < _3538) ? _3806 : _3807), 2147483584u)));
        uint _3815 = _3771 + 12u;
        uint _3816 = _3815 + _3538;
        float _3823 = asfloat(heap_bab(_3527).Load(min(((_3816 < _3538) ? _3815 : _3816), 2147483584u)));
        float _3826 = asfloat((4294967295u == _3511) ? 0u : 1065353216u);
        precise float _80 = _3566 * _3826;
        float _3830 = (_80);
        precise float _81 = asfloat(heap_bab(_3527).Load(min(((_3763 < _3538) ? _3762 : _3763), 2147483584u))) - _3761;
        precise float _82 = asfloat(heap_bab(_3527).Load(min(((_3709 < _3538) ? _3708 : _3709), 2147483584u))) - _3707;
        precise float _83 = asfloat(heap_bab(_3527).Load(min(((_3745 < _3538) ? _3744 : _3745), 2147483584u))) - _3743;
        precise float _84 = asfloat(heap_bab(_3527).Load(min(((_3727 < _3538) ? _3726 : _3727), 2147483584u))) - _3725;
        precise float _85 = (-0.0f) - _3761;
        float2 _3831 = spvUnpackHalf2x16(_3265);
        float _3832 = _3831.x;
        float _3833 = mad(_85, 1.0f, _3832);
        float _86 = rcp(_81);
        precise float _87 = (-0.0f) - _3707;
        float _3834 = mad(_87, 1.0f, _3832);
        precise float _88 = (-0.0f) - _3725;
        float _3835 = mad(_88, 1.0f, _3832);
        precise float _89 = (-0.0f) - _3743;
        float _3836 = mad(_89, 1.0f, _3832);
        uint _3837 = _3512 + 844u;
        float _90 = rcp(_82);
        uint _3838 = _3837 + _3538;
        float _3845 = asfloat(heap_bab(_3527).Load(min(((_3838 < _3538) ? _3837 : _3838), 2147483584u)));
        uint _3846 = _3837 + 4u;
        uint _3847 = _3846 + _3538;
        float _3854 = asfloat(heap_bab(_3527).Load(min(((_3847 < _3538) ? _3846 : _3847), 2147483584u)));
        uint _3855 = _3512 + 392u;
        uint _3856 = _3512 + 352u;
        uint _3857 = _3855 + _3538;
        float _3864 = asfloat(heap_bab(_3527).Load(min(((_3857 < _3538) ? _3855 : _3857), 2147483584u)));
        uint _3865 = _3855 + 4u;
        uint _3866 = _3865 + _3538;
        float _3873 = asfloat(heap_bab(_3527).Load(min(((_3866 < _3538) ? _3865 : _3866), 2147483584u)));
        uint _3874 = _3855 + 8u;
        uint _3875 = _3874 + _3538;
        float _3882 = asfloat(heap_bab(_3527).Load(min(((_3875 < _3538) ? _3874 : _3875), 2147483584u)));
        float _91 = rcp(_83);
        precise float _92 = _3833 * _86;
        float _3887 = clamp((_92), 0.0f, 1.0f);
        uint _3888 = _3856 + _3538;
        float _3895 = asfloat(heap_bab(_3527).Load(min(((_3888 < _3538) ? _3856 : _3888), 2147483584u)));
        uint _3896 = _3512 + 408u;
        float _93 = rcp(_84);
        precise float _94 = _3834 * _90;
        float _3901 = clamp((_94), 0.0f, 1.0f);
        float _3902 = mad(_3887, -2.0f, 3.0f);
        precise float _95 = _3887 * _3887;
        uint _3903 = _3896 + _3538;
        float _3910 = asfloat(heap_bab(_3527).Load(min(((_3903 < _3538) ? _3896 : _3903), 2147483584u)));
        uint _3911 = _3896 + 4u;
        uint _3912 = _3911 + _3538;
        uint _3920 = _3896 + 8u;
        uint _3921 = _3920 + _3538;
        uint _3929 = _3896 + 12u;
        uint _3930 = _3929 + _3538;
        precise float _96 = _3836 * _91;
        float _3942 = clamp((_96), 0.0f, 1.0f);
        precise float _97 = (-2.0f) * _3901;
        precise float _98 = _97 + 3.0f;
        precise float _99 = _3901 * _3901;
        precise float _100 = _95 * _3902;
        precise float _101 = _3835 * _93;
        float _3951 = clamp((_101), 0.0f, 1.0f);
        float _3952 = mad(_3942, -2.0f, 3.0f);
        precise float _102 = _3942 * _3942;
        precise float _103 = _99 * _98;
        float _3957 = log2((_100));
        float _3958 = mad(_3951, -2.0f, 3.0f);
        precise float _104 = _3951 * _3951;
        precise float _105 = _102 * _3952;
        precise float _106 = _3895 * _3830;
        float _3966 = (_106);
        uint _3967 = asuint(_3966);
        float _3968 = log2((_103));
        precise float _107 = _104 * _3958;
        float _3973 = log2((_105));
        precise float _108 = _3805 * _3957;
        float _3978 = log2((_107));
        precise float _109 = _3788 * _3968;
        precise float _110 = _3823 * _3973;
        float _3987 = exp2((_108));
        precise float _111 = _3854 * _3978;
        float _3992 = exp2((_109));
        float _3993 = exp2((_110));
        precise float _112 = _3987 * _3566;
        float _3996 = (_112);
        float _3997 = exp2((_111));
        precise float _113 = _3992 * _3568;
        float _4001 = (_113);
        precise float _114 = _3796 * _3996;
        float _4005 = (_114);
        precise float _115 = _3993 * _3567;
        float _4009 = (_115);
        precise float _116 = _3779 * _4001;
        float _4013 = (_116);
        precise float _117 = _3864 * _4005;
        float _4017 = (_117);
        uint _4018 = asuint(_4017);
        precise float _118 = _3997 * _3568;
        float _4021 = (_118);
        precise float _119 = _3814 * _4009;
        float _4025 = (_119);
        precise float _120 = _3910 * _4013;
        float _4029 = (_120);
        uint _4030 = asuint(_4029);
        precise float _121 = _3845 * _4021;
        float _4034 = (_121);
        precise float _122 = _3873 * _4025;
        float _4038 = (_122);
        uint _4039 = asuint(_4038);
        precise float _123 = _3882 * _4034;
        float _4043 = (_123);
        uint _4044 = asuint(_4043);
        float _4051 = (((_4018 | _3967) & 2147483647u) == 0u) ? asfloat(_4018 & _3967) : max(_4017, _3966);
        uint _4052 = asuint(_4051);
        uint _4077;
        uint _4078;
        uint _4079;
        if (_3569 == 0u)
        {
            precise float _124 = 0.5f - _3632;
            precise float _125 = _124 * 2.0f;
            float _4056 = clamp(_125, 0.0f, 1.0f);
            precise float _126 = (-0.5f) + asfloat(_3672);
            precise float _127 = (-0.75f) + _3632;
            precise float _128 = _127 * 4.0f;
            float _4058 = clamp(_128, 0.0f, 1.0f);
            precise float _129 = (-0.5f) + asfloat(_3673);
            precise float _130 = _3632 + (-0.5f);
            precise float _131 = _130 * 2.0f;
            float _4060 = clamp(_131, 0.0f, 1.0f);
            precise float _132 = (-0.5f) + asfloat(_3674);
            precise float _133 = _4056 * _126;
            precise float _134 = _4058 * _129;
            precise float _135 = _4060 * _132;
            _4077 = asuint((_135));
            _4078 = asuint((_134));
            _4079 = asuint((_133));
        }
        else
        {
            _4077 = 0u;
            _4078 = 0u;
            _4079 = 0u;
        }
        uint _4125;
        uint _4126;
        if (_3675 == 0u)
        {
            uint _4083 = _3512 + 736u;
            uint _4084 = _4083 + _3538;
            uint _4092 = heap_bab(_3527).Load(min(((_4084 < _3538) ? _4083 : _4084), 2147483584u));
            uint _4093 = _4083 + 4u;
            uint _4094 = _4093 + _3538;
            uint _4102 = heap_bab(_3527).Load(min(((_4094 < _3538) ? _4093 : _4094), 2147483584u));
            precise float _136 = _3635 + (-0.5f);
            precise float _137 = _136 * 2.0f;
            float _4110 = clamp(_137, 0.0f, 1.0f);
            precise float _138 = 0.5f - _3635;
            precise float _139 = _138 * 2.0f;
            float _4112 = clamp(_139, 0.0f, 1.0f);
            precise float _140 = (-0.5f) + asfloat((_4092 == 2u) ? _3697 : ((_4092 == 1u) ? _3696 : _3695));
            precise float _141 = (-0.5f) + asfloat((_4102 == 2u) ? _3697 : ((_4102 == 1u) ? _3696 : _3695));
            precise float _142 = _140 * _4110;
            precise float _143 = _141 * _4112;
            _4125 = asuint((_143));
            _4126 = asuint((_142));
        }
        else
        {
            _4125 = 0u;
            _4126 = 0u;
        }
        uint _4127 = _3512 + 552u;
        uint _4128 = _3512 + 440u;
        uint _4129 = _4127 + _3538;
        float _4136 = asfloat(heap_bab(_3527).Load(min(((_4129 < _3538) ? _4127 : _4129), 2147483584u)));
        uint _4137 = _4128 + _3538;
        uint _4145 = _4128 + 4u;
        uint _4146 = _4145 + _3538;
        float _4153 = asfloat(heap_bab(_3527).Load(min(((_4146 < _3538) ? _4145 : _4146), 2147483584u)));
        precise float _144 = 1.0f - _2280;
        precise float _145 = 1.0f - _4136;
        precise float _146 = (-0.0f) - _4136;
        float _4155 = mad(_144, _3635, _146);
        uint _4156 = _3512 + 424u;
        uint _4157 = _4156 + _3538;
        float _147 = rcp(_145);
        precise float _148 = _4155 * _147;
        float _4169 = clamp((_148), 0.0f, 1.0f);
        float _4176 = (((_4039 | _4044) & 2147483647u) == 0u) ? asfloat(_4039 & _4044) : max(_4038, _4043);
        uint _4177 = asuint(_4176);
        precise float _149 = _4153 * _4169;
        float _4181 = (_149);
        uint _4182 = asuint(_4181);
        float _4189 = (((_4052 | _4182) & 2147483647u) == 0u) ? asfloat(_4052 & _4182) : max(_4051, _4181);
        uint _4191 = asuint(_4189);
        float _4210 = clamp(mad(asfloat(heap_bab(_3527).Load(min(((_4157 < _3538) ? _4156 : _4157), 2147483584u))), asfloat(_4077), mad(asfloat(heap_bab(_3527).Load(min(((_3930 < _3538) ? _3929 : _3930), 2147483584u))), asfloat(_4078), mad(asfloat(heap_bab(_3527).Load(min(((_3921 < _3538) ? _3920 : _3921), 2147483584u))), asfloat(_4079), mad(asfloat(heap_bab(_3527).Load(min(((_4137 < _3538) ? _4128 : _4137), 2147483584u))), asfloat(_4125), mad(asfloat(heap_bab(_3527).Load(min(((_3912 < _3538) ? _3911 : _3912), 2147483584u))), asfloat(_4126), (((_4191 | _4177) & 2147483647u) == 0u) ? asfloat(_4191 & _4177) : max(_4189, _4176)))))), 0.0f, 1.0f);
        uint _4211 = asuint(_4210);
        uint _4297;
        if (((_1994 & 131072u) == 0u) ? (!(0u != _3341)) : true)
        {
            _4297 = _4211;
        }
        else
        {
            uint _4217 = _3342 + 36u;
            uint _4218 = _4217 + _3364;
            uint _4226 = heap_bab(_3368).Load(min(((_4218 < _3364) ? _4217 : _4218), 2147483584u));
            uint _4296;
            if (0u != _4226)
            {
                uint _4231 = _3342 + 4u;
                uint _4232 = _4231 + _3364;
                uint _4240 = heap_bab(_3368).Load(min(((_4232 < _3364) ? _4231 : _4232), 2147483584u));
                uint _4241 = _3342 + 8u;
                uint _4242 = _4241 + _3364;
                uint _4250 = heap_bab(_3368).Load(min(((_4242 < _3364) ? _4241 : _4242), 2147483584u));
                uint _4251 = _3342 + 12u;
                uint _4252 = _4251 + _3364;
                uint _4260 = heap_bab(_3368).Load(min(((_4252 < _3364) ? _4251 : _4252), 2147483584u));
                float _4262 = asfloat(_3389 ? (_3390 ? _2141 : _2147) : (_3379 ? (_3381 ? _2331 : _2337) : _3234));
                float _4276 = asfloat(_3389 ? (_3390 ? _2138 : _2144) : _3383);
                precise float _153 = (-1.0f) + _4210;
                _4296 = asuint(clamp(mad(heap_tex2d(NonUniformResourceIndex(min(min(((_4226 << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(64u, 2047u))), float2(mad(_4276, spvUnpackHalf2x16(_4250).x, mad(_4262, spvUnpackHalf2x16(_4250 >> 16u).x, spvUnpackHalf2x16(_4240).x)), mad(_4276, spvUnpackHalf2x16(_4260).x, mad(_4262, spvUnpackHalf2x16(_4260 >> 16u).x, spvUnpackHalf2x16(_4240 >> 16u).x)))).x, 2.0f, _153), 0.0f, 1.0f));
            }
            else
            {
                _4296 = _4211;
            }
            _4297 = _4296;
        }
        uint _4298 = _3512 + 908u;
        uint _4299 = _3512 + 536u;
        uint _4300 = _4298 + _3538;
        float _4307 = asfloat(heap_bab(_3527).Load(min(((_4300 < _3538) ? _4298 : _4300), 2147483584u)));
        uint _4308 = _4298 + 4u;
        uint _4309 = _4308 + _3538;
        uint _4317 = _4299 + _3538;
        float _4324 = asfloat(heap_bab(_3527).Load(min(((_4317 < _3538) ? _4299 : _4317), 2147483584u)));
        precise float _154 = 0.0039215688593685626983642578125f * _4029;
        float _4334 = (_154);
        uint _4344 = tbl_12;
        bool _4346 = (_4344 >> 31u) != 0u;
        uint _4360 = _4346 ? (_4344 << 4u) : _8.Load(min((min(_4344, 2097151u) << 2u), 2147483584u));
        uint _4361 = 20u + _4360;
        uint _4369 = heap_bab(min((_4346 ? HEAP_VIEW_SLOT : _4344), NULL_SLOT)).Load(min(((_4361 < _4360) ? 20u : _4361), 2147483584u));
        precise float _155 = asfloat(heap_bab(_3527).Load(min(((_4309 < _3538) ? _4308 : _4309), 2147483584u))) - _4307;
        precise float _156 = 0.0039215688593685626983642578125f * _4324;
        float _4371 = (_156);
        float _4372 = mad(_155, (((_4297 | _4030) & 2147483647u) == 0u) ? asfloat(_4297 & _4030) : max(asfloat(_4297), _4029), _4307);
        precise float _157 = _4371 * _4372;
        float _4376 = (_157);
        float _4379 = float((_4369 >> 8u) & 255u);
        float _4381 = float(_4369 & 255u);
        precise float _158 = _4334 * _4379;
        float _4385 = (_158);
        precise float _159 = _4376 * _4381;
        precise float _160 = _4324 * _4385;
        _4396 = asuint(_4334);
        _4397 = asuint((_160));
        _4398 = _4078;
        _4399 = _4044;
        _4400 = asuint((_159));
    }
    uint _4608;
    uint _4609;
    uint _4610;
    uint _4611;
    if ((_1994 & 16384u) != 0u)
    {
        _4608 = _3232;
        _4609 = _3233;
        _4610 = 0u;
        _4611 = 0u;
    }
    else
    {
        uint _4407 = (_2680 * 16u) + 4u;
        uint _4416 = tbl_5;
        bool _4418 = (_4416 >> 31u) != 0u;
        uint _4429 = _4418 ? (_4416 << 4u) : ld_3;
        uint _4430 = _4407 + _4429;
        uint _4442 = ld_14 >> 16u;
        uint _4604;
        uint _4605;
        uint _4606;
        uint _4607;
        if (0u != _4442)
        {
            uint _4447 = _4442 * 64u;
            uint _4448 = _4447 + 36u;
            uint _4457 = tbl_6;
            bool _4459 = (_4457 >> 31u) != 0u;
            uint _4470 = _4459 ? (_4457 << 4u) : ld_2;
            uint _4471 = _4448 + _4470;
            uint _4474 = min((_4459 ? HEAP_VIEW_SLOT : _4457), NULL_SLOT);
            uint _4482 = heap_bab(_4474).Load(min(((_4471 < _4470) ? _4448 : _4471), 2147483584u));
            uint _4600;
            uint _4601;
            uint _4602;
            uint _4603;
            if (0u != _4482)
            {
                uint _4487 = _4447 + _4470;
                uint _4495 = heap_bab(_4474).Load(min(((_4487 < _4470) ? _4447 : _4487), 2147483584u));
                uint _4498 = (_4495 << 24u) >> 24u;
                bool _4499 = _4498 > 2u;
                bool _4501 = (_4498 > 3u) && _4499;
                uint _4505 = _4499 ? (_4501 ? _2331 : _2337) : _4495;
                bool _4509 = !_4499;
                bool _4511 = (((_4505 << 24u) >> 24u) == 1u) && (_4499 ? false : true);
                uint _4513 = _4509 ? (_4511 ? _2138 : _2144) : (_4499 ? (_4501 ? _2328 : _2334) : _4396);
                uint _4516 = _4447 + 8u;
                uint _4517 = _4516 + _4470;
                uint _4525 = heap_bab(_4474).Load(min(((_4517 < _4470) ? _4516 : _4517), 2147483584u));
                uint _4526 = _4447 + 4u;
                uint _4527 = _4526 + _4470;
                uint _4535 = heap_bab(_4474).Load(min(((_4527 < _4470) ? _4526 : _4527), 2147483584u));
                uint _4536 = _4447 + 12u;
                uint _4537 = _4536 + _4470;
                uint _4545 = heap_bab(_4474).Load(min(((_4537 < _4470) ? _4536 : _4537), 2147483584u));
                precise float _161 = 1.0f - asfloat(_4513);
                float _4550 = asfloat(_4509 ? (_4511 ? _2141 : _2147) : _4505);
                float _4564 = asfloat((1.0f == TEXCOORD_23.z) ? asuint(_161) : _4513);
                float4 _4578 = heap_tex2d(NonUniformResourceIndex(min(min(((_4482 << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(64u, 2047u))), float2(mad(_4564, spvUnpackHalf2x16(_4525).x, mad(_4550, spvUnpackHalf2x16(_4525 >> 16u).x, spvUnpackHalf2x16(_4535).x)), mad(_4564, spvUnpackHalf2x16(_4545).x, mad(_4550, spvUnpackHalf2x16(_4545 >> 16u).x, spvUnpackHalf2x16(_4535 >> 16u).x))));
                float _4581 = _4578.z;
                precise float _165 = _4581 + (-0.5f);
                precise float _166 = _165 * 2.0f;
                float _4582 = clamp(_166, 0.0f, 1.0f);
                precise float _167 = _4581 + _4581;
                bool _4588 = (0.89999997615814208984375f > _4582) && (0.100000001490116119384765625f < _4582);
                float _4589 = asfloat(_3233);
                precise float _168 = (-1.0f) + _4589;
                float _4591 = asfloat(_3232);
                precise float _169 = (-1.0f) + _4591;
                _4600 = asuint(_4588 ? mad(2.0f, _4578.y, _4588 ? _169 : _4591) : _4591);
                _4601 = asuint(_4588 ? mad(2.0f, _4578.x, _4588 ? _168 : _4589) : _4589);
                _4602 = asuint(clamp(_167, 0.0f, 1.0f));
                _4603 = asuint(_4582);
            }
            else
            {
                _4600 = _3232;
                _4601 = _3233;
                _4602 = 0u;
                _4603 = 0u;
            }
            _4604 = _4600;
            _4605 = _4601;
            _4606 = _4602;
            _4607 = _4603;
        }
        else
        {
            _4604 = _3232;
            _4605 = _3233;
            _4606 = 0u;
            _4607 = 0u;
        }
        _4608 = _4604;
        _4609 = _4605;
        _4610 = _4606;
        _4611 = _4607;
    }
    uint _4612 = _1994 & 512u;
    uint _4623 = tbl_9;
    bool _4625 = (_4623 >> 31u) != 0u;
    uint _4639 = _4625 ? (_4623 << 4u) : ld_6;
    uint _4640 = 1024u + _4639;
    uint _4648 = ld_15;
    uint _4651 = min((_2008 + 192u), 2147483584u) >> 2u;
    float3 _4659 = asfloat(uint3(_1520, heap_bab(_2009).Load((_4651 + 1u) << 2u), heap_bab(_2009).Load((_4651 + 2u) << 2u)));
    float _4660 = _4659.y;
    float _4661 = _4659.z;
    uint _4662 = _4648 + _2678;
    bool _4665 = (_4661 < 0.0f) || (_4661 > 0.0f);
    uint _4666 = _4662 * 100u;
    uint _4667 = _4666 + 20u;
    uint _4676 = tbl_10;
    bool _4678 = (_4676 >> 31u) != 0u;
    uint _4689 = _4678 ? (_4676 << 4u) : ld_7;
    uint _4690 = _4667 + _4689;
    uint _4693 = min((_4678 ? HEAP_VIEW_SLOT : _4676), NULL_SLOT);
    uint _4701 = heap_bab(_4693).Load(min(((_4690 < _4689) ? _4667 : _4690), 2147483584u));
    uint _4702 = _4666 + 36u;
    uint _4703 = _4702 + _4689;
    uint _4711 = heap_bab(_4693).Load(min(((_4703 < _4689) ? _4702 : _4703), 2147483584u));
    uint _4712 = _4665 ? _2744 : 0u;
    uint _4713 = _4665 ? _2748 : 0u;
    float _4716 = mad(spvUnpackHalf2x16(_4701).x, TEXCOORD_23.w, 0.0f);
    float _4719 = mad(spvUnpackHalf2x16(_4711).x, TEXCOORD_23.w, 0.0f);
    precise float _170 = _4716 * TEXCOORD.z;
    float _4735 = float((_4701 >> 24u) & 255u);
    uint _4736 = asuint(_4735);
    precise float _171 = _4716 * TEXCOORD.w;
    uint _4768 = (_4399 & 4294901760u) | ((f32tof16(asfloat(_2771)) & 65535u));
    precise float _172 = _4719 * TEXCOORD.z;
    precise float _173 = _4719 * TEXCOORD.w;
    uint _4803 = (_4398 & 4294901760u) | ((f32tof16(asfloat(_2774)) & 65535u));
    uint _4832 = (_2774 & 4294901760u) | ((f32tof16(asfloat(_2768)) & 65535u));
    float _4833 = mad(0.0039215688593685626983642578125f, float((_4711 >> 16u) & 255u), (_172));
    uint _4834 = asuint(_4833);
    float _4835 = mad(0.0039215688593685626983642578125f, float((_4711 >> 24u) & 255u), (_173));
    uint _4836 = asuint(_4835);
    uint _5544;
    uint _5545;
    uint _5546;
    uint _5547;
    uint _5548;
    uint _5549;
    uint _5550;
    uint _5551;
    uint _5552;
    if (_4612 != 0u)
    {
        _5544 = _4608;
        _5545 = _4609;
        _5546 = _4712;
        _5547 = _4713;
        _5548 = 0u;
        _5549 = 0u;
        _5550 = _4736;
        _5551 = _4611;
        _5552 = 0u;
    }
    else
    {
        uint _4841 = _4666 + 48u;
        uint _4842 = _4841 + _4689;
        uint _4850 = heap_bab(_4693).Load(min(((_4842 < _4689) ? _4841 : _4842), 2147483584u));
        uint _5535;
        uint _5536;
        uint _5537;
        uint _5538;
        uint _5539;
        uint _5540;
        uint _5541;
        uint _5542;
        uint _5543;
        if ((1u == (1u & _4850)) ? (!(1.0f > asfloat(_4400))) : true)
        {
            _5535 = _4608;
            _5536 = _4609;
            _5537 = _4712;
            _5538 = _4713;
            _5539 = 0u;
            _5540 = 0u;
            _5541 = _4736;
            _5542 = _4611;
            _5543 = 0u;
        }
        else
        {
            uint _4860 = _4666 + 24u;
            uint _4861 = _4860 + _4689;
            uint _4869 = heap_bab(_4693).Load(min(((_4861 < _4689) ? _4860 : _4861), 2147483584u));
            uint _4870 = _4666 + 28u;
            uint _4871 = _4870 + _4689;
            uint _4879 = heap_bab(_4693).Load(min(((_4871 < _4689) ? _4870 : _4871), 2147483584u));
            uint _4880 = _4666 + 32u;
            uint _4881 = _4880 + _4689;
            uint _4889 = heap_bab(_4693).Load(min(((_4881 < _4689) ? _4880 : _4881), 2147483584u));
            uint _4890 = _4666 + 52u;
            uint _4891 = _4890 + _4689;
            uint _4900 = _4666 + 64u;
            uint _4901 = _4900 + _4689;
            uint _4909 = heap_bab(_4693).Load(min(((_4901 < _4689) ? _4900 : _4901), 2147483584u));
            uint _4910 = _4666 + 68u;
            uint _4911 = _4910 + _4689;
            uint _4919 = heap_bab(_4693).Load(min(((_4911 < _4689) ? _4910 : _4911), 2147483584u));
            uint _4920 = _4666 + 80u;
            uint _4921 = _4920 + _4689;
            uint _4929 = heap_bab(_4693).Load(min(((_4921 < _4689) ? _4920 : _4921), 2147483584u));
            uint _4930 = _4666 + 84u;
            uint _4931 = _4930 + _4689;
            uint _4939 = heap_bab(_4693).Load(min(((_4931 < _4689) ? _4930 : _4931), 2147483584u));
            uint _4940 = _4666 + 88u;
            uint _4941 = _4940 + _4689;
            uint _4949 = heap_bab(_4693).Load(min(((_4941 < _4689) ? _4940 : _4941), 2147483584u));
            uint _4952 = min(min((_2150 >> 5u), TITLE_LIMIT), NULL_SLOT);
            float4 _4957 = heap_tex2d(_4952).Sample(heap_sampler(_2264), float2(_4833, _4835));
            uint _4962 = (_2155 * 1580u) + 544u;
            uint _4971 = tbl_11;
            bool _4973 = (_4971 >> 31u) != 0u;
            uint _4987 = _4973 ? (_4971 << 4u) : ld_0;
            uint _4988 = _4962 + _4987;
            float _4995 = asfloat(heap_bab(min((_4973 ? HEAP_VIEW_SLOT : _4971), NULL_SLOT)).Load(min(((_4988 < _4987) ? _4962 : _4988), 2147483584u)));
            float _4998 = float((_4869 >> 8u) & 255u);
            float _5001 = float((_4879 >> 8u) & 255u);
            float _5004 = float((_4889 >> 8u) & 255u);
            float _5006 = float(_4889 & 255u);
            float _5009 = float((_4889 >> 16u) & 255u);
            float _5012 = float((_4879 >> 16u) & 255u);
            float _5014 = float(_4879 & 255u);
            precise float _174 = _5004 * _5004;
            precise float _175 = _5006 * _5006;
            precise float _176 = _5009 * _5009;
            float _5016 = float(_4869 & 255u);
            float _5019 = mad(spvUnpackHalf2x16(_4832).x, 0.0039215688593685626983642578125f, 0.0f);
            precise float _177 = 0.001537870266474783420562744140625f * _174;
            float _5021 = (_177);
            uint _5022 = asuint(_5021);
            precise float _178 = 0.001537870266474783420562744140625f * _175;
            float _5024 = (_178);
            uint _5025 = asuint(_5024);
            float _5028 = float((_4869 >> 16u) & 255u);
            precise float _179 = 0.001537870266474783420562744140625f * _176;
            float _5030 = (_179);
            uint _5031 = asuint(_5030);
            float _5034 = mad(spvUnpackHalf2x16(_4768).x, 0.0039215688593685626983642578125f, 0.0f);
            uint _5035 = asuint(_5034);
            float _5046 = mad(_5016, _4957.x, _5014);
            float _5047 = mad(_4998, _4957.y, _5001);
            float _5064 = mad(spvUnpackHalf2x16(_4803).x, 0.0039215688593685626983642578125f, 0.0f);
            float _5065 = mad(_5028, _4957.z, _5012);
            precise float _180 = _5019 * _5046;
            precise float _181 = _5034 * _5047;
            float _182 = rcp(((((981668463u | _5022) & 2147483647u) == 0u) ? asfloat(981668463u & _5022) : max(0.001000000047497451305389404296875f, _5021)));
            float _183 = rcp(float((_4919 >> 8u) & 255u));
            precise float _184 = _5064 * _5065;
            float _185 = rcp(((((981668463u | _5025) & 2147483647u) == 0u) ? asfloat(981668463u & _5025) : max(0.001000000047497451305389404296875f, _5024)));
            float _186 = rcp(float((_4919 >> 24u) & 255u));
            float _5095 = log2(clamp((_181), 0.0f, 1.0f));
            float _187 = rcp(float((_4909 >> 24u) & 255u));
            float _188 = rcp(float((_4929 >> 8u) & 255u));
            float _189 = rcp(float((_4939 >> 8u) & 255u));
            float _190 = rcp(((((981668463u | _5031) & 2147483647u) == 0u) ? asfloat(981668463u & _5031) : max(0.001000000047497451305389404296875f, _5030)));
            precise float _191 = 100.0f * _185;
            float _5099 = (_191);
            precise float _192 = 100.0f * _182;
            float _5101 = (_192);
            float _5107 = log2(clamp((_180), 0.0f, 1.0f));
            precise float _193 = 254.9999847412109375f * _183;
            float _5115 = (_193);
            float _5119 = log2(clamp((_184), 0.0f, 1.0f));
            precise float _194 = 100.0f * _190;
            float _5121 = (_194);
            precise float _195 = _5095 * _5101;
            float _5131 = float((_4909 >> 16u) & 255u);
            precise float _196 = _5107 * _5099;
            float _5139 = clamp(exp2((_195)), 0.0f, 1.0f);
            float _197 = rcp(float((_4909 >> 8u) & 255u));
            float _198 = rcp(float((_4949 >> 8u) & 255u));
            precise float _199 = _5119 * _5121;
            float _200 = rcp(float(_4949 & 255u));
            float _5145 = clamp(exp2((_196)), 0.0f, 1.0f);
            precise float _201 = 0.0039215688593685626983642578125f * _5131;
            precise float _202 = 254.9999847412109375f * _186;
            float _5152 = (_202);
            float _5157 = clamp(exp2((_199)), 0.0f, 1.0f);
            precise float _203 = 254.9999847412109375f * _197;
            float _5159 = (_203);
            float _204 = rcp(float((_4949 >> 16u) & 255u));
            float _5163 = mad(-0.0039215688593685626983642578125f, float(_4919 & 255u), _5139);
            precise float _205 = 254.9999847412109375f * _189;
            float _5165 = (_205);
            precise float _206 = 254.9999847412109375f * _188;
            float _5167 = (_206);
            precise float _207 = 254.9999847412109375f * _187;
            float _5169 = (_207);
            float _5170 = mad(-0.0039215688593685626983642578125f, float(_4909 & 255u), _5145);
            float _208 = rcp(float((_4939 >> 24u) & 255u));
            float _5175 = float((_4929 >> 16u) & 255u);
            precise float _209 = _5159 * _5170;
            float _5181 = mad(-0.0039215688593685626983642578125f, float((_4919 >> 16u) & 255u), _5157);
            precise float _210 = _5115 * _5163;
            precise float _211 = _5139 + _5145;
            float _5187 = mad(-0.0039215688593685626983642578125f, float(_4939 & 255u), _5139);
            float _5188 = mad(-0.0039215688593685626983642578125f, float(_4929 & 255u), _5145);
            float2 _5189 = spvUnpackHalf2x16(heap_bab(_4693).Load(min(((_4891 < _4689) ? _4890 : _4891), 2147483584u)));
            float _5190 = _5189.x;
            precise float _212 = (-0.0f) - ((_201));
            float _5191 = mad(_5190, _2281, _212);
            precise float _213 = clamp((_210), 0.0f, 1.0f) + clamp((_209), 0.0f, 1.0f);
            precise float _214 = _5181 * _5152;
            float _215 = rcp(float((_4929 >> 24u) & 255u));
            precise float _216 = _211 + _5157;
            float _5197 = clamp(_216, 0.0f, 1.0f);
            uint _5198 = asuint(_5197);
            precise float _217 = 0.0039215688593685626983642578125f * _5175;
            float _5201 = mad(-0.0039215688593685626983642578125f, float((_4939 >> 16u) & 255u), _5157);
            precise float _218 = 254.9999847412109375f * _208;
            float _5203 = (_218);
            float _219 = rcp(float((_4949 >> 24u) & 255u));
            precise float _220 = _5191 * _5169;
            precise float _221 = _213 + clamp((_214), 0.0f, 1.0f);
            precise float _222 = 254.9999847412109375f * _200;
            float _5211 = (_222);
            precise float _223 = _5167 * _5188;
            float _5215 = (_223);
            precise float _224 = 254.9999847412109375f * _198;
            float _5217 = (_224);
            precise float _225 = _5165 * _5187;
            float _5221 = (_225);
            precise float _226 = (-0.0f) - ((_217));
            float _5222 = mad(_5190, _2281, _226);
            precise float _227 = 254.9999847412109375f * _215;
            float _5224 = (_227);
            precise float _228 = clamp((_220), 0.0f, 1.0f) + clamp(_221, 0.0f, 1.0f);
            float _5225 = clamp(_228, 0.0f, 1.0f);
            uint _5226 = asuint(_5225);
            precise float _229 = 254.9999847412109375f * _204;
            float _5228 = (_229);
            precise float _230 = _5201 * _5203;
            float _5232 = (_230);
            precise float _231 = _5221 * _5217;
            precise float _232 = _5215 * _5211;
            float _5250 = (((_4611 | _5226) & 2147483647u) == 0u) ? asfloat(_4611 & _5226) : max(asfloat(_4611), _5225);
            precise float _233 = _5222 * _5224;
            float _5254 = (_233);
            precise float _234 = 254.9999847412109375f * _219;
            float _5256 = (_234);
            precise float _235 = clamp((_231), 0.0f, 1.0f) + clamp((_232), 0.0f, 1.0f);
            precise float _236 = _5232 * _5228;
            precise float _237 = _4995 * _5250;
            float _5265 = (_237);
            uint _5266 = asuint(_5265);
            precise float _238 = _5254 * _5256;
            float _5271 = clamp((_238), 0.0f, 1.0f);
            uint _5272 = asuint(_5271);
            precise float _239 = _235 + clamp((_236), 0.0f, 1.0f);
            float _5273 = clamp(_239, 0.0f, 1.0f);
            uint _5274 = asuint(_5273);
            uint _5282 = asuint((((_5274 | _5272) & 2147483647u) == 0u) ? asfloat(_5274 & _5272) : max(_5273, _5271));
            uint _5288 = asuint(clamp(((_5266 & 2147483647u) == 0u) ? _5265 : max(_5265, _5265), 0.0f, 1.0f));
            uint _5526;
            uint _5527;
            uint _5528;
            uint _5529;
            uint _5530;
            uint _5531;
            uint _5532;
            uint _5533;
            uint _5534;
            if (0u != _5198)
            {
                uint _5293 = 131072u & _4850;
                bool _5294 = 0u == _5293;
                uint _5476;
                uint _5477;
                uint _5478;
                uint _5479;
                uint _5480;
                uint _5481;
                uint _5482;
                if (_5294)
                {
                    precise float _240 = ddx(_4833);
                    precise float _241 = ddy(_4833);
                    precise float _242 = ddx(_4835);
                    float _5309 = abs(_240);
                    float _5310 = abs(_241);
                    uint _5312 = asuint(_5309);
                    uint _5313 = asuint(_5310);
                    float _5319 = (((_5312 | _5313) & 2147483647u) == 0u) ? asfloat(_5312 & _5313) : max(_5309, _5310);
                    precise float _243 = ddy(_4835);
                    precise float _244 = _5319 * _5319;
                    float _5321 = abs(_242);
                    float _5322 = abs(_243);
                    uint _5324 = asuint(_5321);
                    uint _5325 = asuint(_5322);
                    float _5331 = (((_5324 | _5325) & 2147483647u) == 0u) ? asfloat(_5324 & _5325) : max(_5321, _5322);
                    float _5333 = sqrt(mad(_5331, _5331, _244));
                    precise float _245 = _5333 + _4833;
                    float4 _5336 = heap_tex2d(_4952).Sample(heap_sampler(_2264), float2(_245, _4835));
                    precise float _246 = _5333 + _4835;
                    precise float _247 = 9.9999997473787516355514526367188e-05f + _5333;
                    float4 _5341 = heap_tex2d(_4952).Sample(heap_sampler(_2264), float2(_4833, _246));
                    uint _5345 = _4666 + 40u;
                    uint _5346 = _5345 + _4689;
                    uint _5354 = heap_bab(_4693).Load(min(((_5346 < _4689) ? _5345 : _5346), 2147483584u));
                    float _248 = rcp(_247);
                    float _5355 = mad(_5016, _5336.x, _5014);
                    float _5356 = mad(_4998, _5336.y, _5001);
                    float _5357 = mad(_4998, _5341.y, _5001);
                    float _5358 = mad(_5016, _5341.x, _5014);
                    precise float _249 = _5019 * _5355;
                    float _5363 = mad(_5028, _5336.z, _5012);
                    precise float _250 = _5034 * _5356;
                    float _5368 = mad(_5028, _5341.z, _5012);
                    precise float _251 = _5034 * _5357;
                    precise float _252 = _5019 * _5358;
                    precise float _253 = _5064 * _5363;
                    float _5381 = log2(clamp((_250), 0.0f, 1.0f));
                    precise float _254 = _5064 * _5368;
                    float _5388 = float((_5354 >> 16u) & 255u);
                    float _5389 = log2(clamp((_249), 0.0f, 1.0f));
                    float _5390 = mad(-0.0039215688593685626983642578125f, _5388, _5197);
                    float _5392 = log2(clamp((_253), 0.0f, 1.0f));
                    precise float _255 = _5381 * _5101;
                    float _5396 = log2(clamp((_251), 0.0f, 1.0f));
                    precise float _256 = _5389 * _5099;
                    float _5403 = log2(clamp((_252), 0.0f, 1.0f));
                    precise float _257 = _5392 * _5121;
                    precise float _258 = float((_5354 >> 24u) & 255u) - _5388;
                    float _5407 = log2(clamp((_254), 0.0f, 1.0f));
                    precise float _259 = _5396 * _5101;
                    precise float _260 = _5403 * _5099;
                    precise float _261 = _5407 * _5121;
                    precise float _262 = clamp(exp2((_255)), 0.0f, 1.0f) + clamp(exp2((_256)), 0.0f, 1.0f);
                    float _263 = rcp(_258);
                    precise float _264 = clamp(exp2((_259)), 0.0f, 1.0f) + clamp(exp2((_260)), 0.0f, 1.0f);
                    precise float _265 = _262 + clamp(exp2((_257)), 0.0f, 1.0f);
                    precise float _266 = 254.9999847412109375f * _263;
                    float _5431 = (_266);
                    float _5432 = mad(-0.0039215688593685626983642578125f, _5388, clamp(_265, 0.0f, 1.0f));
                    precise float _267 = _264 + clamp(exp2((_261)), 0.0f, 1.0f);
                    precise float _268 = _5390 * _5431;
                    float _5438 = clamp((_268), 0.0f, 1.0f);
                    precise float _269 = _5432 * _5431;
                    float _5443 = mad(-0.0039215688593685626983642578125f, _5388, clamp(_267, 0.0f, 1.0f));
                    precise float _270 = clamp((_269), 0.0f, 1.0f) - _5438;
                    precise float _271 = _5443 * _5431;
                    precise float _272 = 0.001000000047497451305389404296875f * _248;
                    float _5450 = (_272);
                    precise float _273 = 0.010000000707805156707763671875f * _248;
                    float _5451 = (_273);
                    precise float _274 = clamp((_271), 0.0f, 1.0f) - _5438;
                    precise float _275 = 10.0f * _270;
                    float _5453 = (_275);
                    precise float _276 = _5451 * _274;
                    float _5457 = (_276);
                    precise float _277 = _5453 * _5450;
                    float _5461 = (_277);
                    float2 _5462 = spvUnpackHalf2x16(_5354);
                    float _5463 = _5462.x;
                    _5476 = asuint(mad(_5457, _5463, asfloat(_4608)));
                    _5477 = asuint(mad(_5461, _5463, asfloat(_4609)));
                    _5478 = asuint(mad(_5461, _5463, asfloat(_4712)));
                    _5479 = asuint(mad(_5457, _5463, asfloat(_4713)));
                    _5480 = 0u;
                    _5481 = asuint(_270);
                    _5482 = asuint(_5390);
                }
                else
                {
                    _5476 = _4608;
                    _5477 = _4609;
                    _5478 = _4712;
                    _5479 = _4713;
                    _5480 = _5293;
                    _5481 = _5035;
                    _5482 = _5198;
                }
                uint _5516;
                uint _5517;
                uint _5518;
                uint _5519;
                uint _5520;
                uint _5521;
                uint _5522;
                uint _5523;
                uint _5524;
                if (_5294)
                {
                    _5516 = _5476;
                    _5517 = _5477;
                    _5518 = _5478;
                    _5519 = _5479;
                    _5520 = _5480;
                    _5521 = _5282;
                    _5522 = _5481;
                    _5523 = _5266;
                    _5524 = _5288;
                }
                else
                {
                    uint _5486 = _4666 + 40u;
                    uint _5487 = _5486 + _4689;
                    uint _5495 = heap_bab(_4693).Load(min(((_5487 < _4689) ? _5486 : _5487), 2147483584u));
                    float _5498 = float((_5495 >> 16u) & 255u);
                    float _5503 = mad(-0.0039215688593685626983642578125f, _5498, asfloat(_5482));
                    float _278 = float((_5495 >> 24u) & 255u) - _5498;
                    float _279 = rcp(_278);
                    float _280 = 254.9999847412109375f * _279;
                    float _5505 = (_280);
                    float _281 = _5503 * _5505;
                    float _282 = (-0.0f) - spvUnpackHalf2x16(_5495).x;
                    _5516 = _5476;
                    _5517 = _5477;
                    _5518 = _5478;
                    _5519 = _5479;
                    _5520 = asuint(mad(clamp((_281), 0.0f, 1.0f), _282, 0.0f));
                    _5521 = _5282;
                    _5522 = _5481;
                    _5523 = _5266;
                    _5524 = _5288;
                }
                _5526 = _5516;
                _5527 = _5517;
                _5528 = _5518;
                _5529 = _5519;
                _5530 = _5520;
                _5531 = _5521;
                _5532 = _5522;
                _5533 = _5523;
                _5534 = _5524;
            }
            else
            {
                _5526 = _4608;
                _5527 = _4609;
                _5528 = _4712;
                _5529 = _4713;
                _5530 = 0u;
                _5531 = _5282;
                _5532 = _5035;
                _5533 = _5266;
                _5534 = _5288;
            }
            _5535 = _5526;
            _5536 = _5527;
            _5537 = _5528;
            _5538 = _5529;
            _5539 = _5530;
            _5540 = _5531;
            _5541 = _5532;
            _5542 = _5533;
            _5543 = _5534;
        }
        _5544 = _5535;
        _5545 = _5536;
        _5546 = _5537;
        _5547 = _5538;
        _5548 = _5539;
        _5549 = _5540;
        _5550 = _5541;
        _5551 = _5542;
        _5552 = _5543;
    }
    uint _5553 = _1994 & 256u;
    uint _5848;
    uint _5849;
    uint _5850;
    if (_5553 != 0u)
    {
        _5848 = _4610;
        _5849 = _5550;
        _5850 = 0u;
    }
    else
    {
        uint _5559 = _4666 + 48u;
        uint _5560 = _5559 + _4689;
        uint _5568 = heap_bab(_4693).Load(min(((_5560 < _4689) ? _5559 : _5560), 2147483584u));
        bool _5570 = 1.0f > asfloat(_5552);
        bool _5572 = 1u == (1u & _5568);
        uint _5845;
        uint _5846;
        uint _5847;
        if (_5572 ? (!_5570) : true)
        {
            _5845 = _4610;
            _5846 = _5550;
            _5847 = 0u;
        }
        else
        {
            float2 _5578 = spvUnpackHalf2x16(_4803);
            float _5579 = _5578.x;
            float2 _5580 = spvUnpackHalf2x16(_4768);
            float _5581 = _5580.x;
            float _5582 = mad(_5579, 1.0f, _5581);
            uint _5583 = _4666 + 8u;
            uint _5584 = _5583 + _4689;
            uint _5592 = heap_bab(_4693).Load(min(((_5584 < _4689) ? _5583 : _5584), 2147483584u));
            uint _5593 = _4666 + 12u;
            uint _5594 = _5593 + _4689;
            uint _5602 = heap_bab(_4693).Load(min(((_5594 < _4689) ? _5593 : _5594), 2147483584u));
            uint _5603 = _4666 + 16u;
            uint _5604 = _5603 + _4689;
            uint _5612 = heap_bab(_4693).Load(min(((_5604 < _4689) ? _5603 : _5604), 2147483584u));
            uint _5613 = _4666 + 72u;
            uint _5614 = _5613 + _4689;
            uint _5622 = heap_bab(_4693).Load(min(((_5614 < _4689) ? _5613 : _5614), 2147483584u));
            precise float _283 = 0.0039215688593685626983642578125f * _5582;
            float _5627 = mad(_5581, 0.0039215688593685626983642578125f, 0.0f);
            float _5628 = mad(_5579, 0.0039215688593685626983642578125f, 0.0f);
            uint _5630 = (_2155 * 1580u) + 548u;
            precise float _284 = 1.0f - asfloat(_5551);
            uint _5640 = tbl_11;
            bool _5642 = (_5640 >> 31u) != 0u;
            uint _5656 = _5642 ? (_5640 << 4u) : ld_0;
            uint _5657 = _5630 + _5656;
            float _5664 = asfloat(heap_bab(min((_5642 ? HEAP_VIEW_SLOT : _5640), NULL_SLOT)).Load(min(((_5657 < _5656) ? _5630 : _5657), 2147483584u)));
            float4 _5673 = heap_tex2d(min(min((_2150 >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_2264), float2(_4833, _4835));
            float4 _5687 = heap_tex2d(min(min(((heap_bab(_1888).Load(min(((_2080 < _1899) ? _1836 : _2080), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_2264), float2(mad(0.0039215688593685626983642578125f, float((_4701 >> 16u) & 255u), (_170)), mad(0.0039215688593685626983642578125f, _4735, (_171))));
            float _5699 = float(_5612 & 255u);
            float _5702 = float((_5612 >> 8u) & 255u);
            float _5705 = float((_5612 >> 16u) & 255u);
            precise float _285 = _5699 * _5699;
            precise float _286 = _5702 * _5702;
            precise float _287 = _5705 * _5705;
            precise float _288 = 0.001537870266474783420562744140625f * _285;
            float _5707 = (_288);
            uint _5708 = asuint(_5707);
            precise float _289 = 0.001537870266474783420562744140625f * _286;
            float _5710 = (_289);
            uint _5711 = asuint(_5710);
            precise float _290 = 0.001537870266474783420562744140625f * _287;
            float _5713 = (_290);
            uint _5714 = asuint(_5713);
            bool _5730 = (1u == (1u & (_5568 >> 1u))) && (_5572 && _5570);
            float _291 = rcp(((((981668463u | _5708) & 2147483647u) == 0u) ? asfloat(981668463u & _5708) : max(0.001000000047497451305389404296875f, _5707)));
            float _5738 = mad(float(_5592 & 255u), asfloat(_5730 ? asuint(_5673.x) : asuint(_5687.x)), float(_5602 & 255u));
            precise float _292 = (-0.0f) - ((_283));
            float _5748 = clamp(mad(_292, float((_5622 >> 16u) & 255u), spvUnpackHalf2x16(_4832).x), 0.0f, 1.0f);
            precise float _293 = 0.0039215688593685626983642578125f * _5738;
            float _5757 = (_293);
            float _294 = rcp(((((981668463u | _5711) & 2147483647u) == 0u) ? asfloat(981668463u & _5711) : max(0.001000000047497451305389404296875f, _5710)));
            precise float _295 = 100.0f * _291;
            float _5765 = (_295);
            precise float _296 = _5757 * _5748;
            float _5772 = mad(float((_5592 >> 8u) & 255u), asfloat(_5730 ? asuint(_5673.y) : asuint(_5687.y)), float((_5602 >> 8u) & 255u));
            float _5774 = mad(float((_5592 >> 16u) & 255u), asfloat(_5730 ? asuint(_5673.z) : asuint(_5687.z)), float((_5602 >> 16u) & 255u));
            float _297 = rcp(((((981668463u | _5714) & 2147483647u) == 0u) ? asfloat(981668463u & _5714) : max(0.001000000047497451305389404296875f, _5713)));
            precise float _298 = _5627 * _5772;
            precise float _299 = _5628 * _5774;
            float _5786 = log2(clamp((_296), 0.0f, 1.0f));
            precise float _300 = 100.0f * _294;
            float _5788 = (_300);
            float _5789 = log2(clamp((_298), 0.0f, 1.0f));
            precise float _301 = 100.0f * _297;
            float _5791 = (_301);
            float _5792 = log2(clamp((_299), 0.0f, 1.0f));
            precise float _302 = _5786 * _5765;
            precise float _303 = _5789 * _5788;
            precise float _304 = _5792 * _5791;
            precise float _305 = clamp(exp2((_303)), 0.0f, 1.0f) + clamp(exp2((_302)), 0.0f, 1.0f);
            precise float _306 = _305 + clamp(exp2((_304)), 0.0f, 1.0f);
            float _5811 = clamp(_306, 0.0f, 1.0f);
            uint _5812 = asuint(_5811);
            float _5823 = (((_4610 | _5812) & 2147483647u) == 0u) ? asfloat(_4610 & _5812) : max(asfloat(_4610), _5811);
            float _307 = rcp(float((_5622 >> 8u) & 255u));
            float _5827 = mad(-0.0039215688593685626983642578125f, float(_5622 & 255u), _5823);
            precise float _308 = 254.9999847412109375f * _307;
            float _5829 = (_308);
            precise float _309 = _5827 * _5829;
            float _5834 = clamp((_309), 0.0f, 1.0f);
            precise float _310 = _5834 * _284;
            float _5838 = (_310);
            precise float _311 = _5664 * _5838;
            _5845 = asuint(_5823);
            _5846 = asuint(_5774);
            _5847 = asuint((_311));
        }
        _5848 = _5845;
        _5849 = _5846;
        _5850 = _5847;
    }
    float _5851 = asfloat(_5551);
    precise float _312 = 1.0f - _5851;
    uint _5852 = _1994 & 4096u;
    bool _5854 = _5852 == 0u;
    float _5855 = asfloat(_5850);
    precise float _313 = _312 - _5855;
    uint _5856 = asuint(_313);
    uint _6675;
    uint _6676;
    uint _6677;
    uint _6678;
    uint _6679;
    uint _6680;
    uint _6681;
    uint _6682;
    uint _6683;
    uint _6684;
    uint _6685;
    uint _6686;
    uint _6687;
    uint _6688;
    uint _6689;
    uint _6690;
    uint _6691;
    uint _6692;
    uint _6693;
    uint _6694;
    uint _6695;
    uint _6696;
    uint _6697;
    uint _6698;
    uint _6699;
    uint _6700;
    uint _6701;
    uint _6702;
    uint _6703;
    uint _6704;
    uint _6705;
    uint _6706;
    uint _6707;
    uint _6708;
    uint _6709;
    uint _6710;
    uint _6711;
    bool _6712;
    if (_5852 != 0u)
    {
        uint _6637;
        uint _6638;
        uint _6639;
        uint _6640;
        uint _6641;
        uint _6642;
        uint _6643;
        uint _6644;
        uint _6645;
        uint _6646;
        uint _6647;
        uint _6648;
        uint _6649;
        uint _6650;
        uint _6651;
        uint _6652;
        uint _6653;
        uint _6654;
        uint _6655;
        uint _6656;
        uint _6657;
        uint _6658;
        uint _6659;
        uint _6660;
        uint _6661;
        uint _6662;
        uint _6663;
        uint _6664;
        uint _6665;
        uint _6666;
        uint _6667;
        uint _6668;
        uint _6669;
        uint _6670;
        uint _6671;
        uint _6672;
        uint _6673;
        bool _6674;
        if (_5854)
        {
            _6637 = _1520;
            _6638 = _1520;
            _6639 = _1520;
            _6640 = _1520;
            _6641 = _1520;
            _6642 = _1520;
            _6643 = _1520;
            _6644 = _1520;
            _6645 = _1520;
            _6646 = _1520;
            _6647 = _1520;
            _6648 = _1520;
            _6649 = _1520;
            _6650 = _1520;
            _6651 = _1520;
            _6652 = _1520;
            _6653 = _1520;
            _6654 = _1520;
            _6655 = _1520;
            _6656 = 0u;
            _6657 = 0u;
            _6658 = 0u;
            _6659 = 0u;
            _6660 = _2293;
            _6661 = 0u;
            _6662 = _5856;
            _6663 = 1065353216u;
            _6664 = _5849;
            _6665 = _4400;
            _6666 = _5551;
            _6667 = _5856;
            _6668 = _5850;
            _6669 = 0u;
            _6670 = 0u;
            _6671 = 0u;
            _6672 = 0u;
            _6673 = 1065353216u;
            _6674 = true;
        }
        else
        {
            _6637 = 0u;
            _6638 = 0u;
            _6639 = 0u;
            _6640 = 0u;
            _6641 = _2293;
            _6642 = 0u;
            _6643 = _2141;
            _6644 = _2331;
            _6645 = _2337;
            _6646 = _2680;
            _6647 = _4400;
            _6648 = _5551;
            _6649 = _5856;
            _6650 = _5850;
            _6651 = 0u;
            _6652 = 0u;
            _6653 = 0u;
            _6654 = 0u;
            _6655 = 1065353216u;
            _6656 = _1520;
            _6657 = _1520;
            _6658 = _1520;
            _6659 = _1520;
            _6660 = _1520;
            _6661 = _1520;
            _6662 = _1520;
            _6663 = _1520;
            _6664 = _1520;
            _6665 = _1520;
            _6666 = _1520;
            _6667 = _1520;
            _6668 = _1520;
            _6669 = _1520;
            _6670 = _1520;
            _6671 = _1520;
            _6672 = _1520;
            _6673 = _1520;
            _6674 = false;
        }
        _6675 = _6637;
        _6676 = _6638;
        _6677 = _6639;
        _6678 = _6640;
        _6679 = _6641;
        _6680 = _6642;
        _6681 = _6643;
        _6682 = _6644;
        _6683 = _6645;
        _6684 = _6646;
        _6685 = _6647;
        _6686 = _6648;
        _6687 = _6649;
        _6688 = _6650;
        _6689 = _6651;
        _6690 = _6652;
        _6691 = _6653;
        _6692 = _6654;
        _6693 = _6655;
        _6694 = _6656;
        _6695 = _6657;
        _6696 = _6658;
        _6697 = _6659;
        _6698 = _6660;
        _6699 = _6661;
        _6700 = _6662;
        _6701 = _6663;
        _6702 = _6664;
        _6703 = _6665;
        _6704 = _6666;
        _6705 = _6667;
        _6706 = _6668;
        _6707 = _6669;
        _6708 = _6670;
        _6709 = _6671;
        _6710 = _6672;
        _6711 = _6673;
        _6712 = _6674;
    }
    else
    {
        uint _5861 = (_2680 * 16u) + 8u;
        uint _5870 = tbl_5;
        bool _5872 = (_5870 >> 31u) != 0u;
        uint _5883 = _5872 ? (_5870 << 4u) : ld_3;
        uint _5884 = _5861 + _5883;
        uint _5896 = 65535u & heap_bab(min((_5872 ? HEAP_VIEW_SLOT : _5870), NULL_SLOT)).Load(min(((_5884 < _5883) ? _5861 : _5884), 2147483584u));
        uint _6574;
        uint _6575;
        uint _6576;
        uint _6577;
        uint _6578;
        uint _6579;
        uint _6580;
        uint _6581;
        uint _6582;
        uint _6583;
        uint _6584;
        uint _6585;
        uint _6586;
        uint _6587;
        uint _6588;
        uint _6589;
        uint _6590;
        uint _6591;
        if (0u != _5896)
        {
            uint _5901 = _5896 * 64u;
            uint _5910 = tbl_6;
            bool _5912 = (_5910 >> 31u) != 0u;
            uint _5923 = _5912 ? (_5910 << 4u) : ld_2;
            uint _5924 = _5901 + _5923;
            uint _5927 = min((_5912 ? HEAP_VIEW_SLOT : _5910), NULL_SLOT);
            uint _5935 = heap_bab(_5927).Load(min(((_5924 < _5923) ? _5901 : _5924), 2147483584u));
            uint _5937 = (_5935 << 24u) >> 24u;
            bool _5938 = _5937 > 2u;
            bool _5940 = (_5937 > 3u) && _5938;
            bool _5946 = !_5938;
            bool _5948 = (_5937 == 1u) && (_5938 ? false : true);
            uint _5950 = _5946 ? (_5948 ? _2138 : _2144) : (_5938 ? (_5940 ? _2328 : _2334) : 0u);
            uint _5953 = _5901 + 4u;
            uint _5954 = _5953 + _5923;
            uint _5962 = heap_bab(_5927).Load(min(((_5954 < _5923) ? _5953 : _5954), 2147483584u));
            uint _5963 = _5901 + 8u;
            uint _5964 = _5963 + _5923;
            uint _5972 = heap_bab(_5927).Load(min(((_5964 < _5923) ? _5963 : _5964), 2147483584u));
            uint _5973 = _5901 + 12u;
            uint _5974 = _5973 + _5923;
            uint _5982 = heap_bab(_5927).Load(min(((_5974 < _5923) ? _5973 : _5974), 2147483584u));
            precise float _314 = 1.0f - asfloat(_5950);
            uint _5986 = (1.0f == TEXCOORD_23.z) ? asuint(_314) : _5950;
            float _5987 = asfloat(_5946 ? (_5948 ? _2141 : _2147) : (_5938 ? (_5940 ? _2331 : _2337) : 0u));
            float _6001 = asfloat(_5986);
            float _6004 = mad(_6001, spvUnpackHalf2x16(_5972).x, mad(_5987, spvUnpackHalf2x16(_5972 >> 16u).x, spvUnpackHalf2x16(_5962).x));
            float _6007 = mad(_6001, spvUnpackHalf2x16(_5982).x, mad(_5987, spvUnpackHalf2x16(_5982 >> 16u).x, spvUnpackHalf2x16(_5962 >> 16u).x));
            bool _6008 = 0.0f < _6004;
            bool _6009 = 1.0f > _6004;
            bool _6010 = 0.0f < _6007;
            bool _6011 = 1.0f > _6007;
            uint _6556;
            uint _6557;
            uint _6558;
            uint _6559;
            uint _6560;
            uint _6561;
            uint _6562;
            uint _6563;
            uint _6564;
            uint _6565;
            uint _6566;
            uint _6567;
            uint _6568;
            uint _6569;
            uint _6570;
            uint _6571;
            uint _6572;
            uint _6573;
            if (_6011 ? (_6010 ? (_6009 ? (!_6008) : true) : true) : true)
            {
                _6556 = 0u;
                _6557 = 0u;
                _6558 = 0u;
                _6559 = 0u;
                _6560 = _2293;
                _6561 = 0u;
                _6562 = _5856;
                _6563 = 1065353216u;
                _6564 = _5935;
                _6565 = _4400;
                _6566 = _5551;
                _6567 = _5856;
                _6568 = _5850;
                _6569 = 0u;
                _6570 = 0u;
                _6571 = 0u;
                _6572 = 0u;
                _6573 = 1065353216u;
            }
            else
            {
                uint _6019 = _5901 + 36u;
                uint _6020 = _6019 + _5923;
                uint _6028 = heap_bab(_5927).Load(min(((_6020 < _5923) ? _6019 : _6020), 2147483584u));
                bool _6029 = 0u != _6028;
                uint _6472;
                uint _6473;
                uint _6474;
                uint _6475;
                uint _6476;
                uint _6477;
                uint _6478;
                uint _6479;
                uint _6480;
                uint _6481;
                uint _6482;
                uint _6483;
                uint _6484;
                uint _6485;
                if (_6029)
                {
                    float4 _6041 = heap_tex2d(NonUniformResourceIndex(min(min(((_6028 << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(71u, 2047u))), float2(_6004, _6007));
                    float _6042 = _6041.x;
                    float _6044 = _6041.y;
                    float _6046 = _6041.z;
                    float _6048 = _6041.w;
                    uint _6050 = _5901 + 48u;
                    uint _6051 = _6050 + _5923;
                    float _6058 = asfloat(heap_bab(_5927).Load(min(((_6051 < _5923) ? _6050 : _6051), 2147483584u)));
                    bool _6062 = (0.0f < _6058) || (0.0f > _6058);
                    uint _6325;
                    uint _6326;
                    uint _6327;
                    uint _6328;
                    uint _6329;
                    uint _6330;
                    uint _6331;
                    uint _6332;
                    if (_6062)
                    {
                        uint _6066 = _5901 + 16u;
                        uint _6067 = _6066 + _5923;
                        uint _6075 = heap_bab(_5927).Load(min(((_6067 < _5923) ? _6066 : _6067), 2147483584u));
                        uint _6076 = _5901 + 20u;
                        uint _6077 = _6076 + _5923;
                        uint _6085 = heap_bab(_5927).Load(min(((_6077 < _5923) ? _6076 : _6077), 2147483584u));
                        uint _6086 = _5901 + 24u;
                        uint _6087 = _6086 + _5923;
                        uint _6095 = heap_bab(_5927).Load(min(((_6087 < _5923) ? _6086 : _6087), 2147483584u));
                        uint _6096 = _5901 + 28u;
                        uint _6097 = _6096 + _5923;
                        uint _6105 = heap_bab(_5927).Load(min(((_6097 < _5923) ? _6096 : _6097), 2147483584u));
                        uint _6106 = _5901 + 32u;
                        uint _6107 = _6106 + _5923;
                        uint _6115 = heap_bab(_5927).Load(min(((_6107 < _5923) ? _6106 : _6107), 2147483584u));
                        precise float _318 = 0.0039215688593685626983642578125f * _6042;
                        float _6117 = (_318);
                        precise float _319 = 0.0039215688593685626983642578125f * _6044;
                        float _6119 = (_319);
                        float _6122 = float((_6085 >> 24u) & 255u);
                        float _6125 = float((_6095 >> 24u) & 255u);
                        float _6128 = float((_6085 >> 8u) & 255u);
                        float _6131 = float((_6085 >> 16u) & 255u);
                        float _6133 = float(_6085 & 255u);
                        precise float _320 = 0.0039215688593685626983642578125f * _6122;
                        float _6135 = (_320);
                        float _6137 = float(_6115 & 255u);
                        precise float _321 = _6117 * _6128;
                        float _6141 = (_321);
                        float _6144 = float((_6095 >> 8u) & 255u);
                        precise float _322 = _6117 * _6133;
                        float _6147 = (_322);
                        precise float _323 = _6117 * _6131;
                        float _6150 = (_323);
                        float _6152 = float(_6095 & 255u);
                        float _6155 = float((_6095 >> 16u) & 255u);
                        precise float _324 = _6135 * _6042;
                        float _6158 = (_324);
                        float _6160 = float(_6075 & 255u);
                        float _6163 = float((_6105 >> 24u) & 255u);
                        precise float _325 = 0.0039215688593685626983642578125f * _6125;
                        float _6165 = (_325);
                        float _6168 = float((_6115 >> 8u) & 255u);
                        precise float _326 = _6119 * _6155;
                        float _6172 = (_326);
                        precise float _327 = _6119 * _6144;
                        float _6175 = (_327);
                        precise float _328 = _6119 * _6152;
                        float _6178 = (_328);
                        precise float _329 = _6160 * _6158;
                        precise float _330 = 0.0039215688593685626983642578125f * _6046;
                        float _6187 = (_330);
                        float _6190 = float((_6105 >> 8u) & 255u);
                        float _6193 = float((_6105 >> 16u) & 255u);
                        float _6195 = float(_6105 & 255u);
                        precise float _331 = _6150 * _6135;
                        float _6198 = (_331);
                        precise float _332 = _6141 * _6135;
                        float _6201 = (_332);
                        precise float _333 = _6147 * _6135;
                        float _6204 = (_333);
                        precise float _334 = 0.0039215688593685626983642578125f * _6163;
                        float _6206 = (_334);
                        precise float _335 = 0.0039215688593685626983642578125f * _6137;
                        float _6208 = (_335);
                        precise float _336 = _6165 * _6044;
                        float _6214 = float((_6115 >> 16u) & 255u);
                        precise float _337 = _6187 * _6195;
                        float _6218 = (_337);
                        precise float _338 = _6187 * _6190;
                        float _6221 = (_338);
                        precise float _339 = _6187 * _6193;
                        float _6224 = (_339);
                        precise float _340 = _6208 * _6204;
                        precise float _341 = _6208 * _6201;
                        precise float _342 = _6208 * _6198;
                        precise float _343 = _6206 * _6046;
                        precise float _344 = _6178 * _6165;
                        precise float _345 = 0.0039215688593685626983642578125f * _6168;
                        float _6246 = (_345);
                        precise float _346 = _6175 * _6165;
                        precise float _347 = _6172 * _6165;
                        precise float _348 = _6224 * _6206;
                        precise float _349 = _6221 * _6206;
                        precise float _350 = _6218 * _6206;
                        precise float _351 = 0.0039215688593685626983642578125f * _6214;
                        float _6267 = (_351);
                        float _6271 = mad(float((_6075 >> 16u) & 255u), (_343), mad(float((_6075 >> 8u) & 255u), (_336), (_329)));
                        float _6272 = mad(_6218, _6206, mad(_6178, _6165, _6204));
                        float _6273 = mad(_6224, _6206, mad(_6172, _6165, _6198));
                        precise float _352 = 0.0039215688593685626983642578125f * _313;
                        float _6275 = (_352);
                        precise float _353 = _313 * _6048;
                        float _6278 = (_353);
                        float _6279 = mad(_6267, (_349), mad(_6246, (_346), (_341)));
                        float _6280 = mad(_6221, _6206, mad(_6175, _6165, _6201));
                        float _6281 = mad(_6206, _6046, mad(_6165, _6044, _6158));
                        float _6282 = mad(_6267, (_348), mad(_6246, (_347), (_342)));
                        float _6283 = mad(_6267, (_350), mad(_6246, (_344), (_340)));
                        precise float _354 = _6048 * _6271;
                        float _6286 = (_354);
                        precise float _355 = _6278 * _6279;
                        precise float _356 = _6281 * _6048;
                        precise float _357 = _6278 * _6282;
                        precise float _358 = _6278 * _6283;
                        precise float _359 = _6273 * _6048;
                        precise float _360 = _6280 * _6048;
                        precise float _361 = _6272 * _6048;
                        precise float _362 = _6275 * _6286;
                        _6325 = asuint((_355));
                        _6326 = asuint((_358));
                        _6327 = asuint((_357));
                        _6328 = asuint((_362));
                        _6329 = asuint(clamp((_359), 0.0f, 1.0f));
                        _6330 = asuint(clamp((_356), 0.0f, 1.0f));
                        _6331 = asuint(clamp((_360), 0.0f, 1.0f));
                        _6332 = asuint(clamp((_361), 0.0f, 1.0f));
                    }
                    else
                    {
                        _6325 = asuint(_6042);
                        _6326 = asuint(_6044);
                        _6327 = asuint(_6046);
                        _6328 = asuint(_6048);
                        _6329 = asuint(_6058);
                        _6330 = 0u;
                        _6331 = 1065353216u;
                        _6332 = _5986;
                    }
                    uint _6398;
                    uint _6399;
                    uint _6400;
                    uint _6401;
                    uint _6402;
                    uint _6403;
                    uint _6404;
                    uint _6405;
                    if (_6062)
                    {
                        _6398 = _6325;
                        _6399 = _6326;
                        _6400 = _6327;
                        _6401 = _6328;
                        _6402 = _6329;
                        _6403 = _6330;
                        _6404 = _6331;
                        _6405 = _6332;
                    }
                    else
                    {
                        float _6336 = asfloat(_6325);
                        float _6337 = asfloat(_6328);
                        precise float _363 = _6336 * _6337;
                        float _6341 = (_363);
                        uint _6343 = _5901 + 16u;
                        uint _6344 = _6343 + _5923;
                        uint _6353 = _5901 + 32u;
                        uint _6354 = _6353 + _5923;
                        float _6363 = asfloat(_6327);
                        precise float _364 = _6363 * _6337;
                        float _6366 = (_364);
                        float _6368 = asfloat(_6326);
                        precise float _365 = _6368 * _6337;
                        float _6371 = (_365);
                        precise float _366 = 0.0039215688593685626983642578125f * _6337;
                        float _6373 = (_366);
                        float _6375 = float(heap_bab(_5927).Load(min(((_6344 < _5923) ? _6343 : _6344), 2147483584u)) & 255u);
                        float _6377 = float(heap_bab(_5927).Load(min(((_6354 < _5923) ? _6353 : _6354), 2147483584u)) & 255u);
                        precise float _367 = _6373 * _6375;
                        precise float _368 = 0.0039215688593685626983642578125f * _6377;
                        float _6384 = (_368);
                        precise float _369 = _6384 * _6341;
                        precise float _370 = _6384 * _6371;
                        precise float _371 = _6384 * _6366;
                        _6398 = asuint((_370));
                        _6399 = asuint((_369));
                        _6400 = asuint((_371));
                        _6401 = asuint((_367));
                        _6402 = asuint(_6366);
                        _6403 = _6328;
                        _6404 = asuint(_6371);
                        _6405 = asuint(_6341);
                    }
                    float _6406 = asfloat(_6403);
                    precise float _372 = 1.0f - _6406;
                    uint _6407 = asuint(_372);
                    float _6408 = asfloat(_6402);
                    precise float _373 = _6406 * _6408;
                    float _6412 = (_373);
                    uint _6414 = (_5935 << 16u) >> 24u;
                    float _6416 = asfloat(_6405);
                    precise float _374 = _6406 * _6416;
                    float _6419 = (_374);
                    float _6420 = asfloat(_4400);
                    precise float _375 = _372 * _6420;
                    precise float _376 = _372 * _5851;
                    float _6430 = asfloat(_6404);
                    precise float _377 = _6406 * _6430;
                    float _6433 = (_377);
                    bool _6436 = _6011 && (_6010 && (_6009 && _6008));
                    precise float _378 = _372 * _5855;
                    bool _6444 = (_6414 > 1u) && _6436;
                    uint _6445 = _6444 ? asuint((_376)) : _5551;
                    uint _6446 = _6444 ? asuint((_378)) : _5850;
                    precise float _379 = 1.0f - asfloat(_6445);
                    bool _6449 = (_6414 != 0u) && _6436;
                    precise float _380 = _379 - asfloat(_6446);
                    uint _6452 = asuint(_380);
                    precise float _381 = _6412 * _380;
                    precise float _382 = _380 * _372;
                    precise float _383 = _6433 * _380;
                    precise float _384 = _6419 * _380;
                    _6472 = _6398;
                    _6473 = _6399;
                    _6474 = _6400;
                    _6475 = _6401;
                    _6476 = _6452;
                    _6477 = _6449 ? _6407 : 1065353216u;
                    _6478 = ((_6414 > 2u) && _6436) ? asuint((_375)) : _4400;
                    _6479 = _6445;
                    _6480 = _6449 ? asuint((_382)) : _6452;
                    _6481 = _6446;
                    _6482 = asuint((_381));
                    _6483 = asuint((_384));
                    _6484 = asuint((_383));
                    _6485 = _6449 ? 1065353216u : _6407;
                }
                else
                {
                    _6472 = 0u;
                    _6473 = 0u;
                    _6474 = 0u;
                    _6475 = 0u;
                    _6476 = _5856;
                    _6477 = 1065353216u;
                    _6478 = _4400;
                    _6479 = _5551;
                    _6480 = _5856;
                    _6481 = _5850;
                    _6482 = 0u;
                    _6483 = 0u;
                    _6484 = 0u;
                    _6485 = 1065353216u;
                }
                uint _6486 = _5901 + 40u;
                uint _6487 = _6486 + _5923;
                uint _6495 = heap_bab(_5927).Load(min(((_6487 < _5923) ? _6486 : _6487), 2147483584u));
                uint _6537;
                uint _6538;
                uint _6539;
                uint _6540;
                uint _6541;
                uint _6542;
                uint _6543;
                uint _6544;
                uint _6545;
                uint _6546;
                uint _6547;
                uint _6548;
                uint _6549;
                uint _6550;
                uint _6551;
                uint _6552;
                uint _6553;
                uint _6554;
                if (0u != _6495)
                {
                    float4 _6508 = heap_tex2d(NonUniformResourceIndex(min(min(((_6495 << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(64u, 2047u))), float2(_6004, _6007));
                    float _6509 = _6508.x;
                    float _6510 = _6508.y;
                    precise float _388 = _6508.z - _2292;
                    float _6520 = asfloat((_6029 && (_6011 && (_6010 && (_6009 && _6008)))) ? _6485 : asuint(_6508.w));
                    float _6521 = asfloat(_6476);
                    precise float _389 = _6520 * _6521;
                    float _6525 = (_389);
                    float _390 = _6525 * _6509;
                    float _391 = _6525 * _6510;
                    _6537 = _6472;
                    _6538 = _6473;
                    _6539 = _6474;
                    _6540 = _6475;
                    _6541 = asuint(mad(_6525, _388, _2292));
                    _6542 = asuint((_390));
                    _6543 = _6476;
                    _6544 = _6477;
                    _6545 = _5935;
                    _6546 = _6478;
                    _6547 = _6479;
                    _6548 = _6480;
                    _6549 = _6481;
                    _6550 = _6482;
                    _6551 = _6483;
                    _6552 = _6484;
                    _6553 = asuint((_391));
                    _6554 = _6485;
                }
                else
                {
                    _6537 = _6472;
                    _6538 = _6473;
                    _6539 = _6474;
                    _6540 = _6475;
                    _6541 = _2293;
                    _6542 = 0u;
                    _6543 = _6476;
                    _6544 = _6477;
                    _6545 = _5935;
                    _6546 = _6478;
                    _6547 = _6479;
                    _6548 = _6480;
                    _6549 = _6481;
                    _6550 = _6482;
                    _6551 = _6483;
                    _6552 = _6484;
                    _6553 = 0u;
                    _6554 = _6485;
                }
                _6556 = _6537;
                _6557 = _6538;
                _6558 = _6539;
                _6559 = _6540;
                _6560 = _6541;
                _6561 = _6542;
                _6562 = _6543;
                _6563 = _6544;
                _6564 = _6545;
                _6565 = _6546;
                _6566 = _6547;
                _6567 = _6548;
                _6568 = _6549;
                _6569 = _6550;
                _6570 = _6551;
                _6571 = _6552;
                _6572 = _6553;
                _6573 = _6554;
            }
            _6574 = _6556;
            _6575 = _6557;
            _6576 = _6558;
            _6577 = _6559;
            _6578 = _6560;
            _6579 = _6561;
            _6580 = _6562;
            _6581 = _6563;
            _6582 = _6564;
            _6583 = _6565;
            _6584 = _6566;
            _6585 = _6567;
            _6586 = _6568;
            _6587 = _6569;
            _6588 = _6570;
            _6589 = _6571;
            _6590 = _6572;
            _6591 = _6573;
        }
        else
        {
            _6574 = 0u;
            _6575 = 0u;
            _6576 = 0u;
            _6577 = 0u;
            _6578 = _2293;
            _6579 = 0u;
            _6580 = _5856;
            _6581 = 1065353216u;
            _6582 = _5849;
            _6583 = _4400;
            _6584 = _5551;
            _6585 = _5856;
            _6586 = _5850;
            _6587 = 0u;
            _6588 = 0u;
            _6589 = 0u;
            _6590 = 0u;
            _6591 = 1065353216u;
        }
        uint _6595;
        uint _6596;
        uint _6597;
        uint _6598;
        uint _6599;
        uint _6600;
        uint _6601;
        uint _6602;
        uint _6603;
        uint _6604;
        uint _6605;
        uint _6606;
        uint _6607;
        uint _6608;
        uint _6609;
        uint _6610;
        uint _6611;
        uint _6612;
        uint _6613;
        uint _6614;
        uint _6615;
        uint _6616;
        uint _6617;
        uint _6618;
        uint _6619;
        uint _6620;
        uint _6621;
        uint _6622;
        uint _6623;
        uint _6624;
        uint _6625;
        uint _6626;
        uint _6627;
        uint _6628;
        uint _6629;
        uint _6630;
        uint _6631;
        bool _6632;
        if (_5854)
        {
            _6595 = _1520;
            _6596 = _1520;
            _6597 = _1520;
            _6598 = _1520;
            _6599 = _1520;
            _6600 = _1520;
            _6601 = _1520;
            _6602 = _1520;
            _6603 = _1520;
            _6604 = _1520;
            _6605 = _1520;
            _6606 = _1520;
            _6607 = _1520;
            _6608 = _1520;
            _6609 = _1520;
            _6610 = _1520;
            _6611 = _1520;
            _6612 = _1520;
            _6613 = _1520;
            _6614 = _6574;
            _6615 = _6575;
            _6616 = _6576;
            _6617 = _6577;
            _6618 = _6578;
            _6619 = _6579;
            _6620 = _6580;
            _6621 = _6581;
            _6622 = _6582;
            _6623 = _6583;
            _6624 = _6584;
            _6625 = _6585;
            _6626 = _6586;
            _6627 = _6587;
            _6628 = _6588;
            _6629 = _6589;
            _6630 = _6590;
            _6631 = _6591;
            _6632 = true;
        }
        else
        {
            _6595 = _6574;
            _6596 = _6575;
            _6597 = _6576;
            _6598 = _6577;
            _6599 = _6578;
            _6600 = _6579;
            _6601 = _2141;
            _6602 = _2331;
            _6603 = _2337;
            _6604 = _2680;
            _6605 = _6583;
            _6606 = _6584;
            _6607 = _6585;
            _6608 = _6586;
            _6609 = _6587;
            _6610 = _6588;
            _6611 = _6589;
            _6612 = _6590;
            _6613 = _6591;
            _6614 = _1520;
            _6615 = _1520;
            _6616 = _1520;
            _6617 = _1520;
            _6618 = _1520;
            _6619 = _1520;
            _6620 = _1520;
            _6621 = _1520;
            _6622 = _1520;
            _6623 = _1520;
            _6624 = _1520;
            _6625 = _1520;
            _6626 = _1520;
            _6627 = _1520;
            _6628 = _1520;
            _6629 = _1520;
            _6630 = _1520;
            _6631 = _1520;
            _6632 = false;
        }
        _6675 = _6595;
        _6676 = _6596;
        _6677 = _6597;
        _6678 = _6598;
        _6679 = _6599;
        _6680 = _6600;
        _6681 = _6601;
        _6682 = _6602;
        _6683 = _6603;
        _6684 = _6604;
        _6685 = _6605;
        _6686 = _6606;
        _6687 = _6607;
        _6688 = _6608;
        _6689 = _6609;
        _6690 = _6610;
        _6691 = _6611;
        _6692 = _6612;
        _6693 = _6613;
        _6694 = _6614;
        _6695 = _6615;
        _6696 = _6616;
        _6697 = _6617;
        _6698 = _6618;
        _6699 = _6619;
        _6700 = _6620;
        _6701 = _6621;
        _6702 = _6622;
        _6703 = _6623;
        _6704 = _6624;
        _6705 = _6625;
        _6706 = _6626;
        _6707 = _6627;
        _6708 = _6628;
        _6709 = _6629;
        _6710 = _6630;
        _6711 = _6631;
        _6712 = _6632;
    }
    uint _7497;
    uint _7498;
    uint _7499;
    uint _7500;
    uint _7501;
    uint _7502;
    uint _7503;
    uint _7504;
    uint _7505;
    uint _7506;
    uint _7507;
    uint _7508;
    uint _7509;
    uint _7510;
    uint _7511;
    uint _7512;
    uint _7513;
    uint _7514;
    uint _7515;
    if (_6712)
    {
        uint _6716 = _2680 * 16u;
        uint _6725 = tbl_5;
        bool _6727 = (_6725 >> 31u) != 0u;
        uint _6738 = _6727 ? (_6725 << 4u) : ld_3;
        uint _6739 = _6716 + _6738;
        uint _6751 = 65535u & heap_bab(min((_6727 ? HEAP_VIEW_SLOT : _6725), NULL_SLOT)).Load(min(((_6739 < _6738) ? _6716 : _6739), 2147483584u));
        uint _7478;
        uint _7479;
        uint _7480;
        uint _7481;
        uint _7482;
        uint _7483;
        uint _7484;
        uint _7485;
        uint _7486;
        uint _7487;
        uint _7488;
        uint _7489;
        uint _7490;
        uint _7491;
        uint _7492;
        uint _7493;
        uint _7494;
        uint _7495;
        uint _7496;
        if (0u != _6751)
        {
            uint _6756 = _6751 * 64u;
            uint _6765 = tbl_6;
            bool _6767 = (_6765 >> 31u) != 0u;
            uint _6778 = _6767 ? (_6765 << 4u) : ld_2;
            uint _6779 = _6756 + _6778;
            uint _6782 = min((_6767 ? HEAP_VIEW_SLOT : _6765), NULL_SLOT);
            uint _6790 = heap_bab(_6782).Load(min(((_6779 < _6778) ? _6756 : _6779), 2147483584u));
            uint _6792 = (_6790 << 24u) >> 24u;
            bool _6793 = _6792 > 2u;
            bool _6795 = (_6792 > 3u) && _6793;
            uint _6797 = _6793 ? (_6795 ? _2328 : _2334) : _2138;
            uint _6799 = _6793 ? (_6795 ? _2331 : _2337) : _2141;
            bool _6801 = !_6793;
            bool _6803 = (_6792 == 1u) && (_6793 ? false : true);
            uint _6805 = _6801 ? (_6803 ? _6797 : _2144) : _6797;
            precise float _392 = 1.0f - asfloat(_6805);
            uint _6812 = _6756 + 4u;
            uint _6813 = _6812 + _6778;
            uint _6821 = heap_bab(_6782).Load(min(((_6813 < _6778) ? _6812 : _6813), 2147483584u));
            uint _6822 = _6756 + 8u;
            uint _6823 = _6822 + _6778;
            uint _6831 = heap_bab(_6782).Load(min(((_6823 < _6778) ? _6822 : _6823), 2147483584u));
            uint _6832 = _6756 + 12u;
            uint _6833 = _6832 + _6778;
            uint _6841 = heap_bab(_6782).Load(min(((_6833 < _6778) ? _6832 : _6833), 2147483584u));
            float _6842 = asfloat(_6801 ? (_6803 ? _6799 : _2147) : _6799);
            float _6848 = mad(_6842, spvUnpackHalf2x16(_6831 >> 16u).x, spvUnpackHalf2x16(_6821).x);
            uint _6849 = asuint(_6848);
            float _6857 = asfloat((1.0f == TEXCOORD_23.z) ? asuint(_392) : _6805);
            float _6860 = mad(_6857, spvUnpackHalf2x16(_6831).x, _6848);
            float _6863 = mad(_6857, spvUnpackHalf2x16(_6841).x, mad(_6842, spvUnpackHalf2x16(_6841 >> 16u).x, spvUnpackHalf2x16(_6821 >> 16u).x));
            uint _6864 = asuint(_6863);
            bool _6865 = 0.0f < _6860;
            bool _6866 = 1.0f > _6860;
            bool _6867 = 0.0f < _6863;
            bool _6868 = 1.0f > _6863;
            uint _7459;
            uint _7460;
            uint _7461;
            uint _7462;
            uint _7463;
            uint _7464;
            uint _7465;
            uint _7466;
            uint _7467;
            uint _7468;
            uint _7469;
            uint _7470;
            uint _7471;
            uint _7472;
            uint _7473;
            uint _7474;
            uint _7475;
            uint _7476;
            uint _7477;
            if (_6868 ? (_6867 ? (_6866 ? (!_6865) : true) : true) : true)
            {
                _7459 = _6694;
                _7460 = _6695;
                _7461 = _6696;
                _7462 = _6697;
                _7463 = _6698;
                _7464 = _6699;
                _7465 = _6864;
                _7466 = _6821;
                _7467 = _6849;
                _7468 = _6751;
                _7469 = _6703;
                _7470 = _6704;
                _7471 = _6705;
                _7472 = _6706;
                _7473 = _6707;
                _7474 = _6708;
                _7475 = _6709;
                _7476 = _6710;
                _7477 = _6711;
            }
            else
            {
                uint _6876 = _6756 + 36u;
                uint _6877 = _6876 + _6778;
                uint _6885 = heap_bab(_6782).Load(min(((_6877 < _6778) ? _6876 : _6877), 2147483584u));
                bool _6886 = 0u != _6885;
                uint _7374;
                uint _7375;
                uint _7376;
                uint _7377;
                uint _7378;
                uint _7379;
                uint _7380;
                uint _7381;
                uint _7382;
                uint _7383;
                uint _7384;
                uint _7385;
                uint _7386;
                uint _7387;
                uint _7388;
                if (_6886)
                {
                    float4 _6898 = heap_tex2d(NonUniformResourceIndex(min(min(((_6885 << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(71u, 2047u))), float2(_6860, _6863));
                    float _6899 = _6898.x;
                    float _6901 = _6898.y;
                    float _6903 = _6898.z;
                    float _6905 = _6898.w;
                    uint _6907 = _6756 + 48u;
                    uint _6908 = _6907 + _6778;
                    float _6915 = asfloat(heap_bab(_6782).Load(min(((_6908 < _6778) ? _6907 : _6908), 2147483584u)));
                    bool _6919 = (0.0f < _6915) || (0.0f > _6915);
                    uint _7203;
                    uint _7204;
                    uint _7205;
                    uint _7206;
                    uint _7207;
                    uint _7208;
                    uint _7209;
                    uint _7210;
                    if (_6919)
                    {
                        uint _6923 = _6756 + 16u;
                        uint _6924 = _6923 + _6778;
                        uint _6932 = heap_bab(_6782).Load(min(((_6924 < _6778) ? _6923 : _6924), 2147483584u));
                        uint _6933 = _6756 + 20u;
                        uint _6934 = _6933 + _6778;
                        uint _6942 = heap_bab(_6782).Load(min(((_6934 < _6778) ? _6933 : _6934), 2147483584u));
                        uint _6943 = _6756 + 24u;
                        uint _6944 = _6943 + _6778;
                        uint _6952 = heap_bab(_6782).Load(min(((_6944 < _6778) ? _6943 : _6944), 2147483584u));
                        uint _6953 = _6756 + 28u;
                        uint _6954 = _6953 + _6778;
                        uint _6962 = heap_bab(_6782).Load(min(((_6954 < _6778) ? _6953 : _6954), 2147483584u));
                        uint _6963 = _6756 + 32u;
                        uint _6964 = _6963 + _6778;
                        uint _6972 = heap_bab(_6782).Load(min(((_6964 < _6778) ? _6963 : _6964), 2147483584u));
                        precise float _396 = 0.0039215688593685626983642578125f * _6899;
                        float _6974 = (_396);
                        precise float _397 = 0.0039215688593685626983642578125f * _6901;
                        float _6976 = (_397);
                        precise float _398 = 0.0039215688593685626983642578125f * _6903;
                        float _6978 = (_398);
                        float _6980 = float(_6932 & 255u);
                        float _6983 = float((_6942 >> 24u) & 255u);
                        float _6986 = float((_6952 >> 24u) & 255u);
                        float _6989 = float((_6952 >> 8u) & 255u);
                        precise float _399 = 0.0039215688593685626983642578125f * _6983;
                        float _6991 = (_399);
                        precise float _400 = _6976 * _6989;
                        float _6995 = (_400);
                        precise float _401 = _6991 * _6899;
                        float _6998 = (_401);
                        precise float _402 = 0.0039215688593685626983642578125f * _6986;
                        float _7000 = (_402);
                        precise float _403 = _6980 * _6998;
                        precise float _404 = _7000 * _6901;
                        float _7017 = float(_6942 & 255u);
                        float _7020 = float((_6942 >> 8u) & 255u);
                        float _7023 = float((_6942 >> 16u) & 255u);
                        precise float _405 = _6974 * _7017;
                        float _7027 = (_405);
                        precise float _406 = _6974 * _7020;
                        float _7030 = (_406);
                        precise float _407 = _6974 * _7023;
                        float _7033 = (_407);
                        float _7035 = float(_6952 & 255u);
                        float _7038 = float((_6952 >> 16u) & 255u);
                        precise float _408 = _7033 * _6991;
                        float _7041 = (_408);
                        precise float _409 = _6976 * _7035;
                        float _7044 = (_409);
                        precise float _410 = _6976 * _7038;
                        float _7047 = (_410);
                        precise float _411 = _7027 * _6991;
                        float _7050 = (_411);
                        precise float _412 = _7030 * _6991;
                        float _7053 = (_412);
                        float _7055 = float(_6972 & 255u);
                        float _7058 = float((_6972 >> 8u) & 255u);
                        precise float _413 = _7044 * _7000;
                        precise float _414 = 0.0039215688593685626983642578125f * _7055;
                        float _7063 = (_414);
                        precise float _415 = 0.0039215688593685626983642578125f * _7058;
                        float _7065 = (_415);
                        precise float _416 = _7063 * _7050;
                        precise float _417 = _7063 * _7053;
                        precise float _418 = _7063 * _7041;
                        float _7079 = float((_6972 >> 16u) & 255u);
                        precise float _419 = _6995 * _7000;
                        precise float _420 = 0.0039215688593685626983642578125f * _7079;
                        float _7087 = (_420);
                        precise float _421 = _7047 * _7000;
                        float _7095 = float((_6962 >> 24u) & 255u);
                        precise float _422 = 0.0039215688593685626983642578125f * _7095;
                        float _7097 = (_422);
                        precise float _423 = _7097 * _6903;
                        float _7101 = mad(_7097, _6903, mad(_7000, _6901, _6998));
                        float _7102 = mad(float((_6932 >> 16u) & 255u), (_423), mad(float((_6932 >> 8u) & 255u), (_404), (_403)));
                        float _7104 = float(_6962 & 255u);
                        float _7107 = float((_6962 >> 8u) & 255u);
                        float _7110 = float((_6962 >> 16u) & 255u);
                        precise float _424 = _6978 * _7104;
                        float _7114 = (_424);
                        precise float _425 = _6978 * _7107;
                        float _7117 = (_425);
                        precise float _426 = _6978 * _7110;
                        float _7120 = (_426);
                        float _7121 = mad(_7114, _7097, mad(_7044, _7000, _7050));
                        precise float _427 = _7114 * _7097;
                        precise float _428 = _7117 * _7097;
                        float _7128 = mad(_7120, _7097, mad(_7047, _7000, _7041));
                        precise float _429 = _7120 * _7097;
                        float _7132 = mad(_7117, _7097, mad(_6995, _7000, _7053));
                        float _7133 = mad(_7087, (_427), mad(_7065, (_413), (_416)));
                        float _7134 = mad(_7087, (_428), mad(_7065, (_419), (_417)));
                        precise float _430 = _7121 * _6905;
                        float _7141 = mad(_7087, (_429), mad(_7065, (_421), (_418)));
                        float _7142 = asfloat(_6705);
                        precise float _431 = _7142 * _7102;
                        float _7146 = (_431);
                        float _7147 = asfloat(_6711);
                        precise float _432 = _7147 * _7133;
                        float _7151 = (_432);
                        precise float _433 = _7147 * _7134;
                        float _7154 = (_433);
                        precise float _434 = _7147 * _7141;
                        float _7157 = (_434);
                        precise float _435 = 0.0039215688593685626983642578125f * _7146;
                        float _7159 = (_435);
                        precise float _436 = _7142 * _7151;
                        float _7162 = (_436);
                        precise float _437 = _7142 * _7154;
                        float _7165 = (_437);
                        precise float _438 = _7132 * _6905;
                        precise float _439 = _7142 * _7157;
                        float _7173 = (_439);
                        precise float _440 = _7147 * _7159;
                        float _7176 = (_440);
                        precise float _441 = _7128 * _6905;
                        precise float _442 = _7165 * _6905;
                        precise float _443 = _7162 * _6905;
                        precise float _444 = _7173 * _6905;
                        precise float _445 = _7176 * _6905;
                        precise float _446 = _7101 * _6905;
                        _7203 = asuint(clamp((_446), 0.0f, 1.0f));
                        _7204 = asuint(clamp((_430), 0.0f, 1.0f));
                        _7205 = asuint(clamp((_438), 0.0f, 1.0f));
                        _7206 = asuint((_443));
                        _7207 = asuint(clamp((_441), 0.0f, 1.0f));
                        _7208 = asuint((_442));
                        _7209 = asuint((_445));
                        _7210 = asuint((_444));
                    }
                    else
                    {
                        _7203 = asuint(_6915);
                        _7204 = _6841;
                        _7205 = _6849;
                        _7206 = _6700;
                        _7207 = _6702;
                        _7208 = asuint(_6899);
                        _7209 = asuint(_6901);
                        _7210 = asuint(_6903);
                    }
                    uint _7275;
                    uint _7276;
                    uint _7277;
                    uint _7278;
                    uint _7279;
                    uint _7280;
                    uint _7281;
                    uint _7282;
                    if (_6919)
                    {
                        _7275 = _7203;
                        _7276 = _7204;
                        _7277 = _7205;
                        _7278 = _7206;
                        _7279 = _7207;
                        _7280 = _7208;
                        _7281 = _7209;
                        _7282 = _7210;
                    }
                    else
                    {
                        uint _7214 = _6756 + 16u;
                        uint _7215 = _7214 + _6778;
                        uint _7224 = _6756 + 32u;
                        uint _7225 = _7224 + _6778;
                        float _7234 = asfloat(_7208);
                        precise float _447 = _7234 * _6905;
                        float _7238 = (_447);
                        precise float _448 = 0.0039215688593685626983642578125f * _6905;
                        float _7240 = (_448);
                        float _7241 = asfloat(_7209);
                        precise float _449 = _7241 * _6905;
                        float _7244 = (_449);
                        float _7246 = asfloat(_7210);
                        precise float _450 = _7246 * _6905;
                        float _7249 = (_450);
                        float _7252 = float(heap_bab(_6782).Load(min(((_7215 < _6778) ? _7214 : _7215), 2147483584u)) & 255u);
                        float _7254 = float(heap_bab(_6782).Load(min(((_7225 < _6778) ? _7224 : _7225), 2147483584u)) & 255u);
                        precise float _451 = _7240 * _7252;
                        precise float _452 = 0.0039215688593685626983642578125f * _7254;
                        float _7261 = (_452);
                        precise float _453 = _7261 * _7238;
                        precise float _454 = _7261 * _7244;
                        precise float _455 = _7261 * _7249;
                        _7275 = asuint(_6905);
                        _7276 = asuint(_7238);
                        _7277 = asuint(_7244);
                        _7278 = asuint((_453));
                        _7279 = asuint(_7249);
                        _7280 = asuint((_454));
                        _7281 = asuint((_451));
                        _7282 = asuint((_455));
                    }
                    float _7283 = asfloat(_7275);
                    precise float _456 = 1.0f - _7283;
                    precise float _457 = asfloat(_7280) + asfloat(_6694);
                    uint _7288 = (_6790 << 16u) >> 24u;
                    precise float _458 = asfloat(_7281) + asfloat(_6697);
                    float _7293 = asfloat(_6704);
                    precise float _459 = _456 * _7293;
                    float _7299 = asfloat(_6706);
                    precise float _460 = _456 * _7299;
                    precise float _461 = asfloat(_7278) + asfloat(_6695);
                    float _7307 = asfloat(_7276);
                    precise float _462 = _7283 * _7307;
                    float _7312 = asfloat(_6703);
                    precise float _463 = _456 * _7312;
                    bool _7319 = _6868 && (_6867 && (_6866 && _6865));
                    bool _7320 = (_7288 > 1u) && _7319;
                    uint _7321 = _7320 ? asuint((_459)) : _6704;
                    uint _7322 = _7320 ? asuint((_460)) : _6706;
                    float _7323 = asfloat(_7277);
                    precise float _464 = _7283 * _7323;
                    float _7326 = (_464);
                    precise float _465 = 1.0f - asfloat(_7321);
                    precise float _466 = asfloat(_7282) + asfloat(_6696);
                    float _7333 = asfloat(_6711);
                    precise float _467 = _456 * _7333;
                    float _7336 = (_467);
                    precise float _468 = _465 - asfloat(_7322);
                    float _7340 = asfloat(_6701);
                    precise float _469 = _468 * _7340;
                    float _7344 = (_469);
                    uint _7345 = asuint(_7344);
                    float _7346 = asfloat(_7279);
                    precise float _470 = _7283 * _7346;
                    bool _7359 = _7288 == 0u;
                    precise float _471 = _7336 * _456;
                    precise float _472 = _7344 * _456;
                    _7374 = asuint(_457);
                    _7375 = asuint(_461);
                    _7376 = asuint(_466);
                    _7377 = asuint(_458);
                    _7378 = _7275;
                    _7379 = asuint(_7326);
                    _7380 = _7345;
                    _7381 = ((_7288 > 2u) && _7319) ? asuint((_463)) : _6703;
                    _7382 = _7321;
                    _7383 = asuint((!_7359) ? ((_472)) : asfloat(_7359 ? _7345 : _6705));
                    _7384 = _7322;
                    _7385 = asuint(mad((_470), _7344, asfloat(_6707)));
                    _7386 = asuint(mad((_462), _7344, asfloat(_6708)));
                    _7387 = asuint(mad(_7326, _7344, asfloat(_6709)));
                    _7388 = asuint(_7359 ? ((_471)) : _7336);
                }
                else
                {
                    _7374 = _6694;
                    _7375 = _6695;
                    _7376 = _6696;
                    _7377 = _6697;
                    _7378 = 0u;
                    _7379 = _6849;
                    _7380 = _6700;
                    _7381 = _6703;
                    _7382 = _6704;
                    _7383 = _6705;
                    _7384 = _6706;
                    _7385 = _6707;
                    _7386 = _6708;
                    _7387 = _6709;
                    _7388 = _6711;
                }
                uint _7389 = _6756 + 40u;
                uint _7390 = _7389 + _6778;
                uint _7398 = heap_bab(_6782).Load(min(((_7390 < _6778) ? _7389 : _7390), 2147483584u));
                uint _7439;
                uint _7440;
                uint _7441;
                uint _7442;
                uint _7443;
                uint _7444;
                uint _7445;
                uint _7446;
                uint _7447;
                uint _7448;
                uint _7449;
                uint _7450;
                uint _7451;
                uint _7452;
                uint _7453;
                uint _7454;
                uint _7455;
                uint _7456;
                uint _7457;
                if (0u != _7398)
                {
                    float4 _7411 = heap_tex2d(NonUniformResourceIndex(min(min(((_7398 << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT))).Sample(heap_sampler(NonUniformResourceIndex(min(64u, 2047u))), float2(_6860, _6863));
                    float _7417 = asfloat(_6698);
                    precise float _476 = _7411.z - _7417;
                    float _7424 = asfloat((_6886 && (_6868 && (_6867 && (_6866 && _6865)))) ? _7378 : asuint(_7411.w));
                    float _7425 = asfloat(_7380);
                    float _477 = _7424 * _7425;
                    float _7429 = (_477);
                    _7439 = _7374;
                    _7440 = _7375;
                    _7441 = _7376;
                    _7442 = _7377;
                    _7443 = asuint(mad(_7429, _476, _7417));
                    _7444 = asuint(mad(_7429, _7411.x, asfloat(_6699)));
                    _7445 = asuint(_476);
                    _7446 = _7378;
                    _7447 = _7379;
                    _7448 = _6751;
                    _7449 = _7381;
                    _7450 = _7382;
                    _7451 = _7383;
                    _7452 = _7384;
                    _7453 = _7385;
                    _7454 = _7386;
                    _7455 = _7387;
                    _7456 = asuint(mad(_7429, _7411.y, asfloat(_6710)));
                    _7457 = _7388;
                }
                else
                {
                    _7439 = _7374;
                    _7440 = _7375;
                    _7441 = _7376;
                    _7442 = _7377;
                    _7443 = _6698;
                    _7444 = _6699;
                    _7445 = _6864;
                    _7446 = _7378;
                    _7447 = _7379;
                    _7448 = _6751;
                    _7449 = _7381;
                    _7450 = _7382;
                    _7451 = _7383;
                    _7452 = _7384;
                    _7453 = _7385;
                    _7454 = _7386;
                    _7455 = _7387;
                    _7456 = _6710;
                    _7457 = _7388;
                }
                _7459 = _7439;
                _7460 = _7440;
                _7461 = _7441;
                _7462 = _7442;
                _7463 = _7443;
                _7464 = _7444;
                _7465 = _7445;
                _7466 = _7446;
                _7467 = _7447;
                _7468 = _7448;
                _7469 = _7449;
                _7470 = _7450;
                _7471 = _7451;
                _7472 = _7452;
                _7473 = _7453;
                _7474 = _7454;
                _7475 = _7455;
                _7476 = _7456;
                _7477 = _7457;
            }
            _7478 = _7459;
            _7479 = _7460;
            _7480 = _7461;
            _7481 = _7462;
            _7482 = _7463;
            _7483 = _7464;
            _7484 = _7465;
            _7485 = _7466;
            _7486 = _7467;
            _7487 = _7468;
            _7488 = _7469;
            _7489 = _7470;
            _7490 = _7471;
            _7491 = _7472;
            _7492 = _7473;
            _7493 = _7474;
            _7494 = _7475;
            _7495 = _7476;
            _7496 = _7477;
        }
        else
        {
            _7478 = _6694;
            _7479 = _6695;
            _7480 = _6696;
            _7481 = _6697;
            _7482 = _6698;
            _7483 = _6699;
            _7484 = _2141;
            _7485 = _2331;
            _7486 = _2337;
            _7487 = _6751;
            _7488 = _6703;
            _7489 = _6704;
            _7490 = _6705;
            _7491 = _6706;
            _7492 = _6707;
            _7493 = _6708;
            _7494 = _6709;
            _7495 = _6710;
            _7496 = _6711;
        }
        _7497 = _7478;
        _7498 = _7479;
        _7499 = _7480;
        _7500 = _7481;
        _7501 = _7482;
        _7502 = _7483;
        _7503 = _7484;
        _7504 = _7485;
        _7505 = _7486;
        _7506 = _7487;
        _7507 = _7488;
        _7508 = _7489;
        _7509 = _7490;
        _7510 = _7491;
        _7511 = _7492;
        _7512 = _7493;
        _7513 = _7494;
        _7514 = _7495;
        _7515 = _7496;
    }
    else
    {
        _7497 = _6675;
        _7498 = _6676;
        _7499 = _6677;
        _7500 = _6678;
        _7501 = _6679;
        _7502 = _6680;
        _7503 = _6681;
        _7504 = _6682;
        _7505 = _6683;
        _7506 = _6684;
        _7507 = _6685;
        _7508 = _6686;
        _7509 = _6687;
        _7510 = _6688;
        _7511 = _6689;
        _7512 = _6690;
        _7513 = _6691;
        _7514 = _6692;
        _7515 = _6693;
    }
    float2 _7603 = spvUnpackHalf2x16((_7505 & 4294901760u) | ((f32tof16(asfloat(_2780)) & 65535u)));
    float _7604 = _7603.x;
    float2 _7606 = spvUnpackHalf2x16((_7506 & 4294901760u) | ((f32tof16(asfloat(_2783)) & 65535u)));
    float _7607 = _7606.x;
    float2 _7609 = spvUnpackHalf2x16((_7504 & 4294901760u) | ((f32tof16(asfloat(_2777)) & 65535u)));
    float _7610 = _7609.x;
    float _7611 = mad(_7610, _7610, mad(_7607, _7607, mad(_7604, _7604, 0.0f)));
    float _7612 = rsqrt(_7611);
    uint _7978;
    uint _7979;
    uint _7980;
    uint _7981;
    uint _7982;
    uint _7983;
    uint _7984;
    if (_2720)
    {
        float _7616 = asfloat(_7508);
        float _7617 = asfloat(_7509);
        bool _7618 = _7616 > _7617;
        precise float _478 = _7617 * (-2.0f);
        precise float _479 = _478 + 1.0f;
        float _7621 = _7618 ? clamp(_479, 0.0f, 1.0f) : _7611;
        uint _7624 = asuint(_7621) | _7508;
        bool _7631 = !_7618;
        precise float _480 = _7616 * (-2.0f);
        precise float _481 = _480 + 1.0f;
        float _7633 = _7631 ? clamp(_481, 0.0f, 1.0f) : _7621;
        uint _7636 = asuint(_7633) | _7509;
        float _7641 = _7631 ? (((_7636 & 2147483647u) == 0u) ? asfloat(_7636) : min(_7633, _7617)) : (_7618 ? (((_7624 & 2147483647u) == 0u) ? asfloat(_7624) : min(_7621, _7616)) : asfloat(_7503));
        uint _7643 = (_4662 << 1u) + _4662;
        uint _7644 = _4666 + 48u;
        uint _7645 = _7644 + _4689;
        uint _7653 = heap_bab(_4693).Load(min(((_7645 < _4689) ? _7644 : _7645), 2147483584u));
        precise float _482 = _7641 + _7641;
        float _7655 = asfloat(_2864);
        precise float _483 = _7655 * _482;
        float _7659 = (_483);
        uint _7660 = (_7643 + (_7618 ? 2u : 0u)) * 76u;
        uint _7669 = tbl_13;
        bool _7671 = (_7669 >> 31u) != 0u;
        uint _7682 = _7671 ? (_7669 << 4u) : ld_1;
        uint _7683 = _7660 + _7682;
        uint _7686 = min((_7671 ? HEAP_VIEW_SLOT : _7669), NULL_SLOT);
        uint _7694 = heap_bab(_7686).Load(min(((_7683 < _7682) ? _7660 : _7683), 2147483584u));
        uint _7695 = _7660 + 36u;
        uint _7696 = _7695 + _7682;
        uint _7704 = heap_bab(_7686).Load(min(((_7696 < _7682) ? _7695 : _7696), 2147483584u));
        uint _7705 = _7660 + 44u;
        uint _7706 = _7705 + _7682;
        uint _7715 = _7660 + 52u;
        uint _7716 = _7715 + _7682;
        uint _7724 = heap_bab(_7686).Load(min(((_7716 < _7682) ? _7715 : _7716), 2147483584u));
        uint _7726 = (_2155 * 1580u) + 540u;
        uint _7735 = tbl_11;
        bool _7737 = (_7735 >> 31u) != 0u;
        uint _7751 = _7737 ? (_7735 << 4u) : ld_0;
        uint _7752 = _7726 + _7751;
        float _7759 = asfloat(heap_bab(min((_7737 ? HEAP_VIEW_SLOT : _7735), NULL_SLOT)).Load(min(((_7752 < _7751) ? _7726 : _7752), 2147483584u)));
        float2 _7767 = asfloat(uint2(_1520, ld_9));
        float _7768 = _7767.y;
        uint _7769 = asuint(_7768);
        float _484 = _7759 * _7659;
        float _7773 = (_484);
        bool _7774 = _7768 >= 0.0f;
        bool _7778 = 1u == (1u & (_7653 >> 16u));
        float _7782 = mad(spvUnpackHalf2x16(_7694 >> 16u).x, TEXCOORD_23.w, 0.0f);
        float _7788 = mad(spvUnpackHalf2x16(_7694).x, TEXCOORD_23.w, 0.0f);
        float _7793 = float((127u & _7704) & 255u);
        float _7799 = float((127u & _7724) & 255u);
        float _7802 = asfloat(_7778 ? _2863 : _2862);
        precise float _485 = _7788 * _7802;
        float _7806 = (_485);
        float _7810 = float((_7704 >> 8u) & 255u);
        float _7812 = asfloat(_7778 ? _2862 : _2863);
        precise float _486 = _7782 * _7812;
        float _7816 = (_486);
        precise float _487 = _7782 * _7802;
        float _7818 = (_487);
        precise float _488 = _7788 * _7812;
        float _7822 = (_488);
        precise float _489 = 0.0039215688593685626983642578125f * _7810;
        float _7826 = (_489);
        uint _7829 = min(min((_2148 >> 5u), TITLE_LIMIT), NULL_SLOT);
        float4 _7834 = heap_tex2darray(_7829).Sample(heap_sampler(_2203), float3(_7816, _7818, _7799));
        float _7844 = mad(0.0078740157186985015869140625f, float((heap_bab(_7686).Load(min(((_7706 < _7682) ? _7705 : _7706), 2147483584u)) >> 16u) & 255u), -1.0f);
        uint _7847 = min(min((_2135 >> 5u), TITLE_LIMIT), NULL_SLOT);
        float4 _7852 = heap_tex2darray(_7847).Sample(heap_sampler(_2203), float3(_7816, _7818, round(trunc(asfloat(_7774 ? _7769 : asuint(_7799))))));
        float4 _7856 = heap_tex2darray(_7829).Sample(heap_sampler(_2203), float3(_7822, _7806, _7793));
        float4 _7861 = heap_tex2darray(_7847).Sample(heap_sampler(_2203), float3(_7822, _7806, round(trunc(asfloat(_7774 ? _7769 : asuint(_7793))))));
        float _7872 = float((_7724 >> 8u) & 255u);
        float _7873 = mad(0.0078740157186985015869140625f, float((_7724 >> 24u) & 255u), -1.0f);
        float _7874 = mad(0.0078740157186985015869140625f, float((_7724 >> 16u) & 255u), -1.0f);
        precise float _490 = 0.0039215688593685626983642578125f * _7872;
        float _7876 = (_490);
        precise float _491 = (-0.501959979534149169921875f) + _7834.y;
        float _492 = (-0.501959979534149169921875f) + _7834.z;
        precise float _493 = _7873 * _491;
        float _494 = _7874 * _492;
        float _7885 = mad(_7852.x, 2.0f, -1.0f);
        float _7886 = mad(_7852.y, 2.0f, -1.0f);
        float _495 = (-0.501959979534149169921875f) + _7856.x;
        precise float _496 = _7885 * _7876;
        precise float _497 = _7886 * _7876;
        precise float _498 = (-0.501959979534149169921875f) + _7856.y;
        float _499 = (-0.501959979534149169921875f) + _7856.z;
        float _500 = _7659 * _495;
        float _7898 = (_500);
        float _7899 = mad(mad(_7861.x, 2.0f, -1.0f), _7826, (_496));
        float _7900 = mad(mad(_7861.y, 2.0f, -1.0f), _7826, (_497));
        float _7901 = mad(mad(0.0078740157186985015869140625f, float((_7704 >> 24u) & 255u), -1.0f), _498, (_493));
        float _7903 = mad(mad(0.0078740157186985015869140625f, float((_7704 >> 16u) & 255u), -1.0f), _499, (_494));
        precise float _501 = _7899 * _7641;
        uint _7908 = asuint((_501));
        precise float _502 = _7900 * _7641;
        uint _7912 = asuint((_502));
        precise float _503 = _7659 * _7901;
        float _7915 = (_503);
        float _504 = _7898 * _7844;
        float _505 = _7773 * _7903;
        precise float _506 = _7759 * _7915;
        float _7934 = asfloat(_7778 ? _7912 : _7908);
        precise float _507 = _7759 * _7934;
        float _7937 = (_507);
        float _7938 = asfloat(_7778 ? _7908 : _7912);
        precise float _508 = _7759 * _7938;
        float _7941 = (_508);
        uint _7961;
        if (1u == (1u & (_7653 >> 12u)))
        {
            uint _7947 = (_7643 * 76u) + 36u;
            uint _7948 = _7947 + _7682;
            _7961 = (1u == (1u & (heap_bab(_7686).Load(min(((_7948 < _7682) ? _7947 : _7948), 2147483584u)) >> 7u))) ? 4294967295u : 0u;
        }
        else
        {
            _7961 = 0u;
        }
        bool _7962 = 4294967295u == _7961;
        bool _7963 = _7962 ? _7618 : true;
        float _7964 = asfloat(_5545);
        precise float _509 = _7937 + _7964;
        float _7967 = asfloat(_5544);
        precise float _510 = _7941 + _7967;
        bool _7970 = _7962 && _7631;
        float _7971 = asfloat(_5546);
        precise float _511 = _7937 + _7971;
        float _7974 = asfloat(_5547);
        precise float _512 = _7941 + _7974;
        _7978 = asuint(_7963 ? _510 : _7967);
        _7979 = asuint(_7963 ? _509 : _7964);
        _7980 = asuint(_7970 ? _511 : _7971);
        _7981 = asuint(_7970 ? _512 : _7974);
        _7982 = asuint(mad(_7759, (_504), asfloat(_5548)));
        _7983 = asuint((_506));
        _7984 = asuint((_505));
    }
    else
    {
        _7978 = _5544;
        _7979 = _5545;
        _7980 = _5546;
        _7981 = _5547;
        _7982 = _5548;
        _7983 = 0u;
        _7984 = 0u;
    }
    float _7985 = asfloat(_7508);
    uint _8148;
    uint _8149;
    uint _8150;
    uint _8151;
    uint _8152;
    uint _8153;
    uint _8154;
    if ((0.0f < _7985) ? (!(_4612 == 0u)) : true)
    {
        _8148 = _7502;
        _8149 = 0u;
        _8150 = _7511;
        _8151 = _7512;
        _8152 = _7513;
        _8153 = _7514;
        _8154 = 0u;
    }
    else
    {
        precise float _513 = asfloat(_7983) + _2279;
        float _7996 = asfloat(_5549);
        precise float _514 = _7985 * _7996;
        uint _8003 = (2u + ((_4662 << 1u) + _4662)) * 76u;
        uint _8004 = _8003 + 20u;
        uint _8013 = tbl_13;
        bool _8015 = (_8013 >> 31u) != 0u;
        uint _8026 = _8015 ? (_8013 << 4u) : ld_1;
        uint _8027 = _8004 + _8026;
        uint _8030 = min((_8015 ? HEAP_VIEW_SLOT : _8013), NULL_SLOT);
        uint _8038 = heap_bab(_8030).Load(min(((_8027 < _8026) ? _8004 : _8027), 2147483584u));
        uint _8039 = _8003 + 24u;
        uint _8040 = _8039 + _8026;
        uint _8048 = heap_bab(_8030).Load(min(((_8040 < _8026) ? _8039 : _8040), 2147483584u));
        uint _8049 = _4666 + 56u;
        uint _8050 = _8049 + _4689;
        uint _8059 = _8003 + 16u;
        uint _8060 = _8059 + _8026;
        uint _8068 = heap_bab(_8030).Load(min(((_8060 < _8026) ? _8059 : _8060), 2147483584u));
        float _8075 = float(_8048 & 255u);
        float _8081 = float((_8068 >> 8u) & 255u);
        precise float _515 = 0.5f + float(_8038 & 255u);
        float _8084 = float((_8048 >> 16u) & 255u);
        float _516 = float((_8048 >> 8u) & 255u) - _8075;
        precise float _517 = 0.0039215688593685626983642578125f * _8081;
        precise float _518 = 0.00390625f * _515;
        float _8094 = float((heap_bab(_4693).Load(min(((_8050 < _4689) ? _8049 : _8050), 2147483584u)) >> 24u) & 255u);
        float _519 = float((_8048 >> 24u) & 255u) - _8084;
        float4 _8106 = heap_tex2darray(min(min((_2149 >> 5u), TITLE_LIMIT), NULL_SLOT)).SampleLevel(heap_sampler(min(64u, 2047u)), float3(clamp(_513, 0.0f, 1.0f), (_518), float((_8038 >> 8u) & 255u)), 0.0f);
        float _8111 = float(_8068 & 255u);
        float _8114 = float((_8068 >> 16u) & 255u);
        float _520 = 0.0039215688593685626983642578125f * _7985;
        float _8115 = (_520);
        precise float _521 = (-0.0392156876623630523681640625f) * _7985;
        float _8117 = (_521);
        precise float _522 = 0.0039215688593685626983642578125f * _8111;
        precise float _523 = 0.0039215688593685626983642578125f * _8114;
        precise float _524 = _8117 * _8094;
        _8148 = asuint(mad(_8115, mad(_516, _2290, _8075), asfloat(_7502)));
        _8149 = asuint((_524));
        _8150 = asuint(mad(mad(mad(-0.0039215688593685626983642578125f, _8114, _8106.z), _7996, (_523)), _7985, asfloat(_7511)));
        _8151 = asuint(mad(mad(mad(-0.0039215688593685626983642578125f, _8111, _8106.x), _7996, (_522)), _7985, asfloat(_7512)));
        _8152 = asuint(mad(mad(mad(-0.0039215688593685626983642578125f, _8081, _8106.y), _7996, (_517)), _7985, asfloat(_7513)));
        _8153 = asuint(mad(_8115, mad(_519, _2291, _8084), asfloat(_7514)));
        _8154 = asuint((_514));
    }
    float _8155 = asfloat(_7510);
    uint _8303;
    uint _8304;
    uint _8305;
    uint _8306;
    uint _8307;
    uint _8308;
    if ((0.0f < _8155) ? (!(_5553 == 0u)) : true)
    {
        _8303 = _8148;
        _8304 = _8149;
        _8305 = _8150;
        _8306 = _8151;
        _8307 = _8152;
        _8308 = _8153;
    }
    else
    {
        uint _8164 = _4666 + 56u;
        uint _8165 = _8164 + _4689;
        uint _8174 = _4666 + 76u;
        uint _8175 = _8174 + _4689;
        uint _8183 = heap_bab(_4693).Load(min(((_8175 < _4689) ? _8174 : _8175), 2147483584u));
        uint _8185 = (1u + ((_4662 << 1u) + _4662)) * 76u;
        uint _8186 = _8185 + 20u;
        uint _8195 = tbl_13;
        bool _8197 = (_8195 >> 31u) != 0u;
        uint _8208 = _8197 ? (_8195 << 4u) : ld_1;
        uint _8209 = _8186 + _8208;
        uint _8212 = min((_8197 ? HEAP_VIEW_SLOT : _8195), NULL_SLOT);
        uint _8220 = heap_bab(_8212).Load(min(((_8209 < _8208) ? _8186 : _8209), 2147483584u));
        uint _8221 = _8185 + 24u;
        uint _8222 = _8221 + _8208;
        uint _8230 = heap_bab(_8212).Load(min(((_8222 < _8208) ? _8221 : _8222), 2147483584u));
        float _525 = rcp(float((_8183 >> 8u) & 255u));
        float _8240 = mad(-0.0039215688593685626983642578125f, float(_8183 & 255u), asfloat(_5848));
        precise float _526 = 0.5f + float(_8220 & 255u);
        precise float _527 = (-0.0392156876623630523681640625f) * _8155;
        precise float _528 = 254.9999847412109375f * _525;
        float _8249 = (_528);
        precise float _529 = 0.00390625f * _526;
        precise float _530 = _8240 * _8249;
        float _531 = 0.0039215688593685626983642578125f * _8155;
        float _8260 = (_531);
        float4 _8271 = heap_tex2darray(min(min((_2149 >> 5u), TITLE_LIMIT), NULL_SLOT)).SampleLevel(heap_sampler(min(64u, 2047u)), float3(clamp((_530), 0.0f, 1.0f), (_529), float((_8220 >> 8u) & 255u)), 0.0f);
        float _8279 = float(_8230 & 255u);
        float _8285 = float((_8230 >> 16u) & 255u);
        float _532 = float((_8230 >> 8u) & 255u) - _8279;
        float _533 = float((_8230 >> 24u) & 255u) - _8285;
        _8303 = asuint(mad(_8260, mad(_532, _2290, _8279), asfloat(_8148)));
        _8304 = asuint(mad((_527), float((heap_bab(_4693).Load(min(((_8165 < _4689) ? _8164 : _8165), 2147483584u)) >> 24u) & 255u), asfloat(_8149)));
        _8305 = asuint(mad(_8271.z, _8155, asfloat(_8150)));
        _8306 = asuint(mad(_8271.x, _8155, asfloat(_8151)));
        _8307 = asuint(mad(_8271.y, _8155, asfloat(_8152)));
        _8308 = asuint(mad(_8260, mad(_533, _2291, _8285), asfloat(_8153)));
    }
    float _8309 = asfloat(_7509);
    uint _9942;
    uint _9943;
    uint _9944;
    uint _9945;
    uint _9946;
    uint _9947;
    uint _9948;
    uint _9949;
    uint _9950;
    uint _9951;
    uint _9952;
    uint _9953;
    uint _9954;
    uint _9955;
    uint _9956;
    uint _9957;
    uint _9958;
    uint _9959;
    uint _9960;
    uint _9961;
    uint _9962;
    uint _9963;
    uint _9964;
    uint _9965;
    uint _9966;
    uint _9967;
    uint _9968;
    uint _9969;
    uint _9970;
    uint _9971;
    uint _9972;
    if (0.0f < _8309)
    {
        uint _8314 = _4666 + 48u;
        uint _8315 = _8314 + _4689;
        uint _8323 = heap_bab(_4693).Load(min(((_8315 < _4689) ? _8314 : _8315), 2147483584u));
        uint _8324 = 134217728u & _8323;
        bool _8325 = 0u == _8324;
        uint _8326 = _2155 * 1580u;
        precise float _534 = asfloat(_7983) + _2280;
        uint _8413;
        uint _8414;
        if (_8325)
        {
            _8413 = asuint(_8325 ? _534 : asfloat(_8324));
            _8414 = _8325 ? _8326 : 0u;
        }
        else
        {
            uint _8335 = _8326 + 64u;
            uint _8344 = tbl_11;
            bool _8346 = (_8344 >> 31u) != 0u;
            uint _8349 = min((_8346 ? HEAP_VIEW_SLOT : _8344), NULL_SLOT);
            uint _8360 = _8346 ? (_8344 << 4u) : ld_0;
            uint _8361 = _8335 + _8360;
            uint _8369 = _8335 + 4u;
            uint _8370 = _8369 + _8360;
            float _8377 = asfloat(heap_bab(_8349).Load(min(((_8370 < _8360) ? _8369 : _8370), 2147483584u)));
            uint _8378 = _8335 + 8u;
            uint _8379 = _8378 + _8360;
            uint _8387 = _8326 + 56u;
            uint _8388 = _8387 + _8360;
            uint _8396 = _8387 + 4u;
            uint _8397 = _8396 + _8360;
            precise float _535 = _8377 * TEXCOORD_10.y;
            _8413 = asuint(mad(asfloat(heap_bab(_8349).Load(min(((_8388 < _8360) ? _8387 : _8388), 2147483584u))), mad(asfloat(heap_bab(_8349).Load(min(((_8379 < _8360) ? _8378 : _8379), 2147483584u))), TEXCOORD_10.z, mad(asfloat(heap_bab(_8349).Load(min(((_8361 < _8360) ? _8335 : _8361), 2147483584u))), TEXCOORD_10.x, (_535))), asfloat(heap_bab(_8349).Load(min(((_8397 < _8360) ? _8396 : _8397), 2147483584u)))));
            _8414 = _8326;
        }
        uint _8416 = (_4662 << 1u) + _4662;
        float _8417 = asfloat(_8413);
        float _8422 = clamp(((_8413 & 2147483647u) == 0u) ? _8417 : max(_8417, _8417), 0.0f, 1.0f);
        uint _8423 = 128u + _8414;
        uint _8424 = _8416 * 76u;
        uint _8425 = _8424 + 20u;
        uint _8434 = tbl_13;
        bool _8436 = (_8434 >> 31u) != 0u;
        uint _8447 = _8436 ? (_8434 << 4u) : ld_1;
        uint _8448 = _8425 + _8447;
        uint _8451 = min((_8436 ? HEAP_VIEW_SLOT : _8434), NULL_SLOT);
        uint _8459 = heap_bab(_8451).Load(min(((_8448 < _8447) ? _8425 : _8448), 2147483584u));
        uint _8460 = _8424 + 16u;
        uint _8461 = _8460 + _8447;
        uint _8469 = heap_bab(_8451).Load(min(((_8461 < _8447) ? _8460 : _8461), 2147483584u));
        precise float _536 = (-0.5f) + _8422;
        precise float _537 = 0.5f + float(_8459 & 255u);
        precise float _538 = 0.00390625f * _537;
        float _8479 = float((_8469 >> 8u) & 255u);
        float4 _8490 = heap_tex2darray(min(min((_2149 >> 5u), TITLE_LIMIT), NULL_SLOT)).SampleLevel(heap_sampler(min(64u, 2047u)), float3(_8422, (_538), float((_8459 >> 8u) & 255u)), 0.0f);
        uint _8494 = 100u + _8414;
        float _8496 = float(_8469 & 255u);
        float _8499 = float((_8469 >> 16u) & 255u);
        bool _8500 = IsHelperLane();
        uint _8501 = WaveReadFirstLane(_8423, _8500);
        bool _8502 = IsHelperLane();
        uint _8503 = _8502 ? _8423 : _8501;
        precise float _539 = 0.0039215688593685626983642578125f * _8479;
        float _8505 = (_539);
        uint _8506 = asuint(_8505);
        bool _8507 = IsHelperLane();
        uint _8508 = WaveReadFirstLane(_8494, _8507);
        uint _8509 = _8502 ? _8494 : _8508;
        precise float _540 = 1.0f - asfloat(_7507);
        precise float _541 = 0.0039215688593685626983642578125f * _8496;
        float _8512 = (_541);
        uint _8513 = asuint(_8512);
        precise float _542 = 0.0039215688593685626983642578125f * _8499;
        float _8515 = (_542);
        uint _8516 = asuint(_8515);
        uint _8525 = tbl_11;
        bool _8527 = (_8525 >> 31u) != 0u;
        uint _8530 = min((_8527 ? HEAP_VIEW_SLOT : _8525), NULL_SLOT);
        uint _8541 = _8527 ? (_8525 << 4u) : ld_0;
        uint _8542 = _8503 + _8541;
        uint _8550 = _8509 + _8541;
        float _8557 = asfloat(heap_bab(_8530).Load(min(((_8550 < _8541) ? _8509 : _8550), 2147483584u)));
        precise float _543 = _8309 * _540;
        float _8561 = (_543);
        float _8573 = log2(_8561);
        bool _8578 = 1u == (1u & (_8323 >> 28u));
        precise float _544 = _8422 * (-2.0f);
        precise float _545 = _544 + 1.0f;
        float _8579 = clamp(_545, 0.0f, 1.0f);
        float _8580 = asfloat((((0.0f < _8515) || (0.0f > _8515)) ? true : (((0.0f < _8505) || (0.0f > _8505)) ? true : ((0.0f < _8512) || (0.0f > _8512)))) ? 0u : 1065353216u);
        float _8586 = clamp(mad(abs(_536), -2.0f, 1.0f), 0.0f, 1.0f);
        precise float _546 = _8557 * _8573;
        float _8591 = exp2((_546));
        precise float _547 = _536 + _536;
        float _8593 = clamp(_547, 0.0f, 1.0f);
        uint _8614;
        if (asfloat(heap_bab(_8530).Load(min(((_8542 < _8541) ? _8503 : _8542), 2147483584u))) < _8591)
        {
            uint _8598 = 156u + _8414;
            bool _8599 = IsHelperLane();
            uint _8600 = WaveReadFirstLane(_8598, _8599);
            bool _8601 = IsHelperLane();
            uint _8602 = _8601 ? _8598 : _8600;
            uint _8603 = _8602 + _8541;
            _8614 = (heap_bab(_8530).Load(min(((_8603 < _8541) ? _8602 : _8603), 2147483584u)) == 0u) ? asuint(_8591) : 1065353216u;
        }
        else
        {
            _8614 = 0u;
        }
        uint _8615 = _8424 + 72u;
        uint _8616 = _8615 + _8447;
        uint _8624 = heap_bab(_8451).Load(min(((_8616 < _8447) ? _8615 : _8616), 2147483584u));
        float _8626 = asfloat(_8614);
        precise float _548 = 0.0039215688593685626983642578125f * _8626;
        float _8628 = (_548);
        float _8632 = float((_8624 >> 24u) & 255u);
        precise float _549 = _8628 * _8632;
        float _8636 = (_549);
        bool _8637 = 1u == (1u & (_8323 >> 8u));
        float _8638 = asfloat(_7498);
        float _8640 = _8637 ? mad(_8636, _8512, _8638) : _8638;
        float _8641 = asfloat(_7497);
        float _8643 = _8637 ? mad(_8636, _8505, _8641) : _8641;
        float _8644 = asfloat(_7499);
        float _8646 = _8637 ? mad(_8636, _8515, _8644) : _8644;
        bool _8649 = 1u == (1u & (_8323 >> 30u));
        float _8651 = _8649 ? mad(_8636, _2279, _8640) : _8640;
        float _8654 = _8649 ? mad(_8636, _2280, _8643) : _8643;
        float _8657 = _8649 ? mad(_8636, _2281, _8646) : _8646;
        uint _8659 = 805306368u & _8323;
        uint _8762;
        uint _8763;
        uint _8764;
        uint _8765;
        uint _8766;
        uint _8767;
        uint _8768;
        if (0u != _8659)
        {
            uint _8664 = _8424 + 4u;
            uint _8665 = _8664 + _8447;
            uint _8673 = heap_bab(_8451).Load(min(((_8665 < _8447) ? _8664 : _8665), 2147483584u));
            uint _8677 = ((1u + _8416) * 76u) + 4u;
            uint _8678 = _8677 + _8447;
            uint _8686 = heap_bab(_8451).Load(min(((_8678 < _8447) ? _8677 : _8678), 2147483584u));
            uint _8688 = ((2u + _8416) * 76u) + 4u;
            uint _8689 = _8688 + _8447;
            uint _8697 = heap_bab(_8451).Load(min(((_8689 < _8447) ? _8688 : _8689), 2147483584u));
            float _8699 = float(_8673 & 255u);
            float _8702 = float((_8673 >> 8u) & 255u);
            float _8705 = float((_8673 >> 16u) & 255u);
            precise float _550 = _8699 * _8579;
            precise float _551 = _8702 * _8579;
            precise float _552 = _8705 * _8579;
            float _8735 = mad(float(_8697 & 255u), _8593, mad(float(_8686 & 255u), _8586, (_550)));
            float _8737 = mad(float((_8697 >> 8u) & 255u), _8593, mad(float((_8686 >> 8u) & 255u), _8586, (_551)));
            float _8738 = mad(float((_8697 >> 16u) & 255u), _8593, mad(float((_8686 >> 16u) & 255u), _8586, (_552)));
            precise float _553 = 0.0039215688593685626983642578125f * _8735;
            float _8740 = (_553);
            uint _8741 = asuint(_8740);
            precise float _554 = 0.0039215688593685626983642578125f * _8737;
            float _8744 = (_554);
            precise float _555 = 0.0039215688593685626983642578125f * _8738;
            float _8747 = (_555);
            bool _8752 = 1u == (1u & (_8323 >> 29u));
            _8762 = asuint(_8752 ? mad(_8744, _8636, _8654) : _8654);
            _8763 = asuint(_8752 ? mad(_8740, _8636, _8651) : _8651);
            _8764 = asuint(_8752 ? mad(_8747, _8636, _8657) : _8657);
            _8765 = _8741;
            _8766 = _8578 ? asuint(_8744) : _8506;
            _8767 = _8578 ? _8741 : _8513;
            _8768 = _8578 ? asuint(_8747) : _8516;
        }
        else
        {
            _8762 = asuint(_8654);
            _8763 = asuint(_8651);
            _8764 = asuint(_8657);
            _8765 = _8659;
            _8766 = _8506;
            _8767 = _8513;
            _8768 = _8516;
        }
        float _8769 = asfloat(_8767);
        precise float _556 = _8490.x - _8769;
        float _8770 = asfloat(_8766);
        precise float _557 = _8490.y - _8770;
        float _8771 = asfloat(_8768);
        precise float _558 = _8490.z - _8771;
        float _8772 = mad(_556, _8580, _8769);
        float _8773 = mad(_557, _8580, _8770);
        float _8774 = mad(_558, _8580, _8771);
        precise float _559 = _2279 - _8772;
        precise float _560 = _2280 - _8773;
        precise float _561 = _2281 - _8774;
        float _8775 = mad(_4660, _559, _8772);
        float _8777 = mad(_4660, _560, _8773);
        float _8779 = mad(_4660, _561, _8774);
        uint _8781 = 16u & _8323;
        uint _9100;
        uint _9101;
        uint _9102;
        uint _9103;
        if (0u == _8781)
        {
            uint _8786 = 104u + _8414;
            bool _8787 = IsHelperLane();
            uint _8788 = WaveReadFirstLane(_8786, _8787);
            bool _8789 = IsHelperLane();
            uint _8790 = _8789 ? _8786 : _8788;
            uint _8791 = 132u + _8414;
            uint _8792 = _8790 + _8541;
            float _8799 = asfloat(heap_bab(_8530).Load(min(((_8792 < _8541) ? _8790 : _8792), 2147483584u)));
            bool _8800 = IsHelperLane();
            uint _8801 = WaveReadFirstLane(_8791, _8800);
            uint _8802 = _8789 ? _8791 : _8801;
            uint _8803 = _8802 + _8541;
            precise float _562 = _8799 * _8573;
            float _8814 = exp2((_562));
            uint _8836;
            if (asfloat(heap_bab(_8530).Load(min(((_8803 < _8541) ? _8802 : _8803), 2147483584u))) < _8814)
            {
                uint _8820 = 160u + _8414;
                bool _8821 = IsHelperLane();
                uint _8822 = WaveReadFirstLane(_8820, _8821);
                bool _8823 = IsHelperLane();
                uint _8824 = _8823 ? _8820 : _8822;
                uint _8825 = _8824 + _8541;
                _8836 = (heap_bab(_8530).Load(min(((_8825 < _8541) ? _8824 : _8825), 2147483584u)) == 0u) ? asuint(_8814) : 1065353216u;
            }
            else
            {
                _8836 = 0u;
            }
            uint _8837 = 1024u & _8323;
            bool _8838 = 0u == _8837;
            uint _9017;
            uint _9018;
            uint _9019;
            uint _9020;
            if (_8578)
            {
                uint _8887;
                uint _8888;
                uint _8889;
                uint _8890;
                if (_8838)
                {
                    _8887 = 0u;
                    _8888 = 0u;
                    _8889 = 0u;
                    _8890 = 0u;
                }
                else
                {
                    uint _8845 = _8424 + 32u;
                    uint _8846 = _8845 + _8447;
                    uint _8854 = heap_bab(_8451).Load(min(((_8846 < _8447) ? _8845 : _8846), 2147483584u));
                    float _8856 = float(_8854 & 255u);
                    float _8859 = float((_8854 >> 8u) & 255u);
                    float _8862 = float((_8854 >> 16u) & 255u);
                    float _563 = 0.0039215688593685626983642578125f * _8856;
                    float _8864 = (_563);
                    float _564 = 0.0039215688593685626983642578125f * _8859;
                    float _8867 = (_564);
                    float _565 = 0.0039215688593685626983642578125f * _8862;
                    float _8870 = (_565);
                    bool _8882 = ((0.0f < _8870) || (0.0f > _8870)) ? true : (((0.0f < _8867) || (0.0f > _8867)) ? true : ((0.0f < _8864) || (0.0f > _8864)));
                    _8887 = _8882 ? asuint(_8870) : 0u;
                    _8888 = _8882 ? asuint(_8867) : 0u;
                    _8889 = _8882 ? asuint(_8864) : 0u;
                    _8890 = _8882 ? 1065353216u : 0u;
                }
                float _8893 = asfloat(_8889);
                float _566 = _8893 * _8579;
                float _8898 = asfloat(_8888);
                float _567 = _8898 * _8579;
                float _8902 = asfloat(_8887);
                float _568 = _8902 * _8579;
                uint _8907 = ((1u + _8416) * 76u) + 32u;
                uint _8908 = _8907 + _8447;
                uint _8916 = heap_bab(_8451).Load(min(((_8908 < _8447) ? _8907 : _8908), 2147483584u));
                uint _8918 = ((2u + _8416) * 76u) + 32u;
                uint _8919 = _8918 + _8447;
                uint _8927 = heap_bab(_8451).Load(min(((_8919 < _8447) ? _8918 : _8919), 2147483584u));
                float _8929 = float(_8916 & 255u);
                float _8932 = float((_8916 >> 8u) & 255u);
                float _8935 = float((_8916 >> 16u) & 255u);
                float _8937 = float(_8927 & 255u);
                float _8940 = float((_8927 >> 8u) & 255u);
                float _569 = 0.0039215688593685626983642578125f * _8929;
                float _8942 = (_569);
                float _570 = 0.0039215688593685626983642578125f * _8932;
                float _8945 = (_570);
                float _8949 = float((_8927 >> 16u) & 255u);
                float _571 = 0.0039215688593685626983642578125f * _8935;
                float _8951 = (_571);
                float _572 = 0.0039215688593685626983642578125f * _8937;
                float _8954 = (_572);
                float _573 = 0.0039215688593685626983642578125f * _8940;
                float _8957 = (_573);
                float _574 = 0.0039215688593685626983642578125f * _8949;
                float _8966 = (_574);
                float _8980 = asfloat(_8890);
                float _575 = _8980 * _8579;
                bool _8985 = ((0.0f < _8951) || (0.0f > _8951)) ? true : (((0.0f < _8945) || (0.0f > _8945)) ? true : ((0.0f < _8942) || (0.0f > _8942)));
                bool _8995 = ((0.0f < _8966) || (0.0f > _8966)) ? true : (((0.0f < _8957) || (0.0f > _8957)) ? true : ((0.0f < _8954) || (0.0f > _8954)));
                _9017 = asuint(mad(asfloat(_8995 ? asuint(_8966) : 0u), _8593, mad(asfloat(_8985 ? asuint(_8951) : 0u), _8586, (_568))));
                _9018 = asuint(mad(asfloat(_8995 ? asuint(_8957) : 0u), _8593, mad(asfloat(_8985 ? asuint(_8945) : 0u), _8586, (_567))));
                _9019 = asuint(mad(asfloat(_8995 ? asuint(_8954) : 0u), _8593, mad(asfloat(_8985 ? asuint(_8942) : 0u), _8586, (_566))));
                _9020 = asuint(mad(asfloat(_8995 ? 1065353216u : 0u), _8593, mad(asfloat(_8985 ? 1065353216u : 0u), _8586, (_575))));
            }
            else
            {
                _9017 = _8837;
                _9018 = 0u;
                _9019 = 0u;
                _9020 = _8765;
            }
            uint _9073;
            uint _9074;
            uint _9075;
            uint _9076;
            if (_8578)
            {
                _9073 = _9017;
                _9074 = _9018;
                _9075 = _9019;
                _9076 = _9020;
            }
            else
            {
                uint _9069;
                uint _9070;
                uint _9071;
                uint _9072;
                if (_8838)
                {
                    _9069 = 0u;
                    _9070 = 0u;
                    _9071 = 0u;
                    _9072 = 0u;
                }
                else
                {
                    uint _9027 = _8424 + 32u;
                    uint _9028 = _9027 + _8447;
                    uint _9036 = heap_bab(_8451).Load(min(((_9028 < _8447) ? _9027 : _9028), 2147483584u));
                    float _9038 = float(_9036 & 255u);
                    float _9041 = float((_9036 >> 8u) & 255u);
                    float _9044 = float((_9036 >> 16u) & 255u);
                    float _576 = 0.0039215688593685626983642578125f * _9038;
                    float _9046 = (_576);
                    float _577 = 0.0039215688593685626983642578125f * _9041;
                    float _9049 = (_577);
                    float _578 = 0.0039215688593685626983642578125f * _9044;
                    float _9052 = (_578);
                    bool _9064 = ((0.0f < _9052) || (0.0f > _9052)) ? true : (((0.0f < _9049) || (0.0f > _9049)) ? true : ((0.0f < _9046) || (0.0f > _9046)));
                    _9069 = _9064 ? asuint(_9052) : 0u;
                    _9070 = _9064 ? asuint(_9049) : 0u;
                    _9071 = _9064 ? asuint(_9046) : 0u;
                    _9072 = _9064 ? 1065353216u : 0u;
                }
                _9073 = _9069;
                _9074 = _9070;
                _9075 = _9071;
                _9076 = _9072;
            }
            float _9077 = asfloat(_9075);
            float _9078 = asfloat(_8836);
            float _579 = _9077 * _9078;
            float _9084 = asfloat(_9074);
            float _580 = _9084 * _9078;
            float _9089 = asfloat(_9073);
            float _581 = _9089 * _9078;
            float _9094 = asfloat(_9076);
            float _582 = _9094 * _9078;
            _9100 = asuint((_582));
            _9101 = asuint((_581));
            _9102 = asuint((_580));
            _9103 = asuint((_579));
        }
        else
        {
            _9100 = 0u;
            _9101 = 0u;
            _9102 = 0u;
            _9103 = 0u;
        }
        uint _9104 = _8424 + 64u;
        uint _9105 = _9104 + _8447;
        uint _9113 = heap_bab(_8451).Load(min(((_9105 < _8447) ? _9104 : _9105), 2147483584u));
        float _9115 = float(_9113 & 255u);
        float _9119 = float((_9113 >> 8u) & 255u);
        float _9123 = float((_9113 >> 16u) & 255u);
        uint _9187;
        uint _9188;
        uint _9189;
        if (_8578)
        {
            precise float _583 = _9123 * _8579;
            precise float _584 = _9119 * _8579;
            precise float _585 = _9115 * _8579;
            uint _9141 = ((1u + _8416) * 76u) + 64u;
            uint _9142 = _9141 + _8447;
            uint _9150 = heap_bab(_8451).Load(min(((_9142 < _8447) ? _9141 : _9142), 2147483584u));
            uint _9152 = ((2u + _8416) * 76u) + 64u;
            uint _9153 = _9152 + _8447;
            uint _9161 = heap_bab(_8451).Load(min(((_9153 < _8447) ? _9152 : _9153), 2147483584u));
            _9187 = asuint(mad(float(_9161 & 255u), _8593, mad(float(_9150 & 255u), _8586, (_585))));
            _9188 = asuint(mad(float((_9161 >> 8u) & 255u), _8593, mad(float((_9150 >> 8u) & 255u), _8586, (_584))));
            _9189 = asuint(mad(float((_9161 >> 16u) & 255u), _8593, mad(float((_9150 >> 16u) & 255u), _8586, (_583))));
        }
        else
        {
            _9187 = asuint(_9115);
            _9188 = asuint(_9119);
            _9189 = asuint(_9123);
        }
        uint _9190 = 108u + _8414;
        precise float _586 = 0.0039215688593685626983642578125f * asfloat(_9187);
        precise float _587 = 0.0039215688593685626983642578125f * asfloat(_9189);
        precise float _588 = 0.0039215688593685626983642578125f * asfloat(_9188);
        bool _9197 = IsHelperLane();
        uint _9198 = WaveReadFirstLane(_9190, _9197);
        bool _9199 = IsHelperLane();
        uint _9200 = _9199 ? _9190 : _9198;
        uint _9201 = 136u + _8414;
        uint _9202 = _9200 + _8541;
        float _9209 = asfloat(heap_bab(_8530).Load(min(((_9202 < _8541) ? _9200 : _9202), 2147483584u)));
        uint _9210 = _9200 + 4u;
        uint _9211 = _9210 + _8541;
        float _9218 = asfloat(heap_bab(_8530).Load(min(((_9211 < _8541) ? _9210 : _9211), 2147483584u)));
        uint _9219 = _9200 + 8u;
        uint _9220 = _9219 + _8541;
        float _9227 = asfloat(heap_bab(_8530).Load(min(((_9220 < _8541) ? _9219 : _9220), 2147483584u)));
        uint _9228 = _9200 + 12u;
        uint _9229 = _9228 + _8541;
        float _9236 = asfloat(heap_bab(_8530).Load(min(((_9229 < _8541) ? _9228 : _9229), 2147483584u)));
        bool _9237 = IsHelperLane();
        uint _9238 = WaveReadFirstLane(_9201, _9237);
        uint _9239 = _9199 ? _9201 : _9238;
        uint _9240 = _9239 + _8541;
        uint _9248 = _9239 + 4u;
        uint _9249 = _9248 + _8541;
        uint _9257 = _9239 + 8u;
        uint _9258 = _9257 + _8541;
        uint _9266 = _9239 + 12u;
        uint _9267 = _9266 + _8541;
        precise float _589 = _9209 * _8573;
        float _9278 = exp2((_589));
        uint _9300;
        if (asfloat(heap_bab(_8530).Load(min(((_9240 < _8541) ? _9239 : _9240), 2147483584u))) < _9278)
        {
            uint _9284 = 164u + _8414;
            bool _9285 = IsHelperLane();
            uint _9286 = WaveReadFirstLane(_9284, _9285);
            bool _9287 = IsHelperLane();
            uint _9288 = _9287 ? _9284 : _9286;
            uint _9289 = _9288 + _8541;
            _9300 = (heap_bab(_8530).Load(min(((_9289 < _8541) ? _9288 : _9289), 2147483584u)) == 0u) ? asuint(_9278) : 1065353216u;
        }
        else
        {
            _9300 = 0u;
        }
        float _9303 = float((_9113 >> 24u) & 255u);
        uint _9345;
        if (_8578)
        {
            precise float _590 = _9303 * _8579;
            uint _9315 = ((1u + _8416) * 76u) + 64u;
            uint _9316 = _9315 + _8447;
            uint _9326 = ((2u + _8416) * 76u) + 64u;
            uint _9327 = _9326 + _8447;
            _9345 = asuint(mad(float((heap_bab(_8451).Load(min(((_9327 < _8447) ? _9326 : _9327), 2147483584u)) >> 24u) & 255u), _8593, mad(float((heap_bab(_8451).Load(min(((_9316 < _8447) ? _9315 : _9316), 2147483584u)) >> 24u) & 255u), _8586, (_590))));
        }
        else
        {
            _9345 = asuint(_9303);
        }
        precise float _591 = _9218 * _8573;
        precise float _592 = 0.0039215688593685626983642578125f * asfloat(_9345);
        float _9350 = exp2((_591));
        float _9352 = asfloat(_9300);
        precise float _593 = _592 * _9352;
        float _9356 = (_593);
        uint _9378;
        if (asfloat(heap_bab(_8530).Load(min(((_9249 < _8541) ? _9248 : _9249), 2147483584u))) < _9350)
        {
            uint _9362 = 168u + _8414;
            bool _9363 = IsHelperLane();
            uint _9364 = WaveReadFirstLane(_9362, _9363);
            bool _9365 = IsHelperLane();
            uint _9366 = _9365 ? _9362 : _9364;
            uint _9367 = _9366 + _8541;
            _9378 = (heap_bab(_8530).Load(min(((_9367 < _8541) ? _9366 : _9367), 2147483584u)) == 0u) ? asuint(_9350) : 1065353216u;
        }
        else
        {
            _9378 = 0u;
        }
        uint _9379 = _8424 + 68u;
        uint _9380 = _9379 + _8447;
        uint _9388 = heap_bab(_8451).Load(min(((_9380 < _8447) ? _9379 : _9380), 2147483584u));
        float _9391 = float((_9388 >> 16u) & 255u);
        uint _9433;
        if (_8578)
        {
            precise float _594 = _9391 * _8579;
            uint _9403 = ((1u + _8416) * 76u) + 68u;
            uint _9404 = _9403 + _8447;
            uint _9414 = ((2u + _8416) * 76u) + 68u;
            uint _9415 = _9414 + _8447;
            _9433 = asuint(mad(float((heap_bab(_8451).Load(min(((_9415 < _8447) ? _9414 : _9415), 2147483584u)) >> 16u) & 255u), _8593, mad(float((heap_bab(_8451).Load(min(((_9404 < _8447) ? _9403 : _9404), 2147483584u)) >> 16u) & 255u), _8586, (_594))));
        }
        else
        {
            _9433 = asuint(_9391);
        }
        uint _9434 = _8424 + 24u;
        uint _9435 = _9434 + _8447;
        uint _9443 = heap_bab(_8451).Load(min(((_9435 < _8447) ? _9434 : _9435), 2147483584u));
        uint _9444 = _8424 + 60u;
        uint _9445 = _9444 + _8447;
        uint _9453 = heap_bab(_8451).Load(min(((_9445 < _8447) ? _9444 : _9445), 2147483584u));
        precise float _595 = 0.0039215688593685626983642578125f * asfloat(_9433);
        float _9461 = float((_9443 >> 16u) & 255u);
        float _9464 = float((_9443 >> 24u) & 255u);
        float _596 = 0.0039215688593685626983642578125f * _9461;
        float _9467 = (_596);
        float _597 = 0.0039215688593685626983642578125f * _9464;
        float _9470 = (_597);
        bool _9472 = 0u == (16777216u & _9453);
        float _9474 = float(_9443 & 255u);
        float _9478 = float((_9443 >> 8u) & 255u);
        uint _9634;
        uint _9635;
        uint _9636;
        uint _9637;
        uint _9638;
        if (_8578)
        {
            bool _9483 = !_9472;
            float _9487 = _9483 ? float((_9453 >> 16u) & 255u) : _9467;
            float _598 = 0.0039215688593685626983642578125f * _9487;
            float _9491 = _9483 ? ((_598)) : _9470;
            float _599 = _9474 * _8579;
            float _600 = _9478 * _8579;
            float _9502 = asfloat(_9483 ? asuint(_9491) : asuint(_9487));
            float _601 = _9502 * _8579;
            uint _9506 = (1u + _8416) * 76u;
            uint _9507 = _9506 + 24u;
            uint _9508 = _9507 + _8447;
            uint _9516 = heap_bab(_8451).Load(min(((_9508 < _8447) ? _9507 : _9508), 2147483584u));
            uint _9517 = _9506 + 60u;
            uint _9518 = _9517 + _8447;
            float _9525 = asfloat(heap_bab(_8451).Load(min(((_9518 < _8447) ? _9517 : _9518), 2147483584u)));
            uint _9526 = asuint(_9525);
            float _602 = _9491 * _8579;
            float _9532 = float((_9516 >> 16u) & 255u);
            float _9535 = float((_9516 >> 24u) & 255u);
            float _9537 = float(_9516 & 255u);
            float _9542 = float((_9516 >> 8u) & 255u);
            float _603 = 0.0039215688593685626983642578125f * _9532;
            float _604 = 0.0039215688593685626983642578125f * _9535;
            bool _9548 = 1u == (1u & (_9526 >> 24u));
            float _9552 = _9548 ? float((_9526 >> 16u) & 255u) : _9525;
            float _605 = 0.0039215688593685626983642578125f * _9552;
            float _9555 = _9548 ? ((_605)) : ((_604));
            float _606 = _9537 * _8586;
            float _9562 = (_606);
            float _607 = _9542 * _8586;
            uint _9569 = (2u + _8416) * 76u;
            uint _9570 = _9569 + 24u;
            uint _9571 = _9570 + _8447;
            uint _9579 = heap_bab(_8451).Load(min(((_9571 < _8447) ? _9570 : _9571), 2147483584u));
            uint _9580 = _9569 + 60u;
            uint _9581 = _9580 + _8447;
            float _9588 = asfloat(heap_bab(_8451).Load(min(((_9581 < _8447) ? _9580 : _9581), 2147483584u)));
            uint _9589 = asuint(_9588);
            float _9593 = float((_9579 >> 16u) & 255u);
            float _9596 = float((_9579 >> 24u) & 255u);
            float _608 = 0.0039215688593685626983642578125f * _9593;
            float _609 = 0.0039215688593685626983642578125f * _9596;
            bool _9609 = 1u == (1u & (_9589 >> 24u));
            float _9613 = _9609 ? float((_9589 >> 16u) & 255u) : _9588;
            float _610 = 0.0039215688593685626983642578125f * _9613;
            float _9616 = _9609 ? ((_610)) : ((_609));
            float _611 = _9562 + ((_599));
            float _612 = ((_607)) + ((_600));
            float _9620 = mad(asfloat(_9609 ? asuint(_9616) : asuint((_608))), _8593, mad(asfloat(_9548 ? asuint(_9555) : asuint((_603))), _8586, (_601)));
            float _9622 = mad(float(_9579 & 255u), _8593, _611);
            float _613 = mad(_9616, _8593, mad(_9555, _8586, (_602))) - _9620;
            float _614 = mad(float((_9579 >> 8u) & 255u), _8593, _612) - _9622;
            float _615 = 0.0039215688593685626983642578125f * _9622;
            float _616 = 0.0039215688593685626983642578125f * _614;
            float _9630 = (_616);
            _9634 = asuint(mad(_613, _2291, _9620));
            _9635 = asuint(_613);
            _9636 = asuint(mad(_9630, _2290, (_615)));
            _9637 = asuint(_9630);
            _9638 = asuint(_9562);
        }
        else
        {
            _9634 = asuint(_9467);
            _9635 = asuint(_9470);
            _9636 = asuint(_9474);
            _9637 = asuint(_9478);
            _9638 = _9453;
        }
        uint _9664;
        uint _9665;
        if (_8578)
        {
            _9664 = _9634;
            _9665 = _9636;
        }
        else
        {
            bool _9642 = !_9472;
            float _9647 = _9642 ? float((_9638 >> 16u) & 255u) : asfloat(_9634);
            float _617 = 0.0039215688593685626983642578125f * _9647;
            float _9652 = _9642 ? ((_617)) : asfloat(_9635);
            float _9656 = asfloat(_9636);
            float _618 = asfloat(_9637) - _9656;
            float _9657 = mad(_618, _2290, _9656);
            float _9658 = asfloat(_9642 ? asuint(_9652) : asuint(_9647));
            float _619 = _9652 - _9658;
            float _620 = 0.0039215688593685626983642578125f * _9657;
            _9664 = asuint(mad(_619, _2291, _9658));
            _9665 = asuint((_620));
        }
        float _621 = _8309 * asfloat(_9665);
        float _622 = _621 + asfloat(_8303);
        float _9674 = float(_9453 & 255u);
        float _9677 = float((_9453 >> 8u) & 255u);
        precise float _623 = 0.0039215688593685626983642578125f * _9674;
        float _9679 = (_623);
        precise float _624 = 0.0039215688593685626983642578125f * _9677;
        float _9682 = (_624);
        uint _9741;
        uint _9742;
        if (_8578)
        {
            precise float _625 = _9679 * _8579;
            precise float _626 = _9682 * _8579;
            uint _9697 = ((1u + _8416) * 76u) + 60u;
            uint _9698 = _9697 + _8447;
            uint _9706 = heap_bab(_8451).Load(min(((_9698 < _8447) ? _9697 : _9698), 2147483584u));
            uint _9708 = ((2u + _8416) * 76u) + 60u;
            uint _9709 = _9708 + _8447;
            uint _9717 = heap_bab(_8451).Load(min(((_9709 < _8447) ? _9708 : _9709), 2147483584u));
            float _9719 = float(_9706 & 255u);
            float _9722 = float((_9706 >> 8u) & 255u);
            precise float _627 = _9722 * _8586;
            precise float _628 = _9719 * _8586;
            _9741 = asuint(mad(0.0039215688593685626983642578125f, mad(float((_9717 >> 8u) & 255u), _8593, (_627)), (_626)));
            _9742 = asuint(mad(0.0039215688593685626983642578125f, mad(float(_9717 & 255u), _8593, (_628)), (_625)));
        }
        else
        {
            _9741 = asuint(_9682);
            _9742 = asuint(_9679);
        }
        precise float _629 = _9227 * _8573;
        float _9750 = asfloat(_9741);
        precise float _630 = _9750 * _8309;
        float _9755 = exp2((_629));
        uint _9779;
        if (asfloat(heap_bab(_8530).Load(min(((_9258 < _8541) ? _9257 : _9258), 2147483584u))) < _9755)
        {
            uint _9763 = 172u + _8414;
            bool _9764 = IsHelperLane();
            uint _9765 = WaveReadFirstLane(_9763, _9764);
            bool _9766 = IsHelperLane();
            uint _9767 = _9766 ? _9763 : _9765;
            uint _9768 = _9767 + _8541;
            _9779 = (heap_bab(_8530).Load(min(((_9768 < _8541) ? _9767 : _9768), 2147483584u)) == 0u) ? asuint(_9755) : 1065353216u;
        }
        else
        {
            _9779 = 0u;
        }
        float _9780 = asfloat(_9779);
        precise float _631 = 0.0039215688593685626983642578125f * _9780;
        float _9782 = (_631);
        float _9784 = float(_8624 & 255u);
        precise float _632 = _9782 * _9784;
        float _9788 = (_632);
        uint _9859;
        uint _9860;
        uint _9861;
        uint _9862;
        uint _9863;
        uint _9864;
        uint _9865;
        uint _9866;
        if (0.00999999977648258209228515625f < _9788)
        {
            uint _9793 = _8424 + 32u;
            uint _9794 = _9793 + _8447;
            uint _9802 = heap_bab(_8451).Load(min(((_9794 < _8447) ? _9793 : _9794), 2147483584u));
            float _9803 = sqrt(_8775);
            float _9807 = float((_8624 >> 8u) & 255u);
            float _9811 = sqrt(_8777);
            precise float _633 = 0.0039215688593685626983642578125f * _9807;
            float _9814 = (_633);
            float _9815 = sqrt(_8779);
            precise float _634 = _9814 * _8775;
            precise float _635 = _9814 * _8777;
            precise float _636 = _9814 * _8779;
            float _637 = (-0.0f) - _9811;
            float _638 = (-0.0f) - _9803;
            float _639 = (-0.0f) - _9815;
            float _9842 = asfloat((0u != _8781) ? 1065353216u : 0u);
            float _9843 = mad(_9842, mad(0.0039215688593685626983642578125f, float((_9802 >> 8u) & 255u), _637), _9811);
            float _9844 = mad(_9842, mad(0.0039215688593685626983642578125f, float(_9802 & 255u), _638), _9803);
            float _9845 = mad(_9842, mad(0.0039215688593685626983642578125f, float((_9802 >> 16u) & 255u), _639), _9815);
            float _640 = _9844 * _9788;
            float _641 = _9843 * _9788;
            float _642 = _9845 * _9788;
            _9859 = asuint((_642));
            _9860 = asuint((_641));
            _9861 = asuint((_640));
            _9862 = asuint(mad(0.007843137718737125396728515625f, float((_8624 >> 16u) & 255u), -1.0f));
            _9863 = 8u;
            _9864 = asuint((_635));
            _9865 = asuint((_634));
            _9866 = asuint((_636));
        }
        else
        {
            _9859 = 0u;
            _9860 = 0u;
            _9861 = 0u;
            _9862 = _2023;
            _9863 = 0u;
            _9864 = asuint(_8777);
            _9865 = asuint(_8775);
            _9866 = asuint(_8779);
        }
        float _9867 = log2(_8309);
        precise float _643 = _9236 * _9867;
        float _9872 = exp2((_643));
        uint _9894;
        if (asfloat(heap_bab(_8530).Load(min(((_9267 < _8541) ? _9266 : _9267), 2147483584u))) < _9872)
        {
            uint _9878 = 176u + _8414;
            bool _9879 = IsHelperLane();
            uint _9880 = WaveReadFirstLane(_9878, _9879);
            bool _9881 = IsHelperLane();
            uint _9882 = _9881 ? _9878 : _9880;
            uint _9883 = _9882 + _8541;
            _9894 = (heap_bab(_8530).Load(min(((_9883 < _8541) ? _9882 : _9883), 2147483584u)) == 0u) ? asuint(_9872) : 1065353216u;
        }
        else
        {
            _9894 = 0u;
        }
        float _9895 = asfloat(_9894);
        precise float _644 = 0.01176470704376697540283203125f * _9895;
        float _9897 = (_644);
        uint _9899 = _9388 >> 24u;
        float _9904 = float((_9388 >> 8u) & 255u);
        precise float _645 = _9897 * _9904;
        uint _9922;
        uint _9923;
        if (1u == (1u & (_8323 >> 13u)))
        {
            precise float _646 = 0.0039215688593685626983642578125f * _8309;
            _9922 = asuint(mad((_646), _9303, _9356));
            _9923 = _2678;
        }
        else
        {
            _9922 = asuint(_9356);
            _9923 = 0u;
        }
        float _9924 = asfloat(_7515);
        precise float _647 = _9924 * _8309;
        float _9927 = (_647);
        float _648 = (-1.0f) + mad(mad(0.01176470704376697540283203125f, float(_9388 & 255u), -1.0f), _9895, 1.0f);
        float _649 = 0.5f * _648;
        _9942 = _8762;
        _9943 = _8763;
        _9944 = _8764;
        _9945 = asuint(mad(_595, asfloat(_9378), asfloat(_7500)));
        _9946 = asuint(_622);
        _9947 = (0u != _9899) ? asuint(_8561) : 0u;
        _9948 = (_9453 >> 27u) & 1u;
        _9949 = _9859;
        _9950 = _9922;
        _9951 = _9860;
        _9952 = asuint(_649);
        _9953 = asuint((_645));
        _9954 = _9861;
        _9955 = _9899;
        _9956 = asuint(mad(asfloat(_9742), _8309, asfloat(_8304)));
        _9957 = _9100;
        _9958 = _9101;
        _9959 = _9102;
        _9960 = _9103;
        _9961 = _9862;
        _9962 = asuint((_630));
        _9963 = _9863;
        _9964 = asuint(mad(_9927, asfloat(_9866), asfloat(_8305)));
        _9965 = asuint(mad(_9927, asfloat(_9865), asfloat(_8306)));
        _9966 = asuint(mad(_9927, asfloat(_9864), asfloat(_8307)));
        _9967 = asuint(mad(asfloat(_9664), _8309, asfloat(_8308)));
        _9968 = asuint(_587);
        _9969 = asuint(_586);
        _9970 = asuint(_588);
        _9971 = asuint(mad(_8580, _8309, asfloat(_8154)));
        _9972 = _9923;
    }
    else
    {
        _9942 = _7497;
        _9943 = _7498;
        _9944 = _7499;
        _9945 = _7500;
        _9946 = _8303;
        _9947 = 0u;
        _9948 = 0u;
        _9949 = 0u;
        _9950 = 0u;
        _9951 = 0u;
        _9952 = 0u;
        _9953 = 0u;
        _9954 = 0u;
        _9955 = 0u;
        _9956 = _8304;
        _9957 = 0u;
        _9958 = 0u;
        _9959 = 0u;
        _9960 = 0u;
        _9961 = _2023;
        _9962 = 0u;
        _9963 = 0u;
        _9964 = _8305;
        _9965 = _8306;
        _9966 = _8307;
        _9967 = _8308;
        _9968 = 0u;
        _9969 = 0u;
        _9970 = 0u;
        _9971 = _8154;
        _9972 = 0u;
    }
    uint _10291;
    uint _10292;
    uint _10293;
    uint _10294;
    if ((_1994 & 64u) != 0u)
    {
        _10291 = 0u;
        _10292 = 0u;
        _10293 = 0u;
        _10294 = 0u;
    }
    else
    {
        uint _9978 = _4666 + _4689;
        uint _9986 = heap_bab(_4693).Load(min(((_9978 < _4689) ? _4666 : _9978), 2147483584u));
        uint _9987 = _4666 + 4u;
        uint _9988 = _9987 + _4689;
        uint _9996 = heap_bab(_4693).Load(min(((_9988 < _4689) ? _9987 : _9988), 2147483584u));
        uint _9997 = _4666 + 48u;
        uint _9998 = _9997 + _4689;
        uint _10006 = heap_bab(_4693).Load(min(((_9998 < _4689) ? _9997 : _9998), 2147483584u));
        uint _10007 = _4666 + 60u;
        uint _10008 = _10007 + _4689;
        uint _10016 = heap_bab(_4693).Load(min(((_10008 < _4689) ? _10007 : _10008), 2147483584u));
        uint _10017 = _4666 + 92u;
        uint _10018 = _10017 + _4689;
        uint _10026 = heap_bab(_4693).Load(min(((_10018 < _4689) ? _10017 : _10018), 2147483584u));
        uint _10027 = _2155 * 1580u;
        uint _10028 = _10027 + 76u;
        uint _10037 = tbl_11;
        bool _10039 = (_10037 >> 31u) != 0u;
        uint _10042 = min((_10039 ? HEAP_VIEW_SLOT : _10037), NULL_SLOT);
        uint _10053 = _10039 ? (_10037 << 4u) : ld_0;
        uint _10054 = _10028 + _10053;
        uint _10062 = _10028 + 4u;
        uint _10063 = _10062 + _10053;
        precise float _650 = 0.1960784494876861572265625f * TEXCOORD_23.w;
        float _10072 = (_650);
        uint _10073 = _10027 + 44u;
        uint _10074 = _10073 + _10053;
        uint _10082 = _10073 + 4u;
        uint _10083 = _10082 + _10053;
        float _10090 = asfloat(heap_bab(_10042).Load(min(((_10083 < _10053) ? _10082 : _10083), 2147483584u)));
        float _10099 = float((_10026 >> 24u) & 255u);
        float _10102 = float((_10026 >> 8u) & 255u);
        precise float _651 = _10072 * _10099;
        float _10109 = (_651);
        float _10113 = float((_10026 >> 16u) & 255u);
        float4 _10129 = heap_tex2d(min(min(((heap_bab(_1888).Load(min(((_2090 < _1899) ? _1837 : _2090), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_2264), float2(mad(_10109, TEXCOORD.z, asfloat(heap_bab(_10042).Load(min(((_10054 < _10053) ? _10028 : _10054), 2147483584u)))), mad(_10109, TEXCOORD.w, asfloat(heap_bab(_10042).Load(min(((_10063 < _10053) ? _10062 : _10063), 2147483584u))))));
        float _10155 = float(_10016 & 255u);
        float _10159 = float((_10016 >> 16u) & 255u);
        precise float _652 = 1.0f - _10129.x;
        precise float _653 = 1.0f - _10129.z;
        precise float _654 = 1.0f - _10129.y;
        precise float _655 = (-0.0f) - asfloat(heap_bab(_10042).Load(min(((_10074 < _10053) ? _10073 : _10074), 2147483584u)));
        float _10161 = mad(_655, _652, 1.0f);
        float _10162 = mad(_655, _653, 1.0f);
        float _10163 = mad(_655, _654, 1.0f);
        precise float _656 = _10090 * _10161;
        float _10168 = clamp((_656), 0.0f, 1.0f);
        precise float _657 = _10090 * _10162;
        float _10172 = clamp((_657), 0.0f, 1.0f);
        precise float _658 = _10090 * _10163;
        float _10176 = clamp((_658), 0.0f, 1.0f);
        precise float _659 = 0.0039215688593685626983642578125f * _10168;
        float _10178 = (_659);
        precise float _660 = 0.0039215688593685626983642578125f * _10172;
        float _10180 = (_660);
        precise float _661 = _10178 * _10102;
        float _10184 = (_661);
        uint _10185 = asuint(_10184);
        precise float _662 = _10180 * _10113;
        float _10189 = (_662);
        uint _10190 = asuint(_10189);
        precise float _663 = asfloat((1u == (1u & (_10006 >> 21u))) ? _10190 : 0u) + asfloat((1u == (1u & (_10006 >> 18u))) ? _10185 : 0u);
        precise float _664 = asfloat((1u == (1u & (_10006 >> 22u))) ? _10190 : 0u) + asfloat((1u == (1u & (_10006 >> 19u))) ? _10185 : 0u);
        precise float _665 = asfloat((1u == (1u & (_10006 >> 23u))) ? _10190 : 0u) + asfloat((1u == (1u & (_10006 >> 20u))) ? _10185 : 0u);
        float2 _10238 = spvUnpackHalf2x16((_2792 & 4294901760u) | ((f32tof16(asfloat(_2792)) & 65535u)));
        float _10239 = _10238.x;
        float _10240 = mad(float(_9996 & 255u), _10239, float((_9996 >> 8u) & 255u));
        float _10241 = mad(float(_9986 & 255u), _10239, float((_9986 >> 8u) & 255u));
        precise float _666 = 0.0039215688593685626983642578125f * _10240;
        float _10243 = (_666);
        precise float _667 = 0.0039215688593685626983642578125f * _10241;
        float _10245 = (_667);
        precise float _668 = _10243 * _10176;
        uint _10251 = asuint(clamp((_668), 0.0f, 1.0f));
        precise float _669 = _10245 * _10176;
        precise float _670 = _665 + asfloat((1u == (1u & (_10006 >> 26u))) ? _10251 : 0u);
        precise float _671 = _663 + asfloat((1u == (1u & (_10006 >> 24u))) ? _10251 : 0u);
        float _10263 = clamp(_671, 0.0f, 1.0f);
        precise float _672 = _664 + asfloat((1u == (1u & (_10006 >> 25u))) ? _10251 : 0u);
        float _10265 = clamp(_672, 0.0f, 1.0f);
        float _10266 = mad(mad(0.007843137718737125396728515625f, float((_10016 >> 24u) & 255u), -1.0f), _10189, mad(mad(0.007843137718737125396728515625f, float((_10016 >> 8u) & 255u), -1.0f), _10184, (_669)));
        precise float _673 = 0.0392156876623630523681640625f * _10263;
        float _10269 = (_673);
        precise float _674 = 0.0392156876623630523681640625f * _10265;
        float _10271 = (_674);
        float _10272 = min(_10266, -1.0f);
        precise float _675 = _10269 * _10155;
        precise float _676 = _10271 * _10159;
        _10291 = asuint(((asuint(_10266) & 2147483647u) > 2139095040u) ? min(_10272, 1.0f) : max(_10272, min(max(_10266, -1.0f), 1.0f)));
        _10292 = asuint(clamp(_670, 0.0f, 1.0f));
        _10293 = asuint((_676));
        _10294 = asuint((_675));
    }
    precise float _677 = (-0.5f) + _2280;
    float _10295 = asfloat(_9966);
    float _10296 = asfloat(_9964);
    uint _10298 = _9966 | _9964;
    bool _10300 = (_10298 & 2147483647u) == 0u;
    float _10303 = _10300 ? asfloat(_9966 & _9964) : max(_10295, _10296);
    uint _10304 = asuint(_10303);
    bool _10305 = _10295 < _10296;
    float _10308 = _10300 ? asfloat(_10298) : min(_10295, _10296);
    uint _10310 = _4666 + 56u;
    uint _10311 = _10310 + _4689;
    uint _10319 = heap_bab(_4693).Load(min(((_10311 < _4689) ? _10310 : _10311), 2147483584u));
    float _10320 = asfloat(_9965);
    uint _10322 = _9965 | _10304;
    bool _10324 = (_10322 & 2147483647u) == 0u;
    float _10326 = _10324 ? asfloat(_10322) : min(_10320, _10303);
    float _678 = asfloat(_9967) + asfloat(_7984);
    float _10336 = _10324 ? asfloat(_9965 & _10304) : max(_10320, _10303);
    uint _10339 = asuint(_10326) | asuint(_10308);
    precise float _679 = _10326 - _10308;
    precise float _680 = 0.0039215688593685626983642578125f * _8309;
    float _10345 = (_680);
    float _10348 = mad(2.0f, _677, asfloat(_7983));
    precise float _681 = _10336 - (((_10339 & 2147483647u) == 0u) ? asfloat(_10339) : min(_10326, _10308));
    float _10349 = asfloat(_10294);
    precise float _682 = _10345 * _10349;
    float _10354 = asfloat(_10293);
    precise float _683 = _10345 * _10354;
    float _684 = rcp(mad(6.0f, _681, 1.0000000133514319600180897396058e-10f));
    precise float _685 = 1.0000000133514319600180897396058e-10f + _10336;
    float _686 = rcp(_685);
    uint _10363 = (_4662 << 1u) + _4662;
    float _10366 = float((_10319 >> 16u) & 255u);
    float _10369 = float((_10319 >> 8u) & 255u);
    float _10371 = float(_10319 & 255u);
    precise float _687 = 1.0f - asfloat(_9971);
    precise float _688 = _10366 * _7985;
    float _10376 = (_688);
    float _10379 = clamp(mad((_683), _10371, asfloat(_9962)), 0.0f, 1.0f);
    uint _10380 = asuint(_10379);
    precise float _689 = _687 * _10348;
    float _10384 = (_689);
    precise float _690 = _681 * _686;
    float _10391 = (_690);
    precise float _691 = (-0.0f) - ((_682));
    float _10395 = clamp(mad(_691, _10371, asfloat(_9956)), 0.0f, 1.0f);
    uint _10396 = asuint(_10395);
    precise float _692 = _10369 * _8155;
    precise float _693 = _10371 * _8309;
    float _10404 = mad(_10371, _8309, mad(_10369, _8155, _10376));
    float _694 = 0.0039215688593685626983642578125f * _10404;
    float _10409 = clamp(mad((_694), asfloat(_10292), _678), 0.0f, 1.0f);
    uint _10410 = asuint(_10409);
    uint _10411 = 2u + _10363;
    bool _10412 = 0.0f > _10384;
    uint _10491;
    uint _10492;
    uint _10493;
    uint _10494;
    if (_10412)
    {
        precise float _695 = (-0.0f) - _10384;
        uint _10423 = (_10411 * 76u) + 28u;
        uint _10432 = tbl_13;
        bool _10434 = (_10432 >> 31u) != 0u;
        uint _10445 = _10434 ? (_10432 << 4u) : ld_1;
        uint _10446 = _10423 + _10445;
        uint _10449 = min((_10434 ? HEAP_VIEW_SLOT : _10432), NULL_SLOT);
        uint _10459 = (_10363 * 76u) + 28u;
        uint _10460 = _10459 + _10445;
        precise float _696 = _8155 + _8309;
        precise float _697 = 1.0f - _10391;
        float _10472 = float((heap_bab(_10449).Load(min(((_10446 < _10445) ? _10423 : _10446), 2147483584u)) >> 16u) & 255u);
        precise float _698 = _10472 * _7985;
        float _10479 = mad(float((heap_bab(_10449).Load(min(((_10460 < _10445) ? _10459 : _10460), 2147483584u)) >> 16u) & 255u), _696, (_698));
        precise float _699 = (-0.0039215688593685626983642578125f) * _10479;
        float _10482 = mad((_699), clamp(((asuint(_695) & 2147483647u) == 0u) ? _695 : max(_695, _695), 0.0f, 1.0f), 1.0f);
        precise float _700 = (-0.0f) - _10482;
        precise float _701 = _10482 * _10336;
        _10491 = asuint((_701));
        _10492 = asuint(mad(_700, _697, 1.0f));
        _10493 = asuint(_697);
        _10494 = asuint(_10482);
    }
    else
    {
        _10491 = asuint(_10336);
        _10492 = _10292;
        _10493 = asuint(_10391);
        _10494 = asuint(_10384);
    }
    uint _10573;
    uint _10574;
    if (_10412)
    {
        _10573 = _10491;
        _10574 = _10492;
    }
    else
    {
        float _10498 = asfloat(_10494);
        uint _10505 = (_10411 * 76u) + 28u;
        uint _10514 = tbl_13;
        bool _10516 = (_10514 >> 31u) != 0u;
        uint _10527 = _10516 ? (_10514 << 4u) : ld_1;
        uint _10528 = _10505 + _10527;
        uint _10531 = min((_10516 ? HEAP_VIEW_SLOT : _10514), NULL_SLOT);
        uint _10541 = (_10363 * 76u) + 28u;
        uint _10542 = _10541 + _10527;
        precise float _702 = _8155 + _8309;
        precise float _703 = 1.0f - asfloat(_10491);
        float _10554 = float((heap_bab(_10531).Load(min(((_10528 < _10527) ? _10505 : _10528), 2147483584u)) >> 24u) & 255u);
        precise float _704 = _10554 * _7985;
        float _10561 = mad(float((heap_bab(_10531).Load(min(((_10542 < _10527) ? _10541 : _10542), 2147483584u)) >> 24u) & 255u), _702, (_704));
        precise float _705 = (-0.0039215688593685626983642578125f) * _10561;
        float _10564 = mad((_705), clamp(((_10494 & 2147483647u) == 0u) ? _10498 : max(_10498, _10498), 0.0f, 1.0f), 1.0f);
        precise float _706 = (-0.0f) - _10564;
        float _10567 = asfloat(_10493);
        precise float _707 = _10564 * _10567;
        _10573 = asuint(mad(_706, _703, 1.0f));
        _10574 = asuint((_707));
    }
    float _10575 = asfloat(_10291);
    uint _10659;
    uint _10660;
    uint _10661;
    if ((0.0f < _10575) || (0.0f > _10575))
    {
        precise float _708 = _10376 + ((_693));
        uint _10583 = (_10411 * 76u) + 28u;
        uint _10592 = tbl_13;
        bool _10594 = (_10592 >> 31u) != 0u;
        uint _10605 = _10594 ? (_10592 << 4u) : ld_1;
        uint _10606 = _10583 + _10605;
        uint _10609 = min((_10594 ? HEAP_VIEW_SLOT : _10592), NULL_SLOT);
        uint _10619 = (_10363 * 76u) + 28u;
        uint _10620 = _10619 + _10605;
        precise float _709 = _8309 + _8155;
        precise float _710 = 0.0039215688593685626983642578125f * _10575;
        float _10630 = (_710);
        precise float _711 = _708 + ((_692));
        precise float _712 = 1.0f - asfloat(_10573);
        precise float _713 = _10630 * _711;
        float _10641 = float((heap_bab(_10609).Load(min(((_10620 < _10605) ? _10619 : _10620), 2147483584u)) >> 8u) & 255u);
        precise float _714 = _10641 * _709;
        float _10646 = mad(float((heap_bab(_10609).Load(min(((_10606 < _10605) ? _10583 : _10606), 2147483584u)) >> 8u) & 255u), _7985, (_714));
        precise float _715 = 0.0039215688593685626983642578125f * _10646;
        precise float _716 = (-0.0f) - ((_715));
        float _10650 = mad(_716, (_713), 1.0f);
        precise float _717 = (-0.0f) - _10650;
        float _10653 = asfloat(_10574);
        precise float _718 = _10650 * _10653;
        _10659 = asuint(mad(_717, _712, 1.0f));
        _10660 = asuint(_10646);
        _10661 = asuint((_718));
    }
    else
    {
        _10659 = _10573;
        _10660 = _7510;
        _10661 = _10574;
    }
    float _10662 = asfloat(2147483647u & asuint(mad(_679, _684, asfloat((_10320 < _10303) ? (_10305 ? 1059760811u : 3198855851u) : (_10305 ? 3212836864u : 0u)))));
    precise float _719 = 2.0f - abs(mad(6.0f, _10662, -2.0f));
    float _720 = abs(mad(_10662, 6.0f, -3.0f)) + (-1.0f);
    float _721 = 2.0f - abs(mad(6.0f, _10662, -4.0f));
    precise float _722 = (-1.0f) + clamp(_719, 0.0f, 1.0f);
    float _723 = (-1.0f) + clamp(_720, 0.0f, 1.0f);
    float _724 = (-1.0f) + clamp(_721, 0.0f, 1.0f);
    float _10674 = asfloat(_10661);
    float _10675 = mad(_722, _10674, 1.0f);
    float _10676 = mad(_723, _10674, 1.0f);
    float _10677 = mad(_724, _10674, 1.0f);
    float _10678 = asfloat(_10659);
    precise float _725 = _10675 * _10678;
    float _10682 = (_725);
    uint _10683 = asuint(_10682);
    float _726 = _10676 * _10678;
    float _10686 = (_726);
    uint _10687 = asuint(_10686);
    float _727 = _10677 * _10678;
    float _10690 = (_727);
    uint _10691 = asuint(_10690);
    uint _11980;
    uint _11981;
    uint _11982;
    uint _11983;
    uint _11984;
    uint _11985;
    uint _11986;
    uint _11987;
    uint _11988;
    uint _11989;
    uint _11990;
    uint _11991;
    uint _11992;
    uint _11993;
    uint _11994;
    uint _11995;
    uint _11996;
    uint _11997;
    uint _11998;
    uint _11999;
    uint _12000;
    uint _12001;
    uint _12002;
    uint _12003;
    if ((_1994 & 4u) != 0u)
    {
        _11980 = _2748;
        _11981 = _7978;
        _11982 = _2744;
        _11983 = _7979;
        _11984 = _7980;
        _11985 = _7981;
        _11986 = _7982;
        _11987 = _7501;
        _11988 = _9946;
        _11989 = _9949;
        _11990 = _9951;
        _11991 = _10410;
        _11992 = _10687;
        _11993 = _10683;
        _11994 = _9954;
        _11995 = _10691;
        _11996 = 0u;
        _11997 = _10396;
        _11998 = 0u;
        _11999 = _9961;
        _12000 = _10380;
        _12001 = _7509;
        _12002 = _10660;
        _12003 = _9963;
    }
    else
    {
        float _10695 = asfloat(_7507);
        float _10696 = asfloat(_4397);
        precise float _728 = _10695 + _10696;
        bool _10698 = 0.0f < _728;
        uint _11348;
        uint _11349;
        uint _11350;
        uint _11351;
        uint _11352;
        uint _11353;
        uint _11354;
        uint _11355;
        uint _11356;
        uint _11357;
        uint _11358;
        uint _11359;
        uint _11360;
        uint _11361;
        uint _11362;
        uint _11363;
        uint _11364;
        uint _11365;
        uint _11366;
        uint _11367;
        if (_10698)
        {
            uint _10702 = _2155 * 1580u;
            uint _10703 = _10702 + 492u;
            uint _10704 = _10702 + 716u;
            uint _10713 = tbl_11;
            bool _10715 = (_10713 >> 31u) != 0u;
            uint _10718 = min((_10715 ? HEAP_VIEW_SLOT : _10713), NULL_SLOT);
            uint _10729 = _10715 ? (_10713 << 4u) : ld_0;
            uint _10730 = _10703 + _10729;
            float _10737 = asfloat(heap_bab(_10718).Load(min(((_10730 < _10729) ? _10703 : _10730), 2147483584u)));
            uint _10738 = _10704 + _10729;
            uint _10747 = _10702 + 748u;
            uint _10748 = _10702 + 592u;
            uint _10749 = _10747 + _10729;
            float _10756 = asfloat(heap_bab(_10718).Load(min(((_10749 < _10729) ? _10747 : _10749), 2147483584u)));
            uint _10757 = asuint(_10756);
            uint _10758 = _10747 + 4u;
            uint _10759 = _10758 + _10729;
            uint _10767 = _10747 + 8u;
            uint _10768 = _10767 + _10729;
            float _10775 = asfloat(heap_bab(_10718).Load(min(((_10768 < _10729) ? _10767 : _10768), 2147483584u)));
            uint _10776 = _10747 + 12u;
            uint _10777 = _10776 + _10729;
            uint _10785 = _10748 + _10729;
            float _10792 = asfloat(heap_bab(_10718).Load(min(((_10785 < _10729) ? _10748 : _10785), 2147483584u)));
            uint _10793 = _10748 + 4u;
            uint _10794 = _10793 + _10729;
            float _10801 = asfloat(heap_bab(_10718).Load(min(((_10794 < _10729) ? _10793 : _10794), 2147483584u)));
            uint _10802 = _10702 + 324u;
            uint _10803 = _10702 + 660u;
            uint _10804 = _10702 + 692u;
            uint _10805 = _10802 + _10729;
            float _10812 = asfloat(heap_bab(_10718).Load(min(((_10805 < _10729) ? _10802 : _10805), 2147483584u)));
            uint _10813 = _10802 + 4u;
            uint _10814 = _10813 + _10729;
            uint _10822 = _10802 + 8u;
            uint _10823 = _10822 + _10729;
            float _10830 = asfloat(heap_bab(_10718).Load(min(((_10823 < _10729) ? _10822 : _10823), 2147483584u)));
            uint _10831 = _10802 + 12u;
            uint _10832 = _10831 + _10729;
            uint _10840 = _10803 + _10729;
            float _10847 = asfloat(heap_bab(_10718).Load(min(((_10840 < _10729) ? _10803 : _10840), 2147483584u)));
            uint _10848 = _10803 + 4u;
            uint _10849 = _10848 + _10729;
            uint _10857 = _10803 + 8u;
            uint _10858 = _10857 + _10729;
            float _10865 = asfloat(heap_bab(_10718).Load(min(((_10858 < _10729) ? _10857 : _10858), 2147483584u)));
            uint _10866 = _10803 + 12u;
            uint _10867 = _10866 + _10729;
            uint _10875 = _10702 + 872u;
            uint _10876 = _10804 + _10729;
            float _10883 = asfloat(heap_bab(_10718).Load(min(((_10876 < _10729) ? _10804 : _10876), 2147483584u)));
            uint _10884 = _10804 + 4u;
            uint _10885 = _10884 + _10729;
            float2 _10900 = asfloat(uint2(_1520, ld_9));
            float _10901 = _10900.y;
            uint _10902 = asuint(_10901);
            float _10909 = (((_7507 | _4397) & 2147483647u) == 0u) ? asfloat(_7507 & _4397) : max(_10695, _10696);
            uint _10910 = asuint(_10909);
            uint _10911 = _10875 + _10729;
            float _10918 = asfloat(heap_bab(_10718).Load(min(((_10911 < _10729) ? _10875 : _10911), 2147483584u)));
            uint _10919 = _10702 + 628u;
            uint _10920 = _10702 + 608u;
            precise float _729 = _10737 * TEXCOORD_23.w;
            float _10924 = (_729);
            float _10925 = float(heap_bab(_10718).Load(min(((_10738 < _10729) ? _10704 : _10738), 2147483584u)));
            uint _10927 = _10919 + _10729;
            float _10934 = asfloat(heap_bab(_10718).Load(min(((_10927 < _10729) ? _10919 : _10927), 2147483584u)));
            uint _10935 = _10702 + 564u;
            precise float _730 = asfloat(heap_bab(_10718).Load(min(((_10759 < _10729) ? _10758 : _10759), 2147483584u))) - _10775;
            float _10936 = asfloat(_2863);
            precise float _731 = _10924 * _10936;
            float _10940 = (_731);
            float _10941 = asfloat(_2862);
            precise float _732 = _10924 * _10941;
            float _10944 = (_732);
            float _733 = rcp(_10775);
            uint _10945 = _10702 + 40u;
            uint _10946 = _10702 + 200u;
            uint _10947 = _10920 + _10729;
            float _10954 = asfloat(heap_bab(_10718).Load(min(((_10947 < _10729) ? _10920 : _10947), 2147483584u)));
            uint _10955 = _10920 + 4u;
            uint _10956 = _10955 + _10729;
            float4 _10971 = heap_tex2darray(min(min((_2148 >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_2203), float3(_10940, _10944, _10925));
            uint _10973 = _10935 + _10729;
            float _10980 = asfloat(heap_bab(_10718).Load(min(((_10973 < _10729) ? _10935 : _10973), 2147483584u)));
            uint _10981 = _10935 + 4u;
            uint _10982 = _10981 + _10729;
            precise float _734 = (-0.0f) - _730;
            float _10992 = mad(spvUnpackHalf2x16(_3265).x, 1.0f, _734);
            uint _10993 = _10702 + 764u;
            bool _10994 = _10901 >= 0.0f;
            uint _10995 = _10993 + _10729;
            float _11002 = asfloat(heap_bab(_10718).Load(min(((_10995 < _10729) ? _10993 : _10995), 2147483584u)));
            uint _11003 = _10993 + 4u;
            uint _11004 = _11003 + _10729;
            precise float _735 = 1.0f - _10918;
            precise float _736 = _10992 * _733;
            float _11016 = clamp((_736), 0.0f, 1.0f);
            precise float _737 = _10909 - _10918;
            float _738 = rcp(_735);
            precise float _739 = _10934 * _10696;
            float _11021 = (_739);
            uint _11022 = asuint(_11021);
            float _11023 = mad(_11016, -2.0f, 3.0f);
            precise float _740 = _11016 * _11016;
            float _741 = _10792 + _10792;
            float _742 = asfloat(heap_bab(_10718).Load(min(((_10867 < _10729) ? _10866 : _10867), 2147483584u))) - _10865;
            float _743 = asfloat(heap_bab(_10718).Load(min(((_10849 < _10729) ? _10848 : _10849), 2147483584u))) - _10847;
            precise float _744 = asfloat(heap_bab(_10718).Load(min(((_10885 < _10729) ? _10884 : _10885), 2147483584u))) - _10883;
            precise float _745 = _737 * _738;
            float _11031 = clamp((_745), 0.0f, 1.0f);
            precise float _746 = _740 * _11023;
            float _11035 = (_746);
            float _11042 = (((_10757 | _11022) & 2147483647u) == 0u) ? asfloat(_10757 & _11022) : max(_10756, _11021);
            uint _11045 = min(min((_2135 >> 5u), TITLE_LIMIT), NULL_SLOT);
            float4 _11050 = heap_tex2darray(_11045).Sample(heap_sampler(_2203), float3(_10940, _10944, round(trunc(asfloat(_10994 ? _10902 : asuint(_10925))))));
            uint _11053 = _10945 + _10729;
            float _11060 = asfloat(heap_bab(_10718).Load(min(((_11053 < _10729) ? _10945 : _11053), 2147483584u)));
            uint _11061 = _10946 + _10729;
            float _11068 = asfloat(heap_bab(_10718).Load(min(((_11061 < _10729) ? _10946 : _11061), 2147483584u)));
            float _747 = asfloat(heap_bab(_10718).Load(min(((_10814 < _10729) ? _10813 : _10814), 2147483584u))) - _10812;
            precise float _748 = _11031 * _11031;
            uint _11069 = _10702 + 240u;
            precise float _749 = asfloat(heap_bab(_10718).Load(min(((_10982 < _10729) ? _10981 : _10982), 2147483584u))) - _10980;
            precise float _750 = asfloat(heap_bab(_10718).Load(min(((_10956 < _10729) ? _10955 : _10956), 2147483584u))) - _10954;
            precise float _751 = _11035 * _11042;
            float _11073 = (_751);
            uint _11074 = _11069 + _10729;
            uint _11082 = _11069 + 4u;
            uint _11083 = _11082 + _10729;
            uint _11091 = _11069 + 8u;
            uint _11092 = _11091 + _10729;
            float _752 = rcp(_742);
            float _753 = _10909 - _10865;
            float _754 = _10909 - _10847;
            precise float _755 = _10909 - _10883;
            float _756 = asfloat(heap_bab(_10718).Load(min(((_11004 < _10729) ? _11003 : _11004), 2147483584u))) - _11002;
            float _757 = rcp(_743);
            precise float _758 = 1.0f - _10909;
            float _11100 = asfloat(_9946);
            float _759 = _10830 - _11100;
            precise float _760 = _10696 - _10980;
            precise float _761 = _10909 - _10954;
            float _762 = rcp(_744);
            float _11101 = asfloat(_2864);
            precise float _763 = _10801 * _11101;
            float _11105 = (_763);
            precise float _764 = _11068 * _748;
            float _765 = _753 * _752;
            float _11114 = clamp((_765), 0.0f, 1.0f);
            float _766 = _754 * _757;
            float _11119 = clamp((_766), 0.0f, 1.0f);
            float _767 = rcp(_749);
            float _768 = asfloat(heap_bab(_10718).Load(min(((_10832 < _10729) ? _10831 : _10832), 2147483584u))) - _10830;
            precise float _769 = _758 * _8309;
            uint _11123 = asuint((_769));
            precise float _770 = _755 * _762;
            float _11129 = clamp((_770), 0.0f, 1.0f);
            float _771 = rcp(_750);
            float _772 = _11114 * _11114;
            float _773 = _11119 * _11119;
            precise float _774 = (-0.0f) - _760;
            precise float _775 = _774 * _767;
            precise float _776 = ((_775)) + 1.0f;
            float _11135 = clamp(_776, 0.0f, 1.0f);
            float _777 = _760 * _767;
            float _11139 = clamp((_777), 0.0f, 1.0f);
            float _11140 = mad(_11129, -2.0f, 3.0f);
            precise float _778 = _11129 * _11129;
            float _11141 = asfloat(_7501);
            float _779 = 1.0f - _11141;
            precise float _780 = _761 * _771;
            float _11146 = clamp((_780), 0.0f, 1.0f);
            precise float _781 = _11135 * _2743;
            uint _11151 = asuint((_781));
            precise float _782 = _778 * _11140;
            float _11155 = (_782);
            precise float _783 = _11135 * _2747;
            uint _11159 = asuint((_783));
            float _11160 = asfloat(_7980);
            precise float _784 = _11135 * _11160;
            uint _11164 = asuint((_784));
            float _11165 = asfloat(_7981);
            precise float _785 = _11135 * _11165;
            uint _11169 = asuint((_785));
            uint _11171 = asuint(mad(_11139, _779, _11141));
            float _786 = (-0.0f) - _11139;
            float _11172 = asfloat(_7982);
            uint _11174 = asuint(mad(_786, _11172, _11172));
            float _787 = (-0.5f) + _10971.z;
            float _788 = _787 * _741;
            float _11178 = (_788);
            float _11179 = mad(_11031, -2.0f, 3.0f);
            precise float _789 = _11060 * _748;
            precise float _790 = (-0.0f) - asfloat(heap_bab(_10718).Load(min(((_10777 < _10729) ? _10776 : _10777), 2147483584u)));
            float _11183 = mad(_790, _11073, 1.0f);
            float _11184 = mad(_747, _11178, _10812);
            uint _11187 = asuint(clamp(mad((_764), _11179, _10379), 0.0f, 1.0f));
            precise float _791 = (-0.0f) - ((_789));
            uint _11190 = asuint(clamp(mad(_791, _11179, _10395), 0.0f, 1.0f));
            float _11191 = mad(_768, _11178, _759);
            float _792 = (-0.0f) - _10686;
            float _793 = _11002 - _11184;
            float _794 = _11184 - _10409;
            precise float _795 = (-0.0f) - _10682;
            float _796 = (-0.0f) - _10690;
            uint _11196 = asuint(mad(mad(_11183, asfloat(heap_bab(_10718).Load(min(((_11074 < _10729) ? _11069 : _11074), 2147483584u))), _792), _11155, _10686));
            uint _11199 = asuint(mad(mad(_11183, asfloat(heap_bab(_10718).Load(min(((_11083 < _10729) ? _11082 : _11083), 2147483584u))), _795), _11155, _10682));
            uint _11201 = asuint(mad(mad(_11183, asfloat(heap_bab(_10718).Load(min(((_11092 < _10729) ? _11091 : _11092), 2147483584u))), _796), _11155, _10690));
            float _11202 = mad(_11050.x, 2.0f, -1.0f);
            float _11203 = mad(_11050.y, 2.0f, -1.0f);
            float _11204 = mad(_11073, mad(_756, _11178, _793), _794);
            precise float _797 = _11105 * _11202;
            precise float _798 = _11105 * _11203;
            float _799 = _773 * _11191;
            float _800 = _772 * _11204;
            float _11220 = asfloat(_7979);
            precise float _801 = (-0.0f) - _11220;
            float _11222 = asfloat(_7978);
            precise float _802 = (-0.0f) - _11222;
            uint _11225 = asuint(mad((_799), mad(_11119, -2.0f, 3.0f), _11100));
            uint _11227 = asuint(mad((_800), mad(_11114, -2.0f, 3.0f), _10409));
            uint _11229 = asuint(mad(mad((_797), _11146, _801), _10909, _11220));
            uint _11231 = asuint(mad(mad((_798), _11146, _802), _10909, _11222));
            uint _11328;
            uint _11329;
            uint _11330;
            uint _11331;
            uint _11332;
            uint _11333;
            uint _11334;
            uint _11335;
            uint _11336;
            uint _11337;
            uint _11338;
            uint _11339;
            uint _11340;
            uint _11341;
            uint _11342;
            uint _11343;
            uint _11344;
            uint _11345;
            uint _11346;
            uint _11347;
            if (0.0f < _10696)
            {
                uint _11236 = _10702 + 720u;
                uint _11237 = _11236 + _10729;
                uint _11246 = _10702 + 732u;
                uint _11247 = _11246 + _10729;
                float _11254 = asfloat(heap_bab(_10718).Load(min(((_11247 < _10729) ? _11246 : _11247), 2147483584u)));
                precise float _803 = _11254 * TEXCOORD_23.w;
                float _11259 = (_803);
                precise float _804 = _11259 * _10936;
                precise float _805 = _11259 * _10941;
                float4 _11271 = heap_tex2darray(_11045).Sample(heap_sampler(_2203), float3((_804), (_805), round(trunc(asfloat(_10994 ? _10902 : asuint(float(heap_bab(_10718).Load(min(((_11237 < _10729) ? _11236 : _11237), 2147483584u)))))))));
                uint _11274 = _10702 + 644u;
                uint _11275 = _11274 + _10729;
                float _11282 = asfloat(heap_bab(_10718).Load(min(((_11275 < _10729) ? _11274 : _11275), 2147483584u)));
                uint _11283 = _11274 + 4u;
                uint _11284 = _11283 + _10729;
                float _11291 = asfloat(heap_bab(_10718).Load(min(((_11284 < _10729) ? _11283 : _11284), 2147483584u)));
                uint _11292 = _11274 + 8u;
                uint _11293 = _11292 + _10729;
                precise float _806 = asfloat(heap_bab(_10718).Load(min(((_11293 < _10729) ? _11292 : _11293), 2147483584u))) - _11291;
                precise float _807 = _10696 - _11291;
                precise float _808 = _11282 * _11101;
                float _11303 = (_808);
                float _809 = rcp(_806);
                precise float _810 = _807 * _809;
                float _11308 = clamp((_810), 0.0f, 1.0f);
                float _11309 = mad(_11271.x, 2.0f, -1.0f);
                float _11310 = mad(_11271.y, 2.0f, -1.0f);
                precise float _811 = _11303 * _11309;
                float _11314 = (_811);
                precise float _812 = _11303 * _11310;
                float _11317 = (_812);
                precise float _813 = _11314 * _11308;
                precise float _814 = _11317 * _11308;
                _11328 = _11159;
                _11329 = _11231;
                _11330 = _11151;
                _11331 = _11229;
                _11332 = _11164;
                _11333 = _11169;
                _11334 = _11174;
                _11335 = _11171;
                _11336 = _11225;
                _11337 = _10702;
                _11338 = _11227;
                _11339 = _11196;
                _11340 = _11199;
                _11341 = _11201;
                _11342 = asuint((_813));
                _11343 = _11190;
                _11344 = asuint((_814));
                _11345 = _11187;
                _11346 = _11123;
                _11347 = _10910;
            }
            else
            {
                _11328 = _11159;
                _11329 = _11231;
                _11330 = _11151;
                _11331 = _11229;
                _11332 = _11164;
                _11333 = _11169;
                _11334 = _11174;
                _11335 = _11171;
                _11336 = _11225;
                _11337 = _10702;
                _11338 = _11227;
                _11339 = _11196;
                _11340 = _11199;
                _11341 = _11201;
                _11342 = 0u;
                _11343 = _11190;
                _11344 = 0u;
                _11345 = _11187;
                _11346 = _11123;
                _11347 = _10910;
            }
            _11348 = _11328;
            _11349 = _11329;
            _11350 = _11330;
            _11351 = _11331;
            _11352 = _11332;
            _11353 = _11333;
            _11354 = _11334;
            _11355 = _11335;
            _11356 = _11336;
            _11357 = _11337;
            _11358 = _11338;
            _11359 = _11339;
            _11360 = _11340;
            _11361 = _11341;
            _11362 = _11342;
            _11363 = _11343;
            _11364 = _11344;
            _11365 = _11345;
            _11366 = _11346;
            _11367 = _11347;
        }
        else
        {
            _11348 = _2748;
            _11349 = _7978;
            _11350 = _2744;
            _11351 = _7979;
            _11352 = _7980;
            _11353 = _7981;
            _11354 = _7982;
            _11355 = _7501;
            _11356 = _9946;
            _11357 = _2864;
            _11358 = _10410;
            _11359 = _10687;
            _11360 = _10683;
            _11361 = _10691;
            _11362 = _3265;
            _11363 = _10396;
            _11364 = asuint(_728);
            _11365 = _10380;
            _11366 = _7509;
            _11367 = _10660;
        }
        bool _11368 = !_10698;
        uint _11369 = _11368 ? 0u : _11364;
        uint _11371 = _11368 ? (_2155 * 1580u) : _11357;
        uint _11372 = _11368 ? 0u : _11362;
        uint _11373 = 272u + _11371;
        bool _11374 = IsHelperLane();
        uint _11375 = WaveReadFirstLane(_11373, _11374);
        bool _11376 = IsHelperLane();
        uint _11377 = _11376 ? _11373 : _11375;
        uint _11386 = tbl_11;
        bool _11388 = (_11386 >> 31u) != 0u;
        uint _11391 = min((_11388 ? HEAP_VIEW_SLOT : _11386), NULL_SLOT);
        uint _11402 = _11388 ? (_11386 << 4u) : ld_0;
        uint _11403 = _11377 + _11402;
        uint _11411 = _11377 + 4u;
        uint _11412 = _11411 + _11402;
        uint _11420 = _11377 + 8u;
        uint _11421 = _11420 + _11402;
        uint _11429 = _11377 + 12u;
        uint _11430 = _11429 + _11402;
        float _11437 = asfloat(heap_bab(_11391).Load(min(((_11430 < _11402) ? _11429 : _11430), 2147483584u)));
        float _11443 = clamp(((asuint(_11437) & 2147483647u) == 0u) ? _11437 : max(_11437, _11437), 0.0f, 1.0f);
        uint _11955;
        uint _11956;
        uint _11957;
        uint _11958;
        uint _11959;
        uint _11960;
        uint _11961;
        uint _11962;
        uint _11963;
        uint _11964;
        uint _11965;
        uint _11966;
        uint _11967;
        uint _11968;
        uint _11969;
        uint _11970;
        uint _11971;
        uint _11972;
        uint _11973;
        uint _11974;
        uint _11975;
        uint _11976;
        uint _11977;
        uint _11978;
        if (0.0f < _11443)
        {
            uint _11449 = (_2867 << 5u) | 24u;
            uint _11458 = tbl_8;
            bool _11460 = (_11458 >> 31u) != 0u;
            uint _11474 = _11460 ? (_11458 << 4u) : ld_4;
            uint _11475 = _11449 + _11474;
            uint _11503;
            if ((heap_bab(min((_11460 ? HEAP_VIEW_SLOT : _11458), NULL_SLOT)).Load(min(((_11475 < _11474) ? _11449 : _11475), 2147483584u)) & 131072u) == 0u)
            {
                _11503 = 0u;
            }
            else
            {
                uint _11489 = _4666 + 48u;
                uint _11490 = _11489 + _4689;
                _11503 = (1u == (1u & (heap_bab(_4693).Load(min(((_11490 < _4689) ? _11489 : _11490), 2147483584u)) >> 3u))) ? 4294967295u : 0u;
            }
            uint _11930;
            uint _11931;
            uint _11932;
            uint _11933;
            uint _11934;
            uint _11935;
            uint _11936;
            uint _11937;
            uint _11938;
            uint _11939;
            uint _11940;
            uint _11941;
            uint _11942;
            uint _11943;
            uint _11944;
            uint _11945;
            uint _11946;
            uint _11947;
            uint _11948;
            uint _11949;
            uint _11950;
            uint _11951;
            uint _11952;
            uint _11953;
            if (4294967295u == _11503)
            {
                uint _11508 = 288u + _11371;
                bool _11509 = IsHelperLane();
                uint _11510 = WaveReadFirstLane(_11508, _11509);
                bool _11511 = IsHelperLane();
                uint _11512 = _11511 ? _11508 : _11510;
                uint _11513 = _11512 + _11402;
                uint _11521 = _11512 + 4u;
                uint _11522 = _11521 + _11402;
                uint _11530 = _11512 + 8u;
                uint _11531 = _11530 + _11402;
                uint _11539 = _11512 + 12u;
                uint _11540 = _11539 + _11402;
                precise float _815 = TEXCOORD_10.y - asfloat(heap_bab(_11391).Load(min(((_11522 < _11402) ? _11521 : _11522), 2147483584u)));
                precise float _816 = TEXCOORD_10.x - asfloat(heap_bab(_11391).Load(min(((_11513 < _11402) ? _11512 : _11513), 2147483584u)));
                precise float _817 = TEXCOORD_10.z - asfloat(heap_bab(_11391).Load(min(((_11531 < _11402) ? _11530 : _11531), 2147483584u)));
                float _818 = rcp(asfloat(heap_bab(_11391).Load(min(((_11540 < _11402) ? _11539 : _11540), 2147483584u))));
                precise float _819 = _815 * _815;
                float _11550 = sqrt(mad(_817, _817, mad(_816, _816, _819)));
                precise float _820 = (-0.0f) - _11550;
                float _11552 = mad(_820, _818, 1.0f);
                precise float _821 = 3.3333332538604736328125f * _11552;
                float _11555 = clamp((_821), 0.0f, 1.0f);
                precise float _822 = _11555 * _11443;
                float _11559 = (_822);
                uint _11906;
                uint _11907;
                uint _11908;
                uint _11909;
                uint _11910;
                uint _11911;
                uint _11912;
                uint _11913;
                uint _11914;
                uint _11915;
                uint _11916;
                uint _11917;
                uint _11918;
                uint _11919;
                uint _11920;
                uint _11921;
                uint _11922;
                uint _11923;
                uint _11924;
                uint _11925;
                uint _11926;
                uint _11927;
                uint _11928;
                uint _11929;
                if (0.0f < _11559)
                {
                    uint _11564 = 716u + _11371;
                    uint _11565 = 492u + _11371;
                    float _11566 = asfloat(_11359);
                    float _823 = asfloat(heap_bab(_11391).Load(min(((_11403 < _11402) ? _11377 : _11403), 2147483584u))) - _11566;
                    bool _11567 = IsHelperLane();
                    uint _11568 = WaveReadFirstLane(_11564, _11567);
                    bool _11569 = IsHelperLane();
                    uint _11570 = _11569 ? _11564 : _11568;
                    bool _11571 = IsHelperLane();
                    uint _11572 = WaveReadFirstLane(_11565, _11571);
                    uint _11573 = _11569 ? _11565 : _11572;
                    float _11574 = log2(_11559);
                    float _11575 = asfloat(_11361);
                    float _824 = asfloat(heap_bab(_11391).Load(min(((_11421 < _11402) ? _11420 : _11421), 2147483584u))) - _11575;
                    float _11576 = asfloat(_11358);
                    float _825 = 1.0f - _11576;
                    uint _11577 = _11570 + _11402;
                    uint _11586 = _11573 + _11402;
                    float _11593 = asfloat(heap_bab(_11391).Load(min(((_11586 < _11402) ? _11573 : _11586), 2147483584u)));
                    float _11594 = mad(_823, _11559, _11566);
                    float _826 = (-0.0f) - _11559;
                    float _11596 = asfloat(_11356);
                    uint _11598 = asuint(mad(_826, _11596, _11596));
                    precise float _827 = asfloat(_11366) - _11559;
                    uint _11601 = asuint(clamp(_827, 0.0f, 1.0f));
                    float _11602 = mad(_824, _11559, _11575);
                    uint _11605 = asuint(mad(_11559, _825, _11576));
                    float2 _11613 = asfloat(uint2(_1520, ld_9));
                    float _11614 = _11613.y;
                    precise float _828 = _11593 * TEXCOORD_23.w;
                    float _11621 = (_828);
                    float _11622 = asfloat(_2863);
                    precise float _829 = _11621 * _11622;
                    float _11627 = asfloat(_2862);
                    precise float _830 = _11621 * _11627;
                    float4 _11643 = heap_tex2darray(min(min((_2135 >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_2203), float3((_829), (_830), round(trunc(asfloat((_11614 >= 0.0f) ? asuint(_11614) : asuint(float(heap_bab(_11391).Load(min(((_11577 < _11402) ? _11570 : _11577), 2147483584u)))))))));
                    uint _11646 = 608u + _11371;
                    uint _11647 = 596u + _11371;
                    bool _11648 = IsHelperLane();
                    uint _11649 = WaveReadFirstLane(_11646, _11648);
                    uint _11650 = _11569 ? _11646 : _11649;
                    uint _11651 = 116u + _11371;
                    bool _11652 = IsHelperLane();
                    uint _11653 = WaveReadFirstLane(_11647, _11652);
                    uint _11654 = _11569 ? _11647 : _11653;
                    uint _11655 = _11650 + _11402;
                    float _11662 = asfloat(heap_bab(_11391).Load(min(((_11655 < _11402) ? _11650 : _11655), 2147483584u)));
                    uint _11663 = _11650 + 4u;
                    uint _11664 = _11663 + _11402;
                    bool _11672 = IsHelperLane();
                    uint _11673 = WaveReadFirstLane(_11651, _11672);
                    uint _11674 = _11569 ? _11651 : _11673;
                    uint _11675 = 144u + _11371;
                    uint _11676 = _11674 + _11402;
                    float _11683 = asfloat(heap_bab(_11391).Load(min(((_11676 < _11402) ? _11674 : _11676), 2147483584u)));
                    uint _11684 = _11654 + _11402;
                    float _11691 = asfloat(heap_bab(_11391).Load(min(((_11684 < _11402) ? _11654 : _11684), 2147483584u)));
                    precise float _831 = asfloat(heap_bab(_11391).Load(min(((_11664 < _11402) ? _11663 : _11664), 2147483584u))) - _11662;
                    bool _11692 = IsHelperLane();
                    uint _11693 = WaveReadFirstLane(_11675, _11692);
                    uint _11694 = _11569 ? _11675 : _11693;
                    precise float _832 = _11559 - _11662;
                    float _833 = rcp(_831);
                    uint _11695 = _11694 + _11402;
                    precise float _834 = _11683 * _11574;
                    float _11707 = asfloat(_11360);
                    precise float _835 = asfloat(heap_bab(_11391).Load(min(((_11412 < _11402) ? _11411 : _11412), 2147483584u))) - _11707;
                    float _11709 = mad(_835, _11559, _11707);
                    precise float _836 = _832 * _833;
                    float _11715 = clamp((_836), 0.0f, 1.0f);
                    float _11716 = exp2((_834));
                    float _11718 = mad(_11643.x, 2.0f, -1.0f);
                    float _11719 = mad(_11643.y, 2.0f, -1.0f);
                    precise float _837 = _11691 * _11718;
                    precise float _838 = _11691 * _11719;
                    float _11727 = asfloat(_11351);
                    precise float _839 = (-0.0f) - _11727;
                    float _11729 = asfloat(_11349);
                    precise float _840 = (-0.0f) - _11729;
                    uint _11732 = asuint(mad(mad((_837), _11715, _839), _11559, _11727));
                    uint _11734 = asuint(mad(mad((_838), _11715, _840), _11559, _11729));
                    uint _11755;
                    if (asfloat(heap_bab(_11391).Load(min(((_11695 < _11402) ? _11694 : _11695), 2147483584u))) < _11716)
                    {
                        uint _11739 = 172u + _11371;
                        bool _11740 = IsHelperLane();
                        uint _11741 = WaveReadFirstLane(_11739, _11740);
                        bool _11742 = IsHelperLane();
                        uint _11743 = _11742 ? _11739 : _11741;
                        uint _11744 = _11743 + _11402;
                        _11755 = (heap_bab(_11391).Load(min(((_11744 < _11402) ? _11743 : _11744), 2147483584u)) == 0u) ? asuint(_11716) : 1065353216u;
                    }
                    else
                    {
                        _11755 = 0u;
                    }
                    uint _11756 = _10363 * 76u;
                    uint _11757 = _11756 + 72u;
                    uint _11766 = tbl_13;
                    bool _11768 = (_11766 >> 31u) != 0u;
                    uint _11779 = _11768 ? (_11766 << 4u) : ld_1;
                    uint _11780 = _11757 + _11779;
                    uint _11783 = min((_11768 ? HEAP_VIEW_SLOT : _11766), NULL_SLOT);
                    uint _11791 = heap_bab(_11783).Load(min(((_11780 < _11779) ? _11757 : _11780), 2147483584u));
                    float _11792 = asfloat(_11755);
                    precise float _841 = 0.0039215688593685626983642578125f * _11792;
                    float _11794 = (_841);
                    float _11796 = float(_11791 & 255u);
                    precise float _842 = _11794 * _11796;
                    float _11800 = (_842);
                    uint _11881;
                    uint _11882;
                    uint _11883;
                    uint _11884;
                    uint _11885;
                    uint _11886;
                    uint _11887;
                    uint _11888;
                    uint _11889;
                    uint _11890;
                    uint _11891;
                    uint _11892;
                    uint _11893;
                    uint _11894;
                    uint _11895;
                    uint _11896;
                    uint _11897;
                    uint _11898;
                    uint _11899;
                    uint _11900;
                    uint _11901;
                    uint _11902;
                    uint _11903;
                    uint _11904;
                    if (0.00999999977648258209228515625f < _11800)
                    {
                        uint _11805 = _4666 + 48u;
                        uint _11806 = _11805 + _4689;
                        uint _11815 = _11756 + 32u;
                        uint _11816 = _11815 + _11779;
                        uint _11824 = heap_bab(_11783).Load(min(((_11816 < _11779) ? _11815 : _11816), 2147483584u));
                        float _11827 = float((_11791 >> 8u) & 255u);
                        float _11831 = sqrt(_11594);
                        float _843 = 0.0039215688593685626983642578125f * _11827;
                        float _11833 = (_843);
                        float _11836 = sqrt(_11709);
                        float _844 = _11833 * _11594;
                        float _845 = _11833 * _11709;
                        float _11846 = sqrt(_11602);
                        float _846 = _11833 * _11602;
                        float _847 = (-0.0f) - _11831;
                        precise float _848 = (-0.0f) - _11836;
                        float _849 = (-0.0f) - _11846;
                        float _11866 = asfloat((1u == (1u & (heap_bab(_4693).Load(min(((_11806 < _4689) ? _11805 : _11806), 2147483584u)) >> 4u))) ? 1065353216u : 0u);
                        float _11868 = mad(_11866, mad(0.0039215688593685626983642578125f, float((_11824 >> 8u) & 255u), _848), _11836);
                        _11881 = _11348;
                        _11882 = _11734;
                        _11883 = _11350;
                        _11884 = _11732;
                        _11885 = _11352;
                        _11886 = _11353;
                        _11887 = _11354;
                        _11888 = _11355;
                        _11889 = _11598;
                        _11890 = asuint(mad(mad(_11866, mad(0.0039215688593685626983642578125f, float((_11824 >> 16u) & 255u), _849), _11846), _11800, asfloat(_9949)));
                        _11891 = asuint(mad(_11868, _11800, asfloat(_9951)));
                        _11892 = _11605;
                        _11893 = asuint((_844));
                        _11894 = asuint((_845));
                        _11895 = asuint(mad(mad(_11866, mad(0.0039215688593685626983642578125f, float(_11824 & 255u), _847), _11831), _11800, asfloat(_9954)));
                        _11896 = asuint((_846));
                        _11897 = _11372;
                        _11898 = _11363;
                        _11899 = _11369;
                        _11900 = asuint(mad(0.007843137718737125396728515625f, float((_11791 >> 16u) & 255u), -1.0f));
                        _11901 = _11365;
                        _11902 = _11601;
                        _11903 = asuint(_11868);
                        _11904 = 8u;
                    }
                    else
                    {
                        _11881 = _11348;
                        _11882 = _11734;
                        _11883 = _11350;
                        _11884 = _11732;
                        _11885 = _11352;
                        _11886 = _11353;
                        _11887 = _11354;
                        _11888 = _11355;
                        _11889 = _11598;
                        _11890 = _9949;
                        _11891 = _9951;
                        _11892 = _11605;
                        _11893 = asuint(_11594);
                        _11894 = asuint(_11709);
                        _11895 = _9954;
                        _11896 = asuint(_11602);
                        _11897 = _11372;
                        _11898 = _11363;
                        _11899 = _11369;
                        _11900 = _9961;
                        _11901 = _11365;
                        _11902 = _11601;
                        _11903 = asuint(_835);
                        _11904 = _9963;
                    }
                    _11906 = _11881;
                    _11907 = _11882;
                    _11908 = _11883;
                    _11909 = _11884;
                    _11910 = _11885;
                    _11911 = _11886;
                    _11912 = _11887;
                    _11913 = _11888;
                    _11914 = _11889;
                    _11915 = _11890;
                    _11916 = _11891;
                    _11917 = _11892;
                    _11918 = _11893;
                    _11919 = _11894;
                    _11920 = _11895;
                    _11921 = _11896;
                    _11922 = _11897;
                    _11923 = _11898;
                    _11924 = _11899;
                    _11925 = _11900;
                    _11926 = _11901;
                    _11927 = _11902;
                    _11928 = _11903;
                    _11929 = _11904;
                }
                else
                {
                    _11906 = _11348;
                    _11907 = _11349;
                    _11908 = _11350;
                    _11909 = _11351;
                    _11910 = _11352;
                    _11911 = _11353;
                    _11912 = _11354;
                    _11913 = _11355;
                    _11914 = _11356;
                    _11915 = _9949;
                    _11916 = _9951;
                    _11917 = _11358;
                    _11918 = _11359;
                    _11919 = _11360;
                    _11920 = _9954;
                    _11921 = _11361;
                    _11922 = _11372;
                    _11923 = _11363;
                    _11924 = _11369;
                    _11925 = _9961;
                    _11926 = _11365;
                    _11927 = _11366;
                    _11928 = asuint(_11550);
                    _11929 = _9963;
                }
                _11930 = _11906;
                _11931 = _11907;
                _11932 = _11908;
                _11933 = _11909;
                _11934 = _11910;
                _11935 = _11911;
                _11936 = _11912;
                _11937 = _11913;
                _11938 = _11914;
                _11939 = _11915;
                _11940 = _11916;
                _11941 = _11917;
                _11942 = _11918;
                _11943 = _11919;
                _11944 = _11920;
                _11945 = _11921;
                _11946 = _11922;
                _11947 = _11923;
                _11948 = _11924;
                _11949 = _11925;
                _11950 = _11926;
                _11951 = _11927;
                _11952 = _11928;
                _11953 = _11929;
            }
            else
            {
                _11930 = _11348;
                _11931 = _11349;
                _11932 = _11350;
                _11933 = _11351;
                _11934 = _11352;
                _11935 = _11353;
                _11936 = _11354;
                _11937 = _11355;
                _11938 = _11356;
                _11939 = _9949;
                _11940 = _9951;
                _11941 = _11358;
                _11942 = _11359;
                _11943 = _11360;
                _11944 = _9954;
                _11945 = _11361;
                _11946 = _11372;
                _11947 = _11363;
                _11948 = _11369;
                _11949 = _9961;
                _11950 = _11365;
                _11951 = _11366;
                _11952 = _11367;
                _11953 = _9963;
            }
            _11955 = _11930;
            _11956 = _11931;
            _11957 = _11932;
            _11958 = _11933;
            _11959 = _11934;
            _11960 = _11935;
            _11961 = _11936;
            _11962 = _11937;
            _11963 = _11938;
            _11964 = _11939;
            _11965 = _11940;
            _11966 = _11941;
            _11967 = _11942;
            _11968 = _11943;
            _11969 = _11944;
            _11970 = _11945;
            _11971 = _11946;
            _11972 = _11947;
            _11973 = _11948;
            _11974 = _11949;
            _11975 = _11950;
            _11976 = _11951;
            _11977 = _11952;
            _11978 = _11953;
        }
        else
        {
            _11955 = _11348;
            _11956 = _11349;
            _11957 = _11350;
            _11958 = _11351;
            _11959 = _11352;
            _11960 = _11353;
            _11961 = _11354;
            _11962 = _11355;
            _11963 = _11356;
            _11964 = _9949;
            _11965 = _9951;
            _11966 = _11358;
            _11967 = _11359;
            _11968 = _11360;
            _11969 = _9954;
            _11970 = _11361;
            _11971 = _11372;
            _11972 = _11363;
            _11973 = _11369;
            _11974 = _9961;
            _11975 = _11365;
            _11976 = _11366;
            _11977 = _11367;
            _11978 = _9963;
        }
        _11980 = _11955;
        _11981 = _11956;
        _11982 = _11957;
        _11983 = _11958;
        _11984 = _11959;
        _11985 = _11960;
        _11986 = _11961;
        _11987 = _11962;
        _11988 = _11963;
        _11989 = _11964;
        _11990 = _11965;
        _11991 = _11966;
        _11992 = _11967;
        _11993 = _11968;
        _11994 = _11969;
        _11995 = _11970;
        _11996 = _11971;
        _11997 = _11972;
        _11998 = _11973;
        _11999 = _11974;
        _12000 = _11975;
        _12001 = _11976;
        _12002 = _11977;
        _12003 = _11978;
    }
    uint _12004 = _1994 & 1024u;
    uint _12130;
    uint _12131;
    uint _12132;
    uint _12133;
    if (_12004 != 0u)
    {
        _12130 = 0u;
        _12131 = 1065353216u;
        _12132 = 0u;
        _12133 = _12003;
    }
    else
    {
        bool _12011 = 0.0f < asfloat(_9950);
        uint _12126;
        uint _12127;
        uint _12128;
        uint _12129;
        if ((0.0f < asfloat(_9947)) ? false : (!_12011))
        {
            _12126 = 0u;
            _12127 = 1065353216u;
            _12128 = 0u;
            _12129 = _12003;
        }
        else
        {
            uint _12019 = _4648 + _9972;
            uint _12021 = (_2155 * 1580u) + 956u;
            uint _12032 = tbl_11;
            bool _12034 = (_12032 >> 31u) != 0u;
            uint _12048 = _12034 ? (_12032 << 4u) : ld_0;
            uint _12049 = _12021 + _12048;
            uint _12058 = (((_12019 << 1u) + _12019) * 76u) + 44u;
            uint _12067 = tbl_13;
            bool _12069 = (_12067 >> 31u) != 0u;
            uint _12080 = _12069 ? (_12067 << 4u) : ld_1;
            uint _12081 = _12058 + _12080;
            uint _12092 = heap_bab(min((_12069 ? HEAP_VIEW_SLOT : _12067), NULL_SLOT)).Load(min(((_12081 < _12080) ? _12058 : _12081), 2147483584u));
            float _12095 = mad(asfloat(heap_bab(min((_12034 ? HEAP_VIEW_SLOT : _12032), NULL_SLOT)).Load(min(((_12049 < _12048) ? _12021 : _12049), 2147483584u))), spvUnpackHalf2x16(_12092).x, 0.0f);
            float _12099 = asfloat(_2863);
            precise float _850 = _12095 * _12099;
            float _12104 = asfloat(_2862);
            precise float _851 = _12095 * _12104;
            float4 _12115 = heap_tex2darray(min(min(((heap_bab(_1888).Load(min(((_2062 < _1899) ? _1834 : _2062), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_2203), float3((_850), (_851), float((_12092 >> 24u) & 255u)));
            _12126 = uint(_12011);
            _12127 = asuint(mad(_12115.x, 2.0f, -1.0f));
            _12128 = asuint(mad(_12115.y, 2.0f, -1.0f));
            _12129 = _12011 ? (4u | _12003) : _12003;
        }
        _12130 = _12126;
        _12131 = _12127;
        _12132 = _12128;
        _12133 = _12129;
    }
    float _12135 = asfloat(_9969);
    bool _12136 = 0.0f < _12135;
    bool _12137 = (_1994 & 128u) == 0u;
    uint _13940;
    uint _13941;
    uint _13942;
    uint _13943;
    uint _13944;
    if (_12137 ? (!_12136) : true)
    {
        _13940 = _11981;
        _13941 = _11983;
        _13942 = _11991;
        _13943 = _12002;
        _13944 = _12133;
    }
    else
    {
        uint _12143 = _2155 * 1580u;
        float _12145 = log2(asfloat(_12001));
        uint _12146 = _12143 + 96u;
        uint _12147 = _12143 + 124u;
        uint _12156 = tbl_11;
        bool _12158 = (_12156 >> 31u) != 0u;
        uint _12161 = min((_12158 ? HEAP_VIEW_SLOT : _12156), NULL_SLOT);
        uint _12172 = _12158 ? (_12156 << 4u) : ld_0;
        uint _12173 = _12146 + _12172;
        float _12180 = asfloat(heap_bab(_12161).Load(min(((_12173 < _12172) ? _12146 : _12173), 2147483584u)));
        uint _12181 = _12147 + _12172;
        precise float _852 = _12180 * _12145;
        float _12194 = exp2((_852));
        uint _12214;
        if (asfloat(heap_bab(_12161).Load(min(((_12181 < _12172) ? _12147 : _12181), 2147483584u))) < _12194)
        {
            uint _12200 = _12143 + 152u;
            uint _12201 = _12200 + _12172;
            _12214 = ((heap_bab(_12161).Load(min(((_12201 < _12172) ? _12200 : _12201), 2147483584u)) == 0u) && (_12137 && _12136)) ? asuint(_12194) : 1065353216u;
        }
        else
        {
            _12214 = 0u;
        }
        float _12215 = asfloat(_9970);
        precise float _853 = _12215 * _12215;
        uint _12216 = asuint(_853);
        uint _12217 = _12143 + 956u;
        uint _12218 = _12217 + _12172;
        float _12225 = asfloat(heap_bab(_12161).Load(min(((_12218 < _12172) ? _12217 : _12218), 2147483584u)));
        float _854 = rcp(((((953267991u | _12216) & 2147483647u) == 0u) ? asfloat(953267991u & _12216) : max(9.9999997473787516355514526367188e-05f, _853)));
        precise float _855 = 7698.00439453125f * _854;
        float _12234 = (_855);
        uint _12235 = asuint(_12234);
        float _12236 = mad(_12225, TEXCOORD.z, 256.0f);
        uint _12237 = asuint(_12236);
        float _12248 = mad(_12225, TEXCOORD.w, 256.0f);
        uint _12249 = asuint(_12248);
        uint _12259 = tbl_14;
        bool _12261 = (_12259 >> 31u) != 0u;
        uint _12264 = min((_12261 ? HEAP_VIEW_SLOT : _12259), NULL_SLOT);
        uint _12275 = _12261 ? (_12259 << 4u) : ld_8;
        uint _12276 = 1656u + _12275;
        float _12283 = asfloat(heap_bab(_12264).Load(min(((_12276 < _12275) ? 1656u : _12276), 2147483584u)));
        uint _12285 = QuadReadLaneAt(_12249, 0u);
        precise float _856 = ddx(_12236);
        precise float _857 = ddy(_12236);
        float _858 = rcp(float(uint(ceil(sqrt((((1065353216u | _12235) & 2147483647u) == 0u) ? asfloat(1065353216u & _12235) : max(1.0f, _12234))))));
        precise float _859 = ddx(_12248);
        precise float _860 = ddy(_12248);
        precise float _861 = abs(_856) + abs(_857);
        precise float _862 = abs(_860) + abs(_859);
        float _863 = rcp(_858);
        precise float _864 = _862 * _863;
        float _12306 = (_864);
        uint _12307 = asuint(_12306);
        precise float _865 = _861 * _863;
        float _12310 = (_865);
        uint _12311 = asuint(_12310);
        float _12318 = (((_12311 | _12307) & 2147483647u) == 0u) ? asfloat(_12311 & _12307) : max(_12310, _12306);
        precise float _866 = _12135 * _12135;
        precise float _867 = _12283 * _12318;
        float _12322 = (_867);
        uint _12323 = asuint(_12322);
        float _12331 = log2((((953267991u | _12323) & 2147483647u) == 0u) ? asfloat(953267991u & _12323) : max(9.9999997473787516355514526367188e-05f, _12322));
        float _12336 = ((asuint(_12331) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _12331);
        precise float _868 = _866 * _12135;
        float _12341 = (_868);
        uint _12342 = asuint(_12341);
        float _12343 = asfloat(_9968);
        precise float _869 = _12343 * _12343;
        uint _12344 = asuint(_869);
        bool _12345 = 9.9999997473787516355514526367188e-05f > _12336;
        uint _12852;
        uint _12853;
        uint _12854;
        uint _12855;
        uint _12856;
        uint _12857;
        uint _12858;
        uint _12859;
        uint _12860;
        uint _12861;
        if (_12345)
        {
            precise float _870 = _12248 * _863;
            float _12351 = (_870);
            precise float _871 = _12236 * _863;
            float _12354 = (_871);
            float _12355 = floor(_12351);
            float _12356 = floor(_12354);
            float _12357 = frac(_12351);
            float _12359 = (_12357 >= 1.0f) ? 0.999999940395355224609375f : _12357;
            float _12360 = frac(_12354);
            float _12362 = (_12360 >= 1.0f) ? 0.999999940395355224609375f : _12360;
            precise float _872 = (-1.0f) + _12355;
            precise float _873 = (-1.0f) + _12356;
            uint _12363 = uint(_12356);
            precise float _874 = 1.0f + _12356;
            uint _12364 = uint(_12355);
            uint _12365 = uint(_872);
            uint _12366 = uint(_873);
            uint _12370 = (12616645u * ((_12363 << 8u) >> 8u)) + 1013904223u;
            uint _12371 = uint(_874);
            uint _12375 = (12616645u * ((_12364 << 8u) >> 8u)) + 1013904223u;
            uint _12379 = (12616645u * ((_12365 << 8u) >> 8u)) + 1013904223u;
            uint _12383 = (12616645u * ((_12366 << 8u) >> 8u)) + 1013904223u;
            precise float _875 = (-1.0f) - _12359;
            uint _12387 = (12616645u * ((_12371 << 8u) >> 8u)) + 1013904223u;
            uint _12390 = 12616645u * ((_12375 << 8u) >> 8u);
            uint _12391 = _12390 + _12370;
            uint _12394 = 12616645u * ((_12379 << 8u) >> 8u);
            uint _12395 = _12394 + _12370;
            uint _12396 = _12394 + _12383;
            uint _12397 = _12390 + _12383;
            uint _12398 = _12394 + _12387;
            uint _12403 = (12616645u * ((_12395 << 8u) >> 8u)) + _12379;
            uint _12407 = (12616645u * ((_12396 << 8u) >> 8u)) + _12379;
            uint _12413 = (12616645u * ((_12398 << 8u) >> 8u)) + _12379;
            uint _12417 = (12616645u * ((_12391 << 8u) >> 8u)) + _12375;
            uint _12423 = (_12407 >> 12u) ^ _12407;
            uint _12425 = (_12403 >> 12u) ^ _12403;
            uint _12427 = (_12413 >> 12u) ^ _12413;
            uint _12431 = (12616645u * ((_12423 << 8u) >> 8u)) + ((_12396 >> 12u) ^ _12396);
            uint _12435 = (12616645u * ((_12397 << 8u) >> 8u)) + _12375;
            uint _12439 = (12616645u * ((_12425 << 8u) >> 8u)) + ((_12395 >> 12u) ^ _12395);
            precise float _876 = (-1.0f) - _12362;
            uint _12444 = (12616645u * ((_12431 << 8u) >> 8u)) + _12423;
            uint _12450 = (12616645u * ((_12439 << 8u) >> 8u)) + _12425;
            uint _12454 = (12616645u * ((_12427 << 8u) >> 8u)) + ((_12398 >> 12u) ^ _12398);
            uint _12462 = (_12435 >> 12u) ^ _12435;
            uint _12470 = (12616645u * ((_12454 << 8u) >> 8u)) + _12427;
            float _12472 = mad(5.9604644775390625e-08f, float((16777215u & _12444) ^ (_12444 >> 12u)), _875);
            float _12477 = mad(5.9604644775390625e-08f, float((16777215u & _12431) ^ (_12431 >> 12u)), _876);
            precise float _877 = _12472 * _12472;
            float _12482 = mad(_12477, _12477, _877);
            float _12484 = mad(5.9604644775390625e-08f, float((16777215u & _12450) ^ (_12450 >> 12u)), _875);
            precise float _878 = 1.0f - _12362;
            uint _12491 = (12616645u * ((_12462 << 8u) >> 8u)) + ((_12397 >> 12u) ^ _12397);
            precise float _879 = (-0.0f) - _12362;
            float _12494 = mad(5.9604644775390625e-08f, float((16777215u & _12439) ^ (_12439 >> 12u)), _879);
            precise float _880 = _12484 * _12484;
            uint _12498 = (12616645u * ((_12491 << 8u) >> 8u)) + _12462;
            float _12499 = mad(5.9604644775390625e-08f, float((16777215u & _12470) ^ (_12470 >> 12u)), _875);
            float _12501 = mad(_12494, _12494, _880);
            bool _12503 = _12137 && _12136;
            bool _12504 = (1.0f >= _12482) && _12503;
            uint _12505 = _12504 ? asuint(_12482) : 1065353216u;
            float _12508 = mad(5.9604644775390625e-08f, float((16777215u & _12454) ^ (_12454 >> 12u)), _878);
            precise float _881 = _12499 * _12499;
            bool _12510 = _12501 <= asfloat(_12505);
            float _12515 = mad(_12508, _12508, _881);
            bool _12517 = _12510 && _12503;
            uint _12518 = _12517 ? asuint(_12501) : _12505;
            uint _12520 = (_12417 >> 12u) ^ _12417;
            uint _12522 = _12390 + _12387;
            bool _12524 = _12515 <= asfloat(_12518);
            uint _12528 = (12616645u * ((_12520 << 8u) >> 8u)) + ((_12391 >> 12u) ^ _12391);
            precise float _882 = (-0.0f) - _12359;
            float _12530 = mad(5.9604644775390625e-08f, float((16777215u & _12498) ^ (_12498 >> 12u)), _882);
            bool _12531 = _12524 && _12503;
            uint _12532 = _12531 ? asuint(_12515) : _12518;
            uint _12536 = (12616645u * ((_12522 << 8u) >> 8u)) + _12375;
            uint _12540 = (12616645u * ((_12528 << 8u) >> 8u)) + _12520;
            float _12541 = mad(5.9604644775390625e-08f, float((16777215u & _12491) ^ (_12491 >> 12u)), _876);
            precise float _883 = _12530 * _12530;
            precise float _884 = 1.0f + _12355;
            uint _12547 = (_12536 >> 12u) ^ _12536;
            uint _12548 = uint(_884);
            uint _12555 = (12616645u * ((_12547 << 8u) >> 8u)) + ((_12522 >> 12u) ^ _12522);
            uint _12559 = (12616645u * ((_12548 << 8u) >> 8u)) + 1013904223u;
            float _12560 = mad(_12541, _12541, _883);
            uint _12567 = (12616645u * ((_12555 << 8u) >> 8u)) + _12547;
            float _12572 = mad(5.9604644775390625e-08f, float((16777215u & _12540) ^ (_12540 >> 12u)), _882);
            uint _12578 = 12616645u * ((_12559 << 8u) >> 8u);
            uint _12579 = _12578 + _12383;
            bool _12581 = (_12560 <= asfloat(_12532)) && _12503;
            uint _12582 = _12581 ? asuint(_12560) : _12532;
            uint _12588 = (12616645u * ((_12579 << 8u) >> 8u)) + _12559;
            float _12589 = mad(5.9604644775390625e-08f, float((16777215u & _12528) ^ (_12528 >> 12u)), _879);
            precise float _885 = _12572 * _12572;
            float _12594 = mad(_12589, _12589, _885);
            float _12596 = mad(5.9604644775390625e-08f, float((16777215u & _12567) ^ (_12567 >> 12u)), _882);
            uint _12598 = (_12588 >> 12u) ^ _12588;
            bool _12600 = _12594 <= asfloat(_12582);
            precise float _886 = _12596 * _12596;
            float _12602 = mad(5.9604644775390625e-08f, float((16777215u & _12555) ^ (_12555 >> 12u)), _878);
            uint _12604 = _12578 + _12370;
            bool _12605 = _12600 && _12503;
            uint _12606 = _12605 ? asuint(_12594) : _12582;
            uint _12610 = (12616645u * ((_12598 << 8u) >> 8u)) + ((_12579 >> 12u) ^ _12579);
            float _12611 = mad(_12602, _12602, _886);
            uint _12617 = (12616645u * ((_12604 << 8u) >> 8u)) + _12559;
            uint _12622 = (12616645u * ((_12610 << 8u) >> 8u)) + _12598;
            bool _12624 = _12611 <= asfloat(_12606);
            uint _12625 = _12578 + _12387;
            bool _12631 = _12624 && _12503;
            uint _12632 = _12631 ? asuint(_12611) : _12606;
            uint _12634 = (_12617 >> 12u) ^ _12617;
            uint _12638 = (12616645u * ((_12625 << 8u) >> 8u)) + _12559;
            uint _12645 = (12616645u * ((_12634 << 8u) >> 8u)) + ((_12604 >> 12u) ^ _12604);
            precise float _887 = 1.0f - _12359;
            uint _12652 = (12616645u * ((_12645 << 8u) >> 8u)) + _12634;
            uint _12653 = (_12638 >> 12u) ^ _12638;
            uint _12660 = (12616645u * ((_12653 << 8u) >> 8u)) + ((_12625 >> 12u) ^ _12625);
            float _12661 = mad(5.9604644775390625e-08f, float((16777215u & _12622) ^ (_12622 >> 12u)), _887);
            float _12664 = mad(5.9604644775390625e-08f, float((16777215u & _12610) ^ (_12610 >> 12u)), _876);
            precise float _888 = _12661 * _12661;
            uint _12669 = (12616645u * ((_12660 << 8u) >> 8u)) + _12653;
            float _12672 = mad(_12664, _12664, _888);
            float _12677 = mad(5.9604644775390625e-08f, float((16777215u & _12652) ^ (_12652 >> 12u)), _887);
            float _12683 = mad(5.9604644775390625e-08f, float((16777215u & _12645) ^ (_12645 >> 12u)), _879);
            precise float _889 = _12677 * _12677;
            uint _12686 = _12605 ? _12363 : (_12581 ? _12366 : (_12531 ? _12371 : (_12517 ? _12363 : (_12504 ? _12366 : 0u))));
            bool _12687 = (_12672 <= asfloat(_12632)) && _12503;
            uint _12688 = _12687 ? asuint(_12672) : _12632;
            float _12689 = mad(_12683, _12683, _889);
            float _12692 = mad(5.9604644775390625e-08f, float((16777215u & _12669) ^ (_12669 >> 12u)), _887);
            bool _12698 = _12689 <= asfloat(_12688);
            float _12699 = mad(5.9604644775390625e-08f, float((16777215u & _12660) ^ (_12660 >> 12u)), _878);
            precise float _890 = _12692 * _12692;
            bool _12701 = _12698 && _12503;
            bool _12706 = mad(_12699, _12699, _890) <= asfloat(_12701 ? asuint(_12689) : _12688);
            uint _12722 = (12616645u * ((((_12706 ? _12503 : (_12698 ? _12503 : _12687)) ? _12548 : ((_12624 ? _12503 : (_12600 ? _12503 : _12581)) ? _12364 : ((_12524 ? _12503 : (_12510 ? _12503 : _12504)) ? _12365 : 0u))) << 8u) >> 8u)) + 1013904223u;
            uint _12726 = (((_12722 << 8u) >> 8u) * 4910730u) + ((12616645u * ((((_12706 && _12503) ? _12371 : (_12701 ? _12363 : (_12687 ? _12366 : (_12631 ? _12371 : _12686)))) << 8u) >> 8u)) + 1013904223u);
            uint _12728 = (_12726 << 8u) >> 8u;
            uint _12730 = (_12728 * 4910730u) + _12722;
            uint _12735 = (_12728 * ((_12730 << 8u) >> 8u)) + 3125472906u;
            uint _12739 = (_12730 >> 12u) ^ _12730;
            uint _12740 = (_12735 >> 12u) ^ _12735;
            uint _12744 = (_12740 << 8u) >> 8u;
            uint _12746 = (((_12739 << 8u) >> 8u) * _12744) + ((_12726 >> 12u) ^ _12726);
            float _12748 = float(16777215u & _12746);
            uint _12750 = (_12746 << 8u) >> 8u;
            uint _12752 = (_12750 * _12744) + _12739;
            precise float _891 = 5.9604644775390625e-08f * _12748;
            float _12754 = (_891);
            uint _12842;
            uint _12843;
            uint _12844;
            uint _12845;
            uint _12846;
            uint _12847;
            uint _12848;
            uint _12849;
            uint _12850;
            uint _12851;
            if (_12754 < _12341)
            {
                uint _12760 = 1660u + _12275;
                float _12767 = asfloat(ld_10);
                uint _12768 = 1664u + _12275;
                float _12775 = asfloat(ld_11);
                precise float _892 = _869 * _869;
                precise float _893 = _892 * 0.5f;
                uint _12783 = 997534056u | asuint(_893);
                float _12788 = float(16777215u & _12752);
                precise float _894 = (-0.0f) - (((_12783 & 2147483647u) == 0u) ? asfloat(_12783) : min(0.00374087132513523101806640625f, _893));
                precise float _895 = 5.9604644775390625e-08f * _12788;
                float _12792 = (_895);
                precise float _896 = _12775 * _869;
                precise float _897 = 1.0f - _12767;
                float _12799 = mad(_12767, clamp((_896), 0.0f, 1.0f), _897);
                precise float _898 = (-1.0f) + sqrt(mad(_869, _869, _894));
                precise float _899 = _12792 * _12799;
                float _12805 = float(16777215u & ((_12750 * ((_12752 << 8u) >> 8u)) + _12740));
                precise float _900 = (-0.0f) - _12792;
                float _12806 = mad(_900, _12799, 1.0f);
                precise float _901 = 5.9604644775390625e-08f * _12805;
                float _902 = rcp(mad((_899), _898, 1.0f));
                precise float _903 = (-0.0f) - trunc((_901));
                float _12812 = mad(5.9604644775390625e-08f, _12805, _903);
                precise float _904 = (-0.0f) - _12806;
                precise float _905 = _904 * _902;
                precise float _906 = ((_905)) + 1.0f;
                precise float _907 = _12812 - round(_12812);
                float _12820 = (_12812 == 0.0f) ? _12812 : _907;
                precise float _908 = _12820 * 6.283185482025146484375f;
                float _12822 = abs(_12820);
                float _12824 = (_12822 == 0.25f) ? 0.0f : cos(_908);
                float _12826 = sqrt(clamp(_906, 0.0f, 1.0f));
                float _12830 = (_12822 == 0.5f) ? 0.0f : sin(_908);
                precise float _909 = _12824 * _12826;
                precise float _910 = _12830 * _12826;
                _12842 = asuint(_12826);
                _12843 = asuint(_12830);
                _12844 = asuint(_12824);
                _12845 = asuint(_12806);
                _12846 = _12752;
                _12847 = asuint(_12788);
                _12848 = 1065353216u;
                _12849 = asuint((_910));
                _12850 = asuint((_909));
                _12851 = _12686;
            }
            else
            {
                _12842 = _12342;
                _12843 = _12344;
                _12844 = _12740;
                _12845 = _12746;
                _12846 = _12752;
                _12847 = asuint(_12754);
                _12848 = 0u;
                _12849 = 0u;
                _12850 = 0u;
                _12851 = _12686;
            }
            _12852 = _12842;
            _12853 = _12843;
            _12854 = _12844;
            _12855 = _12845;
            _12856 = _12846;
            _12857 = _12847;
            _12858 = _12848;
            _12859 = _12849;
            _12860 = _12850;
            _12861 = _12851;
        }
        else
        {
            _12852 = _12342;
            _12853 = _12344;
            _12854 = _12249;
            _12855 = _12237;
            _12856 = asuint(_858);
            _12857 = asuint(_12336);
            _12858 = asuint(_863);
            _12859 = asuint(_859);
            _12860 = _12285;
            _12861 = _9968;
        }
        uint _13922;
        uint _13923;
        uint _13924;
        uint _13925;
        if (_12345)
        {
            _13922 = _11991;
            _13923 = _12858;
            _13924 = _12859;
            _13925 = _12860;
        }
        else
        {
            float _12865 = asfloat(_12857);
            precise float _911 = (-0.0f) - _12865;
            float _12866 = exp2(_911);
            float _12867 = asfloat(_11991);
            float _912 = _12867 * _12867;
            float _12868 = asfloat(_12853);
            float _12869 = asfloat(_12852);
            float _913 = _12868 * _12869;
            float _914 = 1.0f - _12866;
            float _12875 = asfloat(_12861);
            precise float _915 = _12866 * _12875;
            float _12879 = (_915);
            uint _12881 = asuint(sqrt(mad((_913), _914, _912)));
            precise float _916 = _12879 * _12879;
            uint _13918;
            uint _13919;
            uint _13920;
            uint _13921;
            if (9.9999997473787516355514526367188e-05f <= _916)
            {
                float _12886 = floor(_12865);
                float _12887 = frac(_12865);
                float _12889 = (_12887 >= 1.0f) ? 0.999999940395355224609375f : _12887;
                float _12890 = exp2(_12886);
                float _12891 = asfloat(_12856);
                precise float _917 = _12890 * _12891;
                float _918 = rcp(((_917)));
                float _12896 = asfloat(_12855);
                precise float _919 = _12896 * _918;
                float _12900 = (_919);
                float _12901 = asfloat(_12854);
                precise float _920 = _12901 * _918;
                float _12904 = (_920);
                float _12905 = floor(_12900);
                float _12906 = floor(_12904);
                float _12907 = frac(_12904);
                float _12909 = (_12907 >= 1.0f) ? 0.999999940395355224609375f : _12907;
                float _12910 = frac(_12900);
                float _12912 = (_12910 >= 1.0f) ? 0.999999940395355224609375f : _12910;
                precise float _921 = (-1.0f) + _12905;
                precise float _922 = (-1.0f) + _12906;
                uint _12913 = uint(_12905);
                precise float _923 = 1.0f + _12905;
                uint _12914 = uint(_12906);
                uint _12915 = uint(_921);
                uint _12916 = uint(_922);
                uint _12920 = (12616645u * ((_12913 << 8u) >> 8u)) + 1013904223u;
                uint _12921 = uint(_923);
                uint _12925 = (12616645u * ((_12914 << 8u) >> 8u)) + 1013904223u;
                uint _12929 = (12616645u * ((_12915 << 8u) >> 8u)) + 1013904223u;
                uint _12933 = (12616645u * ((_12916 << 8u) >> 8u)) + 1013904223u;
                precise float _924 = (-1.0f) - _12909;
                uint _12937 = (12616645u * ((_12921 << 8u) >> 8u)) + 1013904223u;
                uint _12940 = 12616645u * ((_12925 << 8u) >> 8u);
                uint _12941 = _12940 + _12920;
                uint _12942 = _12940 + _12929;
                uint _12945 = 12616645u * ((_12933 << 8u) >> 8u);
                uint _12946 = _12945 + _12929;
                uint _12947 = _12945 + _12920;
                uint _12948 = _12940 + _12937;
                uint _12953 = (12616645u * ((_12941 << 8u) >> 8u)) + _12925;
                uint _12957 = (12616645u * ((_12946 << 8u) >> 8u)) + _12933;
                uint _12959 = _12945 + _12937;
                uint _12966 = (12616645u * ((_12947 << 8u) >> 8u)) + _12933;
                uint _12970 = (12616645u * ((_12942 << 8u) >> 8u)) + _12925;
                uint _12975 = (12616645u * ((_12948 << 8u) >> 8u)) + _12925;
                uint _12977 = (_12957 >> 12u) ^ _12957;
                uint _12984 = (12616645u * ((_12959 << 8u) >> 8u)) + _12933;
                uint _12988 = (12616645u * ((_12977 << 8u) >> 8u)) + ((_12946 >> 12u) ^ _12946);
                uint _12990 = (_12966 >> 12u) ^ _12966;
                uint _12996 = (12616645u * ((_12988 << 8u) >> 8u)) + _12977;
                uint _13001 = (12616645u * ((_12990 << 8u) >> 8u)) + ((_12947 >> 12u) ^ _12947);
                precise float _925 = (-1.0f) - _12912;
                uint _13002 = (_12970 >> 12u) ^ _12970;
                uint _13005 = (_12984 >> 12u) ^ _12984;
                uint _13011 = (12616645u * ((_13001 << 8u) >> 8u)) + _12990;
                uint _13016 = (12616645u * ((_13005 << 8u) >> 8u)) + ((_12959 >> 12u) ^ _12959);
                float _13024 = mad(5.9604644775390625e-08f, float((16777215u & _12996) ^ (_12996 >> 12u)), _924);
                uint _13029 = (12616645u * ((_13016 << 8u) >> 8u)) + _13005;
                float _13036 = mad(5.9604644775390625e-08f, float((16777215u & _12988) ^ (_12988 >> 12u)), _925);
                precise float _926 = _13024 * _13024;
                uint _13042 = (12616645u * ((_13002 << 8u) >> 8u)) + ((_12942 >> 12u) ^ _12942);
                uint _13044 = (_12975 >> 12u) ^ _12975;
                float _13045 = mad(5.9604644775390625e-08f, float((16777215u & _13011) ^ (_13011 >> 12u)), _924);
                float _13049 = mad(_13036, _13036, _926);
                uint _13051 = (_12953 >> 12u) ^ _12953;
                uint _13055 = (12616645u * ((_13042 << 8u) >> 8u)) + _13002;
                precise float _927 = 1.0f - _12912;
                precise float _928 = (-0.0f) - _12912;
                float _13059 = mad(5.9604644775390625e-08f, float((16777215u & _13001) ^ (_13001 >> 12u)), _928);
                precise float _929 = _13045 * _13045;
                uint _13063 = (12616645u * ((_13051 << 8u) >> 8u)) + ((_12941 >> 12u) ^ _12941);
                float _13064 = mad(5.9604644775390625e-08f, float((16777215u & _13029) ^ (_13029 >> 12u)), _924);
                float _13070 = mad(_13059, _13059, _929);
                bool _13072 = _12137 && _12136;
                bool _13073 = (1.0f >= _13049) && _13072;
                uint _13074 = _13073 ? asuint(_13049) : 1065353216u;
                uint _13079 = (12616645u * ((_13063 << 8u) >> 8u)) + _13051;
                float _13081 = mad(5.9604644775390625e-08f, float((16777215u & _13016) ^ (_13016 >> 12u)), _927);
                precise float _930 = _13064 * _13064;
                bool _13083 = _13070 <= asfloat(_13074);
                float _13086 = mad(_13081, _13081, _930);
                bool _13088 = _13083 && _13072;
                uint _13089 = _13088 ? asuint(_13070) : _13074;
                precise float _931 = 1.0f + _12906;
                precise float _932 = (-0.0f) - _12909;
                float _13092 = mad(5.9604644775390625e-08f, float((16777215u & _13055) ^ (_13055 >> 12u)), _932);
                bool _13094 = _13086 <= asfloat(_13089);
                float _13095 = mad(5.9604644775390625e-08f, float((16777215u & _13042) ^ (_13042 >> 12u)), _925);
                uint _13102 = (12616645u * ((_13044 << 8u) >> 8u)) + ((_12948 >> 12u) ^ _12948);
                precise float _933 = _13092 * _13092;
                uint _13104 = uint(_931);
                bool _13105 = _13094 && _13072;
                uint _13106 = _13105 ? asuint(_13086) : _13089;
                uint _13111 = (12616645u * ((_13102 << 8u) >> 8u)) + _13044;
                float _13112 = mad(_13095, _13095, _933);
                float _13114 = mad(5.9604644775390625e-08f, float((16777215u & _13079) ^ (_13079 >> 12u)), _932);
                uint _13118 = (12616645u * ((_13104 << 8u) >> 8u)) + 1013904223u;
                float _13125 = mad(5.9604644775390625e-08f, float((16777215u & _13063) ^ (_13063 >> 12u)), _928);
                precise float _934 = _13114 * _13114;
                uint _13132 = 12616645u * ((_13118 << 8u) >> 8u);
                uint _13133 = _13132 + _12929;
                bool _13134 = (_13112 <= asfloat(_13106)) && _13072;
                uint _13135 = _13134 ? asuint(_13112) : _13106;
                float _13136 = mad(_13125, _13125, _934);
                uint _13143 = (12616645u * ((_13133 << 8u) >> 8u)) + _13118;
                bool _13145 = _13136 <= asfloat(_13135);
                float _13147 = mad(5.9604644775390625e-08f, float((16777215u & _13111) ^ (_13111 >> 12u)), _932);
                uint _13150 = _13132 + _12920;
                float _13151 = mad(5.9604644775390625e-08f, float((16777215u & _13102) ^ (_13102 >> 12u)), _927);
                precise float _935 = _13147 * _13147;
                uint _13153 = (_13143 >> 12u) ^ _13143;
                bool _13155 = _13145 && _13072;
                uint _13156 = _13155 ? asuint(_13136) : _13135;
                float _13157 = mad(_13151, _13151, _935);
                uint _13162 = (12616645u * ((_13150 << 8u) >> 8u)) + _13118;
                uint _13166 = (12616645u * ((_13153 << 8u) >> 8u)) + ((_13133 >> 12u) ^ _13133);
                precise float _936 = 1.0f - _12909;
                bool _13169 = _13157 <= asfloat(_13156);
                uint _13174 = (12616645u * ((_13166 << 8u) >> 8u)) + _13153;
                uint _13176 = _13132 + _12937;
                uint _13181 = (_13162 >> 12u) ^ _13162;
                bool _13182 = _13169 && _13072;
                uint _13183 = _13182 ? asuint(_13157) : _13156;
                uint _13187 = (12616645u * ((_13176 << 8u) >> 8u)) + _13118;
                uint _13193 = (12616645u * ((_13181 << 8u) >> 8u)) + ((_13150 >> 12u) ^ _13150);
                uint _13200 = (12616645u * ((_13193 << 8u) >> 8u)) + _13181;
                uint _13202 = (_13187 >> 12u) ^ _13187;
                float _13204 = mad(5.9604644775390625e-08f, float((16777215u & _13174) ^ (_13174 >> 12u)), _936);
                uint _13210 = (12616645u * ((_13202 << 8u) >> 8u)) + ((_13176 >> 12u) ^ _13176);
                float _13213 = mad(5.9604644775390625e-08f, float((16777215u & _13166) ^ (_13166 >> 12u)), _925);
                precise float _937 = _13204 * _13204;
                uint _13218 = (12616645u * ((_13210 << 8u) >> 8u)) + _13202;
                float _13221 = mad(_13213, _13213, _937);
                float _13229 = mad(5.9604644775390625e-08f, float((16777215u & _13200) ^ (_13200 >> 12u)), _936);
                float _13233 = mad(5.9604644775390625e-08f, float((16777215u & _13193) ^ (_13193 >> 12u)), _928);
                precise float _938 = _13229 * _13229;
                bool _13234 = (_13221 <= asfloat(_13183)) && _13072;
                uint _13235 = _13234 ? asuint(_13221) : _13183;
                float _13239 = mad(_13233, _13233, _938);
                float _13241 = mad(5.9604644775390625e-08f, float((16777215u & _13218) ^ (_13218 >> 12u)), _936);
                bool _13245 = _13239 <= asfloat(_13235);
                precise float _939 = _13241 * _13241;
                float _13246 = mad(5.9604644775390625e-08f, float((16777215u & _13210) ^ (_13210 >> 12u)), _927);
                bool _13248 = _13245 && _13072;
                bool _13256 = mad(_13246, _13246, _939) <= asfloat(_13248 ? asuint(_13239) : _13235);
                uint _13272 = (12616645u * ((((_13256 ? _13072 : (_13245 ? _13072 : _13234)) ? _13104 : ((_13169 ? _13072 : (_13145 ? _13072 : _13134)) ? _12914 : ((_13094 ? _13072 : (_13083 ? _13072 : _13073)) ? _12916 : 0u))) << 8u) >> 8u)) + 1013904223u;
                uint _13276 = (((_13272 << 8u) >> 8u) * 4910730u) + ((12616645u * ((((_13256 && _13072) ? _12921 : (_13248 ? _12913 : (_13234 ? _12915 : (_13182 ? _12921 : (_13155 ? _12913 : (_13134 ? _12915 : (_13105 ? _12921 : (_13088 ? _12913 : (_13073 ? _12915 : 0u))))))))) << 8u) >> 8u)) + 1013904223u);
                uint _13278 = (_13276 << 8u) >> 8u;
                uint _13280 = (_13278 * 4910730u) + _13272;
                uint _13285 = (_13278 * ((_13280 << 8u) >> 8u)) + 3125472906u;
                precise float _940 = 1.0f + _12886;
                uint _13289 = (_13280 >> 12u) ^ _13280;
                uint _13290 = (_13285 >> 12u) ^ _13285;
                uint _13294 = (_13290 << 8u) >> 8u;
                uint _13296 = (((_13289 << 8u) >> 8u) * _13294) + ((_13276 >> 12u) ^ _13276);
                uint _13299 = (_13296 << 8u) >> 8u;
                uint _13301 = (_13299 * _13294) + _13289;
                float _13302 = float(16777215u & _13296);
                precise float _941 = 5.9604644775390625e-08f * _13302;
                uint _13391;
                uint _13392;
                uint _13393;
                uint _13394;
                if (((_941)) < _12869)
                {
                    uint _13309 = 1660u + _12275;
                    float _13316 = asfloat(ld_10);
                    uint _13317 = 1664u + _12275;
                    float _13324 = asfloat(ld_11);
                    precise float _942 = _916 * _916;
                    precise float _943 = _942 * 0.5f;
                    uint _13332 = 997534056u | asuint(_943);
                    float _13337 = float(16777215u & _13301);
                    precise float _944 = (-0.0f) - (((_13332 & 2147483647u) == 0u) ? asfloat(_13332) : min(0.00374087132513523101806640625f, _943));
                    precise float _945 = 5.9604644775390625e-08f * _13337;
                    float _13340 = (_945);
                    precise float _946 = _13324 * _916;
                    precise float _947 = 1.0f - _13316;
                    float _13347 = mad(_13316, clamp((_946), 0.0f, 1.0f), _947);
                    precise float _948 = (-1.0f) + sqrt(mad(_916, _916, _944));
                    precise float _949 = _13340 * _13347;
                    float _13353 = float(16777215u & ((_13299 * ((_13301 << 8u) >> 8u)) + _13290));
                    precise float _950 = (-0.0f) - _13340;
                    float _13354 = mad(_950, _13347, 1.0f);
                    precise float _951 = 5.9604644775390625e-08f * _13353;
                    float _952 = rcp(mad((_949), _948, 1.0f));
                    precise float _953 = (-0.0f) - trunc((_951));
                    float _13359 = mad(5.9604644775390625e-08f, _13353, _953);
                    precise float _954 = (-0.0f) - _13354;
                    precise float _955 = _954 * _952;
                    precise float _956 = ((_955)) + 1.0f;
                    precise float _957 = _13354 * _952;
                    precise float _958 = _13359 - round(_13359);
                    float _13371 = (_13359 == 0.0f) ? _13359 : _958;
                    precise float _959 = _13371 * 6.283185482025146484375f;
                    float _13373 = abs(_13371);
                    float _13375 = (_13373 == 0.25f) ? 0.0f : cos(_959);
                    float _13376 = sqrt(clamp(_956, 0.0f, 1.0f));
                    float _13379 = (_13373 == 0.5f) ? 0.0f : sin(_959);
                    precise float _960 = _13375 * _13376;
                    precise float _961 = _13379 * _13376;
                    _13391 = 1065353216u;
                    _13392 = asuint(sqrt(clamp((_957), 0.0f, 1.0f)));
                    _13393 = asuint((_961));
                    _13394 = asuint((_960));
                }
                else
                {
                    _13391 = 0u;
                    _13392 = 1065353216u;
                    _13393 = 0u;
                    _13394 = 0u;
                }
                float _13395 = exp2(_940);
                precise float _962 = _13395 * _12891;
                float _963 = rcp(((_962)));
                precise float _964 = _12901 * _963;
                float _13401 = (_964);
                precise float _965 = _12896 * _963;
                float _13403 = (_965);
                float _13404 = floor(_13401);
                float _13405 = floor(_13403);
                float _13406 = frac(_13401);
                float _13408 = (_13406 >= 1.0f) ? 0.999999940395355224609375f : _13406;
                float _13409 = frac(_13403);
                float _13411 = (_13409 >= 1.0f) ? 0.999999940395355224609375f : _13409;
                precise float _966 = (-1.0f) + _13404;
                precise float _967 = (-1.0f) + _13405;
                uint _13412 = uint(_13405);
                precise float _968 = 1.0f + _13405;
                uint _13413 = uint(_13404);
                uint _13414 = uint(_966);
                uint _13415 = uint(_967);
                uint _13419 = (12616645u * ((_13412 << 8u) >> 8u)) + 1013904223u;
                uint _13420 = uint(_968);
                uint _13424 = (12616645u * ((_13413 << 8u) >> 8u)) + 1013904223u;
                uint _13428 = (12616645u * ((_13414 << 8u) >> 8u)) + 1013904223u;
                uint _13432 = (12616645u * ((_13415 << 8u) >> 8u)) + 1013904223u;
                precise float _969 = (-1.0f) - _13408;
                uint _13436 = (12616645u * ((_13420 << 8u) >> 8u)) + 1013904223u;
                uint _13439 = 12616645u * ((_13424 << 8u) >> 8u);
                uint _13440 = _13439 + _13419;
                uint _13443 = 12616645u * ((_13428 << 8u) >> 8u);
                uint _13444 = _13443 + _13419;
                uint _13445 = _13443 + _13432;
                uint _13446 = _13439 + _13432;
                uint _13447 = _13439 + _13436;
                uint _13452 = (12616645u * ((_13440 << 8u) >> 8u)) + _13424;
                uint _13456 = (12616645u * ((_13445 << 8u) >> 8u)) + _13428;
                uint _13458 = _13443 + _13436;
                uint _13465 = (12616645u * ((_13444 << 8u) >> 8u)) + _13428;
                uint _13469 = (12616645u * ((_13446 << 8u) >> 8u)) + _13424;
                uint _13474 = (12616645u * ((_13447 << 8u) >> 8u)) + _13424;
                uint _13476 = (_13456 >> 12u) ^ _13456;
                uint _13483 = (12616645u * ((_13458 << 8u) >> 8u)) + _13428;
                uint _13487 = (12616645u * ((_13476 << 8u) >> 8u)) + ((_13445 >> 12u) ^ _13445);
                uint _13489 = (_13465 >> 12u) ^ _13465;
                uint _13495 = (12616645u * ((_13487 << 8u) >> 8u)) + _13476;
                uint _13500 = (12616645u * ((_13489 << 8u) >> 8u)) + ((_13444 >> 12u) ^ _13444);
                precise float _970 = (-1.0f) - _13411;
                uint _13501 = (_13469 >> 12u) ^ _13469;
                uint _13504 = (_13483 >> 12u) ^ _13483;
                uint _13510 = (12616645u * ((_13500 << 8u) >> 8u)) + _13489;
                uint _13515 = (12616645u * ((_13504 << 8u) >> 8u)) + ((_13458 >> 12u) ^ _13458);
                float _13523 = mad(5.9604644775390625e-08f, float((16777215u & _13495) ^ (_13495 >> 12u)), _969);
                uint _13527 = (12616645u * ((_13515 << 8u) >> 8u)) + _13504;
                float _13535 = mad(5.9604644775390625e-08f, float((16777215u & _13487) ^ (_13487 >> 12u)), _970);
                precise float _971 = _13523 * _13523;
                uint _13538 = (_13474 >> 12u) ^ _13474;
                float _13541 = mad(5.9604644775390625e-08f, float((16777215u & _13510) ^ (_13510 >> 12u)), _969);
                float _13543 = mad(_13535, _13535, _971);
                uint _13548 = (12616645u * ((_13501 << 8u) >> 8u)) + ((_13446 >> 12u) ^ _13446);
                precise float _972 = 1.0f - _13411;
                precise float _973 = (-0.0f) - _13411;
                float _13553 = mad(5.9604644775390625e-08f, float((16777215u & _13500) ^ (_13500 >> 12u)), _973);
                precise float _974 = _13541 * _13541;
                uint _13557 = (12616645u * ((_13548 << 8u) >> 8u)) + _13501;
                uint _13558 = (_13452 >> 12u) ^ _13452;
                float _13559 = mad(5.9604644775390625e-08f, float((16777215u & _13527) ^ (_13527 >> 12u)), _969);
                float _13561 = mad(_13553, _13553, _974);
                bool _13563 = (1.0f >= _13543) && _13072;
                uint _13564 = _13563 ? asuint(_13543) : 1065353216u;
                uint _13568 = (12616645u * ((_13558 << 8u) >> 8u)) + ((_13440 >> 12u) ^ _13440);
                bool _13573 = _13561 <= asfloat(_13564);
                float _13575 = mad(5.9604644775390625e-08f, float((16777215u & _13515) ^ (_13515 >> 12u)), _972);
                precise float _975 = _13559 * _13559;
                uint _13579 = (12616645u * ((_13568 << 8u) >> 8u)) + _13558;
                bool _13582 = _13573 && _13072;
                uint _13583 = _13582 ? asuint(_13561) : _13564;
                float _13584 = mad(_13575, _13575, _975);
                bool _13590 = _13584 <= asfloat(_13583);
                precise float _976 = 1.0f + _13404;
                precise float _977 = (-0.0f) - _13408;
                float _13592 = mad(5.9604644775390625e-08f, float((16777215u & _13557) ^ (_13557 >> 12u)), _977);
                float _13593 = mad(5.9604644775390625e-08f, float((16777215u & _13548) ^ (_13548 >> 12u)), _970);
                bool _13594 = _13590 && _13072;
                uint _13595 = _13594 ? asuint(_13584) : _13583;
                uint _13600 = (12616645u * ((_13538 << 8u) >> 8u)) + ((_13447 >> 12u) ^ _13447);
                precise float _978 = _13592 * _13592;
                uint _13604 = uint(_976);
                uint _13608 = (12616645u * ((_13600 << 8u) >> 8u)) + _13538;
                float _13610 = mad(_13593, _13593, _978);
                float _13612 = mad(5.9604644775390625e-08f, float((16777215u & _13579) ^ (_13579 >> 12u)), _977);
                uint _13616 = (12616645u * ((_13604 << 8u) >> 8u)) + 1013904223u;
                float _13624 = mad(5.9604644775390625e-08f, float((16777215u & _13568) ^ (_13568 >> 12u)), _973);
                precise float _979 = _13612 * _13612;
                uint _13628 = 12616645u * ((_13616 << 8u) >> 8u);
                uint _13629 = _13628 + _13432;
                bool _13630 = (_13610 <= asfloat(_13595)) && _13072;
                uint _13631 = _13630 ? asuint(_13610) : _13595;
                float _13633 = mad(_13624, _13624, _979);
                uint _13639 = (12616645u * ((_13629 << 8u) >> 8u)) + _13616;
                float _13643 = mad(5.9604644775390625e-08f, float((16777215u & _13608) ^ (_13608 >> 12u)), _977);
                bool _13646 = _13633 <= asfloat(_13631);
                uint _13649 = (_13639 >> 12u) ^ _13639;
                float _13650 = mad(5.9604644775390625e-08f, float((16777215u & _13600) ^ (_13600 >> 12u)), _972);
                precise float _980 = _13643 * _13643;
                uint _13651 = _13628 + _13419;
                bool _13653 = _13646 && _13072;
                uint _13654 = _13653 ? asuint(_13633) : _13631;
                uint _13658 = (12616645u * ((_13649 << 8u) >> 8u)) + ((_13629 >> 12u) ^ _13629);
                float _13659 = mad(_13650, _13650, _980);
                uint _13664 = (12616645u * ((_13651 << 8u) >> 8u)) + _13616;
                precise float _981 = 1.0f - _13408;
                uint _13669 = (12616645u * ((_13658 << 8u) >> 8u)) + _13649;
                bool _13671 = _13659 <= asfloat(_13654);
                uint _13674 = _13628 + _13436;
                uint _13679 = (_13664 >> 12u) ^ _13664;
                bool _13680 = _13671 && _13072;
                uint _13681 = _13680 ? asuint(_13659) : _13654;
                uint _13685 = (12616645u * ((_13674 << 8u) >> 8u)) + _13616;
                uint _13691 = (12616645u * ((_13679 << 8u) >> 8u)) + ((_13651 >> 12u) ^ _13651);
                uint _13698 = (12616645u * ((_13691 << 8u) >> 8u)) + _13679;
                uint _13700 = (_13685 >> 12u) ^ _13685;
                float _13702 = mad(5.9604644775390625e-08f, float((16777215u & _13669) ^ (_13669 >> 12u)), _981);
                uint _13708 = (12616645u * ((_13700 << 8u) >> 8u)) + ((_13674 >> 12u) ^ _13674);
                float _13711 = mad(5.9604644775390625e-08f, float((16777215u & _13658) ^ (_13658 >> 12u)), _970);
                precise float _982 = _13702 * _13702;
                uint _13716 = (12616645u * ((_13708 << 8u) >> 8u)) + _13700;
                float _13719 = mad(_13711, _13711, _982);
                float _13727 = mad(5.9604644775390625e-08f, float((16777215u & _13698) ^ (_13698 >> 12u)), _981);
                float _13731 = mad(5.9604644775390625e-08f, float((16777215u & _13691) ^ (_13691 >> 12u)), _973);
                precise float _983 = _13727 * _13727;
                bool _13735 = (_13719 <= asfloat(_13681)) && _13072;
                uint _13736 = _13735 ? asuint(_13719) : _13681;
                float _13737 = mad(_13731, _13731, _983);
                float _13739 = mad(5.9604644775390625e-08f, float((16777215u & _13716) ^ (_13716 >> 12u)), _981);
                bool _13743 = _13737 <= asfloat(_13736);
                precise float _984 = _13739 * _13739;
                float _13744 = mad(5.9604644775390625e-08f, float((16777215u & _13708) ^ (_13708 >> 12u)), _972);
                bool _13746 = _13743 && _13072;
                bool _13754 = mad(_13744, _13744, _984) <= asfloat(_13746 ? asuint(_13737) : _13736);
                uint _13770 = (12616645u * ((((_13754 ? _13072 : (_13743 ? _13072 : _13735)) ? _13604 : ((_13671 ? _13072 : (_13646 ? _13072 : _13630)) ? _13413 : ((_13590 ? _13072 : (_13573 ? _13072 : _13563)) ? _13414 : 0u))) << 8u) >> 8u)) + 1013904223u;
                uint _13774 = (((_13770 << 8u) >> 8u) * 4910730u) + ((12616645u * ((((_13754 && _13072) ? _13420 : (_13746 ? _13412 : (_13735 ? _13415 : (_13680 ? _13420 : (_13653 ? _13412 : (_13630 ? _13415 : (_13594 ? _13420 : (_13582 ? _13412 : (_13563 ? _13415 : 0u))))))))) << 8u) >> 8u)) + 1013904223u);
                uint _13776 = (_13774 << 8u) >> 8u;
                uint _13778 = (_13776 * 4910730u) + _13770;
                uint _13783 = (_13776 * ((_13778 << 8u) >> 8u)) + 3125472906u;
                uint _13787 = (_13778 >> 12u) ^ _13778;
                uint _13788 = (_13783 >> 12u) ^ _13783;
                uint _13792 = (_13788 << 8u) >> 8u;
                uint _13794 = (((_13787 << 8u) >> 8u) * _13792) + ((_13774 >> 12u) ^ _13774);
                uint _13797 = (_13794 << 8u) >> 8u;
                uint _13799 = (_13797 * _13792) + _13787;
                float _13800 = float(16777215u & _13794);
                precise float _985 = 5.9604644775390625e-08f * _13800;
                uint _13889;
                uint _13890;
                uint _13891;
                uint _13892;
                if (((_985)) < _12869)
                {
                    uint _13807 = 1660u + _12275;
                    float _13814 = asfloat(ld_10);
                    uint _13815 = 1664u + _12275;
                    float _13822 = asfloat(ld_11);
                    precise float _986 = _916 * _916;
                    precise float _987 = _986 * 0.5f;
                    uint _13830 = 997534056u | asuint(_987);
                    float _13835 = float(16777215u & _13799);
                    precise float _988 = (-0.0f) - (((_13830 & 2147483647u) == 0u) ? asfloat(_13830) : min(0.00374087132513523101806640625f, _987));
                    precise float _989 = 5.9604644775390625e-08f * _13835;
                    float _13838 = (_989);
                    precise float _990 = _13822 * _916;
                    precise float _991 = 1.0f - _13814;
                    float _13845 = mad(_13814, clamp((_990), 0.0f, 1.0f), _991);
                    precise float _992 = (-1.0f) + sqrt(mad(_916, _916, _988));
                    precise float _993 = _13838 * _13845;
                    float _13851 = float(16777215u & ((_13797 * ((_13799 << 8u) >> 8u)) + _13788));
                    precise float _994 = (-0.0f) - _13838;
                    float _13852 = mad(_994, _13845, 1.0f);
                    precise float _995 = 5.9604644775390625e-08f * _13851;
                    float _996 = rcp(mad((_993), _992, 1.0f));
                    precise float _997 = (-0.0f) - trunc((_995));
                    float _13857 = mad(5.9604644775390625e-08f, _13851, _997);
                    precise float _998 = (-0.0f) - _13852;
                    precise float _999 = _998 * _996;
                    precise float _1000 = ((_999)) + 1.0f;
                    precise float _1001 = _13852 * _996;
                    precise float _1002 = _13857 - round(_13857);
                    float _13869 = (_13857 == 0.0f) ? _13857 : _1002;
                    precise float _1003 = _13869 * 6.283185482025146484375f;
                    float _13871 = abs(_13869);
                    float _13873 = (_13871 == 0.25f) ? 0.0f : cos(_1003);
                    float _13874 = sqrt(clamp(_1000, 0.0f, 1.0f));
                    float _13877 = (_13871 == 0.5f) ? 0.0f : sin(_1003);
                    precise float _1004 = _13873 * _13874;
                    precise float _1005 = _13877 * _13874;
                    _13889 = 1065353216u;
                    _13890 = asuint(sqrt(clamp((_1001), 0.0f, 1.0f)));
                    _13891 = asuint((_1004));
                    _13892 = asuint((_1005));
                }
                else
                {
                    _13889 = 0u;
                    _13890 = 1065353216u;
                    _13891 = 0u;
                    _13892 = 0u;
                }
                float _13894 = asfloat(_13393);
                precise float _1006 = asfloat(_13892) - _13894;
                float _13896 = asfloat(_13394);
                precise float _1007 = asfloat(_13891) - _13896;
                float _13898 = mad(_1006, _12889, _13894);
                float _13900 = asfloat(_13392);
                precise float _1008 = asfloat(_13890) - _13900;
                float _13901 = mad(_1007, _12889, _13896);
                precise float _1009 = _13898 * _13898;
                float _13904 = mad(_1008, _12889, _13900);
                float _13907 = rsqrt(mad(_13904, _13904, mad(_13901, _13901, _1009)));
                precise float _1010 = _13907 * _13901;
                precise float _1011 = _13907 * _13898;
                _13918 = _12881;
                _13919 = ((0.5f > _12889) && _13072) ? _13391 : _13889;
                _13920 = asuint((_1011));
                _13921 = asuint((_1010));
            }
            else
            {
                _13918 = _12881;
                _13919 = 1065353216u;
                _13920 = 0u;
                _13921 = 0u;
            }
            _13922 = _13918;
            _13923 = _13919;
            _13924 = _13920;
            _13925 = _13921;
        }
        bool _13927 = 0.0f < asfloat(_13923);
        float _13929 = asfloat(_12214);
        float _13930 = asfloat(_11983);
        float _13935 = asfloat(_11981);
        _13940 = asuint(_13927 ? mad(asfloat(_13924), _13929, _13935) : _13935);
        _13941 = asuint(_13927 ? mad(asfloat(_13925), _13929, _13930) : _13930);
        _13942 = _13922;
        _13943 = _13923;
        _13944 = 256u | _12133;
    }
    uint _14043;
    uint _14044;
    uint _14045;
    if (_12004 == 0u)
    {
        bool _13949 = 0.0f < asfloat(_9950);
        bool _13951 = 0.0f < asfloat(_9947);
        uint _14040;
        uint _14041;
        uint _14042;
        if (_13951 ? false : (!_13949))
        {
            _14040 = 0u;
            _14041 = 1065353216u;
            _14042 = 0u;
        }
        else
        {
            bool _13957 = !_2720;
            uint _14037;
            uint _14038;
            uint _14039;
            if (_13951 ? _13957 : (_13949 && _13957))
            {
                float _13997 = mad(asfloat(_12132), spvUnpackHalf2x16(_2675).x, 0.0f);
                float _13998 = asfloat(_12131);
                precise float _1016 = _13998 * _2729;
                precise float _1017 = _13997 * _2729;
                float _14006 = mad(_13997, _2734, (_1016));
                precise float _1018 = (-0.0f) - ((_1017));
                float _14007 = mad(_13998, _2734, _1018);
                float _14017 = mad(_14007, _2687, mad(_14006, spvUnpackHalf2x16(_2617).x, 0.0f));
                float _14018 = mad(_14007, _2683, mad(_14006, spvUnpackHalf2x16(_2475).x, 0.0f));
                float _14019 = mad(_14007, _2691, mad(_14006, spvUnpackHalf2x16(_2644).x, 0.0f));
                precise float _1019 = _14017 * _14017;
                float _14022 = rsqrt(mad(_14019, _14019, mad(_14018, _14018, _1019)));
                precise float _1020 = _14022 * _14018;
                precise float _1021 = _14022 * _14017;
                precise float _1022 = _14022 * _14019;
                _14037 = asuint((_1020));
                _14038 = asuint((_1022));
                _14039 = asuint((_1021));
            }
            else
            {
                float _13963 = asfloat(_12131);
                float _13973 = asfloat(_12132);
                float _13974 = mad(_13973, _2719, mad(_13963, spvUnpackHalf2x16(_2534).x, 0.0f));
                float _13975 = mad(_13973, _2716, mad(_13963, spvUnpackHalf2x16(_2446).x, 0.0f));
                float _13976 = mad(_13973, _2738, mad(_13963, spvUnpackHalf2x16(_2588).x, 0.0f));
                precise float _1012 = _13974 * _13974;
                float _13979 = rsqrt(mad(_13976, _13976, mad(_13975, _13975, _1012)));
                precise float _1013 = _13979 * _13974;
                precise float _1014 = _13979 * _13975;
                precise float _1015 = _13979 * _13976;
                _14037 = asuint((_1014));
                _14038 = asuint((_1015));
                _14039 = asuint((_1013));
            }
            _14040 = _14037;
            _14041 = _14038;
            _14042 = _14039;
        }
        _14043 = _14040;
        _14044 = _14041;
        _14045 = _14042;
    }
    else
    {
        _14043 = 0u;
        _14044 = 1065353216u;
        _14045 = 0u;
    }
    float _14051 = asfloat(_9942);
    bool _14052 = 0.0f < _14051;
    float _14056 = asfloat(_9945);
    bool _14057 = 0.0f < _14056;
    float _14059 = asfloat(_9953);
    uint _14062 = uint(_14057);
    float _14063 = asfloat(_9943);
    bool _14064 = 0.0f < _14063;
    float _14068 = asfloat(_9944);
    bool _14069 = 0.0f < _14068;
    bool _14075 = (_14069 || (0.0f > _14068)) || ((_14064 || (0.0f > _14063)) || (_14052 || (0.0f > _14051)));
    uint _14076 = _14075 ? 0u : (1u ^ _14062);
    uint _14077 = _14075 ? 64u : (_14057 ? 33280u : ((0.0f < asfloat(_9947)) ? ((32u < _9955) ? 98304u : 32768u) : ((0.00999999977648258209228515625f >= _14059) ? ((0u != _12130) ? _13944 : (507u & _13944)) : 2u)));
    uint _14094;
    uint _14095;
    if (_2720)
    {
        _14094 = _11980;
        _14095 = _11982;
    }
    else
    {
        float _14084 = mad(asfloat(_13940), spvUnpackHalf2x16(_2675).x, 0.0f);
        float _14085 = asfloat(_13941);
        precise float _1023 = (-0.0f) - _14084;
        _14094 = asuint(mad(_14084, _2734, mad(_14085, _2729, asfloat(_11980))));
        _14095 = asuint(mad(_1023, _2729, mad(_14085, _2734, asfloat(_11982))));
    }
    float _14096 = asfloat(_14094);
    precise float _1024 = (-0.0f) - _14096;
    float _14098 = asfloat(_14095);
    precise float _1025 = (-0.0f) - _14098;
    float _14108 = mad(_1025, _14098, mad(_1024, _14096, 1.0f));
    uint _14109 = asuint(_14108);
    float _14118 = (((953267991u | _14109) & 2147483647u) == 0u) ? asfloat(953267991u & _14109) : max(9.9999997473787516355514526367188e-05f, _14108);
    uint _14148 = (_13943 & 4294901760u) | ((f32tof16(asfloat(_2795)) & 65535u));
    float _14150 = asfloat(_4397);
    float _14152 = sqrt(_14118);
    uint _14181 = (asuint(_14118) & 4294901760u) | ((f32tof16(asfloat(_2798)) & 65535u));
    uint _14210 = (_2801 & 4294901760u) | ((f32tof16(asfloat(_2801)) & 65535u));
    float2 _14212 = spvUnpackHalf2x16(_14148 & 65535u);
    float _14213 = _14212.x;
    float2 _14215 = spvUnpackHalf2x16(_14181 & 65535u);
    float _14216 = _14215.x;
    float2 _14218 = spvUnpackHalf2x16(_14210 & 65535u);
    float _14219 = _14218.x;
    float _14222 = mad(_14152, spvUnpackHalf2x16(_14181).x, mad(_14096, _2695, mad(_14098, spvUnpackHalf2x16(_2239).x, 0.0f)));
    float2 _14224 = spvUnpackHalf2x16(_14210);
    float _14225 = _14224.x;
    float _14226 = mad(_14152, _14225, mad(_14096, _2699, mad(_14098, spvUnpackHalf2x16(_2505).x, 0.0f)));
    float _14230 = mad(_14152, spvUnpackHalf2x16(_14148).x, mad(_14096, _2703, mad(_14098, spvUnpackHalf2x16(_2561).x, 0.0f)));
    uint _14292;
    uint _14293;
    uint _14294;
    if ((0.0f < _14150) ? (!_2720) : true)
    {
        _14292 = asuint(_14226);
        _14293 = asuint(_14222);
        _14294 = asuint(_14230);
    }
    else
    {
        float _14237 = asfloat(_11998);
        precise float _1026 = (-0.0f) - _14237;
        float _14239 = asfloat(_11996);
        precise float _1027 = (-0.0f) - _14219;
        precise float _1028 = (-0.0f) - _14216;
        precise float _1029 = 0.25f * _14222;
        precise float _1030 = (-0.0f) - _14239;
        float _14244 = mad(_1030, _14239, mad(_1026, _14237, 1.0f));
        uint _14245 = asuint(_14244);
        precise float _1031 = (-0.0f) - _14213;
        float _14257 = sqrt((((953267991u | _14245) & 2147483647u) == 0u) ? asfloat(953267991u & _14245) : max(9.9999997473787516355514526367188e-05f, _14244));
        float _14258 = mad(_14257, _14219, mad(_14237, _2719, mad(_14239, _2710, _1027)));
        float _14259 = mad(_14257, _14216, mad(_14237, _2716, mad(_14239, _2707, _1028)));
        float _14260 = mad(_14257, _14213, mad(_14237, _2738, mad(_14239, _2713, _1031)));
        precise float _1032 = 0.25f * _14226;
        precise float _1033 = _14226 * _14258;
        float _14267 = mad(_14230, _14260, mad(_14222, _14259, (_1033)));
        precise float _1034 = (-0.0f) - ((_1032));
        precise float _1035 = 0.25f * _14230;
        precise float _1036 = (-0.0f) - ((_1029));
        float _14272 = mad(mad(_1034, _14267, _14258), _14150, _14226);
        precise float _1037 = (-0.0f) - ((_1035));
        float _14274 = mad(mad(_1036, _14267, _14259), _14150, _14222);
        precise float _1038 = _14272 * _14272;
        float _14275 = mad(mad(_1037, _14267, _14260), _14150, _14230);
        float _14278 = rsqrt(mad(_14275, _14275, mad(_14274, _14274, _1038)));
        precise float _1039 = _14274 * _14278;
        precise float _1040 = _14272 * _14278;
        precise float _1041 = _14275 * _14278;
        _14292 = asuint((_1040));
        _14293 = asuint((_1039));
        _14294 = asuint((_1041));
    }
    uint _14430;
    uint _14431;
    uint _14432;
    uint _14433;
    uint _14434;
    uint _14435;
    uint _14436;
    uint _14437;
    uint _14438;
    if (_2720)
    {
        float2 _14300 = spvUnpackHalf2x16(_2419);
        float _14301 = _14300.x;
        float2 _14305 = spvUnpackHalf2x16(_2392);
        float _14306 = _14305.x;
        float2 _14310 = spvUnpackHalf2x16(_2365);
        float _14311 = _14310.x;
        float _14313 = asfloat(_14294);
        float _14315 = asfloat(_14292);
        precise float _1042 = (-0.0f) - mad(spvUnpackHalf2x16(_2446).x, _14301, 0.0f);
        float _14317 = mad(_2713, _2716, _1042);
        precise float _1043 = (-0.0f) - mad(spvUnpackHalf2x16(_2588).x, _14306, 0.0f);
        float _14318 = mad(_2710, _2738, _1043);
        precise float _1044 = (-0.0f) - mad(spvUnpackHalf2x16(_2534).x, _14311, 0.0f);
        float _14319 = mad(_2707, _2719, _1044);
        float _14320 = asfloat(_14293);
        precise float _1045 = (-0.0f) - mad(_14313, _14311, 0.0f);
        float _14321 = mad(_14320, _2738, _1045);
        precise float _1046 = _14317 * _14317;
        precise float _1047 = (-0.0f) - mad(_14315, _14301, 0.0f);
        float _14323 = mad(_14313, _2719, _1047);
        precise float _1048 = _14321 * _14321;
        precise float _1049 = (-0.0f) - mad(_14320, _14306, 0.0f);
        float _14324 = mad(_14315, _2716, _1049);
        float _14329 = rsqrt(mad(_14319, _14319, mad(_14318, _14318, _1046)));
        precise float _1050 = _14329 * _14317;
        precise float _1051 = _14329 * _14318;
        precise float _1052 = _14329 * _14319;
        float _14342 = rsqrt(mad(_14324, _14324, mad(_14323, _14323, _1048)));
        float _14343 = asfloat(_13940);
        precise float _1053 = (-0.0f) - _14343;
        float _14345 = mad(_14213, (_1052), mad(_14216, (_1051), mad(_14225, (_1050), 0.0f)));
        float _14346 = asfloat(_13941);
        precise float _1054 = (-0.0f) - _14346;
        float _14347 = mad(_1054, _14346, mad(_1053, _14343, 1.0f));
        uint _14348 = asuint(_14347);
        precise float _1055 = _14345 * _14324;
        float _14352 = (_1055);
        precise float _1056 = _14345 * _14323;
        float _14355 = (_1056);
        precise float _1057 = _14345 * _14321;
        float _14358 = (_1057);
        precise float _1058 = _14352 * _14342;
        float _14369 = (_1058);
        precise float _1059 = _14355 * _14342;
        float _14373 = (_1059);
        precise float _1060 = _14358 * _14342;
        float _14377 = (_1060);
        float _14379 = sqrt((((953267991u | _14348) & 2147483647u) == 0u) ? asfloat(953267991u & _14348) : max(9.9999997473787516355514526367188e-05f, _14347));
        precise float _1061 = _14369 * _14320;
        precise float _1062 = _14373 * _14346;
        precise float _1063 = _14377 * _14313;
        precise float _1064 = _14377 * _14346;
        precise float _1065 = _14369 * _14346;
        precise float _1066 = (-0.0f) - ((_1061));
        float _14396 = mad(_14373, _14313, _1066);
        precise float _1067 = _14373 * _14315;
        precise float _1068 = (-0.0f) - ((_1063));
        float _14400 = mad(_14369, _14315, _1068);
        precise float _1069 = _14396 * _14396;
        precise float _1070 = (-0.0f) - ((_1067));
        float _14403 = mad(_14377, _14320, _1070);
        float _14407 = rsqrt(mad(_14403, _14403, mad(_14400, _14400, _1069)));
        precise float _1071 = _14407 * _14345;
        float _14410 = (_1071);
        precise float _1072 = _14410 * _14403;
        float _14414 = (_1072);
        precise float _1073 = _14410 * _14396;
        float _14418 = (_1073);
        precise float _1074 = _14410 * _14400;
        float _14422 = (_1074);
        _14430 = asuint(_14414);
        _14431 = asuint(_14418);
        _14432 = asuint(_14422);
        _14433 = asuint(_14369);
        _14434 = asuint(_14377);
        _14435 = asuint(_14373);
        _14436 = asuint(mad(_14418, _14343, mad(_14379, _14315, (_1064))));
        _14437 = asuint(mad(_14422, _14343, mad(_14379, _14320, (_1062))));
        _14438 = asuint(mad(_14414, _14343, mad(_14379, _14313, (_1065))));
    }
    else
    {
        _14430 = asuint(_2703);
        _14431 = asuint(_2699);
        _14432 = asuint(_2695);
        _14433 = asuint(_2691);
        _14434 = asuint(_2687);
        _14435 = asuint(_2683);
        _14436 = _14292;
        _14437 = _14293;
        _14438 = _14294;
    }
    bool _14439 = 0u != _14076;
    uint _14442 = _14439 ? _11997 : 0u;
    uint _14443 = _14439 ? _12000 : 0u;
    uint _14444 = _14439 ? _14077 : (131070u & _14077);
    float _14445 = asfloat(_14442);
    uint _14542;
    uint _14543;
    uint _14544;
    uint _14545;
    uint _14546;
    if ((!(0.0f < _14445)) || (0u == _14076))
    {
        _14542 = _2735;
        _14543 = _14444;
        _14544 = 0u;
        _14545 = 1065353216u;
        _14546 = 0u;
    }
    else
    {
        uint _14451 = 1u | _14444;
        uint _14537;
        uint _14538;
        uint _14539;
        uint _14540;
        uint _14541;
        if (_2720)
        {
            float _14499 = asfloat(_11985);
            precise float _1080 = (-0.0f) - _14499;
            float _14501 = asfloat(_14435);
            float _14502 = asfloat(_11984);
            precise float _1081 = _14501 * _14502;
            float _14507 = asfloat(_14434);
            precise float _1082 = _14507 * _14502;
            float _14511 = asfloat(_14433);
            precise float _1083 = _14511 * _14502;
            precise float _1084 = (-0.0f) - _14502;
            float _14515 = mad(_1084, _14502, mad(_1080, _14499, 1.0f));
            uint _14516 = asuint(_14515);
            float _14530 = sqrt((((953267991u | _14516) & 2147483647u) == 0u) ? asfloat(953267991u & _14516) : max(9.9999997473787516355514526367188e-05f, _14515));
            _14537 = _2735;
            _14538 = _14451;
            _14539 = asuint(mad(_14530, _14216, mad(asfloat(_14432), _14499, (_1081))));
            _14540 = asuint(mad(_14530, _14213, mad(asfloat(_14430), _14499, (_1083))));
            _14541 = asuint(mad(_14530, _14219, mad(asfloat(_14431), _14499, (_1082))));
        }
        else
        {
            float _14458 = mad(asfloat(_11985), spvUnpackHalf2x16(_2675).x, 0.0f);
            float _14459 = asfloat(_11984);
            precise float _1075 = _14459 * _2729;
            precise float _1076 = _14458 * _2729;
            float _14467 = mad(_14458, _2734, (_1075));
            precise float _1077 = (-0.0f) - ((_1076));
            float _14468 = mad(_14459, _2734, _1077);
            precise float _1078 = (-0.0f) - _14467;
            precise float _1079 = (-0.0f) - _14468;
            float _14479 = mad(_1079, _14468, mad(_1078, _14467, 1.0f));
            uint _14480 = asuint(_14479);
            float _14490 = (((953267991u | _14480) & 2147483647u) == 0u) ? asfloat(953267991u & _14480) : max(9.9999997473787516355514526367188e-05f, _14479);
            float _14492 = sqrt(_14490);
            _14537 = asuint(_14490);
            _14538 = _14451;
            _14539 = asuint(mad(_14492, _14216, mad(_14468, _2683, mad(_14467, spvUnpackHalf2x16(_2475).x, 0.0f))));
            _14540 = asuint(mad(_14492, _14213, mad(_14468, _2691, mad(_14467, spvUnpackHalf2x16(_2644).x, 0.0f))));
            _14541 = asuint(mad(_14492, _14219, mad(_14468, _2687, mad(_14467, spvUnpackHalf2x16(_2617).x, 0.0f))));
        }
        _14542 = _14537;
        _14543 = _14538;
        _14544 = _14539;
        _14545 = _14540;
        _14546 = _14541;
    }
    uint _14555 = tbl_14;
    bool _14557 = (_14555 >> 31u) != 0u;
    uint _14560 = min((_14557 ? HEAP_VIEW_SLOT : _14555), NULL_SLOT);
    uint _14571 = _14557 ? (_14555 << 4u) : ld_8;
    uint _14572 = 1728u + _14571;
    float _14579 = asfloat(heap_bab(_14560).Load(min(((_14572 < _14571) ? 1728u : _14572), 2147483584u)));
    uint _14580 = 1732u + _14571;
    float _14588 = asfloat(_11992);
    float _14589 = asfloat(_11993);
    float _14590 = asfloat(_11995);
    float _14597 = (((_11992 | _11993) & 2147483647u) == 0u) ? asfloat(_11992 & _11993) : max(_14588, _14589);
    uint _14599 = asuint(_14597);
    float _14606 = asfloat(_9960);
    float _14610 = asfloat(_9959);
    float _1085 = asfloat(heap_bab(_14560).Load(min(((_14580 < _14571) ? 1732u : _14580), 2147483584u))) - _14579;
    float _1086 = ((((_14599 | _11995) & 2147483647u) == 0u) ? asfloat(_14599 & _11995) : max(_14597, _14590)) - _14579;
    float _14616 = clamp(mad(0.039999999105930328369140625f, asfloat(_11999), 0.039999999105930328369140625f), 0.0f, 1.0f);
    float _1087 = rcp(_1085);
    uint _14617 = asuint(_1087);
    float _14618 = asfloat(_9958);
    uint _14624 = (_14617 >> 23u) & 255u;
    bool _14628 = _14624 == 255u;
    bool _14629 = (_14617 & 8388607u) == 0u;
    uint _14634 = _14628 ? 9u : ((_14624 == 0u) ? (_14629 ? 6u : 7u) : 8u);
    float _14646 = asfloat(_9957);
    float _14650 = asfloat((((516u >> (((!_14629) && _14628) ? uint((_14617 & 4194304u) != 0u) : (((_14617 >> 31u) != 0u) ? (11u - _14634) : _14634))) & 1u) != 0u) ? (2147483647u & _14617) : _14617);
    float _1088 = _14650 * _1086;
    float _14655 = clamp((_1088), 0.0f, 1.0f);
    float _1089 = _14655 * _14616;
    float _14659 = (_1089);
    float _1090 = (-0.0f) - _14655;
    float _14660 = mad(_14616, _1090, _14588);
    float _14662 = mad(_14616, _1090, _14590);
    float _14663 = asfloat(_11988);
    float _1091 = 1.0f - _14663;
    float _14664 = clamp(_1091, 0.0f, 1.0f);
    float _14665 = mad(_14660, _14663, _14659);
    float _14666 = mad(mad(_14616, _1090, _14589), _14663, _14659);
    float _14667 = mad(_14662, _14663, _14659);
    bool _14670 = ((0.0f < _14646) || (0.0f > _14646)) || (((0.0f < _14618) || (0.0f > _14618)) || (((0.0f < _14610) || (0.0f > _14610)) || ((0.0f < _14606) || (0.0f > _14606))));
    float _14677 = (((_9960 | _9959) & 2147483647u) == 0u) ? asfloat(_9960 & _9959) : max(_14606, _14610);
    uint _14679 = asuint(_14677);
    float _1092 = _14606 - _14665;
    float _1093 = _14610 - _14666;
    float _1094 = _14618 - _14667;
    float _1095 = 1.0f - (_14670 ? ((((_14679 | _9958) & 2147483647u) == 0u) ? asfloat(_14679 & _9958) : max(_14677, _14618)) : _1086);
    float _14694 = _14670 ? mad(_14670 ? _1092 : _14662, _14646, _14665) : _14665;
    float _14696 = _14670 ? mad(_14670 ? _1093 : _14660, _14646, _14666) : _14666;
    float _14698 = _14670 ? mad(_14670 ? _1094 : asfloat(_14542), _14646, _14667) : _14667;
    float _1096 = (_14670 ? clamp(_1095, 0.0f, 1.0f) : _1086) - _14664;
    float _14701 = _14670 ? mad(_14670 ? _1096 : _1086, _14646, _14664) : _14664;
    uint _14702 = 304u + _14571;
    float _14709 = asfloat(heap_bab(_14560).Load(min(((_14702 < _14571) ? 304u : _14702), 2147483584u)));
    uint _14710 = 308u + _14571;
    float _14717 = asfloat(heap_bab(_14560).Load(min(((_14710 < _14571) ? 308u : _14710), 2147483584u)));
    uint _14718 = 312u + _14571;
    float _14725 = asfloat(heap_bab(_14560).Load(min(((_14718 < _14571) ? 312u : _14718), 2147483584u)));
    uint _14726 = 316u + _14571;
    uint _14734 = 320u + _14571;
    float _14741 = asfloat(heap_bab(_14560).Load(min(((_14734 < _14571) ? 320u : _14734), 2147483584u)));
    uint _14742 = 324u + _14571;
    float _14749 = asfloat(heap_bab(_14560).Load(min(((_14742 < _14571) ? 324u : _14742), 2147483584u)));
    float _1097 = _14701 * _14590;
    float _1098 = _14701 * _14589;
    float _1099 = _14701 * _14588;
    float _14750 = asfloat(_11987);
    float _1100 = _14694 * _14750;
    float _1101 = _14696 * _14750;
    float _1102 = _1097 * _14750;
    float _1103 = _14698 * _14750;
    float _1104 = _1099 * _14750;
    float _1105 = _1098 * _14750;
    float _1106 = asfloat(_11986) + 1.0f;
    float _1107 = _1106 * 0.5f;
    float _1108 = asfloat(heap_bab(_14560).Load(min(((_14726 < _14571) ? 316u : _14726), 2147483584u))) - _14725;
    float _1109 = rcp(gl_FragCoord.w) - _14725;
    float _1110 = rcp(_1108);
    uint _14772 = asuint(_1110);
    uint _14775 = (_14772 >> 23u) & 255u;
    bool _14779 = _14775 == 255u;
    bool _14780 = (_14772 & 8388607u) == 0u;
    uint _14785 = _14779 ? 9u : ((_14775 == 0u) ? (_14780 ? 6u : 7u) : 8u);
    float _14797 = asfloat((((516u >> (((!_14780) && _14779) ? uint((_14772 & 4194304u) != 0u) : (((_14772 >> 31u) != 0u) ? (11u - _14785) : _14785))) & 1u) != 0u) ? (2147483647u & _14772) : _14772);
    float _1111 = _14797 * _1109;
    float _14802 = clamp((_1111), 0.0f, 1.0f);
    float _1112 = 1.0f - sqrt(abs(_14741));
    uint _14810;
    if (_14741 > 0.0f)
    {
        float _1113 = rcp(_1112);
        _14810 = asuint(_1113);
    }
    else
    {
        _14810 = asuint(_1112);
    }
    float _1114 = _14749 - _14802;
    float _14811 = asfloat(_14810);
    float _1115 = _1114 * _14811;
    float _14815 = (_1115);
    bool _14816 = _14749 > _14802;
    float _1116 = _14815 + _14802;
    float _1117 = _14749 * _14802;
    float _14822 = _14816 ? ((_1117)) : _14802;
    float _1118 = rcp((_14816 ? _1116 : _14815));
    float _14823 = _14816 ? _1118 : _14815;
    float _1119 = _14822 * _14823;
    float _14828 = _14816 ? ((_1119)) : _14802;
    bool _14829 = !_14816;
    float _1120 = 1.00000095367431640625f - _14828;
    float _1121 = 1.0f - _14749;
    float _14831 = _14829 ? _1121 : _14696;
    float _1122 = (-1.0f) + _14828;
    float _14832 = _14829 ? _1122 : _14828;
    float _1123 = (_14829 ? _1120 : _1114) - _14823;
    float _1124 = _14831 * _14832;
    float _1125 = rcp((_14829 ? _1123 : _14823));
    float _14841 = _14829 ? mad(_14829 ? ((_1124)) : _14828, _14829 ? _1125 : _14823, 1.0f) : _14828;
    uint _14843 = 1520u + _14571;
    float _1126 = _14717 - _14709;
    uint _14861 = QuadReadAcrossX(0u);
    float _14862 = mad(_1126, clamp(((asuint(_14841) & 2147483647u) == 0u) ? _14841 : max(_14841, _14841), 0.0f, 1.0f), _14709);
    float _1127 = (-0.0f) - mad(_7607, _7612, 0.0f);
    float _1128 = (-0.0f) - mad(_14225, mad(_7604, _7612, 0.0f), 0.0f);
    float _1129 = (-0.4941176474094390869140625f) + _1107;
    float _1130 = (-0.0f) - _14213;
    float _14864 = mad(_1130, mad(_7610, _7612, 0.0f), mad(_14216, _1127, _1128));
    uint _14865 = asuint(_14864);
    uint _14874 = tbl_15;
    bool _14876 = (_14874 >> 31u) != 0u;
    uint _14879 = min((_14876 ? HEAP_VIEW_SLOT : _14874), NULL_SLOT);
    uint _14890 = _14876 ? (_14874 << 4u) : _8.Load(min((min(_14874, 2097151u) << 2u), 2147483584u));
    uint _14891 = 68u + _14890;
    float _14898 = asfloat(heap_bab(_14879).Load(min(((_14891 < _14890) ? 68u : _14891), 2147483584u)));
    uint _14899 = 72u + _14890;
    float _14906 = asfloat(heap_bab(_14879).Load(min(((_14899 < _14890) ? 72u : _14899), 2147483584u)));
    float _1131 = _14862 * _1129;
    float _14910 = (_1131);
    float _14918 = (((1043451567u | _14865) & 2147483647u) == 0u) ? asfloat(1043451567u & _14865) : max(0.17363999783992767333984375f, _14864);
    uint _14920 = QuadReadAcrossY(_14861);
    float _14922 = float(((heap_bab(_14560).Load(min(((_14843 < _14571) ? 1520u : _14843), 2147483584u)) + 19u) & 63u) & 255u);
    float _14924 = mad(5.588237762451171875f, _14922, gl_FragCoord.y);
    precise float _1132 = 0.005837149918079376220703125f * _14924;
    float _1133 = _14898 * 0.5f;
    float _14932 = frac(mad(0.067110560834407806396484375f, mad(5.588237762451171875f, _14922, gl_FragCoord.x), (_1132)));
    float _14934 = (_14932 >= 1.0f) ? 0.999999940395355224609375f : _14932;
    precise float _1134 = 52.98291778564453125f * _14934;
    float _1135 = _14906 * 0.5f;
    float _14939 = frac((_1134));
    float _14941 = (_14939 >= 1.0f) ? 0.999999940395355224609375f : _14939;
    float _1136 = rcp(TEXCOORD_19.w);
    float _1137 = TEXCOORD_19.x * _1136;
    float _1138 = TEXCOORD_19.y * _1136;
    uint _15041;
    uint _15042;
    uint _15043;
    uint _15044;
    uint _15045;
    uint _15046;
    uint _15047;
    uint _15048;
    bool _15049;
    if (_14861 != (-_14920))
    {
        float _15028 = asfloat(_9950);
        _15041 = 0u;
        _15042 = uint(0.0f < _3237);
        _15043 = asuint(_2738);
        _15044 = uint(_14064 || (_14069 || _14052));
        _15045 = uint(0.0f < _14059);
        _15046 = uint(0.0f < _14445);
        _15047 = uint((0.0f < _15028) || (0.0f > _15028));
        _15048 = _14062;
        _15049 = 0u != _9955;
    }
    else
    {
        float _1139 = asfloat(QuadReadAcrossX(_3238)) + _3237;
        uint _14958 = QuadReadAcrossX(0u);
        precise float _1140 = asfloat(QuadReadAcrossX(_9945)) + _14056;
        precise float _1141 = asfloat(QuadReadAcrossX(_14442)) + _14445;
        precise float _1142 = asfloat(QuadReadAcrossX(2147483647u & _9950)) + abs(asfloat(_9950));
        float _1143 = _1139 + asfloat(QuadReadAcrossY(asuint(_1139)));
        precise float _1144 = asfloat(QuadReadAcrossY(_14958)) + asfloat(_14958);
        precise float _1145 = _1140 + asfloat(QuadReadAcrossY(asuint(_1140)));
        precise float _1146 = _1141 + asfloat(QuadReadAcrossY(asuint(_1141)));
        precise float _1147 = _1142 + asfloat(QuadReadAcrossY(asuint(_1142)));
        precise float _1148 = asfloat(QuadReadAcrossX(_9943)) + _14063;
        uint _14986 = QuadReadAcrossX(_9955);
        uint _14987 = uint(0.0f < _1144);
        precise float _1149 = asfloat(QuadReadAcrossX(_9942)) + _14051;
        uint _14991 = QuadReadAcrossY(asuint(_1148));
        uint _14992 = _14986 + _9955;
        bool _14993 = IsHelperLane();
        uint _14994 = WaveReadFirstLane(_14987, _14993);
        bool _14995 = IsHelperLane();
        uint _15001 = QuadReadAcrossY(asuint(_1149));
        precise float _1150 = asfloat(QuadReadAcrossX(_9944)) + _14068;
        precise float _1151 = asfloat(_14991) + _1148;
        precise float _1152 = asfloat(QuadReadAcrossX(_9953)) + _14059;
        precise float _1153 = asfloat(_15001) + _1149;
        uint _15011 = QuadReadAcrossY(_14992);
        precise float _1154 = asfloat(QuadReadAcrossY(asuint(_1150))) + _1150;
        precise float _1155 = _1152 + asfloat(QuadReadAcrossY(asuint(_1152)));
        _15041 = _14995 ? _14987 : _14994;
        _15042 = uint(0.0f < _1143);
        _15043 = _15001;
        _15044 = uint((0.0f < _1154) || ((0.0f < _1151) || (0.0f < _1153)));
        _15045 = uint(0.0f < _1155);
        _15046 = uint(0.0f < _1146);
        _15047 = uint(0.0f < _1147);
        _15048 = uint(0.0f < _1145);
        _15049 = _14992 != (-_15011);
    }
    bool _15052 = _15041 != 0u;
    uint _15053 = 1u & _14543;
    bool _15056 = (1u == (1u & (_14543 >> 14u))) && _15052;
    uint _15057 = _15056 ? 0u : _13942;
    uint _15110;
    uint _15111;
    if (1u == _15053)
    {
        uint _15071 = 1568u + _14571;
        precise float _1156 = ddx(asfloat(_14546));
        precise float _1157 = ddy(asfloat(_14546));
        precise float _1158 = ddx(asfloat(_14544));
        precise float _1159 = ddy(asfloat(_14544));
        precise float _1160 = _1156 * _1156;
        precise float _1161 = _1157 * _1157;
        precise float _1162 = ddx(asfloat(_14545));
        precise float _1163 = ddy(asfloat(_14545));
        precise float _1164 = mad(_1163, _1163, mad(_1159, _1159, _1161)) + mad(_1162, _1162, mad(_1158, _1158, _1160));
        precise float _1165 = asfloat(ld_12) + 1.0f;
        precise float _1166 = 0.15915493667125701904296875f * _1164;
        float _15094 = (_1166);
        precise float _1167 = _15094 * _1165;
        float _15098 = (_1167);
        uint _15101 = 1043878380u | asuint(_15098);
        precise float _1168 = sqrt(((_15101 & 2147483647u) == 0u) ? asfloat(_15101) : min(0.180000007152557373046875f, _15098)) + asfloat(_14443);
        _15110 = asuint(clamp(_1168, 0.0f, 1.0f));
        _15111 = asuint(_1163);
    }
    else
    {
        _15110 = _14443;
        _15111 = _15043;
    }
    bool _15113 = 0u == (8u & _14543);
    uint _15172;
    uint _15173;
    if (_15113)
    {
        uint _15170;
        uint _15171;
        if (0u == (128u & _14543))
        {
            uint _15131 = 1568u + _14571;
            float _1169 = ddx(asfloat(_14436));
            float _1170 = ddy(asfloat(_14436));
            float _1171 = ddx(asfloat(_14437));
            float _1172 = ddy(asfloat(_14437));
            float _1173 = _1169 * _1169;
            float _1174 = _1170 * _1170;
            float _1175 = ddx(asfloat(_14438));
            float _1176 = ddy(asfloat(_14438));
            float _1177 = mad(_1176, _1176, mad(_1172, _1172, _1174)) + mad(_1175, _1175, mad(_1171, _1171, _1173));
            float _1178 = asfloat(ld_12) + 1.0f;
            float _1179 = 0.15915493667125701904296875f * _1177;
            float _15153 = (_1179);
            float _1180 = _15153 * _1178;
            float _15157 = (_1180);
            uint _15160 = 1043878380u | asuint(_15157);
            float _1181 = sqrt(((_15160 & 2147483647u) == 0u) ? asfloat(_15160) : min(0.180000007152557373046875f, _15157)) + asfloat(_15057);
            _15170 = asuint(clamp(_1181, 0.0f, 1.0f));
            _15171 = _3299;
        }
        else
        {
            _15170 = _15057;
            _15171 = _3299;
        }
        _15172 = _15170;
        _15173 = _15171;
    }
    else
    {
        _15172 = _15057;
        _15173 = _15111;
    }
    uint _15223;
    if (_15113)
    {
        _15223 = _15173;
    }
    else
    {
        uint _15186 = 1568u + _14571;
        float _1182 = ddx(asfloat(_14436));
        float _1183 = ddy(asfloat(_14436));
        float _1184 = ddx(asfloat(_14437));
        float _1185 = ddy(asfloat(_14437));
        float _1186 = _1182 * _1182;
        float _1187 = _1183 * _1183;
        float _1188 = ddx(asfloat(_14438));
        float _1189 = ddy(asfloat(_14438));
        float _1190 = mad(_1189, _1189, mad(_1185, _1185, _1187)) + mad(_1188, _1188, mad(_1184, _1184, _1186));
        float _1191 = asfloat(ld_12) + 1.0f;
        float _1192 = 0.15915493667125701904296875f * _1190;
        float _15208 = (_1192);
        float _1193 = _15208 * _1191;
        float _15212 = (_1193);
        uint _15215 = 1043878380u | asuint(_15212);
        float _1194 = sqrt(((_15215 & 2147483647u) == 0u) ? asfloat(_15215) : min(0.180000007152557373046875f, _15212)) + _3298;
        _15223 = asuint(clamp(_1194, 0.0f, 1.0f));
    }
    float _15224 = asfloat(_14436);
    float _15226 = asfloat(_14437);
    precise float _1195 = abs(_15224) + abs(_15226);
    float _1196 = 1.0f - asfloat(_15172);
    float _15229 = asfloat(_14438);
    precise float _1197 = _1195 + abs(_15229);
    float _1198 = rcp(_1197);
    precise float _1199 = _15226 * _1198;
    precise float _1200 = _15224 * _1198;
    precise float _1201 = (-0.0f) - _1198;
    precise float _1202 = _15229 * _1201;
    float _15242 = clamp((_1202), 0.0f, 1.0f);
    precise float _1203 = (-0.0f) - _15242;
    uint _15251 = uint(mad(2047.5f, mad(_15226, _1198, (0.0f <= ((_1199))) ? _15242 : _1203), 2047.5f));
    float _15254 = float(_15251 & 255u);
    uint _15256 = (uint(mad(2047.5f, mad(_15224, _1198, (0.0f <= ((_1200))) ? _15242 : _1203), 2047.5f)) << 12u) | _15251;
    float _1204 = 0.0039215688593685626983642578125f * _15254;
    float _15261 = float((_15256 >> 8u) & 255u);
    float _15264 = float((_15256 >> 16u) & 255u);
    float _1205 = 0.0039215688593685626983642578125f * _15261;
    float _1206 = 0.0039215688593685626983642578125f * _15264;
    uint _15272 = (uint(_15261) << 8u) | uint(_15254);
    float _15281 = mad(0.0004884005174972116947174072265625f, float(4095u & _15272), -1.0f);
    float _15282 = mad(0.0004884005174972116947174072265625f, float((((uint(_15264) << 16u) | _15272) >> 12u) & 4095u), -1.0f);
    precise float _1207 = 1.0f - abs(_15281);
    precise float _1208 = _1207 - abs(_15282);
    precise float _1209 = (-0.0f) - _1208;
    float _15292 = clamp(((asuint(_1209) & 2147483647u) == 0u) ? _1209 : max(_1209, _1209), 0.0f, 1.0f);
    precise float _1210 = (-0.0f) - _15292;
    precise float _1211 = ((0.0f <= _15281) ? _1210 : _15292) + _15281;
    precise float _1212 = ((0.0f <= _15282) ? _1210 : _15292) + _15282;
    precise float _1213 = _1212 * _1212;
    float _15298 = rsqrt(mad(_1208, _1208, mad(_1211, _1211, _1213)));
    precise float _1214 = _1211 * _15298;
    float _15302 = (_1214);
    precise float _1215 = _1212 * _15298;
    float _15306 = (_1215);
    precise float _1216 = _15298 * _1208;
    float _15310 = (_1216);
    bool _15313 = 0u != _15042;
    uint _15314 = _15313 ? _3238 : ((0u == _14543) ? 1056964608u : 0u);
    uint _15315 = 4096u & _14543;
    bool _15317 = 135168u == _15315;
    bool _15318 = !_15052;
    bool _15319 = _15317 ? _15318 : true;
    uint _15344;
    uint _15345;
    if (_15319)
    {
        _15344 = _15313 ? 5u : 0u;
        _15345 = _15315;
    }
    else
    {
        float _1217 = (-0.066666670143604278564453125f) + _3237;
        float _15327 = _15313 ? clamp(mad(0.13333334028720855712890625f, _14941, _15313 ? _1217 : _3237), 0.0f, 1.0f) : _3237;
        float _1218 = 15.0f * _15327;
        float _15330 = _15313 ? ((_1218)) : _3237;
        uint _15331 = asuint(_15330);
        uint _15335 = _15313 ? ((_15313 ? uint(_15330) : _15331) << 4u) : _15331;
        float _15339 = _15313 ? float(_15335 & 255u) : asfloat(_15335);
        float _1219 = 0.0039215688593685626983642578125f * _15339;
        _15344 = asuint(_15313 ? ((_1219)) : 0.0f);
        _15345 = _15313 ? 27u : 26u;
    }
    uint _15368;
    uint _15369;
    if (_15317 && _15052)
    {
        _15368 = _15344;
        _15369 = _15345;
    }
    else
    {
        bool _15351 = 0u != _15048;
        uint _15352 = 1u & (_14543 >> 9u);
        bool _15353 = 1u == _15352;
        bool _15355 = _15353 && (_15351 && _15319);
        uint _15358 = _15355 ? _9945 : _15344;
        bool _15363 = _15353 ? (_15351 ? false : _15319) : _15319;
        _15368 = _15363 ? (_15056 ? 0u : _15314) : _15358;
        _15369 = _15363 ? (_15056 ? 10u : _15358) : (_15355 ? (((_15355 ? (_14543 >> 11u) : _15352) & 16u) | 9u) : _15345);
    }
    uint _15370 = 5u & _14543;
    bool _15371 = 0u != _15046;
    bool _15372 = 0u != _15047;
    bool _15373 = 5u == _15370;
    bool _15374 = !_15371;
    bool _15376 = _15373 ? (_15372 ? _15374 : true) : true;
    uint _15518;
    uint _15519;
    uint _15520;
    uint _15521;
    uint _15522;
    uint _15523;
    uint _15524;
    uint _15525;
    uint _15526;
    uint _15527;
    uint _15528;
    uint _15529;
    uint _15530;
    uint _15531;
    uint _15532;
    if (_15376)
    {
        _15518 = asuint(_72);
        _15519 = _15370;
        _15520 = _14544;
        _15521 = _14545;
        _15522 = _15368;
        _15523 = _14546;
        _15524 = asuint(_15302);
        _15525 = asuint(_15306);
        _15526 = _15223;
        _15527 = _15369;
        _15528 = _15314;
        _15529 = _15053;
        _15530 = _15044;
        _15531 = _15045;
        _15532 = _9947;
    }
    else
    {
        bool _15382 = _15373 && (_15372 && _15371);
        float _15385 = mad(_14941, 0.0317460335791110992431640625f, -0.01587301678955554962158203125f);
        float _15386 = asfloat(((0.0f <= _15310) && _15382) ? 1065353216u : 3212836864u);
        precise float _1220 = _15386 + _15310;
        precise float _1221 = _15302 * _15386;
        float _15390 = (_1221);
        float _1222 = rcp(_1220);
        precise float _1223 = _15390 * _15302;
        precise float _1224 = _1222 * _15306;
        float _15398 = (_1224);
        float _15399 = mad((_1223), _1222, -1.0f);
        precise float _1225 = _15398 * _15302;
        float _15402 = (_1225);
        precise float _1226 = (-0.0f) - _15386;
        float _15404 = mad(_15398, _15306, _1226);
        precise float _1227 = _15402 * _15386;
        float _15407 = (_1227);
        float _15408 = asfloat(_14045);
        precise float _1228 = _15408 * _15404;
        precise float _1229 = _15408 * _15407;
        float _15416 = asfloat(_14043);
        float _15418 = asfloat(_14546);
        precise float _1230 = _15418 * _15407;
        float _15423 = asfloat(_14044);
        float _15425 = asfloat(_14544);
        float _15428 = mad(1.41421353816986083984375f, mad(_15423, _15306, mad(_15416, _15402, (_1228))), _15385);
        uint _15429 = asuint(_15428);
        float _15430 = asfloat(_14545);
        float _15431 = mad(_15430, _15390, mad(_15425, _15399, (_1230)));
        float _15432 = mad(1.41421353816986083984375f, mad(_15423, _15390, mad(_15416, _15399, (_1229))), _15385);
        float _15434 = min(_15428, -1.0f);
        float _15441 = ((_15429 & 2147483647u) > 2139095040u) ? min(_15434, 1.0f) : max(_15434, min(max(_15428, -1.0f), 1.0f));
        float _15442 = min(_15432, -1.0f);
        float _15449 = ((asuint(_15432) & 2147483647u) > 2139095040u) ? min(_15442, 1.0f) : max(_15442, min(max(_15432, -1.0f), 1.0f));
        precise float _1231 = 63.0f * _15441;
        precise float _1232 = _15418 * _15306;
        precise float _1233 = _15418 * _15404;
        precise float _1234 = 63.0f * _15449;
        float _15462 = float(int(uint(int((_1231)))));
        float _15463 = mad(_15430, _15310, mad(_15425, _15302, (_1232)));
        float _15465 = mad(_15430, _15306, mad(_15425, _15402, (_1233)));
        float _15468 = float(_9948 & 255u);
        float _15470 = float(int(uint(int((_1234)))));
        precise float _1235 = 0.01587301678955554962158203125f * _15462;
        float _15473 = (_1235);
        precise float _1236 = abs(_15431) + _15463;
        precise float _1237 = 0.01587301678955554962158203125f * _15470;
        float _15476 = (_1237);
        precise float _1238 = _15476 * _15473;
        float _15481 = abs(_15473);
        float _15482 = abs(_15476);
        bool _15483 = _15481 < _15482;
        uint _15487 = asuint(_15481) | asuint(_15482);
        float _15491 = ((_15487 & 2147483647u) == 0u) ? asfloat(_15487) : min(_15481, _15482);
        float _1239 = 0.501960813999176025390625f * _15468;
        bool _15494 = 0.0f > ((_1238));
        precise float _1240 = _1236 + abs(_15465);
        float _1241 = 0.24705882370471954345703125f * _15491;
        float _1242 = rcp(_1240);
        precise float _1243 = _15465 + _15431;
        precise float _1244 = _1243 * 0.5f;
        float _1245 = _15431 - _15465;
        float _1246 = _1245 * 0.5f;
        float _15510 = float((uint(_15494 ? (_15483 ? false : _15382) : (_15483 && _15382)) | ((_15494 && _15382) ? 2u : 0u)) & 255u);
        _15518 = asuint(mad(_1246, _1242, 0.5f));
        _15519 = asuint(mad(_1244, _1242, 0.5f));
        _15520 = asuint(_1242);
        _15521 = asuint(_15510);
        _15522 = asuint(mad(0.4980392158031463623046875f, _14445, (_1239)));
        _15523 = asuint(_15465);
        _15524 = asuint(_1244);
        _15525 = asuint(_15468);
        _15526 = asuint(_15390);
        _15527 = asuint(_15402);
        _15528 = 13u;
        _15529 = asuint(_15470);
        _15530 = asuint(_15463);
        _15531 = _15429;
        _15532 = asuint(mad(0.2509804069995880126953125f, _15510, (_1241)));
    }
    uint _18744;
    uint _18745;
    uint _18746;
    uint _18747;
    uint _18748;
    uint _18749;
    if (_15373 && (_15372 && _15371))
    {
        _18744 = _15518;
        _18745 = _15519;
        _18746 = _15110;
        _18747 = _15522;
        _18748 = _15528;
        _18749 = _15532;
    }
    else
    {
        uint _15538 = 32769u & _14543;
        bool _15539 = 0u != uint(_15049);
        bool _15540 = 32769u == _15538;
        bool _15542 = _15373 ? (_15372 || _15374) : _15374;
        uint _15761;
        uint _15762;
        uint _15763;
        uint _15764;
        uint _15765;
        uint _15766;
        uint _15767;
        uint _15768;
        uint _15769;
        uint _15770;
        uint _15771;
        uint _15772;
        uint _15773;
        if (_15540 ? (_15539 ? _15542 : true) : true)
        {
            _15761 = _15518;
            _15762 = _15538;
            _15763 = _15110;
            _15764 = _14442;
            _15765 = _15520;
            _15766 = _15521;
            _15767 = _15522;
            _15768 = _15523;
            _15769 = _15526;
            _15770 = _15527;
            _15771 = _15528;
            _15772 = _15529;
            _15773 = _15530;
        }
        else
        {
            uint _15549 = 65536u & _14543;
            bool _15553 = _15540 && (_15539 && (_15373 ? (_15372 ? false : _15371) : _15371));
            float _15556 = asfloat(((0.0f <= _15310) && _15553) ? 1065353216u : 3212836864u);
            precise float _1247 = _15556 + _15310;
            float _15557 = asfloat(_15524);
            precise float _1248 = _15557 * _15556;
            float _15561 = (_1248);
            float _1249 = rcp(_1247);
            precise float _1250 = _15561 * _15557;
            float _15568 = asfloat(_15525);
            precise float _1251 = _1249 * _15568;
            float _15572 = (_1251);
            uint _15574 = 248u & ((_9955 << 3u) + 248u);
            float _15575 = mad((_1250), _1249, -1.0f);
            precise float _1252 = _15572 * _15557;
            float _15579 = (_1252);
            precise float _1253 = _15579 * _15556;
            float _15583 = (_1253);
            precise float _1254 = (-0.0f) - _15556;
            float _15585 = mad(_15572, _15568, _1254);
            bool _15587 = 0u == _15549;
            bool _15588 = _15373 && _15372;
            uint _15676;
            uint _15677;
            uint _15678;
            uint _15679;
            uint _15680;
            uint _15681;
            uint _15682;
            if (_15587 ? _15588 : true)
            {
                _15676 = _15574;
                _15677 = asuint(_15561);
                _15678 = asuint(_15579);
                _15679 = asuint(_15575);
                _15680 = asuint(_15585);
                _15681 = asuint(_15583);
                _15682 = asuint(_15572);
            }
            else
            {
                float _15593 = asfloat(_14045);
                precise float _1255 = _15593 * _15585;
                precise float _1256 = _15593 * _15583;
                float _15601 = mad(_14941, 0.007843137718737125396728515625f, -0.0039215688593685626983642578125f);
                float _15602 = asfloat(_14043);
                float _15605 = asfloat(_14044);
                float _15608 = mad(1.41421353816986083984375f, mad(_15605, _15568, mad(_15602, _15579, (_1255))), _15601);
                float _15610 = mad(1.41421353816986083984375f, mad(_15605, _15561, mad(_15602, _15575, (_1256))), _15601);
                uint _15611 = asuint(_15610);
                float _15612 = min(_15608, -1.0f);
                float _15619 = ((asuint(_15608) & 2147483647u) > 2139095040u) ? min(_15612, 1.0f) : max(_15612, min(max(_15608, -1.0f), 1.0f));
                float _15620 = min(_15610, -1.0f);
                float _15627 = ((_15611 & 2147483647u) > 2139095040u) ? min(_15620, 1.0f) : max(_15620, min(max(_15610, -1.0f), 1.0f));
                precise float _1257 = 255.0f * _15619;
                precise float _1258 = 255.0f * _15627;
                float _15634 = float(int(uint(int((_1257)))));
                float _15635 = float(int(uint(int((_1258)))));
                precise float _1259 = 0.0039215688593685626983642578125f * _15634;
                float _15637 = (_1259);
                precise float _1260 = 0.0039215688593685626983642578125f * _15635;
                float _15639 = (_1260);
                float _15640 = abs(_15637);
                float _15641 = abs(_15639);
                bool _15643 = _15587 && _15553;
                uint _15650 = asuint(_15640) | asuint(_15641);
                uint _15658 = ((0.0f > _15637) && _15643) ? 2u : 0u;
                float _15661 = float(_9948 & 255u);
                precise float _1261 = 0.501960813999176025390625f * _15661;
                float _15671 = float((((uint((_15640 < _15641) && _15643) | _15574) | _15658) | (((0.0f > _15639) && _15643) ? 4u : 0u)) & 255u);
                precise float _1262 = 0.0039215688593685626983642578125f * _15671;
                _15676 = asuint(_15671);
                _15677 = asuint(((_15650 & 2147483647u) == 0u) ? asfloat(_15650) : min(_15640, _15641));
                _15678 = asuint(mad(0.4980392158031463623046875f, _14445, (_1261)));
                _15679 = asuint((_1262));
                _15680 = _15658;
                _15681 = 14u;
                _15682 = _15611;
            }
            uint _15747;
            uint _15748;
            uint _15749;
            uint _15750;
            uint _15751;
            uint _15752;
            uint _15753;
            uint _15754;
            uint _15755;
            uint _15756;
            uint _15757;
            uint _15758;
            uint _15759;
            if (_15587 || _15588)
            {
                _15747 = _15676;
                _15748 = _15677;
                _15749 = _15110;
                _15750 = _14442;
                _15751 = _15520;
                _15752 = _15521;
                _15753 = _15678;
                _15754 = _15523;
                _15755 = _15679;
                _15756 = _15680;
                _15757 = _15681;
                _15758 = _15682;
                _15759 = _15549;
            }
            else
            {
                float _15687 = asfloat(_15523);
                precise float _1263 = _15687 * _15568;
                float _15691 = asfloat(_15681);
                precise float _1264 = _15687 * _15691;
                float _15695 = asfloat(_15680);
                precise float _1265 = _15687 * _15695;
                float _15699 = mad(_14941, 0.13333334028720855712890625f, -0.066666670143604278564453125f);
                float _15701 = asfloat(_15520);
                precise float _1266 = asfloat(_15110) + _15699;
                float _15709 = clamp(_1266, 0.0f, 1.0f);
                precise float _1267 = _15699 + _14445;
                float _15710 = clamp(_1267, 0.0f, 1.0f);
                float _15711 = asfloat(_15521);
                float _15712 = mad(_15711, _15310, mad(_15701, _15557, (_1263)));
                float _15715 = mad(_15711, asfloat(_15677), mad(_15701, asfloat(_15679), (_1264)));
                float _15716 = mad(_15711, _15568, mad(_15701, asfloat(_15678), (_1265)));
                precise float _1268 = 15.0f * _15709;
                precise float _1269 = 15.0f * _15710;
                float _15723 = float((_15676 | _9948) & 255u);
                float _1270 = abs(_15715) + _15712;
                precise float _1271 = _15715 - _15716;
                precise float _1272 = _1271 * 0.5f;
                float _1273 = 0.0039215688593685626983642578125f * _15723;
                float _1274 = _1270 + abs(_15716);
                float _1275 = _15716 + _15715;
                float _1276 = _1275 * 0.5f;
                float _1277 = rcp(_1274);
                float _15737 = float(((uint((_1268)) << 4u) | uint((_1269))) & 255u);
                float _1278 = 0.0039215688593685626983642578125f * _15737;
                _15747 = asuint(_15723);
                _15748 = asuint(mad(_1276, _1277, 0.5f));
                _15749 = asuint(mad(_1272, _1277, 0.5f));
                _15750 = asuint(_1276);
                _15751 = asuint(_1272);
                _15752 = asuint(_15737);
                _15753 = asuint((_1278));
                _15754 = asuint(_15716);
                _15755 = asuint((_1273));
                _15756 = _15680;
                _15757 = 15u;
                _15758 = asuint(_15712);
                _15759 = asuint(_15699);
            }
            _15761 = _15747;
            _15762 = _15748;
            _15763 = _15749;
            _15764 = _15750;
            _15765 = _15751;
            _15766 = _15752;
            _15767 = _15753;
            _15768 = _15754;
            _15769 = _15755;
            _15770 = _15756;
            _15771 = _15757;
            _15772 = _15758;
            _15773 = _15759;
        }
        uint _18737;
        uint _18738;
        uint _18739;
        uint _18740;
        uint _18741;
        uint _18742;
        if (_15540 ? (_15539 ? _15371 : false) : false)
        {
            _18737 = _15763;
            _18738 = _15762;
            _18739 = _15769;
            _18740 = _15767;
            _18741 = _15771;
            _18742 = _15532;
        }
        else
        {
            uint _15779 = 3u & _14543;
            bool _15780 = 0u != _15531;
            bool _15781 = 3u == _15779;
            bool _15782 = _15539 || _15542;
            bool _15783 = _15540 ? _15782 : _15542;
            uint _15883;
            uint _15884;
            uint _15885;
            uint _15886;
            uint _15887;
            uint _15888;
            uint _15889;
            uint _15890;
            uint _15891;
            uint _15892;
            uint _15893;
            uint _15894;
            if (_15781 ? (_15780 ? _15783 : true) : true)
            {
                _15883 = _15761;
                _15884 = _15779;
                _15885 = _15763;
                _15886 = _15764;
                _15887 = _15765;
                _15888 = _15767;
                _15889 = _15769;
                _15890 = _15770;
                _15891 = _15771;
                _15892 = _15772;
                _15893 = _15773;
                _15894 = _15532;
            }
            else
            {
                float _15790 = asfloat(_15768);
                float _15791 = asfloat(_15525);
                precise float _1279 = _15790 * _15791;
                float _1280 = 0.3333333432674407958984375f * _14059;
                bool _15800 = _15373 ? (_15372 ? false : _15371) : _15371;
                float _15807 = asfloat(_15765);
                float _15808 = asfloat(_15524);
                float _15810 = asfloat(((0.0f <= _15310) && (_15781 && (_15780 && (_15540 ? (_15539 ? false : _15800) : _15800)))) ? 1065353216u : 3212836864u);
                precise float _1281 = _15810 + _15310;
                precise float _1282 = _15808 * _15810;
                float _15814 = (_1282);
                float _15815 = asfloat(_15766);
                float _15816 = mad(_15815, _15310, mad(_15807, _15808, (_1279)));
                float _1283 = rcp(_1281);
                precise float _1284 = _15814 * _15808;
                precise float _1285 = _1283 * _15791;
                float _15823 = (_1285);
                float _15825 = mad(_14941, 0.13333334028720855712890625f, -0.066666670143604278564453125f);
                precise float _1286 = _15823 * _15808;
                float _15828 = (_1286);
                float _1287 = asfloat(_15763) + _15825;
                float _15831 = clamp(_1287, 0.0f, 1.0f);
                precise float _1288 = _15828 * _15810;
                float _15834 = (_1288);
                precise float _1289 = (-0.0f) - _15810;
                float _15836 = mad(_15823, _15791, _1289);
                float _1290 = 15.0f * _15831;
                precise float _1291 = _15790 * _15834;
                precise float _1292 = _15790 * _15836;
                float _1293 = _15825 + asfloat(_15764);
                float _15848 = clamp(_1293, 0.0f, 1.0f);
                float _15851 = float(_9948 & 255u);
                float _15852 = mad(_15815, _15814, mad(_15807, mad((_1284), _1283, -1.0f), (_1291)));
                float _1294 = 15.0f * _15848;
                float _15855 = mad(_15815, _15791, mad(_15807, _15828, (_1292)));
                float _1295 = 0.501960813999176025390625f * _15851;
                float _1296 = abs(_15852) + _15816;
                precise float _1297 = _15855 + _15852;
                precise float _1298 = _1297 * 0.5f;
                float _1299 = _1296 + abs(_15855);
                float _1300 = _15852 - _15855;
                float _1301 = _1300 * 0.5f;
                float _1302 = rcp(_1299);
                float _15865 = asfloat(_9952);
                float _15870 = clamp(((_9952 & 2147483647u) == 0u) ? _15865 : max(_15865, _15865), 0.0f, 1.0f);
                float _15873 = float(((uint((_1290)) << 4u) | uint((_1294))) & 255u);
                float _1303 = 0.0039215688593685626983642578125f * _15873;
                _15883 = asuint(_1301);
                _15884 = asuint(mad(_1298, _1302, 0.5f));
                _15885 = asuint(mad(_1301, _1302, 0.5f));
                _15886 = asuint(_15870);
                _15887 = asuint(_1298);
                _15888 = asuint((_1303));
                _15889 = asuint(mad(0.4980392158031463623046875f, _15870, (_1295)));
                _15890 = asuint(_15828);
                _15891 = 16u;
                _15892 = asuint(_15834);
                _15893 = asuint(_15816);
                _15894 = asuint((_1280));
            }
            uint _18730;
            uint _18731;
            uint _18732;
            uint _18733;
            uint _18734;
            uint _18735;
            if (_15781 ? (_15780 ? _15371 : false) : false)
            {
                _18730 = _15885;
                _18731 = _15884;
                _18732 = _15889;
                _18733 = _15888;
                _18734 = _15891;
                _18735 = _15894;
            }
            else
            {
                uint _15900 = 4097u & _14543;
                bool _15901 = 4097u == _15900;
                bool _15902 = _15371 ? _15318 : true;
                bool _15904 = _15373 ? (_15372 || _15902) : _15902;
                bool _15906 = _15540 ? (_15539 || _15904) : _15904;
                uint _15983;
                uint _15984;
                uint _15985;
                uint _15986;
                uint _15987;
                uint _15988;
                uint _15989;
                uint _15990;
                uint _15991;
                uint _15992;
                uint _15993;
                if (_15901 ? (_15781 ? (_15780 || _15906) : _15906) : true)
                {
                    _15983 = _15883;
                    _15984 = _15900;
                    _15985 = _15887;
                    _15986 = _15766;
                    _15987 = _15888;
                    _15988 = _15889;
                    _15989 = _15890;
                    _15990 = _15891;
                    _15991 = _15892;
                    _15992 = _15893;
                    _15993 = _15894;
                }
                else
                {
                    float _15914 = asfloat(_15768);
                    float _15915 = asfloat(_15525);
                    precise float _1304 = _15914 * _15915;
                    bool _15920 = _15371 && _15052;
                    bool _15922 = _15373 ? (_15372 ? false : _15920) : _15920;
                    bool _15924 = _15540 ? (_15539 ? false : _15922) : _15922;
                    float _15930 = asfloat(_15887);
                    float _15931 = asfloat(_15524);
                    float _15933 = asfloat(((0.0f <= _15310) && (_15901 && (_15781 ? (_15780 ? false : _15924) : _15924))) ? 1065353216u : 3212836864u);
                    precise float _1305 = _15933 + _15310;
                    float _1306 = _15931 * _15933;
                    float _15937 = (_1306);
                    float _15939 = asfloat(_15766);
                    float _15940 = mad(_15939, _15310, mad(_15930, _15931, (_1304)));
                    float _1307 = rcp(_1305);
                    float _1308 = _15937 * _15931;
                    precise float _1309 = _1307 * _15915;
                    float _15947 = (_1309);
                    precise float _1310 = _15947 * _15931;
                    float _15951 = (_1310);
                    precise float _1311 = _15951 * _15933;
                    float _15955 = (_1311);
                    float _1312 = (-0.0f) - _15933;
                    float _15957 = mad(_15947, _15915, _1312);
                    float _1313 = _15914 * _15955;
                    float _1314 = _15914 * _15957;
                    float _15967 = float(_9948 & 255u);
                    float _15969 = mad(_15939, _15937, mad(_15930, mad((_1308), _1307, -1.0f), (_1313)));
                    float _15970 = mad(_15939, _15915, mad(_15930, _15951, (_1314)));
                    float _1315 = 0.501960813999176025390625f * _15967;
                    float _1316 = abs(_15969) + _15940;
                    float _1317 = _1316 + abs(_15970);
                    float _1318 = rcp(_1317);
                    float _1319 = _15970 + _15969;
                    float _1320 = _1319 * 0.5f;
                    float _1321 = _15969 - _15970;
                    float _1322 = _1321 * 0.5f;
                    _15983 = asuint(mad(_1322, _1318, 0.5f));
                    _15984 = asuint(mad(_1320, _1318, 0.5f));
                    _15985 = asuint(_15967);
                    _15986 = asuint(_1318);
                    _15987 = asuint(mad(0.4980392158031463623046875f, asfloat(_15886), (_1315)));
                    _15988 = asuint(_15937);
                    _15989 = asuint(_15951);
                    _15990 = 17u;
                    _15991 = asuint(_15955);
                    _15992 = asuint(_15940);
                    _15993 = 0u;
                }
                bool _15994 = _15371 && _15052;
                bool _15996 = _15373 ? (_15372 ? _15371 : _15994) : _15994;
                bool _15998 = _15540 ? (_15539 ? _15371 : _15996) : _15996;
                uint _18723;
                uint _18724;
                uint _18725;
                uint _18726;
                uint _18727;
                uint _18728;
                if (_15901 ? (_15781 ? (_15780 ? _15371 : _15998) : _15998) : false)
                {
                    _18723 = _15983;
                    _18724 = _15984;
                    _18725 = _15885;
                    _18726 = _15987;
                    _18727 = _15990;
                    _18728 = _15993;
                }
                else
                {
                    uint _16005 = 12u & _14543;
                    bool _16006 = 12u == _16005;
                    uint _16202;
                    uint _16203;
                    uint _16204;
                    uint _16205;
                    uint _16206;
                    uint _16207;
                    uint _16208;
                    uint _16209;
                    uint _16210;
                    uint _16211;
                    if (_16006 ? false : true)
                    {
                        _16202 = _15983;
                        _16203 = _16005;
                        _16204 = _15885;
                        _16205 = _15886;
                        _16206 = _15985;
                        _16207 = _15986;
                        _16208 = _15768;
                        _16209 = _15524;
                        _16210 = _15990;
                        _16211 = _15993;
                    }
                    else
                    {
                        float _16012 = mad(_14941, 0.0193548388779163360595703125f, -0.00967741943895816802978515625f);
                        bool _16015 = _15540 ? (_15539 ? _15374 : _15376) : _15376;
                        bool _16019 = _15373 ? (_15372 ? _15374 : _15902) : _15902;
                        bool _16021 = _15540 ? (_15539 ? _15374 : _16019) : _16019;
                        bool _16024 = _15901 ? (_15781 ? (_15780 ? _15374 : _16021) : _16021) : (_15781 ? (_15780 ? _15374 : _16015) : _16015);
                        bool _16025 = _16006 && _16024;
                        float _16028 = asfloat(((0.0f <= _15310) && _16025) ? 1065353216u : 3212836864u);
                        float _1323 = _16028 + _15310;
                        float _16029 = asfloat(_15524);
                        float _1324 = _16029 * _16028;
                        float _16033 = (_1324);
                        float _1325 = rcp(_1323);
                        float _1326 = _16033 * _16029;
                        float _16037 = asfloat(_15525);
                        float _1327 = _1325 * _16037;
                        float _16041 = (_1327);
                        float _16043 = mad(_14941, 0.015748031437397003173828125f, -0.0078740157186985015869140625f);
                        float _1328 = _16041 * _16029;
                        float _16046 = (_1328);
                        float _1329 = (-0.0f) - _16028;
                        float _16047 = mad(_16041, _16037, _1329);
                        float _1330 = _16046 * _16028;
                        float _16050 = (_1330);
                        float _16051 = asfloat(_14045);
                        float _1331 = _16051 * _16047;
                        float _1332 = _16051 * _16050;
                        float _16059 = asfloat(_14043);
                        float _16062 = asfloat(_14044);
                        float _1333 = _16012 + asfloat(_11990);
                        float _16066 = clamp(_1333, 0.0f, 1.0f);
                        float _16067 = mad(1.41421353816986083984375f, mad(_16062, _16037, mad(_16059, _16046, (_1331))), _16043);
                        float _16069 = mad(1.41421353816986083984375f, mad(_16062, _16033, mad(_16059, mad((_1326), _1325, -1.0f), (_1332))), _16043);
                        float _16071 = min(_16067, -1.0f);
                        float _16078 = ((asuint(_16067) & 2147483647u) > 2139095040u) ? min(_16071, 1.0f) : max(_16071, min(max(_16067, -1.0f), 1.0f));
                        float _16079 = min(_16069, -1.0f);
                        float _16086 = ((asuint(_16069) & 2147483647u) > 2139095040u) ? min(_16079, 1.0f) : max(_16079, min(max(_16069, -1.0f), 1.0f));
                        float _1334 = 127.0f * _16078;
                        float _1335 = 127.0f * _16086;
                        float _16093 = float(int(uint(int((_1334)))));
                        float _16094 = float(int(uint(int((_1335)))));
                        float _1336 = 0.0078740157186985015869140625f * _16093;
                        float _16096 = (_1336);
                        float _1337 = 0.0078740157186985015869140625f * _16094;
                        float _16099 = (_1337);
                        float _1338 = _16012 + asfloat(_11994);
                        float _16102 = clamp(_1338, 0.0f, 1.0f);
                        float _1339 = _16099 * _16096;
                        float _16107 = abs(_16096);
                        float _16108 = abs(_16099);
                        bool _16109 = _16107 < _16108;
                        uint _16113 = asuint(_16107) | asuint(_16108);
                        bool _16119 = 0.0f > ((_1339));
                        float _16121 = asfloat(_9950);
                        float _1340 = (-0.0f) - _16121;
                        uint _16126 = (_16119 ? (_16109 ? false : _16025) : (_16109 && _16025)) ? 1065353216u : 0u;
                        float _1341 = _16012 + asfloat(_11989);
                        float _16129 = clamp(_1341, 0.0f, 1.0f);
                        bool _16133 = 0.003130800090730190277099609375f < _16102;
                        bool _16134 = _16133 && _16024;
                        float _16136 = _16134 ? log2(_16102) : _16102;
                        float _1342 = 0.4166666567325592041015625f * _16136;
                        float _16143 = _16134 ? mad(_16134 ? exp2(_16134 ? ((_1342)) : _16102) : _16102, 1.05499994754791259765625f, -0.054999999701976776123046875f) : _16102;
                        float _1343 = 12.9200000762939453125f * _16143;
                        float _16147 = (_16133 ? false : _16024) ? ((_1343)) : _16143;
                        bool _16148 = 0.003130800090730190277099609375f < _16066;
                        bool _16149 = _16148 && _16024;
                        float _16151 = _16149 ? log2(_16066) : _16066;
                        float _1344 = 0.4166666567325592041015625f * _16151;
                        float _16158 = _16149 ? mad(_16149 ? exp2(_16149 ? ((_1344)) : _16066) : _16066, 1.05499994754791259765625f, -0.054999999701976776123046875f) : _16066;
                        float _1345 = 12.9200000762939453125f * _16158;
                        float _16162 = (_16148 ? false : _16024) ? ((_1345)) : _16158;
                        bool _16163 = 0.003130800090730190277099609375f < _16129;
                        bool _16164 = _16163 && _16024;
                        float _16166 = _16164 ? log2(_16129) : _16129;
                        float _1346 = 0.4166666567325592041015625f * _16166;
                        float _16173 = _16164 ? mad(_16164 ? exp2(_16164 ? ((_1346)) : _16129) : _16129, 1.05499994754791259765625f, -0.054999999701976776123046875f) : _16129;
                        float _1347 = 12.9200000762939453125f * _16173;
                        float _16177 = (_16163 ? false : _16024) ? ((_1347)) : _16173;
                        float _1348 = 31.0f * _16147;
                        float _1349 = 31.0f * _16162;
                        float _1350 = 31.0f * _16177;
                        uint _16185 = uint((_1349));
                        uint _16188 = (_16185 << 5u) | uint((_1348));
                        float _16192 = float(_16188 & 255u);
                        float _16195 = float((((uint((_1350)) << 10u) | _16188) >> 8u) & 255u);
                        float _1351 = 0.0039215688593685626983642578125f * _16192;
                        float _1352 = 0.0039215688593685626983642578125f * _16195;
                        _16202 = asuint((_1352));
                        _16203 = asuint((_1351));
                        _16204 = asuint(mad(0.501960813999176025390625f, asfloat(_16126), mad(0.24901960790157318115234375f, (_16119 && _16025) ? _1340 : _16121, 0.24901960790157318115234375f)));
                        _16205 = _16185;
                        _16206 = asuint(_16096);
                        _16207 = asuint(_16099);
                        _16208 = asuint(_16012);
                        _16209 = _16126;
                        _16210 = 18u;
                        _16211 = asuint(((_16113 & 2147483647u) == 0u) ? asfloat(_16113) : min(_16107, _16108));
                    }
                    uint _18716;
                    uint _18717;
                    uint _18718;
                    uint _18719;
                    uint _18720;
                    uint _18721;
                    if (_16006)
                    {
                        _18716 = _16202;
                        _18717 = _16203;
                        _18718 = _16204;
                        _18719 = _15987;
                        _18720 = _16210;
                        _18721 = _16211;
                    }
                    else
                    {
                        uint _16215 = 10u & _14543;
                        bool _16216 = 10u == _16215;
                        bool _16218 = _15540 ? (_15539 ? _15374 : _15376) : _15376;
                        bool _16222 = _15373 ? (_15372 ? _15374 : _15902) : _15902;
                        bool _16224 = _15540 ? (_15539 ? _15374 : _16222) : _16222;
                        bool _16227 = _15901 ? (_15781 ? (_15780 ? _15374 : _16224) : _16224) : (_15781 ? (_15780 ? _15374 : _16218) : _16218);
                        bool _16228 = _16216 && _16227;
                        float _1353 = 0.3333333432674407958984375f * _14059;
                        float _16230 = (_1353);
                        uint _16233 = asuint(_16228 ? _16230 : asfloat(_16204));
                        float _16234 = asfloat(_9952);
                        float _16239 = clamp(((_9952 & 2147483647u) == 0u) ? _16234 : max(_16234, _16234), 0.0f, 1.0f);
                        uint _16242 = asuint(_16228 ? _16239 : asfloat(_16215));
                        uint _16243 = _16228 ? 1065353216u : _16211;
                        uint _16244 = _16228 ? 20u : _16210;
                        uint _18710;
                        uint _18711;
                        uint _18712;
                        uint _18713;
                        uint _18714;
                        uint _18715;
                        if (_16216)
                        {
                            _18710 = _16202;
                            _18711 = _16242;
                            _18712 = _16233;
                            _18713 = _15987;
                            _18714 = _16244;
                            _18715 = _16243;
                        }
                        else
                        {
                            uint _16248 = 576u & _14543;
                            bool _16249 = 0u != _15992;
                            bool _16250 = 0u != _15048;
                            bool _16251 = 576u == _16248;
                            bool _16252 = _16249 ? false : true;
                            uint _16415;
                            uint _16416;
                            uint _16417;
                            uint _16418;
                            uint _16419;
                            uint _16420;
                            if (_16251 ? (_16250 ? _16252 : true) : true)
                            {
                                _16415 = _16248;
                                _16416 = _16242;
                                _16417 = _16233;
                                _16418 = _16205;
                                _16419 = _16244;
                                _16420 = _16243;
                            }
                            else
                            {
                                uint _16266 = tbl_16;
                                bool _16268 = (_16266 >> 31u) != 0u;
                                uint _16282 = _16268 ? (_16266 << 4u) : ld_5;
                                uint _16283 = 4u + _16282;
                                float _16290 = asfloat(ld_13);
                                float _1354 = _16290 * _14063;
                                float _16294 = (_1354);
                                float _1355 = _16290 * _14051;
                                float _16298 = (_1355);
                                float _1356 = _16290 * _14068;
                                float _16302 = (_1356);
                                uint _16305 = 1199433728u | asuint(_16294);
                                float _16309 = ((_16305 & 2147483647u) == 0u) ? asfloat(_16305) : min(65000.0f, _16294);
                                uint _16312 = 1199433728u | asuint(_16298);
                                float _16316 = ((_16312 & 2147483647u) == 0u) ? asfloat(_16312) : min(65000.0f, _16298);
                                uint _16319 = 1199433728u | asuint(_16302);
                                float _16323 = ((_16319 & 2147483647u) == 0u) ? asfloat(_16319) : min(65000.0f, _16302);
                                float _16325 = min(_16309, 0.0f);
                                float _16332 = ((asuint(_16309) & 2147483647u) > 2139095040u) ? min(_16325, 65408.0f) : max(_16325, min(max(_16309, 0.0f), 65408.0f));
                                uint _16333 = asuint(_16332);
                                float _16334 = min(_16316, 0.0f);
                                float _16341 = ((asuint(_16316) & 2147483647u) > 2139095040u) ? min(_16334, 65408.0f) : max(_16334, min(max(_16316, 0.0f), 65408.0f));
                                uint _16342 = asuint(_16341);
                                float _16343 = min(_16323, 0.0f);
                                float _16350 = ((asuint(_16323) & 2147483647u) > 2139095040u) ? min(_16343, 65408.0f) : max(_16343, min(max(_16323, 0.0f), 65408.0f));
                                uint _16351 = asuint(_16350);
                                float _16358 = (((931135488u | _16333) & 2147483647u) == 0u) ? asfloat(931135488u & _16333) : max(1.52587890625e-05f, _16332);
                                uint _16360 = asuint(_16358);
                                float _16366 = (((_16360 | _16342) & 2147483647u) == 0u) ? asfloat(_16360 & _16342) : max(_16358, _16341);
                                uint _16367 = asuint(_16366);
                                uint _16377 = 2139095040u & (125845504u + asuint((((_16367 | _16351) & 2147483647u) == 0u) ? asfloat(_16367 & _16351) : max(_16366, _16350)));
                                float _16378 = asfloat(_16377);
                                float _1357 = _16378 + _16350;
                                float _1358 = _16378 + _16341;
                                float _1359 = _16378 + _16332;
                                uint _16390 = ((((asuint(_1357) << 18u) | ((_16377 << 4u) + 268435456u)) | (asuint(_1358) << 9u)) & 4294704128u) | (510u & asuint(_1359));
                                float _16393 = float((_16390 >> 8u) & 255u);
                                float _16395 = float(_16390 & 255u);
                                float _16398 = float((_16390 >> 16u) & 255u);
                                float _16402 = float((_16390 >> 24u) & 255u);
                                float _1360 = 0.0039215688593685626983642578125f * _16393;
                                float _1361 = 0.0039215688593685626983642578125f * _16395;
                                float _1362 = 0.0039215688593685626983642578125f * _16398;
                                float _1363 = 0.0039215688593685626983642578125f * _16402;
                                _16415 = asuint((_1363));
                                _16416 = asuint((_1362));
                                _16417 = asuint((_1360));
                                _16418 = asuint(_16398);
                                _16419 = 23u;
                                _16420 = asuint((_1361));
                            }
                            uint _18703;
                            uint _18704;
                            uint _18705;
                            uint _18706;
                            uint _18707;
                            uint _18708;
                            if (_16251 ? (_16250 ? _16249 : false) : false)
                            {
                                _18703 = _16415;
                                _18704 = _16416;
                                _18705 = _16417;
                                _18706 = _9945;
                                _18707 = _16419;
                                _18708 = _16420;
                            }
                            else
                            {
                                uint _16426 = 32832u & _14543;
                                bool _16427 = 32832u == _16426;
                                bool _16429 = _15539 ? _15371 : true;
                                bool _16430 = _15540 ? _16429 : (_15539 ? false : true);
                                bool _16434 = _15540 ? _16429 : (_15539 ? _15996 : true);
                                bool _16437 = _15901 ? (_15781 ? (_15780 ? _16429 : _16434) : _16434) : (_15781 ? (_15780 ? _16429 : _16430) : _16430);
                                bool _16440 = _16251 ? (_16250 ? (_16249 || _16437) : _16437) : _16437;
                                uint _16731;
                                uint _16732;
                                uint _16733;
                                uint _16734;
                                uint _16735;
                                uint _16736;
                                uint _16737;
                                uint _16738;
                                uint _16739;
                                uint _16740;
                                uint _16741;
                                uint _16742;
                                uint _16743;
                                uint _16744;
                                uint _16745;
                                if (_16427 ? _16440 : true)
                                {
                                    _16731 = _16426;
                                    _16732 = _16416;
                                    _16733 = _16417;
                                    _16734 = _16418;
                                    _16735 = _16206;
                                    _16736 = _16207;
                                    _16737 = _15987;
                                    _16738 = _16208;
                                    _16739 = _16209;
                                    _16740 = _15525;
                                    _16741 = _15988;
                                    _16742 = asuint(_15310);
                                    _16743 = _16419;
                                    _16744 = _9945;
                                    _16745 = _16420;
                                }
                                else
                                {
                                    uint _16454 = tbl_16;
                                    bool _16456 = (_16454 >> 31u) != 0u;
                                    uint _16470 = _16456 ? (_16454 << 4u) : ld_5;
                                    uint _16471 = 4u + _16470;
                                    float _16478 = asfloat(ld_13);
                                    bool _16481 = _15539 && _15374;
                                    bool _16482 = _15540 ? _16481 : (_15539 && _15376);
                                    bool _16486 = _15540 ? _16481 : (_15539 && _16222);
                                    bool _16489 = _15901 ? (_15781 ? (_15780 ? _16481 : _16486) : _16486) : (_15781 ? (_15780 ? _16481 : _16482) : _16482);
                                    bool _16493 = _16427 && (_16251 ? (_16250 ? (_16249 ? false : _16489) : _16489) : _16489);
                                    float _16497 = mad(_14941, 0.064516127109527587890625f, -0.0322580635547637939453125f);
                                    float _16498 = asfloat(((0.0f <= _15310) && _16493) ? 1065353216u : 3212836864u);
                                    float _1364 = _16498 + _15310;
                                    float _16499 = asfloat(_16209);
                                    float _1365 = _16499 * _16498;
                                    float _16503 = (_1365);
                                    float _1366 = rcp(_1364);
                                    float _1367 = _16503 * _16499;
                                    uint _16509 = uint(float((7u & (4294967295u + _9955)) & 255u));
                                    float _1368 = _16478 * _14063;
                                    float _16513 = (_1368);
                                    float _1369 = _16478 * _14051;
                                    float _16517 = (_1369);
                                    float _1370 = _16478 * _14068;
                                    float _16521 = (_1370);
                                    float _16523 = asfloat(_15525);
                                    float _1371 = _1366 * _16523;
                                    float _16527 = (_1371);
                                    uint _16529 = 1199433728u | asuint(_16513);
                                    float _16533 = ((_16529 & 2147483647u) == 0u) ? asfloat(_16529) : min(65000.0f, _16513);
                                    uint _16536 = 1199433728u | asuint(_16517);
                                    float _16540 = ((_16536 & 2147483647u) == 0u) ? asfloat(_16536) : min(65000.0f, _16517);
                                    uint _16543 = 1199433728u | asuint(_16521);
                                    float _16547 = ((_16543 & 2147483647u) == 0u) ? asfloat(_16543) : min(65000.0f, _16521);
                                    float _1372 = _16527 * _16499;
                                    float _16552 = (_1372);
                                    float _1373 = (-0.0f) - _16498;
                                    float _16553 = mad(_16527, _16523, _1373);
                                    float _16554 = min(_16533, 0.0f);
                                    float _16561 = ((asuint(_16533) & 2147483647u) > 2139095040u) ? min(_16554, 65408.0f) : max(_16554, min(max(_16533, 0.0f), 65408.0f));
                                    uint _16562 = asuint(_16561);
                                    float _16563 = min(_16540, 0.0f);
                                    float _16570 = ((asuint(_16540) & 2147483647u) > 2139095040u) ? min(_16563, 65408.0f) : max(_16563, min(max(_16540, 0.0f), 65408.0f));
                                    uint _16571 = asuint(_16570);
                                    float _16572 = min(_16547, 0.0f);
                                    float _16579 = ((asuint(_16547) & 2147483647u) > 2139095040u) ? min(_16572, 65408.0f) : max(_16572, min(max(_16547, 0.0f), 65408.0f));
                                    uint _16580 = asuint(_16579);
                                    float _1374 = _16552 * _16498;
                                    float _16583 = (_1374);
                                    float _16584 = asfloat(_14045);
                                    float _1375 = _16584 * _16553;
                                    float _16595 = (((931135488u | _16562) & 2147483647u) == 0u) ? asfloat(931135488u & _16562) : max(1.52587890625e-05f, _16561);
                                    uint _16597 = asuint(_16595);
                                    float _16603 = (((_16597 | _16571) & 2147483647u) == 0u) ? asfloat(_16597 & _16571) : max(_16595, _16570);
                                    uint _16604 = asuint(_16603);
                                    float _1376 = _16584 * _16583;
                                    float _16608 = asfloat(_14043);
                                    float _16619 = asfloat(_14044);
                                    float _16623 = mad(1.41421353816986083984375f, mad(_16619, _16523, mad(_16608, _16552, (_1375))), _16497);
                                    float _16627 = mad(1.41421353816986083984375f, mad(_16619, _16503, mad(_16608, mad((_1367), _1366, -1.0f), (_1376))), _16497);
                                    uint _16629 = 2139095040u & (125845504u + asuint((((_16604 | _16580) & 2147483647u) == 0u) ? asfloat(_16604 & _16580) : max(_16603, _16579)));
                                    float _16631 = min(_16623, -1.0f);
                                    float _16638 = ((asuint(_16623) & 2147483647u) > 2139095040u) ? min(_16631, 1.0f) : max(_16631, min(max(_16623, -1.0f), 1.0f));
                                    float _16640 = min(_16627, -1.0f);
                                    float _16647 = ((asuint(_16627) & 2147483647u) > 2139095040u) ? min(_16640, 1.0f) : max(_16640, min(max(_16627, -1.0f), 1.0f));
                                    float _16648 = asfloat(_16629);
                                    float _1377 = _16648 + _16579;
                                    float _1378 = _16648 + _16570;
                                    float _1379 = 31.0f * _16638;
                                    uint _16654 = (_16629 << 4u) + 268435456u;
                                    float _1380 = 31.0f * _16647;
                                    uint _16657 = asuint(_1377) << 18u;
                                    uint _16658 = asuint(_1378) << 9u;
                                    float _1381 = _16648 + _16561;
                                    float _16665 = float(int(uint(int((_1379)))));
                                    float _16667 = float(int(uint(int((_1380)))));
                                    float _1382 = 0.0322580635547637939453125f * _16665;
                                    float _16672 = (_1382);
                                    float _1383 = 0.0322580635547637939453125f * _16667;
                                    float _16674 = (_1383);
                                    uint _16676 = ((((512u & (_16509 << 8u)) | (1u & _16509)) | (262144u & (_16509 << 16u))) | (510u & asuint(_1381))) | (4294704128u & ((_16657 | _16654) | _16658));
                                    float _16679 = float(_16676 & 255u);
                                    float _16683 = abs(_16672);
                                    float _16684 = abs(_16674);
                                    uint _16689 = asuint(_16683) | asuint(_16684);
                                    float _16693 = ((_16689 & 2147483647u) == 0u) ? asfloat(_16689) : min(_16683, _16684);
                                    float _1384 = 0.0039215688593685626983642578125f * _16679;
                                    float _16702 = float((_16676 >> 8u) & 255u);
                                    float _1385 = 0.121568627655506134033203125f * _16693;
                                    float _1386 = 0.0039215688593685626983642578125f * _16702;
                                    float _16715 = float((_16676 >> 16u) & 255u);
                                    float _16719 = float((_16676 >> 24u) & 255u);
                                    float _16721 = float((((((0.0f > _16672) && _16493) ? 2u : 0u) | uint((_16683 < _16684) && _16493)) | (((0.0f > _16674) && _16493) ? 4u : 0u)) & 255u);
                                    float _1387 = 0.0039215688593685626983642578125f * _16715;
                                    float _1388 = 0.0039215688593685626983642578125f * _16719;
                                    _16731 = asuint((_1388));
                                    _16732 = asuint((_1387));
                                    _16733 = asuint((_1386));
                                    _16734 = asuint(_16702);
                                    _16735 = asuint(_16715);
                                    _16736 = asuint(_16721);
                                    _16737 = asuint(_16679);
                                    _16738 = _16658;
                                    _16739 = _16657;
                                    _16740 = _16654;
                                    _16741 = _16580;
                                    _16742 = _16604;
                                    _16743 = 24u;
                                    _16744 = asuint(mad(0.12549020349979400634765625f, _16721, (_1385)));
                                    _16745 = asuint((_1384));
                                }
                                bool _16746 = _15539 || _15371;
                                bool _16749 = _15539 || _15996;
                                bool _16752 = _15901 ? (_15781 ? (_15780 ? _16746 : _16749) : _16749) : (_15781 ? (_15780 ? _16746 : _15539) : _15539);
                                bool _16755 = _16251 ? (_16250 ? (_16249 || _16752) : _16752) : _16752;
                                uint _18696;
                                uint _18697;
                                uint _18698;
                                uint _18699;
                                uint _18700;
                                uint _18701;
                                if (_16427 ? _16755 : false)
                                {
                                    _18696 = _16731;
                                    _18697 = _16732;
                                    _18698 = _16733;
                                    _18699 = _16744;
                                    _18700 = _16743;
                                    _18701 = _16745;
                                }
                                else
                                {
                                    bool _16762 = 1u == (1u & (_14543 >> 12u));
                                    bool _16763 = _15371 || _15052;
                                    bool _16765 = _15373 ? (_15372 ? _16763 : _15052) : _15052;
                                    bool _16767 = _15540 ? (_15539 ? _16763 : _16765) : _16765;
                                    bool _16769 = _15781 ? (_15780 ? _16763 : _16767) : _16767;
                                    bool _16773 = _15539 || _16765;
                                    bool _16774 = _15539 || _16763;
                                    bool _16776 = _15781 ? (_15780 ? _16774 : _16773) : _16773;
                                    bool _16779 = _16251 ? (_16250 ? (_16249 || _16776) : _16776) : _16776;
                                    uint _18689;
                                    uint _18690;
                                    uint _18691;
                                    uint _18692;
                                    uint _18693;
                                    uint _18694;
                                    if (_16762 ? (_16427 ? _16779 : (_16251 ? (_16250 ? (_16249 || _16769) : _16769) : _16769)) : false)
                                    {
                                        _18689 = 0u;
                                        _18690 = 0u;
                                        _18691 = _16737;
                                        _18692 = 8u;
                                        _18693 = 0u;
                                        _18694 = 1065353216u;
                                    }
                                    else
                                    {
                                        bool _16785 = 0u != _15991;
                                        bool _16788 = _15371 ? _15052 : true;
                                        bool _16790 = _15373 ? (_15372 || _16788) : _16788;
                                        bool _16791 = _15539 || _16790;
                                        bool _16792 = _15540 ? _16791 : _16790;
                                        bool _16794 = _15781 ? (_15780 || _16792) : _16792;
                                        bool _16795 = _15901 ? _16794 : (_15781 ? (_15780 || _15783) : _15783);
                                        bool _16802 = _15781 ? (_15780 || _16791) : _16791;
                                        bool _16803 = _15901 ? _16802 : (_15781 ? (_15780 || _15782) : _15782);
                                        uint _16911;
                                        uint _16912;
                                        uint _16913;
                                        uint _16914;
                                        uint _16915;
                                        if (_16785 ? (_16762 ? (_16427 ? (_16251 ? (_16250 ? (_16249 || _16802) : _16802) : _16802) : (_16251 ? (_16250 ? (_16249 || _16794) : _16794) : _16794)) : (_16427 ? (_16251 ? (_16250 ? (_16249 || _16803) : _16803) : _16803) : (_16251 ? (_16250 ? (_16249 || _16795) : _16795) : _16795))) : true)
                                        {
                                            _16911 = 0u;
                                            _16912 = 0u;
                                            _16913 = _16737;
                                            _16914 = 8u;
                                            _16915 = 0u;
                                        }
                                        else
                                        {
                                            float _16820 = asfloat(_16738);
                                            float _16822 = asfloat(_16735);
                                            float _1389 = abs(_16820) + abs(_16822);
                                            float _16824 = asfloat(_16736);
                                            float _1390 = _1389 + abs(_16824);
                                            float _1391 = rcp(_1390);
                                            float _1392 = _16822 * _1391;
                                            float _1393 = (-0.0f) - _1391;
                                            float _1394 = _16824 * _1393;
                                            float _16834 = clamp((_1394), 0.0f, 1.0f);
                                            float _1395 = _16820 * _1391;
                                            bool _16840 = _15373 ? (_15372 ? false : _15371) : _15371;
                                            bool _16841 = _15539 ? false : _16840;
                                            bool _16842 = _15540 ? _16841 : _16840;
                                            bool _16845 = _15371 && _15318;
                                            bool _16847 = _15373 ? (_15372 ? false : _16845) : _16845;
                                            bool _16848 = _15539 ? false : _16847;
                                            bool _16849 = _15540 ? _16848 : _16847;
                                            bool _16851 = _15781 ? (_15780 ? false : _16849) : _16849;
                                            bool _16852 = _15901 ? _16851 : (_15781 ? (_15780 ? false : _16842) : _16842);
                                            bool _16859 = _15781 ? (_15780 ? false : _16848) : _16848;
                                            bool _16860 = _15901 ? _16859 : (_15781 ? (_15780 ? false : _16841) : _16841);
                                            bool _16873 = _16785 && (_16762 ? (_16427 ? (_16251 ? (_16250 ? (_16249 ? false : _16859) : _16859) : _16859) : (_16251 ? (_16250 ? (_16249 ? false : _16851) : _16851) : _16851)) : (_16427 ? (_16251 ? (_16250 ? (_16249 ? false : _16860) : _16860) : _16860) : (_16251 ? (_16250 ? (_16249 ? false : _16852) : _16852) : _16852)));
                                            float _1396 = (-0.0f) - _16834;
                                            float _16881 = float(_9948 & 255u);
                                            float _1397 = 0.501960813999176025390625f * _16881;
                                            uint _16887 = uint(mad(2047.5f, mad(_16822, _1391, ((0.0f <= ((_1392))) && _16873) ? _16834 : _1396), 2047.5f));
                                            uint _16893 = (uint(mad(2047.5f, mad(_16820, _1391, ((0.0f <= ((_1395))) && _16873) ? _16834 : _1396), 2047.5f)) << 12u) | _16887;
                                            float _16895 = float(_16887 & 255u);
                                            float _16898 = float((_16893 >> 8u) & 255u);
                                            float _16901 = float((_16893 >> 16u) & 255u);
                                            float _1398 = 0.0039215688593685626983642578125f * _16895;
                                            float _1399 = 0.0039215688593685626983642578125f * _16898;
                                            float _1400 = 0.0039215688593685626983642578125f * _16901;
                                            _16911 = asuint((_1400));
                                            _16912 = asuint((_1399));
                                            _16913 = asuint(mad(0.4980392158031463623046875f, asfloat(_16734), (_1397)));
                                            _16914 = 1u;
                                            _16915 = asuint((_1398));
                                        }
                                        bool _16918 = _16251 ? (_16250 ? (_16249 || _15371) : _15371) : _15371;
                                        bool _16921 = _16251 ? (_16250 ? (_16249 || _16746) : _16746) : _16746;
                                        bool _16925 = _16251 ? (_16250 ? (_16249 || _16763) : _16763) : _16763;
                                        bool _16928 = _16251 ? (_16250 ? (_16249 || _16774) : _16774) : _16774;
                                        uint _18682;
                                        uint _18683;
                                        uint _18684;
                                        uint _18685;
                                        uint _18686;
                                        uint _18687;
                                        if (_16785 ? (_16762 ? (_16427 ? _16928 : _16925) : (_16427 ? _16921 : _16918)) : false)
                                        {
                                            _18682 = _16911;
                                            _18683 = _16912;
                                            _18684 = _16913;
                                            _18685 = _16914;
                                            _18686 = _16915;
                                            _18687 = _16733;
                                        }
                                        else
                                        {
                                            bool _16935 = !_15113;
                                            bool _16936 = _15371 || _16935;
                                            bool _16938 = _15373 ? (_15372 ? _16936 : _16935) : _16935;
                                            bool _16940 = _15540 ? (_15539 ? _16936 : _16938) : _16938;
                                            bool _16943 = _15052 || _16935;
                                            bool _16944 = _15371 ? _16943 : _16935;
                                            bool _16946 = _15373 ? (_15372 ? _16936 : _16944) : _16944;
                                            bool _16948 = _15540 ? (_15539 ? _16936 : _16946) : _16946;
                                            bool _16951 = _15901 ? (_15781 ? (_15780 ? _16936 : _16948) : _16948) : (_15781 ? (_15780 ? _16936 : _16940) : _16940);
                                            bool _16955 = _15539 || _16938;
                                            bool _16956 = _15539 || _16936;
                                            bool _16959 = _15539 || _16946;
                                            bool _16962 = _15901 ? (_15781 ? (_15780 ? _16956 : _16959) : _16959) : (_15781 ? (_15780 ? _16956 : _16955) : _16955);
                                            bool _16967 = _15371 || _16943;
                                            bool _16969 = _15373 ? (_15372 ? _16967 : _16943) : _16943;
                                            bool _16971 = _15540 ? (_15539 ? _16967 : _16969) : _16969;
                                            bool _16973 = _15781 ? (_15780 ? _16967 : _16971) : _16971;
                                            bool _16977 = _15539 || _16969;
                                            bool _16978 = _15539 || _16967;
                                            bool _16980 = _15781 ? (_15780 ? _16978 : _16977) : _16977;
                                            uint _18676;
                                            uint _18677;
                                            uint _18678;
                                            uint _18679;
                                            uint _18680;
                                            if (_16785 ? (_16762 ? (_16427 ? (_16251 ? (_16250 ? (_16249 || _16978) : _16978) : _16978) : (_16251 ? (_16250 ? (_16249 || _16967) : _16967) : _16967)) : (_16427 ? (_16251 ? (_16250 ? (_16249 || _16956) : _16956) : _16956) : (_16251 ? (_16250 ? (_16249 || _16936) : _16936) : _16936))) : (_16762 ? (_16427 ? (_16251 ? (_16250 ? (_16249 || _16980) : _16980) : _16980) : (_16251 ? (_16250 ? (_16249 || _16973) : _16973) : _16973)) : (_16427 ? (_16251 ? (_16250 ? (_16249 || _16962) : _16962) : _16962) : (_16251 ? (_16250 ? (_16249 || _16951) : _16951) : _16951))))
                                            {
                                                _18676 = _16741;
                                                _18677 = 7u;
                                                _18678 = _11989;
                                                _18679 = _11990;
                                                _18680 = _11994;
                                            }
                                            else
                                            {
                                                bool _17007 = 1u == (1u & (_14543 >> 2u));
                                                bool _17008 = !_15372;
                                                bool _17009 = _15372 ? _15371 : true;
                                                bool _17010 = _15373 ? _17009 : _17008;
                                                bool _17012 = _15540 ? (_15539 ? _17009 : _17010) : _17010;
                                                bool _17016 = _15373 ? _17009 : (_15372 ? _15994 : true);
                                                bool _17018 = _15540 ? (_15539 ? _17009 : _17016) : _17016;
                                                bool _17021 = _15901 ? (_15781 ? (_15780 ? _17009 : _17018) : _17018) : (_15781 ? (_15780 ? _17009 : _17012) : _17012);
                                                bool _17025 = _15539 || _17010;
                                                bool _17026 = _15539 || _17009;
                                                bool _17029 = _15539 || _17016;
                                                bool _17032 = _15901 ? (_15781 ? (_15780 ? _17026 : _17029) : _17029) : (_15781 ? (_15780 ? _17026 : _17025) : _17025);
                                                bool _17038 = _15372 ? _16763 : true;
                                                bool _17039 = _15373 ? _17038 : (_15372 ? _15052 : true);
                                                bool _17041 = _15540 ? (_15539 ? _17038 : _17039) : _17039;
                                                bool _17043 = _15781 ? (_15780 ? _17038 : _17041) : _17041;
                                                bool _17047 = _15539 || _17039;
                                                bool _17048 = _15539 || _17038;
                                                bool _17050 = _15781 ? (_15780 ? _17048 : _17047) : _17047;
                                                uint _17246;
                                                uint _17247;
                                                uint _17248;
                                                uint _17249;
                                                uint _17250;
                                                if (_17007 ? (_16785 ? (_16762 ? (_16427 ? (_16251 ? (_16250 ? (_16249 || _17048) : _17048) : _17048) : (_16251 ? (_16250 ? (_16249 || _17038) : _17038) : _17038)) : (_16427 ? (_16251 ? (_16250 ? (_16249 || _17026) : _17026) : _17026) : (_16251 ? (_16250 ? (_16249 || _17009) : _17009) : _17009))) : (_16762 ? (_16427 ? (_16251 ? (_16250 ? (_16249 || _17050) : _17050) : _17050) : (_16251 ? (_16250 ? (_16249 || _17043) : _17043) : _17043)) : (_16427 ? (_16251 ? (_16250 ? (_16249 || _17032) : _17032) : _17032) : (_16251 ? (_16250 ? (_16249 || _17021) : _17021) : _17021)))) : true)
                                                {
                                                    _17246 = _16741;
                                                    _17247 = 7u;
                                                    _17248 = _11989;
                                                    _17249 = _11990;
                                                    _17250 = _11994;
                                                }
                                                else
                                                {
                                                    float _17076 = asfloat(_16742);
                                                    bool _17080 = _15372 && (_15371 ? false : _15113);
                                                    bool _17081 = _15373 ? _17080 : (_15372 && _15113);
                                                    bool _17083 = _15540 ? (_15539 ? _17080 : _17081) : _17081;
                                                    bool _17086 = _15052 ? false : _15113;
                                                    bool _17089 = _15373 ? _17080 : (_15372 && (_15371 ? _17086 : _15113));
                                                    bool _17091 = _15540 ? (_15539 ? _17080 : _17089) : _17089;
                                                    bool _17094 = _15901 ? (_15781 ? (_15780 ? _17080 : _17091) : _17091) : (_15781 ? (_15780 ? _17080 : _17083) : _17083);
                                                    bool _17098 = _15539 ? false : _17081;
                                                    bool _17099 = _15539 ? false : _17080;
                                                    bool _17102 = _15539 ? false : _17089;
                                                    bool _17105 = _15901 ? (_15781 ? (_15780 ? _17099 : _17102) : _17102) : (_15781 ? (_15780 ? _17099 : _17098) : _17098);
                                                    bool _17112 = _15372 && (_15371 ? false : _17086);
                                                    bool _17113 = _15373 ? _17112 : (_15372 && _17086);
                                                    bool _17115 = _15540 ? (_15539 ? _17112 : _17113) : _17113;
                                                    bool _17117 = _15781 ? (_15780 ? _17112 : _17115) : _17115;
                                                    bool _17121 = _15539 ? false : _17113;
                                                    bool _17122 = _15539 ? false : _17112;
                                                    bool _17124 = _15781 ? (_15780 ? _17122 : _17121) : _17121;
                                                    bool _17146 = _17007 && (_16785 ? (_16762 ? (_16427 ? (_16251 ? (_16250 ? (_16249 ? false : _17122) : _17122) : _17122) : (_16251 ? (_16250 ? (_16249 ? false : _17112) : _17112) : _17112)) : (_16427 ? (_16251 ? (_16250 ? (_16249 ? false : _17099) : _17099) : _17099) : (_16251 ? (_16250 ? (_16249 ? false : _17080) : _17080) : _17080))) : (_16762 ? (_16427 ? (_16251 ? (_16250 ? (_16249 ? false : _17124) : _17124) : _17124) : (_16251 ? (_16250 ? (_16249 ? false : _17117) : _17117) : _17117)) : (_16427 ? (_16251 ? (_16250 ? (_16249 ? false : _17105) : _17105) : _17105) : (_16251 ? (_16250 ? (_16249 ? false : _17094) : _17094) : _17094))));
                                                    float _17149 = asfloat(((0.0f <= _17076) && _17146) ? 1065353216u : 3212836864u);
                                                    float _1401 = _17149 + _17076;
                                                    float _17150 = asfloat(_16739);
                                                    float _1402 = _17150 * _17149;
                                                    float _17154 = (_1402);
                                                    float _1403 = rcp(_1401);
                                                    float _1404 = _17154 * _17150;
                                                    float _17158 = asfloat(_16740);
                                                    float _1405 = _1403 * _17158;
                                                    float _17162 = (_1405);
                                                    float _1406 = _17162 * _17150;
                                                    float _17166 = (_1406);
                                                    float _1407 = (-0.0f) - _17149;
                                                    float _17167 = mad(_17162, _17158, _1407);
                                                    float _1408 = _17166 * _17149;
                                                    float _17170 = (_1408);
                                                    float _17171 = asfloat(_14045);
                                                    float _1409 = _17171 * _17167;
                                                    float _1410 = _17171 * _17170;
                                                    float _17179 = asfloat(_14043);
                                                    float _17182 = mad(_14941, 0.015748031437397003173828125f, -0.0078740157186985015869140625f);
                                                    float _17183 = asfloat(_14044);
                                                    float _17186 = mad(1.41421353816986083984375f, mad(_17183, _17154, mad(_17179, mad((_1404), _1403, -1.0f), (_1410))), _17182);
                                                    float _17188 = mad(1.41421353816986083984375f, mad(_17183, _17158, mad(_17179, _17166, (_1409))), _17182);
                                                    float _17190 = min(_17186, -1.0f);
                                                    float _17197 = ((asuint(_17186) & 2147483647u) > 2139095040u) ? min(_17190, 1.0f) : max(_17190, min(max(_17186, -1.0f), 1.0f));
                                                    float _17198 = min(_17188, -1.0f);
                                                    float _17205 = ((asuint(_17188) & 2147483647u) > 2139095040u) ? min(_17198, 1.0f) : max(_17198, min(max(_17188, -1.0f), 1.0f));
                                                    float _1411 = 127.0f * _17197;
                                                    float _1412 = 127.0f * _17205;
                                                    float _17212 = float(int(uint(int((_1411)))));
                                                    float _17213 = float(int(uint(int((_1412)))));
                                                    float _1413 = 0.0078740157186985015869140625f * _17212;
                                                    float _17215 = (_1413);
                                                    float _1414 = 0.0078740157186985015869140625f * _17213;
                                                    float _17217 = (_1414);
                                                    float _1415 = _17215 * _17217;
                                                    float _17222 = abs(_17217);
                                                    float _17223 = abs(_17215);
                                                    bool _17224 = _17222 < _17223;
                                                    uint _17228 = asuint(_17222) | asuint(_17223);
                                                    bool _17234 = 0.0f > ((_1415));
                                                    float _17236 = asfloat(_9950);
                                                    float _1416 = (-0.0f) - _17236;
                                                    _17246 = 0u;
                                                    _17247 = 2u;
                                                    _17248 = 0u;
                                                    _17249 = asuint(mad(0.501960813999176025390625f, asfloat((_17234 ? (_17224 ? false : _17146) : (_17224 && _17146)) ? 1065353216u : 0u), mad(0.24901960790157318115234375f, (_17234 && _17146) ? _1416 : _17236, 0.24901960790157318115234375f)));
                                                    _17250 = asuint(((_17228 & 2147483647u) == 0u) ? asfloat(_17228) : min(_17222, _17223));
                                                }
                                                bool _17251 = _15372 || _15371;
                                                bool _17253 = _15540 ? (_15539 ? _17251 : _15372) : _15372;
                                                bool _17256 = _15372 || _15994;
                                                bool _17258 = _15540 ? (_15539 ? _17251 : _17256) : _17256;
                                                bool _17261 = _15901 ? (_15781 ? (_15780 ? _17251 : _17258) : _17258) : (_15781 ? (_15780 ? _17251 : _17253) : _17253);
                                                bool _17265 = _15539 || _15372;
                                                bool _17266 = _15539 || _17251;
                                                bool _17269 = _15539 || _17256;
                                                bool _17272 = _15901 ? (_15781 ? (_15780 ? _17266 : _17269) : _17269) : (_15781 ? (_15780 ? _17266 : _17265) : _17265);
                                                bool _17275 = _16251 ? (_16250 ? (_16249 || _17272) : _17272) : _17272;
                                                bool _17277 = _15372 || _15052;
                                                bool _17278 = _15372 || _16763;
                                                bool _17280 = _15540 ? (_15539 ? _17278 : _17277) : _17277;
                                                bool _17282 = _15781 ? (_15780 ? _17278 : _17280) : _17280;
                                                bool _17286 = _15539 || _17277;
                                                bool _17287 = _15539 || _17278;
                                                bool _17289 = _15781 ? (_15780 ? _17287 : _17286) : _17286;
                                                bool _17292 = _16251 ? (_16250 ? (_16249 || _17289) : _17289) : _17289;
                                                bool _17297 = _16251 ? (_16250 ? (_16249 || _17251) : _17251) : _17251;
                                                bool _17300 = _16251 ? (_16250 ? (_16249 || _17266) : _17266) : _17266;
                                                bool _17304 = _16251 ? (_16250 ? (_16249 || _17278) : _17278) : _17278;
                                                bool _17307 = _16251 ? (_16250 ? (_16249 || _17287) : _17287) : _17287;
                                                uint _18670;
                                                uint _18671;
                                                uint _18672;
                                                uint _18673;
                                                uint _18674;
                                                if (_17007 ? (_16785 ? (_16762 ? (_16427 ? _17307 : _17304) : (_16427 ? _17300 : _17297)) : (_16762 ? (_16427 ? _17292 : (_16251 ? (_16250 ? (_16249 || _17282) : _17282) : _17282)) : (_16427 ? _17275 : (_16251 ? (_16250 ? (_16249 || _17261) : _17261) : _17261)))) : false)
                                                {
                                                    _18670 = _17246;
                                                    _18671 = _17247;
                                                    _18672 = _17248;
                                                    _18673 = _17249;
                                                    _18674 = _17250;
                                                }
                                                else
                                                {
                                                    bool _17317 = 1u == (1u & (_14543 >> 1u));
                                                    bool _17319 = _15780 && _15374;
                                                    bool _17323 = _15901 ? (_15781 ? _17319 : (_15780 && _16224)) : (_15781 ? _17319 : (_15780 && _16218));
                                                    bool _17327 = _15539 ? false : _15376;
                                                    bool _17329 = _15539 ? false : _15374;
                                                    bool _17330 = _15780 && _17329;
                                                    bool _17332 = _15539 ? false : _16222;
                                                    bool _17335 = _15901 ? (_15781 ? _17330 : (_15780 && _17332)) : (_15781 ? _17330 : (_15780 && _17327));
                                                    bool _17340 = _15371 ? false : _15318;
                                                    bool _17342 = _15373 ? (_15372 ? _17340 : _15318) : _15318;
                                                    bool _17344 = _15540 ? (_15539 ? _17340 : _17342) : _17342;
                                                    bool _17346 = _15780 && _17340;
                                                    bool _17347 = _15781 ? _17346 : (_15780 && _17344);
                                                    bool _17351 = _15539 ? false : _17342;
                                                    bool _17353 = _15539 ? false : _17340;
                                                    bool _17354 = _15780 && _17353;
                                                    bool _17355 = _15781 ? _17354 : (_15780 && _17351);
                                                    bool _17377 = _15372 ? false : _15374;
                                                    bool _17379 = _15540 ? (_15539 ? _17377 : _17008) : _17008;
                                                    bool _17381 = _15780 && _17377;
                                                    bool _17383 = _15372 ? false : _15902;
                                                    bool _17385 = _15540 ? (_15539 ? _17377 : _17383) : _17383;
                                                    bool _17388 = _15901 ? (_15781 ? _17381 : (_15780 && _17385)) : (_15781 ? _17381 : (_15780 && _17379));
                                                    bool _17392 = _15539 ? false : _17008;
                                                    bool _17394 = _15539 ? false : _17377;
                                                    bool _17395 = _15780 && _17394;
                                                    bool _17397 = _15539 ? false : _17383;
                                                    bool _17400 = _15901 ? (_15781 ? _17395 : (_15780 && _17397)) : (_15781 ? _17395 : (_15780 && _17392));
                                                    bool _17405 = _15372 ? false : _15318;
                                                    bool _17406 = _15372 ? false : _17340;
                                                    bool _17408 = _15540 ? (_15539 ? _17406 : _17405) : _17405;
                                                    bool _17410 = _15780 && _17406;
                                                    bool _17411 = _15781 ? _17410 : (_15780 && _17408);
                                                    bool _17415 = _15539 ? false : _17405;
                                                    bool _17417 = _15539 ? false : _17406;
                                                    bool _17418 = _15780 && _17417;
                                                    bool _17419 = _15781 ? _17418 : (_15780 && _17415);
                                                    bool _17442 = _17317 && (_17007 ? (_16785 ? (_16762 ? (_16427 ? (_16251 ? (_16250 ? (_16249 ? false : _17418) : _17418) : _17418) : (_16251 ? (_16250 ? (_16249 ? false : _17410) : _17410) : _17410)) : (_16427 ? (_16251 ? (_16250 ? (_16249 ? false : _17395) : _17395) : _17395) : (_16251 ? (_16250 ? (_16249 ? false : _17381) : _17381) : _17381))) : (_16762 ? (_16427 ? (_16251 ? (_16250 ? (_16249 ? false : _17419) : _17419) : _17419) : (_16251 ? (_16250 ? (_16249 ? false : _17411) : _17411) : _17411)) : (_16427 ? (_16251 ? (_16250 ? (_16249 ? false : _17400) : _17400) : _17400) : (_16251 ? (_16250 ? (_16249 ? false : _17388) : _17388) : _17388)))) : (_16785 ? (_16762 ? (_16427 ? (_16251 ? (_16250 ? (_16249 ? false : _17354) : _17354) : _17354) : (_16251 ? (_16250 ? (_16249 ? false : _17346) : _17346) : _17346)) : (_16427 ? (_16251 ? (_16250 ? (_16249 ? false : _17330) : _17330) : _17330) : (_16251 ? (_16250 ? (_16249 ? false : _17319) : _17319) : _17319))) : (_16762 ? (_16427 ? (_16251 ? (_16250 ? (_16249 ? false : _17355) : _17355) : _17355) : (_16251 ? (_16250 ? (_16249 ? false : _17347) : _17347) : _17347)) : (_16427 ? (_16251 ? (_16250 ? (_16249 ? false : _17335) : _17335) : _17335) : (_16251 ? (_16250 ? (_16249 ? false : _17323) : _17323) : _17323)))));
                                                    uint _17443 = _17442 ? 1065353216u : _17246;
                                                    uint _17446 = asuint(_17442 ? _16230 : asfloat(_17249));
                                                    uint _17449 = asuint(_17442 ? _16239 : asfloat(_17248));
                                                    uint _17450 = _17442 ? 3u : _17247;
                                                    bool _17453 = _15901 ? (_15780 || _15998) : _15780;
                                                    bool _17459 = _15901 ? (_15780 || _16749) : (_15780 || _15539);
                                                    bool _17462 = _16251 ? (_16250 ? (_16249 || _17459) : _17459) : _17459;
                                                    bool _17464 = _15780 || _16767;
                                                    bool _17468 = _15780 || _16773;
                                                    bool _17471 = _16251 ? (_16250 ? (_16249 || _17468) : _17468) : _17468;
                                                    bool _17474 = _15780 || _15371;
                                                    bool _17477 = _16251 ? (_16250 ? (_16249 || _17474) : _17474) : _17474;
                                                    bool _17478 = _15780 || _16746;
                                                    bool _17481 = _16251 ? (_16250 ? (_16249 || _17478) : _17478) : _17478;
                                                    bool _17483 = _15780 || _16763;
                                                    bool _17486 = _16251 ? (_16250 ? (_16249 || _17483) : _17483) : _17483;
                                                    bool _17487 = _15780 || _16774;
                                                    bool _17490 = _16251 ? (_16250 ? (_16249 || _17487) : _17487) : _17487;
                                                    bool _17496 = _15901 ? (_15780 || _17258) : (_15780 || _17253);
                                                    bool _17502 = _15901 ? (_15780 || _17269) : (_15780 || _17265);
                                                    bool _17505 = _16251 ? (_16250 ? (_16249 || _17502) : _17502) : _17502;
                                                    bool _17507 = _15780 || _17280;
                                                    bool _17511 = _15780 || _17286;
                                                    bool _17514 = _16251 ? (_16250 ? (_16249 || _17511) : _17511) : _17511;
                                                    bool _17517 = _15780 || _17251;
                                                    bool _17520 = _16251 ? (_16250 ? (_16249 || _17517) : _17517) : _17517;
                                                    bool _17521 = _15780 || _17266;
                                                    bool _17524 = _16251 ? (_16250 ? (_16249 || _17521) : _17521) : _17521;
                                                    bool _17526 = _15780 || _17278;
                                                    bool _17529 = _16251 ? (_16250 ? (_16249 || _17526) : _17526) : _17526;
                                                    bool _17530 = _15780 || _17287;
                                                    bool _17533 = _16251 ? (_16250 ? (_16249 || _17530) : _17530) : _17530;
                                                    uint _18665;
                                                    uint _18666;
                                                    uint _18667;
                                                    uint _18668;
                                                    uint _18669;
                                                    if (_17317 ? (_17007 ? (_16785 ? (_16762 ? (_16427 ? _17533 : _17529) : (_16427 ? _17524 : _17520)) : (_16762 ? (_16427 ? _17514 : (_16251 ? (_16250 ? (_16249 || _17507) : _17507) : _17507)) : (_16427 ? _17505 : (_16251 ? (_16250 ? (_16249 || _17496) : _17496) : _17496)))) : (_16785 ? (_16762 ? (_16427 ? _17490 : _17486) : (_16427 ? _17481 : _17477)) : (_16762 ? (_16427 ? _17471 : (_16251 ? (_16250 ? (_16249 || _17464) : _17464) : _17464)) : (_16427 ? _17462 : (_16251 ? (_16250 ? (_16249 || _17453) : _17453) : _17453))))) : false)
                                                    {
                                                        _18665 = _17443;
                                                        _18666 = _17450;
                                                        _18667 = _17449;
                                                        _18668 = _17446;
                                                        _18669 = _17442 ? 1065353216u : _17250;
                                                    }
                                                    else
                                                    {
                                                        bool _17544 = 1u == (1u & (_14543 >> 15u));
                                                        bool _17547 = _15539 ? _16763 : true;
                                                        bool _17548 = _15540 ? _17547 : (_15539 ? _16765 : true);
                                                        bool _17550 = _15781 ? (_15780 ? _17547 : _17548) : _17548;
                                                        bool _17567 = _15539 ? _17251 : true;
                                                        bool _17568 = _15540 ? _17567 : (_15539 ? _15372 : true);
                                                        bool _17572 = _15540 ? _17567 : (_15539 ? _17256 : true);
                                                        bool _17575 = _15901 ? (_15781 ? (_15780 ? _17567 : _17572) : _17572) : (_15781 ? (_15780 ? _17567 : _17568) : _17568);
                                                        bool _17581 = _15539 ? _17278 : true;
                                                        bool _17582 = _15540 ? _17581 : (_15539 ? _17277 : true);
                                                        bool _17584 = _15781 ? (_15780 ? _17581 : _17582) : _17582;
                                                        bool _17603 = _15901 ? (_15780 || _16434) : (_15780 || _16430);
                                                        bool _17608 = _15780 || _17548;
                                                        bool _17614 = _15780 || _16429;
                                                        bool _17619 = _15780 || _17547;
                                                        bool _17628 = _15901 ? (_15780 || _17572) : (_15780 || _17568);
                                                        bool _17633 = _15780 || _17582;
                                                        bool _17639 = _15780 || _17567;
                                                        bool _17644 = _15780 || _17581;
                                                        bool _17653 = _17544 ? (_17317 ? (_17007 ? (_16785 ? (_16762 ? (_16427 || (_16251 ? (_16250 ? (_16249 || _17644) : _17644) : _17644)) : (_16427 || (_16251 ? (_16250 ? (_16249 || _17639) : _17639) : _17639))) : (_16762 ? (_16427 || (_16251 ? (_16250 ? (_16249 || _17633) : _17633) : _17633)) : (_16427 || (_16251 ? (_16250 ? (_16249 || _17628) : _17628) : _17628)))) : (_16785 ? (_16762 ? (_16427 || (_16251 ? (_16250 ? (_16249 || _17619) : _17619) : _17619)) : (_16427 || (_16251 ? (_16250 ? (_16249 || _17614) : _17614) : _17614))) : (_16762 ? (_16427 || (_16251 ? (_16250 ? (_16249 || _17608) : _17608) : _17608)) : (_16427 || (_16251 ? (_16250 ? (_16249 || _17603) : _17603) : _17603))))) : (_17007 ? (_16785 ? (_16762 ? (_16427 || (_16251 ? (_16250 ? (_16249 || _17581) : _17581) : _17581)) : (_16427 || (_16251 ? (_16250 ? (_16249 || _17567) : _17567) : _17567))) : (_16762 ? (_16427 || (_16251 ? (_16250 ? (_16249 || _17584) : _17584) : _17584)) : (_16427 || (_16251 ? (_16250 ? (_16249 || _17575) : _17575) : _17575)))) : (_16785 ? (_16762 ? (_16427 || (_16251 ? (_16250 ? (_16249 || _17547) : _17547) : _17547)) : (_16427 || (_16251 ? (_16250 ? (_16249 || _16429) : _16429) : _16429))) : (_16762 ? (_16427 || (_16251 ? (_16250 ? (_16249 || _17550) : _17550) : _17550)) : (_16427 || _16440))))) : true;
                                                        uint _18084;
                                                        uint _18085;
                                                        uint _18086;
                                                        if (_17653)
                                                        {
                                                            _18084 = _17450;
                                                            _18085 = _17449;
                                                            _18086 = _17446;
                                                        }
                                                        else
                                                        {
                                                            uint _17660 = 248u & ((_9955 << 3u) + 248u);
                                                            bool _17661 = 0u == (65536u & _14543);
                                                            bool _17662 = _15540 ? _15371 : false;
                                                            bool _17665 = _15540 ? _15371 : _15996;
                                                            bool _17668 = _15901 ? (_15781 ? (_15780 ? _15371 : _17665) : _17665) : (_15781 ? (_15780 ? _15371 : _17662) : _17662);
                                                            bool _17672 = _15540 ? _16763 : _16765;
                                                            bool _17674 = _15781 ? (_15780 ? _16763 : _17672) : _17672;
                                                            bool _17681 = _15540 ? _17251 : _15372;
                                                            bool _17684 = _15540 ? _17251 : _17256;
                                                            bool _17687 = _15901 ? (_15781 ? (_15780 ? _17251 : _17684) : _17684) : (_15781 ? (_15780 ? _17251 : _17681) : _17681);
                                                            bool _17691 = _15540 ? _17278 : _17277;
                                                            bool _17693 = _15781 ? (_15780 ? _17278 : _17691) : _17691;
                                                            bool _17703 = _15901 ? (_15780 || _17665) : (_15780 || _17662);
                                                            bool _17707 = _15780 || _17672;
                                                            bool _17716 = _15901 ? (_15780 || _17684) : (_15780 || _17681);
                                                            bool _17720 = _15780 || _17691;
                                                            uint _17973;
                                                            uint _17974;
                                                            uint _17975;
                                                            uint _17976;
                                                            if (_17661 ? (_17317 ? (_17007 ? (_16785 ? (_16762 ? _17529 : _17520) : (_16762 ? (_16251 ? (_16250 ? (_16249 || _17720) : _17720) : _17720) : (_16251 ? (_16250 ? (_16249 || _17716) : _17716) : _17716))) : (_16785 ? (_16762 ? _17486 : _17477) : (_16762 ? (_16251 ? (_16250 ? (_16249 || _17707) : _17707) : _17707) : (_16251 ? (_16250 ? (_16249 || _17703) : _17703) : _17703)))) : (_17007 ? (_16785 ? (_16762 ? _17304 : _17297) : (_16762 ? (_16251 ? (_16250 ? (_16249 || _17693) : _17693) : _17693) : (_16251 ? (_16250 ? (_16249 || _17687) : _17687) : _17687))) : (_16785 ? (_16762 ? _16925 : _16918) : (_16762 ? (_16251 ? (_16250 ? (_16249 || _17674) : _17674) : _17674) : (_16251 ? (_16250 ? (_16249 || _17668) : _17668) : _17668))))) : true)
                                                            {
                                                                _17973 = _17660;
                                                                _17974 = _17450;
                                                                _17975 = _17449;
                                                                _17976 = _17446;
                                                            }
                                                            else
                                                            {
                                                                float _17733 = asfloat(_16742);
                                                                bool _17735 = _15371 ? false : _15113;
                                                                bool _17739 = _15539 && _17735;
                                                                bool _17740 = _15540 ? _17739 : (_15539 && (_15373 ? (_15372 ? _17735 : _15113) : _15113));
                                                                bool _17743 = _15052 ? false : _15113;
                                                                bool _17744 = _15371 ? _17743 : _15113;
                                                                bool _17748 = _15540 ? _17739 : (_15539 && (_15373 ? (_15372 ? _17735 : _17744) : _17744));
                                                                bool _17751 = _15901 ? (_15781 ? (_15780 ? _17739 : _17748) : _17748) : (_15781 ? (_15780 ? _17739 : _17740) : _17740);
                                                                bool _17756 = _15371 ? false : _17743;
                                                                bool _17760 = _15539 && _17756;
                                                                bool _17761 = _15540 ? _17760 : (_15539 && (_15373 ? (_15372 ? _17756 : _17743) : _17743));
                                                                bool _17763 = _15781 ? (_15780 ? _17760 : _17761) : _17761;
                                                                bool _17782 = _15539 && (_15372 ? false : _17735);
                                                                bool _17783 = _15540 ? _17782 : (_15539 && (_15372 ? false : _15113));
                                                                bool _17788 = _15540 ? _17782 : (_15539 && (_15372 ? false : _17744));
                                                                bool _17791 = _15901 ? (_15781 ? (_15780 ? _17782 : _17788) : _17788) : (_15781 ? (_15780 ? _17782 : _17783) : _17783);
                                                                bool _17799 = _15539 && (_15372 ? false : _17756);
                                                                bool _17800 = _15540 ? _17799 : (_15539 && (_15372 ? false : _17743));
                                                                bool _17802 = _15781 ? (_15780 ? _17799 : _17800) : _17800;
                                                                bool _17821 = _15901 ? (_15780 ? false : _17748) : (_15780 ? false : _17740);
                                                                bool _17826 = _15780 ? false : _17761;
                                                                bool _17832 = _15780 ? false : _17739;
                                                                bool _17837 = _15780 ? false : _17760;
                                                                bool _17846 = _15901 ? (_15780 ? false : _17788) : (_15780 ? false : _17783);
                                                                bool _17851 = _15780 ? false : _17800;
                                                                bool _17857 = _15780 ? false : _17782;
                                                                bool _17862 = _15780 ? false : _17799;
                                                                bool _17871 = _17544 && (_17317 ? (_17007 ? (_16785 ? (_16762 ? (_16427 ? false : (_16251 ? (_16250 ? (_16249 ? false : _17862) : _17862) : _17862)) : (_16427 ? false : (_16251 ? (_16250 ? (_16249 ? false : _17857) : _17857) : _17857))) : (_16762 ? (_16427 ? false : (_16251 ? (_16250 ? (_16249 ? false : _17851) : _17851) : _17851)) : (_16427 ? false : (_16251 ? (_16250 ? (_16249 ? false : _17846) : _17846) : _17846)))) : (_16785 ? (_16762 ? (_16427 ? false : (_16251 ? (_16250 ? (_16249 ? false : _17837) : _17837) : _17837)) : (_16427 ? false : (_16251 ? (_16250 ? (_16249 ? false : _17832) : _17832) : _17832))) : (_16762 ? (_16427 ? false : (_16251 ? (_16250 ? (_16249 ? false : _17826) : _17826) : _17826)) : (_16427 ? false : (_16251 ? (_16250 ? (_16249 ? false : _17821) : _17821) : _17821))))) : (_17007 ? (_16785 ? (_16762 ? (_16427 ? false : (_16251 ? (_16250 ? (_16249 ? false : _17799) : _17799) : _17799)) : (_16427 ? false : (_16251 ? (_16250 ? (_16249 ? false : _17782) : _17782) : _17782))) : (_16762 ? (_16427 ? false : (_16251 ? (_16250 ? (_16249 ? false : _17802) : _17802) : _17802)) : (_16427 ? false : (_16251 ? (_16250 ? (_16249 ? false : _17791) : _17791) : _17791)))) : (_16785 ? (_16762 ? (_16427 ? false : (_16251 ? (_16250 ? (_16249 ? false : _17760) : _17760) : _17760)) : (_16427 ? false : (_16251 ? (_16250 ? (_16249 ? false : _17739) : _17739) : _17739))) : (_16762 ? (_16427 ? false : (_16251 ? (_16250 ? (_16249 ? false : _17763) : _17763) : _17763)) : (_16427 ? false : (_16251 ? (_16250 ? (_16249 ? false : _17751) : _17751) : _17751))))));
                                                                bool _17872 = _17661 && _17871;
                                                                float _17875 = asfloat(((0.0f <= _17733) && _17872) ? 1065353216u : 3212836864u);
                                                                float _1417 = _17875 + _17733;
                                                                float _17876 = asfloat(_16739);
                                                                float _1418 = _17876 * _17875;
                                                                float _17880 = (_1418);
                                                                float _1419 = rcp(_1417);
                                                                float _1420 = _17880 * _17876;
                                                                float _17884 = asfloat(_16740);
                                                                float _1421 = _1419 * _17884;
                                                                float _17888 = (_1421);
                                                                float _17890 = mad(_14941, 0.007843137718737125396728515625f, -0.0039215688593685626983642578125f);
                                                                float _1422 = _17888 * _17876;
                                                                float _17893 = (_1422);
                                                                float _1423 = (-0.0f) - _17875;
                                                                float _17894 = mad(_17888, _17884, _1423);
                                                                float _1424 = _17893 * _17875;
                                                                float _17897 = (_1424);
                                                                float _17898 = asfloat(_14045);
                                                                float _1425 = _17898 * _17894;
                                                                float _1426 = _17898 * _17897;
                                                                float _17906 = asfloat(_14043);
                                                                float _17909 = asfloat(_14044);
                                                                float _17912 = mad(1.41421353816986083984375f, mad(_17909, _17884, mad(_17906, _17893, (_1425))), _17890);
                                                                float _17914 = mad(1.41421353816986083984375f, mad(_17909, _17880, mad(_17906, mad((_1420), _1419, -1.0f), (_1426))), _17890);
                                                                float _17916 = min(_17912, -1.0f);
                                                                float _17923 = ((asuint(_17912) & 2147483647u) > 2139095040u) ? min(_17916, 1.0f) : max(_17916, min(max(_17912, -1.0f), 1.0f));
                                                                float _17924 = min(_17914, -1.0f);
                                                                float _17931 = ((asuint(_17914) & 2147483647u) > 2139095040u) ? min(_17924, 1.0f) : max(_17924, min(max(_17914, -1.0f), 1.0f));
                                                                float _1427 = 255.0f * _17923;
                                                                float _1428 = 255.0f * _17931;
                                                                float _17938 = float(int(uint(int((_1427)))));
                                                                float _17939 = float(int(uint(int((_1428)))));
                                                                float _1429 = 0.0039215688593685626983642578125f * _17938;
                                                                float _17941 = (_1429);
                                                                float _1430 = 0.0039215688593685626983642578125f * _17939;
                                                                float _17943 = (_1430);
                                                                float _17945 = abs(_17941);
                                                                float _17946 = abs(_17943);
                                                                uint _17951 = asuint(_17945) | asuint(_17946);
                                                                float _17968 = float((((uint((_17945 < _17946) && _17872) | _17660) | (((0.0f > _17941) && _17872) ? 2u : 0u)) | (((0.0f > _17943) && _17872) ? 4u : 0u)) & 255u);
                                                                float _1431 = 0.0039215688593685626983642578125f * _17968;
                                                                _17973 = asuint(_17968);
                                                                _17974 = 11u;
                                                                _17975 = asuint(((_17951 & 2147483647u) == 0u) ? asfloat(_17951) : min(_17945, _17946));
                                                                _17976 = asuint((_1431));
                                                            }
                                                            bool _17977 = _15540 ? _15374 : _15376;
                                                            bool _17980 = _15540 ? _15374 : _16222;
                                                            bool _17983 = _15901 ? (_15781 ? (_15780 ? _15374 : _17980) : _17980) : (_15781 ? (_15780 ? _15374 : _17977) : _17977);
                                                            bool _17987 = _15540 ? _17340 : _17342;
                                                            bool _17989 = _15781 ? (_15780 ? _17340 : _17987) : _17987;
                                                            bool _18002 = _15540 ? _17377 : _17008;
                                                            bool _18005 = _15540 ? _17377 : _17383;
                                                            bool _18008 = _15901 ? (_15781 ? (_15780 ? _17377 : _18005) : _18005) : (_15781 ? (_15780 ? _17377 : _18002) : _18002);
                                                            bool _18012 = _15540 ? _17406 : _17405;
                                                            bool _18014 = _15781 ? (_15780 ? _17406 : _18012) : _18012;
                                                            bool _18030 = _15901 ? (_15780 ? false : _17980) : (_15780 ? false : _17977);
                                                            bool _18034 = _15780 ? false : _17987;
                                                            bool _18039 = _15780 ? false : _15374;
                                                            bool _18043 = _15780 ? false : _17340;
                                                            bool _18051 = _15901 ? (_15780 ? false : _18005) : (_15780 ? false : _18002);
                                                            bool _18055 = _15780 ? false : _18012;
                                                            bool _18060 = _15780 ? false : _17377;
                                                            bool _18064 = _15780 ? false : _17406;
                                                            bool _18072 = _17661 ? false : (_17317 ? (_17007 ? (_16785 ? (_16762 ? (_16251 ? (_16250 ? (_16249 ? false : _18064) : _18064) : _18064) : (_16251 ? (_16250 ? (_16249 ? false : _18060) : _18060) : _18060)) : (_16762 ? (_16251 ? (_16250 ? (_16249 ? false : _18055) : _18055) : _18055) : (_16251 ? (_16250 ? (_16249 ? false : _18051) : _18051) : _18051))) : (_16785 ? (_16762 ? (_16251 ? (_16250 ? (_16249 ? false : _18043) : _18043) : _18043) : (_16251 ? (_16250 ? (_16249 ? false : _18039) : _18039) : _18039)) : (_16762 ? (_16251 ? (_16250 ? (_16249 ? false : _18034) : _18034) : _18034) : (_16251 ? (_16250 ? (_16249 ? false : _18030) : _18030) : _18030)))) : (_17007 ? (_16785 ? (_16762 ? (_16251 ? (_16250 ? (_16249 ? false : _17406) : _17406) : _17406) : (_16251 ? (_16250 ? (_16249 ? false : _17377) : _17377) : _17377)) : (_16762 ? (_16251 ? (_16250 ? (_16249 ? false : _18014) : _18014) : _18014) : (_16251 ? (_16250 ? (_16249 ? false : _18008) : _18008) : _18008))) : (_16785 ? (_16762 ? (_16251 ? (_16250 ? (_16249 ? false : _17340) : _17340) : _17340) : (_16251 ? (_16250 ? (_16249 ? false : _15374) : _15374) : _15374)) : (_16762 ? (_16251 ? (_16250 ? (_16249 ? false : _17989) : _17989) : _17989) : (_16251 ? (_16250 ? (_16249 ? false : _17983) : _17983) : _17983)))));
                                                            float _18076 = _18072 ? float(_17973 & 255u) : asfloat(_17973);
                                                            float _1432 = 0.0039215688593685626983642578125f * _18076;
                                                            _18084 = _18072 ? 12u : _17974;
                                                            _18085 = _17975;
                                                            _18086 = asuint(_18072 ? ((_1432)) : asfloat(_17976));
                                                        }
                                                        uint _18659;
                                                        uint _18660;
                                                        uint _18661;
                                                        uint _18662;
                                                        uint _18663;
                                                        if (_17544 ? (_17317 ? (_17007 ? (_16785 ? (_16762 ? _17533 : _17524) : (_16762 ? _17514 : _17505)) : (_16785 ? (_16762 ? _17490 : _17481) : (_16762 ? _17471 : _17462))) : (_17007 ? (_16785 ? (_16762 ? _17307 : _17300) : (_16762 ? _17292 : _17275)) : (_16785 ? (_16762 ? _16928 : _16921) : (_16762 ? _16779 : _16755)))) : false)
                                                        {
                                                            _18659 = _17443;
                                                            _18660 = _18084;
                                                            _18661 = _18085;
                                                            _18662 = _18086;
                                                            _18663 = _16745;
                                                        }
                                                        else
                                                        {
                                                            bool _18108 = 1u == (1u & (_14543 >> 6u));
                                                            bool _18111 = _16249 ? _16752 : true;
                                                            bool _18113 = _16251 ? (_16250 || _18111) : _18111;
                                                            bool _18115 = _16249 ? _16769 : true;
                                                            bool _18118 = _16249 ? _16776 : true;
                                                            bool _18120 = _16251 ? (_16250 || _18118) : _18118;
                                                            bool _18123 = _16249 ? _15371 : true;
                                                            bool _18126 = _16249 ? _16746 : true;
                                                            bool _18128 = _16251 ? (_16250 || _18126) : _18126;
                                                            bool _18130 = _16249 ? _16763 : true;
                                                            bool _18133 = _16249 ? _16774 : true;
                                                            bool _18135 = _16251 ? (_16250 || _18133) : _18133;
                                                            bool _18139 = _16249 ? _17261 : true;
                                                            bool _18142 = _16249 ? _17272 : true;
                                                            bool _18144 = _16251 ? (_16250 || _18142) : _18142;
                                                            bool _18146 = _16249 ? _17282 : true;
                                                            bool _18149 = _16249 ? _17289 : true;
                                                            bool _18151 = _16251 ? (_16250 || _18149) : _18149;
                                                            bool _18154 = _16249 ? _17251 : true;
                                                            bool _18157 = _16249 ? _17266 : true;
                                                            bool _18159 = _16251 ? (_16250 || _18157) : _18157;
                                                            bool _18161 = _16249 ? _17278 : true;
                                                            bool _18164 = _16249 ? _17287 : true;
                                                            bool _18166 = _16251 ? (_16250 || _18164) : _18164;
                                                            bool _18171 = _16249 ? _17453 : true;
                                                            bool _18174 = _16249 ? _17459 : true;
                                                            bool _18176 = _16251 ? (_16250 || _18174) : _18174;
                                                            bool _18178 = _16249 ? _17464 : true;
                                                            bool _18181 = _16249 ? _17468 : true;
                                                            bool _18183 = _16251 ? (_16250 || _18181) : _18181;
                                                            bool _18186 = _16249 ? _17474 : true;
                                                            bool _18189 = _16249 ? _17478 : true;
                                                            bool _18191 = _16251 ? (_16250 || _18189) : _18189;
                                                            bool _18193 = _16249 ? _17483 : true;
                                                            bool _18196 = _16249 ? _17487 : true;
                                                            bool _18198 = _16251 ? (_16250 || _18196) : _18196;
                                                            bool _18202 = _16249 ? _17496 : true;
                                                            bool _18205 = _16249 ? _17502 : true;
                                                            bool _18207 = _16251 ? (_16250 || _18205) : _18205;
                                                            bool _18209 = _16249 ? _17507 : true;
                                                            bool _18212 = _16249 ? _17511 : true;
                                                            bool _18214 = _16251 ? (_16250 || _18212) : _18212;
                                                            bool _18217 = _16249 ? _17517 : true;
                                                            bool _18220 = _16249 ? _17521 : true;
                                                            bool _18222 = _16251 ? (_16250 || _18220) : _18220;
                                                            bool _18224 = _16249 ? _17526 : true;
                                                            bool _18227 = _16249 ? _17530 : true;
                                                            bool _18229 = _16251 ? (_16250 || _18227) : _18227;
                                                            bool _18250 = _17544 ? (_17317 ? (_17007 ? (_16785 ? (_16762 ? _18229 : _18222) : (_16762 ? _18214 : _18207)) : (_16785 ? (_16762 ? _18198 : _18191) : (_16762 ? _18183 : _18176))) : (_17007 ? (_16785 ? (_16762 ? _18166 : _18159) : (_16762 ? _18151 : _18144)) : (_16785 ? (_16762 ? _18135 : _18128) : (_16762 ? _18120 : _18113)))) : (_17317 ? (_17007 ? (_16785 ? (_16762 ? (_16427 ? _18229 : (_16251 ? (_16250 || _18224) : _18224)) : (_16427 ? _18222 : (_16251 ? (_16250 || _18217) : _18217))) : (_16762 ? (_16427 ? _18214 : (_16251 ? (_16250 || _18209) : _18209)) : (_16427 ? _18207 : (_16251 ? (_16250 || _18202) : _18202)))) : (_16785 ? (_16762 ? (_16427 ? _18198 : (_16251 ? (_16250 || _18193) : _18193)) : (_16427 ? _18191 : (_16251 ? (_16250 || _18186) : _18186))) : (_16762 ? (_16427 ? _18183 : (_16251 ? (_16250 || _18178) : _18178)) : (_16427 ? _18176 : (_16251 ? (_16250 || _18171) : _18171))))) : (_17007 ? (_16785 ? (_16762 ? (_16427 ? _18166 : (_16251 ? (_16250 || _18161) : _18161)) : (_16427 ? _18159 : (_16251 ? (_16250 || _18154) : _18154))) : (_16762 ? (_16427 ? _18151 : (_16251 ? (_16250 || _18146) : _18146)) : (_16427 ? _18144 : (_16251 ? (_16250 || _18139) : _18139)))) : (_16785 ? (_16762 ? (_16427 ? _18135 : (_16251 ? (_16250 || _18130) : _18130)) : (_16427 ? _18128 : (_16251 ? (_16250 || _18123) : _18123))) : (_16762 ? (_16427 ? _18120 : (_16251 ? (_16250 || _18115) : _18115)) : (_16427 ? _18113 : (_16251 ? (_16250 || _16252) : _16252))))));
                                                            uint _18411;
                                                            uint _18412;
                                                            uint _18413;
                                                            uint _18414;
                                                            uint _18415;
                                                            if (_18108 ? _18250 : true)
                                                            {
                                                                _18411 = _17443;
                                                                _18412 = _15989;
                                                                _18413 = _16745;
                                                                _18414 = _18085;
                                                                _18415 = _18086;
                                                            }
                                                            else
                                                            {
                                                                uint _18263 = tbl_16;
                                                                bool _18265 = (_18263 >> 31u) != 0u;
                                                                uint _18279 = _18265 ? (_18263 << 4u) : ld_5;
                                                                uint _18280 = 4u + _18279;
                                                                float _18287 = asfloat(ld_13);
                                                                float _1433 = _18287 * _14063;
                                                                float _18291 = (_1433);
                                                                float _1434 = _18287 * _14051;
                                                                float _18295 = (_1434);
                                                                float _1435 = _18287 * _14068;
                                                                float _18299 = (_1435);
                                                                uint _18302 = 1199433728u | asuint(_18291);
                                                                float _18306 = ((_18302 & 2147483647u) == 0u) ? asfloat(_18302) : min(65000.0f, _18291);
                                                                uint _18309 = 1199433728u | asuint(_18295);
                                                                float _18313 = ((_18309 & 2147483647u) == 0u) ? asfloat(_18309) : min(65000.0f, _18295);
                                                                uint _18316 = 1199433728u | asuint(_18299);
                                                                float _18320 = ((_18316 & 2147483647u) == 0u) ? asfloat(_18316) : min(65000.0f, _18299);
                                                                float _18322 = min(_18306, 0.0f);
                                                                float _18329 = ((asuint(_18306) & 2147483647u) > 2139095040u) ? min(_18322, 65408.0f) : max(_18322, min(max(_18306, 0.0f), 65408.0f));
                                                                uint _18330 = asuint(_18329);
                                                                float _18331 = min(_18313, 0.0f);
                                                                float _18338 = ((asuint(_18313) & 2147483647u) > 2139095040u) ? min(_18331, 65408.0f) : max(_18331, min(max(_18313, 0.0f), 65408.0f));
                                                                uint _18339 = asuint(_18338);
                                                                float _18340 = min(_18320, 0.0f);
                                                                float _18347 = ((asuint(_18320) & 2147483647u) > 2139095040u) ? min(_18340, 65408.0f) : max(_18340, min(max(_18320, 0.0f), 65408.0f));
                                                                uint _18348 = asuint(_18347);
                                                                float _18355 = (((931135488u | _18330) & 2147483647u) == 0u) ? asfloat(931135488u & _18330) : max(1.52587890625e-05f, _18329);
                                                                uint _18357 = asuint(_18355);
                                                                float _18363 = (((_18357 | _18339) & 2147483647u) == 0u) ? asfloat(_18357 & _18339) : max(_18355, _18338);
                                                                uint _18364 = asuint(_18363);
                                                                uint _18374 = 2139095040u & (125845504u + asuint((((_18364 | _18348) & 2147483647u) == 0u) ? asfloat(_18364 & _18348) : max(_18363, _18347)));
                                                                float _18375 = asfloat(_18374);
                                                                float _1436 = _18375 + _18347;
                                                                float _1437 = _18375 + _18338;
                                                                float _1438 = _18375 + _18329;
                                                                uint _18387 = ((((asuint(_1436) << 18u) | ((_18374 << 4u) + 268435456u)) | (asuint(_1437) << 9u)) & 4294704128u) | (510u & asuint(_1438));
                                                                float _18389 = float(_18387 & 255u);
                                                                float _18392 = float((_18387 >> 8u) & 255u);
                                                                float _18395 = float((_18387 >> 16u) & 255u);
                                                                float _18398 = float((_18387 >> 24u) & 255u);
                                                                float _1439 = 0.0039215688593685626983642578125f * _18389;
                                                                float _1440 = 0.0039215688593685626983642578125f * _18392;
                                                                float _1441 = 0.0039215688593685626983642578125f * _18395;
                                                                float _1442 = 0.0039215688593685626983642578125f * _18398;
                                                                _18411 = asuint((_1442));
                                                                _18412 = 4u;
                                                                _18413 = asuint((_1439));
                                                                _18414 = asuint((_1441));
                                                                _18415 = asuint((_1440));
                                                            }
                                                            bool _18416 = _16249 ? false : _16227;
                                                            bool _18423 = _15901 ? (_15781 ? (_15780 ? _17329 : _17332) : _17332) : (_15781 ? (_15780 ? _17329 : _17327) : _17327);
                                                            bool _18424 = _16249 ? false : _18423;
                                                            bool _18426 = _16251 ? (_16250 ? _18424 : _18423) : _18423;
                                                            bool _18429 = _15781 ? (_15780 ? _17340 : _17344) : _17344;
                                                            bool _18430 = _16249 ? false : _18429;
                                                            bool _18434 = _15781 ? (_15780 ? _17353 : _17351) : _17351;
                                                            bool _18435 = _16249 ? false : _18434;
                                                            bool _18437 = _16251 ? (_16250 ? _18435 : _18434) : _18434;
                                                            bool _18440 = _16249 ? false : _15374;
                                                            bool _18443 = _16249 ? false : _17329;
                                                            bool _18445 = _16251 ? (_16250 ? _18443 : _17329) : _17329;
                                                            bool _18447 = _16249 ? false : _17340;
                                                            bool _18450 = _16249 ? false : _17353;
                                                            bool _18452 = _16251 ? (_16250 ? _18450 : _17353) : _17353;
                                                            bool _18460 = _15901 ? (_15781 ? (_15780 ? _17377 : _17385) : _17385) : (_15781 ? (_15780 ? _17377 : _17379) : _17379);
                                                            bool _18461 = _16249 ? false : _18460;
                                                            bool _18468 = _15901 ? (_15781 ? (_15780 ? _17394 : _17397) : _17397) : (_15781 ? (_15780 ? _17394 : _17392) : _17392);
                                                            bool _18469 = _16249 ? false : _18468;
                                                            bool _18471 = _16251 ? (_16250 ? _18469 : _18468) : _18468;
                                                            bool _18474 = _15781 ? (_15780 ? _17406 : _17408) : _17408;
                                                            bool _18475 = _16249 ? false : _18474;
                                                            bool _18479 = _15781 ? (_15780 ? _17417 : _17415) : _17415;
                                                            bool _18480 = _16249 ? false : _18479;
                                                            bool _18482 = _16251 ? (_16250 ? _18480 : _18479) : _18479;
                                                            bool _18485 = _16249 ? false : _17377;
                                                            bool _18488 = _16249 ? false : _17394;
                                                            bool _18490 = _16251 ? (_16250 ? _18488 : _17394) : _17394;
                                                            bool _18492 = _16249 ? false : _17406;
                                                            bool _18495 = _16249 ? false : _17417;
                                                            bool _18497 = _16251 ? (_16250 ? _18495 : _17417) : _17417;
                                                            bool _18504 = _15901 ? (_15780 ? false : _16224) : (_15780 ? false : _16218);
                                                            bool _18505 = _16249 ? false : _18504;
                                                            bool _18510 = _15901 ? (_15780 ? false : _17332) : (_15780 ? false : _17327);
                                                            bool _18511 = _16249 ? false : _18510;
                                                            bool _18513 = _16251 ? (_16250 ? _18511 : _18510) : _18510;
                                                            bool _18515 = _15780 ? false : _17344;
                                                            bool _18516 = _16249 ? false : _18515;
                                                            bool _18519 = _15780 ? false : _17351;
                                                            bool _18520 = _16249 ? false : _18519;
                                                            bool _18522 = _16251 ? (_16250 ? _18520 : _18519) : _18519;
                                                            bool _18525 = _15780 ? false : _15374;
                                                            bool _18526 = _16249 ? false : _18525;
                                                            bool _18529 = _15780 ? false : _17329;
                                                            bool _18530 = _16249 ? false : _18529;
                                                            bool _18532 = _16251 ? (_16250 ? _18530 : _18529) : _18529;
                                                            bool _18534 = _15780 ? false : _17340;
                                                            bool _18535 = _16249 ? false : _18534;
                                                            bool _18538 = _15780 ? false : _17353;
                                                            bool _18539 = _16249 ? false : _18538;
                                                            bool _18541 = _16251 ? (_16250 ? _18539 : _18538) : _18538;
                                                            bool _18547 = _15901 ? (_15780 ? false : _17385) : (_15780 ? false : _17379);
                                                            bool _18548 = _16249 ? false : _18547;
                                                            bool _18553 = _15901 ? (_15780 ? false : _17397) : (_15780 ? false : _17392);
                                                            bool _18554 = _16249 ? false : _18553;
                                                            bool _18556 = _16251 ? (_16250 ? _18554 : _18553) : _18553;
                                                            bool _18558 = _15780 ? false : _17408;
                                                            bool _18559 = _16249 ? false : _18558;
                                                            bool _18562 = _15780 ? false : _17415;
                                                            bool _18563 = _16249 ? false : _18562;
                                                            bool _18565 = _16251 ? (_16250 ? _18563 : _18562) : _18562;
                                                            bool _18568 = _15780 ? false : _17377;
                                                            bool _18569 = _16249 ? false : _18568;
                                                            bool _18572 = _15780 ? false : _17394;
                                                            bool _18573 = _16249 ? false : _18572;
                                                            bool _18575 = _16251 ? (_16250 ? _18573 : _18572) : _18572;
                                                            bool _18577 = _15780 ? false : _17406;
                                                            bool _18578 = _16249 ? false : _18577;
                                                            bool _18581 = _15780 ? false : _17417;
                                                            bool _18582 = _16249 ? false : _18581;
                                                            bool _18584 = _16251 ? (_16250 ? _18582 : _18581) : _18581;
                                                            bool _18605 = _17544 ? (_17317 ? (_17007 ? (_16785 ? (_16762 ? _18584 : _18575) : (_16762 ? _18565 : _18556)) : (_16785 ? (_16762 ? _18541 : _18532) : (_16762 ? _18522 : _18513))) : (_17007 ? (_16785 ? (_16762 ? _18497 : _18490) : (_16762 ? _18482 : _18471)) : (_16785 ? (_16762 ? _18452 : _18445) : (_16762 ? _18437 : _18426)))) : (_17317 ? (_17007 ? (_16785 ? (_16762 ? (_16427 ? _18584 : (_16251 ? (_16250 ? _18578 : _18577) : _18577)) : (_16427 ? _18575 : (_16251 ? (_16250 ? _18569 : _18568) : _18568))) : (_16762 ? (_16427 ? _18565 : (_16251 ? (_16250 ? _18559 : _18558) : _18558)) : (_16427 ? _18556 : (_16251 ? (_16250 ? _18548 : _18547) : _18547)))) : (_16785 ? (_16762 ? (_16427 ? _18541 : (_16251 ? (_16250 ? _18535 : _18534) : _18534)) : (_16427 ? _18532 : (_16251 ? (_16250 ? _18526 : _18525) : _18525))) : (_16762 ? (_16427 ? _18522 : (_16251 ? (_16250 ? _18516 : _18515) : _18515)) : (_16427 ? _18513 : (_16251 ? (_16250 ? _18505 : _18504) : _18504))))) : (_17007 ? (_16785 ? (_16762 ? (_16427 ? _18497 : (_16251 ? (_16250 ? _18492 : _17406) : _17406)) : (_16427 ? _18490 : (_16251 ? (_16250 ? _18485 : _17377) : _17377))) : (_16762 ? (_16427 ? _18482 : (_16251 ? (_16250 ? _18475 : _18474) : _18474)) : (_16427 ? _18471 : (_16251 ? (_16250 ? _18461 : _18460) : _18460)))) : (_16785 ? (_16762 ? (_16427 ? _18452 : (_16251 ? (_16250 ? _18447 : _17340) : _17340)) : (_16427 ? _18445 : (_16251 ? (_16250 ? _18440 : _15374) : _15374))) : (_16762 ? (_16427 ? _18437 : (_16251 ? (_16250 ? _18430 : _18429) : _18429)) : (_16427 ? _18426 : (_16251 ? (_16250 ? _18416 : _16227) : _16227))))));
                                                            bool _18652 = _17544 ? (_17317 ? (_17007 ? (_16785 ? (_16762 ? _18582 : _18573) : (_16762 ? _18563 : _18554)) : (_16785 ? (_16762 ? _18539 : _18530) : (_16762 ? _18520 : _18511))) : (_17007 ? (_16785 ? (_16762 ? _18495 : _18488) : (_16762 ? _18480 : _18469)) : (_16785 ? (_16762 ? _18450 : _18443) : (_16762 ? _18435 : _18424)))) : (_17317 ? (_17007 ? (_16785 ? (_16762 ? (_16427 ? _18582 : _18578) : (_16427 ? _18573 : _18569)) : (_16762 ? (_16427 ? _18563 : _18559) : (_16427 ? _18554 : _18548))) : (_16785 ? (_16762 ? (_16427 ? _18539 : _18535) : (_16427 ? _18530 : _18526)) : (_16762 ? (_16427 ? _18520 : _18516) : (_16427 ? _18511 : _18505)))) : (_17007 ? (_16785 ? (_16762 ? (_16427 ? _18495 : _18492) : (_16427 ? _18488 : _18485)) : (_16762 ? (_16427 ? _18480 : _18475) : (_16427 ? _18469 : _18461))) : (_16785 ? (_16762 ? (_16427 ? _18450 : _18447) : (_16427 ? _18443 : _18440)) : (_16762 ? (_16427 ? _18435 : _18430) : (_16427 ? _18424 : _18416)))));
                                                            bool _18653 = _18108 ? _18652 : _18605;
                                                            _18659 = _18653 ? 0u : _18411;
                                                            _18660 = _18412;
                                                            _18661 = _18653 ? 0u : _18414;
                                                            _18662 = _18653 ? 0u : _18415;
                                                            _18663 = _18653 ? 0u : _18413;
                                                        }
                                                        _18665 = _18659;
                                                        _18666 = _18660;
                                                        _18667 = _18661;
                                                        _18668 = _18662;
                                                        _18669 = _18663;
                                                    }
                                                    _18670 = _18665;
                                                    _18671 = _18666;
                                                    _18672 = _18667;
                                                    _18673 = _18668;
                                                    _18674 = _18669;
                                                }
                                                _18676 = _18670;
                                                _18677 = _18671;
                                                _18678 = _18672;
                                                _18679 = _18673;
                                                _18680 = _18674;
                                            }
                                            _18682 = _18676;
                                            _18683 = _18678;
                                            _18684 = _16913;
                                            _18685 = _18677;
                                            _18686 = _18679;
                                            _18687 = _18680;
                                        }
                                        _18689 = _18682;
                                        _18690 = _18683;
                                        _18691 = _18684;
                                        _18692 = _18685;
                                        _18693 = _18686;
                                        _18694 = _18687;
                                    }
                                    _18696 = _18689;
                                    _18697 = _18690;
                                    _18698 = _18693;
                                    _18699 = _18691;
                                    _18700 = _18692;
                                    _18701 = _18694;
                                }
                                _18703 = _18696;
                                _18704 = _18697;
                                _18705 = _18698;
                                _18706 = _18699;
                                _18707 = _18700;
                                _18708 = _18701;
                            }
                            _18710 = _18703;
                            _18711 = _18704;
                            _18712 = _18705;
                            _18713 = _18706;
                            _18714 = _18707;
                            _18715 = _18708;
                        }
                        _18716 = _18710;
                        _18717 = _18711;
                        _18718 = _18712;
                        _18719 = _18713;
                        _18720 = _18714;
                        _18721 = _18715;
                    }
                    _18723 = _18716;
                    _18724 = _18717;
                    _18725 = _18718;
                    _18726 = _18719;
                    _18727 = _18720;
                    _18728 = _18721;
                }
                _18730 = _18723;
                _18731 = _18724;
                _18732 = _18725;
                _18733 = _18726;
                _18734 = _18727;
                _18735 = _18728;
            }
            _18737 = _18730;
            _18738 = _18731;
            _18739 = _18732;
            _18740 = _18733;
            _18741 = _18734;
            _18742 = _18735;
        }
        _18744 = _18737;
        _18745 = _18738;
        _18746 = _18739;
        _18747 = _18740;
        _18748 = _18741;
        _18749 = _18742;
    }
    float _1443 = 2.879520893096923828125f * _14918;
    float _18751 = (_1443);
    float _1444 = 1.0f - ((_1100));
    float _1445 = 1.0f - ((_1101));
    float _1446 = 1.0f - ((_1103));
    uint _18752 = 1804u + _14571;
    float _1447 = _14717 * _18751;
    float _1448 = ((_1138)) - gl_FragCoord.y;
    float _18768 = float(_1873 & 255u);
    float _1449 = rcp(((_1447)));
    float _1450 = ((_1137)) - gl_FragCoord.x;
    float _18772 = float((_1873 >> 8u) & 255u);
    float _18773 = mad(_14941, 0.007843137718737125396728515625f, -0.0039215688593685626983642578125f);
    float _1451 = 1.0f - sqrt(_1444);
    float _1452 = 0.0039215688593685626983642578125f * _18768;
    float _18779 = float(_18748 & 255u);
    float _1453 = _14910 * _1449;
    float _18784 = (_1453);
    float _1454 = _1450 + ((_1133));
    float _1455 = 1.0f - sqrt(_1446);
    float _1456 = 1.0f - sqrt(_1445);
    float _1457 = 0.0039215688593685626983642578125f * _18772;
    float _1458 = _1448 + ((_1135));
    float _1459 = clamp(mad(asfloat((2147483648u & asuint(_18784)) | (2147483647u & asuint(sqrt(abs(_18784))))), 0.5f, 0.5f), 0.0f, 1.0f) + _18773;
    uint _18875;
    if ((heap_bab(_14560).Load(min(((_18752 < _14571) ? 1804u : _18752), 2147483584u)) & 2097152u) == 0u)
    {
        _18875 = asuint(_18779);
    }
    else
    {
        uint _18815 = (_2867 << 5u) | 24u;
        uint _18825 = tbl_8;
        bool _18827 = (_18825 >> 31u) != 0u;
        uint _18841 = _18827 ? (_18825 << 4u) : ld_4;
        uint _18842 = _18815 + _18841;
        uint _18868;
        if ((heap_bab(min((_18827 ? HEAP_VIEW_SLOT : _18825), NULL_SLOT)).Load(min(((_18842 < _18841) ? _18815 : _18842), 2147483584u)) & 131072u) == 0u)
        {
            _18868 = 0u;
        }
        else
        {
            uint _18856 = _4666 + 48u;
            uint _18857 = _18856 + _4689;
            _18868 = 128u & (heap_bab(_4693).Load(min(((_18857 < _4689) ? _18856 : _18857), 2147483584u)) << 4u);
        }
        _18875 = asuint(float(((uint(_18779) & 127u) | _18868) & 255u));
    }
    float _1460 = 0.0039215688593685626983642578125f * asfloat(_18875);
    SV_Target.x = (_1104);
    SV_Target.y = (_1105);
    SV_Target.z = (_1102);
    SV_Target.w = _1460;
    SV_Target_1.x = _1196;
    SV_Target_1.y = (_1204);
    SV_Target_1.z = (_1205);
    SV_Target_1.w = (_1206);
    SV_Target_2.x = sqrt(_1451);
    SV_Target_2.y = sqrt(_1456);
    SV_Target_2.z = sqrt(_1455);
    SV_Target_2.w = asfloat(((0u == _18748) && (0u != _14543)) ? 1056964608u : _18747);
    SV_Target_3.x = clamp(_1459, 0.0f, 1.0f);
    SV_Target_3.y = clamp(((asuint(_18773) & 2147483647u) == 0u) ? _18773 : max(_18773, _18773), 0.0f, 1.0f);
    SV_Target_3.z = (_1452);
    SV_Target_3.w = (_1457);
    SV_Target_4.x = _1454;
    SV_Target_4.y = _1458;
    SV_Target_5.x = asfloat(_18749);
    SV_Target_5.y = asfloat(_18746);
    SV_Target_5.z = asfloat(_18745);
    SV_Target_5.w = asfloat(_18744);
}

SPIRV_Cross_Output main(SPIRV_Cross_Input stage_input)
{
    gl_FragCoord = stage_input.gl_FragCoord;
    gl_FragCoord.w = rcp(gl_FragCoord.w);
    COLOR = stage_input.COLOR;
    COLOR_1 = stage_input.COLOR_1;
    COLOR_3 = stage_input.COLOR_3;
    TEXCOORD_20 = stage_input.TEXCOORD_20;
    TEXCOORD = stage_input.TEXCOORD;
    TEXCOORD_1 = stage_input.TEXCOORD_1;
    TEXCOORD_2 = stage_input.TEXCOORD_2;
    TEXCOORD_3 = stage_input.TEXCOORD_3;
    TEXCOORD_4 = stage_input.TEXCOORD_4;
    TEXCOORD_13 = stage_input.TEXCOORD_13;
    TEXCOORD_5 = stage_input.TEXCOORD_5;
    TEXCOORD_6 = stage_input.TEXCOORD_6;
    TEXCOORD_7 = stage_input.TEXCOORD_7;
    TEXCOORD_8 = stage_input.TEXCOORD_8;
    TEXCOORD_10 = stage_input.TEXCOORD_10;
    TEXCOORD_11 = stage_input.TEXCOORD_11;
    TEXCOORD_12 = stage_input.TEXCOORD_12;
    TEXCOORD_19 = stage_input.TEXCOORD_19;
    TEXCOORD_23 = stage_input.TEXCOORD_23;
    frag_main();
    SPIRV_Cross_Output stage_output;
    stage_output.SV_Target = SV_Target;
    stage_output.SV_Target_1 = SV_Target_1;
    stage_output.SV_Target_2 = SV_Target_2;
    stage_output.SV_Target_3 = SV_Target_3;
    stage_output.SV_Target_4 = SV_Target_4;
    stage_output.SV_Target_5 = SV_Target_5;
    return stage_output;
}
