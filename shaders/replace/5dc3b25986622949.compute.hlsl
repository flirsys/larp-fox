// 5dc3b25986622949, compute: the wave-cooperative sibling of e5008781a83e9e6d
// ([numthreads(64, 1, 1)], [WaveSize(32)]; a 133-dword groupshared block, an
// atomic work claim in the prologue, wave-sum reductions through groupshared
// slots 128/129 and any-true flags at 131/132, stores into RWTexture3D
// volumes and RWTexture2D targets). What the values mean is not read here;
// the arithmetic is the translation's, which is the console's.
//
// The code: the translation decompiled in two steps (dxil-spirv, then
// SPIRV-Cross). One SPIR-V change was needed: the program sums doubles across
// the wave (makeDouble / WaveActiveSum(double) / splitDouble), which
// dxil-spirv emits as GLSL pack/unpackDouble2x32 and SPIRV-Cross's HLSL
// backend refuses; those 36 extended instructions are OpBitcast between
// double and uint2 in the SPIR-V fed to SPIRV-Cross, and the HLSL restores
// them as asdouble() and a split_double() helper. Bindings restored as the
// translation makes them (README "Bindings"): user data b0 space0, 12
// dwords, of which dword 4 and dword 5 are read as view tables' bases
// (through t252) and dword 8 is added to SV_GroupID.x (the group base); no
// other dwords are read. t252 and t253 space1; the immediate samplers s0 to
// s5, s4 a comparison sampler; heap views typed as the translation's
// handles (ByteAddressBuffer, Buffer<float4>, Texture1D/2D/3D and
// Texture2DArray<float4>, RWTexture2D<float4>, RWTexture3D<float4>).
//
// Three changes from the translation, all of the bit-identical family.
// First: the t252 table reads after both bases are defined (63 sites, 47
// distinct (base, offset) pairs) are read once where the bases are defined
// (tbl_*) and reused; the two earlier sites keep their loads. Second:
// ByteAddressBuffer loads whose slot and address are value-invariant (never
// derived from groupshared, the statics, or anything written in the program)
// and read at two or more sites (17 distinct loads, 43 sites) are read once
// beside the tbl_* values (ld_*) and reused. The hoisted reads execute
// unconditionally at that point, before the early-out test; they are pure
// clamped reads (out-of-bounds ByteAddressBuffer loads return 0), so the
// only cost is a few loads. This assumes the RWTexture stores do not alias
// the constant/SRV buffer addresses read, the title's binding design, as in
// e500's dedup. Third: the two manual F32->F16 conversion sequences are
// f32tof16(). They are the round-to-nearest-even type (the rounding add is
// present; overflow gives infinity, not saturation), verified against IEEE
// round-to-nearest-even in software; NaN payload bits may differ, as in
// 59b1ba494f18c894.
//
// Kept exactly: all 143 group barriers (none is proven redundant; the
// reductions read the other wave's groupshared slot, so the sync is
// cross-wave by construction), the groupshared atomics, the fdivs, the
// wave ballots and first-lane broadcasts, and every clamp. There are no
// waterfall loops to rewrite.
//
// Visual-comparison round (not bit-identical): 12 of the 329
// zero-guarded multiplies in this decompile are plain products. A
// backward danger analysis over the CFG kept every guard whose value can
// reach a branch/loop condition, a wave reduction, an atomic, a
// groupshared slot later read into one of those, or an address/index;
// that is 317 of them, because the accumulated values feed the wave-sum
// normalization, loop exits and store coordinates. The 12 dropped feed
// only RWTexture store values (final volume/2D writes), so a 0 x inf
// there would show as NaN speckle in fog/volumes, nothing else. See
// NOTES-5dc3-replacement.md, "Visual-comparison round".
//
// fdiv round (no change): all 41 float divisions are
// `precise float _x = 1.0f / (den);` with a variable denominator, and
// the same danger analysis keeps every one of them exact: each quotient
// reaches a branch/loop condition, a wave reduction and an address
// context (three also reach the groupshared atomics), because the
// quotients normalize the accumulated values those phases consume. No
// site converts to rcp() under the keep rule, so this file is the
// visual-round source plus this paragraph. See
// NOTES-5dc3-replacement.md, "fdiv round".

//
// Precise-strip round (targeted, not bit-identical): `precise` is
// dropped from 21 of the 577 precise declarations -- plain
// shading-math float declarations that a backward danger analysis
// over the CFG (the visual/fdiv rounds' analysis, sample/gather
// coordinates added as a terminal sink) proves cannot reach a
// branch/loop condition, a wave reduction, an atomic, a
// groupshared slot later read into one of those, an address/index/
// store coordinate, or a sample/gather coordinate; and that feed
// no kept precise declaration (dxc propagates precise backwards,
// so those would be re-anchored anyway), with every sink-dangerous
// operand still anchored by a kept precise declaration. Every
// quotient keeps its precise (fdiv stays exact, 0 fast), as do all
// precise doubles and everything feeding control, addressing,
// reductions or atomics. The stripped chains may contract/
// reassociate, so final volume/2D texels can move by ~ulps: fog
// banding/shimmer is the suspect look. See
// NOTES-5dc3-replacement.md, "Precise-strip round".

#include "view_heap_layout.hlsli"

static uint _1713;
static bool _10713;

cbuffer UserData : register(b0, space0) { uint4 ud[3]; };

ByteAddressBuffer _40 : register(t252, space1);   // the tables' lists of view slots
ByteAddressBuffer _41 : register(t253, space1);   // per slot, the raw view's shift

Buffer<float4> heap_buf4(uint i) { Buffer<float4> r = ResourceDescriptorHeap[i]; return r; }
ByteAddressBuffer heap_bab(uint i) { ByteAddressBuffer r = ResourceDescriptorHeap[i]; return r; }
Texture2D<float4> heap_tex2d(uint i) { Texture2D<float4> r = ResourceDescriptorHeap[i]; return r; }
RWTexture2D<float4> heap_rwtex2d(uint i) { RWTexture2D<float4> r = ResourceDescriptorHeap[i]; return r; }
Texture2DArray<float4> heap_tex2darray(uint i) { Texture2DArray<float4> r = ResourceDescriptorHeap[i]; return r; }
RWTexture3D<float4> heap_rwtex3d(uint i) { RWTexture3D<float4> r = ResourceDescriptorHeap[i]; return r; }
Texture1D<float4> heap_tex1d(uint i) { Texture1D<float4> r = ResourceDescriptorHeap[i]; return r; }
Texture3D<float4> heap_tex3d(uint i) { Texture3D<float4> r = ResourceDescriptorHeap[i]; return r; }

uint2 split_double(double d) { uint lo; uint hi; asuint(d, lo, hi); return uint2(lo, hi); }
SamplerState _50 : register(s0, space0);
SamplerState _51 : register(s1, space0);
SamplerState _52 : register(s2, space0);
SamplerState _53 : register(s3, space0);
SamplerComparisonState _54 : register(s4, space0);
SamplerState _55 : register(s5, space0);

static uint3 gl_WorkGroupID;
struct SPIRV_Cross_Input
{
    uint3 gl_WorkGroupID : SV_GroupID;
};

groupshared uint _59[133];

void comp_main()
{
    _59[130u] = 0u;
    GroupMemoryBarrierWithGroupSync();
    uint _86;
    InterlockedAdd(_59[130u], (WaveGetLaneIndex() == 0u) ? 32u : 0u, _86);
    uint _87 = WaveReadLaneFirst(_86);
    uint _89 = (_87 + WaveGetLaneIndex()) % 8u;
    uint _92 = _87 + WaveGetLaneIndex();
    uint _94 = (_92 / 8u) % 8u;
    uint4 _98 = ud[1];
    uint _99 = _98.y;
    uint _133 = _40.Load(min((((_99 + 736u) >> 5u) << 2u), 2147483584u));
    bool _136 = (_133 >> 31u) != 0u;
    uint _141 = _136 ? (_133 << 4u) : 0u;
    uint _142 = min((_136 ? HEAP_VIEW_SLOT : _133), NULL_SLOT);
    uint _148 = min((_141 + 16u), 2147483584u) >> 2u;
    float4 _161 = asfloat(uint4(heap_bab(_142).Load((_148) << 2u), heap_bab(_142).Load((_148 + 1u) << 2u), heap_bab(_142).Load((_148 + 2u) << 2u), heap_bab(_142).Load((_148 + 3u) << 2u)));
    uint _166 = uint(_161.x);
    uint _167 = uint(_161.y);
    uint _172 = 128u + ((_92 >> 6u) << 1u);
    uint _177 = _172 + ((_92 & 63u) >> 5u);
    _59[_177] = WaveReadLaneFirst(asuint(heap_buf4(min(_40.Load(min((((_99 + 64u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(min((gl_WorkGroupID.x + ud[2].x), 134217727u)).x));
    GroupMemoryBarrierWithGroupSync();
    uint _179 = _172 + 1u;
    uint _182 = _59[_172];
    GroupMemoryBarrierWithGroupSync();
    uint _186 = (_182 & 65535u) + _89;
    uint _187 = (_182 >> 16u) + _94;
    bool _188 = _166 <= _186;
    bool _189 = _167 <= _187;
    bool _190 = _189 || _188;
    bool _191 = !_190;
    uint _196 = 131u + ((_87 + WaveGetLaneIndex()) >> 5u);
    _59[_196] = uint(WaveActiveAnyTrue(_191));
    GroupMemoryBarrierWithGroupSync();
    uint _201 = _59[131u];
    uint _204 = _59[132u];
    GroupMemoryBarrierWithGroupSync();
    uint _210 = _98.x;
    uint tbl_0 = _40.Load(min((((_99 + 384u) >> 5u) << 2u), 2147483584u));
    uint tbl_1 = _40.Load(min((((_99 + 288u) >> 5u) << 2u), 2147483584u));
    uint tbl_2 = _40.Load(min((((_99 + 640u) >> 5u) << 2u), 2147483584u));
    uint tbl_3 = _40.Load(min((((_99 + 608u) >> 5u) << 2u), 2147483584u));
    uint tbl_4 = _40.Load(min((((_99 + 480u) >> 5u) << 2u), 2147483584u));
    uint tbl_5 = _40.Load(min((((_99 + 96u) >> 5u) << 2u), 2147483584u));
    uint tbl_6 = _40.Load(min((((_99 + 224u) >> 5u) << 2u), 2147483584u));
    uint tbl_7 = _40.Load(min((((_99 + 256u) >> 5u) << 2u), 2147483584u));
    uint tbl_8 = _40.Load(min((((_99 + 128u) >> 5u) << 2u), 2147483584u));
    uint tbl_9 = _40.Load(min((((_210 + 1920u) >> 5u) << 2u), 2147483584u));
    uint tbl_10 = _40.Load(min((((_210 + 384u) >> 5u) << 2u), 2147483584u));
    uint tbl_11 = _40.Load(min((((_210 + 2432u) >> 5u) << 2u), 2147483584u));
    uint tbl_12 = _40.Load(min((((_99 + 512u) >> 5u) << 2u), 2147483584u));
    uint tbl_13 = _40.Load(min((((_99 + 544u) >> 5u) << 2u), 2147483584u));
    uint tbl_14 = _40.Load(min((((_99 + 704u) >> 5u) << 2u), 2147483584u));
    uint tbl_15 = _40.Load(min((((_99 + 448u) >> 5u) << 2u), 2147483584u));
    uint tbl_16 = _40.Load(min((((_99 + 160u) >> 5u) << 2u), 2147483584u));
    uint tbl_17 = _40.Load(min(((_99 >> 5u) << 2u), 2147483584u));
    uint tbl_18 = _40.Load(min((((_210 + 544u) >> 5u) << 2u), 2147483584u));
    uint tbl_19 = _40.Load(min((((_210 + 2176u) >> 5u) << 2u), 2147483584u));
    uint tbl_20 = _40.Load(min((((_210 + 32u) >> 5u) << 2u), 2147483584u));
    uint tbl_21 = _40.Load(min((((_210 + 480u) >> 5u) << 2u), 2147483584u));
    uint tbl_22 = _40.Load(min((((_210 + 2496u) >> 5u) << 2u), 2147483584u));
    uint tbl_23 = _40.Load(min((((_210 + 1088u) >> 5u) << 2u), 2147483584u));
    uint tbl_24 = _40.Load(min((((_210 + 1632u) >> 5u) << 2u), 2147483584u));
    uint tbl_25 = _40.Load(min((((_210 + 992u) >> 5u) << 2u), 2147483584u));
    uint tbl_26 = _40.Load(min((((_210 + 2304u) >> 5u) << 2u), 2147483584u));
    uint tbl_27 = _40.Load(min((((_210 + 2464u) >> 5u) << 2u), 2147483584u));
    uint tbl_28 = _40.Load(min((((_210 + 2336u) >> 5u) << 2u), 2147483584u));
    uint tbl_29 = _40.Load(min((((_210 + 1792u) >> 5u) << 2u), 2147483584u));
    uint tbl_30 = _40.Load(min((((_210 + 1184u) >> 5u) << 2u), 2147483584u));
    uint tbl_31 = _40.Load(min((((_99 + 768u) >> 5u) << 2u), 2147483584u));
    uint tbl_32 = _40.Load(min((((_210 + 736u) >> 5u) << 2u), 2147483584u));
    uint tbl_33 = _40.Load(min((((_210 + 2240u) >> 5u) << 2u), 2147483584u));
    uint tbl_34 = _40.Load(min((((_210 + 2528u) >> 5u) << 2u), 2147483584u));
    uint tbl_35 = _40.Load(min((((_210 + 2208u) >> 5u) << 2u), 2147483584u));
    uint tbl_36 = _40.Load(min((((_99 + 672u) >> 5u) << 2u), 2147483584u));
    uint tbl_37 = _40.Load(min((((_99 + 352u) >> 5u) << 2u), 2147483584u));
    uint tbl_38 = _40.Load(min((((_210 + 1664u) >> 5u) << 2u), 2147483584u));
    uint tbl_39 = _40.Load(min((((_99 + 192u) >> 5u) << 2u), 2147483584u));
    uint tbl_40 = _40.Load(min((((_210 + 2272u) >> 5u) << 2u), 2147483584u));
    uint tbl_41 = _40.Load(min((((_210 + 288u) >> 5u) << 2u), 2147483584u));
    uint tbl_42 = _40.Load(min((((_210 + 2048u) >> 5u) << 2u), 2147483584u));
    uint tbl_43 = _40.Load(min((((_210 + 1248u) >> 5u) << 2u), 2147483584u));
    uint tbl_44 = _40.Load(min((((_99 + 320u) >> 5u) << 2u), 2147483584u));
    uint tbl_45 = _40.Load(min((((_99 + 416u) >> 5u) << 2u), 2147483584u));
    uint tbl_46 = _40.Load(min((((_99 + 576u) >> 5u) << 2u), 2147483584u));
    uint ld_0 = _41.Load(min((min((tbl_41), 2097151u) << 2u), 2147483584u));
    uint ld_1 = heap_bab(min(((((tbl_11) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_11)), NULL_SLOT)).Load(((min((((((tbl_11) >> 31u) != 0u) ? ((tbl_11) << 4u) : 0u) + 1792u), 2147483584u) >> 2u)) << 2u);
    uint ld_2 = heap_bab(min(((((tbl_11) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_11)), NULL_SLOT)).Load(((min((((((tbl_11) >> 31u) != 0u) ? ((tbl_11) << 4u) : 0u) + 1792u), 2147483584u) >> 2u) + 1u) << 2u);
    uint ld_3 = heap_bab(min(((((tbl_11) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_11)), NULL_SLOT)).Load(((min((((((tbl_11) >> 31u) != 0u) ? ((tbl_11) << 4u) : 0u) + 1792u), 2147483584u) >> 2u) + 2u) << 2u);
    uint ld_4 = heap_bab(min(((((tbl_11) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_11)), NULL_SLOT)).Load(((min((((((tbl_11) >> 31u) != 0u) ? ((tbl_11) << 4u) : 0u) + 1792u), 2147483584u) >> 2u) + 3u) << 2u);
    uint ld_5 = heap_bab(min(((((tbl_11) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_11)), NULL_SLOT)).Load(((min((((((tbl_11) >> 31u) != 0u) ? ((tbl_11) << 4u) : 0u) + 1808u), 2147483584u) >> 2u)) << 2u);
    uint ld_6 = heap_bab(min(((((tbl_11) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_11)), NULL_SLOT)).Load(((min((((((tbl_11) >> 31u) != 0u) ? ((tbl_11) << 4u) : 0u) + 1808u), 2147483584u) >> 2u) + 1u) << 2u);
    uint ld_7 = heap_bab(min(((((tbl_11) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_11)), NULL_SLOT)).Load(((min((((((tbl_11) >> 31u) != 0u) ? ((tbl_11) << 4u) : 0u) + 1808u), 2147483584u) >> 2u) + 2u) << 2u);
    uint ld_8 = heap_bab(min(((((tbl_11) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_11)), NULL_SLOT)).Load(((min((((((tbl_11) >> 31u) != 0u) ? ((tbl_11) << 4u) : 0u) + 464u), 2147483584u) >> 2u)) << 2u);
    uint ld_9 = heap_bab(min(((((tbl_11) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_11)), NULL_SLOT)).Load(((min((((((tbl_11) >> 31u) != 0u) ? ((tbl_11) << 4u) : 0u) + 464u), 2147483584u) >> 2u) + 1u) << 2u);
    uint ld_10 = heap_bab(min(((((tbl_11) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_11)), NULL_SLOT)).Load(((min((((((tbl_11) >> 31u) != 0u) ? ((tbl_11) << 4u) : 0u) + 1872u), 2147483584u) >> 2u)) << 2u);
    uint ld_11 = heap_bab(min(((((tbl_11) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_11)), NULL_SLOT)).Load(((min((((((tbl_11) >> 31u) != 0u) ? ((tbl_11) << 4u) : 0u) + 1872u), 2147483584u) >> 2u) + 1u) << 2u);
    uint ld_12 = heap_bab(min(((((tbl_11) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_11)), NULL_SLOT)).Load(((min((((((tbl_11) >> 31u) != 0u) ? ((tbl_11) << 4u) : 0u) + 1872u), 2147483584u) >> 2u) + 2u) << 2u);
    uint ld_13 = _41.Load(min((min((tbl_5), 2097151u) << 2u), 2147483584u));
    uint ld_14 = _41.Load(min((min((tbl_10), 2097151u) << 2u), 2147483584u));
    uint ld_15 = _41.Load(min((min((tbl_20), 2097151u) << 2u), 2147483584u));
    uint ld_16 = _41.Load(min((min((tbl_21), 2097151u) << 2u), 2147483584u));
    if (!((_201 | _204) != 0u))
    {
        return;
    }
    else
    {
        bool _212 = _189 ? false : (!_188);
        bool _214 = _212 && _191;
        float _216 = asfloat(_166);
        float _219 = asfloat(_167);
        bool _221 = _98.z == 0u;
        precise float _222 = 0.5f + (_214 ? float(_186) : _216);
        precise float _225 = 0.5f + (_214 ? float(_187) : _219);
        precise float _227 = _161.z * (_214 ? _222 : _216);
        float _228 = _214 ? _227 : 0.0f;
        precise float _231 = _161.w * (_214 ? _225 : _219);
        float _232 = _214 ? _231 : 0.0f;
        float4 _253 = heap_tex2d(min(tbl_0, NULL_SLOT)).GatherRed(_50, float2(_228, _232));
        uint _262 = _214 ? asuint(_253.x) : 0u;
        uint _263 = _214 ? asuint(_253.y) : 0u;
        uint _264 = _214 ? asuint(_253.z) : 0u;
        uint _265 = _214 ? asuint(_253.w) : 0u;
        float4 _281 = heap_tex2d(min(tbl_1, NULL_SLOT)).GatherRed(_50, float2(_228, _232));
        uint _290 = _214 ? asuint(_281.x) : 0u;
        uint _291 = _214 ? asuint(_281.y) : 0u;
        uint _292 = _214 ? asuint(_281.z) : 0u;
        uint _293 = _214 ? asuint(_281.w) : 0u;
        float _304 = (((_262 | _263) & 2147483647u) == 0u) ? asfloat(_262 & _263) : max(asfloat(_262), asfloat(_263));
        uint _306 = asuint(_304);
        float _313 = _214 ? ((((_306 | _264) & 2147483647u) == 0u) ? asfloat(_306 & _264) : max(_304, asfloat(_264))) : 0.0f;
        uint _314 = asuint(_313);
        float _324 = (((_290 | _291) & 2147483647u) == 0u) ? asfloat(_290 & _291) : max(asfloat(_290), asfloat(_291));
        uint _326 = asuint(_324);
        float _333 = _214 ? ((((_326 | _292) & 2147483647u) == 0u) ? asfloat(_326 & _292) : max(_324, asfloat(_292))) : _219;
        uint _334 = asuint(_333);
        float _343 = _214 ? ((((_314 | _265) & 2147483647u) == 0u) ? asfloat(_314 & _265) : max(_313, asfloat(_265))) : _216;
        float _352 = _214 ? ((((_334 | _293) & 2147483647u) == 0u) ? asfloat(_334 & _293) : max(_333, asfloat(_293))) : _219;
        bool _354 = _343 > _352;
        bool _355 = _221 || _190;
        bool _356 = _221 ? _190 : true;
        bool _358 = _354 ? _356 : _355;
        bool _359 = _358 || _190;
        bool _360 = !_359;
        _59[_196] = uint(WaveActiveAnyTrue(_360));
        GroupMemoryBarrierWithGroupSync();
        uint _363 = _59[131u];
        uint _364 = _59[132u];
        GroupMemoryBarrierWithGroupSync();
        if (!((_363 | _364) != 0u))
        {
            return;
        }
        else
        {
            bool _368 = _221 ? false : _212;
            bool _369 = _221 && _212;
            bool _370 = _354 ? _369 : _368;
            bool _371 = _370 && _360;
            bool _372 = _354 && _212;
            uint _374 = _371 ? (_372 ? _262 : _290) : 0u;
            uint _376 = _371 ? (_372 ? _263 : _291) : 0u;
            uint _378 = _371 ? (_372 ? _264 : _292) : asuint(_352);
            uint _380 = _371 ? (_372 ? _265 : _293) : 0u;
            bool _382 = 0.0f == asfloat(_374);
            bool _384 = 0.0f == asfloat(_376);
            bool _386 = 0.0f == asfloat(_378);
            bool _388 = 0.0f == asfloat(_380);
            bool _392 = _388 ? (_386 ? (_384 ? (_382 ? _358 : true) : true) : true) : true;
            bool _393 = _392 || _359;
            bool _395 = WaveActiveAnyTrue(!_393);
            bool _398 = !(_392 || _393);
            bool _399 = WaveActiveAnyTrue(_398);
            bool _403 = _382 && _370;
            bool _407 = (_388 && (_386 && (_384 && _403))) && _398;
            uint _408 = _407 ? 0u : _262;
            uint _409 = _407 ? 0u : _263;
            uint _410 = _407 ? 0u : _264;
            uint _411 = _407 ? 0u : _265;
            uint _412 = _407 ? 0u : _290;
            uint _413 = _407 ? 1065353216u : _314;
            uint _415 = _407 ? 1065353216u : _374;
            uint _416 = _407 ? 1065353216u : _380;
            float _417 = asfloat(_408);
            float _418 = asfloat(_409);
            float _419 = asfloat(_410);
            float _420 = asfloat(_411);
            uint _431 = min(tbl_2, NULL_SLOT);
            if (_407)
            {
                heap_rwtex2d(_431)[uint2(_186, _187)] = float4(_417, _418, _419, _420);
            }
            float _438 = asfloat(_416);
            float _439 = asfloat(_415);
            uint _452 = min(tbl_3, NULL_SLOT);
            if (_407)
            {
                heap_rwtex2d(_452)[uint2(_186, _187)] = float4(_438, _439, asfloat(_413), asfloat(_412));
            }
            uint _467 = min(tbl_4, NULL_SLOT);
            if (_407)
            {
                heap_rwtex2d(_467)[uint2(_186, _187)] = float4(_417, _418, _419, _420);
            }
            bool _475 = _388 ? (_386 ? (_384 ? (_382 || _358) : _358) : _358) : _358;
            bool _476 = _475 || _359;
            bool _477 = !_476;
            _59[_196] = uint(WaveActiveAnyTrue(_477));
            GroupMemoryBarrierWithGroupSync();
            uint _480 = _59[131u];
            uint _481 = _59[132u];
            GroupMemoryBarrierWithGroupSync();
            if (!((_480 | _481) != 0u))
            {
                return;
            }
            else
            {
                bool _488 = _388 ? (_386 ? (_384 ? (_382 ? false : _370) : _370) : _370) : _370;
                bool _489 = _488 && _477;
                uint _490 = _489 ? 0u : _413;
                GroupMemoryBarrierWithGroupSync();
                if (_489)
                {
                    _59[_490 >> 2u] = _490;
                    _59[(_490 + 4u) >> 2u] = _489 ? 4294967295u : _412;
                }
                uint _499 = _489 ? (_403 ? 1065353216u : _415) : _293;
                uint _502 = _489 ? ((_384 && _370) ? 1065353216u : _376) : _376;
                uint _505 = _489 ? ((_386 && _370) ? 1065353216u : _378) : _412;
                uint _508 = _489 ? ((_388 && _370) ? 1065353216u : _416) : _413;
                float _509 = asfloat(_499);
                float _510 = asfloat(_502);
                float _511 = asfloat(_505);
                uint _513 = _499 | _502;
                float _517 = ((_513 & 2147483647u) == 0u) ? asfloat(_513) : min(_509, _510);
                uint _520 = asuint(_517) | _505;
                float _525 = _489 ? (((_520 & 2147483647u) == 0u) ? asfloat(_520) : min(_517, _511)) : _438;
                float _527 = asfloat(_508);
                uint _529 = asuint(_525) | _508;
                float _534 = _489 ? (((_529 & 2147483647u) == 0u) ? asfloat(_529) : min(_525, _527)) : _438;
                bool _536 = _510 == _534;
                bool _537 = _511 == _534;
                bool _538 = _527 == _534;
                bool _539 = (_509 == _534) && _488;
                uint _546 = _489 ? ((_536 ? _488 : _539) ? 1056964608u : 0u) : _376;
                uint _550 = _489 ? ((_537 ? _488 : (_536 && _488)) ? 1056964608u : (_489 ? (_539 ? 3204448256u : 0u) : _378)) : _378;
                uint _557 = _489 ? ((_538 && _488) ? 3204448256u : _550) : _293;
                bool _558 = _354 ? _356 : true;
                bool _562 = _388 ? (_386 ? (_384 ? (_382 || _558) : _558) : _558) : _558;
                bool _564 = !(_562 || _476);
                bool _565 = WaveActiveAnyTrue(_564);
                bool _567 = !(!_565);
                bool _568 = _354 && _369;
                bool _572 = _388 ? (_386 ? (_384 ? (_382 ? false : _568) : _568) : _568) : _568;
                bool _573 = _572 && _564;
                uint _622;
                uint _623;
                if (_567)
                {
                    uint _584 = tbl_5;
                    bool _586 = (_584 >> 31u) != 0u;
                    uint _589 = min((_586 ? HEAP_VIEW_SLOT : _584), NULL_SLOT);
                    uint _601 = _586 ? (_584 << 4u) : ld_13;
                    uint _602 = 76u + _601;
                    uint _612 = 80u + _601;
                    _622 = heap_bab(_589).Load(min(((_602 < _601) ? 76u : _602), 2147483584u));
                    _623 = heap_bab(_589).Load(min(((_612 < _601) ? 80u : _612), 2147483584u));
                }
                else
                {
                    _622 = 0u;
                    _623 = 0u;
                }
                float _625 = asfloat(_557);
                float _627 = _573 ? mad(asfloat(_622), _625, _228) : _343;
                uint _628 = asuint(_627);
                float _630 = asfloat(_489 ? ((_538 ? _488 : (_537 && _488)) ? 3204448256u : _546) : 0u);
                float _633 = _573 ? mad(asfloat(_623), _630, _232) : asfloat(_550);
                uint _654;
                if (_567)
                {
                    _654 = _573 ? asuint(heap_tex2d(min(tbl_6, NULL_SLOT)).SampleLevel(_50, float2(_627, _633), 0.0f).w) : _628;
                }
                else
                {
                    _654 = _628;
                }
                float _655 = asfloat(_654);
                precise float _656 = 255.0f * _655;
                float _660 = _573 ? ((_655 == 0.0f) ? 0.0f : _656) : _655;
                uint _663 = _573 ? uint(_660) : asuint(_660);
                uint _667 = _573 ? ((_663 >> 7u) & 1u) : _409;
                bool _668 = _354 || _355;
                bool _672 = _388 ? (_386 ? (_384 ? (_382 || _668) : _668) : _668) : _668;
                bool _674 = !(_672 || _476);
                bool _675 = _354 ? false : _368;
                bool _679 = _388 ? (_386 ? (_384 ? (_382 ? false : _675) : _675) : _675) : _675;
                bool _680 = _679 && _674;
                bool _685 = (0.0f != asfloat(_663)) && _679;
                bool _686 = _685 && _674;
                uint _689 = _686 ? (((0.0f != _417) && _685) ? _408 : 1065353216u) : _663;
                uint _694 = _686 ? (((0.0f != asfloat(_667)) && _685) ? _667 : 1065353216u) : asuint(_633);
                uint _698 = _686 ? (((0.0f != _419) && _685) ? _410 : 1065353216u) : (_680 ? 0u : (_573 ? 0u : _546));
                float _700 = asfloat(_689);
                float _701 = asfloat(_694);
                float _702 = asfloat(_698);
                uint _704 = _689 | _694;
                float _708 = ((_704 & 2147483647u) == 0u) ? asfloat(_704) : min(_700, _701);
                uint _711 = asuint(_708) | _698;
                float _716 = _686 ? (((_711 & 2147483647u) == 0u) ? asfloat(_711) : min(_708, _702)) : _700;
                uint _720 = _686 ? (((0.0f != _420) && _685) ? _411 : 1065353216u) : _408;
                uint _723 = asuint(_716) | _720;
                float _728 = _686 ? (((_723 & 2147483647u) == 0u) ? asfloat(_723) : min(_716, asfloat(_720))) : _702;
                uint _729 = asuint(_728);
                uint _730 = _680 ? 1u : _667;
                uint _739 = tbl_5;
                bool _741 = (_739 >> 31u) != 0u;
                uint _744 = min((_741 ? HEAP_VIEW_SLOT : _739), NULL_SLOT);
                uint _755 = _741 ? (_739 << 4u) : ld_13;
                uint _756 = 8u + _755;
                float _763 = asfloat(heap_bab(_744).Load(min(((_756 < _755) ? 8u : _756), 2147483584u)));
                uint _764 = 12u + _755;
                uint _773 = 76u + _755;
                float _780 = asfloat(heap_bab(_744).Load(min(((_773 < _755) ? 76u : _773), 2147483584u)));
                uint _781 = asuint(_780);
                uint _782 = 80u + _755;
                float _789 = asfloat(heap_bab(_744).Load(min(((_782 < _755) ? 80u : _782), 2147483584u)));
                uint _790 = asuint(_789);
                uint _793 = _489 ? ((_94 << 8u) | _89) : _410;
                uint _812 = _489 ? asuint(heap_tex2d(min(tbl_7, NULL_SLOT)).SampleLevel(_50, float2(_228, _232), 0.0f).y) : _720;
                uint _813 = _489 ? 0u : _411;
                precise float _814 = asfloat(heap_bab(_744).Load(min(((_764 < _755) ? 12u : _764), 2147483584u))) + 1.0f;
                float _816 = _489 ? _814 : _511;
                uint _817 = asuint(_816);
                float _821 = _489 ? mad(_789, _630, _232) : _701;
                precise float _823 = _816 - _534;
                uint _842 = _489 ? asuint(heap_tex2d(min(tbl_8, NULL_SLOT)).SampleLevel(_50, float2(_489 ? mad(_780, _625, _228) : _716, _821), 0.0f).x) : asuint(_821);
                precise float _843 = 1.0f / (_489 ? _823 : _527);
                float _844 = _489 ? _843 : _716;
                precise float _845 = _763 * _844;
                bool _846 = _763 == 0.0f;
                float _850 = _489 ? ((_846 || (_844 == 0.0f)) ? 0.0f : _845) : _716;
                uint _851 = asuint(_850);
                float _860 = _489 ? ((((_729 | _812) & 2147483647u) == 0u) ? asfloat(_729 & _812) : max(_728, asfloat(_812))) : _728;
                uint _861 = asuint(_860);
                uint _922 = _489 ? (_793 | (_489 ? (f32tof16(asfloat(_851)) << 16u) : _720)) : _720;
                precise float _923 = _816 - _860;
                GroupMemoryBarrierWithGroupSync();
                if (_489)
                {
                    uint _929;
                    InterlockedMin(_59[(_813 + 4u) >> 2u], _922, _929);
                }
                precise float _930 = 1.0f / (_489 ? _923 : _438);
                float _931 = _489 ? _930 : _438;
                float _932 = asfloat(_842);
                precise float _933 = _816 - _932;
                float _934 = asfloat(_922);
                precise float _936 = _763 * _931;
                float _940 = _489 ? ((_846 || (_931 == 0.0f)) ? 0.0f : _936) : _527;
                uint _941 = asuint(_940);
                precise float _942 = 1.0f / (_489 ? _933 : _934);
                float _943 = _489 ? _942 : _934;
                precise float _945 = _763 * _943;
                float _949 = _489 ? ((_846 || (_943 == 0.0f)) ? 0.0f : _945) : _439;
                uint _950 = asuint(_949);
                uint _952 = _950 | _941;
                uint _958 = asuint(_489 ? (((_952 & 2147483647u) == 0u) ? asfloat(_952) : min(_949, _940)) : _438);
                uint _962 = _489 ? (((0.0f != _860) && ((_860 <= _534) && _488)) ? _958 : _950) : asuint(_943);
                float _963 = asfloat(_962);
                uint _1008 = _489 ? (f32tof16(asfloat(_962)) << 16u) : _958;
                GroupMemoryBarrierWithGroupSync();
                if (_489)
                {
                    uint _1013;
                    InterlockedMax(_59[_813 >> 2u], _489 ? (_793 | _1008) : _410, _1013);
                }
                uint _1015 = _489 ? (63u & _186) : _410;
                uint _1017 = _489 ? (63u & _187) : _411;
                bool _1018 = 0u == _730;
                uint _1021 = ((_1018 && _488) && _477) ? 1065353216u : 0u;
                bool _1022 = _1018 || _475;
                _59[_177] = uint(WaveActiveAnyTrue(!_1022));
                GroupMemoryBarrierWithGroupSync();
                uint _1026 = _59[_172];
                uint _1027 = _59[_179];
                GroupMemoryBarrierWithGroupSync();
                uint _10012;
                uint _10013;
                uint _10014;
                uint _10015;
                uint _10016;
                uint _10017;
                uint _10018;
                uint _10019;
                uint _10020;
                uint _10021;
                uint _10022;
                uint _10023;
                uint _10024;
                uint _10025;
                uint _10026;
                uint _10027;
                uint _10028;
                uint _10029;
                uint _10030;
                uint _10031;
                uint _10032;
                if ((_1026 | _1027) == 0u)
                {
                    _10012 = _89;
                    _10013 = _851;
                    _10014 = asuint(_228);
                    _10015 = asuint(_232);
                    _10016 = _962;
                    _10017 = _730;
                    _10018 = _1015;
                    _10019 = _1017;
                    _10020 = _1008;
                    _10021 = _950;
                    _10022 = _941;
                    _10023 = _817;
                    _10024 = _291;
                    _10025 = _292;
                    _10026 = _557;
                    _10027 = 0u;
                    _10028 = _1021;
                    _10029 = 0u;
                    _10030 = 0u;
                    _10031 = _1021;
                    _10032 = _1021;
                }
                else
                {
                    bool _1030 = _1018 ? false : _488;
                    bool _1031 = _1030 && _477;
                    uint _1032 = _1031 ? 1u : _1008;
                    uint _1039 = 16u + _755;
                    uint _1047 = 20u + _755;
                    uint _1056 = 24u + _755;
                    uint _1065 = 28u + _755;
                    uint _1074 = 32u + _755;
                    uint _1082 = 36u + _755;
                    uint _1091 = 40u + _755;
                    precise float _1100 = 1.0f - _232;
                    float _1101 = asfloat(_730);
                    uint _1113 = min(tbl_9, NULL_SLOT);
                    uint _1122 = 44u + _755;
                    uint _1131 = 48u + _755;
                    uint _1140 = _1031 ? 0u : _292;
                    float _1144 = asfloat(_1015);
                    float _1145 = _1031 ? mad(_228, 2.0f, -1.0f) : _1144;
                    float _1147 = _1031 ? mad(_1031 ? _1100 : _1101, 2.0f, -1.0f) : _1101;
                    precise float _1148 = _963 - _850;
                    float _1149 = _1031 ? _1148 : 0.0f;
                    uint _1150 = asuint(_1149);
                    GroupMemoryBarrierWithGroupSync();
                    uint _1154 = _1031 ? _59[_1140 >> 2u] : _941;
                    uint _1158 = _59[(_1140 + 4u) >> 2u];
                    uint _1159 = _1031 ? _1158 : _817;
                    float _1162 = asfloat(_1017);
                    float _1165 = asfloat(_1032);
                    float _1170 = _1031 ? float((heap_bab(_142).Load(min(_141, 2147483584u)) & 63u) & 255u) : 0.0f;
                    uint _1171 = asuint(_1170);
                    float _1175 = _1031 ? mad(asfloat(heap_bab(_744).Load(min(((_1039 < _755) ? 16u : _1039), 2147483584u))), _1145, _1031 ? mad(_1147, asfloat(heap_bab(_744).Load(min(((_1047 < _755) ? 20u : _1047), 2147483584u))), asfloat(heap_bab(_744).Load(min(((_1056 < _755) ? 24u : _1056), 2147483584u)))) : _1162) : _1162;
                    float _1177 = _1031 ? mad(asfloat(heap_bab(_744).Load(min(((_1065 < _755) ? 28u : _1065), 2147483584u))), _1145, _1031 ? mad(_1147, asfloat(heap_bab(_744).Load(min(((_1074 < _755) ? 32u : _1074), 2147483584u))), asfloat(heap_bab(_744).Load(min(((_1082 < _755) ? 36u : _1082), 2147483584u)))) : _1165) : _1165;
                    float _1179 = _1031 ? mad(asfloat(heap_bab(_744).Load(min(((_1091 < _755) ? 40u : _1091), 2147483584u))), _1145, _1031 ? mad(_1147, asfloat(heap_bab(_744).Load(min(((_1122 < _755) ? 44u : _1122), 2147483584u))), asfloat(heap_bab(_744).Load(min(((_1131 < _755) ? 48u : _1131), 2147483584u)))) : _949) : _949;
                    bool _1182 = _89 == ((_1159 << 24u) >> 24u);
                    precise float _1183 = _1177 * _1177;
                    bool _1187 = _94 == ((_1159 << 16u) >> 24u);
                    bool _1190 = _89 == ((_1154 << 24u) >> 24u);
                    bool _1193 = _94 == ((_1154 << 16u) >> 24u);
                    precise float _1194 = _1177 * _850;
                    bool _1195 = _1177 == 0.0f;
                    bool _1196 = _850 == 0.0f;
                    float _1199 = _1031 ? ((_1195 || _1196) ? 0.0f : _1194) : _1144;
                    precise float _1202 = _1179 * _850;
                    bool _1203 = _1179 == 0.0f;
                    float _1206 = _1031 ? ((_1203 || _1196) ? 0.0f : _1202) : 0.0f;
                    float _1212 = _1031 ? (((_1150 & 2147483647u) == 0u) ? 0.0f : max(0.0f, _1149)) : asfloat(_89);
                    uint _1213 = asuint(_1212);
                    float _1217 = _1031 ? rsqrt(_1031 ? mad(_1179, _1179, _1031 ? mad(_1175, _1175, _1031 ? _1183 : _1101) : _1101) : _1101) : 0.0f;
                    precise float _1218 = _1175 * _850;
                    bool _1219 = _1175 == 0.0f;
                    float _1222 = _1031 ? ((_1219 || _1196) ? 0.0f : _1218) : _1101;
                    precise float _1223 = _1217 * _1175;
                    bool _1224 = _1217 == 0.0f;
                    float _1227 = _1031 ? ((_1224 || _1219) ? 0.0f : _1223) : _1162;
                    precise float _1228 = _1217 * _1177;
                    float _1231 = _1031 ? ((_1224 || _1195) ? 0.0f : _1228) : _1165;
                    precise float _1232 = _1217 * _1179;
                    float _1235 = _1031 ? ((_1224 || _1203) ? 0.0f : _1232) : _949;
                    float _1236 = asfloat(_1031 ? asuint(heap_tex2darray(_1113).Load(int4(uint3(_1015, _1017, _1032), 0u)).x) : _291);
                    float _1239 = _1031 ? mad(0.61803400516510009765625f, _1170, _1236) : _1236;
                    float _1240 = frac(_1239);
                    float _1245 = _1031 ? ((_1240 >= 1.0f) ? 0.999999940395355224609375f : _1240) : asfloat(_94);
                    _59[_177] = asuint(WaveActiveSum(asfloat(_1030 ? _1140 : 0u)));
                    GroupMemoryBarrierWithGroupSync();
                    uint _1251 = _59[_172];
                    uint _1252 = _59[_179];
                    GroupMemoryBarrierWithGroupSync();
                    precise float _1255 = asfloat(_1251) + asfloat(_1252);
                    uint _1257 = _1031 ? 1072693248u : _817;
                    double _1262 = asdouble(_1030 ? (_1031 ? 0u : _941) : 0u, _1030 ? _1257 : 0u);
                    double _1264 = WaveActiveSum(_1262);
                    uint2 _1265 = split_double(_1264);
                    _59[_177] = _1265.x;
                    GroupMemoryBarrierWithGroupSync();
                    uint _1268 = _59[_172];
                    uint _1269 = _59[_179];
                    GroupMemoryBarrierWithGroupSync();
                    _59[_177] = _1265.y;
                    GroupMemoryBarrierWithGroupSync();
                    uint _1270 = _59[_172];
                    uint _1271 = _59[_179];
                    GroupMemoryBarrierWithGroupSync();
                    precise double _1276 = asdouble(_1268, _1270) + asdouble(_1269, _1271);
                    uint2 _1277 = split_double(_1276);
                    uint _1278 = _1277.x;
                    double _1279 = WaveActiveSum(_1262);
                    uint2 _1280 = split_double(_1279);
                    _59[_177] = _1280.x;
                    GroupMemoryBarrierWithGroupSync();
                    uint _1283 = _59[_172];
                    uint _1284 = _59[_179];
                    GroupMemoryBarrierWithGroupSync();
                    _59[_177] = _1280.y;
                    GroupMemoryBarrierWithGroupSync();
                    uint _1285 = _59[_172];
                    uint _1286 = _59[_179];
                    GroupMemoryBarrierWithGroupSync();
                    precise double _1291 = asdouble(_1283, _1285) + asdouble(_1284, _1286);
                    uint2 _1292 = split_double(_1291);
                    uint _1293 = _1292.y;
                    uint _1294 = _1031 ? 1065353216u : _941;
                    _59[_177] = asuint(WaveActiveSum(asfloat(_1030 ? _1294 : 0u)));
                    GroupMemoryBarrierWithGroupSync();
                    uint _1299 = _59[_172];
                    uint _1300 = _59[_179];
                    GroupMemoryBarrierWithGroupSync();
                    precise float _1303 = asfloat(_1299) + asfloat(_1300);
                    bool _1305 = _1187 ? (_1182 ? _1022 : true) : true;
                    bool _1306 = _1305 || _476;
                    bool _1307 = !_1306;
                    bool _1308 = WaveActiveAnyTrue(_1307);
                    bool _1309 = !_1308;
                    uint _1366;
                    uint _1367;
                    uint _1368;
                    if (!_1309)
                    {
                        uint _1319 = tbl_10;
                        bool _1321 = (_1319 >> 31u) != 0u;
                        uint _1324 = min((_1321 ? HEAP_VIEW_SLOT : _1319), NULL_SLOT);
                        uint _1335 = _1321 ? (_1319 << 4u) : ld_14;
                        uint _1336 = 576u + _1335;
                        uint _1346 = 592u + _1335;
                        uint _1356 = 596u + _1335;
                        _1366 = heap_bab(_1324).Load(min(((_1336 < _1335) ? 576u : _1336), 2147483584u));
                        _1367 = heap_bab(_1324).Load(min(((_1346 < _1335) ? 592u : _1346), 2147483584u));
                        _1368 = heap_bab(_1324).Load(min(((_1356 < _1335) ? 596u : _1356), 2147483584u));
                    }
                    else
                    {
                        _1366 = 0u;
                        _1367 = 0u;
                        _1368 = 0u;
                    }
                    bool _1370 = _1187 && (_1182 && _1030);
                    bool _1371 = _1370 && _1307;
                    precise float _1373 = 1.0f / asfloat(_1366);
                    float _1374 = asfloat(_1294);
                    float _1375 = _1371 ? _1373 : _1374;
                    float _1376 = asfloat(_1367);
                    precise float _1377 = 68.0f * _1376;
                    float _1382 = _1371 ? ((_1376 == 0.0f) ? 0.0f : _1377) : asfloat(_1257);
                    precise float _1383 = _850 * _1375;
                    float _1393 = _1371 ? log2(_1371 ? mad(_1371 ? clamp((_1196 || (_1375 == 0.0f)) ? 0.0f : _1383, 0.0f, 1.0f) : _1374, asfloat(_1368), 1.0f) : _1374) : _1374;
                    precise float _1394 = _1382 * _1393;
                    float _1399 = _1371 ? (((_1382 == 0.0f) || (_1393 == 0.0f)) ? 0.0f : _1394) : _1374;
                    uint _1400 = asuint(_1399);
                    uint _1404 = _1371 ? (1u + (_1371 ? uint(int(_1399)) : _1400)) : _1400;
                    uint _1408 = _1371 ? ((int(67u) < int(_1404)) ? 67u : _1404) : _1400;
                    bool _1409 = int(4294967295u) < int(_1408);
                    bool _1411 = (_1409 ? _1305 : true) || _1306;
                    bool _1412 = !_1411;
                    bool _1413 = WaveActiveAnyTrue(_1412);
                    bool _1415 = (!_1413) || _1309;
                    bool _1416 = !_1415;
                    bool _1417 = _1409 && _1370;
                    bool _1418 = _1417 && _1412;
                    uint _1419 = _1293 & 2147483648u;
                    uint _1422 = (_1293 >> 20u) & 2047u;
                    uint _1424 = _1293 & 1048575u;
                    bool _1427 = (_1424 | _1278) != 0u;
                    uint _1431 = (_1424 << 3u) | (_1278 >> 29u);
                    uint _1432 = _1278 & 536870911u;
                    uint _1448 = 8388608u | _1431;
                    uint _1449 = 897u - _1422;
                    uint _1452 = (_1449 < 1u) ? 1u : _1449;
                    uint _1454 = (_1452 > 23u) ? 23u : _1452;
                    uint _1455 = _1448 >> _1454;
                    uint _1457 = _1448 << (32u - _1454);
                    uint _1524;
                    uint _1525;
                    if (_1416)
                    {
                        uint _1500 = tbl_11;
                        bool _1502 = (_1500 >> 31u) != 0u;
                        uint _1506 = min((_1502 ? HEAP_VIEW_SLOT : _1500), NULL_SLOT);
                        uint _1512 = min(((_1502 ? (_1500 << 4u) : 0u) + 464u), 2147483584u) >> 2u;
                        float2 _1519 = asfloat(uint2(ld_8, ld_9));
                        _1524 = asuint(_1519.x);
                        _1525 = asuint(_1519.y);
                    }
                    else
                    {
                        _1524 = 0u;
                        _1525 = 0u;
                    }
                    precise float _1526 = 1.0f / (_1418 ? asfloat((_1422 < 874u) ? (_1419 | uint((_1422 == 873u) && _1427)) : ((_1422 < 897u) ? (_1419 | (_1455 + uint(((_1457 >> 31u) != 0u) && ((((_1457 & 2147483647u) | _1432) != 0u) || ((_1455 & 1u) != 0u))))) : ((_1422 >= 1151u) ? (_1419 | (((_1422 == 2047u) && _1427) ? (2143289344u | _1431) : 2139095040u)) : (_1419 | ((((_1422 - 896u) << 23u) + _1431) + uint((_1432 > 268435456u) || ((_1432 == 268435456u) && ((_1431 & 1u) != 0u)))))))) : _1382);
                    float _1527 = _1418 ? _1526 : _1382;
                    precise float _1529 = _1255 * _1527;
                    bool _1531 = _1527 == 0.0f;
                    float _1534 = _1418 ? (((_1255 == 0.0f) || _1531) ? 0.0f : _1529) : _1217;
                    uint _1535 = asuint(_1534);
                    precise float _1536 = _1303 * _1527;
                    float _1540 = _1418 ? (((_1303 == 0.0f) || _1531) ? 0.0f : _1536) : 0.0f;
                    uint _1541 = asuint(_1540);
                    float _1542 = asfloat(_1524);
                    precise float _1543 = _1542 * _228;
                    bool _1545 = _228 == 0.0f;
                    float _1548 = _1418 ? (((_1542 == 0.0f) || _1545) ? 0.0f : _1543) : _1239;
                    float _1550 = asfloat(_1525);
                    precise float _1551 = _1550 * _232;
                    bool _1553 = _232 == 0.0f;
                    float _1557 = _1418 ? (((_1550 == 0.0f) || _1553) ? 0.0f : _1551) : asfloat(_1140);
                    uint _1558 = asuint(_1557);
                    uint _1560 = _1418 ? uint(_1548) : asuint(_1527);
                    uint _1562 = _1418 ? uint(_1557) : asuint(_1548);
                    uint _1568;
                    uint _1570;
                    uint _1572;
                    uint _1574;
                    uint _1576;
                    uint _1578;
                    uint _1580;
                    bool _1584;
                    float _1593;
                    float _1594;
                    float _1595;
                    uint _1606;
                    float _1612;
                    uint _1625;
                    bool _1630;
                    bool _10575;
                    bool _10706;
                    uint _1563 = 0u;
                    uint _1565 = 0u;
                    uint _1567 = _1558;
                    uint _1569 = _1150;
                    uint _1571 = _1171;
                    uint _1573 = 0u;
                    uint _1575 = 0u;
                    uint _1577 = 0u;
                    uint _1579 = 0u;
                    bool _1581 = _1417;
                    bool _1583 = _1417;
                    bool _1585;
                    bool _1587;
                    for (;;)
                    {
                        _1585 = !_1581;
                        _1587 = !(_1585 || _1411);
                        bool _1588 = WaveActiveAnyTrue(_1587);
                        bool _1592 = _1581 && _1587;
                        _1570 = _1592 ? _1535 : _1569;
                        _1572 = _1592 ? _1535 : _1571;
                        _1574 = _1592 ? 0u : _1573;
                        _1568 = _1592 ? _1565 : _1567;
                        _1576 = _1592 ? _1541 : _1575;
                        _1578 = _1592 ? _1541 : _1577;
                        _1580 = _1592 ? 0u : _1579;
                        _1593 = asfloat(_1570);
                        _1594 = asfloat(_1572);
                        _1595 = asfloat(_1574);
                        _1606 = min(tbl_12, NULL_SLOT);
                        if (_1592)
                        {
                            heap_rwtex3d(_1606)[uint3(_1560, _1562, _1568)] = float4(_1534, _1593, _1594, _1595);
                        }
                        _1612 = asfloat(_1576);
                        _1625 = min(tbl_13, NULL_SLOT);
                        if (_1592)
                        {
                            heap_rwtex3d(_1625)[uint3(_1560, _1562, _1568)] = float4(_1540, _1612, asfloat(_1578), asfloat(_1580));
                        }
                        _1630 = _1565 == _1408;
                        _1584 = _1630 ? _1585 : true;
                        if ((_1583 && _1584) && _1416)
                        {
                            uint _1564 = _1563 + 1u;
                            if (_1564 < 4096u)
                            {
                                _1563 = _1564;
                                _1565++;
                                _1567 = _1568;
                                _1569 = _1570;
                                _1571 = _1572;
                                _1573 = _1574;
                                _1575 = _1576;
                                _1577 = _1578;
                                _1579 = _1580;
                                _1581 = _1630 ? false : _1581;
                                _1583 = _1584;
                                continue;
                            }
                            else
                            {
                                _10706 = true;
                                _10575 = false;
                                break;
                            }
                        }
                        else
                        {
                            _10706 = false;
                            _10575 = true;
                            break;
                        }
                    }
                    bool _10573;
                    uint _10615;
                    uint _10619;
                    uint _10623;
                    uint _10627;
                    uint _10631;
                    uint _10635;
                    uint _10639;
                    uint _10643;
                    uint _10647;
                    uint _10651;
                    uint _10655;
                    uint _10659;
                    uint _10663;
                    uint _10667;
                    uint _10671;
                    uint _10675;
                    uint _10679;
                    uint _10683;
                    uint _10687;
                    uint _10691;
                    uint _10695;
                    if (_10575)
                    {
                        uint _1642 = tbl_14;
                        bool _1644 = (_1642 >> 31u) != 0u;
                        uint _1647 = _1644 ? (_1642 << 4u) : 0u;
                        uint _1648 = min((_1644 ? HEAP_VIEW_SLOT : _1642), NULL_SLOT);
                        uint _1654 = min((_1647 + 192u), 2147483584u) >> 2u;
                        float3 _1665 = asfloat(uint3(heap_bab(_1648).Load((_1654) << 2u), heap_bab(_1648).Load((_1654 + 1u) << 2u), heap_bab(_1648).Load((_1654 + 2u) << 2u)));
                        float _1668 = _1665.z;
                        uint _1672 = min((_1647 + 208u), 2147483584u) >> 2u;
                        float4 _1685 = asfloat(uint4(heap_bab(_1648).Load((_1672) << 2u), heap_bab(_1648).Load((_1672 + 1u) << 2u), heap_bab(_1648).Load((_1672 + 2u) << 2u), heap_bab(_1648).Load((_1672 + 3u) << 2u)));
                        float _1686 = _1685.x;
                        float _1687 = _1685.y;
                        float _1688 = _1685.z;
                        uint _1690 = asuint(_1685.w);
                        precise float _1691 = _1206 - _1668;
                        float _1693 = _1031 ? _1691 : asfloat(_1562);
                        uint _1694 = asuint(_1693);
                        precise float _1695 = _1222 - _1665.x;
                        float _1697 = _1031 ? _1695 : asfloat(_1408);
                        precise float _1699 = _1199 - _1665.y;
                        float _1701 = _1031 ? _1699 : asfloat(_1560);
                        bool _1706 = !((_1018 || _672) || _476);
                        uint _1721;
                        if (!(!WaveActiveAnyTrue(_1706)))
                        {
                            _1721 = (uint3(_1713, _1713, heap_bab(_142).Load(((min((_141 + 208u), 2147483584u) >> 2u) + 2u) << 2u))).z;
                        }
                        else
                        {
                            _1721 = 0u;
                        }
                        bool _1723 = (_1018 ? false : _679) && _1706;
                        uint _1724 = _1723 ? _1721 : (_1031 ? _1694 : _1568);
                        bool _1727 = !((_1018 || _562) || _476);
                        bool _1728 = WaveActiveAnyTrue(_1727);
                        bool _1730 = !(!_1728);
                        uint _1731;
                        uint _1732;
                        if (_1730)
                        {
                            _1731 = _781;
                            _1732 = _790;
                        }
                        else
                        {
                            _1731 = 0u;
                            _1732 = 0u;
                        }
                        bool _1734 = (_1018 ? false : _572) && _1727;
                        float _1737 = _1734 ? mad(asfloat(_1731), _625, _228) : _1534;
                        uint _1738 = asuint(_1737);
                        float _1741 = _1734 ? mad(asfloat(_1732), _630, _232) : _1593;
                        uint _1761;
                        if (_1730)
                        {
                            _1761 = _1734 ? asuint(heap_tex2d(min(tbl_15, NULL_SLOT)).SampleLevel(_50, float2(_1737, _1741), 0.0f).y) : _1738;
                        }
                        else
                        {
                            _1761 = _1738;
                        }
                        bool _1762 = WaveActiveAnyTrue(_1706);
                        bool _1764 = !(!_1762);
                        uint _1765;
                        uint _1766;
                        if (_1764)
                        {
                            _1765 = _781;
                            _1766 = _790;
                        }
                        else
                        {
                            _1765 = 0u;
                            _1766 = 0u;
                        }
                        float _1769 = _1723 ? mad(asfloat(_1765), _625, _228) : _625;
                        float _1772 = _1723 ? mad(asfloat(_1766), _630, _232) : _630;
                        uint _1793;
                        if (_1764)
                        {
                            _1793 = _1723 ? asuint(heap_tex2d(min(tbl_16, NULL_SLOT)).SampleLevel(_50, float2(_1769, _1772), 0.0f).x) : _1761;
                        }
                        else
                        {
                            _1793 = _1761;
                        }
                        float _1794 = asfloat(_1793);
                        precise float _1795 = 255.0f * _1794;
                        float _1798 = _1031 ? ((_1794 == 0.0f) ? 0.0f : _1795) : _1769;
                        uint _1799 = asuint(_1798);
                        uint _1801 = _1031 ? uint(_1798) : _1799;
                        uint _1803 = _1031 ? (64u & _1801) : asuint(_1772);
                        uint _1805 = _1031 ? (63u & _1801) : _1580;
                        bool _1809 = ((0u == _1803) && _1030) && _477;
                        float _1812 = asfloat(_1031 ? 0u : _1799);
                        float _1813 = _1809 ? float(_1805 & 255u) : _1812;
                        uint _1814 = _1809 ? 4294967295u : _1805;
                        precise float _1815 = 0.01587301678955554962158203125f * _1813;
                        float _1820 = _1809 ? clamp((_1813 == 0.0f) ? 0.0f : _1815, 0.0f, 1.0f) : _1812;
                        precise float _1821 = _1820 * _1820;
                        float _1822 = _1809 ? _1821 : _1812;
                        precise float _1824 = _1231 * _1231;
                        float _1825 = asfloat(_1803);
                        uint _1829 = min((_1647 + 160u), 2147483584u) >> 2u;
                        float3 _1839 = asfloat(uint3(heap_bab(_1648).Load((_1829) << 2u), heap_bab(_1648).Load((_1829 + 1u) << 2u), heap_bab(_1648).Load((_1829 + 2u) << 2u)));
                        float _1841 = _1839.y;
                        uint _1854 = tbl_17;
                        bool _1856 = (_1854 >> 31u) != 0u;
                        uint _1859 = min((_1856 ? HEAP_VIEW_SLOT : _1854), NULL_SLOT);
                        uint _1870 = _1856 ? (_1854 << 4u) : _41.Load(min((min(_1854, 2097151u) << 2u), 2147483584u));
                        uint _1871 = 300u + _1870;
                        float _1879 = asfloat(heap_bab(_1859).Load(min(((_1871 < _1870) ? 300u : _1871), 2147483584u)));
                        uint _1880 = 304u + _1870;
                        float _1888 = asfloat(heap_bab(_1859).Load(min(((_1880 < _1870) ? 304u : _1880), 2147483584u)));
                        uint _1889 = 308u + _1870;
                        float _1897 = asfloat(heap_bab(_1859).Load(min(((_1889 < _1870) ? 308u : _1889), 2147483584u)));
                        uint _1900 = min((_141 + 192u), 2147483584u) >> 2u;
                        float4 _1911 = asfloat(uint4(_1713, heap_bab(_142).Load((_1900 + 1u) << 2u), heap_bab(_142).Load((_1900 + 2u) << 2u), heap_bab(_142).Load((_1900 + 3u) << 2u)));
                        float _1914 = _1911.z;
                        float _1915 = _1911.w;
                        float _1921 = asfloat(heap_bab(_142).Load(min((_141 + 208u), 2147483584u)));
                        precise float _1922 = (-0.00012500000593718141317367553710938f) * _1668;
                        float3 _1934 = asfloat(uint3(_1713, _1713, heap_bab(_142).Load(((min((_141 + 224u), 2147483584u) >> 2u) + 2u) << 2u)));
                        float _1935 = _1934.z;
                        float _1937 = _1031 ? rsqrt(_1031 ? mad(_1235, _1235, _1031 ? mad(_1227, _1227, _1031 ? _1824 : _1825) : _1825) : _1825) : _1741;
                        uint _1946 = tbl_10;
                        bool _1948 = (_1946 >> 31u) != 0u;
                        uint _1951 = min((_1948 ? HEAP_VIEW_SLOT : _1946), NULL_SLOT);
                        uint _1962 = _1948 ? (_1946 << 4u) : ld_14;
                        uint _1963 = 236u + _1962;
                        float _1971 = asfloat(heap_bab(_1951).Load(min(((_1963 < _1962) ? 236u : _1963), 2147483584u)));
                        uint _1972 = 240u + _1962;
                        float _1980 = asfloat(heap_bab(_1951).Load(min(((_1972 < _1962) ? 240u : _1972), 2147483584u)));
                        uint _1981 = 244u + _1962;
                        float _1989 = asfloat(heap_bab(_1951).Load(min(((_1981 < _1962) ? 244u : _1981), 2147483584u)));
                        uint _1990 = asuint(_1989);
                        float _1992 = _1031 ? log2(_1031 ? ((_1668 == 0.0f) ? 0.0f : _1922) : _1794) : _1794;
                        uint _2001 = tbl_11;
                        bool _2003 = (_2001 >> 31u) != 0u;
                        uint _2006 = _2003 ? (_2001 << 4u) : 0u;
                        uint _2007 = min((_2003 ? HEAP_VIEW_SLOT : _2001), NULL_SLOT);
                        uint _2013 = min((_2006 + 1840u), 2147483584u) >> 2u;
                        float4 _2026 = asfloat(uint4(heap_bab(_2007).Load((_2013) << 2u), heap_bab(_2007).Load((_2013 + 1u) << 2u), heap_bab(_2007).Load((_2013 + 2u) << 2u), heap_bab(_2007).Load((_2013 + 3u) << 2u)));
                        float _2027 = _2026.x;
                        float _2029 = _2026.y;
                        float _2031 = _2026.z;
                        uint _2034 = asuint(_2026.w);
                        uint _2038 = min((_2006 + 1856u), 2147483584u) >> 2u;
                        float3 _2048 = asfloat(uint3(heap_bab(_2007).Load((_2038) << 2u), heap_bab(_2007).Load((_2038 + 1u) << 2u), heap_bab(_2007).Load((_2038 + 2u) << 2u)));
                        float _2049 = _2048.x;
                        float _2051 = _2048.y;
                        float _2053 = _2048.z;
                        precise float _2055 = _1937 * _1231;
                        bool _2056 = _1937 == 0.0f;
                        float _2060 = _1031 ? ((_2056 || (_1231 == 0.0f)) ? 0.0f : _2055) : _1594;
                        precise float _2062 = _1937 * _1227;
                        precise float _2067 = _1937 * _1235;
                        float _2071 = _1031 ? ((_2056 || (_1235 == 0.0f)) ? 0.0f : _2067) : _1612;
                        uint _2072 = asuint(_2071);
                        uint _2081 = tbl_18;
                        bool _2083 = (_2081 >> 31u) != 0u;
                        uint _2097 = _2083 ? (_2081 << 4u) : _41.Load(min((min(_2081, 2097151u) << 2u), 2147483584u));
                        uint _2098 = 84u + _2097;
                        float _2106 = asfloat(heap_bab(min((_2083 ? HEAP_VIEW_SLOT : _2081), NULL_SLOT)).Load(min(((_2098 < _2097) ? 84u : _2098), 2147483584u)));
                        precise float _2107 = _1841 * _1199;
                        precise float _2113 = 0.25f * _1992;
                        float _2117 = _1031 ? ((_1992 == 0.0f) ? 0.0f : _2113) : _1794;
                        precise float _2119 = (-0.0f) - _1839.x;
                        precise float _2121 = (-0.0f) - (_1031 ? (((_1841 == 0.0f) || (_1199 == 0.0f)) ? 0.0f : _2107) : _1825);
                        float _2126 = min(_1989, 9.9999997473787516355514526367188e-05f);
                        float _2135 = _1031 ? (((_1990 & 2147483647u) > 2139095040u) ? min(_2126, 1.0f) : max(_2126, min(max(_1989, 9.9999997473787516355514526367188e-05f), 1.0f))) : _1741;
                        precise float _2137 = _1980 * _2060;
                        bool _2138 = _1980 == 0.0f;
                        float _2142 = asfloat(_1021);
                        precise float _2144 = (-0.0f) - _1206;
                        float _2146 = _1031 ? mad(_2144, _1839.z, _1031 ? mad(_1222, _2119, _2121) : _1825) : _1825;
                        uint _2147 = _1031 ? asuint(_2027) : asuint(_2117);
                        uint _2149 = _1031 ? asuint(_2031) : asuint(_2060);
                        float4 _2167 = heap_tex1d(min(tbl_19, NULL_SLOT)).SampleLevel(_51, _1031 ? exp2(_2117) : _1540, 0.0f);
                        precise float _2177 = 1.0f - _2135;
                        float _2178 = _1031 ? _2177 : _1540;
                        uint _2181 = _1031 ? asuint(_2029) : asuint(_2135);
                        uint _2182 = _1031 ? asuint(_2049) : 0u;
                        uint _2183 = _1031 ? asuint(_2051) : 0u;
                        precise float _2184 = _2178 * _2178;
                        float _2185 = _1031 ? _2184 : _1595;
                        precise float _2186 = 0.980000019073486328125f * _2178;
                        float _2190 = _1031 ? ((_2178 == 0.0f) ? 0.0f : _2186) : _1540;
                        uint _2191 = asuint(_2190);
                        precise float _2193 = mad(_1989, _2071, _1031 ? mad(_1971, _1031 ? ((_2056 || (_1227 == 0.0f)) ? 0.0f : _2062) : _1595, _1031 ? ((_2138 || (_2060 == 0.0f)) ? 0.0f : _2137) : _2142) : _2142) * 2.0f;
                        uint _2195 = _1031 ? asuint(_2053) : 0u;
                        precise float _2197 = _2185 * _2185;
                        float _2198 = _1031 ? _2197 : _1595;
                        uint _2199 = asuint(_2198);
                        precise float _2200 = (-0.0f) - _2198;
                        float _2202 = _1031 ? mad(_2200, _2190, 0.980000019073486328125f) : _2142;
                        bool _2203 = int(4294967295u) < int(_1814);
                        bool _2204 = _2203 ? _1022 : true;
                        bool _2205 = _2204 || _476;
                        bool _2206 = !_2205;
                        bool _2207 = WaveActiveAnyTrue(_2206);
                        bool _2208 = !_2207;
                        bool _2209 = !_2208;
                        bool _2210 = _2203 && _1030;
                        bool _2211 = _2210 && _2206;
                        uint _2212 = _2211 ? 0u : _1578;
                        uint _2214 = _2211 ? _2183 : 0u;
                        bool _2219 = ((_2034 & 8u) == 0u) && _1030;
                        uint _2451;
                        uint _2452;
                        uint _2453;
                        uint _2454;
                        uint _2455;
                        uint _2456;
                        uint _2457;
                        uint _2458;
                        uint _2459;
                        uint _2460;
                        uint _2461;
                        uint _2462;
                        uint _2463;
                        uint _2464;
                        uint _2465;
                        uint _2466;
                        uint _2467;
                        if (_2203 && _2219)
                        {
                            _2451 = _2147;
                            _2452 = _2181;
                            _2453 = _2149;
                            _2454 = _2211 ? _2147 : _2199;
                            _2455 = _2211 ? _2181 : _2191;
                            _2456 = _2211 ? _2149 : _2072;
                            _2457 = _2212;
                            _2458 = _1814;
                            _2459 = _2214;
                            _2460 = _2211 ? _2182 : 0u;
                            _2461 = _2182;
                            _2462 = _2183;
                            _2463 = 0u;
                            _2464 = _2195;
                            _2465 = 0u;
                            _2466 = 0u;
                            _2467 = _2211 ? _2195 : 0u;
                        }
                        else
                        {
                            uint _2222 = _2211 ? 0u : _2183;
                            uint _2223 = _2211 ? 0u : _2182;
                            uint _2224 = _2211 ? 0u : _2149;
                            uint _2225 = _2211 ? 0u : _2181;
                            uint _2226 = _2211 ? 0u : _2147;
                            uint _2227 = _2211 ? 0u : _2072;
                            uint _2228 = _2211 ? 0u : _2191;
                            uint _2229 = _2211 ? 0u : _2199;
                            uint _2267;
                            if (_2209)
                            {
                                uint _2231 = (_1814 * 64u) + 24u;
                                uint _2240 = tbl_20;
                                bool _2242 = (_2240 >> 31u) != 0u;
                                uint _2253 = _2242 ? (_2240 << 4u) : ld_15;
                                uint _2254 = _2231 + _2253;
                                _2267 = _2211 ? heap_bab(min((_2242 ? HEAP_VIEW_SLOT : _2240), NULL_SLOT)).Load(min(((_2254 < _2253) ? _2231 : _2254), 2147483584u)) : 0u;
                            }
                            else
                            {
                                _2267 = _2214;
                            }
                            bool _2268 = 0u != _2267;
                            bool _2271 = !((_2268 ? _2204 : true) || _2205);
                            bool _2272 = WaveActiveAnyTrue(_2271);
                            uint _2414;
                            uint _2415;
                            uint _2416;
                            uint _2417;
                            uint _2418;
                            uint _2419;
                            uint _2420;
                            uint _2421;
                            uint _2422;
                            uint _2423;
                            uint _2424;
                            uint _2425;
                            uint _2426;
                            if (!((!_2272) || _2208))
                            {
                                bool _2277 = (_2268 && _2210) && _2271;
                                uint _2278 = _1814 * 64u;
                                uint _2287 = tbl_20;
                                bool _2289 = (_2287 >> 31u) != 0u;
                                uint _2300 = _2289 ? (_2287 << 4u) : ld_15;
                                uint _2301 = _2278 + _2300;
                                uint _2304 = min((_2289 ? HEAP_VIEW_SLOT : _2287), NULL_SLOT);
                                uint _2308 = min(((_2301 < _2300) ? _2278 : _2301), 2147483584u) >> 2u;
                                float3 _2318 = asfloat(uint3(heap_bab(_2304).Load((_2308) << 2u), heap_bab(_2304).Load((_2308 + 1u) << 2u), heap_bab(_2304).Load((_2308 + 2u) << 2u)));
                                uint _2328 = _2278 + 12u;
                                uint _2329 = _2328 + _2300;
                                uint _2333 = min(((_2329 < _2300) ? _2328 : _2329), 2147483584u) >> 2u;
                                float3 _2343 = asfloat(uint3(heap_bab(_2304).Load((_2333) << 2u), heap_bab(_2304).Load((_2333 + 1u) << 2u), heap_bab(_2304).Load((_2333 + 2u) << 2u)));
                                uint _2353 = _2278 + 28u;
                                uint _2354 = _2353 + _2300;
                                uint _2364 = _2278 + 32u;
                                uint _2365 = _2364 + _2300;
                                uint _2369 = min(((_2365 < _2300) ? _2364 : _2365), 2147483584u) >> 2u;
                                float3 _2379 = asfloat(uint3(heap_bab(_2304).Load((_2369) << 2u), heap_bab(_2304).Load((_2369 + 1u) << 2u), heap_bab(_2304).Load((_2369 + 2u) << 2u)));
                                uint _2389 = _2278 + 44u;
                                uint _2390 = _2389 + _2300;
                                uint _2394 = min(((_2390 < _2300) ? _2389 : _2390), 2147483584u) >> 2u;
                                float3 _2404 = asfloat(uint3(heap_bab(_2304).Load((_2394) << 2u), heap_bab(_2304).Load((_2394 + 1u) << 2u), heap_bab(_2304).Load((_2394 + 2u) << 2u)));
                                _2414 = _2277 ? asuint(_2318.x) : _2229;
                                _2415 = _2277 ? asuint(_2318.y) : _2228;
                                _2416 = _2277 ? asuint(_2318.z) : _2227;
                                _2417 = _2277 ? asuint(_2343.x) : 0u;
                                _2418 = _2277 ? asuint(_2343.y) : 0u;
                                _2419 = _2277 ? asuint(_2343.z) : 0u;
                                _2420 = _2277 ? heap_bab(_2304).Load(min(((_2354 < _2300) ? _2353 : _2354), 2147483584u)) : _2212;
                                _2421 = _2277 ? asuint(_2379.x) : _2226;
                                _2422 = _2277 ? asuint(_2379.y) : _2225;
                                _2423 = _2277 ? asuint(_2379.z) : _2224;
                                _2424 = _2277 ? asuint(_2404.x) : _2223;
                                _2425 = _2277 ? asuint(_2404.y) : _2222;
                                _2426 = _2277 ? asuint(_2404.z) : 0u;
                            }
                            else
                            {
                                _2414 = _2229;
                                _2415 = _2228;
                                _2416 = _2227;
                                _2417 = 0u;
                                _2418 = 0u;
                                _2419 = 0u;
                                _2420 = _2212;
                                _2421 = _2226;
                                _2422 = _2225;
                                _2423 = _2224;
                                _2424 = _2223;
                                _2425 = _2222;
                                _2426 = 0u;
                            }
                            bool _2427 = _2268 && _2210;
                            bool _2428 = _2427 && _2271;
                            uint _2432 = _2428 ? (1u & (_2428 ? (_2267 >> 1u) : _1814)) : _1814;
                            bool _2434 = (1u == _2432) && _2427;
                            _2451 = _2428 ? (_2434 ? _2421 : _2414) : _2421;
                            _2452 = _2428 ? (_2434 ? _2422 : _2415) : _2422;
                            _2453 = _2428 ? (_2434 ? _2423 : _2416) : _2423;
                            _2454 = _2414;
                            _2455 = _2415;
                            _2456 = _2416;
                            _2457 = _2428 ? (_2434 ? _2420 : 0u) : _2420;
                            _2458 = _2432;
                            _2459 = _2211 ? _2418 : _2267;
                            _2460 = _2211 ? _2417 : 0u;
                            _2461 = _2428 ? (_2434 ? _2424 : _2417) : _2424;
                            _2462 = _2428 ? (_2434 ? _2425 : _2418) : _2425;
                            _2463 = _2426;
                            _2464 = _2428 ? (_2434 ? _2426 : _2419) : (_2211 ? 0u : _2195);
                            _2465 = _2417;
                            _2466 = _2418;
                            _2467 = _2419;
                        }
                        uint _2468 = _2034 & 40u;
                        bool _2470 = _2468 != 40u;
                        uint _2519;
                        uint _2520;
                        uint _2521;
                        uint _2522;
                        uint _2523;
                        uint _2524;
                        if (_2470)
                        {
                            _2519 = _2454;
                            _2520 = _2455;
                            _2521 = _2456;
                            _2522 = _2459;
                            _2523 = _2460;
                            _2524 = _2467;
                        }
                        else
                        {
                            float _2471 = asfloat(_2454);
                            precise float _2472 = _2027 * _2471;
                            float _2479 = asfloat(_2455);
                            precise float _2480 = _2029 * _2479;
                            float _2487 = asfloat(_2456);
                            precise float _2488 = _2031 * _2487;
                            float _2495 = asfloat(_2460);
                            precise float _2496 = _2049 * _2495;
                            float _2503 = asfloat(_2459);
                            precise float _2504 = _2051 * _2503;
                            float _2511 = asfloat(_2467);
                            precise float _2512 = _2053 * _2511;
                            _2519 = asuint(_2211 ? (((_2027 == 0.0f) || (_2471 == 0.0f)) ? 0.0f : _2472) : _2471);
                            _2520 = asuint(_2211 ? (((_2029 == 0.0f) || (_2479 == 0.0f)) ? 0.0f : _2480) : _2479);
                            _2521 = asuint(_2211 ? (((_2031 == 0.0f) || (_2487 == 0.0f)) ? 0.0f : _2488) : _2487);
                            _2522 = asuint(_2211 ? (((_2051 == 0.0f) || (_2503 == 0.0f)) ? 0.0f : _2504) : _2503);
                            _2523 = asuint(_2211 ? (((_2049 == 0.0f) || (_2495 == 0.0f)) ? 0.0f : _2496) : _2495);
                            _2524 = asuint(_2211 ? (((_2053 == 0.0f) || (_2511 == 0.0f)) ? 0.0f : _2512) : _2511);
                        }
                        bool _2526 = (_2034 & 16u) == 0u;
                        bool _2527 = _2526 && _2210;
                        uint _2633;
                        uint _2634;
                        uint _2635;
                        uint _2636;
                        uint _2637;
                        uint _2638;
                        uint _2639;
                        uint _2640;
                        uint _2641;
                        uint _2642;
                        uint _2643;
                        uint _2644;
                        if (_2527)
                        {
                            _2633 = _2519;
                            _2634 = _2520;
                            _2635 = _2521;
                            _2636 = _2458;
                            _2637 = _2522;
                            _2638 = _2523;
                            _2639 = _2463;
                            _2640 = _2465;
                            _2641 = _2466;
                            _2642 = _2524;
                            _2643 = 0u;
                            _2644 = 0u;
                        }
                        else
                        {
                            uint _2573;
                            uint _2574;
                            uint _2575;
                            uint _2576;
                            uint _2577;
                            uint _2578;
                            uint _2579;
                            if (_2209)
                            {
                                uint _2531 = min((_2006 + 1792u), 2147483584u) >> 2u;
                                float4 _2544 = asfloat(uint4(ld_1, ld_2, ld_3, ld_4));
                                uint _2556 = min((_2006 + 1808u), 2147483584u) >> 2u;
                                float3 _2566 = asfloat(uint3(ld_5, ld_6, ld_7));
                                _2573 = asuint(_2544.x);
                                _2574 = asuint(_2544.y);
                                _2575 = asuint(_2544.z);
                                _2576 = asuint(_2544.w);
                                _2577 = asuint(_2566.x);
                                _2578 = asuint(_2566.y);
                                _2579 = asuint(_2566.z);
                            }
                            else
                            {
                                _2573 = 0u;
                                _2574 = 0u;
                                _2575 = 0u;
                                _2576 = 0u;
                                _2577 = 0u;
                                _2578 = 0u;
                                _2579 = 0u;
                            }
                            float _2581 = asfloat(_2519);
                            precise float _2582 = asfloat(_2573) - _2581;
                            float _2584 = _2211 ? _2582 : asfloat(_2458);
                            float _2587 = asfloat(_2520);
                            precise float _2588 = asfloat(_2574) - _2587;
                            float _2590 = _2211 ? _2588 : asfloat(_2463);
                            float _2593 = asfloat(_2521);
                            precise float _2594 = asfloat(_2575) - _2593;
                            float _2596 = _2211 ? _2594 : asfloat(_2465);
                            float _2599 = asfloat(_2523);
                            precise float _2600 = asfloat(_2577) - _2599;
                            float _2602 = _2211 ? _2600 : asfloat(_2466);
                            float _2605 = asfloat(_2522);
                            precise float _2606 = asfloat(_2578) - _2605;
                            float _2607 = _2211 ? _2606 : 0.0f;
                            float _2610 = asfloat(_2524);
                            precise float _2611 = asfloat(_2579) - _2610;
                            float _2612 = _2211 ? _2611 : 0.0f;
                            float _2614 = asfloat(_2576);
                            _2633 = asuint(_2211 ? mad(_2614, _2584, _2581) : _2581);
                            _2634 = asuint(_2211 ? mad(_2614, _2590, _2587) : _2587);
                            _2635 = asuint(_2211 ? mad(_2614, _2596, _2593) : _2593);
                            _2636 = asuint(_2584);
                            _2637 = asuint(_2211 ? mad(_2614, _2607, _2605) : _2605);
                            _2638 = asuint(_2211 ? mad(_2614, _2602, _2599) : _2599);
                            _2639 = asuint(_2590);
                            _2640 = asuint(_2596);
                            _2641 = asuint(_2602);
                            _2642 = asuint(_2211 ? mad(_2614, _2612, _2610) : _2610);
                            _2643 = asuint(_2607);
                            _2644 = asuint(_2612);
                        }
                        float _2645 = asfloat(_2638);
                        float _2654 = _2211 ? ((((_2638 | _2633) & 2147483647u) == 0u) ? asfloat(_2638 & _2633) : max(_2645, asfloat(_2633))) : _2645;
                        float _2656 = asfloat(_2637);
                        float _2657 = asfloat(_2634);
                        float _2665 = _2211 ? ((((_2637 | _2634) & 2147483647u) == 0u) ? asfloat(_2637 & _2634) : max(_2656, _2657)) : _2656;
                        float _2667 = asfloat(_2642);
                        float _2677 = _2211 ? ((((_2642 | _2635) & 2147483647u) == 0u) ? asfloat(_2642 & _2635) : max(_2667, asfloat(_2635))) : asfloat(_2636);
                        uint _2728;
                        uint _2729;
                        uint _2730;
                        uint _2731;
                        uint _2732;
                        uint _2733;
                        if ((_2468 == 40u) ? false : _2210)
                        {
                            _2728 = _2451;
                            _2729 = _2452;
                            _2730 = _2453;
                            _2731 = _2461;
                            _2732 = _2462;
                            _2733 = _2464;
                        }
                        else
                        {
                            float _2680 = asfloat(_2451);
                            precise float _2681 = _2027 * _2680;
                            float _2688 = asfloat(_2452);
                            precise float _2689 = _2029 * _2688;
                            float _2696 = asfloat(_2453);
                            precise float _2697 = _2031 * _2696;
                            float _2704 = asfloat(_2461);
                            precise float _2705 = _2049 * _2704;
                            float _2712 = asfloat(_2462);
                            precise float _2713 = _2051 * _2712;
                            float _2720 = asfloat(_2464);
                            precise float _2721 = _2053 * _2720;
                            _2728 = asuint(_2211 ? (((_2027 == 0.0f) || (_2680 == 0.0f)) ? 0.0f : _2681) : _2680);
                            _2729 = asuint(_2211 ? (((_2029 == 0.0f) || (_2688 == 0.0f)) ? 0.0f : _2689) : _2688);
                            _2730 = asuint(_2211 ? (((_2031 == 0.0f) || (_2696 == 0.0f)) ? 0.0f : _2697) : _2696);
                            _2731 = asuint(_2211 ? (((_2049 == 0.0f) || (_2704 == 0.0f)) ? 0.0f : _2705) : _2704);
                            _2732 = asuint(_2211 ? (((_2051 == 0.0f) || (_2712 == 0.0f)) ? 0.0f : _2713) : _2712);
                            _2733 = asuint(_2211 ? (((_2053 == 0.0f) || (_2720 == 0.0f)) ? 0.0f : _2721) : _2720);
                        }
                        uint _2838;
                        uint _2839;
                        uint _2840;
                        uint _2841;
                        uint _2842;
                        uint _2843;
                        uint _2844;
                        uint _2845;
                        uint _2846;
                        uint _2847;
                        uint _2848;
                        uint _2849;
                        if (_2527)
                        {
                            _2838 = _2728;
                            _2839 = _2729;
                            _2840 = _2730;
                            _2841 = _2731;
                            _2842 = _2732;
                            _2843 = _2639;
                            _2844 = _2733;
                            _2845 = _2640;
                            _2846 = _2641;
                            _2847 = _2642;
                            _2848 = _2643;
                            _2849 = _2644;
                        }
                        else
                        {
                            uint _2777;
                            uint _2778;
                            uint _2779;
                            uint _2780;
                            uint _2781;
                            uint _2782;
                            uint _2783;
                            if (_2209)
                            {
                                uint _2736 = min((_2006 + 1792u), 2147483584u) >> 2u;
                                float4 _2749 = asfloat(uint4(ld_1, ld_2, ld_3, ld_4));
                                uint _2760 = min((_2006 + 1808u), 2147483584u) >> 2u;
                                float3 _2770 = asfloat(uint3(ld_5, ld_6, ld_7));
                                _2777 = asuint(_2749.x);
                                _2778 = asuint(_2749.y);
                                _2779 = asuint(_2749.z);
                                _2780 = asuint(_2749.w);
                                _2781 = asuint(_2770.x);
                                _2782 = asuint(_2770.y);
                                _2783 = asuint(_2770.z);
                            }
                            else
                            {
                                _2777 = 0u;
                                _2778 = 0u;
                                _2779 = 0u;
                                _2780 = 0u;
                                _2781 = 0u;
                                _2782 = 0u;
                                _2783 = 0u;
                            }
                            float _2785 = asfloat(_2728);
                            precise float _2786 = asfloat(_2777) - _2785;
                            float _2788 = _2211 ? _2786 : asfloat(_2639);
                            float _2791 = asfloat(_2729);
                            precise float _2792 = asfloat(_2778) - _2791;
                            float _2794 = _2211 ? _2792 : asfloat(_2640);
                            float _2797 = asfloat(_2730);
                            precise float _2798 = asfloat(_2779) - _2797;
                            float _2800 = _2211 ? _2798 : asfloat(_2641);
                            float _2803 = asfloat(_2731);
                            precise float _2804 = asfloat(_2781) - _2803;
                            float _2805 = _2211 ? _2804 : _2667;
                            float _2808 = asfloat(_2732);
                            precise float _2809 = asfloat(_2782) - _2808;
                            float _2811 = _2211 ? _2809 : asfloat(_2643);
                            float _2814 = asfloat(_2733);
                            precise float _2815 = asfloat(_2783) - _2814;
                            float _2817 = _2211 ? _2815 : asfloat(_2644);
                            float _2819 = asfloat(_2780);
                            _2838 = asuint(_2211 ? mad(_2819, _2788, _2785) : _2785);
                            _2839 = asuint(_2211 ? mad(_2819, _2794, _2791) : _2791);
                            _2840 = asuint(_2211 ? mad(_2819, _2800, _2797) : _2797);
                            _2841 = asuint(_2211 ? mad(_2819, _2805, _2803) : _2803);
                            _2842 = asuint(_2211 ? mad(_2819, _2811, _2808) : _2808);
                            _2843 = asuint(_2788);
                            _2844 = asuint(_2211 ? mad(_2819, _2817, _2814) : _2814);
                            _2845 = asuint(_2794);
                            _2846 = asuint(_2800);
                            _2847 = asuint(_2805);
                            _2848 = asuint(_2811);
                            _2849 = asuint(_2817);
                        }
                        float _2850 = asfloat(_2841);
                        float _2851 = asfloat(_2838);
                        float _2860 = _2211 ? ((((_2841 | _2838) & 2147483647u) == 0u) ? asfloat(_2841 & _2838) : max(_2850, _2851)) : asfloat(_2843);
                        float _2862 = asfloat(_2842);
                        float _2863 = asfloat(_2839);
                        uint _2872 = asuint(_2211 ? ((((_2842 | _2839) & 2147483647u) == 0u) ? asfloat(_2842 & _2839) : max(_2862, _2863)) : _2862);
                        float _2873 = asfloat(_2844);
                        uint _2883 = asuint(_2211 ? ((((_2844 | _2840) & 2147483647u) == 0u) ? asfloat(_2844 & _2840) : max(_2873, asfloat(_2840))) : _2850);
                        uint _2904;
                        uint _2905;
                        uint _2906;
                        if (_2209)
                        {
                            uint _2887 = min((_2006 + 1872u), 2147483584u) >> 2u;
                            float3 _2897 = asfloat(uint3(ld_10, ld_11, ld_12));
                            _2904 = asuint(_2897.x);
                            _2905 = asuint(_2897.y);
                            _2906 = asuint(_2897.z);
                        }
                        else
                        {
                            _2904 = 0u;
                            _2905 = 0u;
                            _2906 = 0u;
                        }
                        uint _2907 = _2211 ? _2906 : _2849;
                        uint _2908 = _2211 ? _2905 : _2846;
                        uint _2909 = _2211 ? _2904 : 0u;
                        bool _2912 = !((_2203 || _1022) || _476);
                        bool _2913 = WaveActiveAnyTrue(_2912);
                        bool _2915 = !(!_2913);
                        uint _3547;
                        uint _3548;
                        uint _3549;
                        uint _3550;
                        uint _3551;
                        uint _3552;
                        uint _3553;
                        uint _3554;
                        uint _3555;
                        uint _3556;
                        uint _3557;
                        uint _3558;
                        uint _3559;
                        uint _3560;
                        uint _3561;
                        uint _3562;
                        uint _3563;
                        uint _3564;
                        uint _3565;
                        uint _3566;
                        if (_2203 ? false : _2219)
                        {
                            _3547 = _2838;
                            _3548 = _2839;
                            _3549 = _2840;
                            _3550 = _2633;
                            _3551 = _2634;
                            _3552 = _2635;
                            _3553 = _2457;
                            _3554 = asuint(_2677);
                            _3555 = asuint(_2665);
                            _3556 = asuint(_2654);
                            _3557 = _2883;
                            _3558 = _2872;
                            _3559 = asuint(_2860);
                            _3560 = _2844;
                            _3561 = _2845;
                            _3562 = _2908;
                            _3563 = _2847;
                            _3564 = _2848;
                            _3565 = _2907;
                            _3566 = _2909;
                        }
                        else
                        {
                            bool _2917 = _2203 ? false : _1030;
                            bool _2918 = _2917 && _2912;
                            uint _2919 = _2918 ? 1u : _2840;
                            uint _2920 = _2918 ? 2u : _2633;
                            uint _2976;
                            uint _2977;
                            uint _2978;
                            if (_2915)
                            {
                                uint _2921 = 68u + _755;
                                uint _2931 = 72u + _755;
                                uint _2949 = tbl_21;
                                bool _2951 = (_2949 >> 31u) != 0u;
                                uint _2965 = _2951 ? (_2949 << 4u) : ld_16;
                                uint _2966 = 1520u + _2965;
                                _2976 = heap_bab(_744).Load(min(((_2921 < _755) ? 68u : _2921), 2147483584u));
                                _2977 = heap_bab(_744).Load(min(((_2931 < _755) ? 72u : _2931), 2147483584u));
                                _2978 = heap_bab(min((_2951 ? HEAP_VIEW_SLOT : _2949), NULL_SLOT)).Load(min(((_2966 < _2965) ? 1520u : _2966), 2147483584u));
                            }
                            else
                            {
                                _2976 = 0u;
                                _2977 = 0u;
                                _2978 = 0u;
                            }
                            float _2979 = asfloat(_2976);
                            precise float _2980 = _2979 * _228;
                            float _2984 = _2918 ? (((_2979 == 0.0f) || _1545) ? 0.0f : _2980) : _2851;
                            uint _2985 = asuint(_2984);
                            float _2986 = asfloat(_2977);
                            precise float _2987 = _2986 * _232;
                            float _2991 = _2918 ? (((_2986 == 0.0f) || _1553) ? 0.0f : _2987) : _2863;
                            uint _2992 = asuint(_2991);
                            uint _2998 = _2918 ? (63u & (_2918 ? uint(int(_2984)) : _2985)) : _2985;
                            uint _3000 = _2918 ? (63u & (_2918 ? uint(int(_2991)) : _2992)) : _2992;
                            uint _3027;
                            uint _3028;
                            uint _3029;
                            uint _3030;
                            if (_2915)
                            {
                                uint _3014 = min((_141 + 144u), 2147483584u) >> 2u;
                                float4 _3022 = asfloat(uint4(_1713, _1713, heap_bab(_142).Load((_3014 + 2u) << 2u), heap_bab(_142).Load((_3014 + 3u) << 2u)));
                                _3027 = _2918 ? asuint(heap_tex2darray(_1113).Load(int4(uint3(_2998, _3000, _2920), 0u)).x) : _2633;
                                _3028 = _2918 ? asuint(heap_tex2darray(_1113).Load(int4(uint3(_2998, _3000, _2919), 0u)).x) : _2985;
                                _3029 = asuint(_3022.z);
                                _3030 = asuint(_3022.w);
                            }
                            else
                            {
                                _3027 = _2920;
                                _3028 = _2998;
                                _3029 = 0u;
                                _3030 = 0u;
                            }
                            precise float _3031 = _1199 * _1199;
                            float _3032 = asfloat(_3000);
                            float _3037 = _2918 ? float((_2978 & 63u) & 255u) : _2657;
                            uint _3109;
                            uint _3110;
                            uint _3111;
                            uint _3112;
                            uint _3113;
                            uint _3114;
                            uint _3115;
                            uint _3116;
                            if (_2915)
                            {
                                uint _3053 = tbl_22;
                                bool _3055 = (_3053 >> 31u) != 0u;
                                uint _3058 = _3055 ? (_3053 << 4u) : 0u;
                                uint _3059 = min((_3055 ? HEAP_VIEW_SLOT : _3053), NULL_SLOT);
                                uint _3063 = min(_3058, 2147483584u) >> 2u;
                                float4 _3076 = asfloat(uint4(heap_bab(_3059).Load((_3063) << 2u), heap_bab(_3059).Load((_3063 + 1u) << 2u), heap_bab(_3059).Load((_3063 + 2u) << 2u), heap_bab(_3059).Load((_3063 + 3u) << 2u)));
                                uint _3087 = min((_3058 + 16u), 2147483584u) >> 2u;
                                float4 _3100 = asfloat(uint4(heap_bab(_3059).Load((_3087) << 2u), heap_bab(_3059).Load((_3087 + 1u) << 2u), heap_bab(_3059).Load((_3087 + 2u) << 2u), heap_bab(_3059).Load((_3087 + 3u) << 2u)));
                                _3109 = asuint(_3076.x);
                                _3110 = asuint(_3076.y);
                                _3111 = asuint(_3076.z);
                                _3112 = asuint(_3076.w);
                                _3113 = asuint(_3100.x);
                                _3114 = asuint(_3100.y);
                                _3115 = asuint(_3100.z);
                                _3116 = asuint(_3100.w);
                            }
                            else
                            {
                                _3109 = 0u;
                                _3110 = 0u;
                                _3111 = 0u;
                                _3112 = 0u;
                                _3113 = 0u;
                                _3114 = 0u;
                                _3115 = 0u;
                                _3116 = 0u;
                            }
                            float _3117 = asfloat(_3030);
                            precise float _3118 = 1.0f / _3117;
                            precise float _3119 = _3118 * 4.0f;
                            uint _3123 = asuint(_2918 ? _3119 : asfloat(_2919));
                            precise float _3124 = (_2918 ? sqrt(_2918 ? mad(_1206, _1206, _2918 ? mad(_1222, _1222, _2918 ? _3031 : _3032) : _3032) : _3032) : _3032) - _3117;
                            float _3125 = _2918 ? _3124 : _3032;
                            uint _3127 = _2918 ? (2147483647u & _3123) : _2635;
                            uint _3129 = (_3123 >> 23u) & 255u;
                            bool _3133 = _3129 == 255u;
                            bool _3134 = (_3123 & 8388607u) == 0u;
                            uint _3140 = _3133 ? 9u : ((_3129 == 0u) ? (_3134 ? 6u : 7u) : 8u);
                            float _3157 = asfloat(_3116);
                            precise float _3158 = 1.0f / _3157;
                            float _3160 = _2918 ? _3158 : asfloat(_3127);
                            uint _3161 = asuint(_3160);
                            precise float _3162 = _3157 * 0.5f;
                            float _3165 = asfloat(_2907);
                            float _3167 = asfloat(_2918 ? (((((516u >> (((!_3134) && _3133) ? uint((_3123 & 4194304u) != 0u) : (((_3123 >> 31u) != 0u) ? (11u - _3140) : _3140))) & 1u) != 0u) && _2917) ? _3127 : _3123) : _3123);
                            precise float _3168 = _3167 * _3125;
                            float _3174 = _2918 ? clamp(((_3167 == 0.0f) || (_3125 == 0.0f)) ? 0.0f : _3168, 0.0f, 1.0f) : _3032;
                            float _3175 = asfloat(_3115);
                            precise float _3176 = _3175 * 0.5f;
                            float _3179 = asfloat(_2909);
                            precise float _3181 = 1.0f / _3175;
                            float _3183 = _2918 ? _3181 : asfloat(_2457);
                            uint _3184 = asuint(_3183);
                            float _3185 = asfloat(_3029);
                            precise float _3186 = _3185 * _3174;
                            float _3191 = _2918 ? (((_3185 == 0.0f) || (_3174 == 0.0f)) ? 0.0f : _3186) : _3032;
                            precise float _3192 = 1.0f / (_2918 ? ((_3175 == 0.0f) ? 0.0f : _3176) : _3179);
                            float _3193 = _2918 ? _3192 : _3179;
                            precise float _3195 = 1.0f / (_2918 ? ((_3157 == 0.0f) ? 0.0f : _3162) : _3165);
                            float _3196 = _2918 ? _3195 : _3165;
                            float _3198 = asfloat(_3027);
                            float _3201 = asfloat(_3028);
                            precise float _3205 = 1.0f / asfloat(_3112);
                            float _3206 = _2918 ? _3205 : _2657;
                            uint _3207 = asuint(_3206);
                            float _3208 = frac(_2918 ? mad(0.61803400516510009765625f, _3037, _3198) : _3198);
                            float _3212 = frac(_2918 ? mad(0.61803400516510009765625f, _3037, _3201) : _3201);
                            precise float _3217 = 1.0f / asfloat(_3111);
                            float _3218 = _2918 ? _3217 : _3198;
                            uint _3219 = asuint(_3218);
                            float _3225 = _2918 ? mad(_3191, _2918 ? mad(_2918 ? ((_3208 >= 1.0f) ? 0.999999940395355224609375f : _3208) : _3167, 2.0f, -1.0f) : _3167, _1701) : _2860;
                            float _3227 = asfloat(_2848);
                            float _3228 = _2918 ? mad(_3191, _2918 ? mad(_2918 ? ((_3212 >= 1.0f) ? 0.999999940395355224609375f : _3212) : _3201, 2.0f, -1.0f) : _3201, _1697) : _3227;
                            precise float _3230 = _3225 - asfloat(_3110);
                            float _3231 = _2918 ? _3230 : _3032;
                            uint _3232 = asuint(_3231);
                            precise float _3234 = _3228 - asfloat(_3109);
                            float _3235 = _2918 ? _3234 : _3201;
                            uint _3236 = asuint(_3235);
                            float _3237 = asfloat(_3114);
                            precise float _3238 = _3225 - _3237;
                            float _3239 = _2918 ? _3238 : _3167;
                            uint _3240 = asuint(_3239);
                            float _3241 = asfloat(_3113);
                            precise float _3242 = _3228 - _3241;
                            float _3243 = _2918 ? _3242 : _2677;
                            uint _3244 = asuint(_3243);
                            precise float _3245 = (-0.0f) - _3231;
                            float _3247 = _2918 ? mad(_3245, _3206, 1.0f) : _2665;
                            uint _3248 = asuint(_3247);
                            precise float _3249 = _3235 * _3218;
                            float _3254 = _2918 ? (((_3235 == 0.0f) || (_3218 == 0.0f)) ? 0.0f : _3249) : _2654;
                            uint _3255 = asuint(_3254);
                            precise float _3256 = (-0.0f) - _3239;
                            float _3259 = _2918 ? mad(_3256, _3160, 1.0f) : asfloat(_2845);
                            uint _3260 = asuint(_3259);
                            precise float _3261 = _3243 * _3183;
                            float _3266 = _2918 ? (((_3243 == 0.0f) || (_3183 == 0.0f)) ? 0.0f : _3261) : _2873;
                            uint _3267 = asuint(_3266);
                            uint _3299;
                            uint _3300;
                            uint _3301;
                            uint _3302;
                            if (_2915)
                            {
                                float4 _3285 = heap_tex2d(min(tbl_23, NULL_SLOT)).SampleLevel(_51, float2(_3254, _3247), 0.0f);
                                _3299 = _2918 ? asuint(_3285.x) : _3236;
                                _3300 = _2918 ? asuint(_3285.y) : _3232;
                                _3301 = _2918 ? asuint(_3285.z) : _3240;
                                _3302 = _2918 ? asuint(_3285.w) : _3219;
                            }
                            else
                            {
                                _3299 = _3236;
                                _3300 = _3232;
                                _3301 = _3240;
                                _3302 = _3219;
                            }
                            uint _3389;
                            uint _3390;
                            uint _3391;
                            uint _3392;
                            uint _3393;
                            uint _3394;
                            uint _3395;
                            uint _3396;
                            uint _3397;
                            uint _3398;
                            uint _3399;
                            uint _3400;
                            if (_2915)
                            {
                                float4 _3319 = heap_tex2d(min(tbl_24, NULL_SLOT)).SampleLevel(_51, float2(_3266, _3259), 0.0f);
                                float4 _3347 = heap_tex2d(min(tbl_25, NULL_SLOT)).SampleLevel(_51, float2(_3254, _3247), 0.0f);
                                float4 _3375 = heap_tex2d(min(tbl_26, NULL_SLOT)).SampleLevel(_51, float2(_3266, _3259), 0.0f);
                                _3389 = _2918 ? asuint(_3319.x) : _3207;
                                _3390 = _2918 ? asuint(_3319.y) : _3161;
                                _3391 = _2918 ? asuint(_3319.z) : _3184;
                                _3392 = _2918 ? asuint(_3319.w) : _3244;
                                _3393 = _2918 ? asuint(_3347.x) : _3248;
                                _3394 = _2918 ? asuint(_3347.y) : _3255;
                                _3395 = _2918 ? asuint(_3347.z) : _2883;
                                _3396 = _2918 ? asuint(_3347.w) : _2872;
                                _3397 = _2918 ? asuint(_3375.x) : _3267;
                                _3398 = _2918 ? asuint(_3375.y) : _3260;
                                _3399 = _2918 ? asuint(_3375.z) : _2908;
                                _3400 = _2918 ? asuint(_3375.w) : _2847;
                            }
                            else
                            {
                                _3389 = _3207;
                                _3390 = _3161;
                                _3391 = _3184;
                                _3392 = _3244;
                                _3393 = _3248;
                                _3394 = _3255;
                                _3395 = _2883;
                                _3396 = _2872;
                                _3397 = _3267;
                                _3398 = _3260;
                                _3399 = _2908;
                                _3400 = _2847;
                            }
                            precise float _3401 = (_2918 ? mad(_3157, -0.5f, _3225) : _2860) - _3237;
                            precise float _3403 = (_2918 ? mad(_3175, -0.5f, _3228) : _3227) - _3241;
                            float _3405 = abs(_2918 ? _3401 : _2860);
                            precise float _3406 = _3405 * _3196;
                            float _3412 = _2918 ? clamp(((_3405 == 0.0f) || (_3196 == 0.0f)) ? 0.0f : _3406, 0.0f, 1.0f) : _2860;
                            uint _3413 = asuint(_3412);
                            float _3414 = abs(_2918 ? _3403 : _3227);
                            precise float _3415 = _3414 * _3193;
                            float _3421 = _2918 ? clamp(((_3414 == 0.0f) || (_3193 == 0.0f)) ? 0.0f : _3415, 0.0f, 1.0f) : _3227;
                            uint _3422 = asuint(_3421);
                            precise float _3431 = (-0.800000011920928955078125f) + (_2918 ? ((((_3422 | _3413) & 2147483647u) == 0u) ? asfloat(_3422 & _3413) : max(_3421, _3412)) : _2860);
                            float _3433 = _2918 ? _3431 : _2860;
                            precise float _3434 = 5.000000476837158203125f * _3433;
                            float _3439 = _2918 ? clamp((_3433 == 0.0f) ? 0.0f : _3434, 0.0f, 1.0f) : _2860;
                            precise float _3440 = _3439 * _3439;
                            float _3441 = _2918 ? _3440 : _3227;
                            float _3446 = _2918 ? mad(-2.0f, _3439, 3.0f) : _2860;
                            precise float _3447 = _3441 * _3446;
                            float _3452 = _2918 ? (((_3441 == 0.0f) || (_3446 == 0.0f)) ? 0.0f : _3447) : _2860;
                            float _3454 = asfloat(_3301);
                            float _3455 = asfloat(_3391);
                            precise float _3456 = _3454 - _3455;
                            float _3458 = asfloat(_3302);
                            float _3459 = asfloat(_3392);
                            precise float _3460 = _3458 - _3459;
                            float _3462 = asfloat(_3300);
                            float _3463 = asfloat(_3390);
                            precise float _3464 = _3462 - _3463;
                            float _3466 = asfloat(_3299);
                            float _3467 = asfloat(_3389);
                            precise float _3468 = _3466 - _3467;
                            float _3470 = asfloat(_3395);
                            float _3471 = asfloat(_3399);
                            precise float _3472 = _3470 - _3471;
                            float _3474 = asfloat(_3396);
                            float _3475 = asfloat(_3400);
                            precise float _3476 = _3474 - _3475;
                            float _3478 = asfloat(_3394);
                            float _3479 = asfloat(_3398);
                            precise float _3480 = _3478 - _3479;
                            float _3481 = _2918 ? _3480 : _3478;
                            float _3483 = asfloat(_3393);
                            float _3484 = asfloat(_3397);
                            precise float _3485 = _3483 - _3484;
                            float _3486 = _2918 ? _3485 : _3483;
                            float _3489 = _2918 ? mad(_3452, _2918 ? _3468 : _3466, _3467) : _3466;
                            float _3491 = _2918 ? mad(_3452, _2918 ? _3460 : _3458, _3459) : _3458;
                            float _3494 = _2918 ? mad(_3452, _2918 ? _3464 : _3462, _3463) : _3462;
                            float _3496 = _2918 ? mad(_3452, _2918 ? _3456 : _3454, _3455) : _3454;
                            float _3498 = _2918 ? mad(_3452, _3486, _3484) : _3467;
                            float _3501 = _2918 ? mad(_3452, _3481, _3479) : _3463;
                            float _3504 = _2918 ? mad(_3452, _2918 ? _3476 : _3474, _3475) : _3455;
                            float _3507 = _2918 ? mad(_3452, _2918 ? _3472 : _3470, _3471) : _3459;
                            precise float _3509 = _3496 * _3491;
                            bool _3511 = _3491 == 0.0f;
                            precise float _3516 = _3494 * _3491;
                            precise float _3522 = _3489 * _3491;
                            precise float _3528 = _3501 * _3504;
                            bool _3530 = _3504 == 0.0f;
                            precise float _3535 = _3507 * _3504;
                            precise float _3541 = _3498 * _3504;
                            _3547 = asuint(_2918 ? (((_3489 == 0.0f) || _3511) ? 0.0f : _3522) : _3466);
                            _3548 = asuint(_2918 ? (((_3494 == 0.0f) || _3511) ? 0.0f : _3516) : _3462);
                            _3549 = asuint(_2918 ? (((_3496 == 0.0f) || _3511) ? 0.0f : _3509) : _3454);
                            _3550 = asuint(_3491);
                            _3551 = asuint(_3498);
                            _3552 = asuint(_3501);
                            _3553 = asuint(_3504);
                            _3554 = asuint(_3507);
                            _3555 = asuint(_3486);
                            _3556 = asuint(_3481);
                            _3557 = asuint(_2918 ? (((_3498 == 0.0f) || _3530) ? 0.0f : _3541) : _3470);
                            _3558 = asuint(_2918 ? (((_3501 == 0.0f) || _3530) ? 0.0f : _3528) : _3474);
                            _3559 = asuint(_3452);
                            _3560 = asuint(_2918 ? (((_3507 == 0.0f) || _3530) ? 0.0f : _3535) : _3484);
                            _3561 = _3398;
                            _3562 = _3399;
                            _3563 = _3400;
                            _3564 = asuint(_3441);
                            _3565 = asuint(_3196);
                            _3566 = asuint(_3193);
                        }
                        uint _3617;
                        uint _3618;
                        uint _3619;
                        uint _3620;
                        uint _3621;
                        uint _3622;
                        if (_2470)
                        {
                            _3617 = _3547;
                            _3618 = _3548;
                            _3619 = _3549;
                            _3620 = _3557;
                            _3621 = _3558;
                            _3622 = _3560;
                        }
                        else
                        {
                            bool _3568 = (_2203 ? false : _1030) && _2912;
                            float _3569 = asfloat(_3547);
                            precise float _3570 = _2027 * _3569;
                            float _3577 = asfloat(_3548);
                            precise float _3578 = _2029 * _3577;
                            float _3585 = asfloat(_3549);
                            precise float _3586 = _2031 * _3585;
                            float _3593 = asfloat(_3557);
                            precise float _3594 = _2049 * _3593;
                            float _3601 = asfloat(_3558);
                            precise float _3602 = _2051 * _3601;
                            float _3609 = asfloat(_3560);
                            precise float _3610 = _2053 * _3609;
                            _3617 = asuint(_3568 ? (((_2027 == 0.0f) || (_3569 == 0.0f)) ? 0.0f : _3570) : _3569);
                            _3618 = asuint(_3568 ? (((_2029 == 0.0f) || (_3577 == 0.0f)) ? 0.0f : _3578) : _3577);
                            _3619 = asuint(_3568 ? (((_2031 == 0.0f) || (_3585 == 0.0f)) ? 0.0f : _3586) : _3585);
                            _3620 = asuint(_3568 ? (((_2049 == 0.0f) || (_3593 == 0.0f)) ? 0.0f : _3594) : _3593);
                            _3621 = asuint(_3568 ? (((_2051 == 0.0f) || (_3601 == 0.0f)) ? 0.0f : _3602) : _3601);
                            _3622 = asuint(_3568 ? (((_2053 == 0.0f) || (_3609 == 0.0f)) ? 0.0f : _3610) : _3609);
                        }
                        uint _3730;
                        uint _3731;
                        uint _3732;
                        uint _3733;
                        uint _3734;
                        uint _3735;
                        uint _3736;
                        uint _3737;
                        uint _3738;
                        uint _3739;
                        uint _3740;
                        uint _3741;
                        if (_2526)
                        {
                            _3730 = _3617;
                            _3731 = _3618;
                            _3732 = _3619;
                            _3733 = _3550;
                            _3734 = _3551;
                            _3735 = _3552;
                            _3736 = _3553;
                            _3737 = _3554;
                            _3738 = _3555;
                            _3739 = _3620;
                            _3740 = _3621;
                            _3741 = _3622;
                        }
                        else
                        {
                            uint _3666;
                            uint _3667;
                            uint _3668;
                            uint _3669;
                            uint _3670;
                            uint _3671;
                            uint _3672;
                            if (_2915)
                            {
                                uint _3625 = min((_2006 + 1792u), 2147483584u) >> 2u;
                                float4 _3638 = asfloat(uint4(ld_1, ld_2, ld_3, ld_4));
                                uint _3649 = min((_2006 + 1808u), 2147483584u) >> 2u;
                                float3 _3659 = asfloat(uint3(ld_5, ld_6, ld_7));
                                _3666 = asuint(_3638.x);
                                _3667 = asuint(_3638.y);
                                _3668 = asuint(_3638.z);
                                _3669 = asuint(_3638.w);
                                _3670 = asuint(_3659.x);
                                _3671 = asuint(_3659.y);
                                _3672 = asuint(_3659.z);
                            }
                            else
                            {
                                _3666 = 0u;
                                _3667 = 0u;
                                _3668 = 0u;
                                _3669 = 0u;
                                _3670 = 0u;
                                _3671 = 0u;
                                _3672 = 0u;
                            }
                            bool _3674 = (_2203 ? false : _1030) && _2912;
                            float _3676 = asfloat(_3617);
                            precise float _3677 = asfloat(_3666) - _3676;
                            float _3679 = _3674 ? _3677 : asfloat(_3550);
                            float _3682 = asfloat(_3618);
                            precise float _3683 = asfloat(_3667) - _3682;
                            float _3685 = _3674 ? _3683 : asfloat(_3551);
                            float _3688 = asfloat(_3619);
                            precise float _3689 = asfloat(_3668) - _3688;
                            float _3691 = _3674 ? _3689 : asfloat(_3552);
                            float _3694 = asfloat(_3620);
                            precise float _3695 = asfloat(_3670) - _3694;
                            float _3697 = _3674 ? _3695 : asfloat(_3553);
                            float _3700 = asfloat(_3621);
                            precise float _3701 = asfloat(_3671) - _3700;
                            float _3703 = _3674 ? _3701 : asfloat(_3554);
                            float _3706 = asfloat(_3622);
                            precise float _3707 = asfloat(_3672) - _3706;
                            float _3709 = _3674 ? _3707 : asfloat(_3555);
                            float _3711 = asfloat(_3669);
                            _3730 = asuint(_3674 ? mad(_3711, _3679, _3676) : _3676);
                            _3731 = asuint(_3674 ? mad(_3711, _3685, _3682) : _3682);
                            _3732 = asuint(_3674 ? mad(_3711, _3691, _3688) : _3688);
                            _3733 = asuint(_3679);
                            _3734 = asuint(_3685);
                            _3735 = asuint(_3691);
                            _3736 = asuint(_3697);
                            _3737 = asuint(_3703);
                            _3738 = asuint(_3709);
                            _3739 = asuint(_3674 ? mad(_3711, _3697, _3694) : _3694);
                            _3740 = asuint(_3674 ? mad(_3711, _3703, _3700) : _3700);
                            _3741 = asuint(_3674 ? mad(_3711, _3709, _3706) : _3706);
                        }
                        bool _3743 = (_2203 ? false : _1030) && _2912;
                        uint _3744 = _3743 ? _3731 : _3734;
                        uint _3745 = _3743 ? _3730 : _3733;
                        uint _3746 = _3743 ? _3732 : _3735;
                        float _3747 = asfloat(_3740);
                        float _3748 = asfloat(_3744);
                        uint _3750 = _3740 | _3744;
                        uint _3753 = _3740 & _3744;
                        float _3756 = asfloat(_3738);
                        float _3757 = _3743 ? (((_3750 & 2147483647u) == 0u) ? asfloat(_3753) : max(_3747, _3748)) : _3756;
                        float _3758 = asfloat(_3739);
                        float _3759 = asfloat(_3745);
                        uint _3761 = _3739 | _3745;
                        uint _3764 = _3739 & _3745;
                        float _3767 = asfloat(_3556);
                        float _3768 = _3743 ? (((_3761 & 2147483647u) == 0u) ? asfloat(_3764) : max(_3758, _3759)) : _3767;
                        float _3769 = asfloat(_3741);
                        float _3770 = asfloat(_3746);
                        uint _3772 = _3741 | _3746;
                        uint _3775 = _3741 & _3746;
                        float _3778 = asfloat(_3737);
                        float _3779 = _3743 ? (((_3772 & 2147483647u) == 0u) ? asfloat(_3775) : max(_3769, _3770)) : _3778;
                        precise float _3780 = 1.0f / _3757;
                        float _3781 = asfloat(_3732);
                        float _3782 = _3743 ? _3780 : _3781;
                        precise float _3783 = _3768 - _3759;
                        float _3784 = asfloat(_3559);
                        precise float _3786 = _3757 - _3748;
                        precise float _3788 = _3779 - _3770;
                        float _3789 = _3743 ? _3788 : _3769;
                        precise float _3790 = 1.0f / _3779;
                        float _3791 = asfloat(_3736);
                        float _3792 = _3743 ? _3790 : _3791;
                        uint _3869;
                        uint _3870;
                        uint _3871;
                        uint _3872;
                        uint _3873;
                        uint _3874;
                        uint _3875;
                        uint _3876;
                        uint _3877;
                        if (_2915)
                        {
                            uint _3802 = tbl_27;
                            bool _3804 = (_3802 >> 31u) != 0u;
                            uint _3808 = min((_3804 ? HEAP_VIEW_SLOT : _3802), NULL_SLOT);
                            uint _3814 = min(((_3804 ? (_3802 << 4u) : 0u) + 400u), 2147483584u) >> 2u;
                            float4 _3827 = asfloat(uint4(heap_bab(_3808).Load((_3814) << 2u), heap_bab(_3808).Load((_3814 + 1u) << 2u), heap_bab(_3808).Load((_3814 + 2u) << 2u), heap_bab(_3808).Load((_3814 + 3u) << 2u)));
                            uint _3838 = min((_2006 + 1872u), 2147483584u) >> 2u;
                            float3 _3848 = asfloat(uint3(ld_10, ld_11, ld_12));
                            uint _3857 = min((_141 + 384u), 2147483584u) >> 2u;
                            float2 _3864 = asfloat(uint2(heap_bab(_142).Load((_3857) << 2u), heap_bab(_142).Load((_3857 + 1u) << 2u)));
                            _3869 = asuint(_3827.x);
                            _3870 = asuint(_3827.y);
                            _3871 = asuint(_3827.z);
                            _3872 = asuint(_3827.w);
                            _3873 = asuint(_3848.x);
                            _3874 = asuint(_3848.y);
                            _3875 = asuint(_3848.z);
                            _3876 = asuint(_3864.x);
                            _3877 = asuint(_3864.y);
                        }
                        else
                        {
                            _3869 = 0u;
                            _3870 = 0u;
                            _3871 = 0u;
                            _3872 = 0u;
                            _3873 = 0u;
                            _3874 = 0u;
                            _3875 = 0u;
                            _3876 = 0u;
                            _3877 = 0u;
                        }
                        precise float _3878 = _3748 * _3782;
                        bool _3879 = _3748 == 0.0f;
                        precise float _3885 = _3770 * _3792;
                        bool _3886 = _3770 == 0.0f;
                        float _3891 = _3743 ? clamp((_3886 || (_3792 == 0.0f)) ? 0.0f : _3885, 0.0f, 1.0f) : _3791;
                        float _3898 = _3743 ? clamp(mad(_1697, asfloat(_3869), asfloat(_3871)), 0.0f, 1.0f) : asfloat(_3730);
                        uint _3899 = asuint(_3898);
                        float _3904 = asfloat(_3731);
                        float _3906 = asfloat(_3876);
                        precise float _3907 = 5.9765625f * _3906;
                        float _3911 = _3743 ? ((_3906 == 0.0f) ? 0.0f : _3907) : _3758;
                        uint _3931;
                        if (_2915)
                        {
                            _3931 = _3743 ? asuint(heap_tex2d(min(tbl_28, NULL_SLOT)).SampleLevel(_50, float2(_3898, _3743 ? clamp(mad(_1701, asfloat(_3870), asfloat(_3872)), 0.0f, 1.0f) : _3904), 0.0f).z) : _3899;
                        }
                        else
                        {
                            _3931 = _3899;
                        }
                        precise float _3932 = 1.0f / _3768;
                        float _3933 = _3743 ? _3932 : _3904;
                        precise float _3935 = 1.0f - asfloat(_3877);
                        float _3938 = _3743 ? clamp(_3935, 0.0f, 1.0f) : asfloat(_3561);
                        precise float _3942 = _3759 * _3933;
                        bool _3943 = _3759 == 0.0f;
                        float _3949 = asfloat(_3931);
                        precise float _3950 = _3911 * _3949;
                        float _3955 = _3743 ? (((_3911 == 0.0f) || (_3949 == 0.0f)) ? 0.0f : _3950) : _3758;
                        float _3957 = _3743 ? mad(_3743 ? clamp((_3943 || (_3933 == 0.0f)) ? 0.0f : _3942, 0.0f, 1.0f) : _3904, _3955, _3759) : _3949;
                        float _3959 = _3743 ? mad(_3743 ? clamp((_3879 || (_3782 == 0.0f)) ? 0.0f : _3878, 0.0f, 1.0f) : _3781, _3955, _3748) : _3904;
                        float _3961 = _3743 ? mad(_3891, _3955, _3770) : _3781;
                        uint _3962 = _3743 ? 1065353216u : asuint(_3891);
                        float _3964 = _3743 ? mad(_3938, _3743 ? _3783 : _3784, _3957) : _3784;
                        float _3966 = _3743 ? mad(_3938, _3743 ? _3786 : _3747, _3959) : _3747;
                        float _3968 = _3743 ? mad(_3938, _3789, _3961) : _3758;
                        uint _3977 = tbl_21;
                        bool _3979 = (_3977 >> 31u) != 0u;
                        uint _3982 = min((_3979 ? HEAP_VIEW_SLOT : _3977), NULL_SLOT);
                        uint _3993 = _3979 ? (_3977 << 4u) : ld_16;
                        uint _3994 = 836u + _3993;
                        float _4002 = asfloat(heap_bab(_3982).Load(min(((_3994 < _3993) ? 836u : _3994), 2147483584u)));
                        uint _4003 = 840u + _3993;
                        uint _4012 = 844u + _3993;
                        uint _4024 = min((_2006 + 2736u), 2147483584u) >> 2u;
                        float4 _4032 = asfloat(uint4(_1713, _1713, heap_bab(_2007).Load((_4024 + 2u) << 2u), heap_bab(_2007).Load((_4024 + 3u) << 2u)));
                        float _4033 = _4032.z;
                        float _4034 = _4032.w;
                        uint _4038 = min((_2006 + 2752u), 2147483584u) >> 2u;
                        float2 _4045 = asfloat(uint2(heap_bab(_2007).Load((_4038) << 2u), heap_bab(_2007).Load((_4038 + 1u) << 2u)));
                        float _4046 = _4045.x;
                        float _4047 = _4045.y;
                        precise float _4048 = asfloat(heap_bab(_3982).Load(min(((_4012 < _3993) ? 844u : _4012), 2147483584u))) - _4002;
                        precise float _4050 = _1697 - _4002;
                        float _4051 = _1031 ? _4050 : _3938;
                        precise float _4052 = _1701 - asfloat(heap_bab(_3982).Load(min(((_4003 < _3993) ? 840u : _4003), 2147483584u)));
                        float _4053 = asfloat(_3563);
                        float _4054 = _1031 ? _4052 : _4053;
                        precise float _4055 = 0.100000001490116119384765625f * _4046;
                        float _4060 = _1031 ? ((_4046 == 0.0f) ? 0.0f : _4055) : asfloat(_3564);
                        precise float _4061 = 1.0f / (_1031 ? _4048 : _3789);
                        float _4062 = _1031 ? _4061 : _3789;
                        precise float _4063 = _4054 * _4062;
                        bool _4065 = _4062 == 0.0f;
                        float _4068 = _1031 ? (((_4054 == 0.0f) || _4065) ? 0.0f : _4063) : 0.0f;
                        precise float _4070 = _4051 * _4062;
                        float _4074 = _1031 ? (((_4051 == 0.0f) || _4065) ? 0.0f : _4070) : _3938;
                        float _4087 = _1031 ? clamp(((asuint(_4074) & 2147483647u) == 0u) ? _4074 : max(_4074, _4074), 0.0f, 1.0f) : _3789;
                        bool _4089 = _4068 == (_1031 ? clamp(((asuint(_4068) & 2147483647u) == 0u) ? _4068 : max(_4068, _4068), 0.0f, 1.0f) : _4053);
                        bool _4090 = _4074 == _4087;
                        precise float _4091 = 0.100000001490116119384765625f * _4047;
                        float _4094 = _1031 ? ((_4047 == 0.0f) ? 0.0f : _4091) : _4053;
                        bool _4099 = !((_4090 ? (_4089 ? _1022 : true) : true) || _476);
                        bool _4100 = WaveActiveAnyTrue(_4099);
                        bool _4105 = (_4090 && (_4089 && _1030)) && _4099;
                        float _4107 = asfloat(_1031 ? 1056964608u : asuint(_4087));
                        uint _4133;
                        uint _4134;
                        uint _4135;
                        if (!(!_4100))
                        {
                            float4 _4122 = heap_tex2d(min(tbl_29, NULL_SLOT)).SampleLevel(_51, float2(_4074, _4068), 0.0f);
                            _4133 = _4105 ? asuint(_4122.x) : 0u;
                            _4134 = _4105 ? asuint(_4122.y) : 0u;
                            _4135 = _4105 ? asuint(_4122.z) : 0u;
                        }
                        else
                        {
                            _4133 = 0u;
                            _4134 = 0u;
                            _4135 = 0u;
                        }
                        precise float _4138 = (-1.0f) - _4094;
                        float _4140 = abs(_4105 ? mad(_4074, 2.0f, -1.0f) : _4107);
                        float _4141 = abs(_4105 ? mad(_4068, 2.0f, -1.0f) : _4074);
                        uint _4143 = asuint(_4140);
                        uint _4144 = asuint(_4141);
                        precise float _4152 = (-1.0f) - _4060;
                        precise float _4154 = 1.0f - (_4105 ? ((((_4143 | _4144) & 2147483647u) == 0u) ? asfloat(_4143 & _4144) : max(_4140, _4141)) : _4107);
                        float _4155 = _4105 ? _4154 : _4107;
                        precise float _4156 = 5.0f * _4155;
                        float _4161 = _4105 ? clamp((_4155 == 0.0f) ? 0.0f : _4156, 0.0f, 1.0f) : _4107;
                        float _4162 = asfloat(_4133);
                        float _4164 = _4105 ? mad(2.0f, _4162, _4105 ? _4152 : _4074) : _4074;
                        float _4166 = asfloat(_4134);
                        float _4168 = _4105 ? mad(2.0f, _4166, _4105 ? _4138 : _4068) : _4068;
                        float _4170 = asfloat(_4135);
                        precise float _4171 = (-0.5f) + _4170;
                        float _4172 = _4105 ? _4171 : _4162;
                        float _4174 = _4105 ? mad(_4164, _4161, _4060) : _4060;
                        float _4176 = _4105 ? mad(_4168, _4161, _4094) : _4094;
                        float _4178 = _4105 ? mad(_4172, _4161, 0.5f) : _4107;
                        float _4181 = asfloat(_3743 ? _3873 : _3566);
                        precise float _4182 = 0.5f * _4181;
                        bool _4183 = _4181 == 0.0f;
                        float _4185 = _1031 ? (_4183 ? 0.0f : _4182) : 0.0f;
                        float _4188 = asfloat(_3743 ? _3874 : _3562);
                        precise float _4189 = 0.5f * _4188;
                        bool _4190 = _4188 == 0.0f;
                        float _4192 = _1031 ? (_4190 ? 0.0f : _4189) : 0.0f;
                        float _4195 = asfloat(_3743 ? _3875 : _3565);
                        precise float _4200 = (-0.0f) - (_1031 ? _2193 : _2142);
                        float _4212 = _1031 ? log2(_1031 ? mad(_4200, _4181, _1031 ? mad(_4181, _4181, 1.0f) : _4172) : _4172) : _4172;
                        uint _4213 = 1544u + _3993;
                        float _4221 = asfloat(heap_bab(_3982).Load(min(((_4213 < _3993) ? 1544u : _4213), 2147483584u)));
                        precise float _4224 = 0.5f * _4195;
                        bool _4225 = _4195 == 0.0f;
                        float _4227 = _1031 ? (_4225 ? 0.0f : _4224) : 0.0f;
                        precise float _4228 = (-0.0f) - _4185;
                        float _4230 = _1031 ? mad(_4228, _4185, 1.0f) : 0.0f;
                        float _4232 = _1031 ? log2(_1031 ? mad(_4200, _4185, _1031 ? mad(_4185, _4185, 1.0f) : 0.0f) : 0.0f) : 0.0f;
                        precise float _4233 = (-0.0f) - _4192;
                        float _4235 = _1031 ? mad(_4233, _4192, 1.0f) : 0.0f;
                        precise float _4236 = (-0.0f) - _4188;
                        float _4238 = _1031 ? mad(_4236, _4188, 1.0f) : 0.0f;
                        uint _4239 = asuint(_4238);
                        float _4243 = _1031 ? log2(_1031 ? mad(_4200, _4192, _1031 ? mad(_4192, _4192, 1.0f) : 0.0f) : 0.0f) : 0.0f;
                        precise float _4244 = 1.5f * _4212;
                        float4 _4257 = asfloat(uint4(_1713, _1713, _1713, heap_bab(_2007).Load(((min((_2006 + 1824u), 2147483584u) >> 2u) + 3u) << 2u)));
                        float _4258 = _4257.w;
                        precise float _4261 = (-0.0f) - _4227;
                        float _4263 = _1031 ? mad(_4261, _4227, 1.0f) : 0.0f;
                        float _4265 = _1031 ? log2(_1031 ? mad(_4200, _4188, _1031 ? mad(_4188, _4188, 1.0f) : _4166) : _4166) : _4166;
                        precise float _4266 = 1.5f * _4232;
                        uint _4273 = min((_2006 + 1888u), 2147483584u) >> 2u;
                        float4 _4286 = asfloat(uint4(heap_bab(_2007).Load((_4273) << 2u), heap_bab(_2007).Load((_4273 + 1u) << 2u), heap_bab(_2007).Load((_4273 + 2u) << 2u), heap_bab(_2007).Load((_4273 + 3u) << 2u)));
                        float _4287 = _4286.x;
                        float _4288 = _4286.y;
                        float _4289 = _4286.z;
                        float _4290 = _4286.w;
                        float3 _4299 = asfloat(uint3(_1713, _1713, heap_bab(_2007).Load(((min((_2006 + 2560u), 2147483584u) >> 2u) + 2u) << 2u)));
                        float _4300 = _4299.z;
                        float _4302 = _1031 ? log2(_1031 ? mad(_4200, _4195, _1031 ? mad(_4195, _4195, 1.0f) : _4170) : _4170) : _4170;
                        float _4303 = asfloat(_1031 ? asuint(_1697) : asuint(_4164));
                        float _4306 = _1031 ? mad(0.0994718372821807861328125f, _4221, _4303) : _4303;
                        float _4307 = asfloat(_1031 ? asuint(_1701) : asuint(_4168));
                        float _4309 = _1031 ? mad(0.0994718372821807861328125f, _4221, _4307) : _4307;
                        precise float _4310 = 1.5f * _4243;
                        precise float _4316 = 0.01333333365619182586669921875f * _4306;
                        float _4320 = _1031 ? ((_4306 == 0.0f) ? 0.0f : _4316) : _4303;
                        precise float _4322 = 0.01333333365619182586669921875f * _4309;
                        precise float _4326 = 1.5f * _4265;
                        precise float _4332 = 1.5f * _4302;
                        precise float _4356 = 0.25f * _4181;
                        float _4358 = _1031 ? (_4183 ? 0.0f : _4356) : _4307;
                        precise float _4359 = (-0.0f) - _4181;
                        float _4361 = _1031 ? mad(_4359, _4181, 1.0f) : _4181;
                        precise float _4366 = 1.0f / (_1031 ? exp2(_1031 ? ((_4212 == 0.0f) ? 0.0f : _4244) : _4172) : _4172);
                        float _4367 = _1031 ? _4366 : _4172;
                        precise float _4368 = 1.0f / (_1031 ? exp2(_1031 ? ((_4232 == 0.0f) ? 0.0f : _4266) : 0.0f) : 0.0f);
                        float _4369 = _1031 ? _4368 : 0.0f;
                        precise float _4372 = _4361 * _4367;
                        float _4377 = _1031 ? (((_4361 == 0.0f) || (_4367 == 0.0f)) ? 0.0f : _4372) : _4181;
                        precise float _4378 = 0.25f * _4188;
                        float _4380 = _1031 ? (_4190 ? 0.0f : _4378) : _4172;
                        precise float _4381 = 1.0f / (_1031 ? exp2(_1031 ? ((_4243 == 0.0f) ? 0.0f : _4310) : 0.0f) : 0.0f);
                        float _4382 = _1031 ? _4381 : 0.0f;
                        precise float _4383 = _4230 * _4369;
                        float _4388 = _1031 ? (((_4230 == 0.0f) || (_4369 == 0.0f)) ? 0.0f : _4383) : 0.0f;
                        uint _4389 = asuint(_4388);
                        precise float _4392 = 0.079577468335628509521484375f * _4377;
                        precise float _4397 = 1.0f / (_1031 ? exp2(_1031 ? ((_4265 == 0.0f) ? 0.0f : _4326) : _4166) : _4166);
                        float _4398 = _1031 ? _4397 : _4166;
                        precise float _4401 = (-0.0f) - _4358;
                        float _4403 = _1031 ? mad(_4401, _4358, 1.0f) : _4307;
                        float _4408 = _1031 ? log2(_1031 ? mad(_4200, _4227, _1031 ? mad(_4227, _4227, 1.0f) : 0.0f) : 0.0f) : 0.0f;
                        precise float _4409 = _4235 * _4382;
                        float _4414 = _1031 ? (((_4235 == 0.0f) || (_4382 == 0.0f)) ? 0.0f : _4409) : 0.0f;
                        uint _4415 = asuint(_4414);
                        precise float _4418 = 1.0f / (_1031 ? exp2(_1031 ? ((_4302 == 0.0f) ? 0.0f : _4332) : _4170) : _4170);
                        float _4419 = _1031 ? _4418 : _4170;
                        precise float _4420 = _4238 * _4398;
                        float _4425 = _1031 ? (((_4238 == 0.0f) || (_4398 == 0.0f)) ? 0.0f : _4420) : _4181;
                        uint _4426 = asuint(_4425);
                        precise float _4429 = 0.25f * _4195;
                        float _4431 = _1031 ? (_4225 ? 0.0f : _4429) : _4166;
                        precise float _4432 = (-0.0f) - _4195;
                        float _4434 = _1031 ? mad(_4432, _4195, 1.0f) : _4195;
                        float _4436 = _1031 ? log2(_1031 ? mad(_4200, _4358, _1031 ? mad(_4358, _4358, 1.0f) : 0.0f) : 0.0f) : 0.0f;
                        precise float _4437 = 1.5f * _4408;
                        precise float _4441 = (-0.0f) - _4380;
                        float _4443 = _1031 ? mad(_4441, _4380, 1.0f) : _4172;
                        precise float _4444 = _4434 * _4419;
                        float _4449 = _1031 ? (((_4434 == 0.0f) || (_4419 == 0.0f)) ? 0.0f : _4444) : _4195;
                        uint _4450 = asuint(_4449);
                        float _4454 = _1031 ? log2(_1031 ? mad(_4200, _4380, _1031 ? mad(_4380, _4380, 1.0f) : 0.0f) : 0.0f) : 0.0f;
                        precise float _4457 = 1.5f * _4436;
                        precise float _4463 = (-0.0f) - _4431;
                        float _4465 = _1031 ? mad(_4463, _4431, 1.0f) : _4166;
                        precise float _4466 = 1.5f * _4454;
                        float _4471 = _1031 ? log2(_1031 ? mad(_4200, _4431, _1031 ? mad(_4431, _4431, 1.0f) : _4170) : _4170) : _4170;
                        precise float _4476 = 1.5f * _4471;
                        precise float _4480 = 1.0f / (_1031 ? exp2(_1031 ? ((_4408 == 0.0f) ? 0.0f : _4437) : 0.0f) : 0.0f);
                        float _4481 = _1031 ? _4480 : 0.0f;
                        uint _4482 = asuint(_4481);
                        precise float _4483 = 1.0f / (_1031 ? exp2(_1031 ? ((_4436 == 0.0f) ? 0.0f : _4457) : _2142) : _2142);
                        float _4484 = _1031 ? _4483 : _2142;
                        uint _4485 = asuint(_4484);
                        precise float _4488 = _4263 * _4481;
                        precise float _4494 = 1.0f / (_1031 ? exp2(_1031 ? ((_4454 == 0.0f) ? 0.0f : _4466) : 0.0f) : 0.0f);
                        float _4495 = _1031 ? _4494 : 0.0f;
                        uint _4496 = asuint(_4495);
                        precise float _4497 = _4403 * _4484;
                        float _4502 = _1031 ? (((_4403 == 0.0f) || (_4484 == 0.0f)) ? 0.0f : _4497) : _4307;
                        uint _4503 = asuint(_4502);
                        precise float _4504 = 1.0f / (_1031 ? exp2(_1031 ? ((_4471 == 0.0f) ? 0.0f : _4476) : _4170) : _4170);
                        float _4505 = _1031 ? _4504 : _4170;
                        uint _4506 = asuint(_4505);
                        float _4509 = _1031 ? mad(0.01989436708390712738037109375f, _4502, _1031 ? mad(0.0397887341678142547607421875f, _4388, _1031 ? ((_4377 == 0.0f) ? 0.0f : _4392) : _4188) : _4188) : _4188;
                        precise float _4510 = _4443 * _4495;
                        float _4515 = _1031 ? (((_4443 == 0.0f) || (_4495 == 0.0f)) ? 0.0f : _4510) : _4172;
                        uint _4516 = asuint(_4515);
                        precise float _4517 = _4465 * _4505;
                        float _4523 = asfloat(_1031 ? asuint(heap_tex2d(min(tbl_30, NULL_SLOT)).SampleLevel(_52, float2(_4320, _1031 ? ((_4309 == 0.0f) ? 0.0f : _4322) : _4307), 0.0f).y) : asuint(_4320));
                        float _4528 = _1031 ? mad(_4221, 0.15915493667125701904296875f, _1031 ? mad(_4523, 2.0f, -1.0f) : 0.0f) : 0.0f;
                        uint _4530 = _1031 ? uint(_4528) : _4482;
                        uint _4537 = _1031 ? ((12616645u * ((_4530 << 8u) >> 8u)) + 1013904223u) : _4485;
                        uint _4544 = _1031 ? ((12616645u * ((_4537 << 8u) >> 8u)) + 1013904223u) : _4496;
                        uint _4549 = _1031 ? ((12616645u * (((_1031 ? (1u + _4530) : _4482) << 8u) >> 8u)) + 1013904223u) : _4482;
                        uint _4554 = _1031 ? ((12616645u * ((_4544 << 8u) >> 8u)) + _4537) : _4485;
                        uint _4561 = _1031 ? ((12616645u * ((_4554 << 8u) >> 8u)) + _4544) : _4389;
                        uint _4566 = _1031 ? ((12616645u * ((_4549 << 8u) >> 8u)) + 1013904223u) : _4496;
                        uint _4575 = _1031 ? ((12616645u * ((_4566 << 8u) >> 8u)) + _4549) : _4506;
                        uint _4577 = _1031 ? ((_1031 ? (_4561 >> 12u) : _4485) ^ _4561) : _4482;
                        uint _4582 = _1031 ? ((12616645u * ((_4575 << 8u) >> 8u)) + _4566) : _4389;
                        uint _4584 = _1031 ? (_4575 >> 12u) : _4485;
                        uint _4586 = _1031 ? (_4582 >> 12u) : 0u;
                        precise float _4589 = _4288 * _4174;
                        bool _4590 = _4288 == 0.0f;
                        float _4595 = _1031 ? ((_4590 || (_4174 == 0.0f)) ? 0.0f : _4589) : asfloat(_4584);
                        precise float _4597 = 0.079577468335628509521484375f * _4449;
                        precise float _4601 = _4288 * _4176;
                        float _4606 = _1031 ? ((_4590 || (_4176 == 0.0f)) ? 0.0f : _4601) : asfloat(_4575);
                        uint _4607 = asuint(_4606);
                        uint _4609 = _1031 ? (_4586 ^ _4582) : _4450;
                        precise float _4610 = 0.079577468335628509521484375f * _4425;
                        uint _4618 = _1031 ? ((12616645u * ((_4577 << 8u) >> 8u)) + (_1031 ? ((_1031 ? (_4554 >> 12u) : _4506) ^ _4554) : _4239)) : _4426;
                        precise float _4621 = 0.1392605602741241455078125f * _4258;
                        float _4626 = _1031 ? ((_4258 == 0.0f) ? 0.0f : _4621) : asfloat(_4582);
                        uint _4627 = asuint(_4626);
                        uint _4632 = _1031 ? ((12616645u * ((_4609 << 8u) >> 8u)) + (_1031 ? (_4584 ^ _4575) : _4496)) : _4503;
                        uint _4639 = _1031 ? ((12616645u * ((_4618 << 8u) >> 8u)) + _4577) : _4415;
                        float _4641 = _1031 ? mad(0.01989436708390712738037109375f, _1031 ? (((_4465 == 0.0f) || (_4505 == 0.0f)) ? 0.0f : _4517) : _4166, _1031 ? mad(0.0397887341678142547607421875f, _1031 ? (((_4263 == 0.0f) || (_4481 == 0.0f)) ? 0.0f : _4488) : 0.0f, _1031 ? ((_4449 == 0.0f) ? 0.0f : _4597) : _4174) : _4174) : _4174;
                        precise float _4642 = (-50.0f) + _4300;
                        float _4644 = _1031 ? _4642 : 0.0f;
                        uint _4649 = _1031 ? ((12616645u * ((_4632 << 8u) >> 8u)) + _4609) : _4450;
                        float _4651 = _1031 ? mad(0.01989436708390712738037109375f, _4515, _1031 ? mad(0.0397887341678142547607421875f, _4414, _1031 ? ((_4425 == 0.0f) ? 0.0f : _4610) : _4176) : _4176) : _4176;
                        uint _4658 = _1031 ? (16777215u & _4639) : _4496;
                        uint _4660 = _1031 ? (16777215u & _4632) : _4482;
                        uint _4664 = _1031 ? (_4649 >> 12u) : _4239;
                        uint _4668 = _1031 ? (_4639 >> 12u) : _4415;
                        uint _4670 = _1031 ? ((_1031 ? (16777215u & _4618) : _4426) ^ (_1031 ? (_4618 >> 12u) : _4516)) : _4426;
                        uint _4672 = _1031 ? (_4660 ^ (_1031 ? (_4632 >> 12u) : _4503)) : _4503;
                        uint _4674 = _1031 ? ((_1031 ? (16777215u & _4649) : _4450) ^ _4664) : _4450;
                        uint _4676 = _1031 ? (_4658 ^ _4668) : _4516;
                        float _4678 = asfloat(_4670);
                        float _4679 = _1031 ? float(_4670) : _4678;
                        float _4681 = _1031 ? float(_4672) : _4166;
                        float _4684 = _1031 ? float(_4674) : asfloat(_4668);
                        float _4687 = asfloat(_4676);
                        float _4688 = _1031 ? float(_4676) : _4687;
                        float _4689 = frac(_4528);
                        float _4693 = _1031 ? ((_4689 >= 1.0f) ? 0.999999940395355224609375f : _4689) : asfloat(_4674);
                        precise float _4694 = 5.9604644775390625e-08f * _4679;
                        precise float _4699 = 5.9604644775390625e-08f * _4688;
                        float _4702 = asfloat(_4672);
                        precise float _4704 = 5.9604644775390625e-08f * _4681;
                        precise float _4708 = 5.9604644775390625e-08f * _4684;
                        bool _4713 = _2146 > _4644;
                        bool _4716 = !((_4713 ? _1022 : true) || _476);
                        bool _4717 = WaveActiveAnyTrue(_4716);
                        bool _4719 = !(!_4717);
                        uint _4783;
                        uint _4784;
                        uint _4785;
                        uint _4786;
                        uint _4787;
                        if (_4719)
                        {
                            uint _4720 = 272u + _1870;
                            uint _4730 = 276u + _1870;
                            uint _4740 = 280u + _1870;
                            uint _4759 = tbl_31;
                            bool _4761 = (_4759 >> 31u) != 0u;
                            uint _4765 = min((_4761 ? HEAP_VIEW_SLOT : _4759), NULL_SLOT);
                            uint _4770 = min(((_4761 ? (_4759 << 4u) : 0u) + 160u), 2147483584u) >> 2u;
                            float4 _4778 = asfloat(uint4(_1713, _1713, heap_bab(_4765).Load((_4770 + 2u) << 2u), heap_bab(_4765).Load((_4770 + 3u) << 2u)));
                            _4783 = heap_bab(_1859).Load(min(((_4720 < _1870) ? 272u : _4720), 2147483584u));
                            _4784 = heap_bab(_1859).Load(min(((_4730 < _1870) ? 276u : _4730), 2147483584u));
                            _4785 = heap_bab(_1859).Load(min(((_4740 < _1870) ? 280u : _4740), 2147483584u));
                            _4786 = asuint(_4778.z);
                            _4787 = asuint(_4778.w);
                        }
                        else
                        {
                            _4783 = 0u;
                            _4784 = 0u;
                            _4785 = 0u;
                            _4786 = 0u;
                            _4787 = 0u;
                        }
                        bool _4788 = _4713 && _1030;
                        bool _4789 = _4788 && _4716;
                        precise float _4791 = 0.0f - asfloat(_4783);
                        float _4792 = _4789 ? _4791 : _4528;
                        uint _4793 = asuint(_4792);
                        precise float _4795 = 0.0f - asfloat(_4784);
                        float _4797 = _4789 ? _4795 : asfloat(_4658);
                        uint _4798 = asuint(_4797);
                        precise float _4800 = 0.0f - asfloat(_4785);
                        float _4802 = _4789 ? _4800 : asfloat(_1031 ? 1065353216u : asuint(_4684));
                        uint _4803 = asuint(_4802);
                        uint _5096;
                        uint _5097;
                        uint _5098;
                        uint _5099;
                        uint _5100;
                        uint _5101;
                        uint _5102;
                        uint _5103;
                        if (_4786 == 0u)
                        {
                            _5096 = _4803;
                            _5097 = _4798;
                            _5098 = _4793;
                            _5099 = _4660;
                            _5100 = _4664;
                            _5101 = _4586;
                            _5102 = 0u;
                            _5103 = 0u;
                        }
                        else
                        {
                            uint _4832;
                            uint _4833;
                            uint _4834;
                            if (_4719)
                            {
                                uint _4805 = 68u + _755;
                                uint _4814 = 72u + _755;
                                uint _4823 = 1520u + _3993;
                                _4832 = heap_bab(_744).Load(min(((_4805 < _755) ? 68u : _4805), 2147483584u));
                                _4833 = heap_bab(_744).Load(min(((_4814 < _755) ? 72u : _4814), 2147483584u));
                                _4834 = heap_bab(_3982).Load(min(((_4823 < _3993) ? 1520u : _4823), 2147483584u));
                            }
                            else
                            {
                                _4832 = 0u;
                                _4833 = 0u;
                                _4834 = 0u;
                            }
                            float _4835 = asfloat(_4833);
                            precise float _4836 = _4835 * _232;
                            float _4841 = _4789 ? (((_4835 == 0.0f) || _1553) ? 0.0f : _4836) : asfloat(_4660);
                            uint _4842 = asuint(_4841);
                            float _4843 = asfloat(_4832);
                            precise float _4844 = _4843 * _228;
                            float _4849 = _4789 ? (((_4843 == 0.0f) || _1545) ? 0.0f : _4844) : asfloat(_4664);
                            uint _4850 = asuint(_4849);
                            uint _4863 = _4789 ? (127u & (_4789 ? uint(int(_4849)) : _4850)) : _4850;
                            uint _4869 = _4789 ? ((_4863 | ((_4834 << 14u) & 49152u)) | (_4789 ? (16256u & (_4789 ? ((_4789 ? uint(int(_4841)) : _4842) << 7u) : _4842)) : _4842)) : _4842;
                            uint _4925;
                            uint _4926;
                            uint _4927;
                            uint _4928;
                            uint _4929;
                            uint _4930;
                            if (_4719)
                            {
                                uint _4878 = tbl_31;
                                bool _4880 = (_4878 >> 31u) != 0u;
                                uint _4883 = _4880 ? (_4878 << 4u) : 0u;
                                uint _4884 = min((_4880 ? HEAP_VIEW_SLOT : _4878), NULL_SLOT);
                                uint _4889 = min((_4883 + 208u), 2147483584u) >> 2u;
                                float3 _4899 = asfloat(uint3(heap_bab(_4884).Load((_4889) << 2u), heap_bab(_4884).Load((_4889 + 1u) << 2u), heap_bab(_4884).Load((_4889 + 2u) << 2u)));
                                uint _4908 = min((_4883 + 224u), 2147483584u) >> 2u;
                                float3 _4918 = asfloat(uint3(heap_bab(_4884).Load((_4908) << 2u), heap_bab(_4884).Load((_4908 + 1u) << 2u), heap_bab(_4884).Load((_4908 + 2u) << 2u)));
                                _4925 = asuint(_4899.x);
                                _4926 = asuint(_4899.y);
                                _4927 = asuint(_4899.z);
                                _4928 = asuint(_4918.x);
                                _4929 = asuint(_4918.y);
                                _4930 = asuint(_4918.z);
                            }
                            else
                            {
                                _4925 = 0u;
                                _4926 = 0u;
                                _4927 = 0u;
                                _4928 = 0u;
                                _4929 = 0u;
                                _4930 = 0u;
                            }
                            uint _4948;
                            if (_4719)
                            {
                                _4948 = _4789 ? asuint(heap_buf4(min(tbl_32, NULL_SLOT)).Load(min(_4869, 134217727u)).x) : _4842;
                            }
                            else
                            {
                                _4948 = _4869;
                            }
                            float _4951 = asfloat(_4863);
                            float _4956 = asfloat(_4948);
                            precise float _4958 = 0.5f + (_4789 ? float((_4948 >> 8u) & 255u) : _4956);
                            float _4960 = _4789 ? _4958 : asfloat(_4586);
                            precise float _4961 = 0.5f + (_4789 ? float(_4948 & 255u) : _4951);
                            float _4965 = _4789 ? mad(0.0078125f, _4960, -1.0f) : _4951;
                            float _4967 = _4789 ? mad(0.0078125f, _4789 ? _4961 : _4956, -1.0f) : _4956;
                            bool _4970 = abs(_4967) > abs(_4965);
                            bool _4972 = (_4970 && _4788) && _4716;
                            precise float _4973 = 1.0f / _4967;
                            float _4974 = _4972 ? _4973 : _4960;
                            precise float _4975 = _4965 * _4974;
                            float _4980 = _4972 ? (((_4965 == 0.0f) || (_4974 == 0.0f)) ? 0.0f : _4975) : _4965;
                            precise float _4982 = 0.785398185253143310546875f * _4980;
                            float _4986 = _4972 ? ((_4980 == 0.0f) ? 0.0f : _4982) : _4960;
                            bool _4988 = (_4970 ? false : _4788) && _4716;
                            precise float _4989 = 1.0f / _4980;
                            float _4990 = _4988 ? _4989 : _4986;
                            precise float _4991 = _4967 * _4990;
                            float _4996 = _4988 ? (((_4967 == 0.0f) || (_4990 == 0.0f)) ? 0.0f : _4991) : _4967;
                            float _5001 = _4988 ? mad(_4996, -0.785398185253143310546875f, 1.57079637050628662109375f) : _4986;
                            precise float _5003 = 0.15915493667125701904296875f * _5001;
                            float _5007 = asfloat(_4787);
                            float _5008 = asfloat(_4988 ? asuint(_4980) : asuint(_4996));
                            precise float _5009 = _5007 * _5008;
                            float _5014 = _4789 ? (((_5007 == 0.0f) || (_5008 == 0.0f)) ? 0.0f : _5009) : _5008;
                            precise float _5017 = (-0.0f) - (_4789 ? trunc(_4789 ? ((_5001 == 0.0f) ? 0.0f : _5003) : _4980) : _4980);
                            float _5019 = _4789 ? mad(_5001, 0.15915493667125701904296875f, _5017) : _4980;
                            precise float _5021 = _5019 - round(_5019);
                            float _5023 = (_5019 == 0.0f) ? _5019 : _5021;
                            precise float _5024 = _5023 * 6.283185482025146484375f;
                            float _5027 = abs(_5023);
                            float _5030 = _4789 ? ((_5027 == 0.5f) ? 0.0f : sin(_5024)) : _5001;
                            float _5034 = _4789 ? ((_5027 == 0.25f) ? 0.0f : cos(_5024)) : _4980;
                            precise float _5035 = _5014 * _5030;
                            bool _5036 = _5014 == 0.0f;
                            float _5040 = _4789 ? ((_5036 || (_5030 == 0.0f)) ? 0.0f : _5035) : _5001;
                            precise float _5042 = _5014 * _5034;
                            float _5046 = _4789 ? ((_5036 || (_5034 == 0.0f)) ? 0.0f : _5042) : _5008;
                            precise float _5047 = (-0.0f) - _5040;
                            float _5050 = asfloat(_4927);
                            precise float _5051 = _5050 * _5046;
                            bool _5053 = _5046 == 0.0f;
                            precise float _5057 = (-0.0f) - _5046;
                            float _5060 = asfloat(_4926);
                            precise float _5061 = _5060 * _5046;
                            float _5066 = asfloat(_4925);
                            precise float _5067 = _5066 * _5046;
                            float _5076 = _4789 ? sqrt(_4789 ? mad(_5057, _5046, _4789 ? mad(_5047, _5040, 1.0f) : _4980) : _4980) : _4980;
                            uint _5086 = asuint(_4789 ? mad(_5076, _4802, _4789 ? mad(asfloat(_4930), _5040, _4789 ? (((_5050 == 0.0f) || _5053) ? 0.0f : _5051) : 0.0f) : 0.0f) : 0.0f);
                            uint _5089 = asuint(_4789 ? mad(_5076, _4797, _4789 ? mad(asfloat(_4929), _5040, _4789 ? (((_5060 == 0.0f) || _5053) ? 0.0f : _5061) : 0.0f) : 0.0f) : 0.0f);
                            uint _5092 = asuint(_4789 ? mad(_5076, _4792, _4789 ? mad(asfloat(_4928), _5040, _4789 ? (((_5066 == 0.0f) || _5053) ? 0.0f : _5067) : _5008) : _5008) : _5008);
                            _5096 = _4789 ? _5086 : _4803;
                            _5097 = _4789 ? _5089 : _4798;
                            _5098 = _4789 ? _5092 : _4793;
                            _5099 = _5092;
                            _5100 = asuint(_5076);
                            _5101 = asuint(_5040);
                            _5102 = _5086;
                            _5103 = _5089;
                        }
                        float _5104 = asfloat(_5096);
                        precise float _5106 = 1.0f / abs(_5104);
                        float _5107 = asfloat(_5099);
                        float _5108 = _4789 ? _5106 : _5107;
                        float _5109 = asfloat(_5098);
                        precise float _5110 = 0.0625f * _5109;
                        float _5114 = _4789 ? ((_5109 == 0.0f) ? 0.0f : _5110) : _5109;
                        float _5115 = asfloat(_5097);
                        precise float _5116 = 0.0625f * _5115;
                        float _5119 = _4789 ? ((_5115 == 0.0f) ? 0.0f : _5116) : _5115;
                        precise float _5120 = 0.0625f * _5104;
                        float _5123 = _4789 ? ((_5104 == 0.0f) ? 0.0f : _5120) : _5104;
                        precise float _5124 = 250.0f * _5108;
                        float _5128 = _4789 ? ((_5108 == 0.0f) ? 0.0f : _5124) : _5107;
                        precise float _5129 = _5114 * _5128;
                        bool _5131 = _5128 == 0.0f;
                        float _5134 = _4789 ? (((_5114 == 0.0f) || _5131) ? 0.0f : _5129) : _5109;
                        precise float _5135 = _5119 * _5128;
                        float _5139 = _4789 ? (((_5119 == 0.0f) || _5131) ? 0.0f : _5135) : _5115;
                        precise float _5140 = _5123 * _5128;
                        float _5144 = _4789 ? (((_5123 == 0.0f) || _5131) ? 0.0f : _5140) : _5104;
                        uint _5205;
                        uint _5206;
                        uint _5207;
                        uint _5208;
                        uint _5209;
                        uint _5210;
                        if (_4719)
                        {
                            uint _5145 = 1760u + _3993;
                            uint _5155 = 1764u + _3993;
                            uint _5165 = 1768u + _3993;
                            uint _5175 = 1772u + _3993;
                            uint _5185 = 1776u + _3993;
                            uint _5195 = 1780u + _3993;
                            _5205 = heap_bab(_3982).Load(min(((_5145 < _3993) ? 1760u : _5145), 2147483584u));
                            _5206 = heap_bab(_3982).Load(min(((_5155 < _3993) ? 1764u : _5155), 2147483584u));
                            _5207 = heap_bab(_3982).Load(min(((_5165 < _3993) ? 1768u : _5165), 2147483584u));
                            _5208 = heap_bab(_3982).Load(min(((_5175 < _3993) ? 1772u : _5175), 2147483584u));
                            _5209 = heap_bab(_3982).Load(min(((_5185 < _3993) ? 1776u : _5185), 2147483584u));
                            _5210 = heap_bab(_3982).Load(min(((_5195 < _3993) ? 1780u : _5195), 2147483584u));
                        }
                        else
                        {
                            _5205 = 0u;
                            _5206 = 0u;
                            _5207 = 0u;
                            _5208 = 0u;
                            _5209 = 0u;
                            _5210 = 0u;
                        }
                        float _5211 = asfloat(_5205);
                        precise float _5212 = _5211 * _5134;
                        float _5217 = asfloat(_5102);
                        float _5218 = _4789 ? (((_5211 == 0.0f) || (_5134 == 0.0f)) ? 0.0f : _5212) : _5217;
                        float _5219 = asfloat(_5206);
                        precise float _5220 = _5219 * _5139;
                        float _5225 = asfloat(_5103);
                        float _5226 = _4789 ? (((_5219 == 0.0f) || (_5139 == 0.0f)) ? 0.0f : _5220) : _5225;
                        float _5229 = asfloat(_5100);
                        float _5230 = _4789 ? mad(_5211, _1697, asfloat(_5208)) : _5229;
                        float _5233 = asfloat(_5101);
                        float _5234 = _4789 ? mad(_5219, _1701, asfloat(_5209)) : _5233;
                        float _5235 = asfloat(_5207);
                        float _5238 = _4789 ? mad(_5235, _1693, asfloat(_5210)) : _5107;
                        precise float _5239 = 1.2544000148773193359375f * _5218;
                        bool _5241 = _5218 == 0.0f;
                        float _5243 = _4789 ? (_5241 ? 0.0f : _5239) : 0.0f;
                        precise float _5244 = 1.2544000148773193359375f * _5226;
                        bool _5245 = _5226 == 0.0f;
                        float _5247 = _4789 ? (_5245 ? 0.0f : _5244) : 0.0f;
                        float _5249 = _4789 ? mad(_5218, _1245, _5230) : 0.0f;
                        uint _5250 = asuint(_5249);
                        float _5254 = _4789 ? mad(_5211, _5134, _5230) : _5229;
                        float _5256 = _4789 ? mad(_5219, _5139, _5234) : _5233;
                        precise float _5257 = 1.12000000476837158203125f * _5218;
                        float _5260 = _4789 ? (_5241 ? 0.0f : _5257) : _5115;
                        precise float _5261 = 1.12000000476837158203125f * _5226;
                        float _5263 = _4789 ? (_5245 ? 0.0f : _5261) : _5109;
                        uint _5284;
                        if (_4719)
                        {
                            _5284 = _4789 ? asuint(heap_tex2d(min(tbl_33, NULL_SLOT)).SampleLevel(_53, float2(_5249, _4789 ? mad(_5226, _1245, _5234) : 0.0f), 0.0f).x) : _5250;
                        }
                        else
                        {
                            _5284 = _5250;
                        }
                        precise float _5285 = 1.4049279689788818359375f * _5218;
                        float _5288 = _4789 ? (_5241 ? 0.0f : _5285) : 0.0f;
                        precise float _5290 = 1.4049279689788818359375f * _5226;
                        float _5292 = _4789 ? (_5245 ? 0.0f : _5290) : 0.0f;
                        float _5294 = _4789 ? mad(_5260, _1245, _5254) : 0.0f;
                        uint _5295 = asuint(_5294);
                        float _5299 = _4789 ? mad(1.12000000476837158203125f, _5226, _5256) : _5233;
                        float _5301 = _4789 ? mad(1.12000000476837158203125f, _5218, _5254) : _5229;
                        precise float _5302 = 1.57351934909820556640625f * _5218;
                        float _5305 = _4789 ? (_5241 ? 0.0f : _5302) : 0.0f;
                        uint _5306 = asuint(_5305);
                        precise float _5307 = 1.57351934909820556640625f * _5226;
                        float _5309 = _4789 ? (_5245 ? 0.0f : _5307) : 0.0f;
                        uint _5310 = asuint(_5309);
                        uint _5330;
                        if (_4719)
                        {
                            _5330 = _4789 ? asuint(heap_tex2d(min(tbl_33, NULL_SLOT)).SampleLevel(_53, float2(_5294, _4789 ? mad(_5263, _1245, _5256) : 0.0f), 0.0f).x) : _5295;
                        }
                        else
                        {
                            _5330 = _5295;
                        }
                        float _5334 = _4789 ? mad(_5243, _1245, _5301) : 0.0f;
                        uint _5335 = asuint(_5334);
                        float _5337 = _4789 ? mad(1.2544000148773193359375f, _5226, _5299) : _5233;
                        float _5339 = _4789 ? mad(1.2544000148773193359375f, _5218, _5301) : _5229;
                        uint _5359;
                        if (_4719)
                        {
                            _5359 = _4789 ? asuint(heap_tex2d(min(tbl_33, NULL_SLOT)).SampleLevel(_53, float2(_5334, _4789 ? mad(_5247, _1245, _5299) : 0.0f), 0.0f).x) : _5335;
                        }
                        else
                        {
                            _5359 = _5335;
                        }
                        float _5363 = _4789 ? mad(_5288, _1245, _5339) : 0.0f;
                        uint _5364 = asuint(_5363);
                        float _5366 = _4789 ? mad(1.2544000148773193359375f, _5263, _5337) : _5233;
                        float _5368 = _4789 ? mad(1.2544000148773193359375f, _5260, _5339) : _5229;
                        precise float _5369 = 1.7623417377471923828125f * _5218;
                        precise float _5373 = 1.7623417377471923828125f * _5226;
                        uint _5395;
                        if (_4719)
                        {
                            _5395 = _4789 ? asuint(heap_tex2d(min(tbl_33, NULL_SLOT)).SampleLevel(_53, float2(_5363, _4789 ? mad(_5292, _1245, _5337) : 0.0f), 0.0f).x) : _5364;
                        }
                        else
                        {
                            _5395 = _5364;
                        }
                        float _5397 = _4789 ? mad(_5309, _1245, _5366) : 0.0f;
                        uint _5398 = asuint(_5397);
                        float _5400 = _4789 ? mad(_5305, _1245, _5368) : 0.0f;
                        uint _5401 = asuint(_5400);
                        float _5403 = _4789 ? mad(1.2544000148773193359375f, _5243, _5368) : _5229;
                        float _5405 = _4789 ? mad(1.2544000148773193359375f, _5247, _5366) : _5233;
                        precise float _5406 = 1.97382271289825439453125f * _5218;
                        precise float _5410 = 1.97382271289825439453125f * _5226;
                        uint _5432;
                        if (_4719)
                        {
                            _5432 = _4789 ? asuint(heap_tex2d(min(tbl_33, NULL_SLOT)).SampleLevel(_53, float2(_5400, _5397), 0.0f).x) : _5401;
                        }
                        else
                        {
                            _5432 = _5401;
                        }
                        float _5434 = _4789 ? mad(_4789 ? (_5241 ? 0.0f : _5369) : _5115, _1245, _5403) : _5115;
                        uint _5435 = asuint(_5434);
                        float _5439 = _4789 ? mad(1.2544000148773193359375f, _5292, _5405) : _5233;
                        float _5441 = _4789 ? mad(1.2544000148773193359375f, _5288, _5403) : _5229;
                        precise float _5442 = 2.210681438446044921875f * _5218;
                        precise float _5446 = 2.210681438446044921875f * _5226;
                        uint _5468;
                        if (_4719)
                        {
                            _5468 = _4789 ? asuint(heap_tex2d(min(tbl_33, NULL_SLOT)).SampleLevel(_53, float2(_5434, _4789 ? mad(_4789 ? (_5245 ? 0.0f : _5373) : _5109, _1245, _5405) : _5109), 0.0f).x) : _5435;
                        }
                        else
                        {
                            _5468 = _5435;
                        }
                        float _5472 = _4789 ? mad(_4789 ? (_5241 ? 0.0f : _5406) : 0.0f, _1245, _5441) : _5109;
                        uint _5473 = asuint(_5472);
                        uint _5497;
                        if (_4719)
                        {
                            _5497 = _4789 ? asuint(heap_tex2d(min(tbl_33, NULL_SLOT)).SampleLevel(_53, float2(_5472, _4789 ? mad(_4789 ? (_5245 ? 0.0f : _5410) : 0.0f, _1245, _5439) : 0.0f), 0.0f).x) : _5473;
                        }
                        else
                        {
                            _5497 = _5473;
                        }
                        float _5499 = _4789 ? mad(_4789 ? (_5241 ? 0.0f : _5442) : _5217, _1245, _4789 ? mad(1.2544000148773193359375f, _5305, _5441) : _5229) : _5229;
                        uint _5500 = asuint(_5499);
                        uint _5522;
                        if (_4719)
                        {
                            _5522 = _4789 ? asuint(heap_tex2d(min(tbl_33, NULL_SLOT)).SampleLevel(_53, float2(_5499, _4789 ? mad(_4789 ? (_5245 ? 0.0f : _5446) : _5225, _1245, _4789 ? mad(1.2544000148773193359375f, _5309, _5439) : _5233) : _5233), 0.0f).x) : _5500;
                        }
                        else
                        {
                            _5522 = _5500;
                        }
                        precise float _5523 = _5235 * _5144;
                        float _5528 = _4789 ? (((_5235 == 0.0f) || (_5144 == 0.0f)) ? 0.0f : _5523) : _5233;
                        float _5530 = _4789 ? mad(_5528, _1245, _5238) : _5217;
                        float _5533 = _4789 ? mad(_5235, _5144, _5238) : _5107;
                        precise float _5534 = 1.12000000476837158203125f * _5528;
                        bool _5535 = _5528 == 0.0f;
                        float _5537 = _4789 ? (_5535 ? 0.0f : _5534) : _5104;
                        precise float _5538 = 1.2544000148773193359375f * _5528;
                        float _5540 = _4789 ? (_5535 ? 0.0f : _5538) : 0.0f;
                        precise float _5542 = 1.4049279689788818359375f * _5528;
                        float _5544 = _4789 ? (_5535 ? 0.0f : _5542) : 0.0f;
                        precise float _5546 = 1.57351934909820556640625f * _5528;
                        float _5548 = _4789 ? (_5535 ? 0.0f : _5546) : 0.0f;
                        float _5551 = _4789 ? mad(_5537, _1245, _5533) : _5225;
                        uint _5552 = asuint(_5551);
                        float _5554 = _4789 ? mad(1.12000000476837158203125f, _5528, _5533) : _5107;
                        float _5555 = asfloat(_5284);
                        float _5560 = _4789 ? mad(1.2544000148773193359375f, _5528, _5554) : _5107;
                        float _5569 = asfloat(_5359);
                        float _5574 = _4789 ? mad(1.2544000148773193359375f, _5537, _5560) : _5107;
                        float _5575 = asfloat(_4789 ? (((asfloat(_5330) > _5551) && _4788) ? 0u : 1065353216u) : _5552);
                        float _5576 = asfloat(_4789 ? (((_5555 > _5530) && _4788) ? 0u : 1065353216u) : asuint(_5530));
                        precise float _5577 = _5575 * _5576;
                        float _5582 = _4789 ? (((_5575 == 0.0f) || (_5576 == 0.0f)) ? 0.0f : _5577) : _5576;
                        uint _5583 = asuint(_5582);
                        precise float _5589 = 1.7623417377471923828125f * _5528;
                        float _5592 = asfloat(_4789 ? (((_5569 > (_4789 ? mad(_5540, _1245, _5554) : _5555)) && _4788) ? 0u : 1065353216u) : _5552);
                        precise float _5593 = _5592 * _5582;
                        float _5598 = _4789 ? (((_5592 == 0.0f) || (_5582 == 0.0f)) ? 0.0f : _5593) : _5104;
                        float _5605 = _4789 ? mad(1.2544000148773193359375f, _5540, _5574) : _5107;
                        float _5608 = asfloat(_4789 ? (((asfloat(_5395) > (_4789 ? mad(_5544, _1245, _5560) : _5555)) && _4788) ? 0u : 1065353216u) : _5583);
                        precise float _5609 = _5608 * _5598;
                        float _5614 = _4789 ? (((_5608 == 0.0f) || (_5598 == 0.0f)) ? 0.0f : _5609) : _5104;
                        float _5616 = _4789 ? mad(_4789 ? (_5535 ? 0.0f : _5589) : _5555, _1245, _5605) : _5592;
                        uint _5617 = asuint(_5616);
                        precise float _5618 = 1.97382271289825439453125f * _5528;
                        float _5620 = _4789 ? (_5535 ? 0.0f : _5618) : _5555;
                        uint _5621 = asuint(_5620);
                        float _5623 = _4789 ? mad(1.2544000148773193359375f, _5544, _5605) : _5107;
                        precise float _5627 = 2.210681438446044921875f * _5528;
                        float _5629 = _4789 ? (_5535 ? 0.0f : _5627) : _5233;
                        float _5632 = asfloat(_4789 ? (((asfloat(_5432) > (_4789 ? mad(_5548, _1245, _5574) : _5592)) && _4788) ? 0u : 1065353216u) : _5583);
                        precise float _5633 = _5632 * _5614;
                        float _5638 = _4789 ? (((_5632 == 0.0f) || (_5614 == 0.0f)) ? 0.0f : _5633) : _5104;
                        float _5640 = _4789 ? mad(_5620, _1245, _5623) : _5632;
                        float _5646 = asfloat(_5497);
                        float _5650 = asfloat(_4789 ? (((asfloat(_5468) > _5616) && _4788) ? 0u : 1065353216u) : _5468);
                        precise float _5651 = _5650 * _5638;
                        float _5656 = _4789 ? (((_5650 == 0.0f) || (_5638 == 0.0f)) ? 0.0f : _5651) : _5104;
                        float _5660 = asfloat(_5522);
                        precise float _5662 = _4300 - _4644;
                        float _5663 = _4789 ? _5662 : _5107;
                        precise float _5664 = _2146 - _4644;
                        float _5665 = _4789 ? _5664 : _4644;
                        float _5666 = asfloat(_4789 ? (((_5646 > _5640) && _4788) ? 0u : 1065353216u) : _5468);
                        precise float _5667 = _5666 * _5656;
                        float _5672 = _4789 ? (((_5666 == 0.0f) || (_5656 == 0.0f)) ? 0.0f : _5667) : _5104;
                        float _5676 = asfloat(_4789 ? (((_5660 > (_4789 ? mad(_5629, _1245, _4789 ? mad(1.2544000148773193359375f, _5548, _5623) : _5107) : _5107)) && _4788) ? 0u : 1065353216u) : _5468);
                        precise float _5677 = _5676 * _5672;
                        uint _5683 = asuint(_4789 ? (((_5676 == 0.0f) || (_5672 == 0.0f)) ? 0.0f : _5677) : _5646);
                        uint _5686 = (WaveGetLaneIndex() & 3u) << 1u;
                        uint _5690 = WaveGetLaneIndex() & 4294967292u;
                        uint _5693 = WaveReadLaneAt(_5683, _5690 | ((27u >> _5686) & 3u));
                        float _5695 = asfloat(_4789 ? _5693 : _5683);
                        float _5697 = _4789 ? mad(_5676, _5672, _5695) : _5695;
                        uint _5698 = asuint(_5697);
                        precise float _5699 = 1.0f / _5663;
                        uint _5701 = asuint(_4789 ? _5699 : _5104);
                        uint _5706 = WaveReadLaneAt(_5698, _5690 | ((78u >> _5686) & 3u));
                        float _5708 = asfloat(_4789 ? _5706 : _5468);
                        precise float _5709 = _5697 + _5708;
                        float _5710 = _4789 ? _5709 : _5708;
                        uint _5712 = _4789 ? (2147483647u & _5701) : _5698;
                        uint _5714 = (_5701 >> 23u) & 255u;
                        bool _5718 = _5714 == 255u;
                        bool _5719 = (_5701 & 8388607u) == 0u;
                        uint _5724 = _5718 ? 9u : ((_5714 == 0u) ? (_5719 ? 6u : 7u) : 8u);
                        precise float _5735 = 0.25f * _5710;
                        float _5738 = _4789 ? ((_5710 == 0.0f) ? 0.0f : _5735) : _5708;
                        float _5744 = _4789 ? clamp(mad(_5738, _5738, 1.0f), 0.0f, 1.0f) : _5708;
                        float _5746 = asfloat(_4789 ? (((((516u >> (((!_5719) && _5718) ? uint((_5701 & 4194304u) != 0u) : (((_5701 >> 31u) != 0u) ? (11u - _5724) : _5724))) & 1u) != 0u) && _4788) ? _5712 : _5701) : _5701);
                        precise float _5747 = _5746 * _5665;
                        precise float _5754 = (-1.0f) + _5744;
                        float _5755 = _4789 ? _5754 : _4644;
                        float _5758 = _4789 ? mad(_4789 ? clamp(((_5746 == 0.0f) || (_5665 == 0.0f)) ? 0.0f : _5747, 0.0f, 1.0f) : _5746, _5755, 1.0f) : _5746;
                        uint _5759 = _1031 ? 1065353216u : asuint(_5755);
                        uint _5769 = tbl_34;
                        bool _5771 = (_5769 >> 31u) != 0u;
                        uint _5787 = (uint2(_1713, heap_bab(min((_5771 ? HEAP_VIEW_SLOT : _5769), NULL_SLOT)).Load(((min(((_5771 ? (_5769 << 4u) : 0u) + 224u), 2147483584u) >> 2u) + 1u) << 2u))).y;
                        uint _5861;
                        uint _5862;
                        if ((_5787 & 1u) == 0u)
                        {
                            _5861 = _5759;
                            _5862 = asuint(_5744);
                        }
                        else
                        {
                            uint _5793 = 68u + _755;
                            float _5800 = asfloat(heap_bab(_744).Load(min(((_5793 < _755) ? 68u : _5793), 2147483584u)));
                            uint _5801 = 72u + _755;
                            float _5808 = asfloat(heap_bab(_744).Load(min(((_5801 < _755) ? 72u : _5801), 2147483584u)));
                            precise float _5809 = _5800 * _228;
                            float _5814 = _1031 ? (((_5800 == 0.0f) || _1545) ? 0.0f : _5809) : asfloat(_5759);
                            uint _5815 = asuint(_5814);
                            precise float _5816 = _5808 * _232;
                            float _5820 = _1031 ? (((_5808 == 0.0f) || _1553) ? 0.0f : _5816) : _5744;
                            uint _5821 = asuint(_5820);
                            uint _5826 = (1u & (~(_5787 >> 2u))) & 31u;
                            uint _5830 = _1031 ? ((_1031 ? uint(_5820) : _5821) >> _5826) : _5821;
                            uint _5848 = _1031 ? asuint(heap_tex2d(min(tbl_35, NULL_SLOT)).Load(int3(uint2(_1031 ? ((_1031 ? uint(_5814) : _5815) >> _5826) : _5815, _5830), 0u)).x) : _5815;
                            float _5851 = asfloat(_5848);
                            float _5852 = _1031 ? float(_5848 & 255u) : _5851;
                            precise float _5853 = 0.0039215688593685626983642578125f * _5852;
                            float _5857 = _1031 ? ((_5852 == 0.0f) ? 0.0f : _5853) : _5851;
                            precise float _5858 = _5857 * _5857;
                            _5861 = asuint(_1031 ? _5858 : _5851);
                            _5862 = _5830;
                        }
                        precise float _5863 = _4287 * _4178;
                        float _5869 = _1031 ? clamp(((_4287 == 0.0f) || (_4178 == 0.0f)) ? 0.0f : _5863, 0.0f, 1.0f) : _5629;
                        float _5873 = _1031 ? mad(_4523, 0.60000002384185791015625f, -0.300000011920928955078125f) : _5640;
                        precise float _5874 = _1879 * _2202;
                        bool _5876 = _2202 == 0.0f;
                        float _5879 = _1031 ? (((_1879 == 0.0f) || _5876) ? 0.0f : _5874) : _4178;
                        precise float _5880 = _1888 * _2202;
                        float _5884 = _1031 ? (((_1888 == 0.0f) || _5876) ? 0.0f : _5880) : _4523;
                        uint _5885 = asuint(_5884);
                        precise float _5886 = _1897 * _2202;
                        float _5890 = _1031 ? (((_1897 == 0.0f) || _5876) ? 0.0f : _5886) : _2142;
                        precise float _5891 = _1199 * _1199;
                        bool _5893 = asuint(_1911.y) != 0u;
                        precise float _5894 = _4626 - _4509;
                        float _5895 = asfloat(_5862);
                        float _5896 = _1031 ? _5894 : _5895;
                        precise float _5897 = _2106 * _5890;
                        bool _5898 = _2106 == 0.0f;
                        float _5902 = _1031 ? ((_5898 || (_5890 == 0.0f)) ? 0.0f : _5897) : _2142;
                        precise float _5906 = _4626 - _4651;
                        float _5908 = _1031 ? _5906 : asfloat(_5712);
                        precise float _5909 = _4626 - _4641;
                        float _5910 = _1031 ? _5909 : _5663;
                        precise float _5911 = (-0.0f) - _4693;
                        float _5913 = _1031 ? mad(_5911, _4595, _1031 ? ((_4679 == 0.0f) ? 0.0f : _4694) : _4678) : _4678;
                        float _5915 = _1031 ? mad(_5911, _4606, _1031 ? ((_4688 == 0.0f) ? 0.0f : _4699) : _4702) : _4702;
                        float _5917 = _1031 ? mad(_1206, _1206, _1031 ? mad(_1222, _1222, _1031 ? _5891 : _5660) : _5660) : _5660;
                        uint _5927 = tbl_36;
                        bool _5929 = (_5927 >> 31u) != 0u;
                        uint _5932 = _5929 ? (_5927 << 4u) : 0u;
                        uint _5933 = min((_5929 ? HEAP_VIEW_SLOT : _5927), NULL_SLOT);
                        uint _5938 = min((_5932 + 32u), 2147483584u) >> 2u;
                        float3 _5948 = asfloat(uint3(heap_bab(_5933).Load((_5938) << 2u), heap_bab(_5933).Load((_5938 + 1u) << 2u), heap_bab(_5933).Load((_5938 + 2u) << 2u)));
                        float _5949 = _5948.x;
                        float _5950 = _5948.y;
                        float _5951 = _5948.z;
                        float4 _5959 = asfloat(uint4(_1713, _1713, _1713, heap_bab(_5933).Load(((min((_5932 + 48u), 2147483584u) >> 2u) + 3u) << 2u)));
                        float _5960 = _5959.w;
                        uint _5964 = min((_5932 + 128u), 2147483584u) >> 2u;
                        float4 _5972 = asfloat(uint4(_1713, _1713, heap_bab(_5933).Load((_5964 + 2u) << 2u), heap_bab(_5933).Load((_5964 + 3u) << 2u)));
                        uint _5988 = min((_5932 + 448u), 2147483584u) >> 2u;
                        float3 _5996 = asfloat(uint3(_1713, heap_bab(_5933).Load((_5988 + 1u) << 2u), heap_bab(_5933).Load((_5988 + 2u) << 2u)));
                        precise float _6001 = _2106 * _5879;
                        float _6005 = _1031 ? ((_5898 || (_5879 == 0.0f)) ? 0.0f : _6001) : 0.0f;
                        uint _6009 = min((_5932 + 560u), 2147483584u) >> 2u;
                        float4 _6022 = asfloat(uint4(heap_bab(_5933).Load((_6009) << 2u), heap_bab(_5933).Load((_6009 + 1u) << 2u), heap_bab(_5933).Load((_6009 + 2u) << 2u), heap_bab(_5933).Load((_6009 + 3u) << 2u)));
                        float _6023 = _6022.x;
                        float _6024 = _6022.y;
                        float _6025 = _6022.z;
                        float _6026 = _6022.w;
                        float4 _6034 = asfloat(uint4(_1713, _1713, _1713, heap_bab(_142).Load(((min((_141 + 128u), 2147483584u) >> 2u) + 3u) << 2u)));
                        float _6035 = _6034.w;
                        uint _6039 = min((_141 + 368u), 2147483584u) >> 2u;
                        float3 _6049 = asfloat(uint3(heap_bab(_142).Load((_6039) << 2u), heap_bab(_142).Load((_6039 + 1u) << 2u), heap_bab(_142).Load((_6039 + 2u) << 2u)));
                        float _6050 = _6049.x;
                        float _6051 = _6049.y;
                        float _6052 = _6049.z;
                        precise float _6053 = _2106 * _5884;
                        float _6057 = _1031 ? ((_5898 || (_5884 == 0.0f)) ? 0.0f : _6053) : _4178;
                        float _6058 = asfloat(_1031 ? asuint(_2167.x) : _1021);
                        precise float _6059 = _6005 * _6058;
                        float _6064 = _1031 ? (((_6005 == 0.0f) || (_6058 == 0.0f)) ? 0.0f : _6059) : 0.0f;
                        uint _6067 = min((_2006 + 464u), 2147483584u) >> 2u;
                        float2 _6074 = asfloat(uint2(ld_8, ld_9));
                        float _6075 = _6074.x;
                        float _6076 = _6074.y;
                        float4 _6084 = asfloat(uint4(_1713, _1713, _1713, heap_bab(_2007).Load(((min((_2006 + 1872u), 2147483584u) >> 2u) + 3u) << 2u)));
                        float _6085 = _6084.w;
                        float3 _6094 = asfloat(uint3(_1713, _1713, heap_bab(_2007).Load(((min((_2006 + 1904u), 2147483584u) >> 2u) + 2u) << 2u)));
                        float _6095 = _6094.z;
                        float _6096 = asfloat(_1031 ? asuint(_2167.y) : 0u);
                        precise float _6097 = _6057 * _6096;
                        float _6102 = _1031 ? (((_6057 == 0.0f) || (_6096 == 0.0f)) ? 0.0f : _6097) : _6058;
                        float2 _6111 = asfloat(uint2(_1713, heap_bab(_2007).Load(((min((_2006 + 1936u), 2147483584u) >> 2u) + 1u) << 2u)));
                        float _6112 = _6111.y;
                        precise float _6113 = _1935 * _6064;
                        bool _6114 = _1935 == 0.0f;
                        uint _6119 = asuint(_1031 ? ((_6114 || (_6064 == 0.0f)) ? 0.0f : _6113) : 0.0f);
                        precise float _6120 = _1935 * _6102;
                        uint _6125 = asuint(_1031 ? ((_6114 || (_6102 == 0.0f)) ? 0.0f : _6120) : _6058);
                        bool _6126 = asuint(_5960) != 0u;
                        uint _6128 = _1031 ? uint(int(_5972.w)) : 0u;
                        precise float _6130 = 0.5f - asfloat(uint3(_1713, _1713, heap_bab(_5933).Load(((min((_5932 + 336u), 2147483584u) >> 2u) + 2u) << 2u))).z;
                        uint _6132 = asuint(_1031 ? _6130 : _4178);
                        bool _6133 = (asuint(_5996.z) & 2u) == 0u;
                        uint _6134 = WaveReadLaneFirst(_6128);
                        uint4 _6135 = WaveActiveBallot(_1031);
                        uint _6136 = _6135.x;
                        uint _6137 = _6135.y;
                        bool _6141 = _6136 != 0u;
                        bool _6143 = _6141 || (_6137 != 0u);
                        uint _6147 = WaveReadLaneAt(_6128, _6143 ? (_6141 ? firstbitlow(_6136) : (firstbitlow(_6137) + 32u)) : WaveGetLaneIndex());
                        _59[_177] = uint(_6143);
                        GroupMemoryBarrierWithGroupSync();
                        uint _6150 = _59[_172];
                        uint _6151 = _59[_179];
                        GroupMemoryBarrierWithGroupSync();
                        _59[_177] = _6143 ? _6147 : _6134;
                        GroupMemoryBarrierWithGroupSync();
                        uint _6152 = _59[_172];
                        uint _6153 = _59[_179];
                        GroupMemoryBarrierWithGroupSync();
                        uint _6159 = WaveReadLaneFirst(_6119);
                        uint4 _6160 = WaveActiveBallot(_1031);
                        uint _6161 = _6160.x;
                        uint _6162 = _6160.y;
                        bool _6166 = _6161 != 0u;
                        bool _6168 = _6166 || (_6162 != 0u);
                        uint _6172 = WaveReadLaneAt(_6119, _6168 ? (_6166 ? firstbitlow(_6161) : (firstbitlow(_6162) + 32u)) : WaveGetLaneIndex());
                        _59[_177] = uint(_6168);
                        GroupMemoryBarrierWithGroupSync();
                        uint _6175 = _59[_172];
                        uint _6176 = _59[_179];
                        GroupMemoryBarrierWithGroupSync();
                        _59[_177] = _6168 ? _6172 : _6159;
                        GroupMemoryBarrierWithGroupSync();
                        uint _6177 = _59[_172];
                        uint _6178 = _59[_179];
                        GroupMemoryBarrierWithGroupSync();
                        uint _6182 = (_6175 != 0u) ? _6177 : ((_6176 != 0u) ? _6178 : _6177);
                        uint _6186 = _1031 ? uint((asuint(_5996.y) != 0u) && _1030) : 0u;
                        uint _6187 = WaveReadLaneFirst(_6125);
                        uint4 _6188 = WaveActiveBallot(_1031);
                        uint _6189 = _6188.x;
                        uint _6190 = _6188.y;
                        bool _6194 = _6189 != 0u;
                        bool _6196 = _6194 || (_6190 != 0u);
                        uint _6200 = WaveReadLaneAt(_6125, _6196 ? (_6194 ? firstbitlow(_6189) : (firstbitlow(_6190) + 32u)) : WaveGetLaneIndex());
                        _59[_177] = uint(_6196);
                        GroupMemoryBarrierWithGroupSync();
                        uint _6203 = _59[_172];
                        uint _6204 = _59[_179];
                        GroupMemoryBarrierWithGroupSync();
                        _59[_177] = _6196 ? _6200 : _6187;
                        GroupMemoryBarrierWithGroupSync();
                        uint _6205 = _59[_172];
                        uint _6206 = _59[_179];
                        GroupMemoryBarrierWithGroupSync();
                        uint _6210 = (_6203 != 0u) ? _6205 : ((_6204 != 0u) ? _6206 : _6205);
                        uint _6213 = _1031 ? uint((asuint(_5972.z) != 0u) && _1030) : _5885;
                        uint _6215 = WaveReadLaneFirst(_6186);
                        uint4 _6216 = WaveActiveBallot(_1031);
                        uint _6217 = _6216.x;
                        uint _6218 = _6216.y;
                        bool _6222 = _6217 != 0u;
                        bool _6224 = _6222 || (_6218 != 0u);
                        uint _6228 = WaveReadLaneAt(_6186, _6224 ? (_6222 ? firstbitlow(_6217) : (firstbitlow(_6218) + 32u)) : WaveGetLaneIndex());
                        _59[_177] = uint(_6224);
                        GroupMemoryBarrierWithGroupSync();
                        uint _6231 = _59[_172];
                        uint _6232 = _59[_179];
                        GroupMemoryBarrierWithGroupSync();
                        _59[_177] = _6224 ? _6228 : _6215;
                        GroupMemoryBarrierWithGroupSync();
                        uint _6233 = _59[_172];
                        uint _6234 = _59[_179];
                        GroupMemoryBarrierWithGroupSync();
                        uint _6238 = (_6231 != 0u) ? _6233 : ((_6232 != 0u) ? _6234 : _6233);
                        float _6239 = asfloat(_1031 ? asuint(_2167.z) : 0u);
                        precise float _6240 = _5902 * _6239;
                        float _6245 = asfloat(_6186);
                        float _6246 = _1031 ? (((_5902 == 0.0f) || (_6239 == 0.0f)) ? 0.0f : _6240) : _6245;
                        precise float _6247 = (-1.0f) + _4693;
                        bool _6250 = 3.0f == _5960;
                        bool _6251 = _6095 > 0.0f;
                        precise float _6252 = _1935 * _6246;
                        uint _6257 = asuint(_1031 ? ((_6114 || (_6246 == 0.0f)) ? 0.0f : _6252) : _6245);
                        precise float _6258 = (-0.0f) - (_1031 ? _6247 : _6239);
                        float _6260 = _1031 ? mad(_6258, _4595, _1031 ? ((_4681 == 0.0f) ? 0.0f : _4704) : _4687) : _4687;
                        float _6262 = _1031 ? mad(_6258, _4606, _1031 ? ((_4684 == 0.0f) ? 0.0f : _4708) : _4166) : _4166;
                        precise float _6263 = _6076 * _232;
                        float _6267 = _1031 ? (((_6076 == 0.0f) || _1553) ? 0.0f : _6263) : _6239;
                        uint _6269 = WaveReadLaneFirst(_6213);
                        uint4 _6270 = WaveActiveBallot(_1031);
                        uint _6271 = _6270.x;
                        uint _6272 = _6270.y;
                        bool _6276 = _6271 != 0u;
                        bool _6278 = _6276 || (_6272 != 0u);
                        uint _6282 = WaveReadLaneAt(_6213, _6278 ? (_6276 ? firstbitlow(_6271) : (firstbitlow(_6272) + 32u)) : WaveGetLaneIndex());
                        _59[_177] = uint(_6278);
                        GroupMemoryBarrierWithGroupSync();
                        uint _6285 = _59[_172];
                        uint _6286 = _59[_179];
                        GroupMemoryBarrierWithGroupSync();
                        _59[_177] = _6278 ? _6282 : _6269;
                        GroupMemoryBarrierWithGroupSync();
                        uint _6287 = _59[_172];
                        uint _6288 = _59[_179];
                        GroupMemoryBarrierWithGroupSync();
                        uint _6292 = (_6285 != 0u) ? _6287 : ((_6286 != 0u) ? _6288 : _6287);
                        uint _6293 = WaveReadLaneFirst(_6257);
                        uint4 _6294 = WaveActiveBallot(_1031);
                        uint _6295 = _6294.x;
                        uint _6296 = _6294.y;
                        bool _6300 = _6295 != 0u;
                        bool _6302 = _6300 || (_6296 != 0u);
                        uint _6306 = WaveReadLaneAt(_6257, _6302 ? (_6300 ? firstbitlow(_6295) : (firstbitlow(_6296) + 32u)) : WaveGetLaneIndex());
                        _59[_177] = uint(_6302);
                        GroupMemoryBarrierWithGroupSync();
                        uint _6309 = _59[_172];
                        uint _6310 = _59[_179];
                        GroupMemoryBarrierWithGroupSync();
                        _59[_177] = _6302 ? _6306 : _6293;
                        GroupMemoryBarrierWithGroupSync();
                        uint _6311 = _59[_172];
                        uint _6312 = _59[_179];
                        GroupMemoryBarrierWithGroupSync();
                        uint _6316 = (_6309 != 0u) ? _6311 : ((_6310 != 0u) ? _6312 : _6311);
                        precise float _6317 = _6075 * _228;
                        float _6321 = _1031 ? (((_6075 == 0.0f) || _1545) ? 0.0f : _6317) : _6245;
                        uint _6323 = WaveReadLaneFirst(_6132);
                        uint4 _6324 = WaveActiveBallot(_1031);
                        uint _6325 = _6324.x;
                        uint _6326 = _6324.y;
                        bool _6330 = _6325 != 0u;
                        bool _6332 = _6330 || (_6326 != 0u);
                        uint _6336 = WaveReadLaneAt(_6132, _6332 ? (_6330 ? firstbitlow(_6325) : (firstbitlow(_6326) + 32u)) : WaveGetLaneIndex());
                        _59[_177] = uint(_6332);
                        GroupMemoryBarrierWithGroupSync();
                        uint _6339 = _59[_172];
                        uint _6340 = _59[_179];
                        GroupMemoryBarrierWithGroupSync();
                        _59[_177] = _6332 ? _6336 : _6323;
                        GroupMemoryBarrierWithGroupSync();
                        uint _6341 = _59[_172];
                        uint _6342 = _59[_179];
                        GroupMemoryBarrierWithGroupSync();
                        uint _6346 = (_6339 != 0u) ? _6341 : ((_6340 != 0u) ? _6342 : _6341);
                        uint _6348 = _1031 ? uint(_6267) : _5885;
                        float _6349 = asfloat(_1724);
                        bool _6350 = _1693 >= _6349;
                        uint _6353 = _1031 ? uint(_6321) : _6132;
                        bool _6357 = ((_6150 != 0u) ? _6152 : ((_6151 != 0u) ? _6153 : _6152)) == 3u;
                        uint _6362;
                        uint _6364;
                        uint _6366;
                        uint _6368;
                        uint _6370;
                        uint _6372;
                        uint _6374;
                        uint _6384;
                        uint _6386;
                        uint _6388;
                        uint _6390;
                        uint _6392;
                        uint _6394;
                        uint _6396;
                        _6362 = _851;
                        _6364 = _1031 ? 0u : _6119;
                        _6366 = _1031 ? 1065353216u : _6125;
                        _6368 = _1031 ? 0u : asuint(_6321);
                        _6370 = _1031 ? 0u : asuint(_6267);
                        _6372 = _1031 ? 1065353216u : asuint(_5902);
                        _6374 = _1031 ? 1065353216u : asuint(_4595);
                        _6384 = asuint(_5540);
                        _6386 = asuint(_5544);
                        _6388 = asuint(_5548);
                        _6390 = asuint(_5288);
                        _6392 = _5330;
                        _6394 = _5359;
                        _6396 = _5395;
                        uint _6385;
                        uint _6387;
                        uint _6389;
                        uint _6391;
                        uint _6393;
                        uint _6395;
                        uint _6397;
                        uint _6415;
                        uint _6417;
                        uint _6419;
                        uint _6421;
                        uint _6423;
                        uint _6431;
                        bool _6453;
                        bool _6573;
                        bool _6575;
                        bool _6577;
                        uint _6584;
                        bool _6598;
                        bool _6741;
                        uint _6381;
                        uint _6383;
                        uint _6399;
                        uint _6401;
                        uint _6403;
                        uint _6405;
                        uint _6407;
                        uint _6409;
                        uint _6411;
                        uint _6413;
                        uint _6425;
                        uint _6427;
                        uint _6429;
                        uint _6433;
                        uint _6435;
                        uint _6437;
                        uint _6439;
                        uint _6441;
                        uint _6443;
                        uint _6445;
                        uint _6447;
                        uint _6449;
                        uint _6451;
                        int _10582;
                        uint _10593;
                        uint _10595;
                        uint _10597;
                        uint _10599;
                        uint _10601;
                        uint _10603;
                        uint _10605;
                        uint _10607;
                        uint _10609;
                        bool _10611;
                        bool _10708;
                        uint _6358 = 0u;
                        uint _6360 = 0u;
                        uint _6376 = _4607;
                        uint _6378 = _4627;
                        uint _6380 = _5617;
                        uint _6382 = _5621;
                        uint _6398 = _5306;
                        uint _6400 = _5310;
                        uint _6402 = _5432;
                        uint _6404 = _5398;
                        uint _6406 = 0u;
                        uint _6408 = 0u;
                        uint _6410 = 0u;
                        uint _6412 = 0u;
                        uint _6414 = 0u;
                        uint _6416 = 0u;
                        uint _6418 = 0u;
                        uint _6420 = 0u;
                        uint _6422 = 0u;
                        uint _6424 = 0u;
                        uint _6426 = 0u;
                        uint _6428 = 0u;
                        uint _6430 = 0u;
                        uint _6432 = 0u;
                        uint _6434 = 0u;
                        uint _6436 = 0u;
                        uint _6438 = 0u;
                        uint _6440 = 0u;
                        uint _6442 = 0u;
                        uint _6444 = 0u;
                        uint _6446 = 0u;
                        uint _6448 = 0u;
                        uint _6450 = 0u;
                        bool _6452 = _1030;
                        bool _6454 = _1030;
                        uint _6361;
                        uint _6377;
                        uint _6379;
                        float _6482;
                        float _6512;
                        float _6525;
                        float _6556;
                        float _6557;
                        float _6559;
                        bool _6560;
                        uint _6563;
                        bool _6564;
                        bool _6571;
                        for (;;)
                        {
                            _6361 = _6360 + 1u;
                            bool _6456 = _6452 && _477;
                            float _6457 = float(int(_6360));
                            float _6458 = asfloat(_6378);
                            float _6459 = _6456 ? _6457 : _6458;
                            float _6461 = asfloat(_6376);
                            float _6462 = _6456 ? float(int(_6361)) : _6461;
                            bool _6463 = _6360 == 5u;
                            precise float _6464 = 1.6666667461395263671875f * _6459;
                            precise float _6469 = 1.6666667461395263671875f * _6462;
                            precise float _6477 = (-1.0f) + (_6456 ? exp2(_6456 ? ((_6462 == 0.0f) ? 0.0f : _6469) : _6461) : _6461);
                            float _6478 = _6456 ? _6477 : _6461;
                            _6377 = asuint(_6478);
                            precise float _6479 = 0.24249999225139617919921875f * _6478;
                            _6482 = (_6478 == 0.0f) ? 0.0f : _6479;
                            float _6483 = asfloat(_6380);
                            uint _6485 = asuint(_6456 ? _6482 : _6483);
                            uint _6486 = WaveReadLaneFirst(_6485);
                            uint4 _6487 = WaveActiveBallot(_6456);
                            uint _6488 = _6487.x;
                            uint _6489 = _6487.y;
                            bool _6493 = _6488 != 0u;
                            bool _6495 = _6493 || (_6489 != 0u);
                            uint _6499 = WaveReadLaneAt(_6485, _6495 ? (_6493 ? firstbitlow(_6488) : (firstbitlow(_6489) + 32u)) : WaveGetLaneIndex());
                            _59[_177] = uint(_6495);
                            GroupMemoryBarrierWithGroupSync();
                            uint _6502 = _59[_172];
                            uint _6503 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            _59[_177] = _6495 ? _6499 : _6486;
                            GroupMemoryBarrierWithGroupSync();
                            uint _6504 = _59[_172];
                            uint _6505 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            uint _6509 = (_6502 != 0u) ? _6504 : ((_6503 != 0u) ? _6505 : _6504);
                            precise float _6510 = (-1.0f) + (_6456 ? exp2(_6456 ? ((_6459 == 0.0f) ? 0.0f : _6464) : _6458) : _6458);
                            float _6511 = _6456 ? _6510 : _6483;
                            _6512 = asfloat(_6509);
                            uint _6514 = _6509 | _1213;
                            uint _6521 = asuint(_6456 ? (((_6514 & 2147483647u) == 0u) ? asfloat(_6514) : min(_6512, _1212)) : asfloat(_6382));
                            precise float _6522 = 0.24249999225139617919921875f * _6511;
                            _6525 = _6456 ? ((_6511 == 0.0f) ? 0.0f : _6522) : _6458;
                            _6379 = asuint(_6525);
                            bool _6526 = _6463 && _6452;
                            uint _6529 = WaveReadLaneFirst(_6379);
                            uint4 _6530 = WaveActiveBallot(_6456);
                            uint _6531 = _6530.x;
                            uint _6532 = _6530.y;
                            bool _6536 = _6531 != 0u;
                            bool _6538 = _6536 || (_6532 != 0u);
                            uint _6542 = WaveReadLaneAt(_6379, _6538 ? (_6536 ? firstbitlow(_6531) : (firstbitlow(_6532) + 32u)) : WaveGetLaneIndex());
                            _59[_177] = uint(_6538);
                            GroupMemoryBarrierWithGroupSync();
                            uint _6545 = _59[_172];
                            uint _6546 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            _59[_177] = _6538 ? _6542 : _6529;
                            GroupMemoryBarrierWithGroupSync();
                            uint _6547 = _59[_172];
                            uint _6548 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            float _6553 = asfloat(_6456 ? (_6526 ? _1213 : _6521) : _6521);
                            _6556 = _6456 ? mad(-0.24249999225139617919921875f, _6511, _6553) : _6553;
                            _6557 = asfloat((_6545 != 0u) ? _6547 : ((_6546 != 0u) ? _6548 : _6547));
                            _6559 = _6456 ? mad(_6556, _1245, _6557) : _6483;
                            _6560 = _6559 > _1212;
                            bool _6561 = _6560 && _6452;
                            _6563 = (_6561 && _477) ? 4294967295u : _6398;
                            _6564 = _6454 ? _6561 : true;
                            _59[_177] = uint(WaveActiveAnyTrue(!_6564));
                            GroupMemoryBarrierWithGroupSync();
                            uint _6568 = _59[_172];
                            uint _6569 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            _6571 = (_6568 | _6569) == 0u;
                            if (_6571)
                            {
                                _10708 = false;
                                _10582 = 0;
                                _10593 = _1713;
                                _10595 = _1713;
                                _10597 = _1713;
                                _10599 = _1713;
                                _10601 = _1713;
                                _10603 = _1713;
                                _10605 = _1713;
                                _10607 = _1713;
                                _10609 = _1713;
                                _10611 = _10713;
                                break;
                            }
                            float _6572 = asfloat(_6374);
                            _6573 = 0.0f == _6572;
                            float _6574 = asfloat(_6372);
                            _6575 = 0.0f == _6574;
                            float _6576 = asfloat(_6366);
                            _6577 = 0.0f == _6576;
                            bool _6578 = _6560 ? false : _6452;
                            bool _6579 = _6454 && _6578;
                            _6584 = ((_6577 && (_6575 && (_6573 && _6579))) && _477) ? 4294967295u : _6563;
                            _59[_177] = uint(WaveActiveAnyTrue(!(_6577 ? (_6575 ? (_6573 ? (_6454 ? _6452 : true) : _6564) : _6564) : _6564)));
                            GroupMemoryBarrierWithGroupSync();
                            uint _6592 = _59[_172];
                            uint _6593 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            if ((_6592 | _6593) == 0u)
                            {
                                _10708 = false;
                                _10582 = 1;
                                _10593 = _1713;
                                _10595 = _1713;
                                _10597 = _1713;
                                _10599 = _1713;
                                _10601 = _1713;
                                _10603 = _1713;
                                _10605 = _1713;
                                _10607 = _1713;
                                _10609 = _6584;
                                _10611 = _10713;
                                break;
                            }
                            _6453 = _6577 ? (_6575 ? (_6573 ? false : _6579) : _6579) : _6579;
                            _6598 = _6453 && _477;
                            float _6600 = asfloat(_6414);
                            float _6601 = _6598 ? mad(_6559, _1235, _1693) : _6600;
                            float _6605 = _6598 ? mad(_6559, _1227, _1697) : asfloat(_6584);
                            float _6608 = _6598 ? mad(_6559, _1231, _1701) : asfloat(_6400);
                            uint _6609 = _6598 ? 1065353216u : _6384;
                            precise float _6610 = _6349 - _6601;
                            float _6612 = _6598 ? _6610 : asfloat(_6408);
                            uint _6613 = asuint(_6612);
                            float _6617 = ((_6613 & 2147483647u) == 0u) ? 0.0f : max(0.0f, _6612);
                            float _6619 = _6598 ? _6617 : asfloat(_6396);
                            bool _6623 = _6454 && (_6560 ? false : (_6452 && (_5893 ? _1022 : true)));
                            uint _6645;
                            if (_6577 ? (_6575 ? (_6573 ? false : _6623) : _6623) : _6623)
                            {
                                _6645 = _6609;
                            }
                            else
                            {
                                precise float _6627 = _1914 * _6619;
                                float _6632 = asfloat(_6609);
                                float _6633 = _6598 ? (((_1914 == 0.0f) || (_6619 == 0.0f)) ? 0.0f : _6627) : _6632;
                                uint _6636 = 1065353216u | asuint(_6633);
                                _6645 = asuint(_6598 ? mad(_6598 ? (((_6636 & 2147483647u) == 0u) ? asfloat(_6636) : min(1.0f, _6633)) : _6632, _1915, 1.0f) : _6632);
                            }
                            precise float _6646 = _6605 - _6050;
                            float _6647 = asfloat(_6386);
                            float _6648 = _6598 ? _6646 : _6647;
                            precise float _6649 = _6608 - _6051;
                            float _6650 = asfloat(_6388);
                            float _6651 = _6598 ? _6649 : _6650;
                            float _6652 = asfloat(_6645);
                            precise float _6653 = _1921 * _6652;
                            float _6658 = asfloat(_6392);
                            float _6659 = _6598 ? (((_1921 == 0.0f) || (_6652 == 0.0f)) ? 0.0f : _6653) : _6658;
                            precise float _6660 = 1.0f - _6619;
                            float _6662 = asfloat(_6406);
                            float _6663 = _6598 ? clamp(_6660, 0.0f, 1.0f) : _6662;
                            precise float _6665 = _6052 * _6648;
                            bool _6666 = _6052 == 0.0f;
                            float _6671 = _6598 ? ((_6666 || (_6648 == 0.0f)) ? 0.0f : _6665) : asfloat(_6402);
                            uint _6672 = asuint(_6671);
                            precise float _6673 = _6052 * _6651;
                            float _6678 = _6598 ? ((_6666 || (_6651 == 0.0f)) ? 0.0f : _6673) : asfloat(_6404);
                            uint _6679 = asuint(_6678);
                            precise float _6680 = _6659 * _3759;
                            bool _6681 = _6659 == 0.0f;
                            float _6684 = _6598 ? ((_6681 || _3943) ? 0.0f : _6680) : _6652;
                            precise float _6685 = _6659 * _3748;
                            float _6688 = _6598 ? ((_6681 || _3879) ? 0.0f : _6685) : _6647;
                            precise float _6689 = _6659 * _3770;
                            float _6692 = _6598 ? ((_6681 || _3886) ? 0.0f : _6689) : _6650;
                            float _6694 = asfloat(_6394);
                            float _6697 = asfloat(_6410);
                            precise float _6699 = _6659 * _3768;
                            float _6703 = asfloat(_6390);
                            float _6704 = _6598 ? ((_6681 || (_3768 == 0.0f)) ? 0.0f : _6699) : _6703;
                            precise float _6705 = _6663 * _1822;
                            precise float _6712 = 1.0f - abs(_6598 ? mad(_6671, 2.0f, -1.0f) : _6694);
                            float _6714 = _6598 ? _6712 : asfloat(_6416);
                            uint _6715 = asuint(_6714);
                            precise float _6717 = 1.0f - abs(_6598 ? mad(_6678, 2.0f, -1.0f) : _6697);
                            float _6718 = _6598 ? _6717 : _6697;
                            precise float _6720 = _6659 * _3757;
                            float _6724 = _6598 ? ((_6681 || (_3757 == 0.0f)) ? 0.0f : _6720) : _6694;
                            precise float _6725 = _6659 * _3779;
                            float _6729 = _6598 ? ((_6681 || (_3779 == 0.0f)) ? 0.0f : _6725) : _6658;
                            uint _6731 = _6715 | asuint(_6718);
                            precise float _6736 = (((_6731 & 2147483647u) == 0u) ? asfloat(_6731) : min(_6714, _6718)) * 4.0f;
                            float _6738 = _6598 ? clamp(_6736, 0.0f, 1.0f) : _6697;
                            bool _6740 = 0.0f < _6738;
                            _6741 = !_6452;
                            bool _6743 = _6454 ? (_6560 || _6741) : true;
                            bool _6746 = _6577 ? (_6575 ? (_6573 || _6743) : _6743) : _6743;
                            bool _6749 = !((_6740 ? _6746 : true) || _476);
                            bool _6750 = WaveActiveAnyTrue(_6749);
                            bool _6754 = (_6740 && _6453) && _6749;
                            precise float _6755 = 3.1875f * _6738;
                            bool _6757 = _6738 == 0.0f;
                            float _6759 = asfloat(_6598 ? 0u : _6412);
                            float _6760 = _6754 ? (_6757 ? 0.0f : _6755) : _6759;
                            uint _6784;
                            uint _6785;
                            if (!(!_6750))
                            {
                                float4 _6776 = heap_tex2d(min(tbl_37, NULL_SLOT)).SampleLevel(_53, float2(_6671, _6678), 0.0f);
                                _6784 = _6754 ? asuint(_6776.x) : _6672;
                                _6785 = _6754 ? asuint(_6776.y) : _6679;
                            }
                            else
                            {
                                _6784 = _6672;
                                _6785 = _6679;
                            }
                            float _6786 = asfloat(_6784);
                            precise float _6787 = _6786 * _6738;
                            float _6792 = _6754 ? (((_6786 == 0.0f) || _6757) ? 0.0f : _6787) : asfloat(_6598 ? 0u : _6715);
                            float _6793 = asfloat(_6785);
                            precise float _6794 = _6760 * _6793;
                            float _6799 = _6754 ? (((_6760 == 0.0f) || (_6793 == 0.0f)) ? 0.0f : _6794) : _6759;
                            precise float _6801 = 1.0f / _6799;
                            float _6802 = _6598 ? _6801 : _6786;
                            precise float _6803 = _6619 - _6799;
                            float _6804 = _6598 ? _6803 : _6793;
                            precise float _6805 = _3961 - _6692;
                            precise float _6807 = _3968 - _6729;
                            float _6808 = asfloat(_6418);
                            float _6809 = _6598 ? _6807 : _6808;
                            uint _6811 = _6598 ? 0u : asuint(_6799);
                            precise float _6812 = _6804 * _6802;
                            float _6817 = _6598 ? (((_6804 == 0.0f) || (_6802 == 0.0f)) ? 0.0f : _6812) : _6786;
                            precise float _6818 = _3957 - _6684;
                            precise float _6820 = 1.5f * _6817;
                            precise float _6825 = (-0.0f) - (_6598 ? clamp((_6817 == 0.0f) ? 0.0f : _6820, 0.0f, 1.0f) : _6786);
                            precise float _6828 = (_6598 ? mad(_6825, _6792, _6792) : _6792) + (_6598 ? (((_6663 == 0.0f) || (_1822 == 0.0f)) ? 0.0f : _6705) : _6662);
                            float _6829 = _6598 ? _6828 : _6786;
                            precise float _6830 = _3959 - _6688;
                            precise float _6832 = _3966 - _6724;
                            float _6833 = _6598 ? _6832 : _6792;
                            float _6835 = asfloat(_3962);
                            precise float _6836 = _6829 * _6835;
                            float _6842 = _6598 ? clamp(((_6829 == 0.0f) || (_6835 == 0.0f)) ? 0.0f : _6836, 0.0f, 1.0f) : _6786;
                            float _6844 = _6598 ? mad(_6842, _6598 ? _6830 : _6662, _6688) : _6647;
                            uint _6845 = asuint(_6844);
                            float _6847 = _6598 ? mad(_6842, _6598 ? _6818 : _6793, _6684) : _6652;
                            uint _6848 = asuint(_6847);
                            float _6850 = _6598 ? mad(_6842, _6598 ? _6805 : _6697, _6692) : _6650;
                            uint _6851 = asuint(_6850);
                            precise float _6852 = _3964 - _6704;
                            float _6855 = _6598 ? mad(_6842, _6833, _6724) : _6694;
                            uint _6856 = asuint(_6855);
                            float _6858 = _6598 ? mad(_6842, _6809, _6729) : _6658;
                            uint _6859 = asuint(_6858);
                            float _6866 = (((_6848 | _6845) & 2147483647u) == 0u) ? asfloat(_6848 & _6845) : max(_6847, _6844);
                            uint _6868 = asuint(_6866);
                            float _6875 = _6598 ? ((((_6868 | _6851) & 2147483647u) == 0u) ? asfloat(_6868 & _6851) : max(_6866, _6850)) : _6697;
                            float _6877 = _6598 ? mad(_6842, _6598 ? _6852 : _6662, _6704) : _6703;
                            uint _6878 = asuint(_6877);
                            precise float _6879 = _4033 * _6875;
                            bool _6881 = _6875 == 0.0f;
                            float _6885 = _6598 ? clamp(((_4033 == 0.0f) || _6881) ? 0.0f : _6879, 0.0f, 1.0f) : _6793;
                            precise float _6886 = _6885 * _6885;
                            float _6887 = asfloat(_6420);
                            float _6888 = _6598 ? _6886 : _6887;
                            float _6891 = _6598 ? mad(_6888, _5896, _4509) : _6662;
                            float _6893 = _6598 ? mad(_6888, _5908, _4651) : _6793;
                            float _6895 = _6598 ? mad(_6888, _5910, _4641) : _6786;
                            bool _6899 = _6454 && (_6560 ? false : (_6452 && (_6126 ? _1022 : true)));
                            uint _7836;
                            uint _7837;
                            uint _7838;
                            uint _7839;
                            uint _7840;
                            uint _7841;
                            uint _7842;
                            uint _7843;
                            uint _7844;
                            uint _7845;
                            uint _7846;
                            if (_6577 ? (_6575 ? (_6573 ? false : _6899) : _6899) : _6899)
                            {
                                _7836 = _6613;
                                _7837 = _6811;
                                _7838 = asuint(_6601);
                                _7839 = asuint(_6833);
                                _7840 = asuint(_6809);
                                _7841 = asuint(_6888);
                                _7842 = _6422;
                                _7843 = _6424;
                                _7844 = _6426;
                                _7845 = _6428;
                                _7846 = _6430;
                                _6433 = _6432;
                                _6435 = _6434;
                                _6437 = _6436;
                                _6439 = _6438;
                                _6441 = _6440;
                                _6443 = _6442;
                                _6445 = _6444;
                                _6447 = _6446;
                                _6449 = _6448;
                                _6451 = _6450;
                            }
                            else
                            {
                                uint _6906 = min((_5932 + 528u), 2147483584u) >> 2u;
                                float4 _6919 = asfloat(uint4(heap_bab(_5933).Load((_6906) << 2u), heap_bab(_5933).Load((_6906 + 1u) << 2u), heap_bab(_5933).Load((_6906 + 2u) << 2u), heap_bab(_5933).Load((_6906 + 3u) << 2u)));
                                float _6920 = _6919.x;
                                uint _6926 = min((_5932 + 544u), 2147483584u) >> 2u;
                                float4 _6939 = asfloat(uint4(heap_bab(_5933).Load((_6926) << 2u), heap_bab(_5933).Load((_6926 + 1u) << 2u), heap_bab(_5933).Load((_6926 + 2u) << 2u), heap_bab(_5933).Load((_6926 + 3u) << 2u)));
                                float _6940 = _6939.x;
                                precise float _6944 = 0.03125f * _6605;
                                float _6948 = asfloat(_6811);
                                precise float _6950 = 0.03125f * _6608;
                                float _6956 = _6598 ? trunc(_6598 ? ((_6605 == 0.0f) ? 0.0f : _6944) : _6948) : _6808;
                                float _6958 = _6598 ? trunc(_6598 ? ((_6608 == 0.0f) ? 0.0f : _6950) : _6792) : _6887;
                                precise float _6962 = _6605 - _1686;
                                float _6966 = _6598 ? float(int(uint(int((_1690 & 65535u) << 16u) >> int(16u)))) : asfloat(_6422);
                                precise float _6972 = _6608 - _1687;
                                float _6976 = _6598 ? float(int(uint(int((uint(int(_1690) >> int(16u)) & 65535u) << 16u) >> int(16u)))) : asfloat(_6424);
                                precise float _6981 = _6956 - _6966;
                                precise float _6983 = _6601 - _1688;
                                float _6984 = _6598 ? _6983 : _6600;
                                precise float _6987 = _6958 - _6976;
                                uint _6989 = 580u + _1962;
                                uint _6998 = 584u + _1962;
                                float _7009 = _6598 ? mad(32.0f, _6598 ? _6981 : _6808, _6598 ? mad(-32.0f, _6956, _6598 ? _6962 : _6948) : _6948) : _6948;
                                uint _7010 = _6598 ? 0u : asuint(_6966);
                                float _7012 = _6598 ? mad(32.0f, _6598 ? _6987 : _6887, _6598 ? mad(-32.0f, _6958, _6598 ? _6972 : _6792) : _6792) : _6792;
                                precise float _7013 = _6920 * _7009;
                                bool _7015 = _7009 == 0.0f;
                                precise float _7019 = _6940 * _7009;
                                precise float _7024 = _6023 * _7009;
                                float _7028 = asfloat(_6426);
                                uint _7030 = _6598 ? 0u : asuint(_6976);
                                float _7042 = _6598 ? mad(_6025, _6984, _6598 ? mad(_6024, _7012, _6598 ? (((_6023 == 0.0f) || _7015) ? 0.0f : _7024) : _7028) : _7028) : _7028;
                                precise float _7044 = _6919.w + (_6598 ? mad(_6919.z, _6984, _6598 ? mad(_6919.y, _7012, _6598 ? (((_6920 == 0.0f) || _7015) ? 0.0f : _7013) : _6808) : _6808) : _6808);
                                float _7045 = _6598 ? _7044 : _6808;
                                precise float _7046 = _6939.w + (_6598 ? mad(_6939.z, _6984, _6598 ? mad(_6939.y, _7012, _6598 ? (((_6940 == 0.0f) || _7015) ? 0.0f : _7019) : _6887) : _6887) : _6887);
                                float _7047 = _6598 ? _7046 : _6887;
                                uint _7048 = asuint(_7047);
                                precise float _7049 = _6026 + _7042;
                                float _7051 = _6598 ? _7049 : asfloat(_6430);
                                uint _7053 = _6598 ? 0u : asuint(_7042);
                                float _7056 = _6598 ? mad(_7045, 2.0f, -1.0f) : asfloat(_6432);
                                uint _7057 = asuint(_7056);
                                float _7060 = _6598 ? mad(_7047, 2.0f, -1.0f) : asfloat(_6434);
                                uint _7061 = asuint(_7060);
                                bool _7063 = abs(_7056) > 1.0f;
                                bool _7065 = abs(_7060) > 1.0f;
                                uint _7067 = _6598 ? (2147483647u & _7057) : _7057;
                                uint _7069 = _6598 ? (2147483647u & _7061) : _7061;
                                bool _7073 = !((_7065 || (_7063 || _6746)) || _476);
                                bool _7074 = WaveActiveAnyTrue(_7073);
                                bool _7079 = (_7065 ? false : (_7063 ? false : _6453)) && _7073;
                                uint _7080 = _7079 ? 1065353216u : _7010;
                                uint _7107;
                                uint _7108;
                                uint _7109;
                                if (!(!_7074))
                                {
                                    float4 _7096 = heap_tex2d(min(tbl_38, NULL_SLOT)).SampleLevel(_51, float2(_7045, _7047), asfloat(_7080));
                                    _7107 = _7079 ? asuint(_7096.x) : _7010;
                                    _7108 = _7079 ? asuint(_7096.y) : _7030;
                                    _7109 = _7079 ? asuint(_7096.z) : _7053;
                                }
                                else
                                {
                                    _7107 = _7080;
                                    _7108 = _7030;
                                    _7109 = _7053;
                                }
                                float _7110 = asfloat(_7067);
                                float _7111 = asfloat(_7069);
                                precise float _7120 = (-0.89999997615814208984375f) + (_7079 ? ((((_7067 | _7069) & 2147483647u) == 0u) ? asfloat(_7067 & _7069) : max(_7110, _7111)) : _7045);
                                float _7122 = _7079 ? _7120 : _7045;
                                precise float _7123 = 10.0f * _7122;
                                float _7129 = _7079 ? clamp((_7122 == 0.0f) ? 0.0f : _7123, 0.0f, 1.0f) : asfloat(_6598 ? 1065353216u : _6428);
                                float _7131 = asfloat(_7108);
                                float _7132 = asfloat(_7107);
                                precise float _7133 = (-0.0f) - _7132;
                                float _7135 = _6598 ? mad(_7131, _7051, _7133) : _7122;
                                uint _7138 = min(_5932, 2147483584u) >> 2u;
                                float3 _7148 = asfloat(uint3(heap_bab(_5933).Load((_7138) << 2u), heap_bab(_5933).Load((_7138 + 1u) << 2u), heap_bab(_5933).Load((_7138 + 2u) << 2u)));
                                float _7149 = _7148.x;
                                float _7150 = _7148.y;
                                float _7151 = _7148.z;
                                uint _7154 = min((_5932 + 16u), 2147483584u) >> 2u;
                                float3 _7164 = asfloat(uint3(heap_bab(_5933).Load((_7154) << 2u), heap_bab(_5933).Load((_7154 + 1u) << 2u), heap_bab(_5933).Load((_7154 + 2u) << 2u)));
                                uint _7170 = min((_5932 + 144u), 2147483584u) >> 2u;
                                float3 _7180 = asfloat(uint3(heap_bab(_5933).Load((_7170) << 2u), heap_bab(_5933).Load((_7170 + 1u) << 2u), heap_bab(_5933).Load((_7170 + 2u) << 2u)));
                                uint _7186 = min((_5932 + 208u), 2147483584u) >> 2u;
                                float3 _7196 = asfloat(uint3(heap_bab(_5933).Load((_7186) << 2u), heap_bab(_5933).Load((_7186 + 1u) << 2u), heap_bab(_5933).Load((_7186 + 2u) << 2u)));
                                bool _7200 = _6133 && _1030;
                                uint _7202 = _6598 ? (_7200 ? _6238 : 0u) : _7048;
                                float _7207 = _6598 ? (((asuint(_7135) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _7135)) : _7122;
                                uint _7210 = _6598 ? (_7200 ? _6292 : 1u) : asuint(_7051);
                                float _7211 = asfloat(_7109);
                                uint _7213 = _7109 | asuint(_7207);
                                float _7218 = _6598 ? (((_7213 & 2147483647u) == 0u) ? asfloat(_7213) : min(_7211, _7207)) : _7122;
                                uint _7219 = WaveReadLaneFirst(_7210);
                                uint4 _7220 = WaveActiveBallot(_6598);
                                uint _7221 = _7220.x;
                                uint _7222 = _7220.y;
                                bool _7226 = _7221 != 0u;
                                bool _7228 = _7226 || (_7222 != 0u);
                                uint _7231 = _7228 ? (_7226 ? firstbitlow(_7221) : (firstbitlow(_7222) + 32u)) : WaveGetLaneIndex();
                                uint _7232 = WaveReadLaneAt(_7210, _7231);
                                precise float _7234 = (-1.44269502162933349609375f) * _7218;
                                precise float _7241 = _7149 * _7009;
                                precise float _7246 = _7150 * _7009;
                                precise float _7251 = _7151 * _7009;
                                precise float _7262 = (_6598 ? exp2(_6598 ? ((_7218 == 0.0f) ? 0.0f : _7234) : _7122) : _7122) + asfloat(heap_bab(_1951).Load(min(((_6998 < _1962) ? 584u : _6998), 2147483584u)));
                                float _7264 = _6598 ? clamp(_7262, 0.0f, 1.0f) : _6948;
                                float _7266 = _6598 ? mad(_5949, _6984, _6598 ? mad(_7164.x, _7012, _6598 ? (((_7149 == 0.0f) || _7015) ? 0.0f : _7241) : _7132) : _7132) : _7132;
                                uint _7267 = asuint(_7266);
                                float _7269 = _6598 ? mad(_5950, _6984, _6598 ? mad(_7164.y, _7012, _6598 ? (((_7150 == 0.0f) || _7015) ? 0.0f : _7246) : _7131) : _7131) : _7131;
                                uint _7270 = WaveReadLaneFirst(_7202);
                                uint _7271 = WaveReadLaneAt(_7202, _7231);
                                uint _7274 = _6598 ? uint(_7200) : _7048;
                                precise float _7275 = asfloat(heap_bab(_1951).Load(min(((_6989 < _1962) ? 580u : _6989), 2147483584u))) - _7264;
                                float _7278 = _6598 ? mad(_7180.x, _7266, _7196.x) : _6792;
                                uint _7279 = asuint(_7278);
                                float _7281 = _6598 ? mad(_7180.y, _7269, _7196.y) : _7122;
                                float _7284 = _6598 ? mad(_5951, _6984, _6598 ? mad(_7164.z, _7012, _6598 ? (((_7151 == 0.0f) || _7015) ? 0.0f : _7251) : _7211) : _7211) : _7211;
                                uint _7286 = WaveReadLaneFirst(_7274);
                                uint _7287 = WaveReadLaneAt(_7274, _7231);
                                float _7290 = _6598 ? mad(_6598 ? _7275 : _7110, _7129, _7264) : _6948;
                                float _7291 = abs(_7278);
                                float _7292 = abs(_7281);
                                uint _7294 = asuint(_7291);
                                uint _7295 = asuint(_7292);
                                float _7302 = _6598 ? ((((_7294 | _7295) & 2147483647u) == 0u) ? asfloat(_7294 & _7295) : max(_7291, _7292)) : _6600;
                                uint _7303 = asuint(_7302);
                                float _7306 = _6598 ? mad(_7180.z, _7284, _7196.z) : asfloat(_7274);
                                uint _7307 = asuint(_7306);
                                bool _7308 = ((_7228 ? _7271 : _7270) == 0u) && _6453;
                                uint _7335;
                                uint _7336;
                                if (_7308)
                                {
                                    _7335 = _7303;
                                    _7336 = asuint(_7129);
                                }
                                else
                                {
                                    precise float _7309 = (-0.5f) + _7306;
                                    precise float _7312 = (-0.4000000059604644775390625f) + abs(_6598 ? _7309 : _7129);
                                    float _7314 = _6598 ? _7312 : _7129;
                                    float _7320 = _6598 ? (((asuint(_7314) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _7314)) : _7129;
                                    precise float _7321 = 5.000000476837158203125f * _7320;
                                    float _7324 = _6598 ? ((_7320 == 0.0f) ? 0.0f : _7321) : _7129;
                                    uint _7325 = asuint(_7324);
                                    _7335 = asuint(_6598 ? ((((_7325 | _7303) & 2147483647u) == 0u) ? asfloat(_7325 & _7303) : max(_7324, _7302)) : _6600);
                                    _7336 = _7325;
                                }
                                float _7338 = asfloat(_6346);
                                float _7339 = asfloat(_7335);
                                bool _7340 = _7338 > _7339;
                                bool _7343 = !((_7340 ? _6746 : true) || _476);
                                uint _7357;
                                if (!(!WaveActiveAnyTrue(_7343)))
                                {
                                    uint _7347 = 1324u + _3993;
                                    _7357 = heap_bab(_3982).Load(min(((_7347 < _3993) ? 1324u : _7347), 2147483584u));
                                }
                                else
                                {
                                    _7357 = 0u;
                                }
                                uint _7362 = ((_7340 && _6453) && _7343) ? ((_7357 == 1065353216u) ? 9u : 8u) : (_6598 ? 8u : _6436);
                                uint _7365 = min((_5932 + 160u), 2147483584u) >> 2u;
                                float3 _7375 = asfloat(uint3(heap_bab(_5933).Load((_7365) << 2u), heap_bab(_5933).Load((_7365 + 1u) << 2u), heap_bab(_5933).Load((_7365 + 2u) << 2u)));
                                uint _7382 = min((_5932 + 176u), 2147483584u) >> 2u;
                                float3 _7392 = asfloat(uint3(heap_bab(_5933).Load((_7382) << 2u), heap_bab(_5933).Load((_7382 + 1u) << 2u), heap_bab(_5933).Load((_7382 + 2u) << 2u)));
                                uint _7398 = min((_5932 + 192u), 2147483584u) >> 2u;
                                float3 _7408 = asfloat(uint3(heap_bab(_5933).Load((_7398) << 2u), heap_bab(_5933).Load((_7398 + 1u) << 2u), heap_bab(_5933).Load((_7398 + 2u) << 2u)));
                                uint _7414 = min((_5932 + 224u), 2147483584u) >> 2u;
                                float3 _7424 = asfloat(uint3(heap_bab(_5933).Load((_7414) << 2u), heap_bab(_5933).Load((_7414 + 1u) << 2u), heap_bab(_5933).Load((_7414 + 2u) << 2u)));
                                uint _7430 = min((_5932 + 240u), 2147483584u) >> 2u;
                                float3 _7440 = asfloat(uint3(heap_bab(_5933).Load((_7430) << 2u), heap_bab(_5933).Load((_7430 + 1u) << 2u), heap_bab(_5933).Load((_7430 + 2u) << 2u)));
                                uint _7446 = min((_5932 + 256u), 2147483584u) >> 2u;
                                float3 _7456 = asfloat(uint3(heap_bab(_5933).Load((_7446) << 2u), heap_bab(_5933).Load((_7446 + 1u) << 2u), heap_bab(_5933).Load((_7446 + 2u) << 2u)));
                                float _7462 = _6598 ? mad(_7375.x, _7266, _7424.x) : asfloat(_7210);
                                uint _7463 = asuint(_7462);
                                float _7465 = _6598 ? mad(_7375.y, _7269, _7424.y) : _7111;
                                uint _7466 = asuint(_7465);
                                float _7468 = _6598 ? mad(_7375.z, _7284, _7424.z) : _7110;
                                float _7470 = abs(_7462);
                                float _7471 = abs(_7465);
                                uint _7473 = asuint(_7470);
                                uint _7474 = asuint(_7471);
                                float _7481 = asfloat(_7336);
                                float _7482 = _6598 ? ((((_7473 | _7474) & 2147483647u) == 0u) ? asfloat(_7473 & _7474) : max(_7470, _7471)) : _7481;
                                uint _7483 = asuint(_7482);
                                uint _7510;
                                uint _7511;
                                if (_7308)
                                {
                                    _7510 = _7483;
                                    _7511 = _6438;
                                }
                                else
                                {
                                    precise float _7484 = (-0.5f) + _7468;
                                    float _7485 = asfloat(_6438);
                                    precise float _7488 = (-0.4000000059604644775390625f) + abs(_6598 ? _7484 : _7485);
                                    float _7489 = _6598 ? _7488 : _7485;
                                    float _7495 = _6598 ? (((asuint(_7489) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _7489)) : _7485;
                                    precise float _7496 = 5.000000476837158203125f * _7495;
                                    float _7499 = _6598 ? ((_7495 == 0.0f) ? 0.0f : _7496) : _7485;
                                    uint _7500 = asuint(_7499);
                                    _7510 = asuint(_6598 ? ((((_7500 | _7483) & 2147483647u) == 0u) ? asfloat(_7500 & _7483) : max(_7499, _7482)) : _7481);
                                    _7511 = _7500;
                                }
                                uint _7513 = _6598 ? (2u | _7362) : _6440;
                                float _7514 = asfloat(_7510);
                                uint _7518 = _6598 ? (((_7338 > _7514) && _6453) ? _7513 : _7362) : _6448;
                                float _7521 = _6598 ? mad(_7392.x, _7266, _7440.x) : asfloat(_7511);
                                uint _7522 = asuint(_7521);
                                float _7525 = _6598 ? mad(_7392.y, _7269, _7440.y) : asfloat(_6442);
                                uint _7526 = asuint(_7525);
                                float _7529 = _6598 ? mad(_7392.z, _7284, _7440.z) : asfloat(_7513);
                                uint _7530 = asuint(_7529);
                                float _7531 = abs(_7521);
                                float _7532 = abs(_7525);
                                uint _7534 = asuint(_7531);
                                uint _7535 = asuint(_7532);
                                float _7542 = asfloat(_7362);
                                float _7543 = _6598 ? ((((_7534 | _7535) & 2147483647u) == 0u) ? asfloat(_7534 & _7535) : max(_7531, _7532)) : _7542;
                                uint _7544 = asuint(_7543);
                                uint _7571;
                                uint _7572;
                                if (_7308)
                                {
                                    _7571 = _7544;
                                    _7572 = _6444;
                                }
                                else
                                {
                                    precise float _7545 = (-0.5f) + _7529;
                                    float _7546 = asfloat(_6444);
                                    precise float _7549 = (-0.4000000059604644775390625f) + abs(_6598 ? _7545 : _7546);
                                    float _7550 = _6598 ? _7549 : _7546;
                                    float _7556 = _6598 ? (((asuint(_7550) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _7550)) : _7546;
                                    precise float _7557 = 5.000000476837158203125f * _7556;
                                    float _7560 = _6598 ? ((_7556 == 0.0f) ? 0.0f : _7557) : _7546;
                                    uint _7561 = asuint(_7560);
                                    _7571 = asuint(_6598 ? ((((_7561 | _7544) & 2147483647u) == 0u) ? asfloat(_7561 & _7544) : max(_7560, _7543)) : _7542);
                                    _7572 = _7561;
                                }
                                uint _7574 = _6598 ? (4u | _7518) : _6450;
                                float _7575 = asfloat(_7571);
                                float _7579 = _6598 ? mad(_7408.x, _7266, _7456.x) : asfloat(_7572);
                                uint _7580 = asuint(_7579);
                                float _7583 = _6598 ? mad(_7408.y, _7269, _7456.y) : asfloat(_6446);
                                uint _7584 = asuint(_7583);
                                float _7589 = _6598 ? mad(_7408.z, _7284, _7456.z) : _7211;
                                float _7591 = abs(_7579);
                                float _7592 = abs(_7583);
                                uint _7594 = asuint(_7591);
                                uint _7595 = asuint(_7592);
                                float _7602 = _6598 ? ((((_7594 | _7595) & 2147483647u) == 0u) ? asfloat(_7594 & _7595) : max(_7591, _7592)) : _7131;
                                uint _7603 = asuint(_7602);
                                uint _7630;
                                uint _7631;
                                if (_7308)
                                {
                                    _7630 = _7603;
                                    _7631 = _7518;
                                }
                                else
                                {
                                    precise float _7604 = (-0.5f) + _7589;
                                    float _7605 = asfloat(_7518);
                                    precise float _7608 = (-0.4000000059604644775390625f) + abs(_6598 ? _7604 : _7605);
                                    float _7609 = _6598 ? _7608 : _7605;
                                    float _7615 = _6598 ? (((asuint(_7609) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _7609)) : _7605;
                                    precise float _7616 = 5.000000476837158203125f * _7615;
                                    float _7619 = _6598 ? ((_7615 == 0.0f) ? 0.0f : _7616) : _7605;
                                    uint _7620 = asuint(_7619);
                                    _7630 = asuint(_6598 ? ((((_7620 | _7603) & 2147483647u) == 0u) ? asfloat(_7620 & _7603) : max(_7619, _7602)) : _7131);
                                    _7631 = _7620;
                                }
                                uint _7633 = _6598 ? firstbitlow(_6598 ? (((_7338 > _7575) && _6453) ? _7574 : _7518) : _7267) : _7267;
                                bool _7638 = (1u == _7633) && _6453;
                                float _7644 = _6598 ? float(int(_7633)) : _7122;
                                bool _7647 = (2u == _7633) && _6453;
                                precise float _7652 = 0.5f + _7644;
                                float _7653 = _6598 ? _7652 : _7110;
                                uint _7654 = asuint(_7653);
                                uint _7656 = _6598 ? (_7647 ? _7530 : (_6598 ? (_7638 ? asuint(_7468) : _7307) : _7307)) : _7307;
                                bool _7657 = (3u == _7633) && _6453;
                                uint _7661 = _6598 ? (_7657 ? _7580 : (_6598 ? (_7647 ? _7522 : (_6598 ? (_7638 ? _7463 : _7279) : _7279)) : _7279)) : _7466;
                                float _7664 = asfloat(_6598 ? (_7657 ? _7584 : (_6598 ? (_7647 ? _7526 : (_6598 ? (_7638 ? _7466 : asuint(_7281)) : _7466)) : _7463)) : _7463);
                                precise float _7665 = _7653 + _7664;
                                float _7666 = _6598 ? _7665 : _7664;
                                uint _7667 = asuint(_7666);
                                precise float _7669 = 0.5f + asfloat(_7661);
                                float _7671 = _6598 ? _7669 : asfloat(_7656);
                                precise float _7673 = 0.25f * _7666;
                                float _7676 = _6598 ? ((_7666 == 0.0f) ? 0.0f : _7673) : _7211;
                                uint _7738;
                                uint _7739;
                                uint _7740;
                                uint _7741;
                                uint _7742;
                                if ((_7228 ? _7232 : _7219) == 0u)
                                {
                                    _7738 = _7335;
                                    _7739 = _7630;
                                    _7740 = _7510;
                                    _7741 = _6598 ? 0u : _7667;
                                    _7742 = _7654;
                                }
                                else
                                {
                                    uint _7681 = _6598 ? uint(_6250 && _1030) : _7667;
                                    uint _7684 = _6598 ? uint(_6357 && _1030) : _7654;
                                    uint _7687 = _7335 | _7510;
                                    float _7691 = ((_7687 & 2147483647u) == 0u) ? asfloat(_7687) : min(_7339, _7514);
                                    uint _7694 = asuint(_7691) | _7571;
                                    float _7699 = _6598 ? (((_7694 & 2147483647u) == 0u) ? asfloat(_7694) : min(_7691, _7575)) : _7339;
                                    uint _7705 = 1065353216u | asuint(_7699);
                                    float _7710 = _6598 ? (((_7705 & 2147483647u) == 0u) ? asfloat(_7705) : min(1.0f, _7699)) : _7339;
                                    uint _7711 = asuint(_7710);
                                    uint _7713 = _6598 ? (1u & (_6598 ? ((((_7228 ? _7287 : _7286) == 0u) && _6453) ? _7681 : _7684) : _7510)) : _7510;
                                    float _7714 = asfloat(_7630);
                                    uint _7716 = _7711 | _7630;
                                    uint _7722 = asuint(_6598 ? (((_7716 & 2147483647u) == 0u) ? asfloat(_7716) : min(_7710, _7714)) : _7714);
                                    float _7727 = asfloat(_6598 ? (((1u == _7713) && _6453) ? _7711 : _7722) : _7711);
                                    float _7732 = _6598 ? clamp(mad(_7727, 16.666667938232421875f, -7.0f), 0.0f, 1.0f) : _7727;
                                    precise float _7734 = _7732 * _7732;
                                    _7738 = asuint(_7732);
                                    _7739 = _7722;
                                    _7740 = _7713;
                                    _7741 = asuint(_6598 ? _7734 : asfloat(_7681));
                                    _7742 = _7684;
                                }
                                uint _7743 = _6598 ? 1065353216u : _7738;
                                float _7744 = asfloat(_7741);
                                bool _7745 = 1.0f > _7744;
                                bool _7748 = !((_7745 ? _6746 : true) || _476);
                                bool _7749 = WaveActiveAnyTrue(_7748);
                                bool _7751 = !(!_7749);
                                bool _7752 = _7745 && _6453;
                                bool _7753 = _7752 && _7748;
                                uint _7755 = _7753 ? (9u + _7633) : _7743;
                                precise float _7756 = 0.100000001490116119384765625f * _7644;
                                bool _7757 = _7644 == 0.0f;
                                float _7760 = _7753 ? (_7757 ? 0.0f : _7756) : asfloat(_7633);
                                float _7762 = _7753 ? _6617 : _6612;
                                precise float _7764 = 0.0500000007450580596923828125f * _7644;
                                uint _7768 = asuint(_7753 ? (_7757 ? 0.0f : _7764) : _7644);
                                uint _7784;
                                if (_7751)
                                {
                                    _7784 = _7753 ? heap_bab(_5933).Load(min((_5932 + (((_7755 * 16u) + 8u) & 4294967292u)), 2147483584u)) : _7743;
                                }
                                else
                                {
                                    _7784 = _7755;
                                }
                                float _7785 = asfloat(_7753 ? (((_7762 < _7760) && _7752) ? _7768 : 0u) : asuint(_7762));
                                precise float _7786 = (-0.0f) - _7785;
                                float _7788 = asfloat(_6598 ? (_7657 ? asuint(_7589) : _7656) : _7279);
                                float _7790 = _7753 ? mad(_7786, asfloat(_7784), _7788) : _7788;
                                uint _7814;
                                if (_7751)
                                {
                                    _7814 = _7753 ? asuint(heap_tex2d(min(tbl_39, NULL_SLOT)).SampleCmpLevelZero(_54, float2(_7671, _7676), _7790).xxxx.x) : _7784;
                                }
                                else
                                {
                                    _7814 = _7784;
                                }
                                float _7816 = asfloat(_7814);
                                precise float _7817 = asfloat(_5861) - _7816;
                                float _7820 = _6598 ? mad(_6598 ? _7817 : _7785, _7744, _7816) : _7816;
                                precise float _7822 = _7290 * _5758;
                                float _7827 = _6598 ? (((_7290 == 0.0f) || (_5758 == 0.0f)) ? 0.0f : _7822) : _7785;
                                precise float _7829 = _7827 * _7820;
                                _7836 = asuint(_7827);
                                _7837 = asuint(_6598 ? (((_7827 == 0.0f) || (_7820 == 0.0f)) ? 0.0f : _7829) : _6948);
                                _7838 = asuint(_7820);
                                _7839 = asuint(_7790);
                                _7840 = _7768;
                                _7841 = asuint(_7671);
                                _7842 = asuint(_7760);
                                _7843 = _7739;
                                _7844 = asuint(_7676);
                                _7845 = _7740;
                                _7846 = _7741;
                                _6433 = _7742;
                                _6435 = _7661;
                                _6437 = _7571;
                                _6439 = _7522;
                                _6441 = _7530;
                                _6443 = _7526;
                                _6445 = _7580;
                                _6447 = _7584;
                                _6449 = _7631;
                                _6451 = _7574;
                            }
                            float _7848 = asfloat(_7836);
                            float _7858 = asfloat(_7838);
                            precise float _7860 = _4034 * _6875;
                            float _7866 = _6598 ? clamp(((_4034 == 0.0f) || _6881) ? 0.0f : _7860, 0.0f, 1.0f) : asfloat(_7843);
                            uint _7867 = asuint(_7866);
                            precise float _7868 = (_6598 ? sqrt(_5917) : _7848) + _6559;
                            float _7870 = _6598 ? _7868 : asfloat(_7841);
                            precise float _7871 = 1.0f / (_6598 ? ((((953267991u | _1990) & 2147483647u) == 0u) ? asfloat(953267991u & _1990) : max(9.9999997473787516355514526367188e-05f, _1989)) : _7858);
                            float _7872 = _6598 ? _7871 : _7848;
                            precise float _7873 = (-25.0f) + _7870;
                            float _7875 = _6598 ? _7873 : _7858;
                            precise float _7877 = 0.039999999105930328369140625f * _7875;
                            float _7882 = _6598 ? clamp((_7875 == 0.0f) ? 0.0f : _7877, 0.0f, 1.0f) : _6697;
                            uint _7883 = asuint(_7882);
                            precise float _7885 = _6619 * _7872;
                            bool _7886 = _6619 == 0.0f;
                            float _7890 = _6598 ? ((_7886 || (_7872 == 0.0f)) ? 0.0f : _7885) : _7848;
                            float _7898 = _6598 ? ((((_7883 | _7867) & 2147483647u) == 0u) ? asfloat(_7883 & _7867) : max(_7882, _7866)) : _6697;
                            uint _7899 = _6598 ? 1065353216u : _7839;
                            bool _7901 = 1.0f > _7898;
                            bool _7902 = _7901 ? _6746 : true;
                            bool _7903 = _7902 || _476;
                            bool _7904 = !_7903;
                            bool _7905 = WaveActiveAnyTrue(_7904);
                            bool _7907 = _7901 && _6453;
                            bool _7908 = _7907 && _7904;
                            precise float _7909 = _1971 * _7890;
                            bool _7911 = _7890 == 0.0f;
                            float _7915 = _7908 ? (((_1971 == 0.0f) || _7911) ? 0.0f : _7909) : asfloat(_7844);
                            precise float _7916 = _1980 * _7890;
                            float _7920 = _7908 ? ((_2138 || _7911) ? 0.0f : _7916) : asfloat(_7845);
                            uint _7921 = asuint(_7920);
                            precise float _7922 = _4289 * _7890;
                            float _7926 = asfloat(_6598 ? 1065353216u : asuint(_7875));
                            float _7927 = _7908 ? (((_4289 == 0.0f) || _7911) ? 0.0f : _7922) : _7926;
                            bool _7932 = _6454 && (_6560 ? false : (_6452 && (_6251 ? _1022 : true)));
                            uint _7958;
                            uint _7959;
                            if (_7901 && (_6577 ? (_6575 ? (_6573 ? false : _7932) : _7932) : _7932))
                            {
                                _7958 = asuint(_7927);
                                _7959 = _7899;
                            }
                            else
                            {
                                precise float _7937 = _6095 * _7890;
                                float _7941 = asfloat(_7899);
                                float _7942 = _7908 ? (((_6095 == 0.0f) || _7911) ? 0.0f : _7937) : _7941;
                                uint _7943 = asuint(_7942);
                                precise float _7952 = 1.0f / (_7908 ? ((((953267991u | _7943) & 2147483647u) == 0u) ? asfloat(953267991u & _7943) : max(9.9999997473787516355514526367188e-05f, _7942)) : _7941);
                                float _7953 = _7908 ? _7952 : _7941;
                                precise float _7955 = _7953 + _7927;
                                _7958 = asuint(_7908 ? _7955 : _7926);
                                _7959 = asuint(_7953);
                            }
                            precise float _7961 = (-1.0f) + asfloat(_7958);
                            float _7963 = _7908 ? _7961 : asfloat(_7959);
                            precise float _7966 = _5869 * _7963;
                            float _7972 = _7908 ? (((_5869 == 0.0f) || (_7963 == 0.0f)) ? 0.0f : _7966) : asfloat(_7842);
                            float _7975 = _7908 ? mad(_5869, _7963, 1.0f) : asfloat(_7846);
                            _6431 = asuint(_7975);
                            uint _7977 = _7908 ? 1065353216u : (_6598 ? 1065353216u : _7840);
                            bool _7978 = 0.0f < _7975;
                            bool _7981 = !((_7978 ? _7902 : true) || _7903);
                            bool _7982 = WaveActiveAnyTrue(_7981);
                            bool _7987 = (_7978 && _7907) && _7981;
                            precise float _7988 = _6112 * _7870;
                            float _7994 = _7987 ? (((_6112 == 0.0f) || (_7870 == 0.0f)) ? 0.0f : _7988) : asfloat(_7908 ? 1065353216u : _7958);
                            uint _7995 = asuint(_7994);
                            float _7998 = asfloat(_7908 ? 1065353216u : asuint(_7963));
                            float _7999 = _7987 ? mad(500.0f, _7866, 1.0f) : _7998;
                            precise float _8000 = _6608 + _5873;
                            precise float _8002 = _6605 + _5873;
                            precise float _8006 = _7999 * _7890;
                            precise float _8011 = (_7987 ? _8000 : _6608) + _7920;
                            float _8012 = _7987 ? _8011 : _6608;
                            precise float _8013 = (_7987 ? _8002 : _6605) + _7915;
                            float _8014 = _7987 ? _8013 : _6605;
                            uint _8016 = _7987 ? (1u + (_7987 ? uint(int(_7994)) : _7995)) : _7995;
                            float _8022 = _7987 ? mad(_4288, _8014, _5913) : _7866;
                            uint _8023 = asuint(_8022);
                            float _8025 = asfloat(_8016);
                            float _8028 = _7987 ? log2(_7987 ? mad(_7987 ? (((_7999 == 0.0f) || _7911) ? 0.0f : _8006) : _7998, _4290, 1.0f) : _7998) : _7998;
                            uint _8029 = asuint(_8028);
                            float _8035 = _7987 ? log2(_7987 ? float(int(_8016)) : _8025) : _8025;
                            uint _8036 = asuint(_8035);
                            float _8044 = _7987 ? ((((_8036 | _8029) & 2147483647u) == 0u) ? asfloat(_8036 & _8029) : max(_8035, _8028)) : _7915;
                            uint _8045 = asuint(_8044);
                            uint _8082;
                            uint _8083;
                            uint _8084;
                            if (!((!_7982) || (!_7905)))
                            {
                                uint _8056 = min(tbl_40, NULL_SLOT);
                                float4 _8060 = heap_tex2d(_8056).SampleLevel(_52, float2(_7987 ? mad(_4288, _8014, _6260) : _6605, _7987 ? mad(_4288, _8012, _6262) : _6608), _8044);
                                float4 _8071 = heap_tex2d(_8056).SampleLevel(_52, float2(_8022, _7987 ? mad(_4288, _8012, _5915) : _7870), _8044);
                                _8082 = _7987 ? asuint(_8060.x) : _8036;
                                _8083 = _7987 ? asuint(_8060.y) : _8029;
                                _8084 = _7987 ? asuint(_8060.z) : _7977;
                                _6425 = _7987 ? asuint(_8071.x) : _8023;
                                _6427 = _7987 ? asuint(_8071.y) : _8045;
                                _6429 = _7987 ? asuint(_8071.z) : _7921;
                            }
                            else
                            {
                                _8082 = _8036;
                                _8083 = _8029;
                                _8084 = _7977;
                                _6425 = _8023;
                                _6427 = _8045;
                                _6429 = _7921;
                            }
                            float _8087 = _7987 ? clamp(mad(_5869, _7972, 1.0f), 0.0f, 1.0f) : _7870;
                            float _8088 = asfloat(_8082);
                            float _8089 = asfloat(_6425);
                            precise float _8090 = _8088 - _8089;
                            float _8092 = asfloat(_8083);
                            float _8093 = asfloat(_6427);
                            precise float _8094 = _8092 - _8093;
                            float _8096 = asfloat(_8084);
                            float _8097 = asfloat(_6429);
                            precise float _8098 = _8096 - _8097;
                            float _8101 = _7987 ? mad(_7987 ? _8090 : _6605, _4693, _8089) : _6605;
                            float _8103 = _7987 ? mad(_7987 ? _8094 : _6608, _4693, _8093) : _6608;
                            float _8105 = _7987 ? mad(_7987 ? _8098 : _8088, _4693, _8097) : _8088;
                            precise float _8106 = (-0.0f) - _6085;
                            float _8108 = _7987 ? mad(_8106, _8101, 1.0f) : _7972;
                            precise float _8109 = _6085 * _8101;
                            bool _8110 = _6085 == 0.0f;
                            float _8116 = _7987 ? mad(_8106, _8103, 1.0f) : _6605;
                            precise float _8117 = _6085 * _8103;
                            float _8123 = _7987 ? mad(_8106, _8105, 1.0f) : _6608;
                            precise float _8124 = _6085 * _8105;
                            precise float _8131 = (-0.0f) - _8108;
                            float _8133 = _7987 ? mad(_8131, _8087, _8108) : _7972;
                            _6423 = asuint(_8133);
                            precise float _8136 = (-0.0f) - _8116;
                            float _8138 = _7987 ? mad(_8136, _8087, _8116) : _6605;
                            precise float _8141 = (-0.0f) - _8123;
                            float _8143 = _7987 ? mad(_8141, _8087, _8123) : _6608;
                            float _8145 = _7987 ? mad(_8133, _7898, _7987 ? mad(_8108, _8087, _7987 ? ((_8110 || (_8101 == 0.0f)) ? 0.0f : _8109) : _8096) : _8096) : _8096;
                            float _8147 = _7987 ? mad(_8138, _7898, _7987 ? mad(_8116, _8087, _7987 ? ((_8110 || (_8103 == 0.0f)) ? 0.0f : _8117) : _8092) : _8092) : _8092;
                            float _8149 = _7987 ? mad(_8143, _7898, _7987 ? mad(_8123, _8087, _7987 ? ((_8110 || (_8105 == 0.0f)) ? 0.0f : _8124) : _8088) : _8088) : _8088;
                            precise float _8150 = (-1.44269502162933349609375f) * _6877;
                            bool _8151 = _6877 == 0.0f;
                            float _8153 = _6598 ? (_8151 ? 0.0f : _8150) : _8138;
                            precise float _8154 = (-1.44269502162933349609375f) * _6855;
                            bool _8155 = _6855 == 0.0f;
                            float _8157 = _6598 ? (_8155 ? 0.0f : _8154) : _8143;
                            precise float _8158 = (-1.44269502162933349609375f) * _6858;
                            bool _8159 = _6858 == 0.0f;
                            float _8161 = _6598 ? (_8159 ? 0.0f : _8158) : _6697;
                            precise float _8162 = _6559 + _2146;
                            float _8163 = _6598 ? _8162 : _8087;
                            float _8164 = asfloat(_6182);
                            precise float _8165 = _8164 * _6891;
                            float _8170 = _6598 ? (((_8164 == 0.0f) || (_6891 == 0.0f)) ? 0.0f : _8165) : _6662;
                            precise float _8171 = _8153 * _7890;
                            precise float _8176 = _8157 * _7890;
                            precise float _8181 = _8161 * _7890;
                            float _8186 = asfloat(_6210);
                            precise float _8187 = _8186 * _6893;
                            float _8192 = _6598 ? (((_8186 == 0.0f) || (_6893 == 0.0f)) ? 0.0f : _8187) : _6793;
                            float _8193 = asfloat(_6316);
                            precise float _8194 = _8193 * _6895;
                            float _8199 = _6598 ? (((_8193 == 0.0f) || (_6895 == 0.0f)) ? 0.0f : _8194) : _6786;
                            precise float _8200 = 0.00390625f * _8163;
                            float _8207 = _6598 ? exp2(_6598 ? (((_8153 == 0.0f) || _7911) ? 0.0f : _8171) : _8138) : _8138;
                            float _8208 = asfloat(_7837);
                            precise float _8209 = _8170 * _8208;
                            bool _8211 = _8208 == 0.0f;
                            float _8214 = _6598 ? (((_8170 == 0.0f) || _8211) ? 0.0f : _8209) : _6662;
                            precise float _8216 = _8192 * _8208;
                            float _8220 = _6598 ? (((_8192 == 0.0f) || _8211) ? 0.0f : _8216) : _6793;
                            precise float _8221 = _8199 * _8208;
                            float _8225 = _6598 ? (((_8199 == 0.0f) || _8211) ? 0.0f : _8221) : _6786;
                            precise float _8226 = (_6598 ? clamp((_8163 == 0.0f) ? 0.0f : _8200, 0.0f, 1.0f) : _6697) + (-0.5f);
                            precise float _8227 = _8226 * 2.0f;
                            float _8229 = _6598 ? clamp(_8227, 0.0f, 1.0f) : _6697;
                            float _8231 = _6598 ? exp2(_6598 ? (((_8157 == 0.0f) || _7911) ? 0.0f : _8176) : _8143) : _8143;
                            precise float _8232 = _8214 * _8145;
                            float _8237 = _6598 ? (((_8214 == 0.0f) || (_8145 == 0.0f)) ? 0.0f : _8232) : _8208;
                            precise float _8238 = _8220 * _8147;
                            float _8243 = _6598 ? (((_8220 == 0.0f) || (_8147 == 0.0f)) ? 0.0f : _8238) : _6793;
                            precise float _8244 = _8225 * _8149;
                            float _8249 = _6598 ? (((_8225 == 0.0f) || (_8149 == 0.0f)) ? 0.0f : _8244) : _6786;
                            float _8251 = _6598 ? mad(_8229, -2.0f, 3.0f) : _8149;
                            float _8253 = _6598 ? exp2(_6598 ? (((_8161 == 0.0f) || _7911) ? 0.0f : _8181) : _7848) : _7848;
                            precise float _8255 = _8229 * _8229;
                            float _8256 = _6598 ? _8255 : _6697;
                            precise float _8259 = _8237 * _8207;
                            precise float _8265 = _8243 * _8231;
                            precise float _8271 = _8256 * _8251;
                            float _8276 = _6598 ? (((_8256 == 0.0f) || (_8251 == 0.0f)) ? 0.0f : _8271) : _6793;
                            uint _8277 = _6598 ? 0u : asuint(_8256);
                            precise float _8278 = _8249 * _8253;
                            uint _8284 = _6598 ? 0u : asuint(_8253);
                            bool _8285 = 1.0f > _8276;
                            bool _8288 = !((_8285 ? _6746 : true) || _476);
                            bool _8289 = WaveActiveAnyTrue(_8288);
                            bool _8291 = !(!_8289);
                            bool _8293 = (_8285 && _6453) && _8288;
                            precise float _8294 = 1.0f - _8276;
                            float _8295 = _8293 ? _8294 : _8237;
                            uint _8296 = asuint(_8295);
                            uint _8348;
                            uint _8349;
                            uint _8350;
                            if (_8291)
                            {
                                uint _8305 = tbl_41;
                                bool _8307 = (_8305 >> 31u) != 0u;
                                uint _8328 = 1024u + _1962;
                                uint _8338 = 1028u + _1962;
                                _8348 = heap_bab(min((_8307 ? HEAP_VIEW_SLOT : _8305), NULL_SLOT)).Load(min((_8307 ? (_8305 << 4u) : asuint(asfloat(ld_0))), 2147483584u));
                                _8349 = heap_bab(_1951).Load(min(((_8328 < _1962) ? 1024u : _8328), 2147483584u));
                                _8350 = heap_bab(_1951).Load(min(((_8338 < _1962) ? 1028u : _8338), 2147483584u));
                            }
                            else
                            {
                                _8348 = 0u;
                                _8349 = 0u;
                                _8350 = 0u;
                            }
                            float _8353 = asfloat(_6598 ? 0u : asuint(_8214));
                            float _8356 = _8293 ? log2(_8293 ? mad(asfloat(_8350), _8163, 1.0f) : _8353) : _8353;
                            float _8357 = asfloat(_8349);
                            precise float _8358 = _8357 * _8356;
                            float _8363 = _8293 ? (((_8357 == 0.0f) || (_8356 == 0.0f)) ? 0.0f : _8358) : _8353;
                            float _8369 = _8293 ? (((asuint(_8363) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _8363)) : _8353;
                            uint _8370 = asuint(_8369);
                            uint _8398;
                            uint _8399;
                            uint _8400;
                            if (_8291)
                            {
                                float4 _8387 = heap_tex3d(min(tbl_42, NULL_SLOT)).SampleLevel(_51, float3(_228, _232, _8369), 0.0f);
                                _8398 = _8293 ? asuint(_8387.x) : _8370;
                                _8399 = _8293 ? asuint(_8387.y) : _8284;
                                _8400 = _8293 ? asuint(_8387.z) : _8277;
                            }
                            else
                            {
                                _8398 = _8370;
                                _8399 = _8284;
                                _8400 = _8277;
                            }
                            float _8401 = asfloat(_8398);
                            precise float _8402 = 0.886227548122406005859375f * _8401;
                            float _8406 = _8293 ? ((_8401 == 0.0f) ? 0.0f : _8402) : _8401;
                            float _8408 = asfloat(_8399);
                            precise float _8409 = 0.886227548122406005859375f * _8408;
                            float _8412 = _8293 ? ((_8408 == 0.0f) ? 0.0f : _8409) : _8408;
                            float _8414 = asfloat(_8400);
                            precise float _8415 = 0.886227548122406005859375f * _8414;
                            float _8418 = _8293 ? ((_8414 == 0.0f) ? 0.0f : _8415) : _8414;
                            float _8424 = _8293 ? (((asuint(_8406) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _8406)) : _8401;
                            float _8429 = _8293 ? (((asuint(_8412) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _8412)) : _8408;
                            float _8434 = _8293 ? (((asuint(_8418) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _8418)) : _8414;
                            precise float _8435 = _8424 * _8295;
                            bool _8437 = _8295 == 0.0f;
                            float _8440 = _8293 ? (((_8424 == 0.0f) || _8437) ? 0.0f : _8435) : _8251;
                            precise float _8441 = _8429 * _8295;
                            float _8445 = _8293 ? (((_8429 == 0.0f) || _8437) ? 0.0f : _8441) : _8408;
                            precise float _8446 = _8434 * _8295;
                            float _8450 = _8293 ? (((_8434 == 0.0f) || _8437) ? 0.0f : _8446) : _8401;
                            float _8451 = asfloat(_8348);
                            precise float _8452 = _8451 * _8440;
                            bool _8453 = _8451 == 0.0f;
                            float _8457 = _8293 ? ((_8453 || (_8440 == 0.0f)) ? 0.0f : _8452) : _8414;
                            precise float _8458 = _8451 * _8445;
                            float _8462 = _8293 ? ((_8453 || (_8445 == 0.0f)) ? 0.0f : _8458) : _8408;
                            precise float _8463 = _8451 * _8450;
                            float _8467 = _8293 ? ((_8453 || (_8450 == 0.0f)) ? 0.0f : _8463) : _8401;
                            bool _8468 = 0.0f < _8276;
                            bool _8472 = _6454 ? (_6560 || (_6452 ? (_6350 ? _1022 : true) : true)) : true;
                            bool _8478 = !((_8468 ? (_6577 ? (_6575 ? (_6573 || _8472) : _8472) : _8472) : true) || _476);
                            bool _8479 = WaveActiveAnyTrue(_8478);
                            bool _8481 = !(!_8479);
                            bool _8485 = _6454 && (_6560 ? false : (_6452 && (_6350 && _1030)));
                            bool _8490 = (_8468 && (_6577 ? (_6575 ? (_6573 ? false : _8485) : _8485) : _8485)) && _8478;
                            uint _8491 = _8490 ? 0u : _8296;
                            precise float _8492 = (-1.44269502162933349609375f) * _6619;
                            float _8494 = _8490 ? (_7886 ? 0.0f : _8492) : _6619;
                            precise float _8495 = 0.886227548122406005859375f * _8276;
                            float _8498 = _8490 ? ((_8276 == 0.0f) ? 0.0f : _8495) : _8276;
                            precise float _8499 = _8494 * _6858;
                            bool _8500 = _8494 == 0.0f;
                            precise float _8504 = _8494 * _6855;
                            precise float _8508 = _8494 * _6877;
                            float _8513 = _8490 ? exp2(_8490 ? ((_8500 || _8159) ? 0.0f : _8499) : _8145) : _8145;
                            _6419 = asuint(_8513);
                            float _8515 = _8490 ? exp2(_8490 ? ((_8500 || _8151) ? 0.0f : _8508) : _6619) : _6619;
                            uint _8580;
                            uint _8581;
                            uint _8582;
                            uint _8583;
                            if (_8481)
                            {
                                uint _8524 = tbl_41;
                                bool _8526 = (_8524 >> 31u) != 0u;
                                uint _8540 = _8526 ? (_8524 << 4u) : ld_0;
                                uint _8541 = 8u + _8540;
                                uint _8550 = 1996u + _1962;
                                uint _8560 = 2000u + _1962;
                                uint _8570 = 2004u + _1962;
                                _8580 = heap_bab(min((_8526 ? HEAP_VIEW_SLOT : _8524), NULL_SLOT)).Load(min(((_8541 < _8540) ? 8u : _8541), 2147483584u));
                                _8581 = heap_bab(_1951).Load(min(((_8550 < _1962) ? 1996u : _8550), 2147483584u));
                                _8582 = heap_bab(_1951).Load(min(((_8560 < _1962) ? 2000u : _8560), 2147483584u));
                                _8583 = heap_bab(_1951).Load(min(((_8570 < _1962) ? 2004u : _8570), 2147483584u));
                            }
                            else
                            {
                                _8580 = 0u;
                                _8581 = 0u;
                                _8582 = 0u;
                                _8583 = 0u;
                            }
                            float _8585 = _8490 ? exp2(_8490 ? ((_8500 || _8155) ? 0.0f : _8504) : _8163) : _8163;
                            _6421 = asuint(_8585);
                            float _8586 = asfloat(_8583);
                            float _8589 = _8490 ? mad(_8586, _1222, asfloat(_8581)) : _8440;
                            uint _8590 = asuint(_8589);
                            float _8593 = _8490 ? mad(_8586, _1199, asfloat(_8582)) : _8147;
                            uint _8594 = asuint(_8593);
                            uint _8622;
                            uint _8623;
                            uint _8624;
                            if (_8481)
                            {
                                float4 _8611 = heap_tex2darray(min(tbl_43, NULL_SLOT)).SampleLevel(_51, float3(_8589, _8593, asfloat(_8491)), 0.0f);
                                _8622 = _8490 ? asuint(_8611.x) : _8296;
                                _8623 = _8490 ? asuint(_8611.y) : _8590;
                                _8624 = _8490 ? asuint(_8611.z) : _8594;
                            }
                            else
                            {
                                _8622 = _8491;
                                _8623 = _8590;
                                _8624 = _8594;
                            }
                            float _8625 = asfloat(_8624);
                            precise float _8626 = _8498 * _8625;
                            bool _8627 = _8498 == 0.0f;
                            float _8631 = _8490 ? ((_8627 || (_8625 == 0.0f)) ? 0.0f : _8626) : _8625;
                            _6417 = asuint(_8631);
                            float _8632 = asfloat(_8623);
                            precise float _8633 = _8498 * _8632;
                            float _8637 = _8490 ? ((_8627 || (_8632 == 0.0f)) ? 0.0f : _8633) : _8632;
                            float _8638 = asfloat(_8622);
                            precise float _8639 = _8498 * _8638;
                            float _8643 = _8490 ? ((_8627 || (_8638 == 0.0f)) ? 0.0f : _8639) : _8276;
                            float _8644 = asfloat(_8580);
                            precise float _8645 = _8644 * _8637;
                            bool _8646 = _8644 == 0.0f;
                            float _8650 = _8490 ? ((_8646 || (_8637 == 0.0f)) ? 0.0f : _8645) : _8638;
                            uint _8651 = asuint(_8650);
                            precise float _8652 = _8644 * _8643;
                            float _8656 = _8490 ? ((_8646 || (_8643 == 0.0f)) ? 0.0f : _8652) : _8276;
                            precise float _8657 = _8644 * _8631;
                            float _8661 = _8490 ? ((_8646 || (_8631 == 0.0f)) ? 0.0f : _8657) : _8632;
                            _6415 = asuint(_8661);
                            float _8663 = _8490 ? mad(_8650, _8585, _8462) : _8462;
                            float _8665 = _8490 ? mad(_8656, _8515, _8457) : _8457;
                            float _8667 = _8490 ? mad(_8661, _8513, _8467) : _8467;
                            precise float _8668 = (-1.44269502162933349609375f) * _6556;
                            float _8671 = _6598 ? ((_6556 == 0.0f) ? 0.0f : _8668) : _6556;
                            precise float _8672 = 0.3183098733425140380859375f * _8663;
                            precise float _8677 = 0.3183098733425140380859375f * _8665;
                            float _8690 = _6598 ? ((((897988541u | _6856) & 2147483647u) == 0u) ? asfloat(897988541u & _6856) : max(9.9999999747524270787835121154785e-07f, _6855)) : _8665;
                            uint _8691 = asuint(_8690);
                            precise float _8692 = 0.3183098733425140380859375f * _8667;
                            float _8695 = _6598 ? ((_8667 == 0.0f) ? 0.0f : _8692) : _8667;
                            uint _8696 = asuint(_8695);
                            precise float _8697 = _8671 * _6877;
                            bool _8698 = _8671 == 0.0f;
                            precise float _8702 = _8671 * _6855;
                            precise float _8706 = _8671 * _6858;
                            float _8727 = _6598 ? exp2(_6598 ? ((_8698 || _8151) ? 0.0f : _8697) : _8663) : _8663;
                            uint _8728 = asuint(_8727);
                            float _8730 = _6598 ? mad(_6035, _6598 ? ((_8663 == 0.0f) ? 0.0f : _8672) : _8656, _6598 ? (((_8243 == 0.0f) || (_8231 == 0.0f)) ? 0.0f : _8265) : _8143) : _8143;
                            float _8732 = _6598 ? mad(_6035, _8695, _6598 ? (((_8249 == 0.0f) || (_8253 == 0.0f)) ? 0.0f : _8278) : _6786) : _6786;
                            float _8734 = _6598 ? mad(_6035, _6598 ? ((_8665 == 0.0f) ? 0.0f : _8677) : _8515, _6598 ? (((_8237 == 0.0f) || (_8207 == 0.0f)) ? 0.0f : _8259) : _8138) : _8138;
                            float _8735 = asfloat(_6362);
                            precise float _8736 = _6559 - _8735;
                            float _8737 = _6598 ? _8736 : _6559;
                            float _8740 = _6598 ? exp2(_6598 ? ((_8698 || _8155) ? 0.0f : _8702) : _6694) : _6694;
                            precise float _8741 = _6844 * _8730;
                            float _8746 = _6598 ? (((_6844 == 0.0f) || (_8730 == 0.0f)) ? 0.0f : _8741) : _6647;
                            precise float _8747 = _6850 * _8732;
                            float _8752 = _6598 ? (((_6850 == 0.0f) || (_8732 == 0.0f)) ? 0.0f : _8747) : _6650;
                            float _8754 = _6598 ? exp2(_6598 ? ((_8698 || _8159) ? 0.0f : _8706) : _6556) : _6556;
                            precise float _8756 = 1.0f - _8727;
                            float _8757 = _6598 ? _8756 : _8656;
                            precise float _8758 = 1.0f - _8740;
                            float _8759 = _6598 ? _8758 : _8143;
                            precise float _8760 = _6847 * _8757;
                            float _8765 = _6598 ? (((_6847 == 0.0f) || (_8757 == 0.0f)) ? 0.0f : _8760) : _8656;
                            uint _8766 = asuint(_8765);
                            precise float _8767 = 1.0f / (_6598 ? ((((897988541u | _6878) & 2147483647u) == 0u) ? asfloat(897988541u & _6878) : max(9.9999999747524270787835121154785e-07f, _6877)) : _6703);
                            float _8768 = _6598 ? _8767 : _6703;
                            precise float _8769 = _8727 * _6572;
                            float _8774 = _6598 ? (((_8727 == 0.0f) || (_6572 == 0.0f)) ? 0.0f : _8769) : _6652;
                            _6385 = asuint(_8774);
                            precise float _8775 = 1.0f - _8754;
                            float _8776 = _6598 ? _8775 : _6786;
                            precise float _8777 = _8746 * _8759;
                            float _8782 = _6598 ? (((_8746 == 0.0f) || (_8759 == 0.0f)) ? 0.0f : _8777) : _8143;
                            uint _8783 = asuint(_8782);
                            precise float _8784 = 1.0f / _8690;
                            float _8785 = _6598 ? _8784 : _8515;
                            precise float _8786 = _8765 * _8734;
                            float _8791 = _6598 ? (((_8765 == 0.0f) || (_8734 == 0.0f)) ? 0.0f : _8786) : _8138;
                            precise float _8792 = _8740 * _6574;
                            _6387 = asuint(_6598 ? (((_8740 == 0.0f) || (_6574 == 0.0f)) ? 0.0f : _8792) : _6647);
                            precise float _8798 = _8752 * _8776;
                            float _8803 = _6598 ? (((_8752 == 0.0f) || (_8776 == 0.0f)) ? 0.0f : _8798) : _6650;
                            precise float _8804 = _8774 * _8774;
                            float _8805 = _6598 ? _8804 : _6786;
                            uint _8806 = asuint(_8805);
                            precise float _8807 = 1.0f / (_6598 ? ((((897988541u | _6859) & 2147483647u) == 0u) ? asfloat(897988541u & _6859) : max(9.9999999747524270787835121154785e-07f, _6858)) : _6658);
                            float _8808 = _6598 ? _8807 : _6658;
                            precise float _8809 = _8791 * _8768;
                            precise float _8815 = _8805 * _8805;
                            float _8816 = _6598 ? _8815 : _8138;
                            precise float _8818 = _8782 * _8785;
                            precise float _8824 = _8803 * _8808;
                            _6393 = asuint(_6598 ? mad(_6598 ? (((_8782 == 0.0f) || (_8785 == 0.0f)) ? 0.0f : _8818) : _6694, _6574, asfloat(_6368)) : _6658);
                            precise float _8833 = _8754 * _6576;
                            _6389 = asuint(_6598 ? (((_8754 == 0.0f) || (_6576 == 0.0f)) ? 0.0f : _8833) : _6650);
                            _6395 = asuint(_6598 ? mad(_6598 ? (((_8803 == 0.0f) || (_8808 == 0.0f)) ? 0.0f : _8824) : _8515, _6576, asfloat(_6364)) : _6694);
                            _6397 = asuint(_6598 ? mad(_6598 ? (((_8791 == 0.0f) || (_8768 == 0.0f)) ? 0.0f : _8809) : _6703, _6572, asfloat(_6370)) : _8515);
                            _6391 = asuint(_6598 ? mad(_8816, _8737, _8735) : _6703);
                            _59[_177] = asuint(WaveActiveSum(asfloat(_6453 ? _6397 : 0u)));
                            GroupMemoryBarrierWithGroupSync();
                            uint _8851 = _59[_172];
                            uint _8852 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            precise float _8855 = asfloat(_8851) + asfloat(_8852);
                            _59[_177] = asuint(WaveActiveSum(asfloat(_6453 ? _6393 : 0u)));
                            GroupMemoryBarrierWithGroupSync();
                            uint _8860 = _59[_172];
                            uint _8861 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            precise float _8864 = asfloat(_8860) + asfloat(_8861);
                            _59[_177] = asuint(WaveActiveSum(asfloat(_6453 ? _6395 : 0u)));
                            GroupMemoryBarrierWithGroupSync();
                            uint _8869 = _59[_172];
                            uint _8870 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            precise float _8873 = asfloat(_8869) + asfloat(_8870);
                            uint _8874 = _6598 ? 0u : asuint(_8737);
                            uint _8875 = _6598 ? 1072693248u : asuint(_8754);
                            double _8878 = asdouble(_6453 ? _8874 : 0u, _6453 ? _8875 : 0u);
                            double _8880 = WaveActiveSum(_8878);
                            uint2 _8881 = split_double(_8880);
                            _59[_177] = _8881.x;
                            GroupMemoryBarrierWithGroupSync();
                            uint _8884 = _59[_172];
                            uint _8885 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            _59[_177] = _8881.y;
                            GroupMemoryBarrierWithGroupSync();
                            uint _8886 = _59[_172];
                            uint _8887 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            precise double _8892 = asdouble(_8884, _8886) + asdouble(_8885, _8887);
                            uint2 _8893 = split_double(_8892);
                            uint _8894 = _8893.x;
                            double _8895 = WaveActiveSum(_8878);
                            uint2 _8896 = split_double(_8895);
                            _59[_177] = _8896.x;
                            GroupMemoryBarrierWithGroupSync();
                            uint _8899 = _59[_172];
                            uint _8900 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            _59[_177] = _8896.y;
                            GroupMemoryBarrierWithGroupSync();
                            uint _8901 = _59[_172];
                            uint _8902 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            precise double _8907 = asdouble(_8899, _8901) + asdouble(_8900, _8902);
                            uint2 _8908 = split_double(_8907);
                            uint _8909 = _8908.y;
                            _59[_177] = asuint(WaveActiveSum(asfloat(_6453 ? _6385 : 0u)));
                            GroupMemoryBarrierWithGroupSync();
                            uint _8914 = _59[_172];
                            uint _8915 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            precise float _8918 = asfloat(_8914) + asfloat(_8915);
                            _59[_177] = asuint(WaveActiveSum(asfloat(_6453 ? _6387 : 0u)));
                            GroupMemoryBarrierWithGroupSync();
                            uint _8923 = _59[_172];
                            uint _8924 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            precise float _8927 = asfloat(_8923) + asfloat(_8924);
                            _59[_177] = asuint(WaveActiveSum(asfloat(_6453 ? _6389 : 0u)));
                            GroupMemoryBarrierWithGroupSync();
                            uint _8932 = _59[_172];
                            uint _8933 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            precise float _8936 = asfloat(_8932) + asfloat(_8933);
                            bool _8941 = _6454 ? (_6560 || (_6452 ? (_1193 ? (_1190 ? _1022 : true) : true) : true)) : true;
                            _59[_177] = uint(WaveActiveAnyTrue(!(_6577 ? (_6575 ? (_6573 || _8941) : _8941) : _8941)));
                            GroupMemoryBarrierWithGroupSync();
                            uint _8948 = _59[_172];
                            uint _8949 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            if ((_8948 | _8949) == 0u)
                            {
                                _6381 = _8874;
                                _6383 = _8875;
                                _6399 = asuint(_8816);
                                _6401 = _8783;
                                _6403 = _8806;
                                _6405 = _8766;
                                _6407 = _8696;
                                _6409 = _8728;
                                _6411 = _8691;
                                _6413 = _8651;
                            }
                            else
                            {
                                uint _8952 = 576u + _1962;
                                uint _8960 = 592u + _1962;
                                float _8967 = asfloat(heap_bab(_1951).Load(min(((_8960 < _1962) ? 592u : _8960), 2147483584u)));
                                uint _8968 = 596u + _1962;
                                float _8975 = asfloat(heap_bab(_1951).Load(min(((_8968 < _1962) ? 596u : _8968), 2147483584u)));
                                bool _8978 = _6452 && (_1193 && (_1190 && _1030));
                                bool _8980 = _6454 && (_6560 ? false : _8978);
                                bool _8983 = _6577 ? (_6575 ? (_6573 ? false : _8980) : _8980) : _8980;
                                bool _8984 = _8983 && _477;
                                precise float _8985 = 1.0f / asfloat(heap_bab(_1951).Load(min(((_8952 < _1962) ? 576u : _8952), 2147483584u)));
                                float _8986 = asfloat(_8874);
                                float _8987 = _8984 ? _8985 : _8986;
                                precise float _8988 = 68.0f * _8967;
                                float _8991 = _8984 ? ((_8967 == 0.0f) ? 0.0f : _8988) : _8816;
                                precise float _8993 = _6512 * _8987;
                                bool _8995 = _8987 == 0.0f;
                                float _8999 = asfloat(_8875);
                                precise float _9001 = _6557 * _8987;
                                float _9012 = _8984 ? log2(_8984 ? mad(_8984 ? clamp(((_6512 == 0.0f) || _8995) ? 0.0f : _8993, 0.0f, 1.0f) : _8999, _8975, 1.0f) : _8999) : _8999;
                                float _9014 = _8984 ? log2(_8984 ? mad(_8984 ? clamp(((_6557 == 0.0f) || _8995) ? 0.0f : _9001, 0.0f, 1.0f) : _8986, _8975, 1.0f) : _8986) : _8986;
                                precise float _9015 = _8991 * _9012;
                                bool _9016 = _8991 == 0.0f;
                                float _9020 = _8984 ? ((_9016 || (_9012 == 0.0f)) ? 0.0f : _9015) : _8999;
                                precise float _9022 = _8991 * _9014;
                                float _9026 = _8984 ? ((_9016 || (_9014 == 0.0f)) ? 0.0f : _9022) : _8986;
                                uint _9029 = _8984 ? uint(int(_9020)) : asuint(_9020);
                                uint _9031 = _8984 ? uint(int(_9026)) : asuint(_9026);
                                uint _9032 = WaveReadLaneFirst(_9029);
                                uint4 _9033 = WaveActiveBallot(_8984);
                                uint _9034 = _9033.x;
                                uint _9035 = _9033.y;
                                bool _9039 = _9034 != 0u;
                                bool _9041 = _9039 || (_9035 != 0u);
                                uint _9045 = WaveReadLaneAt(_9029, _9041 ? (_9039 ? firstbitlow(_9034) : (firstbitlow(_9035) + 32u)) : WaveGetLaneIndex());
                                _59[_177] = uint(_9041);
                                GroupMemoryBarrierWithGroupSync();
                                uint _9048 = _59[_172];
                                uint _9049 = _59[_179];
                                GroupMemoryBarrierWithGroupSync();
                                _59[_177] = _9041 ? _9045 : _9032;
                                GroupMemoryBarrierWithGroupSync();
                                uint _9050 = _59[_172];
                                uint _9051 = _59[_179];
                                GroupMemoryBarrierWithGroupSync();
                                uint _9056 = WaveReadLaneFirst(_9031);
                                uint4 _9057 = WaveActiveBallot(_8984);
                                uint _9058 = _9057.x;
                                uint _9059 = _9057.y;
                                bool _9063 = _9058 != 0u;
                                bool _9065 = _9063 || (_9059 != 0u);
                                uint _9069 = WaveReadLaneAt(_9031, _9065 ? (_9063 ? firstbitlow(_9058) : (firstbitlow(_9059) + 32u)) : WaveGetLaneIndex());
                                _59[_177] = uint(_9065);
                                GroupMemoryBarrierWithGroupSync();
                                uint _9072 = _59[_172];
                                uint _9073 = _59[_179];
                                GroupMemoryBarrierWithGroupSync();
                                _59[_177] = _9065 ? _9069 : _9056;
                                GroupMemoryBarrierWithGroupSync();
                                uint _9074 = _59[_172];
                                uint _9075 = _59[_179];
                                GroupMemoryBarrierWithGroupSync();
                                uint _9079 = (_9072 != 0u) ? _9074 : ((_9073 != 0u) ? _9075 : _9074);
                                uint _9080 = ((_9048 != 0u) ? _9050 : ((_9049 != 0u) ? _9051 : _9050)) + 1u;
                                uint _9082 = (int(_9080) < int(67u)) ? _9080 : 67u;
                                uint _10696;
                                uint _10697;
                                uint _10698;
                                uint _10699;
                                uint _10700;
                                uint _10701;
                                uint _10702;
                                uint _10703;
                                uint _10704;
                                uint _10705;
                                if (int(_9079) > int(_9082))
                                {
                                    _10696 = _9031;
                                    _10697 = _9029;
                                    _10698 = asuint(_8991);
                                    _10699 = _8783;
                                    _10700 = _8806;
                                    _10701 = _8766;
                                    _10702 = _8696;
                                    _10703 = _8728;
                                    _10704 = _8691;
                                    _10705 = _8651;
                                }
                                else
                                {
                                    uint _9084 = _8909 & 2147483648u;
                                    uint _9086 = (_8909 >> 20u) & 2047u;
                                    uint _9087 = _8909 & 1048575u;
                                    bool _9089 = (_9087 | _8894) != 0u;
                                    uint _9092 = (_9087 << 3u) | (_8894 >> 29u);
                                    uint _9093 = _8894 & 536870911u;
                                    uint _9106 = 8388608u | _9092;
                                    uint _9107 = 897u - _9086;
                                    uint _9109 = (_9107 < 1u) ? 1u : _9107;
                                    uint _9111 = (_9109 > 23u) ? 23u : _9109;
                                    uint _9112 = _9106 >> _9111;
                                    uint _9114 = _9106 << (32u - _9111);
                                    float _9143 = asfloat(_9031);
                                    precise float _9145 = 1.0f / (_8984 ? asfloat((_9086 < 874u) ? (_9084 | uint((_9086 == 873u) && _9089)) : ((_9086 < 897u) ? (_9084 | (_9112 + uint(((_9114 >> 31u) != 0u) && ((((_9114 & 2147483647u) | _9093) != 0u) || ((_9112 & 1u) != 0u))))) : ((_9086 >= 1151u) ? (_9084 | (((_9086 == 2047u) && _9089) ? (2143289344u | _9092) : 2139095040u)) : (_9084 | ((((_9086 - 896u) << 23u) + _9092) + uint((_9093 > 268435456u) || ((_9093 == 268435456u) && ((_9092 & 1u) != 0u)))))))) : _9143);
                                    float _9146 = _8984 ? _9145 : _9143;
                                    uint _9147 = asuint(_9146);
                                    precise float _9148 = _8855 * _9146;
                                    bool _9150 = _9146 == 0.0f;
                                    float _9153 = _8984 ? (((_8855 == 0.0f) || _9150) ? 0.0f : _9148) : _8816;
                                    precise float _9155 = _8864 * _9146;
                                    float _9159 = _8984 ? (((_8864 == 0.0f) || _9150) ? 0.0f : _9155) : _8782;
                                    precise float _9161 = _8873 * _9146;
                                    float _9165 = _8984 ? (((_8873 == 0.0f) || _9150) ? 0.0f : _9161) : _8805;
                                    precise float _9167 = _8918 * _9146;
                                    float _9171 = _8984 ? (((_8918 == 0.0f) || _9150) ? 0.0f : _9167) : _8695;
                                    precise float _9173 = _8927 * _9146;
                                    float _9177 = _8984 ? (((_8927 == 0.0f) || _9150) ? 0.0f : _9173) : _8727;
                                    precise float _9179 = _8936 * _9146;
                                    float _9183 = _8984 ? (((_8936 == 0.0f) || _9150) ? 0.0f : _9179) : _8690;
                                    uint _9190;
                                    uint _9192;
                                    uint _9194;
                                    bool _10586;
                                    bool _10707;
                                    uint _9185 = 0u;
                                    uint _9187 = _9079;
                                    uint _9189 = _9147;
                                    uint _9191 = _8766;
                                    uint _9193 = _8651;
                                    bool _9202;
                                    bool _9208;
                                    for (;;)
                                    {
                                        _59[_177] = uint(WaveActiveAnyTrue(!(!_8983)));
                                        GroupMemoryBarrierWithGroupSync();
                                        uint _9199 = _59[_172];
                                        uint _9200 = _59[_179];
                                        GroupMemoryBarrierWithGroupSync();
                                        _9202 = (_9199 | _9200) == 0u;
                                        _59[_177] = uint(WaveActiveAnyTrue(_8983));
                                        GroupMemoryBarrierWithGroupSync();
                                        uint _9205 = _59[_172];
                                        uint _9206 = _59[_179];
                                        GroupMemoryBarrierWithGroupSync();
                                        _9208 = (_9205 | _9206) != 0u;
                                        bool _9219;
                                        if (_9202)
                                        {
                                            _9219 = _9208;
                                            _9190 = _9189;
                                            _9192 = _9191;
                                            _9194 = _9193;
                                        }
                                        else
                                        {
                                            uint _9209 = _8984 ? 0u : _9191;
                                            uint _9210 = _8984 ? _9187 : _9189;
                                            uint _9211 = _8984 ? 0u : _9193;
                                            if (_8984)
                                            {
                                                heap_rwtex3d(_1606)[uint3(_6353, _6348, _9210)] = float4(_9153, _9159, _9165, asfloat(_9209));
                                            }
                                            if (_8984)
                                            {
                                                heap_rwtex3d(_1625)[uint3(_6353, _6348, _9210)] = float4(_9171, _9177, _9183, asfloat(_9211));
                                            }
                                            _9219 = int(_9187) >= int(_9082);
                                            _9190 = _9210;
                                            _9192 = _9209;
                                            _9194 = _9211;
                                        }
                                        if (_9219)
                                        {
                                            _10707 = false;
                                            _10586 = false;
                                            break;
                                        }
                                        else
                                        {
                                            uint _9186 = _9185 + 1u;
                                            if (_9186 < 4096u)
                                            {
                                                _9185 = _9186;
                                                _9187++;
                                                _9189 = _9190;
                                                _9191 = _9192;
                                                _9193 = _9194;
                                                continue;
                                            }
                                            else
                                            {
                                                _10707 = true;
                                                _10586 = true;
                                                break;
                                            }
                                        }
                                    }
                                    if (_10586)
                                    {
                                        _10708 = _10707;
                                        _10582 = -1;
                                        _10593 = _6385;
                                        _10595 = _6387;
                                        _10597 = _6389;
                                        _10599 = _6391;
                                        _10601 = _6393;
                                        _10603 = _6395;
                                        _10605 = _6397;
                                        _10607 = _1713;
                                        _10609 = _6584;
                                        _10611 = _6598;
                                        break;
                                    }
                                    _10696 = _9190;
                                    _10697 = _9029;
                                    _10698 = asuint(_9153);
                                    _10699 = asuint(_9159);
                                    _10700 = asuint(_9165);
                                    _10701 = _9192;
                                    _10702 = asuint(_9171);
                                    _10703 = asuint(_9177);
                                    _10704 = asuint(_9183);
                                    _10705 = _9194;
                                }
                                _6381 = _10696;
                                _6383 = _10697;
                                _6399 = _10698;
                                _6401 = _10699;
                                _6403 = _10700;
                                _6405 = _10701;
                                _6407 = _10702;
                                _6409 = _10703;
                                _6411 = _10704;
                                _6413 = _10705;
                            }
                            if (_6361 > 5u)
                            {
                                _10708 = false;
                                _10582 = 2;
                                _10593 = _6385;
                                _10595 = _6387;
                                _10597 = _6389;
                                _10599 = _6391;
                                _10601 = _6393;
                                _10603 = _6395;
                                _10605 = _6397;
                                _10607 = _6399;
                                _10609 = _6584;
                                _10611 = _6598;
                                break;
                            }
                            else
                            {
                                uint _6359 = _6358 + 1u;
                                bool _9225 = _6454 && (_6560 ? _6741 : true);
                                if (_6359 < 4096u)
                                {
                                    _6358 = _6359;
                                    _6360 = _6361;
                                    _6362 = _6598 ? _6391 : _6362;
                                    _6364 = _6598 ? _6395 : _6364;
                                    _6366 = _6598 ? _6389 : _6366;
                                    _6368 = _6598 ? _6393 : _6368;
                                    _6370 = _6598 ? _6397 : _6370;
                                    _6372 = _6598 ? _6387 : _6372;
                                    _6374 = _6598 ? _6385 : _6374;
                                    _6376 = _6377;
                                    _6378 = _6379;
                                    _6380 = _6381;
                                    _6382 = _6383;
                                    _6384 = _6385;
                                    _6386 = _6387;
                                    _6388 = _6389;
                                    _6390 = _6391;
                                    _6392 = _6393;
                                    _6394 = _6395;
                                    _6396 = _6397;
                                    _6398 = _6399;
                                    _6400 = _6401;
                                    _6402 = _6403;
                                    _6404 = _6405;
                                    _6406 = _6407;
                                    _6408 = _6409;
                                    _6410 = _6411;
                                    _6412 = _6413;
                                    _6414 = _6415;
                                    _6416 = _6417;
                                    _6418 = _6419;
                                    _6420 = _6421;
                                    _6422 = _6423;
                                    _6424 = _6425;
                                    _6426 = _6427;
                                    _6428 = _6429;
                                    _6430 = _6431;
                                    _6432 = _6433;
                                    _6434 = _6435;
                                    _6436 = _6437;
                                    _6438 = _6439;
                                    _6440 = _6441;
                                    _6442 = _6443;
                                    _6444 = _6445;
                                    _6446 = _6447;
                                    _6448 = _6449;
                                    _6450 = _6451;
                                    _6452 = _6453;
                                    _6454 = _6577 ? (_6575 ? (_6573 ? (_6454 && _6741) : _9225) : _9225) : _9225;
                                    continue;
                                }
                                else
                                {
                                    _10708 = true;
                                    _10582 = -1;
                                    _10593 = _6385;
                                    _10595 = _6387;
                                    _10597 = _6389;
                                    _10599 = _6391;
                                    _10601 = _6393;
                                    _10603 = _6395;
                                    _10605 = _6397;
                                    _10607 = _6399;
                                    _10609 = _6584;
                                    _10611 = _6598;
                                    break;
                                }
                            }
                        }
                        uint _9230;
                        uint _9231;
                        uint _9232;
                        uint _9233;
                        uint _9234;
                        uint _9235;
                        uint _9236;
                        uint _9237;
                        bool _10577;
                        switch (_10582)
                        {
                            case 0:
                            {
                                _9230 = _6384;
                                _9231 = _6386;
                                _9232 = _6388;
                                _9233 = _6390;
                                _9234 = _6392;
                                _9235 = _6394;
                                _9236 = _6396;
                                _9237 = _6563;
                                _10577 = true;
                                break;
                            }
                            case 1:
                            {
                                _9230 = _6384;
                                _9231 = _6386;
                                _9232 = _6388;
                                _9233 = _6390;
                                _9234 = _6392;
                                _9235 = _6394;
                                _9236 = _6396;
                                _9237 = _10609;
                                _10577 = true;
                                break;
                            }
                            case 2:
                            {
                                _9230 = _10593;
                                _9231 = _10595;
                                _9232 = _10597;
                                _9233 = _10599;
                                _9234 = _10601;
                                _9235 = _10603;
                                _9236 = _10605;
                                _9237 = _10611 ? 0u : _10607;
                                _10577 = true;
                                break;
                            }
                            default:
                            {
                                _9230 = _1713;
                                _9231 = _1713;
                                _9232 = _1713;
                                _9233 = _1713;
                                _9234 = _1713;
                                _9235 = _1713;
                                _9236 = _1713;
                                _9237 = _1713;
                                _10577 = false;
                                break;
                            }
                        }
                        uint _10614;
                        uint _10618;
                        uint _10622;
                        uint _10626;
                        uint _10630;
                        uint _10634;
                        uint _10638;
                        uint _10642;
                        uint _10646;
                        uint _10650;
                        uint _10654;
                        uint _10658;
                        uint _10662;
                        uint _10666;
                        uint _10670;
                        uint _10674;
                        uint _10678;
                        uint _10682;
                        uint _10686;
                        uint _10690;
                        uint _10694;
                        bool _10712;
                        if (_10577)
                        {
                            bool _9238 = 4294967295u == _9237;
                            bool _9240 = (_9238 ? _1022 : true) || _476;
                            bool _9241 = !_9240;
                            _59[_196] = uint(WaveActiveAnyTrue(_9241));
                            GroupMemoryBarrierWithGroupSync();
                            uint _9244 = _59[131u];
                            uint _9245 = _59[132u];
                            GroupMemoryBarrierWithGroupSync();
                            bool _9249 = _9238 && _1030;
                            _59[_177] = asuint(WaveActiveSum(asfloat(_9249 ? _6370 : 0u)));
                            GroupMemoryBarrierWithGroupSync();
                            uint _9254 = _59[_172];
                            uint _9255 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            precise float _9258 = asfloat(_9254) + asfloat(_9255);
                            _59[_177] = asuint(WaveActiveSum(asfloat(_9249 ? _6368 : 0u)));
                            GroupMemoryBarrierWithGroupSync();
                            uint _9263 = _59[_172];
                            uint _9264 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            precise float _9267 = asfloat(_9263) + asfloat(_9264);
                            _59[_177] = asuint(WaveActiveSum(asfloat(_9249 ? _6364 : 0u)));
                            GroupMemoryBarrierWithGroupSync();
                            uint _9272 = _59[_172];
                            uint _9273 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            precise float _9276 = asfloat(_9272) + asfloat(_9273);
                            bool _9277 = _9249 && _9241;
                            uint _9278 = _9277 ? 0u : _1213;
                            uint _9279 = _9277 ? 1072693248u : asuint(_1245);
                            double _9282 = asdouble(_9249 ? _9278 : 0u, _9249 ? _9279 : 0u);
                            double _9284 = WaveActiveSum(_9282);
                            uint2 _9285 = split_double(_9284);
                            _59[_177] = _9285.x;
                            GroupMemoryBarrierWithGroupSync();
                            uint _9288 = _59[_172];
                            uint _9289 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            _59[_177] = _9285.y;
                            GroupMemoryBarrierWithGroupSync();
                            uint _9290 = _59[_172];
                            uint _9291 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            precise double _9296 = asdouble(_9288, _9290) + asdouble(_9289, _9291);
                            uint2 _9297 = split_double(_9296);
                            uint _9298 = _9297.x;
                            double _9299 = WaveActiveSum(_9282);
                            uint2 _9300 = split_double(_9299);
                            _59[_177] = _9300.x;
                            GroupMemoryBarrierWithGroupSync();
                            uint _9303 = _59[_172];
                            uint _9304 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            _59[_177] = _9300.y;
                            GroupMemoryBarrierWithGroupSync();
                            uint _9305 = _59[_172];
                            uint _9306 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            precise double _9311 = asdouble(_9303, _9305) + asdouble(_9304, _9306);
                            uint2 _9312 = split_double(_9311);
                            uint _9313 = _9312.y;
                            _59[_177] = asuint(WaveActiveSum(asfloat(_9249 ? _6374 : 0u)));
                            GroupMemoryBarrierWithGroupSync();
                            uint _9318 = _59[_172];
                            uint _9319 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            float _9322 = asfloat(_9318) + asfloat(_9319);
                            _59[_177] = asuint(WaveActiveSum(asfloat(_9249 ? _6372 : 0u)));
                            GroupMemoryBarrierWithGroupSync();
                            uint _9327 = _59[_172];
                            uint _9328 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            float _9331 = asfloat(_9327) + asfloat(_9328);
                            _59[_177] = asuint(WaveActiveSum(asfloat(_9249 ? _6366 : 0u)));
                            GroupMemoryBarrierWithGroupSync();
                            uint _9336 = _59[_172];
                            uint _9337 = _59[_179];
                            GroupMemoryBarrierWithGroupSync();
                            float _9340 = asfloat(_9336) + asfloat(_9337);
                            bool _9342 = _1193 ? (_1190 ? _1022 : true) : true;
                            bool _9343 = _9238 ? _9342 : true;
                            bool _9344 = _9343 || _9240;
                            bool _9345 = !_9344;
                            bool _9346 = WaveActiveAnyTrue(_9345);
                            bool _9348 = (!_9346) || (!((_9244 | _9245) != 0u));
                            bool _9351 = _1193 && (_1190 && _1030);
                            bool _9352 = _9238 && _9351;
                            bool _9353 = _9352 && _9345;
                            float _9354 = asfloat(_9278);
                            float _9355 = _9353 ? _6482 : _9354;
                            uint _9383;
                            uint _9384;
                            uint _9385;
                            if (!_9348)
                            {
                                uint _9356 = 576u + _1962;
                                uint _9365 = 592u + _1962;
                                uint _9374 = 596u + _1962;
                                _9383 = heap_bab(_1951).Load(min(((_9356 < _1962) ? 576u : _9356), 2147483584u));
                                _9384 = heap_bab(_1951).Load(min(((_9365 < _1962) ? 592u : _9365), 2147483584u));
                                _9385 = heap_bab(_1951).Load(min(((_9374 < _1962) ? 596u : _9374), 2147483584u));
                            }
                            else
                            {
                                _9383 = 0u;
                                _9384 = 0u;
                                _9385 = 0u;
                            }
                            precise float _9387 = 1.0f / asfloat(_9383);
                            float _9388 = _9353 ? _9387 : _1222;
                            float _9389 = asfloat(_9384);
                            precise float _9390 = 68.0f * _9389;
                            float _9393 = _9353 ? ((_9389 == 0.0f) ? 0.0f : _9390) : _1199;
                            precise float _9394 = _9355 * _9388;
                            bool _9396 = _9388 == 0.0f;
                            precise float _9401 = _6525 * _9388;
                            float _9406 = asfloat(_9279);
                            float _9408 = asfloat(_9385);
                            float _9414 = _9353 ? log2(_9353 ? mad(_9353 ? clamp(((_9355 == 0.0f) || _9396) ? 0.0f : _9394, 0.0f, 1.0f) : _9354, _9408, 1.0f) : _9354) : _9354;
                            float _9416 = _9353 ? log2(_9353 ? mad(_9353 ? clamp(((_6525 == 0.0f) || _9396) ? 0.0f : _9401, 0.0f, 1.0f) : _9406, _9408, 1.0f) : _9406) : _9406;
                            precise float _9417 = _9393 * _9414;
                            bool _9418 = _9393 == 0.0f;
                            float _9422 = _9353 ? ((_9418 || (_9414 == 0.0f)) ? 0.0f : _9417) : _9354;
                            uint _9423 = asuint(_9422);
                            precise float _9426 = _9393 * _9416;
                            float _9430 = _9353 ? ((_9418 || (_9416 == 0.0f)) ? 0.0f : _9426) : _9406;
                            uint _9433 = _9353 ? (1u + (_9353 ? uint(int(_9422)) : _9423)) : _9423;
                            uint _9435 = _9353 ? uint(int(_9430)) : asuint(_9430);
                            uint _9438 = _9353 ? ((int(67u) < int(_9433)) ? 67u : _9433) : _9423;
                            bool _9439 = int(_9435) <= int(_9438);
                            bool _9441 = (_9439 ? _9343 : true) || _9344;
                            bool _9442 = !_9441;
                            bool _9443 = WaveActiveAnyTrue(_9442);
                            bool _9445 = (!_9443) || _9348;
                            bool _9446 = !_9445;
                            bool _9447 = _9439 && _9352;
                            bool _9448 = _9447 && _9442;
                            uint _9449 = _9313 & 2147483648u;
                            uint _9451 = (_9313 >> 20u) & 2047u;
                            uint _9452 = _9313 & 1048575u;
                            bool _9454 = (_9452 | _9298) != 0u;
                            uint _9457 = (_9452 << 3u) | (_9298 >> 29u);
                            uint _9458 = _9298 & 536870911u;
                            uint _9471 = 8388608u | _9457;
                            uint _9472 = 897u - _9451;
                            uint _9474 = (_9472 < 1u) ? 1u : _9472;
                            uint _9476 = (_9474 > 23u) ? 23u : _9474;
                            uint _9477 = _9471 >> _9476;
                            uint _9479 = _9471 << (32u - _9476);
                            precise float _9509 = 1.0f / (_9448 ? asfloat((_9451 < 874u) ? (_9449 | uint((_9451 == 873u) && _9454)) : ((_9451 < 897u) ? (_9449 | (_9477 + uint(((_9479 >> 31u) != 0u) && ((((_9479 & 2147483647u) | _9458) != 0u) || ((_9477 & 1u) != 0u))))) : ((_9451 >= 1151u) ? (_9449 | (((_9451 == 2047u) && _9454) ? (2143289344u | _9457) : 2139095040u)) : (_9449 | ((((_9451 - 896u) << 23u) + _9457) + uint((_9458 > 268435456u) || ((_9458 == 268435456u) && ((_9457 & 1u) != 0u)))))))) : _9388);
                            float _9510 = _9448 ? _9509 : _1231;
                            uint _9511 = asuint(_9510);
                            precise float _9512 = _9258 * _9510;
                            bool _9514 = _9510 == 0.0f;
                            float _9517 = _9448 ? (((_9258 == 0.0f) || _9514) ? 0.0f : _9512) : _9388;
                            precise float _9519 = _9267 * _9510;
                            float _9523 = _9448 ? (((_9267 == 0.0f) || _9514) ? 0.0f : _9519) : _9393;
                            precise float _9525 = _9276 * _9510;
                            float _9529 = _9448 ? (((_9276 == 0.0f) || _9514) ? 0.0f : _9525) : _1227;
                            float _9531 = _9322 * _9510;
                            float _9535 = _9448 ? _9531 : _1235;
                            uint _9536 = asuint(_9535);
                            float _9537 = _9331 * _9510;
                            float _9541 = _9448 ? _9537 : _1697;
                            float _9543 = _9340 * _9510;
                            float _9547 = _9448 ? _9543 : _1701;
                            uint _9551;
                            _9551 = _9435;
                            uint _9554;
                            uint _9556;
                            bool _9560;
                            bool _9578;
                            bool _10589;
                            bool _10709;
                            uint _9549 = 0u;
                            uint _9553 = _9511;
                            uint _9555 = _1694;
                            bool _9557 = _9447;
                            bool _9559 = _9447;
                            bool _9561;
                            bool _9563;
                            for (;;)
                            {
                                _9561 = !_9557;
                                _9563 = !(_9561 || _9441);
                                bool _9564 = WaveActiveAnyTrue(_9563);
                                bool _9568 = _9557 && _9563;
                                uint _9569 = _9568 ? 0u : _9553;
                                _9556 = _9568 ? 0u : _9555;
                                if (_9568)
                                {
                                    heap_rwtex3d(_1606)[uint3(_6353, _6348, _9551)] = float4(_9517, _9523, _9529, asfloat(_9569));
                                }
                                if (_9568)
                                {
                                    heap_rwtex3d(_1625)[uint3(_6353, _6348, _9551)] = float4(_9535, _9541, _9547, asfloat(_9556));
                                }
                                _9554 = (_9557 && _9442) ? (1u + _9551) : _9569;
                                _9578 = int(_9551) >= int(_9438);
                                _9560 = _9578 ? _9561 : true;
                                if ((_9559 && _9560) && _9446)
                                {
                                    bool _9558 = _9578 ? false : _9557;
                                    uint _9550 = _9549 + 1u;
                                    if (_9550 < 4096u)
                                    {
                                        _9549 = _9550;
                                        _9551 = (_9558 && _9442) ? _9554 : _9551;
                                        _9553 = _9554;
                                        _9555 = _9556;
                                        _9557 = _9558;
                                        _9559 = _9560;
                                        continue;
                                    }
                                    else
                                    {
                                        _10709 = true;
                                        _10589 = false;
                                        break;
                                    }
                                }
                                else
                                {
                                    _10709 = false;
                                    _10589 = true;
                                    break;
                                }
                            }
                            uint _10613;
                            uint _10617;
                            uint _10621;
                            uint _10625;
                            uint _10629;
                            uint _10633;
                            uint _10637;
                            uint _10641;
                            uint _10645;
                            uint _10649;
                            uint _10653;
                            uint _10657;
                            uint _10661;
                            uint _10665;
                            uint _10669;
                            uint _10673;
                            uint _10677;
                            uint _10681;
                            uint _10685;
                            uint _10689;
                            uint _10693;
                            bool _10711;
                            if (_10589)
                            {
                                bool _9582 = (_9238 ? false : _1030) && _477;
                                uint _9583 = _9582 ? _9233 : _6362;
                                uint _9587 = _9582 ? _9232 : _6366;
                                uint _9588 = _9582 ? _9231 : _6372;
                                uint _9589 = _9582 ? _9230 : _6374;
                                float4 _9605 = heap_tex2d(min(tbl_44, NULL_SLOT)).SampleLevel(_55, float2(_228, _232), 0.0f);
                                uint _9624 = tbl_41;
                                bool _9626 = (_9624 >> 31u) != 0u;
                                float _9645 = asfloat(heap_bab(min((_9626 ? HEAP_VIEW_SLOT : _9624), NULL_SLOT)).Load(min((_9626 ? (_9624 << 4u) : ld_0), 2147483584u)));
                                float _9646 = asfloat(_1031 ? asuint(_9605.x) : asuint(_9517));
                                float _9647 = asfloat(_9582 ? _9236 : _6370);
                                uint _9650 = asuint(_1031 ? mad(_9645, _9646, _9647) : _9647);
                                float _9651 = asfloat(_1031 ? asuint(_9605.y) : asuint(_9523));
                                float _9652 = asfloat(_9582 ? _9234 : _6368);
                                uint _9655 = asuint(_1031 ? mad(_9645, _9651, _9652) : _9652);
                                float _9656 = asfloat(_1031 ? asuint(_9605.z) : asuint(_9529));
                                float _9657 = asfloat(_9582 ? _9235 : _6364);
                                uint _9660 = asuint(_1031 ? mad(_9645, _9656, _9657) : _9657);
                                _59[_177] = asuint(WaveActiveSum(asfloat(_1030 ? _9650 : 0u)));
                                GroupMemoryBarrierWithGroupSync();
                                uint _9665 = _59[_172];
                                uint _9666 = _59[_179];
                                GroupMemoryBarrierWithGroupSync();
                                float _9669 = asfloat(_9665) + asfloat(_9666);
                                _59[_177] = asuint(WaveActiveSum(asfloat(_1030 ? _9655 : 0u)));
                                GroupMemoryBarrierWithGroupSync();
                                uint _9674 = _59[_172];
                                uint _9675 = _59[_179];
                                GroupMemoryBarrierWithGroupSync();
                                float _9678 = asfloat(_9674) + asfloat(_9675);
                                _59[_177] = asuint(WaveActiveSum(asfloat(_1030 ? _9660 : 0u)));
                                GroupMemoryBarrierWithGroupSync();
                                uint _9683 = _59[_172];
                                uint _9684 = _59[_179];
                                GroupMemoryBarrierWithGroupSync();
                                float _9687 = asfloat(_9683) + asfloat(_9684);
                                uint _9688 = _1031 ? 0u : _9438;
                                uint _9689 = _1031 ? 1072693248u : _9551;
                                double _9692 = asdouble(_1030 ? _9688 : 0u, _1030 ? _9689 : 0u);
                                double _9694 = WaveActiveSum(_9692);
                                uint2 _9695 = split_double(_9694);
                                _59[_177] = _9695.x;
                                GroupMemoryBarrierWithGroupSync();
                                uint _9698 = _59[_172];
                                uint _9699 = _59[_179];
                                GroupMemoryBarrierWithGroupSync();
                                _59[_177] = _9695.y;
                                GroupMemoryBarrierWithGroupSync();
                                uint _9700 = _59[_172];
                                uint _9701 = _59[_179];
                                GroupMemoryBarrierWithGroupSync();
                                precise double _9706 = asdouble(_9698, _9700) + asdouble(_9699, _9701);
                                uint2 _9707 = split_double(_9706);
                                uint _9708 = _9707.x;
                                double _9709 = WaveActiveSum(_9692);
                                uint2 _9710 = split_double(_9709);
                                _59[_177] = _9710.x;
                                GroupMemoryBarrierWithGroupSync();
                                uint _9713 = _59[_172];
                                uint _9714 = _59[_179];
                                GroupMemoryBarrierWithGroupSync();
                                _59[_177] = _9710.y;
                                GroupMemoryBarrierWithGroupSync();
                                uint _9715 = _59[_172];
                                uint _9716 = _59[_179];
                                GroupMemoryBarrierWithGroupSync();
                                precise double _9721 = asdouble(_9713, _9715) + asdouble(_9714, _9716);
                                uint2 _9722 = split_double(_9721);
                                uint _9723 = _9722.y;
                                _59[_177] = asuint(WaveActiveSum(asfloat(_1030 ? _9589 : 0u)));
                                GroupMemoryBarrierWithGroupSync();
                                uint _9728 = _59[_172];
                                uint _9729 = _59[_179];
                                GroupMemoryBarrierWithGroupSync();
                                float _9732 = asfloat(_9728) + asfloat(_9729);
                                _59[_177] = asuint(WaveActiveSum(asfloat(_1030 ? _9588 : 0u)));
                                GroupMemoryBarrierWithGroupSync();
                                uint _9737 = _59[_172];
                                uint _9738 = _59[_179];
                                GroupMemoryBarrierWithGroupSync();
                                float _9741 = asfloat(_9737) + asfloat(_9738);
                                _59[_177] = asuint(WaveActiveSum(asfloat(_1030 ? _9587 : 0u)));
                                GroupMemoryBarrierWithGroupSync();
                                uint _9746 = _59[_172];
                                uint _9747 = _59[_179];
                                GroupMemoryBarrierWithGroupSync();
                                float _9750 = asfloat(_9746) + asfloat(_9747);
                                bool _9751 = _9342 || _476;
                                bool _9752 = !_9751;
                                bool _9753 = WaveActiveAnyTrue(_9752);
                                bool _9754 = !_9753;
                                bool _9756 = _9351 && _9752;
                                uint _9758 = _9756 ? (_186 >> 3u) : _9688;
                                uint _9760 = _9756 ? (_187 >> 3u) : _9689;
                                uint _9806;
                                uint _9807;
                                uint _9808;
                                uint _9809;
                                if (!_9754)
                                {
                                    uint _9779 = 576u + _1962;
                                    uint _9788 = 592u + _1962;
                                    uint _9797 = 596u + _1962;
                                    _9806 = _9756 ? asuint(heap_tex2d(min(tbl_45, NULL_SLOT)).Load(int3(uint2(_9758, _9760), 0u)).x) : _9688;
                                    _9807 = heap_bab(_1951).Load(min(((_9779 < _1962) ? 576u : _9779), 2147483584u));
                                    _9808 = heap_bab(_1951).Load(min(((_9788 < _1962) ? 592u : _9788), 2147483584u));
                                    _9809 = heap_bab(_1951).Load(min(((_9797 < _1962) ? 596u : _9797), 2147483584u));
                                }
                                else
                                {
                                    _9806 = _9758;
                                    _9807 = 0u;
                                    _9808 = 0u;
                                    _9809 = 0u;
                                }
                                precise float _9811 = 1.0f / asfloat(_9807);
                                float _9812 = _9756 ? _9811 : _228;
                                float _9813 = asfloat(_9808);
                                precise float _9814 = 68.0f * _9813;
                                float _9817 = _9756 ? ((_9813 == 0.0f) ? 0.0f : _9814) : _232;
                                precise float _9818 = _963 * _9812;
                                bool _9820 = _9812 == 0.0f;
                                float _9824 = asfloat(_9760);
                                float _9826 = asfloat(_9809);
                                float _9830 = _9756 ? log2(_9756 ? mad(_9756 ? clamp(((_963 == 0.0f) || _9820) ? 0.0f : _9818, 0.0f, 1.0f) : _9824, _9826, 1.0f) : _9824) : _9824;
                                precise float _9831 = _9817 * _9830;
                                bool _9832 = _9817 == 0.0f;
                                float _9836 = _9756 ? ((_9832 || (_9830 == 0.0f)) ? 0.0f : _9831) : _9824;
                                uint _9839 = _9756 ? uint(int(_9836)) : asuint(_9836);
                                float _9840 = asfloat(_9806);
                                precise float _9841 = _9840 * _9812;
                                float _9850 = _9756 ? log2(_9756 ? mad(_9756 ? clamp(((_9840 == 0.0f) || _9820) ? 0.0f : _9841, 0.0f, 1.0f) : _9840, _9826, 1.0f) : _9840) : _228;
                                precise float _9851 = _9817 * _9850;
                                float _9855 = _9756 ? ((_9832 || (_9850 == 0.0f)) ? 0.0f : _9851) : _9840;
                                uint _9856 = asuint(_9855);
                                uint _9860 = _9756 ? (1u + (_9756 ? uint(int(_9855)) : _9856)) : _9856;
                                uint _9863 = _9756 ? ((int(67u) < int(_9860)) ? 67u : _9860) : _9856;
                                bool _9864 = int(_9839) <= int(_9863);
                                bool _9866 = (_9864 ? _9342 : true) || _9751;
                                bool _9867 = !_9866;
                                bool _9868 = WaveActiveAnyTrue(_9867);
                                bool _9870 = (!_9868) || _9754;
                                bool _9871 = !_9870;
                                bool _9872 = _9864 && _9351;
                                bool _9873 = _9872 && _9867;
                                uint _9874 = _9723 & 2147483648u;
                                uint _9876 = (_9723 >> 20u) & 2047u;
                                uint _9877 = _9723 & 1048575u;
                                bool _9879 = (_9877 | _9708) != 0u;
                                uint _9882 = (_9877 << 3u) | (_9708 >> 29u);
                                uint _9883 = _9708 & 536870911u;
                                uint _9896 = 8388608u | _9882;
                                uint _9897 = 897u - _9876;
                                uint _9899 = (_9897 < 1u) ? 1u : _9897;
                                uint _9901 = (_9899 > 23u) ? 23u : _9899;
                                uint _9902 = _9896 >> _9901;
                                uint _9904 = _9896 << (32u - _9901);
                                precise float _9934 = 1.0f / (_9873 ? asfloat((_9876 < 874u) ? (_9874 | uint((_9876 == 873u) && _9879)) : ((_9876 < 897u) ? (_9874 | (_9902 + uint(((_9904 >> 31u) != 0u) && ((((_9904 & 2147483647u) | _9883) != 0u) || ((_9902 & 1u) != 0u))))) : ((_9876 >= 1151u) ? (_9874 | (((_9876 == 2047u) && _9879) ? (2143289344u | _9882) : 2139095040u)) : (_9874 | ((((_9876 - 896u) << 23u) + _9882) + uint((_9883 > 268435456u) || ((_9883 == 268435456u) && ((_9882 & 1u) != 0u)))))))) : _9850);
                                float _9935 = _9873 ? _9934 : _9646;
                                uint _9936 = asuint(_9935);
                                float _9937 = _9669 * _9935;
                                float _9942 = _9873 ? _9937 : _9850;
                                float _9944 = _9678 * _9935;
                                float _9948 = _9873 ? _9944 : _9817;
                                float _9950 = _9687 * _9935;
                                float _9954 = _9873 ? _9950 : _963;
                                float _9956 = _9732 * _9935;
                                float _9960 = _9873 ? _9956 : _9651;
                                float _9962 = _9741 * _9935;
                                float _9966 = _9873 ? _9962 : _9656;
                                float _9968 = _9750 * _9935;
                                float _9973 = _9873 ? _9968 : asfloat(_9554);
                                uint _9980;
                                uint _9982;
                                bool _9986;
                                bool _10004;
                                bool _10591;
                                bool _10710;
                                uint _9975 = 0u;
                                uint _9977 = _9839;
                                uint _9979 = _9936;
                                uint _9981 = _9536;
                                bool _9983 = _9872;
                                bool _9985 = _9872;
                                bool _9987;
                                bool _9989;
                                for (;;)
                                {
                                    _9987 = !_9983;
                                    _9989 = !(_9987 || _9866);
                                    bool _9990 = WaveActiveAnyTrue(_9989);
                                    bool _9994 = _9983 && _9989;
                                    uint _9995 = _9994 ? 0u : _9979;
                                    _9982 = _9994 ? 0u : _9981;
                                    if (_9994)
                                    {
                                        heap_rwtex3d(_1606)[uint3(_6353, _6348, _9977)] = float4(_9942, _9948, _9954, asfloat(_9995));
                                    }
                                    if (_9994)
                                    {
                                        heap_rwtex3d(_1625)[uint3(_6353, _6348, _9977)] = float4(_9960, _9966, _9973, asfloat(_9982));
                                    }
                                    _9980 = (_9983 && _9867) ? (1u + _9977) : _9995;
                                    _10004 = int(_9977) >= int(_9863);
                                    _9986 = _10004 ? _9987 : true;
                                    if ((_9985 && _9986) && _9871)
                                    {
                                        bool _9984 = _10004 ? false : _9983;
                                        uint _9976 = _9975 + 1u;
                                        if (_9976 < 4096u)
                                        {
                                            _9975 = _9976;
                                            _9977 = (_9984 && _9867) ? _9980 : _9977;
                                            _9979 = _9980;
                                            _9981 = _9982;
                                            _9983 = _9984;
                                            _9985 = _9986;
                                            continue;
                                        }
                                        else
                                        {
                                            _10710 = true;
                                            _10591 = false;
                                            break;
                                        }
                                    }
                                    else
                                    {
                                        _10710 = false;
                                        _10591 = true;
                                        break;
                                    }
                                }
                                uint _10612;
                                uint _10616;
                                uint _10620;
                                uint _10624;
                                uint _10628;
                                uint _10632;
                                uint _10636;
                                uint _10640;
                                uint _10644;
                                uint _10648;
                                uint _10652;
                                uint _10656;
                                uint _10660;
                                uint _10664;
                                uint _10668;
                                uint _10672;
                                uint _10676;
                                uint _10680;
                                uint _10684;
                                uint _10688;
                                uint _10692;
                                if (_10591)
                                {
                                    _10612 = _9863;
                                    _10616 = _9583;
                                    _10620 = asuint(_9942);
                                    _10624 = asuint(_9948);
                                    _10628 = asuint(_9954);
                                    _10632 = _9980;
                                    _10636 = asuint(_9960);
                                    _10640 = asuint(_9966);
                                    _10644 = asuint(_9973);
                                    _10648 = _9982;
                                    _10652 = asuint(_9541);
                                    _10656 = asuint(_9547);
                                    _10660 = _9556;
                                    _10664 = _1724;
                                    _10668 = asuint(_1822);
                                    _10672 = _9660;
                                    _10676 = _9587;
                                    _10680 = _9655;
                                    _10684 = _9650;
                                    _10688 = _9588;
                                    _10692 = _9589;
                                }
                                else
                                {
                                    _10612 = _1713;
                                    _10616 = _1713;
                                    _10620 = _1713;
                                    _10624 = _1713;
                                    _10628 = _1713;
                                    _10632 = _1713;
                                    _10636 = _1713;
                                    _10640 = _1713;
                                    _10644 = _1713;
                                    _10648 = _1713;
                                    _10652 = _1713;
                                    _10656 = _1713;
                                    _10660 = _1713;
                                    _10664 = _1713;
                                    _10668 = _1713;
                                    _10672 = _1713;
                                    _10676 = _1713;
                                    _10680 = _1713;
                                    _10684 = _1713;
                                    _10688 = _1713;
                                    _10692 = _1713;
                                }
                                _10613 = _10612;
                                _10617 = _10616;
                                _10621 = _10620;
                                _10625 = _10624;
                                _10629 = _10628;
                                _10633 = _10632;
                                _10637 = _10636;
                                _10641 = _10640;
                                _10645 = _10644;
                                _10649 = _10648;
                                _10653 = _10652;
                                _10657 = _10656;
                                _10661 = _10660;
                                _10665 = _10664;
                                _10669 = _10668;
                                _10673 = _10672;
                                _10677 = _10676;
                                _10681 = _10680;
                                _10685 = _10684;
                                _10689 = _10688;
                                _10693 = _10692;
                                _10711 = _10710;
                            }
                            else
                            {
                                _10613 = _1713;
                                _10617 = _1713;
                                _10621 = _1713;
                                _10625 = _1713;
                                _10629 = _1713;
                                _10633 = _1713;
                                _10637 = _1713;
                                _10641 = _1713;
                                _10645 = _1713;
                                _10649 = _1713;
                                _10653 = _1713;
                                _10657 = _1713;
                                _10661 = _1713;
                                _10665 = _1713;
                                _10669 = _1713;
                                _10673 = _1713;
                                _10677 = _1713;
                                _10681 = _1713;
                                _10685 = _1713;
                                _10689 = _1713;
                                _10693 = _1713;
                                _10711 = _10709;
                            }
                            _10614 = _10613;
                            _10618 = _10617;
                            _10622 = _10621;
                            _10626 = _10625;
                            _10630 = _10629;
                            _10634 = _10633;
                            _10638 = _10637;
                            _10642 = _10641;
                            _10646 = _10645;
                            _10650 = _10649;
                            _10654 = _10653;
                            _10658 = _10657;
                            _10662 = _10661;
                            _10666 = _10665;
                            _10670 = _10669;
                            _10674 = _10673;
                            _10678 = _10677;
                            _10682 = _10681;
                            _10686 = _10685;
                            _10690 = _10689;
                            _10694 = _10693;
                            _10712 = _10711;
                        }
                        else
                        {
                            _10614 = _1713;
                            _10618 = _1713;
                            _10622 = _1713;
                            _10626 = _1713;
                            _10630 = _1713;
                            _10634 = _1713;
                            _10638 = _1713;
                            _10642 = _1713;
                            _10646 = _1713;
                            _10650 = _1713;
                            _10654 = _1713;
                            _10658 = _1713;
                            _10662 = _1713;
                            _10666 = _1713;
                            _10670 = _1713;
                            _10674 = _1713;
                            _10678 = _1713;
                            _10682 = _1713;
                            _10686 = _1713;
                            _10690 = _1713;
                            _10694 = _1713;
                            _10712 = _10708;
                        }
                        _10615 = _10614;
                        _10619 = _10618;
                        _10623 = _10622;
                        _10627 = _10626;
                        _10631 = _10630;
                        _10635 = _10634;
                        _10639 = _10638;
                        _10643 = _10642;
                        _10647 = _10646;
                        _10651 = _10650;
                        _10655 = _10654;
                        _10659 = _10658;
                        _10663 = _10662;
                        _10667 = _10666;
                        _10671 = _10670;
                        _10675 = _10674;
                        _10679 = _10678;
                        _10683 = _10682;
                        _10687 = _10686;
                        _10691 = _10690;
                        _10695 = _10694;
                        _10573 = _10712;
                    }
                    else
                    {
                        _10615 = _1713;
                        _10619 = _1713;
                        _10623 = _1713;
                        _10627 = _1713;
                        _10631 = _1713;
                        _10635 = _1713;
                        _10639 = _1713;
                        _10643 = _1713;
                        _10647 = _1713;
                        _10651 = _1713;
                        _10655 = _1713;
                        _10659 = _1713;
                        _10663 = _1713;
                        _10667 = _1713;
                        _10671 = _1713;
                        _10675 = _1713;
                        _10679 = _1713;
                        _10683 = _1713;
                        _10687 = _1713;
                        _10691 = _1713;
                        _10695 = _1713;
                        _10573 = _10706;
                    }
                    if (_10573)
                    {
                        return;
                    }
                    _10012 = _10615;
                    _10013 = _10619;
                    _10014 = _10623;
                    _10015 = _10627;
                    _10016 = _10631;
                    _10017 = _10635;
                    _10018 = _10639;
                    _10019 = _10643;
                    _10020 = _10647;
                    _10021 = _10651;
                    _10022 = _10655;
                    _10023 = _10659;
                    _10024 = _10663;
                    _10025 = _10667;
                    _10026 = _10671;
                    _10027 = _10675;
                    _10028 = _10679;
                    _10029 = _10683;
                    _10030 = _10687;
                    _10031 = _10691;
                    _10032 = _10695;
                }
                bool _10034 = !(_475 || _476);
                if (!WaveActiveAnyTrue(_10034))
                {
                    return;
                }
                else
                {
                    bool _10037 = _488 && _10034;
                    bool _10056 = (0.0f == (_10037 ? ((((_842 | _861) & 2147483647u) == 0u) ? asfloat(_842 & _861) : max(_932, _860)) : asfloat(_10012))) && _488;
                    uint _10072 = tbl_41;
                    bool _10074 = (_10072 >> 31u) != 0u;
                    uint _10088 = _10074 ? (_10072 << 4u) : ld_0;
                    uint _10089 = 4u + _10088;
                    float _10096 = asfloat(heap_bab(min((_10074 ? HEAP_VIEW_SLOT : _10072), NULL_SLOT)).Load(min(((_10089 < _10088) ? 4u : _10089), 2147483584u)));
                    float _10097 = asfloat(_10030);
                    float _10098 = _10096 * _10097;
                    float _10105 = asfloat(_10029);
                    float _10106 = _10096 * _10105;
                    float _10112 = asfloat(_10027);
                    float _10113 = _10096 * _10112;
                    if (_10037)
                    {
                        heap_rwtex2d(_431)[uint2(_186, _187)] = float4(_10037 ? _10098 : asfloat(_10015), _10037 ? _10106 : asfloat(_10016), _10037 ? _10113 : asfloat(_10017), asfloat(_10037 ? 0u : _10018));
                    }
                    if (_10037)
                    {
                        heap_rwtex2d(_452)[uint2(_186, _187)] = float4(asfloat(_10037 ? (_10056 ? 0u : _10032) : _10019), asfloat(_10037 ? (_10056 ? 0u : _10031) : _10020), asfloat(_10037 ? (_10056 ? 0u : _10028) : _10021), asfloat(_10037 ? 1065353216u : _10022));
                    }
                    if (_10037)
                    {
                        heap_rwtex2d(_467)[uint2(_186, _187)] = float4(asfloat(_10013), asfloat(_10037 ? 0u : _842), asfloat(_10037 ? 0u : _861), asfloat(_10037 ? 0u : _10014));
                    }
                    if (_10037)
                    {
                        heap_rwtex2d(min(tbl_46, NULL_SLOT))[uint2(_186, _187)] = float4(asfloat(_10037 ? 0u : _10023), asfloat(_10037 ? 0u : _10024), asfloat(_10037 ? 0u : _10025), asfloat(_10037 ? 0u : _10026));
                    }
                    return;
                }
            }
        }
    }
}

[numthreads(64, 1, 1)]
[WaveSize(32)]
void main(SPIRV_Cross_Input stage_input)
{
    gl_WorkGroupID = stage_input.gl_WorkGroupID;
    comp_main();
}
