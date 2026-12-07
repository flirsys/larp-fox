// e5008781a83e9e6d, compute: a volumetric raymarch ([numthreads(8, 4, 1)]; one
// loop of up to 4096 steps with an early exit on accumulated values, per step
// texture samples, seven shadow PCF taps and stores into two RWTexture3D
// volumes at the same voxel). What the values mean is not read here; the
// arithmetic is the translation's, which is the console's.
//
// The code: the translation decompiled in two steps (dxil-spirv, then
// SPIRV-Cross; compute has no helper lanes, so no SPIR-V change was needed).
// Bindings restored as the translation makes them (README "Bindings"): user
// data b0 space0, 8 dwords, of which dword 4 and dword 5 are read as view
// tables' bases (through t252), dword 7 is added to SV_GroupID.x (the group
// base), and dword 6 is not read; t252 and t253 space1; the immediate
// samplers s0 to s6 and s7, a comparison sampler; heap views typed as the
// translation's handles (ByteAddressBuffer, Buffer<float4>, Texture1D/2D/3D
// and Texture2DArray<float4>, RWTexture2D<float4> and RWTexture2D<float>,
// RWTexture3D<float4>).
//
// Four changes from the translation, marked where they are. First: every view
// the march loop uses is resolved once before the loop and the resource
// reused inside. The translation re-resolved the same views every step (35
// handle creations and 35 table reads inside the loop, the same view up to
// four times a step, all from loop-invariant table bases): the inline
// resolutions, the named slot variables, the four constant-view groups
// (table read, top-bit test, shift, slot) and the views whose slots were
// already computed before the loop are declared once above the loop. Same
// table reads, same clamps, same handles, same loads and stores in the
// same order; only where the resolution executes changes.
//
// Second: the constants the march reads every step are read once. Every
// ByteAddressBuffer load in the loop reads a loop-invariant address (each
// derived only from user data and pre-loop values; the decompile re-read
// them each step, 403 static loads in the loop against the translation's
// 193). The loads on the every-step path (relative brace depth at most 2)
// are read once above the loop and every site reading one of those
// addresses uses the variable; addresses first read inside the inner
// refinement loop are read once above that loop. That is 231 of the 403
// sites; 172 stay in deeper branches (hoisting all 299 distinct values
// would keep them live across the whole march for mostly-exclusive
// branches). Same addresses, same clamps, same values; the buffers are
// read-only here (no stores to them anywhere) and the loop's only writes
// are the two RWTexture3D volume stores, so this assumes those volumes do
// not alias the constant and SRV buffer addresses read, as the title's
// bindings (constant/SRV buffers against UAV volumes) say. Hoisted loads
// run unconditionally at their hoist point; an out-of-bounds
// ByteAddressBuffer load returns 0 and cannot fault.
//
// Third, not bit-identical: 230 of the 513
// zero-guarded multiplies in this decompiled source are dropped to the
// plain product. A guard only matters when one factor is 0 and the other
// is inf or NaN (it yields 0 where the product yields NaN), so a dropped
// guard can turn a shading value into NaN but nothing else. The audit
// kept every guard whose product can reach an if condition (the march
// early-exit tests and every branch, break and continue test included)
// or an address (sample coordinates, lod, load offsets, heap slots,
// store subscripts), directly or through assignments and loop-carried
// variables; the 283 kept guards include all of the early-exit
// accumulators. The dropped 230 feed only arithmetic that ends in
// stores. Bool temps left unused by the drop are removed (39). The
// saturation selects, the seven PCF taps a step, the first-lane
// broadcasts and the clamps are the translation's, exact.
//
// Fourth, also not bit-identical: 23 of the 43 divisions
// (every one is 1.0f divided by a variable) become the approximate
// reciprocal, rcp(...); 20 stay exact. The same audit as the
// guard drop kept every division whose result can reach an if condition
// (the march early-exit tests included) or an address (sample
// coordinates, lod, load offsets, heap slots, store subscripts),
// directly or through assignments and loop-carried variables; the
// converted 23 feed only arithmetic that ends in stores.
// rcp only lowers to an approximate divide when no precise value
// depends on it (precise propagates backwards through every
// intermediate), so precise is dropped from the 174 precise
// declarations forward-reachable from a converted division, its own
// included; those values likewise cannot reach a branch or an address,
// and every branch- or address-feeding operand read on those chains
// remains anchored by an unstripped precise declaration, so nothing
// that feeds control or addressing loses its exact computation. The
// approximate reciprocal differs by about 1-2 ulp; on shading-final
// fog values that is the change Drake eyeballs.
//
// Not established:
// - The decompile is taken to compute what the translation computes
//   (dxil-spirv and SPIRV-Cross); the results were not compared with the
//   translation's or the console's by running either. The compiled samples
//   (34 level + 7 comparison), texture stores (13), typed-buffer loads (2)
//   and first-lane reads (23) match the translation's in number. Loads do
//   not: even after the dedup above, the decompile's branch structure
//   leaves 172 static raw loads in the march loop (the translation has 193
//   over far fewer basic blocks; static counts over mostly-exclusive
//   branches, so the dynamic comparison is the measurement's to make).
// - No pipeline was made of this file offline; the bindings were compared
//   with the translation's (cb0 8 dwords, s0 to s7 with s7 comparison,
//   t252/t253 space1, [numthreads(8, 4, 1)]).

#include "view_heap_layout.hlsli"

static uint _795;
static bool _10604;

static const uint _70[78] = { 0u, 2u, 1u, 3u, 0u, 0u, 0u, 1056964608u, 0u, 0u, 0u, 1056964608u, 0u, 0u, 0u, 1056964608u, 1056964608u, 1056964608u, 0u, 1056964608u, 0u, 1056964608u, 0u, 1056964608u, 1056964608u, 1056964608u, 1056964608u, 1056964608u, 0u, 0u, 0u, 3212902400u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u };

cbuffer UserData : register(b0, space0) { uint4 ud[2]; };

ByteAddressBuffer _44 : register(t252, space1);   // the tables' lists of view slots
ByteAddressBuffer _45 : register(t253, space1);   // per slot, the raw view's shift

ByteAddressBuffer heap_bab(uint i) { ByteAddressBuffer r = ResourceDescriptorHeap[i]; return r; }
Buffer<float4> heap_buf4(uint i) { Buffer<float4> r = ResourceDescriptorHeap[i]; return r; }
Texture2D<float4> heap_tex2d(uint i) { Texture2D<float4> r = ResourceDescriptorHeap[i]; return r; }
Texture2DArray<float4> heap_tex2darray(uint i) { Texture2DArray<float4> r = ResourceDescriptorHeap[i]; return r; }
Texture3D<float4> heap_tex3d(uint i) { Texture3D<float4> r = ResourceDescriptorHeap[i]; return r; }
Texture1D<float4> heap_tex1d(uint i) { Texture1D<float4> r = ResourceDescriptorHeap[i]; return r; }
RWTexture3D<float4> heap_rwtex3d(uint i) { RWTexture3D<float4> r = ResourceDescriptorHeap[i]; return r; }
RWTexture2D<float4> heap_rwtex2d(uint i) { RWTexture2D<float4> r = ResourceDescriptorHeap[i]; return r; }
RWTexture2D<float> heap_rwtex2df(uint i) { RWTexture2D<float> r = ResourceDescriptorHeap[i]; return r; }
SamplerState _54 : register(s0, space0);
SamplerState _55 : register(s1, space0);
SamplerState _56 : register(s2, space0);
SamplerState _57 : register(s3, space0);
SamplerState _58 : register(s4, space0);
SamplerState _59 : register(s5, space0);
SamplerState _60 : register(s6, space0);
SamplerComparisonState _61 : register(s7, space0);

static uint3 gl_WorkGroupID;
static uint3 gl_LocalInvocationID;
struct SPIRV_Cross_Input
{
    uint3 gl_WorkGroupID : SV_GroupID;
    uint3 gl_LocalInvocationID : SV_GroupThreadID;
};

void comp_main()
{
    uint4 _83 = ud[1];
    uint _91 = _83.y;
    uint _92 = _83.x;
    uint _106 = _44.Load(min((((_92 + 3232u) >> 5u) << 2u), 2147483584u));
    bool _110 = (_106 >> 31u) != 0u;
    uint _115 = _110 ? (_106 << 4u) : 0u;
    uint _116 = min((_110 ? HEAP_VIEW_SLOT : _106), NULL_SLOT);
    uint _123 = min((_115 + 432u), 2147483584u) >> 2u;
    float2 _132 = asfloat(uint2(heap_bab(_116).Load((_123) << 2u), heap_bab(_116).Load((_123 + 1u) << 2u)));
    uint _138 = min((_115 + 2400u), 2147483584u) >> 2u;
    float4 _151 = asfloat(uint4(heap_bab(_116).Load((_138) << 2u), heap_bab(_116).Load((_138 + 1u) << 2u), heap_bab(_116).Load((_138 + 2u) << 2u), heap_bab(_116).Load((_138 + 3u) << 2u)));
    uint _153 = asuint(_151.w);
    uint _157 = min((_115 + 2416u), 2147483584u) >> 2u;
    float2 _164 = asfloat(uint2(heap_bab(_116).Load((_157) << 2u), heap_bab(_116).Load((_157 + 1u) << 2u)));
    uint _178 = _44.Load(min((((_91 + 64u) >> 5u) << 2u), 2147483584u));
    bool _180 = (_178 >> 31u) != 0u;
    uint _183 = min((_180 ? HEAP_VIEW_SLOT : _178), NULL_SLOT);
    uint _196 = _180 ? (_178 << 4u) : _45.Load(min((min(_178, 2097151u) << 2u), 2147483584u));
    uint _197 = 40u + _196;
    uint _206 = 44u + _196;
    uint _215 = 48u + _196;
    uint _224 = 68u + _196;
    uint _233 = 72u + _196;
    uint _251 = _44.Load(min((((_92 + 288u) >> 5u) << 2u), 2147483584u));
    bool _253 = (_251 >> 31u) != 0u;
    uint _256 = min((_253 ? HEAP_VIEW_SLOT : _251), NULL_SLOT);
    uint _267 = _253 ? (_251 << 4u) : _45.Load(min((min(_251, 2097151u) << 2u), 2147483584u));
    uint _268 = 900u + _267;
    uint _278 = 904u + _267;
    uint _288 = 16u + _196;
    uint _297 = 20u + _196;
    uint _306 = 24u + _196;
    uint _315 = 28u + _196;
    uint _324 = 32u + _196;
    uint _333 = 36u + _196;
    uint _345 = heap_bab(_256).Load(min(((_268 < _267) ? 900u : _268), 2147483584u)) + 4294967295u;
    uint _348 = heap_bab(_256).Load(min(((_278 < _267) ? 904u : _278), 2147483584u)) + 4294967295u;
    uint _367 = WaveReadLaneFirst(asuint(heap_buf4(min(_44.Load(min((((_91 + 32u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(min((((asuint(_164.x) * asuint(_164.y)) * 26u) + (gl_WorkGroupID.x + _83.w)), 134217727u)).x));
    uint _376 = (((_367 >> 8u) & 255u) << 2u) + gl_LocalInvocationID.y;
    uint _377 = ((_367 << 3u) & 2040u) + gl_LocalInvocationID.x;
    uint _378 = _376 << 1u;
    uint _389 = min(_44.Load(min((((_91 + 160u) >> 5u) << 2u), 2147483584u)), NULL_SLOT);
    float4 _393 = heap_tex2d(_389).Load(int3(uint2(_377, _376), 0u));
    float _396 = _393.y;
    uint _397 = asuint(_396);
    uint _398 = _377 << 1u;
    uint _412 = uint((2863311531ull * uint64_t(_377)) >> 32ull) >> 1u;
    uint _413 = uint((2863311531ull * uint64_t(_376)) >> 32ull) >> 1u;
    uint _415 = (_412 << 1u) + _412;
    uint _417 = (_413 << 1u) + _413;
    uint _418 = 1u + _415;
    float4 _419 = heap_tex2d(_389).Load(int3(uint2(_415, _417), 0u));
    float _421 = _419.y;
    uint _423 = 2u + _415;
    uint _424 = 1u + _417;
    uint _425 = 2u + _417;
    float4 _426 = heap_tex2d(_389).Load(int3(uint2(_418, _417), 0u));
    float _428 = _426.y;
    uint _429 = asuint(_428);
    float4 _430 = heap_tex2d(_389).Load(int3(uint2(_423, _417), 0u));
    float _432 = _430.y;
    uint _433 = asuint(_432);
    float4 _434 = heap_tex2d(_389).Load(int3(uint2(_415, _424), 0u));
    float _436 = _434.y;
    uint _437 = asuint(_436);
    float4 _438 = heap_tex2d(_389).Load(int3(uint2(_418, _424), 0u));
    float _440 = _438.y;
    uint _441 = asuint(_440);
    uint _442 = uint(_393.x);
    bool _444 = 2u == _442;
    bool _445 = 3u == _442;
    uint _449 = (_445 || _444) ? (1u | _378) : _378;
    float4 _450 = heap_tex2d(_389).Load(int3(uint2(_415, _425), 0u));
    float _452 = _450.y;
    uint _453 = asuint(_452);
    float4 _454 = heap_tex2d(_389).Load(int3(uint2(_423, _424), 0u));
    float _456 = _454.y;
    uint _457 = asuint(_456);
    float4 _458 = heap_tex2d(_389).Load(int3(uint2(_418, _425), 0u));
    float _460 = _458.y;
    uint _461 = asuint(_460);
    uint _462 = _445 ? _398 : ((_444 || (1u == _442)) ? (1u | _398) : _398);
    float4 _464 = heap_tex2d(_389).Load(int3(uint2(_423, _425), 0u));
    float _466 = _464.y;
    uint _467 = asuint(_466);
    float _473 = ((asuint(_421) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _421);
    uint _474 = asuint(_473);
    precise float _476 = 0.5f + float(_449);
    float _484 = (((_474 | _429) & 2147483647u) == 0u) ? asfloat(_474 & _429) : max(_473, _428);
    uint _486 = asuint(_484);
    float _492 = (((_486 | _433) & 2147483647u) == 0u) ? asfloat(_486 & _433) : max(_484, _432);
    uint _493 = asuint(_492);
    precise float _494 = 0.5f + float(_462);
    precise float _495 = _132.y * _476;
    float _502 = (((_493 | _437) & 2147483647u) == 0u) ? asfloat(_493 & _437) : max(_492, _436);
    uint _504 = asuint(_502);
    float _510 = (((_504 | _441) & 2147483647u) == 0u) ? asfloat(_504 & _441) : max(_502, _440);
    uint _511 = asuint(_510);
    precise float _512 = _132.x * _494;
    precise float _513 = asfloat(heap_bab(_183).Load(min(((_233 < _196) ? 72u : _233), 2147483584u))) * _495;
    precise float _514 = asfloat(heap_bab(_183).Load(min(((_224 < _196) ? 68u : _224), 2147483584u))) * _512;
    uint _515 = uint(_513);
    float _516 = mad(_512, 2.0f, -1.0f);
    uint _519 = uint(_514);
    uint _520 = _515 >> 4u;
    float _550 = (((_511 | _457) & 2147483647u) == 0u) ? asfloat(_511 & _457) : max(_510, _456);
    uint _552 = asuint(_550);
    float _558 = (((_552 | _453) & 2147483647u) == 0u) ? asfloat(_552 & _453) : max(_550, _452);
    uint _559 = asuint(_558);
    float _560 = mad(_495, -2.0f, 1.0f);
    float _569 = (((_559 | _461) & 2147483647u) == 0u) ? asfloat(_559 & _461) : max(_558, _460);
    uint _571 = asuint(_569);
    bool _583 = _396 == ((((_571 | _467) & 2147483647u) == 0u) ? asfloat(_571 & _467) : max(_569, _466));
    float _584 = mad(asfloat(heap_bab(_183).Load(min(((_288 < _196) ? 16u : _288), 2147483584u))), _516, mad(_560, asfloat(heap_bab(_183).Load(min(((_297 < _196) ? 20u : _297), 2147483584u))), asfloat(heap_bab(_183).Load(min(((_306 < _196) ? 24u : _306), 2147483584u)))));
    float _585 = mad(asfloat(heap_bab(_183).Load(min(((_315 < _196) ? 28u : _315), 2147483584u))), _516, mad(_560, asfloat(heap_bab(_183).Load(min(((_324 < _196) ? 32u : _324), 2147483584u))), asfloat(heap_bab(_183).Load(min(((_333 < _196) ? 36u : _333), 2147483584u)))));
    float _586 = mad(asfloat(heap_bab(_183).Load(min(((_197 < _196) ? 40u : _197), 2147483584u))), _516, mad(_560, asfloat(heap_bab(_183).Load(min(((_206 < _196) ? 44u : _206), 2147483584u))), asfloat(heap_bab(_183).Load(min(((_215 < _196) ? 48u : _215), 2147483584u)))));
    uint _667;
    if (0u != (asuint(heap_tex2d(min(_44.Load(min((((_92 + 2272u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(int3(uint2((_345 < _519) ? _345 : _519, (_348 < _520) ? _348 : _520), 0u)).x) & (1u << ((15u & _515) & 31u))))
    {
        float4 _606 = heap_tex2d(min(_44.Load(min((((_91 + 128u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).GatherRed(_54, float2(_512, _495));
        float _607 = _606.x;
        float _609 = _606.y;
        float _611 = _606.z;
        float _613 = _606.w;
        uint _616 = asuint(_607) | asuint(_609);
        float _620 = ((_616 & 2147483647u) == 0u) ? asfloat(_616) : min(_607, _609);
        uint _623 = asuint(_620) | asuint(_611);
        float _627 = ((_623 & 2147483647u) == 0u) ? asfloat(_623) : min(_620, _611);
        uint _630 = asuint(_627) | asuint(_613);
        float _634 = ((_630 & 2147483647u) == 0u) ? asfloat(_630) : min(_627, _613);
        uint _10602;
        if (0.0f < _634)
        {
            uint _636 = 8u + _196;
            float _643 = asfloat(heap_bab(_183).Load(min(((_636 < _196) ? 8u : _636), 2147483584u)));
            uint _644 = 12u + _196;
            precise float _653 = asfloat(heap_bab(_183).Load(min(((_644 < _196) ? 12u : _644), 2147483584u))) + 1.0f;
            precise float _654 = _653 - _634;
            precise float _655 = 1.0f / _654;
            precise float _656 = _643 * _655;
            float _660 = ((_643 == 0.0f) || (_655 == 0.0f)) ? 0.0f : _656;
            _10602 = asuint(((asuint(_660) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _660));
        }
        else
        {
            _10602 = 0u;
        }
        _667 = _10602;
    }
    else
    {
        _667 = 0u;
    }
    precise float _668 = _585 * _585;
    float _670 = mad(_586, _586, mad(_584, _584, _668));
    precise float _671 = 4.0f * _670;
    float _674 = (_670 == 0.0f) ? 0.0f : _671;
    uint _685 = _44.Load(min((((_91 + 640u) >> 5u) << 2u), 2147483584u));
    bool _687 = (_685 >> 31u) != 0u;
    uint _690 = _687 ? (_685 << 4u) : 0u;
    uint _691 = min((_687 ? HEAP_VIEW_SLOT : _685), NULL_SLOT);
    uint _697 = min((_690 + 192u), 2147483584u) >> 2u;
    float3 _708 = asfloat(uint3(heap_bab(_691).Load((_697) << 2u), heap_bab(_691).Load((_697 + 1u) << 2u), heap_bab(_691).Load((_697 + 2u) << 2u)));
    float _709 = _708.x;
    float _710 = _708.y;
    float _711 = _708.z;
    uint _721 = _44.Load(min((((_92 + 256u) >> 5u) << 2u), 2147483584u));
    bool _723 = (_721 >> 31u) != 0u;
    uint _726 = min((_723 ? HEAP_VIEW_SLOT : _721), NULL_SLOT);
    uint _737 = _723 ? (_721 << 4u) : _45.Load(min((min(_721, 2097151u) << 2u), 2147483584u));
    uint _738 = 592u + _737;
    float _746 = asfloat(heap_bab(_726).Load(min(((_738 < _737) ? 592u : _738), 2147483584u)));
    uint _747 = 596u + _737;
    float _755 = asfloat(heap_bab(_726).Load(min(((_747 < _737) ? 596u : _747), 2147483584u)));
    uint _756 = 600u + _737;
    float _764 = asfloat(heap_bab(_726).Load(min(((_756 < _737) ? 600u : _756), 2147483584u)));
    uint _765 = 604u + _737;
    float _773 = asfloat(heap_bab(_726).Load(min(((_765 < _737) ? 604u : _765), 2147483584u)));
    uint _777 = min((_115 + 992u), 2147483584u) >> 2u;
    float3 _787 = asfloat(uint3(heap_bab(_116).Load((_777) << 2u), heap_bab(_116).Load((_777 + 1u) << 2u), heap_bab(_116).Load((_777 + 2u) << 2u)));
    float _788 = _787.x;
    float _790 = _787.z;
    uint _794 = min((_115 + 2320u), 2147483584u) >> 2u;
    float4 _806 = asfloat(uint4(_795, heap_bab(_116).Load((_794 + 1u) << 2u), heap_bab(_116).Load((_794 + 2u) << 2u), heap_bab(_116).Load((_794 + 3u) << 2u)));
    uint _808 = asuint(_806.y);
    float _809 = _806.z;
    float _810 = _806.w;
    precise float _811 = 0.0f - _709;
    precise float _812 = (-0.0f) - _710;
    precise float _814 = _812 - _773;
    precise float _815 = (-0.0f) - _709;
    precise float _816 = _815 - _764;
    precise float _817 = (-0.0f) - _711;
    precise float _818 = _809 + _817;
    precise float _819 = _787.y + _809;
    precise float _820 = 0.0f - _710;
    precise float _821 = _814 * _814;
    precise float _822 = _816 * _816;
    precise float _823 = _818 * _818;
    precise float _824 = _814 * _585;
    bool _826 = _585 == 0.0f;
    precise float _829 = _819 * _819;
    precise float _830 = 0.0f - _711;
    precise float _831 = _821 + _822;
    precise float _833 = _823 + _831;
    precise float _835 = mad(_818, _586, mad(_816, _584, ((_814 == 0.0f) || _826) ? 0.0f : _824)) * 2.0f;
    precise float _836 = _833 - _829;
    precise float _837 = _836 * _674;
    bool _839 = _674 == 0.0f;
    precise float _842 = (-0.0f) - (((_836 == 0.0f) || _839) ? 0.0f : _837);
    float _843 = mad(_835, _835, _842);
    bool _845 = !(0.0f == _670);
    bool _846 = (0.0f > _843) ? false : _845;
    float _849 = _846 ? sqrt(_843) : (-1.0f);
    precise float _850 = _670 + _670;
    precise float _852 = 1.0f / (_846 ? _850 : (-1.0f));
    float _853 = _846 ? _852 : _843;
    precise float _854 = (-0.0f) - _835;
    precise float _855 = _854 - _849;
    float _856 = _846 ? _855 : _823;
    precise float _857 = _849 - _835;
    float _858 = _846 ? _857 : (-1.0f);
    precise float _859 = _856 * _853;
    bool _861 = _853 == 0.0f;
    float _864 = _846 ? (((_856 == 0.0f) || _861) ? 0.0f : _859) : (-1.0f);
    uint _865 = asuint(_864);
    precise float _866 = _858 * _853;
    float _870 = _846 ? (((_858 == 0.0f) || _861) ? 0.0f : _866) : (-1.0f);
    uint _871 = asuint(_870);
    precise float _872 = 0.001000000047497451305389404296875f * _830;
    precise float _876 = 0.001000000047497451305389404296875f * _811;
    precise float _879 = 0.001000000047497451305389404296875f * _820;
    uint _891 = _44.Load(min((((_92 + 3168u) >> 5u) << 2u), 2147483584u));
    bool _893 = (_891 >> 31u) != 0u;
    uint _896 = _893 ? (_891 << 4u) : 0u;
    uint _897 = min((_893 ? HEAP_VIEW_SLOT : _891), NULL_SLOT);
    uint _902 = min((_896 + 32u), 2147483584u) >> 2u;
    float4 _915 = asfloat(uint4(heap_bab(_897).Load((_902) << 2u), heap_bab(_897).Load((_902 + 1u) << 2u), heap_bab(_897).Load((_902 + 2u) << 2u), heap_bab(_897).Load((_902 + 3u) << 2u)));
    float _916 = _915.x;
    precise float _920 = ((_830 == 0.0f) ? 0.0f : _872) - _915.w;
    precise float _921 = ((_811 == 0.0f) ? 0.0f : _876) - _915.y;
    precise float _922 = ((_820 == 0.0f) ? 0.0f : _879) - _915.z;
    precise float _923 = _916 + _920;
    precise float _924 = _921 * _921;
    precise float _925 = _922 * _922;
    precise float _926 = _922 * _585;
    precise float _930 = _923 * _923;
    precise float _931 = _925 + _924;
    precise float _932 = _916 * _916;
    precise float _934 = _930 + _931;
    precise float _936 = mad(_923, _586, mad(_921, _584, ((_922 == 0.0f) || _826) ? 0.0f : _926)) * 2.0f;
    precise float _937 = _934 - _932;
    precise float _938 = _937 * _674;
    float _941 = ((_937 == 0.0f) || _839) ? 0.0f : _938;
    precise float _942 = (-0.0f) - _941;
    float _943 = mad(_936, _936, _942);
    bool _945 = (0.0f > _943) ? false : _845;
    float _947 = _945 ? sqrt(_943) : _941;
    precise float _950 = 1.0f / (_945 ? _850 : (-1000.0f));
    float _951 = _945 ? _950 : (-1000.0f);
    precise float _952 = (-0.0f) - _936;
    precise float _953 = _952 - _947;
    float _954 = _945 ? _953 : _943;
    precise float _955 = _947 - _936;
    float _956 = _945 ? _955 : _941;
    precise float _957 = _956 * _951;
    bool _959 = _951 == 0.0f;
    float _962 = _945 ? (((_956 == 0.0f) || _959) ? 0.0f : _957) : _941;
    precise float _964 = _954 * _951;
    precise float _969 = 1000.0f * _962;
    float _971 = _945 ? _969 : (-1000.0f);
    precise float _973 = 1000.0f * (_945 ? (((_954 == 0.0f) || _959) ? 0.0f : _964) : _922);
    float _974 = _945 ? _973 : (-1000.0f);
    uint _975 = asuint(_974);
    bool _979 = (0.0f < _971) ? (!(0.0f < _974)) : true;
    uint _1009;
    uint _1010;
    if (_979)
    {
        _1009 = asuint(_962);
        _1010 = _975;
    }
    else
    {
        uint _981 = 56u + _196;
        bool _990 = asfloat(heap_bab(_183).Load(min(((_981 < _196) ? 56u : _981), 2147483584u))) < _396;
        uint _992 = _397 | _975;
        float _996 = ((_992 & 2147483647u) == 0u) ? asfloat(_992) : min(_396, _974);
        uint _999 = asuint(_996) | asuint(_971);
        _1009 = asuint(_990 ? (((_999 & 2147483647u) == 0u) ? asfloat(_999) : min(_996, _971)) : _962);
        _1010 = (!_990) ? 1u : (_990 ? 0u : _975);
    }
    bool _1012 = 0u != (_979 ? 1u : _1010);
    float _1020 = _1012 ? ((((_865 | _871) & 2147483647u) == 0u) ? asfloat(_865 & _871) : max(_864, _870)) : _954;
    uint _1025 = _397 | asuint(_1020);
    uint _1035 = _1012 ? (((0.0f < _864) ? _1012 : ((0.0f < _870) && _1012)) ? asuint(_1012 ? (((_1025 & 2147483647u) == 0u) ? asfloat(_1025) : min(_396, _1020)) : _870) : 0u) : _1009;
    uint _1045 = _44.Load(min((((_92 + 3200u) >> 5u) << 2u), 2147483584u));
    bool _1047 = (_1045 >> 31u) != 0u;
    uint _1051 = min((_1047 ? HEAP_VIEW_SLOT : _1045), NULL_SLOT);
    uint _1055 = min((_1047 ? (_1045 << 4u) : 0u), 2147483584u) >> 2u;
    float4 _1063 = asfloat(uint4(_795, _795, heap_bab(_1051).Load((_1055 + 2u) << 2u), heap_bab(_1051).Load((_1055 + 3u) << 2u)));
    float _1064 = _1063.z;
    float _1065 = _1063.w;
    uint _1078 = min((_115 + 2048u), 2147483584u) >> 2u;
    float4 _1089 = asfloat(uint4(_795, heap_bab(_116).Load((_1078 + 1u) << 2u), heap_bab(_116).Load((_1078 + 2u) << 2u), heap_bab(_116).Load((_1078 + 3u) << 2u)));
    float _1090 = _1089.y;
    float _1091 = _1089.z;
    float _1093 = _1089.w;
    uint _1097 = asuint(_1091) | _1035;
    float _1101 = ((_1097 & 2147483647u) == 0u) ? asfloat(_1097) : min(_1091, asfloat(_1035));
    uint _1102 = asuint(_1101);
    uint _1103 = WaveReadLaneFirst(uint(int(asfloat(heap_bab(_116).Load(min((_115 + 1200u), 2147483584u))))));
    precise float _1122 = _1064 * _512;
    bool _1124 = _512 == 0.0f;
    precise float _1127 = _1065 * _495;
    bool _1129 = _495 == 0.0f;
    uint _1146 = ((uint((uint64_t(_1103) | (uint64_t(uint(int(_1103) >> int(31u))) << 32ull)) << 2ull) + 18120u) - 18120u) >> 2u;
    float4 _1165 = heap_tex2d(min(_44.Load(min((((_91 + 192u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(int3(uint2(uint(((_1064 == 0.0f) || _1124) ? 0.0f : _1122), uint(((_1065 == 0.0f) || _1129) ? 0.0f : _1127)), 0u));
    float _1167 = _1165.x;
    float _1168 = float(int(_70[(_1146 > 77u) ? 77u : _1146]));
    uint _1171 = (_153 >> 9u) & 1u;
    precise float _1173 = 0.25f * _1168;
    precise float _1177 = ((_1168 == 0.0f) ? 0.0f : _1173) + heap_tex2darray(min(_44.Load(min((((_92 + 2400u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(int4(uint3(63u & _462, 63u & _449, 0u), 0u)).x;
    float _1178 = frac(_1177);
    float _1180 = (_1178 >= 1.0f) ? 0.999999940395355224609375f : _1178;
    uint _1201;
    uint _1202;
    if ((_153 & 512u) == 0u)
    {
        _1201 = 4294967295u;
        _1202 = _1171;
    }
    else
    {
        uint _1197 = asuint(heap_tex2d(min(_44.Load(min((((_91 + 256u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(int3(uint2(_377, _376), 0u)).x);
        _1201 = _1197;
        _1202 = _1171 & uint(4294967295u != _1197);
    }
    float _1203 = asfloat(_667);
    bool _1204 = _1203 <= _1101;
    uint _1208 = min((_115 + 1040u), 2147483584u) >> 2u;
    float4 _1216 = asfloat(uint4(_795, _795, heap_bab(_116).Load((_1208 + 2u) << 2u), heap_bab(_116).Load((_1208 + 3u) << 2u)));
    float _1217 = _1216.z;
    float _1218 = _1216.w;
    bool _1219 = _1217 < 1.0f;
    uint _9329;
    uint _9330;
    uint _9331;
    uint _9332;
    uint _9333;
    uint _9334;
    uint _9335;
    uint _9336;
    uint _9337;
    uint _9338;
    uint _9339;
    uint _9340;
    uint _9341;
    uint _9342;
    uint _9343;
    uint _9344;
    uint _9345;
    uint _9346;
    uint _9347;
    uint _9348;
    uint _9349;
    uint _9350;
    uint _9351;
    uint _9352;
    uint _9353;
    bool _10456;
    if (_1219 ? (!_1204) : true)
    {
        _9329 = 0u;
        _9330 = 0u;
        _9331 = 0u;
        _9332 = 0u;
        _9333 = 0u;
        _9334 = 0u;
        _9335 = 0u;
        _9336 = 0u;
        _9337 = 0u;
        _9338 = 0u;
        _9339 = _667;
        _9340 = 0u;
        _9341 = 0u;
        _9342 = 0u;
        _9343 = 1065353216u;
        _9344 = 1065353216u;
        _9345 = 1065353216u;
        _9346 = 0u;
        _9347 = 0u;
        _9348 = 1065353216u;
        _9349 = 1065353216u;
        _9350 = 1065353216u;
        _9351 = _667;
        _9352 = 0u;
        _9353 = 0u;
        _10456 = true;
    }
    else
    {
        float _1222 = rsqrt(_670);
        precise float _1223 = _1222 * _585;
        bool _1224 = _1222 == 0.0f;
        float _1226 = (_1224 || _826) ? 0.0f : _1223;
        precise float _1227 = _1222 * _584;
        float _1230 = (_1224 || (_584 == 0.0f)) ? 0.0f : _1227;
        precise float _1231 = _1222 * _586;
        float _1234 = (_1224 || (_586 == 0.0f)) ? 0.0f : _1231;
        uint _1238 = min((_115 + 1136u), 2147483584u) >> 2u;
        float2 _1245 = asfloat(uint2(heap_bab(_116).Load((_1238) << 2u), heap_bab(_116).Load((_1238 + 1u) << 2u)));
        uint _1253 = min((_115 + 1168u), 2147483584u) >> 2u;
        float3 _1263 = asfloat(uint3(heap_bab(_116).Load((_1253) << 2u), heap_bab(_116).Load((_1253 + 1u) << 2u), heap_bab(_116).Load((_1253 + 2u) << 2u)));
        float _1264 = _1263.x;
        float _1265 = _1263.y;
        float _1266 = _1263.z;
        uint _1270 = min((_115 + 2016u), 2147483584u) >> 2u;
        float4 _1283 = asfloat(uint4(heap_bab(_116).Load((_1270) << 2u), heap_bab(_116).Load((_1270 + 1u) << 2u), heap_bab(_116).Load((_1270 + 2u) << 2u), heap_bab(_116).Load((_1270 + 3u) << 2u)));
        float _1284 = _1283.x;
        float _1285 = _1283.y;
        float _1286 = _1283.z;
        float _1287 = _1283.w;
        uint _1291 = min((_115 + 2448u), 2147483584u) >> 2u;
        float3 _1301 = asfloat(uint3(heap_bab(_116).Load((_1291) << 2u), heap_bab(_116).Load((_1291 + 1u) << 2u), heap_bab(_116).Load((_1291 + 2u) << 2u)));
        float _1302 = _1301.x;
        float _1303 = _1301.y;
        float _1304 = _1301.z;
        uint _1308 = min((_115 + 2560u), 2147483584u) >> 2u;
        float4 _1321 = asfloat(uint4(heap_bab(_116).Load((_1308) << 2u), heap_bab(_116).Load((_1308 + 1u) << 2u), heap_bab(_116).Load((_1308 + 2u) << 2u), heap_bab(_116).Load((_1308 + 3u) << 2u)));
        float _1322 = _1321.x;
        float _1323 = _1321.y;
        float _1324 = _1321.z;
        float _1325 = _1321.w;
        uint _1329 = min((_115 + 2848u), 2147483584u) >> 2u;
        float2 _1336 = asfloat(uint2(heap_bab(_116).Load((_1329) << 2u), heap_bab(_116).Load((_1329 + 1u) << 2u)));
        float _1337 = _1336.x;
        float _1338 = _1336.y;
        float4 _1347 = asfloat(uint4(_795, _795, _795, heap_bab(_897).Load(((min((_896 + 96u), 2147483584u) >> 2u) + 3u) << 2u)));
        float _1348 = _1347.w;
        precise float _1349 = _1265 * _1226;
        bool _1350 = _1265 == 0.0f;
        bool _1351 = _1226 == 0.0f;
        precise float _1354 = (-1.6715400218963623046875f) + _1287;
        precise float _1356 = 5.528250217437744140625f + _1287;
        precise float _1358 = _1322 * _1322;
        precise float _1359 = (-0.641583025455474853515625f) + _1287;
        float _1362 = rcp(_1354);
        precise float _1363 = _1348 * _1348;
        precise float _1364 = 1.0f - _1358;
        precise float _1365 = 1.0f + _1358;
        float _1366 = mad(_1266, _1234, mad(_1264, _1230, (_1350 || _1351) ? 0.0f : _1349));
        float _1368 = rcp(_1356);
        precise float _1369 = 2.0f + _1363;
        precise float _1370 = 1.0f - _1363;
        precise float _1371 = 1.0f + _1363;
        float _1372 = min(_1366, -1.0f);
        float _1380 = ((asuint(_1366) & 2147483647u) > 2139095040u) ? min(_1372, 1.0f) : max(_1372, min(max(_1366, -1.0f), 1.0f));
        float _1381 = (-0.1429086029529571533203125f) * _1362;
        float _1385 = rcp(_1369);
        precise float _1386 = 0.119366206228733062744140625f * _1370;
        float _1389 = _1386;
        float _1390 = abs(_1380);
        precise float _1394 = 1.0f - _1390;
        float _1397 = exp2(_1381);
        float _1400 = 11.96409702301025390625f * _1368;
        float _1404 = _1389 * _1385;
        float _1408 = _1404;
        float _1409 = mad(_1380, _1380, 1.0f);
        float _1410 = sqrt(_1394);
        float _1411 = mad(_1390, mad(_1390, mad(_1390, -0.0187292993068695068359375f, 0.074261002242565155029296875f), -0.212114393711090087890625f), 1.570728778839111328125f);
        float _1413 = 5.229610919952392578125f - (_1400);
        bool _1415 = _1219 && _1204;
        bool _1416 = (0.0f < _1380) && _1415;
        float _1418 = _1397 * _1397;
        float _1419 = rcp(_1359);
        precise float _1420 = _1410 * _1411;
        uint _1421 = asuint(_1420);
        precise float _1422 = (-0.0f) - _1410;
        uint _1425 = asuint(mad(_1422, _1411, 3.1415927410125732421875f));
        precise float _1429 = 3.9102900028228759765625f + _1287;
        float _1431 = 1.0f + _1418;
        float _1432 = exp2(_1413);
        float _1435 = 0.86429691314697265625f * _1419;
        float _1439 = 1.0f - _1418;
        precise float _1440 = _1380 * _1380;
        float _1441 = rcp(_1429);
        float _1442 = asfloat(((!(_1390 >= 0.0f)) && _1415) ? _1425 : _1421);
        precise float _1443 = 2.86478900909423828125f * _1442;
        float _1448 = (-0.96067333221435546875f) - (_1435);
        float _1450 = 0.079577468335628509521484375f * _1439;
        float _1453 = _1450;
        uint _1465 = min(_44.Load(min((((_92 + 1088u) >> 5u) << 2u), 2147483584u)), NULL_SLOT);
        float4 _1471 = heap_tex2d(_1465).SampleLevel(_54, float2(asfloat(_1416 ? 1054867456u : 1058013184u), clamp((_1442 == 0.0f) ? 0.0f : _1443, 0.0f, 1.0f)), 0.0f);
        float _1473 = _1471.x;
        float _1474 = _1471.y;
        float _1475 = _1471.z;
        float _1476 = 3.183724880218505859375f * _1441;
        precise float _1480 = 0.0596831031143665313720703125f * _1409;
        float _1483 = _1480;
        float _1484 = (-0.618820965290069580078125f) - (_1476);
        float _1486 = exp2(_1484);
        precise float _1487 = _1380 + _1380;
        precise float _1490 = (-0.0f) - _1487;
        float _1494 = 0.3333333432674407958984375f * _1432;
        float _1497 = _1494;
        float _1498 = _1486 * _1486;
        float _1499 = log2(mad(_1490, _1397, _1431));
        precise float _1501 = (-0.52359879016876220703125f) + asfloat(((!((-0.0f) >= _1380)) && _1415) ? _1425 : _1421);
        float _1503 = 1.0f + _1498;
        float _1504 = log2(mad(_1322, _1490, _1365));
        float _1505 = _1498 + _1498;
        float _1506 = 1.0f - _1498;
        float _1508 = log2(mad(_1348, _1490, _1371));
        float _1509 = 1.5f * _1499;
        float _1513 = 1.0f + _1505;
        float _1514 = 0.079577468335628509521484375f * _1506;
        float _1516 = _1514;
        float _1517 = log2(mad(_1490, _1486, _1503));
        precise float _1518 = 1.5f * _1504;
        float _1521 = _1513 * _1497;
        precise float _1527 = 1.5f * _1508;
        float _1530 = 1.0f + (_1521);
        float _1531 = 1.5f * _1517;
        float _1537 = rcp(exp2(_1531));
        float _1538 = rcp(exp2(_1518));
        float _1539 = rcp(exp2(_1509));
        float _1540 = _1516 * _1537;
        float _1544 = _1540;
        float _1546 = mad(_1440, _1432, 1.0f);
        float _1547 = _1364 * _1538;
        float _1551 = _1547;
        float _1552 = _1408 * _1409;
        float _1555 = _1552;
        float _1556 = rcp(_1530);
        float _1557 = _1453 * _1539;
        float _1561 = _1557;
        float _1562 = _1544 * _1546;
        float _1567 = 0.079577468335628509521484375f * _1551;
        float _1569 = _1567;
        precise float _1570 = 1.90985929965972900390625f * _1501;
        float _1574 = clamp((_1501 == 0.0f) ? 0.0f : _1570, 0.0f, 1.0f);
        float _1575 = rcp(exp2(_1527));
        float _1576 = (-0.0f) - _1561;
        float _1578 = _1323 * _1569;
        float _1582 = _1578;
        float _1583 = _1555 * _1575;
        float _1587 = _1583;
        float _1588 = mad(exp2(_1448), mad(_1562, _1556, _1576), _1561);
        float _1589 = asfloat(_1416 ? asuint(_1245.x) : asuint(_1245.y));
        precise float _1590 = _1589 * _1473;
        bool _1591 = _1589 == 0.0f;
        float _1594 = _1590;
        precise float _1595 = _1589 * _1474;
        float _1598 = (_1591 || (_1474 == 0.0f)) ? 0.0f : _1595;
        precise float _1599 = _1589 * _1475;
        float _1602 = _1599;
        uint _1606;
        uint _1608;
        uint _1610;
        uint _1612;
        uint _1614;
        uint _1616;
        uint _1618;
        uint _1620;
        uint _1622;
        uint _1624;
        uint _1626;
        uint _1628;
        uint _1630;
        uint _1639;
        uint _1641;
        uint _1643;
        uint _1659;
        uint _1663;
        uint _1665;
        uint _1632;
        uint _1634;
        uint _1636;
        uint _1646;
        uint _1648;
        uint _1650;
        uint _1652;
        uint _1654;
        uint _1656;
        uint _1661;
        bool _10458;
        uint _10474;
        uint _10476;
        uint _10478;
        uint _10480;
        uint _10482;
        uint _10484;
        uint _10486;
        uint _10488;
        uint _10490;
        uint _10492;
        uint _10494;
        uint _10496;
        uint _10498;
        uint _10500;
        uint _10502;
        uint _10504;
        uint _10506;
        uint _10508;
        uint _10510;
        uint _10512;
        uint _10514;
        uint _10516;
        uint _10518;
        uint _1603 = 0u;
        uint _1605 = 0u;
        uint _1607 = 0u;
        uint _1609 = 0u;
        uint _1611 = 0u;
        uint _1613 = _667;
        uint _1615 = 0u;
        uint _1617 = 0u;
        uint _1619 = 0u;
        uint _1621 = 0u;
        uint _1623 = 0u;
        uint _1625 = 0u;
        uint _1627 = 0u;
        uint _1629 = _667;
        uint _1631 = 0u;
        uint _1633 = 0u;
        uint _1635 = 0u;
        uint _1637 = 1065353216u;
        uint _1640 = 1065353216u;
        uint _1642 = 1065353216u;
        uint _1644 = 0u;
        uint _1645 = 0u;
        uint _1647 = 0u;
        uint _1649 = 1065353216u;
        uint _1651 = 1065353216u;
        uint _1653 = 1065353216u;
        uint _1655 = _808;
        uint _1657 = 1036831949u;
        uint _1660 = 0u;
        uint _1662 = 0u;
        uint _1664 = 0u;
        float _1666;
        float _1687;
        uint _1688;
        float _1689;
        float _1696;
        float _1697;
        float _1698;
        float _1699;
        bool _1704;
        float _1705;
        uint _1706;
        bool _1708;
        float _1709;
        uint _1710;
        float _1715;
        uint _1716;
        float _1717;
        precise float _1720;
        float _1721;
        bool _1725;
        float _1728;
        bool _1729;
        // Views the march uses, resolved once here; the translation
        // re-resolved them every step (see header).
        Texture3D<float4> tex3d_92_2784 = heap_tex3d(min(_44.Load(min((((_92 + 2784u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_92_1280 = heap_tex3d(min(_44.Load(min((((_92 + 1280u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_92_2560 = heap_tex3d(min(_44.Load(min((((_92 + 2560u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_92_2944 = heap_tex3d(min(_44.Load(min((((_92 + 2944u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_92_2656 = heap_tex3d(min(_44.Load(min((((_92 + 2656u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_92_832 = heap_tex3d(min(_44.Load(min((((_92 + 832u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_92_768 = heap_tex3d(min(_44.Load(min((((_92 + 768u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture2D<float4> tex2d_92_800 = heap_tex2d(min(_44.Load(min((((_92 + 800u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture2D<float4> tex2d_92_2048 = heap_tex2d(min(_44.Load(min((((_92 + 2048u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture2D<float4> tex2d_92_1600 = heap_tex2d(min(_44.Load(min((((_92 + 1600u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture2D<float4> tex2d_92_1344 = heap_tex2d(min(_44.Load(min((((_92 + 1344u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture2D<float4> tex2d_92_2144 = heap_tex2d(min(_44.Load(min((((_92 + 2144u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture2D<float4> tex2d_92_640 = heap_tex2d(min(_44.Load(min((((_92 + 640u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture2DArray<float4> tex2darray_92_992 = heap_tex2darray(min(_44.Load(min((((_92 + 992u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture2DArray<float4> tex2darray_92_1152 = heap_tex2darray(min(_44.Load(min((((_92 + 1152u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture1D<float4> tex1d_92_2848 = heap_tex1d(min(_44.Load(min((((_92 + 2848u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_92_2528 = heap_tex3d(min(_44.Load(min((((_92 + 2528u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_92_3104 = heap_tex3d(min(_44.Load(min((((_92 + 3104u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture2D<float4> tex2d_92_2112 = heap_tex2d(min(_44.Load(min((((_92 + 2112u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_92_1120 = heap_tex3d(min(_44.Load(min((((_92 + 1120u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_92_1696 = heap_tex3d(min(_44.Load(min((((_92 + 1696u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        RWTexture3D<float4> rwtex3d_91_384 = heap_rwtex3d(min(_44.Load(min((((_91 + 384u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        RWTexture3D<float4> rwtex3d_91_352 = heap_rwtex3d(min(_44.Load(min((((_91 + 352u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_92_1376 = heap_tex3d(min(_44.Load(min((((_92 + 1376u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        uint _4377 = _44.Load(min((((_91 + 608u) >> 5u) << 2u), 2147483584u));
        bool _4379 = (_4377 >> 31u) != 0u;
        uint _4382 = _4379 ? (_4377 << 4u) : 0u;
        uint _4383 = min((_4379 ? HEAP_VIEW_SLOT : _4377), NULL_SLOT);
        ByteAddressBuffer bab_4383 = heap_bab(_4383);
        uint _4622 = _44.Load(min(((_91 >> 5u) << 2u), 2147483584u));
        bool _4624 = (_4622 >> 31u) != 0u;
        uint _4627 = min((_4624 ? HEAP_VIEW_SLOT : _4622), NULL_SLOT);
        uint _4638 = _4624 ? (_4622 << 4u) : _45.Load(min((min(_4622, 2097151u) << 2u), 2147483584u));
        ByteAddressBuffer bab_4627 = heap_bab(_4627);
        uint _6162 = _44.Load(min((((_92 + 192u) >> 5u) << 2u), 2147483584u));
        bool _6164 = (_6162 >> 31u) != 0u;
        uint _6167 = min((_6164 ? HEAP_VIEW_SLOT : _6162), NULL_SLOT);
        uint _6178 = _6164 ? (_6162 << 4u) : _45.Load(min((min(_6162, 2097151u) << 2u), 2147483584u));
        ByteAddressBuffer bab_6167 = heap_bab(_6167);
        uint _6265 = _44.Load(min((((_92 + 352u) >> 5u) << 2u), 2147483584u));
        bool _6267 = (_6265 >> 31u) != 0u;
        uint _6270 = min((_6267 ? HEAP_VIEW_SLOT : _6265), NULL_SLOT);
        uint _6281 = _6267 ? (_6265 << 4u) : _45.Load(min((min(_6265, 2097151u) << 2u), 2147483584u));
        ByteAddressBuffer bab_6270 = heap_bab(_6270);
        ByteAddressBuffer bab_116 = heap_bab(_116);
        ByteAddressBuffer bab_183 = heap_bab(_183);
        ByteAddressBuffer bab_256 = heap_bab(_256);
        ByteAddressBuffer bab_726 = heap_bab(_726);
        ByteAddressBuffer bab_897 = heap_bab(_897);
        Texture2D<float4> tex2d_1465 = heap_tex2d(_1465);
        // Constants the march reads every step, read once here; the
        // decompile re-read them each step (see header).
        uint ld_a0 = bab_897.Load(min((_896 + 80u), 2147483584u));
        uint ld_a1 = bab_897.Load(((min((_896 + 176u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a2 = bab_897.Load(((min((_896 + 176u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a3 = bab_897.Load(((min((_896 + 176u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a4 = bab_897.Load(((min((_896 + 192u), 2147483584u) >> 2u)) << 2u);
        uint ld_a5 = bab_897.Load(((min((_896 + 192u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a6 = bab_897.Load(((min((_896 + 224u), 2147483584u) >> 2u)) << 2u);
        uint ld_a7 = bab_897.Load(((min((_896 + 224u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a8 = bab_897.Load(((min((_896 + 224u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a9 = bab_116.Load(((min((_115 + 2592u), 2147483584u) >> 2u)) << 2u);
        uint ld_a10 = bab_116.Load(((min((_115 + 2592u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a11 = bab_116.Load(((min((_115 + 2592u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a12 = bab_116.Load(((min((_115 + 2592u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a13 = bab_116.Load(((min((_115 + 1152u), 2147483584u) >> 2u)) << 2u);
        uint ld_a14 = bab_116.Load(((min((_115 + 1152u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a15 = bab_116.Load(min((_115 + 1008u), 2147483584u));
        uint ld_a16 = bab_116.Load(((min((_115 + 656u), 2147483584u) >> 2u)) << 2u);
        uint ld_a17 = bab_116.Load(((min((_115 + 656u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a18 = bab_116.Load(((min((_115 + 656u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a19 = bab_116.Load(((min((_115 + 848u), 2147483584u) >> 2u)) << 2u);
        uint ld_a20 = bab_116.Load(((min((_115 + 848u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a21 = bab_116.Load(((min((_115 + 848u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a22 = bab_116.Load(((min((_115 + 944u), 2147483584u) >> 2u)) << 2u);
        uint ld_a23 = bab_116.Load(((min((_115 + 944u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a24 = bab_116.Load(((min((_115 + 944u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a25 = bab_116.Load(((min((_115 + 1952u), 2147483584u) >> 2u)) << 2u);
        uint ld_a26 = bab_116.Load(((min((_115 + 1952u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a27 = bab_116.Load(((min((_115 + 1952u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a28 = bab_256.Load(min((((1756u + _267) < _267) ? 1756u : (1756u + _267)), 2147483584u));
        uint ld_a29 = bab_116.Load(((min((_115 + 1968u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a30 = bab_116.Load(((min((_115 + 2624u), 2147483584u) >> 2u)) << 2u);
        uint ld_a31 = bab_116.Load(((min((_115 + 2624u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a32 = bab_116.Load(((min((_115 + 528u), 2147483584u) >> 2u)) << 2u);
        uint ld_a33 = bab_116.Load(((min((_115 + 528u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a34 = bab_116.Load(((min((_115 + 544u), 2147483584u) >> 2u)) << 2u);
        uint ld_a35 = bab_116.Load(((min((_115 + 544u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a36 = bab_116.Load(((min((_115 + 2672u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a37 = bab_116.Load(min((_115 + 2864u), 2147483584u));
        uint ld_a38 = bab_183.Load(min((((56u + _196) < _196) ? 56u : (56u + _196)), 2147483584u));
        uint ld_a39 = bab_116.Load(((min((_115 + 496u), 2147483584u) >> 2u)) << 2u);
        uint ld_a40 = bab_116.Load(((min((_115 + 496u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a41 = bab_116.Load(((min((_115 + 496u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a42 = bab_116.Load(((min((_115 + 496u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a43 = bab_116.Load(((min((_115 + 512u), 2147483584u) >> 2u)) << 2u);
        uint ld_a44 = bab_116.Load(((min((_115 + 512u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a45 = bab_116.Load(((min((_115 + 512u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a46 = bab_116.Load(((min((_115 + 512u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a47 = bab_116.Load(((min((_115 + 896u), 2147483584u) >> 2u)) << 2u);
        uint ld_a48 = bab_116.Load(((min((_115 + 896u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a49 = bab_116.Load(((min((_115 + 896u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a50 = bab_116.Load(((min((_115 + 1056u), 2147483584u) >> 2u)) << 2u);
        uint ld_a51 = bab_116.Load(((min((_115 + 1056u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a52 = bab_116.Load(((min((_115 + 1056u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a53 = bab_116.Load(((min((_115 + 1072u), 2147483584u) >> 2u)) << 2u);
        uint ld_a54 = bab_116.Load(((min((_115 + 1072u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a55 = bab_116.Load(((min((_115 + 1072u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a56 = bab_116.Load(((min((_115 + 608u), 2147483584u) >> 2u)) << 2u);
        uint ld_a57 = bab_116.Load(((min((_115 + 608u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a58 = bab_116.Load(((min((_115 + 608u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a59 = bab_116.Load(((min((_115 + 704u), 2147483584u) >> 2u)) << 2u);
        uint ld_a60 = bab_116.Load(((min((_115 + 704u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a61 = bab_116.Load(((min((_115 + 800u), 2147483584u) >> 2u)) << 2u);
        uint ld_a62 = bab_116.Load(((min((_115 + 800u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a63 = bab_116.Load(((min((_115 + 800u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a64 = bab_4383.Load(((min((_4382 + 528u), 2147483584u) >> 2u)) << 2u);
        uint ld_a65 = bab_4383.Load(((min((_4382 + 528u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a66 = bab_4383.Load(((min((_4382 + 528u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a67 = bab_4383.Load(((min((_4382 + 528u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a68 = bab_4383.Load(((min((_4382 + 544u), 2147483584u) >> 2u)) << 2u);
        uint ld_a69 = bab_4383.Load(((min((_4382 + 544u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a70 = bab_4383.Load(((min((_4382 + 544u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a71 = bab_4383.Load(((min((_4382 + 544u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a72 = bab_4383.Load(((min((_4382 + 560u), 2147483584u) >> 2u)) << 2u);
        uint ld_a73 = bab_4383.Load(((min((_4382 + 560u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a74 = bab_4383.Load(((min((_4382 + 560u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a75 = bab_4383.Load(((min((_4382 + 560u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a76 = bab_116.Load(((min((_115 + 1088u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a77 = bab_116.Load(((min((_115 + 1088u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a78 = bab_116.Load(((min((_115 + 2960u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a79 = bab_116.Load(((min((_115 + 2960u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a80 = bab_4383.Load(((min((_4382 + 48u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a81 = bab_726.Load(min((((1024u + _737) < _737) ? 1024u : (1024u + _737)), 2147483584u));
        uint ld_a82 = bab_6167.Load(min((((8u + _6178) < _6178) ? 8u : (8u + _6178)), 2147483584u));
        uint ld_a83 = bab_726.Load(min((((2004u + _737) < _737) ? 2004u : (2004u + _737)), 2147483584u));
        uint ld_a84 = bab_726.Load(min((((1996u + _737) < _737) ? 1996u : (1996u + _737)), 2147483584u));
        uint ld_a85 = bab_726.Load(min((((2000u + _737) < _737) ? 2000u : (2000u + _737)), 2147483584u));
        uint ld_a86 = bab_6270.Load(min((((144u + _6281) < _6281) ? 144u : (144u + _6281)), 2147483584u));
        uint ld_a87 = bab_6270.Load(min((((148u + _6281) < _6281) ? 148u : (148u + _6281)), 2147483584u));
        uint ld_a88 = bab_6270.Load(min((((152u + _6281) < _6281) ? 152u : (152u + _6281)), 2147483584u));
        uint ld_a89 = bab_6270.Load(min((((156u + _6281) < _6281) ? 156u : (156u + _6281)), 2147483584u));
        uint ld_a90 = bab_116.Load(((min((_115 + 1104u), 2147483584u) >> 2u)) << 2u);
        uint ld_a91 = bab_116.Load(((min((_115 + 1104u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a92 = bab_116.Load(((min((_115 + 1104u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a93 = bab_116.Load(((min((_115 + 1104u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a94 = bab_116.Load(((min((_115 + 2144u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a95 = bab_6270.Load(min((((240u + _6281) < _6281) ? 240u : (240u + _6281)), 2147483584u));
        uint ld_a96 = bab_726.Load(min((((1028u + _737) < _737) ? 1028u : (1028u + _737)), 2147483584u));
        uint ld_a97 = bab_6167.Load(min(_6178, 2147483584u));
        uint ld_a98 = bab_726.Load(min((((1012u + _737) < _737) ? 1012u : (1012u + _737)), 2147483584u));
        uint ld_a99 = bab_116.Load(((min((_115 + 2576u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a100 = bab_116.Load(((min((_115 + 2368u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a101 = bab_116.Load(((min((_115 + 2368u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a102 = bab_116.Load(((min((_115 + 2080u), 2147483584u) >> 2u)) << 2u);
        uint ld_a103 = bab_116.Load(((min((_115 + 2080u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a104 = bab_116.Load(((min((_115 + 2080u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a105 = bab_116.Load(((min((_115 + 2096u), 2147483584u) >> 2u)) << 2u);
        uint ld_a106 = bab_116.Load(((min((_115 + 2096u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a107 = bab_116.Load(((min((_115 + 2096u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a108 = bab_116.Load(((min((_115 + 2176u), 2147483584u) >> 2u)) << 2u);
        uint ld_a109 = bab_116.Load(((min((_115 + 2176u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a110 = bab_116.Load(((min((_115 + 2176u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a111 = bab_116.Load(((min((_115 + 2224u), 2147483584u) >> 2u)) << 2u);
        uint ld_a112 = bab_116.Load(((min((_115 + 2224u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a113 = bab_116.Load(((min((_115 + 2224u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a114 = bab_116.Load(((min((_115 + 2224u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a115 = bab_116.Load(((min((_115 + 2240u), 2147483584u) >> 2u)) << 2u);
        uint ld_a116 = bab_116.Load(((min((_115 + 2240u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a117 = bab_116.Load(((min((_115 + 2240u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a118 = bab_116.Load(((min((_115 + 2240u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a119 = bab_116.Load(((min((_115 + 2208u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a120 = bab_116.Load(((min((_115 + 2256u), 2147483584u) >> 2u)) << 2u);
        uint ld_a121 = bab_116.Load(((min((_115 + 2256u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a122 = bab_116.Load(((min((_115 + 2256u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a123 = bab_116.Load(((min((_115 + 2256u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a124 = bab_116.Load(((min((_115 + 2192u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a125 = bab_116.Load(((min((_115 + 2192u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a126 = bab_116.Load(((min((_115 + 2192u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a127 = bab_116.Load(((min((_115 + 2880u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a128 = bab_116.Load(((min((_115 + 2880u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a129 = bab_116.Load(((min((_115 + 2880u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a130 = bab_256.Load(min((((1224u + _267) < _267) ? 1224u : (1224u + _267)), 2147483584u));
        uint ld_a131 = bab_116.Load(((min((_115 + 2464u), 2147483584u) >> 2u)) << 2u);
        uint ld_a132 = bab_116.Load(((min((_115 + 2464u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a133 = bab_116.Load(((min((_115 + 2464u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a134 = bab_116.Load(((min((_115 + 2464u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a135 = bab_116.Load(((min((_115 + 2480u), 2147483584u) >> 2u)) << 2u);
        uint ld_a136 = bab_116.Load(((min((_115 + 2480u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a137 = bab_116.Load(((min((_115 + 2480u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a138 = bab_116.Load(((min((_115 + 2480u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a139 = bab_116.Load(((min((_115 + 2496u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a140 = bab_116.Load(min((_115 + 2512u), 2147483584u));
        uint ld_a141 = bab_726.Load(min((((576u + _737) < _737) ? 576u : (576u + _737)), 2147483584u));
        for (;;)
        {
            _1666 = asfloat(_1613);
            precise float _1667 = _1101 - _1666;
            uint _1668 = asuint(_1667);
            precise float _1669 = 0.0500000007450580596923828125f + _916;
            float _1679 = (((1008981770u | _1668) & 2147483647u) == 0u) ? asfloat(1008981770u & _1668) : max(0.00999999977648258209228515625f, _1667);
            uint _1683 = _1657 | asuint(_1679);
            _1687 = ((_1683 & 2147483647u) == 0u) ? asfloat(_1683) : min(asfloat(_1657), _1679);
            _1688 = asuint(_1687);
            _1689 = mad(_1687, _1180, _1666);
            uint _1692 = asuint(_1689) | _1102;
            _1696 = ((_1692 & 2147483647u) == 0u) ? asfloat(_1692) : min(_1689, _1101);
            _1697 = mad(_1696, _585, _820);
            _1698 = mad(_1696, _584, _811);
            _1699 = mad(_1696, _586, _830);
            precise float _1700 = _1697 - _773;
            precise float _1701 = _1698 - _764;
            precise float _1702 = _809 + _1699;
            precise float _1703 = 0.001000000047497451305389404296875f * _1697;
            _1704 = _1697 == 0.0f;
            _1705 = _1704 ? 0.0f : _1703;
            _1706 = asuint(_1705);
            precise float _1707 = 0.001000000047497451305389404296875f * _1698;
            _1708 = _1698 == 0.0f;
            _1709 = _1708 ? 0.0f : _1707;
            _1710 = asuint(_1709);
            precise float _1711 = _1700 * _1700;
            precise float _1714 = _1705 * _1705;
            _1715 = mad(0.001000000047497451305389404296875f, _1699, _916);
            _1716 = asuint(_1715);
            _1717 = sqrt(mad(_1702, _1702, mad(_1701, _1701, _1711)));
            _1720 = _1717 - _809;
            _1721 = sqrt(mad(_1715, _1715, mad(_1709, _1709, _1714)));
            precise float _1722 = _1720 - _788;
            precise float _1723 = _1722 * _790;
            _1725 = _790 == 0.0f;
            _1728 = clamp(((_1722 == 0.0f) || _1725) ? 0.0f : _1723, 0.0f, 1.0f);
            _1729 = _1669 >= _1721;
            uint _1783;
            uint _1784;
            uint _1785;
            if (_1729)
            {
                precise float _1730 = _1721 - _916;
                float _1732 = rcp(_1721);
                float _1733 = _1705 * _1732;
                float _1737 = _1733;
                float _1738 = _1715 * _1732;
                float _1741 = _1738;
                precise float _1749 = asfloat(ld_a0) - _916;
                float _1751 = min(_1730, 0.0500000007450580596923828125f);
                float _1762 = _1709 * _1732;
                float _1765 = _1762;
                precise float _1766 = _916 + ((((asuint(_1730) & 2147483647u) > 2139095040u) || ((asuint(_1749) & 2147483647u) > 2139095040u)) ? min(_1751, _1749) : max(_1751, min(max(_1730, 0.0500000007450580596923828125f), _1749)));
                float _1767 = _1766 * _1765;
                float _1773 = _1766 * _1737;
                float _1778 = _1766 * _1741;
                _1783 = asuint(_1778);
                _1784 = asuint(_1767);
                _1785 = asuint(_1773);
            }
            else
            {
                _1783 = _1716;
                _1784 = _1710;
                _1785 = _1706;
            }
            precise float _1786 = _1093 * _1696;
            bool _1788 = _1696 == 0.0f;
            float _1791 = sqrt(((_1093 == 0.0f) || _1788) ? 0.0f : _1786);
            float _1792 = asfloat(_1785);
            float _1793 = _1265 * _1792;
            float _1797 = asfloat(_1784);
            float4 _1816 = tex3d_92_2784.SampleLevel(_55, float3(_512, _495, _1791), 0.0f);
            float _1818 = _1816.x;
            float _1819 = _1816.y;
            float _1820 = _1816.z;
            float4 _1835 = tex3d_92_1280.SampleLevel(_55, float3(_512, _495, _1791), 0.0f);
            float _1837 = _1835.x;
            float _1838 = _1835.y;
            float _1839 = _1835.z;
            float _1840 = asfloat(_1783);
            float _1841 = mad(_1266, _1840, mad(_1264, _1797, _1793));
            float4 _1855 = tex3d_92_2560.SampleLevel(_55, float3(_512, _495, _1791), 0.0f);
            float _1857 = _1855.x;
            float _1858 = _1855.y;
            float _1859 = _1855.z;
            float4 _1874 = tex3d_92_2944.SampleLevel(_55, float3(_512, _495, _1791), 0.0f);
            float _1876 = _1874.x;
            float _1877 = _1874.y;
            float _1878 = _1874.z;
            float4 _1893 = tex3d_92_2656.SampleLevel(_55, float3(_512, _495, _1791), 0.0f);
            float _1898 = (-0.0f) - _1841;
            float _1899 = mad(_1898, _1265, _1792);
            float _1900 = mad(_1898, _1264, _1797);
            float _1901 = mad(_1898, _1266, _1840);
            float _1903 = _1899 * _1899;
            precise float _1906 = 1.0f - _916;
            uint _1910 = min((_896 + 176u), 2147483584u) >> 2u;
            float4 _1921 = asfloat(uint4(_795, ld_a1, ld_a2, ld_a3));
            float _1923 = _1921.z;
            float _1924 = _1921.w;
            uint _1927 = min((_896 + 192u), 2147483584u) >> 2u;
            float2 _1934 = asfloat(uint2(ld_a4, ld_a5));
            float _1935 = _1934.x;
            uint _1939 = min((_896 + 224u), 2147483584u) >> 2u;
            float3 _1949 = asfloat(uint3(ld_a6, ld_a7, ld_a8));
            float _1950 = _1949.x;
            uint _1954 = (0.0f < _1841) ? 1065353216u : 0u;
            float _1955 = _1906 + sqrt(mad(_1901, _1901, mad(_1900, _1900, _1903)));
            float _1956 = clamp(_1955, 0.0f, 1.0f);
            uint _1957 = asuint(_1956);
            float _1965 = (((_1954 | _1957) & 2147483647u) == 0u) ? asfloat(_1954 & _1957) : max(asfloat(_1954), _1956);
            precise float _1966 = _1950 * _1696;
            float _1970 = clamp(((_1950 == 0.0f) || _1788) ? 0.0f : _1966, 0.0f, 1.0f);
            precise float _1971 = _1923 - _1970;
            precise float _1972 = _1924 * _1971;
            float _1976 = ((_1924 == 0.0f) || (_1971 == 0.0f)) ? 0.0f : _1972;
            precise float _1977 = _1818 * _1483;
            precise float _1982 = _1819 * _1483;
            precise float _1986 = _1820 * _1483;
            float _1990 = _1837 * _1587;
            float _1995 = _1838 * _1587;
            float _1999 = _1839 * _1587;
            bool _2003 = _1923 > _1970;
            precise float _2004 = _1976 + _1970;
            precise float _2006 = _1923 * _1970;
            float _2011 = _2003 ? (((_1923 == 0.0f) || (_1970 == 0.0f)) ? 0.0f : _2006) : _1970;
            precise float _2012 = 1.0f / (_2003 ? _2004 : _1976);
            float _2013 = _2003 ? _2012 : _1976;
            precise float _2014 = _2011 * _2013;
            float _2019 = _2003 ? (((_2011 == 0.0f) || (_2013 == 0.0f)) ? 0.0f : _2014) : _1970;
            bool _2020 = !_2003;
            precise float _2021 = 1.00000095367431640625f - _2019;
            precise float _2025 = 1.0f - _1923;
            float _2027 = _2020 ? _2025 : asfloat(_1662);
            precise float _2028 = (-1.0f) + _2019;
            float _2029 = _2020 ? _2028 : _2019;
            precise float _2030 = (_2020 ? _2021 : asfloat(_1660)) - _2013;
            precise float _2032 = _2027 * _2029;
            precise float _2038 = 1.0f / (_2020 ? _2030 : _2013);
            float _2041 = _2020 ? mad(_2020 ? (((_2027 == 0.0f) || (_2029 == 0.0f)) ? 0.0f : _2032) : _2019, _2020 ? _2038 : _2013, 1.0f) : _2019;
            float _2043 = (_1990) + (_1977);
            float _2044 = (_1999) + (_1986);
            float _2045 = (_1995) + (_1982);
            precise float _2051 = _1921.y + (-1.0f);
            float _2054 = mad(_2043, _1965, _1893.x);
            float _2055 = mad(_2045, _1965, _1893.y);
            float _2056 = mad(_2044, _1965, _1893.z);
            float _2057 = mad(_2051, clamp(((asuint(_2041) & 2147483647u) == 0u) ? _2041 : max(_2041, _2041), 0.0f, 1.0f), 1.0f);
            precise float _2060 = 9.9999997473787516355514526367188e-05f * _2057;
            float _2063 = (_2057 == 0.0f) ? 0.0f : _2060;
            uint _2068 = min((_115 + 2592u), 2147483584u) >> 2u;
            float4 _2081 = asfloat(uint4(ld_a9, ld_a10, ld_a11, ld_a12));
            float _2082 = _2081.x;
            float _2083 = _2081.y;
            float _2084 = _2081.z;
            float _2085 = _2081.w;
            uint _2089 = min((_115 + 1152u), 2147483584u) >> 2u;
            float2 _2096 = asfloat(uint2(ld_a13, ld_a14));
            float _2097 = _2096.x;
            precise float _2099 = _1934.y - _1935;
            float _2100 = _2082 * _2054;
            float _2104 = _2100;
            float _2105 = _2083 * _2055;
            float _2109 = _2105;
            float _2110 = _2084 * _2056;
            float _2114 = _2110;
            float _2115 = mad(_2099, clamp(mad(_1717, _1949.y, _1949.z), 0.0f, 1.0f), _1935);
            precise float _2116 = _2063 * _2115;
            float _2120 = ((_2063 == 0.0f) || (_2115 == 0.0f)) ? 0.0f : _2116;
            precise float _2121 = _2120 * _1857;
            bool _2122 = _2120 == 0.0f;
            float _2125 = (_2122 || (_1857 == 0.0f)) ? 0.0f : _2121;
            uint _2126 = asuint(_2125);
            precise float _2127 = _2120 * _1858;
            float _2130 = (_2122 || (_1858 == 0.0f)) ? 0.0f : _2127;
            uint _2131 = asuint(_2130);
            precise float _2132 = _2120 * _1859;
            float _2135 = (_2122 || (_1859 == 0.0f)) ? 0.0f : _2132;
            uint _2136 = asuint(_2135);
            precise float _2137 = _2120 * _1876;
            float _2140 = (_2122 || (_1876 == 0.0f)) ? 0.0f : _2137;
            precise float _2142 = _2120 * _1877;
            float _2145 = (_2122 || (_1877 == 0.0f)) ? 0.0f : _2142;
            precise float _2147 = _2120 * _1878;
            float _2150 = (_2122 || (_1878 == 0.0f)) ? 0.0f : _2147;
            float _2152 = _2114 * _2120;
            float _2155 = _2152;
            float _2162 = (((_2126 | _2131) & 2147483647u) == 0u) ? asfloat(_2126 & _2131) : max(_2125, _2130);
            uint _2164 = asuint(_2162);
            float _2170 = (((_2164 | _2136) & 2147483647u) == 0u) ? asfloat(_2164 & _2136) : max(_2162, _2135);
            float _2172 = _2104 * _2120;
            float _2175 = _2172;
            float _2176 = _2109 * _2120;
            float _2179 = _2176;
            precise float _2180 = _2097 * _2170;
            uint _3449;
            uint _3450;
            uint _3451;
            uint _3452;
            uint _3453;
            uint _3454;
            uint _3455;
            uint _3456;
            uint _3457;
            uint _3458;
            uint _3459;
            uint _3460;
            uint _3461;
            uint _3462;
            uint _3463;
            if ((_1337 > _1728) ? (!(0.0f < _1728)) : true)
            {
                _3449 = asuint(_2145);
                _3450 = asuint(_2140);
                _3451 = asuint(_2150);
                _3452 = 0u;
                _3453 = 0u;
                _3454 = 0u;
                _3455 = 0u;
                _3456 = 0u;
                _3457 = 0u;
                _3458 = 0u;
                _3459 = asuint(_2170);
                _3460 = 0u;
                _3461 = 0u;
                _3462 = 0u;
                _3463 = 0u;
            }
            else
            {
                float _2193 = asfloat(ld_a15);
                float4 _2211 = tex3d_92_832.SampleLevel(_56, float3(mad(_2193, _1698, 0.5f), mad(_2193, _1697, 0.5f), _1728), 0.0f);
                float _2213 = _2211.x;
                float _2214 = _2211.y;
                float _2215 = _2211.z;
                float _2216 = _2211.w;
                bool _2217 = 0.0f < _2214;
                bool _2218 = 0.0f < _2213;
                bool _2219 = 0.0f < _2215;
                bool _2220 = 0.0f < _2216;
                uint _3282;
                if (_2220 ? false : (_2219 ? false : (_2218 ? false : (!_2217))))
                {
                    _3282 = 0u;
                }
                else
                {
                    precise float _2225 = _710 + _1697;
                    precise float _2226 = _709 + _1698;
                    precise float _2227 = _711 + _1699;
                    precise float _2228 = _2225 * _2225;
                    uint _2234 = min((_115 + 2624u), 2147483584u) >> 2u;
                    float3 _2244 = asfloat(uint3(ld_a30, ld_a31, bab_116.Load((_2234 + 2u) << 2u)));
                    float _2247 = _2244.z;
                    float _2248 = sqrt(mad(_2227, _2227, mad(_2226, _2226, _2228)));
                    precise float _2249 = 32.0f * _1728;
                    float _2253 = clamp((_1728 == 0.0f) ? 0.0f : _2249, 0.0f, 1.0f);
                    precise float _2254 = _2253 * _2213;
                    bool _2255 = _2253 == 0.0f;
                    float _2258 = (_2255 || (_2213 == 0.0f)) ? 0.0f : _2254;
                    precise float _2259 = _2253 * _2214;
                    float _2262 = (_2255 || (_2214 == 0.0f)) ? 0.0f : _2259;
                    precise float _2263 = _2253 * _2215;
                    float _2266 = (_2255 || (_2215 == 0.0f)) ? 0.0f : _2263;
                    precise float _2267 = _2253 * _2216;
                    float _2270 = (_2255 || (_2216 == 0.0f)) ? 0.0f : _2267;
                    float _2272 = clamp(mad(_2248, _2244.x, _2244.y), 0.0f, 1.0f);
                    bool _2273 = 0.0f < _2272;
                    uint _2354;
                    uint _2355;
                    if (_2273 ? false : true)
                    {
                        _2354 = 0u;
                        _2355 = 0u;
                    }
                    else
                    {
                        precise float _2278 = _2266 + _2270;
                        float4 _2294 = tex3d_92_768.SampleLevel(_57, float3(mad(_2247, _1698, _1284), mad(_2247, _1697, _1285), mad(_2247, _1699, _1286)), 0.0f);
                        precise float _2298 = _2258 + _2262;
                        precise float _2299 = _2298 + _2278;
                        precise float _2300 = 1.0f / _2299;
                        uint _2304 = min((_115 + 2608u), 2147483584u) >> 2u;
                        float4 _2317 = asfloat(uint4(bab_116.Load((_2304) << 2u), bab_116.Load((_2304 + 1u) << 2u), bab_116.Load((_2304 + 2u) << 2u), bab_116.Load((_2304 + 3u) << 2u)));
                        float _2319 = _2317.y;
                        precise float _2322 = _2319 * _2262;
                        float _2329 = mad(_2317.z, _2266, mad(_2317.w, _2270, mad(_2317.x, _2258, ((_2319 == 0.0f) || (_2262 == 0.0f)) ? 0.0f : _2322)));
                        precise float _2330 = _2329 * _2300;
                        float _2334 = ((_2329 == 0.0f) || (_2300 == 0.0f)) ? 0.0f : _2330;
                        precise float _2335 = _2334 * _2272;
                        float _2339 = ((_2334 == 0.0f) || (_2272 == 0.0f)) ? 0.0f : _2335;
                        precise float _2340 = (-0.5f) + _2294.x;
                        precise float _2342 = (-0.5f) + _2294.y;
                        precise float _2343 = _2340 * _2339;
                        bool _2345 = _2339 == 0.0f;
                        precise float _2349 = _2342 * _2339;
                        _2354 = asuint(((_2342 == 0.0f) || _2345) ? 0.0f : _2349);
                        _2355 = asuint(((_2340 == 0.0f) || _2345) ? 0.0f : _2343);
                    }
                    bool _2359 = _2273 ? false : (_2220 || (_2219 || (_2218 || _2217)));
                    float _2362 = asfloat(_2359 ? 0u : _2355);
                    precise float _2363 = _2362 + _1699;
                    precise float _2365 = asfloat(_2359 ? 0u : _2354) + _1697;
                    precise float _2366 = _2362 + _1698;
                    uint _2370 = min((_115 + 1968u), 2147483584u) >> 2u;
                    float3 _2380 = asfloat(uint3(bab_116.Load((_2370) << 2u), bab_116.Load((_2370 + 1u) << 2u), bab_116.Load((_2370 + 2u) << 2u)));
                    uint _2387 = min((_115 + 1984u), 2147483584u) >> 2u;
                    float3 _2397 = asfloat(uint3(bab_116.Load((_2387) << 2u), bab_116.Load((_2387 + 1u) << 2u), bab_116.Load((_2387 + 2u) << 2u)));
                    float _2401 = _151.x;
                    float _2402 = _151.y;
                    float _2403 = _151.z;
                    float4 _2424 = tex3d_92_768.SampleLevel(_58, float3(mad(_2402, _2366, _2397.x), mad(_2402, _2365, _2397.y), mad(_2402, _2363, _2397.z)), 0.0f);
                    float4 _2428 = tex3d_92_768.SampleLevel(_58, float3(mad(_2401, _2366, _2380.x), mad(_2401, _2365, _2380.y), mad(_2401, _2363, _2380.z)), 0.0f);
                    uint _2462;
                    uint _2463;
                    if ((_2248 < abs(_1090)) ? false : true)
                    {
                        _2462 = 1056964608u;
                        _2463 = 1056964608u;
                    }
                    else
                    {
                        uint _2438 = min((_115 + 2000u), 2147483584u) >> 2u;
                        float3 _2448 = asfloat(uint3(bab_116.Load((_2438) << 2u), bab_116.Load((_2438 + 1u) << 2u), bab_116.Load((_2438 + 2u) << 2u)));
                        float4 _2456 = tex3d_92_768.SampleLevel(_58, float3(mad(_2403, _2366, _2448.x), mad(_2403, _2365, _2448.y), mad(_2403, _2363, _2448.z)), 0.0f);
                        _2462 = asuint(_2456.x);
                        _2463 = asuint(_2456.y);
                    }
                    float _2464 = mad(_2428.x, 2.0f, -1.0f);
                    float _2465 = mad(_2424.x, 2.0f, -1.0f);
                    float _2467 = mad(asfloat(_2462), 2.0f, -1.0f);
                    float _2468 = mad(_2428.y, 2.0f, -1.0f);
                    float _2469 = mad(_2424.y, 2.0f, -1.0f);
                    float _2471 = mad(asfloat(_2463), 2.0f, -1.0f);
                    uint _2672;
                    if ((0.0f < _2258) ? false : true)
                    {
                        _2672 = 0u;
                    }
                    else
                    {
                        uint _2477 = min((_115 + 2384u), 2147483584u) >> 2u;
                        float4 _2490 = asfloat(uint4(bab_116.Load((_2477) << 2u), bab_116.Load((_2477 + 1u) << 2u), bab_116.Load((_2477 + 2u) << 2u), bab_116.Load((_2477 + 3u) << 2u)));
                        float _2493 = _2490.z;
                        uint _2498 = min((_115 + 2976u), 2147483584u) >> 2u;
                        float4 _2511 = asfloat(uint4(bab_116.Load((_2498) << 2u), bab_116.Load((_2498 + 1u) << 2u), bab_116.Load((_2498 + 2u) << 2u), bab_116.Load((_2498 + 3u) << 2u)));
                        float _2512 = _2511.x;
                        float _2513 = _2511.y;
                        float _2514 = _2511.z;
                        float _2515 = _2511.w;
                        uint _2519 = min((_115 + 2992u), 2147483584u) >> 2u;
                        float4 _2532 = asfloat(uint4(bab_116.Load((_2519) << 2u), bab_116.Load((_2519 + 1u) << 2u), bab_116.Load((_2519 + 2u) << 2u), bab_116.Load((_2519 + 3u) << 2u)));
                        uint _2540 = min((_115 + 3008u), 2147483584u) >> 2u;
                        float4 _2550 = asfloat(uint4(bab_116.Load((_2540) << 2u), _795, bab_116.Load((_2540 + 2u) << 2u), bab_116.Load((_2540 + 3u) << 2u)));
                        float _2551 = _2550.x;
                        uint _2557 = min((_115 + 3024u), 2147483584u) >> 2u;
                        float4 _2570 = asfloat(uint4(bab_116.Load((_2557) << 2u), bab_116.Load((_2557 + 1u) << 2u), bab_116.Load((_2557 + 2u) << 2u), bab_116.Load((_2557 + 3u) << 2u)));
                        float _2571 = _2570.x;
                        float _2572 = _2570.y;
                        float _2573 = _2570.z;
                        float _2574 = _2570.w;
                        uint _2578 = min((_115 + 3040u), 2147483584u) >> 2u;
                        float4 _2591 = asfloat(uint4(bab_116.Load((_2578) << 2u), bab_116.Load((_2578 + 1u) << 2u), bab_116.Load((_2578 + 2u) << 2u), bab_116.Load((_2578 + 3u) << 2u)));
                        precise float _2596 = _2490.w - _2493;
                        precise float _2597 = _2572 * _2465;
                        precise float _2602 = _2532.y - _2513;
                        float _2604 = clamp(mad(_1728, _2550.w, _2550.z), 0.0f, 1.0f);
                        precise float _2605 = _2532.x - _2512;
                        precise float _2606 = _2571 * _2464;
                        float _2611 = mad(_2591.y, _2469, ((_2572 == 0.0f) || (_2465 == 0.0f)) ? 0.0f : _2597);
                        precise float _2612 = _2573 * _2467;
                        float _2617 = mad(_2602, _2604, _2513);
                        precise float _2618 = _2532.z - _2514;
                        precise float _2621 = _2591.w - _2574;
                        precise float _2622 = _2611 * _2617;
                        precise float _2628 = _2532.w - _2515;
                        precise float _2632 = _2551 * _2258;
                        float _2637 = clamp(((_2551 == 0.0f) || (_2258 == 0.0f)) ? 0.0f : _2632, 0.0f, 1.0f);
                        float _2638 = mad(_2628, _2604, _2515);
                        precise float _2640 = _2638 * _2637;
                        float _2644 = ((_2638 == 0.0f) || (_2637 == 0.0f)) ? 0.0f : _2640;
                        precise float _2645 = mad(_2621, _2258, _2574) + mad(mad(_2591.z, _2471, ((_2573 == 0.0f) || (_2467 == 0.0f)) ? 0.0f : _2612), mad(_2618, _2604, _2514), mad(mad(_2591.x, _2468, ((_2571 == 0.0f) || (_2464 == 0.0f)) ? 0.0f : _2606), mad(_2605, _2604, _2512), ((_2611 == 0.0f) || (_2617 == 0.0f)) ? 0.0f : _2622));
                        precise float _2646 = _2644 * _2645;
                        float _2650 = ((_2644 == 0.0f) || (_2645 == 0.0f)) ? 0.0f : _2646;
                        float _2655 = ((asuint(_2650) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _2650);
                        precise float _2656 = _2258 - _2655;
                        float _2660 = mad(_2596, clamp(mad(abs(_2656), _2490.y, _2490.x), 0.0f, 1.0f), _2493);
                        precise float _2661 = _2660 * _2655;
                        float _2665 = ((_2660 == 0.0f) || (_2655 == 0.0f)) ? 0.0f : _2661;
                        _2672 = asuint(((asuint(_2665) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _2665));
                    }
                    uint _2876;
                    if ((0.0f < _2262) ? false : true)
                    {
                        _2876 = _2672;
                    }
                    else
                    {
                        uint _2677 = min((_115 + 2384u), 2147483584u) >> 2u;
                        float4 _2690 = asfloat(uint4(bab_116.Load((_2677) << 2u), bab_116.Load((_2677 + 1u) << 2u), bab_116.Load((_2677 + 2u) << 2u), bab_116.Load((_2677 + 3u) << 2u)));
                        float _2693 = _2690.z;
                        uint _2698 = min((_115 + 3088u), 2147483584u) >> 2u;
                        float4 _2711 = asfloat(uint4(bab_116.Load((_2698) << 2u), bab_116.Load((_2698 + 1u) << 2u), bab_116.Load((_2698 + 2u) << 2u), bab_116.Load((_2698 + 3u) << 2u)));
                        float _2712 = _2711.x;
                        float _2713 = _2711.y;
                        float _2714 = _2711.z;
                        float _2715 = _2711.w;
                        uint _2719 = min((_115 + 3104u), 2147483584u) >> 2u;
                        float4 _2732 = asfloat(uint4(bab_116.Load((_2719) << 2u), bab_116.Load((_2719 + 1u) << 2u), bab_116.Load((_2719 + 2u) << 2u), bab_116.Load((_2719 + 3u) << 2u)));
                        uint _2740 = min((_115 + 3120u), 2147483584u) >> 2u;
                        float4 _2750 = asfloat(uint4(bab_116.Load((_2740) << 2u), _795, bab_116.Load((_2740 + 2u) << 2u), bab_116.Load((_2740 + 3u) << 2u)));
                        float _2751 = _2750.x;
                        uint _2757 = min((_115 + 3136u), 2147483584u) >> 2u;
                        float4 _2770 = asfloat(uint4(bab_116.Load((_2757) << 2u), bab_116.Load((_2757 + 1u) << 2u), bab_116.Load((_2757 + 2u) << 2u), bab_116.Load((_2757 + 3u) << 2u)));
                        float _2771 = _2770.x;
                        float _2772 = _2770.y;
                        float _2773 = _2770.z;
                        float _2774 = _2770.w;
                        uint _2778 = min((_115 + 3152u), 2147483584u) >> 2u;
                        float4 _2791 = asfloat(uint4(bab_116.Load((_2778) << 2u), bab_116.Load((_2778 + 1u) << 2u), bab_116.Load((_2778 + 2u) << 2u), bab_116.Load((_2778 + 3u) << 2u)));
                        precise float _2796 = _2690.w - _2693;
                        precise float _2797 = _2772 * _2465;
                        precise float _2802 = _2732.y - _2713;
                        float _2804 = clamp(mad(_1728, _2750.w, _2750.z), 0.0f, 1.0f);
                        precise float _2805 = _2732.x - _2712;
                        precise float _2806 = _2771 * _2464;
                        float _2811 = mad(_2791.y, _2469, ((_2772 == 0.0f) || (_2465 == 0.0f)) ? 0.0f : _2797);
                        precise float _2812 = _2773 * _2467;
                        float _2817 = mad(_2802, _2804, _2713);
                        precise float _2818 = _2732.z - _2714;
                        precise float _2821 = _2791.w - _2774;
                        precise float _2822 = _2811 * _2817;
                        precise float _2828 = _2732.w - _2715;
                        precise float _2832 = _2751 * _2262;
                        float _2837 = clamp(((_2751 == 0.0f) || (_2262 == 0.0f)) ? 0.0f : _2832, 0.0f, 1.0f);
                        float _2838 = mad(_2828, _2804, _2715);
                        precise float _2840 = _2838 * _2837;
                        float _2844 = ((_2838 == 0.0f) || (_2837 == 0.0f)) ? 0.0f : _2840;
                        precise float _2845 = mad(_2821, _2262, _2774) + mad(mad(_2791.z, _2471, ((_2773 == 0.0f) || (_2467 == 0.0f)) ? 0.0f : _2812), mad(_2818, _2804, _2714), mad(mad(_2791.x, _2468, ((_2771 == 0.0f) || (_2464 == 0.0f)) ? 0.0f : _2806), mad(_2805, _2804, _2712), ((_2811 == 0.0f) || (_2817 == 0.0f)) ? 0.0f : _2822));
                        precise float _2846 = _2844 * _2845;
                        float _2850 = ((_2844 == 0.0f) || (_2845 == 0.0f)) ? 0.0f : _2846;
                        float _2855 = ((asuint(_2850) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _2850);
                        precise float _2856 = _2262 - _2855;
                        float _2860 = mad(_2796, clamp(mad(abs(_2856), _2690.y, _2690.x), 0.0f, 1.0f), _2693);
                        precise float _2861 = _2860 * _2855;
                        float _2865 = ((_2860 == 0.0f) || (_2855 == 0.0f)) ? 0.0f : _2861;
                        uint _2866 = asuint(_2865);
                        _2876 = asuint((((_2672 | _2866) & 2147483647u) == 0u) ? asfloat(_2672 & _2866) : max(asfloat(_2672), _2865));
                    }
                    uint _3078;
                    if ((0.0f < _2266) ? false : true)
                    {
                        _3078 = _2876;
                    }
                    else
                    {
                        uint _2881 = min((_115 + 2384u), 2147483584u) >> 2u;
                        float4 _2894 = asfloat(uint4(bab_116.Load((_2881) << 2u), bab_116.Load((_2881 + 1u) << 2u), bab_116.Load((_2881 + 2u) << 2u), bab_116.Load((_2881 + 3u) << 2u)));
                        float _2897 = _2894.z;
                        uint _2901 = min((_115 + 3200u), 2147483584u) >> 2u;
                        float4 _2914 = asfloat(uint4(bab_116.Load((_2901) << 2u), bab_116.Load((_2901 + 1u) << 2u), bab_116.Load((_2901 + 2u) << 2u), bab_116.Load((_2901 + 3u) << 2u)));
                        float _2915 = _2914.x;
                        float _2916 = _2914.y;
                        float _2917 = _2914.z;
                        float _2918 = _2914.w;
                        uint _2922 = min((_115 + 3216u), 2147483584u) >> 2u;
                        float4 _2935 = asfloat(uint4(bab_116.Load((_2922) << 2u), bab_116.Load((_2922 + 1u) << 2u), bab_116.Load((_2922 + 2u) << 2u), bab_116.Load((_2922 + 3u) << 2u)));
                        uint _2942 = min((_115 + 3232u), 2147483584u) >> 2u;
                        float4 _2952 = asfloat(uint4(bab_116.Load((_2942) << 2u), _795, bab_116.Load((_2942 + 2u) << 2u), bab_116.Load((_2942 + 3u) << 2u)));
                        float _2953 = _2952.x;
                        uint _2959 = min((_115 + 3248u), 2147483584u) >> 2u;
                        float4 _2972 = asfloat(uint4(bab_116.Load((_2959) << 2u), bab_116.Load((_2959 + 1u) << 2u), bab_116.Load((_2959 + 2u) << 2u), bab_116.Load((_2959 + 3u) << 2u)));
                        float _2973 = _2972.x;
                        float _2974 = _2972.y;
                        float _2975 = _2972.z;
                        float _2976 = _2972.w;
                        uint _2980 = min((_115 + 3264u), 2147483584u) >> 2u;
                        float4 _2993 = asfloat(uint4(bab_116.Load((_2980) << 2u), bab_116.Load((_2980 + 1u) << 2u), bab_116.Load((_2980 + 2u) << 2u), bab_116.Load((_2980 + 3u) << 2u)));
                        precise float _2998 = _2894.w - _2897;
                        precise float _2999 = _2974 * _2465;
                        precise float _3004 = _2935.y - _2916;
                        float _3006 = clamp(mad(_1728, _2952.w, _2952.z), 0.0f, 1.0f);
                        precise float _3007 = _2935.x - _2915;
                        precise float _3008 = _2973 * _2464;
                        float _3013 = mad(_2993.y, _2469, ((_2974 == 0.0f) || (_2465 == 0.0f)) ? 0.0f : _2999);
                        precise float _3014 = _2975 * _2467;
                        float _3019 = mad(_3004, _3006, _2916);
                        precise float _3020 = _2935.z - _2917;
                        precise float _3023 = _2993.w - _2976;
                        precise float _3024 = _3013 * _3019;
                        precise float _3030 = _2935.w - _2918;
                        precise float _3034 = _2953 * _2266;
                        float _3039 = clamp(((_2953 == 0.0f) || (_2266 == 0.0f)) ? 0.0f : _3034, 0.0f, 1.0f);
                        float _3040 = mad(_3030, _3006, _2918);
                        precise float _3042 = _3040 * _3039;
                        float _3046 = ((_3040 == 0.0f) || (_3039 == 0.0f)) ? 0.0f : _3042;
                        precise float _3047 = mad(_3023, _2266, _2976) + mad(mad(_2993.z, _2471, ((_2975 == 0.0f) || (_2467 == 0.0f)) ? 0.0f : _3014), mad(_3020, _3006, _2917), mad(mad(_2993.x, _2468, ((_2973 == 0.0f) || (_2464 == 0.0f)) ? 0.0f : _3008), mad(_3007, _3006, _2915), ((_3013 == 0.0f) || (_3019 == 0.0f)) ? 0.0f : _3024));
                        precise float _3048 = _3046 * _3047;
                        float _3052 = ((_3046 == 0.0f) || (_3047 == 0.0f)) ? 0.0f : _3048;
                        float _3057 = ((asuint(_3052) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _3052);
                        precise float _3058 = _2266 - _3057;
                        float _3062 = mad(_2998, clamp(mad(abs(_3058), _2894.y, _2894.x), 0.0f, 1.0f), _2897);
                        precise float _3063 = _3062 * _3057;
                        float _3067 = ((_3062 == 0.0f) || (_3057 == 0.0f)) ? 0.0f : _3063;
                        uint _3068 = asuint(_3067);
                        _3078 = asuint((((_2876 | _3068) & 2147483647u) == 0u) ? asfloat(_2876 & _3068) : max(asfloat(_2876), _3067));
                    }
                    uint _10601;
                    if ((0.0f < _2270) ? false : true)
                    {
                        _10601 = _3078;
                    }
                    else
                    {
                        uint _3083 = min((_115 + 2384u), 2147483584u) >> 2u;
                        float4 _3096 = asfloat(uint4(bab_116.Load((_3083) << 2u), bab_116.Load((_3083 + 1u) << 2u), bab_116.Load((_3083 + 2u) << 2u), bab_116.Load((_3083 + 3u) << 2u)));
                        float _3099 = _3096.z;
                        uint _3104 = min((_115 + 3312u), 2147483584u) >> 2u;
                        float4 _3117 = asfloat(uint4(bab_116.Load((_3104) << 2u), bab_116.Load((_3104 + 1u) << 2u), bab_116.Load((_3104 + 2u) << 2u), bab_116.Load((_3104 + 3u) << 2u)));
                        float _3118 = _3117.x;
                        float _3119 = _3117.y;
                        float _3120 = _3117.z;
                        float _3121 = _3117.w;
                        uint _3125 = min((_115 + 3328u), 2147483584u) >> 2u;
                        float4 _3138 = asfloat(uint4(bab_116.Load((_3125) << 2u), bab_116.Load((_3125 + 1u) << 2u), bab_116.Load((_3125 + 2u) << 2u), bab_116.Load((_3125 + 3u) << 2u)));
                        uint _3146 = min((_115 + 3344u), 2147483584u) >> 2u;
                        float4 _3156 = asfloat(uint4(bab_116.Load((_3146) << 2u), _795, bab_116.Load((_3146 + 2u) << 2u), bab_116.Load((_3146 + 3u) << 2u)));
                        float _3157 = _3156.x;
                        uint _3163 = min((_115 + 3360u), 2147483584u) >> 2u;
                        float4 _3176 = asfloat(uint4(bab_116.Load((_3163) << 2u), bab_116.Load((_3163 + 1u) << 2u), bab_116.Load((_3163 + 2u) << 2u), bab_116.Load((_3163 + 3u) << 2u)));
                        float _3177 = _3176.x;
                        float _3178 = _3176.y;
                        float _3179 = _3176.z;
                        float _3180 = _3176.w;
                        uint _3184 = min((_115 + 3376u), 2147483584u) >> 2u;
                        float4 _3197 = asfloat(uint4(bab_116.Load((_3184) << 2u), bab_116.Load((_3184 + 1u) << 2u), bab_116.Load((_3184 + 2u) << 2u), bab_116.Load((_3184 + 3u) << 2u)));
                        precise float _3202 = _3096.w - _3099;
                        precise float _3203 = _3178 * _2465;
                        precise float _3208 = _3138.y - _3119;
                        float _3210 = clamp(mad(_1728, _3156.w, _3156.z), 0.0f, 1.0f);
                        precise float _3211 = _3138.x - _3118;
                        precise float _3212 = _3177 * _2464;
                        float _3217 = mad(_3197.y, _2469, ((_3178 == 0.0f) || (_2465 == 0.0f)) ? 0.0f : _3203);
                        precise float _3218 = _3179 * _2467;
                        float _3223 = mad(_3208, _3210, _3119);
                        precise float _3224 = _3138.z - _3120;
                        precise float _3228 = _3217 * _3223;
                        precise float _3233 = _3138.w - _3121;
                        precise float _3234 = _3197.w - _3180;
                        precise float _3236 = _3157 * _2270;
                        float _3241 = clamp(((_3157 == 0.0f) || (_2270 == 0.0f)) ? 0.0f : _3236, 0.0f, 1.0f);
                        float _3243 = mad(_3233, _3210, _3121);
                        precise float _3246 = _3243 * _3241;
                        float _3250 = ((_3243 == 0.0f) || (_3241 == 0.0f)) ? 0.0f : _3246;
                        precise float _3251 = mad(_3234, _2270, _3180) + mad(mad(_3197.z, _2471, ((_3179 == 0.0f) || (_2467 == 0.0f)) ? 0.0f : _3218), mad(_3224, _3210, _3120), mad(mad(_3197.x, _2468, ((_3177 == 0.0f) || (_2464 == 0.0f)) ? 0.0f : _3212), mad(_3211, _3210, _3118), ((_3217 == 0.0f) || (_3223 == 0.0f)) ? 0.0f : _3228));
                        precise float _3252 = _3250 * _3251;
                        float _3256 = ((_3250 == 0.0f) || (_3251 == 0.0f)) ? 0.0f : _3252;
                        float _3261 = ((asuint(_3256) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _3256);
                        precise float _3262 = _2270 - _3261;
                        float _3266 = mad(_3202, clamp(mad(abs(_3262), _3096.y, _3096.x), 0.0f, 1.0f), _3099);
                        precise float _3267 = _3266 * _3261;
                        float _3271 = ((_3266 == 0.0f) || (_3261 == 0.0f)) ? 0.0f : _3267;
                        uint _3272 = asuint(_3271);
                        _10601 = asuint((((_3078 | _3272) & 2147483647u) == 0u) ? asfloat(_3078 & _3272) : max(asfloat(_3078), _3271));
                    }
                    _3282 = _10601;
                }
                float _3283 = asfloat(_3282);
                float _3288 = clamp(((_3282 & 2147483647u) == 0u) ? _3283 : max(_3283, _3283), 0.0f, 1.0f);
                uint _3293 = min((_115 + 656u), 2147483584u) >> 2u;
                float3 _3303 = asfloat(uint3(ld_a16, ld_a17, ld_a18));
                float _3304 = _3303.x;
                float _3305 = _3303.y;
                float _3306 = _3303.z;
                uint _3310 = min((_115 + 848u), 2147483584u) >> 2u;
                float3 _3320 = asfloat(uint3(ld_a19, ld_a20, ld_a21));
                float _3321 = _3320.x;
                float _3322 = _3320.y;
                float _3323 = _3320.z;
                uint _3327 = min((_115 + 944u), 2147483584u) >> 2u;
                float3 _3337 = asfloat(uint3(ld_a22, ld_a23, ld_a24));
                float _3338 = _3337.x;
                float _3339 = _3337.y;
                float _3340 = _3337.z;
                uint _3344 = min((_115 + 1952u), 2147483584u) >> 2u;
                float3 _3354 = asfloat(uint3(ld_a25, ld_a26, ld_a27));
                precise float _3358 = _3321 * _3288;
                bool _3360 = _3288 == 0.0f;
                float _3362 = ((_3321 == 0.0f) || _3360) ? 0.0f : _3358;
                uint _3363 = asuint(_3362);
                precise float _3364 = _3322 * _3288;
                float _3367 = ((_3322 == 0.0f) || _3360) ? 0.0f : _3364;
                uint _3368 = asuint(_3367);
                precise float _3369 = _3323 * _3288;
                float _3372 = ((_3323 == 0.0f) || _3360) ? 0.0f : _3369;
                uint _3373 = asuint(_3372);
                float _3386 = (((_3363 | _3368) & 2147483647u) == 0u) ? asfloat(_3363 & _3368) : max(_3362, _3367);
                uint _3388 = asuint(_3386);
                float _3394 = (((_3388 | _3373) & 2147483647u) == 0u) ? asfloat(_3388 & _3373) : max(_3386, _3372);
                precise float _3395 = _3339 * _3394;
                bool _3397 = _3394 == 0.0f;
                float _3399 = _3395;
                precise float _3400 = _3338 * _3394;
                float _3403 = _3400;
                precise float _3404 = _3340 * _3394;
                float _3407 = _3404;
                precise float _3408 = _3304 * _3394;
                precise float _3413 = _3305 * _3394;
                precise float _3418 = _3399 * _3399;
                precise float _3419 = _3306 * _3394;
                precise float _3424 = _3394 + _2170;
                float _3428 = sqrt(mad(_3407, _3407, mad(_3403, _3403, _3418)));
                precise float _3430 = (-0.0f) - _3354.x;
                precise float _3431 = _3428 * _3430;
                precise float _3437 = (-0.0f) - _3354.y;
                precise float _3438 = _3428 * _3437;
                precise float _3443 = (-0.0f) - _3354.z;
                precise float _3444 = _3428 * _3443;
                _3449 = asuint(mad(_3339, _3288, _2145));
                _3450 = asuint(mad(_3338, _3288, _2140));
                _3451 = asuint(mad(_3340, _3288, _2150));
                _3452 = asuint(_3444);
                _3453 = asuint(_3428);
                _3454 = asuint(_3438);
                _3455 = asuint(_3431);
                _3456 = _3373;
                _3457 = _3368;
                _3458 = _3363;
                _3459 = asuint(_3424);
                _3460 = asuint(((_3306 == 0.0f) || _3397) ? 0.0f : _3419);
                _3461 = asuint(((_3304 == 0.0f) || _3397) ? 0.0f : _3408);
                _3462 = asuint(((_3305 == 0.0f) || _3397) ? 0.0f : _3413);
                _3463 = asuint(_3288);
            }
            uint _3464 = 1756u + _267;
            uint _3796;
            uint _3797;
            uint _3798;
            uint _3799;
            uint _3800;
            uint _3801;
            uint _3802;
            uint _3803;
            uint _3804;
            uint _3805;
            uint _3806;
            uint _3807;
            uint _3808;
            if (asfloat(ld_a28) > _1699)
            {
                float4 _3481 = asfloat(uint4(_795, _795, _795, ld_a29));
                float _3482 = _3481.w;
                uint _3485 = min((_115 + 2624u), 2147483584u) >> 2u;
                float2 _3492 = asfloat(uint2(ld_a30, ld_a31));
                float _3496 = clamp(mad(_1696, _3492.x, _3492.y), 0.0f, 1.0f);
                precise float _3497 = _3482 * _3496;
                float _3501 = ((_3482 == 0.0f) || (_3496 == 0.0f)) ? 0.0f : _3497;
                uint _3564;
                uint _3565;
                if (0.0f < _3501)
                {
                    uint _3506 = min((_115 + 2032u), 2147483584u) >> 2u;
                    float3 _3516 = asfloat(uint3(bab_116.Load((_3506) << 2u), bab_116.Load((_3506 + 1u) << 2u), bab_116.Load((_3506 + 2u) << 2u)));
                    float3 _3528 = asfloat(uint3(_795, _795, bab_116.Load(((min((_115 + 2640u), 2147483584u) >> 2u) + 2u) << 2u)));
                    float _3529 = _3528.z;
                    float4 _3547 = tex3d_92_768.SampleLevel(_57, float3(mad(_3529, _1698, _3516.x), mad(_3529, _1697, _3516.y), mad(_3529, _1699, _3516.z)), 0.0f);
                    precise float _3551 = (-0.5f) + _3547.x;
                    precise float _3552 = (-0.5f) + _3547.y;
                    precise float _3553 = _3551 * _3501;
                    bool _3555 = _3501 == 0.0f;
                    precise float _3559 = _3552 * _3501;
                    _3564 = asuint(((_3551 == 0.0f) || _3555) ? 0.0f : _3553);
                    _3565 = asuint(((_3552 == 0.0f) || _3555) ? 0.0f : _3559);
                }
                else
                {
                    _3564 = 0u;
                    _3565 = 0u;
                }
                float _3566 = asfloat(_3564);
                precise float _3567 = _3566 + _1698;
                precise float _3569 = asfloat(_3565) + _1697;
                precise float _3570 = _3566 + _1699;
                uint _3574 = min((_115 + 528u), 2147483584u) >> 2u;
                float2 _3581 = asfloat(uint2(ld_a32, ld_a33));
                uint _3587 = min((_115 + 544u), 2147483584u) >> 2u;
                float2 _3594 = asfloat(uint2(ld_a34, ld_a35));
                uint _3614 = 56u + _196;
                precise float _3622 = 1.0f - _3594.y;
                precise float _3624 = 1.0000000116860974230803549289703e-07f + asfloat(uint4(_795, _795, _795, ld_a36)).w;
                precise float _3626 = (-0.0f) - _3581.y;
                precise float _3628 = 1.0f / _3624;
                float4 _3644 = tex2d_92_800.SampleLevel(_59, float2(mad(_3581.x, _3567, _3594.x), mad(_3569, _3626, _3622)), 0.0f);
                float _3647 = _3644.y;
                float _3648 = _3644.z;
                precise float _3651 = _3647 - asfloat(ld_a37);
                precise float _3652 = _3644.x - _3570;
                precise float _3654 = _3652 * _3628;
                float _3659 = clamp(((_3652 == 0.0f) || (_3628 == 0.0f)) ? 0.0f : _3654, 0.0f, 1.0f);
                uint _3662 = (_1699 < _3651) ? 0u : 1065353216u;
                precise float _3664 = _3659 * _3648;
                float _3668 = ((_3659 == 0.0f) || (_3648 == 0.0f)) ? 0.0f : _3664;
                uint _3669 = (asfloat(ld_a38) < _1666) ? (((_3570 < _3647) && (0.0f < _3647)) ? 1065353216u : 0u) : _1647;
                uint _10587;
                uint _10588;
                uint _10589;
                uint _10590;
                uint _10591;
                uint _10592;
                uint _10593;
                uint _10594;
                uint _10595;
                uint _10596;
                uint _10597;
                uint _10598;
                uint _10599;
                uint _10600;
                if (0.0f < _3668)
                {
                    uint _3674 = min((_115 + 624u), 2147483584u) >> 2u;
                    float3 _3684 = asfloat(uint3(bab_116.Load((_3674) << 2u), bab_116.Load((_3674 + 1u) << 2u), bab_116.Load((_3674 + 2u) << 2u)));
                    uint _3691 = min((_115 + 720u), 2147483584u) >> 2u;
                    float2 _3698 = asfloat(uint2(bab_116.Load((_3691) << 2u), bab_116.Load((_3691 + 1u) << 2u)));
                    float _3699 = _3698.x;
                    float _3700 = _3698.y;
                    uint _3704 = min((_115 + 816u), 2147483584u) >> 2u;
                    float3 _3714 = asfloat(uint3(bab_116.Load((_3704) << 2u), bab_116.Load((_3704 + 1u) << 2u), bab_116.Load((_3704 + 2u) << 2u)));
                    float _3715 = _3714.x;
                    float _3716 = _3714.y;
                    float _3717 = _3714.z;
                    uint _3721 = min((_115 + 912u), 2147483584u) >> 2u;
                    float3 _3731 = asfloat(uint3(bab_116.Load((_3721) << 2u), bab_116.Load((_3721 + 1u) << 2u), bab_116.Load((_3721 + 2u) << 2u)));
                    precise float _3735 = _3715 * _3668;
                    bool _3737 = _3668 == 0.0f;
                    float _3739 = ((_3715 == 0.0f) || _3737) ? 0.0f : _3735;
                    uint _3740 = asuint(_3739);
                    precise float _3741 = _3716 * _3668;
                    float _3744 = ((_3716 == 0.0f) || _3737) ? 0.0f : _3741;
                    uint _3745 = asuint(_3744);
                    precise float _3746 = _3717 * _3668;
                    float _3749 = ((_3717 == 0.0f) || _3737) ? 0.0f : _3746;
                    uint _3750 = asuint(_3749);
                    float _3766 = (((_3740 | _3745) & 2147483647u) == 0u) ? asfloat(_3740 & _3745) : max(_3739, _3744);
                    uint _3768 = asuint(_3766);
                    float _3774 = (((_3768 | _3750) & 2147483647u) == 0u) ? asfloat(_3768 & _3750) : max(_3766, _3749);
                    precise float _3785 = _3699 * _3774;
                    bool _3787 = _3774 == 0.0f;
                    precise float _3791 = _3700 * _3774;
                    _10587 = _3669;
                    _10588 = asuint(mad(_3731.y, _3668, asfloat(_3449)));
                    _10589 = asuint(mad(_3731.x, _3668, asfloat(_3450)));
                    _10590 = asuint(mad(_3731.z, _3668, asfloat(_3451)));
                    _10591 = _3750;
                    _10592 = _3662;
                    _10593 = _3745;
                    _10594 = _3740;
                    _10595 = asuint(((_3700 == 0.0f) || _3787) ? 0.0f : _3791);
                    _10596 = asuint(((_3699 == 0.0f) || _3787) ? 0.0f : _3785);
                    _10597 = asuint(_3774);
                    _10598 = asuint(mad(_3684.z, _3774, asfloat(_3460)));
                    _10599 = asuint(mad(_3684.x, _3774, asfloat(_3461)));
                    _10600 = asuint(mad(_3684.y, _3774, asfloat(_3462)));
                }
                else
                {
                    _10587 = _3669;
                    _10588 = _3449;
                    _10589 = _3450;
                    _10590 = _3451;
                    _10591 = 0u;
                    _10592 = _3662;
                    _10593 = 0u;
                    _10594 = 0u;
                    _10595 = 0u;
                    _10596 = 0u;
                    _10597 = 0u;
                    _10598 = _3460;
                    _10599 = _3461;
                    _10600 = _3462;
                }
                _1648 = _10587;
                _3796 = _10588;
                _3797 = _10589;
                _3798 = _10590;
                _3799 = _10591;
                _3800 = _10592;
                _3801 = _10593;
                _3802 = _10594;
                _3803 = _10595;
                _3804 = _10596;
                _3805 = _10597;
                _3806 = _10598;
                _3807 = _10599;
                _3808 = _10600;
            }
            else
            {
                _1648 = _1647;
                _3796 = _3449;
                _3797 = _3450;
                _3798 = _3451;
                _3799 = 0u;
                _3800 = 1065353216u;
                _3801 = 0u;
                _3802 = 0u;
                _3803 = 0u;
                _3804 = 0u;
                _3805 = 0u;
                _3806 = _3460;
                _3807 = _3461;
                _3808 = _3462;
            }
            uint _3812 = min((_115 + 496u), 2147483584u) >> 2u;
            float4 _3825 = asfloat(uint4(ld_a39, ld_a40, ld_a41, ld_a42));
            float _3830 = _3825.w;
            uint _3833 = min((_115 + 512u), 2147483584u) >> 2u;
            float4 _3846 = asfloat(uint4(ld_a43, ld_a44, ld_a45, ld_a46));
            float _3847 = _3846.x;
            float _3848 = _3846.y;
            float _3849 = _3846.z;
            float _3850 = _3846.w;
            uint _3854 = min((_115 + 896u), 2147483584u) >> 2u;
            float3 _3864 = asfloat(uint3(ld_a47, ld_a48, ld_a49));
            uint _3871 = min((_115 + 1056u), 2147483584u) >> 2u;
            float3 _3881 = asfloat(uint3(ld_a50, ld_a51, ld_a52));
            float _3883 = _3881.y;
            float _3884 = _3881.z;
            uint _3888 = min((_115 + 1072u), 2147483584u) >> 2u;
            float3 _3898 = asfloat(uint3(ld_a53, ld_a54, ld_a55));
            float _3900 = _3898.y;
            uint _3905 = min((_115 + 608u), 2147483584u) >> 2u;
            float3 _3915 = asfloat(uint3(ld_a56, ld_a57, ld_a58));
            uint _3922 = min((_115 + 704u), 2147483584u) >> 2u;
            float2 _3929 = asfloat(uint2(ld_a59, ld_a60));
            uint _3934 = min((_115 + 800u), 2147483584u) >> 2u;
            float3 _3944 = asfloat(uint3(ld_a61, ld_a62, ld_a63));
            float _3945 = _3944.x;
            float _3946 = _3944.y;
            float _3947 = _3944.z;
            precise float _3948 = _1720 - _3881.x;
            precise float _3949 = _1720 - _3898.x;
            precise float _3950 = (-0.0f) - _3948;
            precise float _3951 = _3950 * _3883;
            precise float _3956 = (((_3950 == 0.0f) || (_3883 == 0.0f)) ? 0.0f : _3951) + 1.0f;
            float _3957 = clamp(_3956, 0.0f, 1.0f);
            precise float _3958 = (-0.0f) - _3949;
            precise float _3959 = _3958 * _3900;
            precise float _3964 = (((_3958 == 0.0f) || (_3900 == 0.0f)) ? 0.0f : _3959) + 1.0f;
            float _3965 = clamp(_3964, 0.0f, 1.0f);
            precise float _3966 = _3957 * _3957;
            precise float _3967 = _3966 * _3957;
            float _3971 = ((_3966 == 0.0f) || (_3957 == 0.0f)) ? 0.0f : _3967;
            precise float _3972 = _3965 * _3965;
            precise float _3973 = _3884 * _3971;
            precise float _3978 = _3972 * _3965;
            float _3983 = mad(_3898.z, ((_3972 == 0.0f) || (_3965 == 0.0f)) ? 0.0f : _3978, ((_3884 == 0.0f) || (_3971 == 0.0f)) ? 0.0f : _3973);
            precise float _3984 = _3947 * _3983;
            bool _3986 = _3983 == 0.0f;
            float _3988 = ((_3947 == 0.0f) || _3986) ? 0.0f : _3984;
            uint _3989 = asuint(_3988);
            precise float _3990 = _3946 * _3983;
            float _3993 = ((_3946 == 0.0f) || _3986) ? 0.0f : _3990;
            uint _3994 = asuint(_3993);
            precise float _3995 = _3945 * _3983;
            float _3998 = ((_3945 == 0.0f) || _3986) ? 0.0f : _3995;
            uint _3999 = asuint(_3998);
            float _4001 = mad(_3864.z, _3983, asfloat(_3798));
            uint _4002 = asuint(_4001);
            float _4004 = mad(_3864.y, _3983, asfloat(_3796));
            uint _4005 = asuint(_4004);
            float _4007 = mad(_3864.x, _3983, asfloat(_3797));
            uint _4008 = asuint(_4007);
            float _4010 = mad(_3947, _3983, asfloat(_3799));
            uint _4011 = asuint(_4010);
            float _4018 = (((_3999 | _3994) & 2147483647u) == 0u) ? asfloat(_3999 & _3994) : max(_3998, _3993);
            uint _4020 = asuint(_4018);
            float _4026 = (((_4020 | _3989) & 2147483647u) == 0u) ? asfloat(_4020 & _3989) : max(_4018, _3988);
            float _4028 = mad(_3946, _3983, asfloat(_3801));
            uint _4029 = asuint(_4028);
            float _4031 = mad(_3945, _3983, asfloat(_3802));
            uint _4032 = asuint(_4031);
            precise float _4034 = _4026 + asfloat(_3805);
            float _4036 = mad(_3929.y, _4026, asfloat(_3803));
            float _4038 = mad(_3929.x, _4026, asfloat(_3804));
            float _4040 = mad(_3915.z, _4026, asfloat(_3806));
            float _4042 = mad(_3915.y, _4026, asfloat(_3808));
            precise float _4044 = _4034 + asfloat(_3459);
            float _4046 = mad(_3915.x, _4026, asfloat(_3807));
            precise float _4047 = _3850 * _4034;
            float _4051 = ((_3850 == 0.0f) || (_4034 == 0.0f)) ? 0.0f : _4047;
            float _4052 = mad(_2096.y, _4034, ((_2097 == 0.0f) || (_2170 == 0.0f)) ? 0.0f : _2180);
            bool _4053 = 0.0f < _4044;
            precise float _4054 = 1.0f / _4044;
            float _4055 = _4053 ? _4054 : _4034;
            precise float _4056 = _4055 * _4052;
            bool _4057 = _4055 == 0.0f;
            float _4061 = _4053 ? ((_4057 || (_4052 == 0.0f)) ? 0.0f : _4056) : _4052;
            precise float _4062 = _4055 * _4044;
            float _4066 = _4053 ? ((_4057 || (_4044 == 0.0f)) ? 0.0f : _4062) : 1.0f;
            uint _4067 = asuint(_4066);
            precise float _4068 = _4055 * _4051;
            float _4072 = _4053 ? ((_4057 || (_4051 == 0.0f)) ? 0.0f : _4068) : _4051;
            precise float _4073 = _4055 * _4038;
            float _4077 = _4053 ? ((_4057 || (_4038 == 0.0f)) ? 0.0f : _4073) : _4038;
            precise float _4078 = _4055 * _4036;
            float _4082 = _4053 ? ((_4057 || (_4036 == 0.0f)) ? 0.0f : _4078) : _4036;
            precise float _4083 = _4055 * _4046;
            float _4087 = _4053 ? ((_4057 || (_4046 == 0.0f)) ? 0.0f : _4083) : _4046;
            precise float _4088 = _4055 * _4042;
            float _4092 = _4053 ? ((_4057 || (_4042 == 0.0f)) ? 0.0f : _4088) : _4042;
            precise float _4093 = _4055 * _4040;
            float _4097 = _4053 ? ((_4057 || (_4040 == 0.0f)) ? 0.0f : _4093) : _4040;
            float _4099 = clamp(mad(_3825.x, _1666, _3825.y), 0.0f, 1.0f);
            uint _4361;
            uint _4362;
            uint _4363;
            uint _4364;
            uint _4365;
            if (1.0f > _4099)
            {
                uint _10581;
                uint _10582;
                uint _10583;
                uint _10584;
                uint _10585;
                uint _10586;
                if (((0.0f < _4082) || (0.0f > _4082)) ? (!((0.0f < _4077) || (0.0f > _4077))) : true)
                {
                    _10581 = _4005;
                    _10582 = _4008;
                    _10583 = _4002;
                    _10584 = _4011;
                    _10585 = _4029;
                    _10586 = _4032;
                }
                else
                {
                    precise float _4109 = 1.0f / _4082;
                    uint _4113 = min((_115 + 480u), 2147483584u) >> 2u;
                    float4 _4121 = asfloat(uint4(_795, _795, bab_116.Load((_4113 + 2u) << 2u), bab_116.Load((_4113 + 3u) << 2u)));
                    float _4122 = _4121.z;
                    float _4123 = _4121.w;
                    precise float _4124 = _4122 * _1698;
                    bool _4125 = _4122 == 0.0f;
                    float _4127 = (_4125 || _1708) ? 0.0f : _4124;
                    uint _4128 = asuint(_3825.z) * 3u;
                    precise float _4129 = _4122 * _1697;
                    float _4131 = (_4125 || _1704) ? 0.0f : _4129;
                    precise float _4133 = _4123 * _1699;
                    float _4137 = ((_4123 == 0.0f) || (_1699 == 0.0f)) ? 0.0f : _4133;
                    precise float _4146 = _3847 * _4072;
                    bool _4148 = _4072 == 0.0f;
                    float _4150 = ((_3847 == 0.0f) || _4148) ? 0.0f : _4146;
                    uint _4152 = ((uint((uint64_t(_4128) | (uint64_t(uint(int(_4128) >> int(31u))) << 32ull)) << 2ull) + 18136u) - 18120u) >> 2u;
                    uint _4157 = _4128 + 1u;
                    precise float _4158 = _3830 + (-1.0f);
                    precise float _4160 = _3848 * _4072;
                    float _4163 = ((_3848 == 0.0f) || _4148) ? 0.0f : _4160;
                    precise float _4170 = _3849 * _4072;
                    float _4173 = ((_3849 == 0.0f) || _4148) ? 0.0f : _4170;
                    precise float _4175 = _4158 * _4150;
                    bool _4176 = _4158 == 0.0f;
                    bool _4177 = _4150 == 0.0f;
                    uint _4181 = ((uint((uint64_t(_4157) | (uint64_t(uint(int(_4157) >> int(31u))) << 32ull)) << 2ull) + 18136u) - 18120u) >> 2u;
                    uint _4186 = _4128 + 2u;
                    precise float _4187 = _4158 * _4163;
                    bool _4188 = _4163 == 0.0f;
                    precise float _4192 = (-0.0f) - ((_4176 || _4177) ? 0.0f : _4175);
                    precise float _4200 = _4158 * _4173;
                    bool _4201 = _4173 == 0.0f;
                    precise float _4205 = _3830 * _4150;
                    bool _4206 = _3830 == 0.0f;
                    uint _4210 = ((uint((uint64_t(_4186) | (uint64_t(uint(int(_4186) >> int(31u))) << 32ull)) << 2ull) + 18136u) - 18120u) >> 2u;
                    uint _4215 = _4128 + 3u;
                    precise float _4216 = _3830 * _4163;
                    precise float _4220 = _3830 * _4173;
                    precise float _4229 = (-0.0f) - ((_4206 || _4177) ? 0.0f : _4205);
                    precise float _4232 = (-0.0f) - ((_4176 || _4188) ? 0.0f : _4187);
                    uint _4235 = ((uint((uint64_t(_4215) | (uint64_t(uint(int(_4215) >> int(31u))) << 32ull)) << 2ull) + 18136u) - 18120u) >> 2u;
                    uint _4240 = _4128 + 4u;
                    precise float _4241 = (-0.0f) - ((_4206 || _4188) ? 0.0f : _4216);
                    precise float _4244 = (-0.0f) - ((_4176 || _4201) ? 0.0f : _4200);
                    precise float _4252 = (-0.0f) - ((_4206 || _4201) ? 0.0f : _4220);
                    uint _4255 = _4128 + 5u;
                    uint _4257 = ((uint((uint64_t(_4240) | (uint64_t(uint(int(_4240) >> int(31u))) << 32ull)) << 2ull) + 18136u) - 18120u) >> 2u;
                    uint _4277 = ((uint((uint64_t(_4255) | (uint64_t(uint(int(_4255) >> int(31u))) << 32ull)) << 2ull) + 18136u) - 18120u) >> 2u;
                    float4 _4303 = tex3d_92_1376.SampleLevel(_58, float3(mad(asfloat(_70[(_4152 > 77u) ? 77u : _4152]), _4072, mad(_4127, 4.0f, _4229)), mad(asfloat(_70[(_4181 > 77u) ? 77u : _4181]), _4072, mad(_4131, 4.0f, _4241)), mad(asfloat(_70[(_4210 > 77u) ? 77u : _4210]), _4072, mad(_4137, 4.0f, _4252))), 0.0f);
                    float _4305 = _4303.x;
                    precise float _4309 = tex3d_92_1376.SampleLevel(_58, float3(mad(asfloat(_70[(_4235 > 77u) ? 77u : _4235]), _4072, mad(_4127, 4.0f, _4192)), mad(asfloat(_70[(_4257 > 77u) ? 77u : _4257]), _4072, mad(_4131, 4.0f, _4232)), mad(asfloat(_70[(_4277 > 77u) ? 77u : _4277]), _4072, mad(_4137, 4.0f, _4244))), 0.0f).x - _4305;
                    precise float _4310 = _4305 - _4077;
                    float _4311 = mad(_3830, _4309, _4310);
                    precise float _4312 = _4311 * _4109;
                    float _4317 = clamp(((_4311 == 0.0f) || (_4109 == 0.0f)) ? 0.0f : _4312, 0.0f, 1.0f);
                    precise float _4318 = _4317 * _4317;
                    precise float _4319 = (-2.0f) * _4317;
                    precise float _4320 = _4319 + 3.0f;
                    precise float _4322 = _4318 * _4320;
                    precise float _4327 = (-0.0f) - _4318;
                    float _4329 = mad(mad(_4327, _4320, 1.0f), _4099, ((_4318 == 0.0f) || (_4320 == 0.0f)) ? 0.0f : _4322);
                    precise float _4330 = _4329 * _4031;
                    bool _4331 = _4329 == 0.0f;
                    precise float _4336 = _4329 * _4028;
                    precise float _4341 = _4329 * _4010;
                    precise float _4346 = _4329 * _4007;
                    precise float _4351 = _4329 * _4004;
                    precise float _4356 = _4329 * _4001;
                    _10581 = asuint((_4331 || (_4004 == 0.0f)) ? 0.0f : _4351);
                    _10582 = asuint((_4331 || (_4007 == 0.0f)) ? 0.0f : _4346);
                    _10583 = asuint((_4331 || (_4001 == 0.0f)) ? 0.0f : _4356);
                    _10584 = asuint((_4331 || (_4010 == 0.0f)) ? 0.0f : _4341);
                    _10585 = asuint((_4331 || (_4028 == 0.0f)) ? 0.0f : _4336);
                    _10586 = asuint((_4331 || (_4031 == 0.0f)) ? 0.0f : _4330);
                }
                _4361 = _10581;
                _4362 = _10582;
                _4363 = _10583;
                _4364 = _10584;
                _4365 = _10585;
                _1661 = _10586;
            }
            else
            {
                _4361 = _4005;
                _4362 = _4008;
                _4363 = _4002;
                _4364 = _4011;
                _4365 = _4029;
                _1661 = _4032;
            }
            precise float _4366 = _709 + _1698;
            precise float _4367 = _710 + _1697;
            precise float _4368 = _711 + _1699;
            uint _4388 = min((_4382 + 528u), 2147483584u) >> 2u;
            float4 _4401 = asfloat(uint4(ld_a64, ld_a65, ld_a66, ld_a67));
            float _4402 = _4401.x;
            uint _4408 = min((_4382 + 544u), 2147483584u) >> 2u;
            float4 _4421 = asfloat(uint4(ld_a68, ld_a69, ld_a70, ld_a71));
            float _4422 = _4421.x;
            uint _4429 = min((_4382 + 560u), 2147483584u) >> 2u;
            float4 _4442 = asfloat(uint4(ld_a72, ld_a73, ld_a74, ld_a75));
            float _4443 = _4442.x;
            precise float _4447 = _4402 * _4366;
            bool _4449 = _4366 == 0.0f;
            precise float _4452 = _4422 * _4366;
            precise float _4456 = _4443 * _4366;
            precise float _4466 = _4401.w + mad(_4401.z, _4368, mad(_4401.y, _4367, ((_4402 == 0.0f) || _4449) ? 0.0f : _4447));
            precise float _4467 = _4421.w + mad(_4421.z, _4368, mad(_4421.y, _4367, ((_4422 == 0.0f) || _4449) ? 0.0f : _4452));
            precise float _4468 = _4442.w + mad(_4442.z, _4368, mad(_4442.y, _4367, ((_4443 == 0.0f) || _4449) ? 0.0f : _4456));
            float _4469 = mad(_4466, 2.0f, -1.0f);
            float _4471 = mad(_4467, 2.0f, -1.0f);
            uint _4477 = 2147483647u & asuint(_4471);
            uint _4478 = 2147483647u & asuint(_4469);
            uint _4518;
            uint _4519;
            uint _4520;
            uint _4521;
            if ((abs(_4471) > 1.0f) || (abs(_4469) > 1.0f))
            {
                _4518 = 1065353216u;
                _4519 = 0u;
                _4520 = 0u;
                _4521 = 0u;
            }
            else
            {
                float4 _4493 = tex2d_92_2048.SampleLevel(_54, float2(_4466, _4467), 1.0f);
                precise float _4510 = (-0.89999997615814208984375f) + ((((_4478 | _4477) & 2147483647u) == 0u) ? asfloat(_4478 & _4477) : max(asfloat(_4478), asfloat(_4477)));
                precise float _4512 = 10.0f * _4510;
                _4518 = asuint(clamp((_4510 == 0.0f) ? 0.0f : _4512, 0.0f, 1.0f));
                _4519 = asuint(_4493.x);
                _4520 = asuint(_4493.y);
                _4521 = asuint(_4493.z);
            }
            precise float _4524 = (-0.0f) - asfloat(_4519);
            float _4525 = mad(asfloat(_4520), _4468, _4524);
            float _4530 = ((asuint(_4525) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _4525);
            uint _4534 = _4521 | asuint(_4530);
            float _4538 = ((_4534 & 2147483647u) == 0u) ? asfloat(_4534) : min(asfloat(_4521), _4530);
            precise float _4539 = (-1.44269502162933349609375f) * _4538;
            uint _4545 = min((_115 + 1088u), 2147483584u) >> 2u;
            float3 _4553 = asfloat(uint3(_795, ld_a76, ld_a77));
            uint _4559 = min((_115 + 2960u), 2147483584u) >> 2u;
            float4 _4567 = asfloat(uint4(_795, _795, ld_a78, ld_a79));
            precise float _4581 = _4553.y + exp2((_4538 == 0.0f) ? 0.0f : _4539);
            float _4584 = clamp(mad(_1666, _4567.z, _4567.w), 0.0f, 1.0f);
            bool _4585 = (uint4(_795, _795, _795, ld_a80)).w == 0u;
            float _4590 = clamp(((asuint(_4581) & 2147483647u) == 0u) ? _4581 : max(_4581, _4581), 0.0f, 1.0f);
            precise float _4591 = 1.0f - _4581;
            float _4592 = clamp(_4591, 0.0f, 1.0f);
            precise float _4593 = _4584 * _4066;
            bool _4595 = _4066 == 0.0f;
            float _4597 = ((_4584 == 0.0f) || _4595) ? 0.0f : _4593;
            uint _4598 = asuint(_4597);
            precise float _4599 = _4553.z - _4590;
            float _4600 = asfloat(_4518);
            precise float _4601 = _4592 * _4600;
            float _4606 = mad(_4599, _4600, _4590);
            uint _6125;
            uint _6126;
            uint _6127;
            uint _6128;
            uint _6129;
            uint _6130;
            if (_4585)
            {
                _6125 = 1065353216u;
                _6126 = 1065353216u;
                _6127 = 1065353216u;
                _6128 = _4598;
                _6129 = _4598;
                _6130 = _4598;
            }
            else
            {
                uint _10550;
                uint _10553;
                uint _10556;
                uint _10559;
                uint _10562;
                uint _10565;
                if (_1324 > _1689)
                {
                    precise float _4608 = (-16.0f) + _1666;
                    precise float _4610 = 0.071428574621677398681640625f * _4608;
                    uint _4639 = 272u + _4638;
                    uint _4648 = 276u + _4638;
                    uint _4657 = 280u + _4638;
                    uint _4676 = (uint2(_795, bab_4383.Load(((min((_4382 + 448u), 2147483584u) >> 2u) + 1u) << 2u))).y;
                    float3 _4685 = asfloat(uint3(_795, _795, bab_4383.Load(((min((_4382 + 368u), 2147483584u) >> 2u) + 2u) << 2u)));
                    float _4686 = _4685.z;
                    precise float _4687 = (-0.0f) - asfloat(bab_4627.Load(min(((_4648 < _4638) ? 276u : _4648), 2147483584u)));
                    precise float _4688 = _1226 * _4687;
                    bool _4692 = _4676 != 0u;
                    precise float _4693 = _4686 + _4686;
                    precise float _4694 = (-0.0f) - asfloat(bab_4627.Load(min(((_4639 < _4638) ? 272u : _4639), 2147483584u)));
                    precise float _4697 = 0.5f - _4693;
                    precise float _4698 = (-0.0f) - asfloat(bab_4627.Load(min(((_4657 < _4638) ? 280u : _4657), 2147483584u)));
                    float _4699 = mad(_1234, _4698, mad(_1230, _4694, (_1351 || (_4687 == 0.0f)) ? 0.0f : _4688));
                    uint _4701 = min(_4382, 2147483584u) >> 2u;
                    float3 _4711 = asfloat(uint3(bab_4383.Load((_4701) << 2u), bab_4383.Load((_4701 + 1u) << 2u), bab_4383.Load((_4701 + 2u) << 2u)));
                    float _4712 = _4711.x;
                    float _4713 = _4711.y;
                    float _4714 = _4711.z;
                    uint _4717 = min((_4382 + 16u), 2147483584u) >> 2u;
                    float3 _4727 = asfloat(uint3(bab_4383.Load((_4717) << 2u), bab_4383.Load((_4717 + 1u) << 2u), bab_4383.Load((_4717 + 2u) << 2u)));
                    float _4728 = _4727.x;
                    float _4729 = _4727.y;
                    float _4730 = _4727.z;
                    uint _4733 = min((_4382 + 32u), 2147483584u) >> 2u;
                    float3 _4743 = asfloat(uint3(bab_4383.Load((_4733) << 2u), bab_4383.Load((_4733 + 1u) << 2u), bab_4383.Load((_4733 + 2u) << 2u)));
                    float _4744 = _4743.x;
                    float _4745 = _4743.y;
                    float _4746 = _4743.z;
                    precise float _4747 = _4699 * _4699;
                    precise float _4753 = _1338 + (-2.0f);
                    precise float _4754 = (-0.0f) - mad(mad(_4747, -0.698131024837493896484375f, -0.872663974761962890625f), _4699, 1.57079637050628662109375f);
                    precise float _4755 = 0.3183098733425140380859375f * _4754;
                    precise float _4759 = ((_4754 == 0.0f) ? 0.0f : _4755) + 1.0f;
                    float _4760 = clamp(_4759, 0.0f, 1.0f);
                    precise float _4761 = _4712 * _4366;
                    bool _4762 = _4712 == 0.0f;
                    precise float _4765 = _4713 * _4366;
                    bool _4766 = _4713 == 0.0f;
                    precise float _4769 = _4714 * _4366;
                    bool _4770 = _4714 == 0.0f;
                    uint _4780 = min((_4382 + 144u), 2147483584u) >> 2u;
                    float3 _4790 = asfloat(uint3(bab_4383.Load((_4780) << 2u), bab_4383.Load((_4780 + 1u) << 2u), bab_4383.Load((_4780 + 2u) << 2u)));
                    float _4791 = _4790.x;
                    float _4792 = _4790.y;
                    float _4793 = _4790.z;
                    uint _4796 = min((_4382 + 160u), 2147483584u) >> 2u;
                    float3 _4806 = asfloat(uint3(bab_4383.Load((_4796) << 2u), bab_4383.Load((_4796 + 1u) << 2u), bab_4383.Load((_4796 + 2u) << 2u)));
                    float _4807 = _4806.x;
                    float _4808 = _4806.y;
                    float _4809 = _4806.z;
                    uint _4812 = min((_4382 + 176u), 2147483584u) >> 2u;
                    float3 _4822 = asfloat(uint3(bab_4383.Load((_4812) << 2u), bab_4383.Load((_4812 + 1u) << 2u), bab_4383.Load((_4812 + 2u) << 2u)));
                    float _4823 = _4822.x;
                    float _4824 = _4822.y;
                    float _4825 = _4822.z;
                    uint _4828 = min((_4382 + 192u), 2147483584u) >> 2u;
                    float3 _4838 = asfloat(uint3(bab_4383.Load((_4828) << 2u), bab_4383.Load((_4828 + 1u) << 2u), bab_4383.Load((_4828 + 2u) << 2u)));
                    float _4839 = _4838.x;
                    float _4840 = _4838.y;
                    float _4841 = _4838.z;
                    uint _4845 = min((_4382 + 208u), 2147483584u) >> 2u;
                    float3 _4855 = asfloat(uint3(bab_4383.Load((_4845) << 2u), bab_4383.Load((_4845 + 1u) << 2u), bab_4383.Load((_4845 + 2u) << 2u)));
                    float _4856 = _4855.x;
                    uint _4857 = asuint(_4856);
                    float _4858 = _4855.y;
                    uint _4859 = asuint(_4858);
                    float _4860 = _4855.z;
                    uint _4861 = asuint(_4860);
                    uint _4864 = min((_4382 + 224u), 2147483584u) >> 2u;
                    float3 _4874 = asfloat(uint3(bab_4383.Load((_4864) << 2u), bab_4383.Load((_4864 + 1u) << 2u), bab_4383.Load((_4864 + 2u) << 2u)));
                    float _4875 = _4874.x;
                    float _4876 = _4874.y;
                    float _4877 = _4874.z;
                    uint _4881 = min((_4382 + 240u), 2147483584u) >> 2u;
                    float3 _4891 = asfloat(uint3(bab_4383.Load((_4881) << 2u), bab_4383.Load((_4881 + 1u) << 2u), bab_4383.Load((_4881 + 2u) << 2u)));
                    float _4892 = _4891.x;
                    float _4893 = _4891.y;
                    float _4894 = _4891.z;
                    uint _4897 = min((_4382 + 256u), 2147483584u) >> 2u;
                    float3 _4907 = asfloat(uint3(bab_4383.Load((_4897) << 2u), bab_4383.Load((_4897 + 1u) << 2u), bab_4383.Load((_4897 + 2u) << 2u)));
                    float _4908 = _4907.x;
                    float _4909 = _4907.y;
                    float _4910 = _4907.z;
                    precise float _4911 = (-0.0f) - _4760;
                    float _4913 = mad(_4744, _4368, mad(_4728, _4367, (_4762 || _4449) ? 0.0f : _4761));
                    float _4914 = mad(_4745, _4368, mad(_4729, _4367, (_4766 || _4449) ? 0.0f : _4765));
                    float _4915 = mad(_4746, _4368, mad(_4730, _4367, (_4770 || _4449) ? 0.0f : _4769));
                    float _4917 = round(mad(mad(_4911, _4753, -1.0f), clamp((_4608 == 0.0f) ? 0.0f : _4610, 0.0f, 1.0f), mad(_4760, _4753, 2.0f)));
                    uint _4918 = asuint(_4917);
                    float _4925 = (((1065353216u | _4918) & 2147483647u) == 0u) ? asfloat(1065353216u & _4918) : max(1.0f, _4917);
                    float _4927 = mad(_4791, _4913, _4856);
                    float _4929 = mad(_4792, _4914, _4858);
                    float _4931 = mad(_4793, _4915, _4860);
                    float _4933 = abs(_4927);
                    float _4934 = abs(_4929);
                    uint _4936 = asuint(_4933);
                    uint _4937 = asuint(_4934);
                    float _4943 = (((_4936 | _4937) & 2147483647u) == 0u) ? asfloat(_4936 & _4937) : max(_4933, _4934);
                    uint _4944 = asuint(_4943);
                    uint _4967;
                    if (_4676 == 0u)
                    {
                        _4967 = _4944;
                    }
                    else
                    {
                        precise float _4945 = (-0.5f) + _4931;
                        precise float _4947 = (-0.4000000059604644775390625f) + abs(_4945);
                        float _4953 = ((asuint(_4947) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _4947);
                        precise float _4954 = 5.000000476837158203125f * _4953;
                        float _4957 = (_4953 == 0.0f) ? 0.0f : _4954;
                        uint _4958 = asuint(_4957);
                        _4967 = asuint((((_4958 | _4944) & 2147483647u) == 0u) ? asfloat(_4958 & _4944) : max(_4957, _4943));
                    }
                    uint _4982;
                    if (_4697 > asfloat(_4967))
                    {
                        uint _4970 = 1324u + _267;
                        _4982 = (bab_256.Load(min(((_4970 < _267) ? 1324u : _4970), 2147483584u)) == 1065353216u) ? 9u : 8u;
                    }
                    else
                    {
                        _4982 = 8u;
                    }
                    float _4983 = mad(_4807, _4913, _4875);
                    float _4985 = mad(_4808, _4914, _4876);
                    float _4987 = mad(_4809, _4915, _4877);
                    float _4989 = abs(_4983);
                    float _4990 = abs(_4985);
                    uint _4992 = asuint(_4989);
                    uint _4993 = asuint(_4990);
                    float _4999 = (((_4992 | _4993) & 2147483647u) == 0u) ? asfloat(_4992 & _4993) : max(_4989, _4990);
                    uint _5000 = asuint(_4999);
                    uint _5021;
                    if (_4692)
                    {
                        precise float _5001 = (-0.5f) + _4987;
                        precise float _5003 = (-0.4000000059604644775390625f) + abs(_5001);
                        float _5008 = ((asuint(_5003) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _5003);
                        precise float _5009 = 5.000000476837158203125f * _5008;
                        float _5011 = (_5008 == 0.0f) ? 0.0f : _5009;
                        uint _5012 = asuint(_5011);
                        _5021 = asuint((((_5012 | _5000) & 2147483647u) == 0u) ? asfloat(_5012 & _5000) : max(_5011, _4999));
                    }
                    else
                    {
                        _5021 = _5000;
                    }
                    uint _5025 = (_4697 > asfloat(_5021)) ? (2u | _4982) : _4982;
                    float _5026 = mad(_4823, _4913, _4892);
                    float _5028 = mad(_4824, _4914, _4893);
                    float _5030 = mad(_4825, _4915, _4894);
                    float _5032 = abs(_5026);
                    float _5033 = abs(_5028);
                    uint _5035 = asuint(_5032);
                    uint _5036 = asuint(_5033);
                    float _5042 = (((_5035 | _5036) & 2147483647u) == 0u) ? asfloat(_5035 & _5036) : max(_5032, _5033);
                    uint _5043 = asuint(_5042);
                    uint _5064;
                    if (_4692)
                    {
                        precise float _5044 = (-0.5f) + _5030;
                        precise float _5046 = (-0.4000000059604644775390625f) + abs(_5044);
                        float _5051 = ((asuint(_5046) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _5046);
                        precise float _5052 = 5.000000476837158203125f * _5051;
                        float _5054 = (_5051 == 0.0f) ? 0.0f : _5052;
                        uint _5055 = asuint(_5054);
                        _5064 = asuint((((_5055 | _5043) & 2147483647u) == 0u) ? asfloat(_5055 & _5043) : max(_5054, _5042));
                    }
                    else
                    {
                        _5064 = _5043;
                    }
                    float _5069 = mad(_4840, _4914, _4909);
                    float _5071 = mad(_4839, _4913, _4908);
                    float _5073 = mad(_4841, _4915, _4910);
                    float _5075 = abs(_5071);
                    float _5076 = abs(_5069);
                    uint _5078 = asuint(_5075);
                    uint _5079 = asuint(_5076);
                    float _5085 = (((_5078 | _5079) & 2147483647u) == 0u) ? asfloat(_5078 & _5079) : max(_5075, _5076);
                    uint _5086 = asuint(_5085);
                    uint _5107;
                    if (_4692)
                    {
                        precise float _5087 = (-0.5f) + _5073;
                        precise float _5089 = (-0.4000000059604644775390625f) + abs(_5087);
                        float _5094 = ((asuint(_5089) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _5089);
                        precise float _5095 = 5.000000476837158203125f * _5094;
                        float _5097 = (_5094 == 0.0f) ? 0.0f : _5095;
                        uint _5098 = asuint(_5097);
                        _5107 = asuint((((_5098 | _5086) & 2147483647u) == 0u) ? asfloat(_5098 & _5086) : max(_5097, _5085));
                    }
                    else
                    {
                        _5107 = _5086;
                    }
                    uint _5108 = firstbitlow((_4697 > asfloat(_5064)) ? (4u | _5025) : _5025);
                    bool _5109 = 1u == _5108;
                    bool _5110 = 2u == _5108;
                    bool _5111 = 3u == _5108;
                    precise float _5116 = 0.5f + float(int(_5108));
                    uint _5119 = _5110 ? asuint(_5030) : (_5109 ? asuint(_4987) : asuint(_4931));
                    uint _5121 = _5111 ? asuint(_5071) : (_5110 ? asuint(_5026) : (_5109 ? asuint(_4983) : asuint(_4927)));
                    uint _5122 = _5111 ? asuint(_5073) : _5119;
                    precise float _5124 = _5116 + asfloat(_5111 ? asuint(_5069) : (_5110 ? asuint(_5028) : (_5109 ? asuint(_4985) : asuint(_4929))));
                    precise float _5126 = 0.5f + asfloat(_5121);
                    uint _5127 = asuint(_5126);
                    precise float _5128 = 0.25f * _5124;
                    float _5130 = (_5124 == 0.0f) ? 0.0f : _5128;
                    uint _5131 = asuint(_5130);
                    bool _5132 = 1.0f < _4925;
                    uint _5980;
                    uint _5981;
                    uint _5982;
                    uint _5983;
                    uint _5984;
                    uint _5985;
                    uint _5986;
                    uint _5987;
                    uint _5988;
                    uint _5989;
                    uint _5990;
                    uint _5991;
                    if (_5132)
                    {
                        precise float _5133 = _1687 + _1666;
                        precise float _5137 = 1.0f / _4925;
                        precise float _5140 = _709 + mad(_1666, _584, _811);
                        precise float _5142 = _710 + mad(_1666, _585, _820);
                        precise float _5143 = _709 + mad(_5133, _584, _811);
                        precise float _5144 = _710 + mad(_5133, _585, _820);
                        precise float _5145 = _711 + mad(_5133, _586, _830);
                        precise float _5146 = _711 + mad(_1666, _586, _830);
                        precise float _5147 = _1180 * _5137;
                        bool _5149 = _5137 == 0.0f;
                        float _5151 = ((_1180 == 0.0f) || _5149) ? 0.0f : _5147;
                        precise float _5152 = _4712 * _5140;
                        bool _5153 = _5140 == 0.0f;
                        precise float _5156 = _4713 * _5140;
                        precise float _5159 = _4714 * _5140;
                        precise float _5162 = _4712 * _5143;
                        bool _5163 = _5143 == 0.0f;
                        precise float _5166 = _4713 * _5143;
                        precise float _5169 = _4714 * _5143;
                        float _5178 = mad(_4744, _5146, mad(_4728, _5142, (_4762 || _5153) ? 0.0f : _5152));
                        float _5179 = mad(_4745, _5146, mad(_4729, _5142, (_4766 || _5153) ? 0.0f : _5156));
                        float _5182 = mad(_4746, _5146, mad(_4730, _5142, (_4770 || _5153) ? 0.0f : _5159));
                        precise float _5184 = (-1.0f) + _1180;
                        precise float _5185 = mad(_4745, _5145, mad(_4729, _5144, (_4766 || _5163) ? 0.0f : _5166)) - _5179;
                        uint _5186 = asuint(_5185);
                        precise float _5187 = mad(_4744, _5145, mad(_4728, _5144, (_4762 || _5163) ? 0.0f : _5162)) - _5178;
                        uint _5188 = asuint(_5187);
                        precise float _5189 = mad(_4746, _5145, mad(_4730, _5144, (_4770 || _5163) ? 0.0f : _5169)) - _5182;
                        uint _5190 = asuint(_5189);
                        precise float _5191 = _5184 + _4925;
                        float _5192 = mad(_5151, _5185, _5179);
                        uint _5193 = asuint(_5192);
                        float _5194 = mad(_5151, _5187, _5178);
                        precise float _5195 = _5191 * _5137;
                        float _5198 = ((_5191 == 0.0f) || _5149) ? 0.0f : _5195;
                        float _5199 = mad(_5151, _5189, _5182);
                        float _5200 = mad(_4791, _5194, _4856);
                        float _5202 = mad(_4792, _5192, _4858);
                        float _5204 = mad(_5198, _5187, _5178);
                        float _5205 = mad(_5198, _5185, _5179);
                        float _5206 = mad(_5198, _5189, _5182);
                        float _5207 = mad(_4793, _5199, _4860);
                        float _5209 = abs(_5200);
                        float _5210 = abs(_5202);
                        uint _5212 = asuint(_5209);
                        uint _5213 = asuint(_5210);
                        float _5219 = (((_5212 | _5213) & 2147483647u) == 0u) ? asfloat(_5212 & _5213) : max(_5209, _5210);
                        uint _5220 = asuint(_5219);
                        uint _5241;
                        if (_4692)
                        {
                            precise float _5221 = (-0.5f) + _5207;
                            precise float _5223 = (-0.4000000059604644775390625f) + abs(_5221);
                            float _5228 = ((asuint(_5223) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _5223);
                            precise float _5229 = 5.000000476837158203125f * _5228;
                            float _5231 = (_5228 == 0.0f) ? 0.0f : _5229;
                            uint _5232 = asuint(_5231);
                            _5241 = asuint((((_5232 | _5220) & 2147483647u) == 0u) ? asfloat(_5232 & _5220) : max(_5231, _5219));
                        }
                        else
                        {
                            _5241 = _5220;
                        }
                        uint _5255;
                        if (_4697 > asfloat(_5241))
                        {
                            uint _5244 = 1324u + _267;
                            _5255 = (bab_256.Load(min(((_5244 < _267) ? 1324u : _5244), 2147483584u)) == 1065353216u) ? 9u : 8u;
                        }
                        else
                        {
                            _5255 = 8u;
                        }
                        float _5256 = mad(_4807, _5194, _4875);
                        float _5258 = mad(_4808, _5192, _4876);
                        float _5260 = mad(_4809, _5199, _4877);
                        float _5262 = abs(_5256);
                        float _5263 = abs(_5258);
                        uint _5265 = asuint(_5262);
                        uint _5266 = asuint(_5263);
                        float _5272 = (((_5265 | _5266) & 2147483647u) == 0u) ? asfloat(_5265 & _5266) : max(_5262, _5263);
                        uint _5273 = asuint(_5272);
                        uint _5294;
                        if (_4692)
                        {
                            precise float _5274 = (-0.5f) + _5260;
                            precise float _5276 = (-0.4000000059604644775390625f) + abs(_5274);
                            float _5281 = ((asuint(_5276) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _5276);
                            precise float _5282 = 5.000000476837158203125f * _5281;
                            float _5284 = (_5281 == 0.0f) ? 0.0f : _5282;
                            uint _5285 = asuint(_5284);
                            _5294 = asuint((((_5285 | _5273) & 2147483647u) == 0u) ? asfloat(_5285 & _5273) : max(_5284, _5272));
                        }
                        else
                        {
                            _5294 = _5273;
                        }
                        uint _5298 = (_4697 > asfloat(_5294)) ? (2u | _5255) : _5255;
                        float _5299 = mad(_4823, _5194, _4892);
                        float _5301 = mad(_4824, _5192, _4893);
                        float _5303 = mad(_4825, _5199, _4894);
                        float _5305 = abs(_5299);
                        float _5306 = abs(_5301);
                        uint _5308 = asuint(_5305);
                        uint _5309 = asuint(_5306);
                        float _5315 = (((_5308 | _5309) & 2147483647u) == 0u) ? asfloat(_5308 & _5309) : max(_5305, _5306);
                        uint _5316 = asuint(_5315);
                        uint _5337;
                        if (_4692)
                        {
                            precise float _5317 = (-0.5f) + _5303;
                            precise float _5319 = (-0.4000000059604644775390625f) + abs(_5317);
                            float _5324 = ((asuint(_5319) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _5319);
                            precise float _5325 = 5.000000476837158203125f * _5324;
                            float _5327 = (_5324 == 0.0f) ? 0.0f : _5325;
                            uint _5328 = asuint(_5327);
                            _5337 = asuint((((_5328 | _5316) & 2147483647u) == 0u) ? asfloat(_5328 & _5316) : max(_5327, _5315));
                        }
                        else
                        {
                            _5337 = _5316;
                        }
                        float _5342 = mad(_4839, _5194, _4908);
                        float _5344 = mad(_4840, _5192, _4909);
                        float _5346 = mad(_4841, _5199, _4910);
                        float _5348 = abs(_5342);
                        float _5349 = abs(_5344);
                        uint _5351 = asuint(_5348);
                        uint _5352 = asuint(_5349);
                        float _5358 = (((_5351 | _5352) & 2147483647u) == 0u) ? asfloat(_5351 & _5352) : max(_5348, _5349);
                        uint _5359 = asuint(_5358);
                        uint _5380;
                        if (_4692)
                        {
                            precise float _5360 = (-0.5f) + _5346;
                            precise float _5362 = (-0.4000000059604644775390625f) + abs(_5360);
                            float _5367 = ((asuint(_5362) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _5362);
                            precise float _5368 = 5.000000476837158203125f * _5367;
                            float _5370 = (_5367 == 0.0f) ? 0.0f : _5368;
                            uint _5371 = asuint(_5370);
                            _5380 = asuint((((_5371 | _5359) & 2147483647u) == 0u) ? asfloat(_5371 & _5359) : max(_5370, _5358));
                        }
                        else
                        {
                            _5380 = _5359;
                        }
                        uint _5381 = firstbitlow((_4697 > asfloat(_5337)) ? (4u | _5298) : _5298);
                        bool _5382 = 1u == _5381;
                        bool _5383 = 2u == _5381;
                        bool _5384 = 3u == _5381;
                        precise float _5391 = 0.5f + float(int(_5381));
                        float _5395 = mad(_4791, _5204, _4856);
                        float _5397 = mad(_4792, _5205, _4858);
                        precise float _5400 = _5391 + asfloat(_5384 ? asuint(_5344) : (_5383 ? asuint(_5301) : (_5382 ? asuint(_5258) : asuint(_5202))));
                        float _5402 = mad(_4793, _5206, _4860);
                        precise float _5405 = 0.5f + asfloat(_5384 ? asuint(_5342) : (_5383 ? asuint(_5299) : (_5382 ? asuint(_5256) : asuint(_5200))));
                        float _5406 = abs(_5395);
                        float _5407 = abs(_5397);
                        uint _5409 = asuint(_5406);
                        uint _5410 = asuint(_5407);
                        float _5416 = (((_5409 | _5410) & 2147483647u) == 0u) ? asfloat(_5409 & _5410) : max(_5406, _5407);
                        uint _5417 = asuint(_5416);
                        precise float _5418 = 0.25f * _5400;
                        float _5420 = (_5400 == 0.0f) ? 0.0f : _5418;
                        uint _5441;
                        if (_4692)
                        {
                            precise float _5421 = (-0.5f) + _5402;
                            precise float _5423 = (-0.4000000059604644775390625f) + abs(_5421);
                            float _5428 = ((asuint(_5423) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _5423);
                            precise float _5429 = 5.000000476837158203125f * _5428;
                            float _5431 = (_5428 == 0.0f) ? 0.0f : _5429;
                            uint _5432 = asuint(_5431);
                            _5441 = asuint((((_5432 | _5417) & 2147483647u) == 0u) ? asfloat(_5432 & _5417) : max(_5431, _5416));
                        }
                        else
                        {
                            _5441 = _5417;
                        }
                        uint _5455;
                        if (_4697 > asfloat(_5441))
                        {
                            uint _5444 = 1324u + _267;
                            _5455 = (bab_256.Load(min(((_5444 < _267) ? 1324u : _5444), 2147483584u)) == 1065353216u) ? 9u : 8u;
                        }
                        else
                        {
                            _5455 = 8u;
                        }
                        float _5456 = mad(_4807, _5204, _4875);
                        float _5458 = mad(_4808, _5205, _4876);
                        float _5460 = mad(_4809, _5206, _4877);
                        float _5462 = abs(_5456);
                        float _5463 = abs(_5458);
                        uint _5465 = asuint(_5462);
                        uint _5466 = asuint(_5463);
                        float _5472 = (((_5465 | _5466) & 2147483647u) == 0u) ? asfloat(_5465 & _5466) : max(_5462, _5463);
                        uint _5473 = asuint(_5472);
                        uint _5494;
                        if (_4692)
                        {
                            precise float _5474 = (-0.5f) + _5460;
                            precise float _5476 = (-0.4000000059604644775390625f) + abs(_5474);
                            float _5481 = ((asuint(_5476) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _5476);
                            precise float _5482 = 5.000000476837158203125f * _5481;
                            float _5484 = (_5481 == 0.0f) ? 0.0f : _5482;
                            uint _5485 = asuint(_5484);
                            _5494 = asuint((((_5485 | _5473) & 2147483647u) == 0u) ? asfloat(_5485 & _5473) : max(_5484, _5472));
                        }
                        else
                        {
                            _5494 = _5473;
                        }
                        uint _5498 = (_4697 > asfloat(_5494)) ? (2u | _5455) : _5455;
                        float _5499 = mad(_4823, _5204, _4892);
                        float _5501 = mad(_4824, _5205, _4893);
                        float _5503 = mad(_4825, _5206, _4894);
                        float _5505 = abs(_5499);
                        float _5506 = abs(_5501);
                        uint _5508 = asuint(_5505);
                        uint _5509 = asuint(_5506);
                        float _5515 = (((_5508 | _5509) & 2147483647u) == 0u) ? asfloat(_5508 & _5509) : max(_5505, _5506);
                        uint _5516 = asuint(_5515);
                        uint _5537;
                        if (_4692)
                        {
                            precise float _5517 = (-0.5f) + _5503;
                            precise float _5519 = (-0.4000000059604644775390625f) + abs(_5517);
                            float _5524 = ((asuint(_5519) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _5519);
                            precise float _5525 = 5.000000476837158203125f * _5524;
                            float _5527 = (_5524 == 0.0f) ? 0.0f : _5525;
                            uint _5528 = asuint(_5527);
                            _5537 = asuint((((_5528 | _5516) & 2147483647u) == 0u) ? asfloat(_5528 & _5516) : max(_5527, _5515));
                        }
                        else
                        {
                            _5537 = _5516;
                        }
                        float _5541 = asfloat(_5384 ? asuint(_5346) : (_5383 ? asuint(_5303) : (_5382 ? asuint(_5260) : asuint(_5207))));
                        bool _5542 = 1.0f < _5541;
                        bool _5544 = 0.0f > _5541;
                        uint _5545 = firstbitlow((_4697 > asfloat(_5537)) ? (4u | _5498) : _5498);
                        bool _5546 = 1u == _5545;
                        bool _5547 = 2u == _5545;
                        bool _5548 = 3u == _5545;
                        precise float _5559 = 0.5f + float(int(_5545));
                        uint _5564 = _5548 ? asuint(mad(_4839, _5204, _4908)) : (_5547 ? asuint(_5499) : (_5546 ? asuint(_5456) : asuint(_5395)));
                        precise float _5566 = _5559 + asfloat(_5548 ? asuint(mad(_4840, _5205, _4909)) : (_5547 ? asuint(_5501) : (_5546 ? asuint(_5458) : asuint(_5397))));
                        uint _5567 = _5548 ? asuint(mad(_4841, _5206, _4910)) : (_5547 ? asuint(_5503) : (_5546 ? asuint(_5460) : asuint(_5402)));
                        precise float _5569 = 0.5f + asfloat(_5564);
                        precise float _5570 = 0.25f * _5566;
                        float _5572 = (_5566 == 0.0f) ? 0.0f : _5570;
                        bool _5574 = _5544 ? false : (!_5542);
                        uint _10569;
                        uint _10570;
                        uint _10571;
                        uint _10572;
                        uint _10573;
                        uint _10574;
                        uint _10575;
                        uint _10576;
                        uint _10577;
                        uint _10578;
                        uint _10579;
                        uint _10580;
                        if (4294967295u == (_5574 ? (((abs(asfloat(_5574 ? (_5384 ? _5380 : (_5574 ? (_5383 ? _5337 : (_5574 ? (_5382 ? _5294 : _5241) : _5564)) : _5564)) : _5564)) <= 0.5f) && (_5544 ? false : (_5542 ? false : true))) ? 4294967295u : 0u) : 0u))
                        {
                            uint _5632;
                            uint _5633;
                            uint _5634;
                            if (tex2d_92_1600.SampleLevel(_60, float2(_5126, _5130), 0.0f).x < asfloat(_5122))
                            {
                                float4 _5624 = tex2d_92_1344.SampleLevel(_54, float2(_5126, _5130), 0.0f);
                                _5632 = asuint(_5624.x);
                                _5633 = asuint(_5624.y);
                                _5634 = asuint(_5624.z);
                            }
                            else
                            {
                                _5632 = 1065353216u;
                                _5633 = 1065353216u;
                                _5634 = 1065353216u;
                            }
                            precise float _5635 = (-1.0f) + _4925;
                            bool _5637 = 1.0f < _5635;
                            uint _5658 = asuint(tex2d_92_640.SampleCmpLevelZero(_61, float2(_5405, _5420), _5541).xxxx.x);
                            bool _5659 = _5381 == _5545;
                            uint _5711;
                            uint _5712;
                            uint _5713;
                            uint _5714;
                            uint _5715;
                            uint _5716;
                            if (_5659)
                            {
                                uint _5697;
                                uint _5698;
                                uint _5699;
                                uint _5700;
                                uint _5701;
                                if (_5637)
                                {
                                    bool _10460;
                                    uint _5660 = 0u;
                                    uint _5662 = 1065353216u;
                                    uint _5664 = _5658;
                                    uint _5663;
                                    uint _5665;
                                    uint _5671;
                                    uint _5683;
                                    uint _5685;
                                    bool _5694;
                                    for (;;)
                                    {
                                        precise float _5666 = 1.0f / _5635;
                                        precise float _5667 = _5566 - _5400;
                                        precise float _5668 = _5569 - _5405;
                                        precise float _5670 = asfloat(_5567) - _5541;
                                        _5671 = asuint(_5670);
                                        precise float _5672 = 0.25f * _5667;
                                        float _5675 = asfloat(_5662);
                                        precise float _5676 = _5675 * _5666;
                                        float _5680 = ((_5675 == 0.0f) || (_5666 == 0.0f)) ? 0.0f : _5676;
                                        precise float _5681 = 1.0f + _5675;
                                        _5663 = asuint(_5681);
                                        float _5682 = mad(_5680, _5668, _5405);
                                        _5683 = asuint(_5682);
                                        float _5684 = mad((_5667 == 0.0f) ? 0.0f : _5672, _5680, _5420);
                                        _5685 = asuint(_5684);
                                        precise float _5693 = tex2d_92_640.SampleCmpLevelZero(_61, float2(_5682, _5684), mad(_5680, _5670, _5541)).xxxx.x + asfloat(_5664);
                                        _5665 = asuint(_5693);
                                        _5694 = _5681 >= _5635;
                                        if (_5694)
                                        {
                                            _10460 = false;
                                            break;
                                        }
                                        else
                                        {
                                            uint _5661 = _5660 + 1u;
                                            if (_5661 < 4096u)
                                            {
                                                _5660 = _5661;
                                                _5662 = _5663;
                                                _5664 = _5665;
                                                continue;
                                            }
                                            else
                                            {
                                                _10460 = true;
                                                break;
                                            }
                                        }
                                    }
                                    if (_10460)
                                    {
                                        _10458 = false;
                                        _10474 = _795;
                                        _10476 = _795;
                                        _10478 = _795;
                                        _10480 = _795;
                                        _10482 = _795;
                                        _10484 = _795;
                                        _10486 = _795;
                                        _10488 = _795;
                                        _10490 = _795;
                                        _10492 = _795;
                                        _10494 = _795;
                                        _10496 = _795;
                                        _10498 = _795;
                                        _10500 = _795;
                                        _10502 = _795;
                                        _10504 = _795;
                                        _10506 = _795;
                                        _10508 = _795;
                                        _10510 = _795;
                                        _10512 = _795;
                                        _10514 = _795;
                                        _10516 = _795;
                                        _10518 = _795;
                                        break;
                                    }
                                    _5697 = _5685;
                                    _5698 = _5683;
                                    _5699 = _5671;
                                    _5700 = _5663;
                                    _5701 = _5665;
                                }
                                else
                                {
                                    _5697 = _4859;
                                    _5698 = _4861;
                                    _5699 = _5188;
                                    _5700 = _5186;
                                    _5701 = _5658;
                                }
                                precise float _5709 = tex2d_92_640.SampleCmpLevelZero(_61, float2(_5569, _5572), asfloat(_5567)).xxxx.x + asfloat(_5701);
                                _5711 = asuint(_5709);
                                _5712 = _5697;
                                _5713 = _5698;
                                _5714 = _5699;
                                _5715 = _5700;
                                _5716 = _5701;
                            }
                            else
                            {
                                _5711 = _4857;
                                _5712 = _4859;
                                _5713 = _4861;
                                _5714 = _5188;
                                _5715 = _5186;
                                _5716 = _5658;
                            }
                            uint _5946;
                            uint _5947;
                            uint _5948;
                            if (_5659)
                            {
                                _5946 = _5711;
                                _5947 = _5716;
                                _5948 = _5122;
                            }
                            else
                            {
                                uint _5935;
                                uint _5936;
                                if (_5637)
                                {
                                    uint _5720;
                                    uint _5722;
                                    uint _5930;
                                    bool _10462;
                                    uint _5717 = 0u;
                                    uint _5719 = _5716;
                                    uint _5721 = 1065353216u;
                                    float _5729;
                                    float _5750;
                                    float _5751;
                                    float _5752;
                                    uint _5755;
                                    uint _5758;
                                    float _5760;
                                    uint _5761;
                                    float _5772;
                                    uint _5773;
                                    for (;;)
                                    {
                                        precise float _5723 = _5191 - _1180;
                                        precise float _5724 = 1.0f / _5635;
                                        precise float _5725 = _5723 * _5137;
                                        float _5728 = ((_5723 == 0.0f) || _5149) ? 0.0f : _5725;
                                        _5729 = asfloat(_5721);
                                        precise float _5730 = _5729 * _5724;
                                        float _5734 = ((_5729 == 0.0f) || (_5724 == 0.0f)) ? 0.0f : _5730;
                                        float _5735 = asfloat(_5714);
                                        precise float _5736 = _5735 * _5728;
                                        bool _5738 = _5728 == 0.0f;
                                        float _5741 = asfloat(_5715);
                                        precise float _5742 = _5741 * _5728;
                                        precise float _5746 = _5189 * _5728;
                                        _5750 = mad(_5734, ((_5735 == 0.0f) || _5738) ? 0.0f : _5736, _5194);
                                        _5751 = mad(_5734, ((_5741 == 0.0f) || _5738) ? 0.0f : _5742, _5192);
                                        _5752 = mad(_5734, ((_5189 == 0.0f) || _5738) ? 0.0f : _5746, _5199);
                                        float _5754 = mad(_4791, _5750, asfloat(_5711));
                                        _5755 = asuint(_5754);
                                        float _5757 = mad(_4792, _5751, asfloat(_5712));
                                        _5758 = asuint(_5757);
                                        _5760 = mad(_4793, _5752, asfloat(_5713));
                                        _5761 = asuint(_5760);
                                        float _5762 = abs(_5754);
                                        float _5763 = abs(_5757);
                                        uint _5765 = asuint(_5762);
                                        uint _5766 = asuint(_5763);
                                        _5772 = (((_5765 | _5766) & 2147483647u) == 0u) ? asfloat(_5765 & _5766) : max(_5762, _5763);
                                        _5773 = asuint(_5772);
                                        uint _5794;
                                        if (_4692)
                                        {
                                            precise float _5774 = (-0.5f) + _5760;
                                            precise float _5776 = (-0.4000000059604644775390625f) + abs(_5774);
                                            float _5781 = ((asuint(_5776) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _5776);
                                            precise float _5782 = 5.000000476837158203125f * _5781;
                                            float _5784 = (_5781 == 0.0f) ? 0.0f : _5782;
                                            uint _5785 = asuint(_5784);
                                            _5794 = asuint((((_5785 | _5773) & 2147483647u) == 0u) ? asfloat(_5785 & _5773) : max(_5784, _5772));
                                        }
                                        else
                                        {
                                            _5794 = _5773;
                                        }
                                        uint _5808;
                                        if (_4697 > asfloat(_5794))
                                        {
                                            uint _5797 = 1324u + _267;
                                            _5808 = (bab_256.Load(min(((_5797 < _267) ? 1324u : _5797), 2147483584u)) == 1065353216u) ? 9u : 8u;
                                        }
                                        else
                                        {
                                            _5808 = 8u;
                                        }
                                        float _5809 = mad(_4807, _5750, _4875);
                                        float _5811 = mad(_4808, _5751, _4876);
                                        float _5813 = mad(_4809, _5752, _4877);
                                        float _5815 = abs(_5809);
                                        float _5816 = abs(_5811);
                                        uint _5818 = asuint(_5815);
                                        uint _5819 = asuint(_5816);
                                        float _5825 = (((_5818 | _5819) & 2147483647u) == 0u) ? asfloat(_5818 & _5819) : max(_5815, _5816);
                                        uint _5826 = asuint(_5825);
                                        uint _5847;
                                        if (_4692)
                                        {
                                            precise float _5827 = (-0.5f) + _5813;
                                            precise float _5829 = (-0.4000000059604644775390625f) + abs(_5827);
                                            float _5834 = ((asuint(_5829) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _5829);
                                            precise float _5835 = 5.000000476837158203125f * _5834;
                                            float _5837 = (_5834 == 0.0f) ? 0.0f : _5835;
                                            uint _5838 = asuint(_5837);
                                            _5847 = asuint((((_5838 | _5826) & 2147483647u) == 0u) ? asfloat(_5838 & _5826) : max(_5837, _5825));
                                        }
                                        else
                                        {
                                            _5847 = _5826;
                                        }
                                        uint _5851 = (_4697 > asfloat(_5847)) ? (2u | _5808) : _5808;
                                        float _5852 = mad(_4823, _5750, _4892);
                                        float _5854 = mad(_4824, _5751, _4893);
                                        float _5856 = mad(_4825, _5752, _4894);
                                        float _5858 = abs(_5852);
                                        float _5859 = abs(_5854);
                                        uint _5861 = asuint(_5858);
                                        uint _5862 = asuint(_5859);
                                        float _5868 = (((_5861 | _5862) & 2147483647u) == 0u) ? asfloat(_5861 & _5862) : max(_5858, _5859);
                                        uint _5869 = asuint(_5868);
                                        uint _5890;
                                        if (_4692)
                                        {
                                            precise float _5870 = (-0.5f) + _5856;
                                            precise float _5872 = (-0.4000000059604644775390625f) + abs(_5870);
                                            float _5877 = ((asuint(_5872) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _5872);
                                            precise float _5878 = 5.000000476837158203125f * _5877;
                                            float _5880 = (_5877 == 0.0f) ? 0.0f : _5878;
                                            uint _5881 = asuint(_5880);
                                            _5890 = asuint((((_5881 | _5869) & 2147483647u) == 0u) ? asfloat(_5881 & _5869) : max(_5880, _5868));
                                        }
                                        else
                                        {
                                            _5890 = _5869;
                                        }
                                        precise float _5895 = 1.0f + _5729;
                                        _5722 = asuint(_5895);
                                        uint _5896 = firstbitlow((_4697 > asfloat(_5890)) ? (4u | _5851) : _5851);
                                        bool _5897 = 1u == _5896;
                                        bool _5898 = 2u == _5896;
                                        bool _5899 = 3u == _5896;
                                        precise float _5910 = 0.5f + float(int(_5896));
                                        precise float _5917 = _5910 + asfloat(_5899 ? asuint(mad(_4840, _5751, _4909)) : (_5898 ? asuint(_5854) : (_5897 ? asuint(_5811) : _5758)));
                                        precise float _5920 = 0.5f + asfloat(_5899 ? asuint(mad(_4839, _5750, _4908)) : (_5898 ? asuint(_5852) : (_5897 ? asuint(_5809) : _5755)));
                                        precise float _5921 = 0.25f * _5917;
                                        float4 _5928 = tex2d_92_640.SampleCmpLevelZero(_61, float2(_5920, (_5917 == 0.0f) ? 0.0f : _5921), asfloat(_5899 ? asuint(mad(_4841, _5752, _4910)) : (_5898 ? asuint(_5856) : (_5897 ? asuint(_5813) : _5761)))).xxxx;
                                        float _5929 = _5928.x;
                                        _5930 = asuint(_5929);
                                        precise float _5932 = _5929 + asfloat(_5719);
                                        _5720 = asuint(_5932);
                                        if (_5895 >= _5635)
                                        {
                                            _10462 = false;
                                            break;
                                        }
                                        else
                                        {
                                            uint _5718 = _5717 + 1u;
                                            if (_5718 < 4096u)
                                            {
                                                _5717 = _5718;
                                                _5719 = _5720;
                                                _5721 = _5722;
                                                continue;
                                            }
                                            else
                                            {
                                                _10462 = true;
                                                break;
                                            }
                                        }
                                    }
                                    if (_10462)
                                    {
                                        _10458 = false;
                                        _10474 = _795;
                                        _10476 = _795;
                                        _10478 = _795;
                                        _10480 = _795;
                                        _10482 = _795;
                                        _10484 = _795;
                                        _10486 = _795;
                                        _10488 = _795;
                                        _10490 = _795;
                                        _10492 = _795;
                                        _10494 = _795;
                                        _10496 = _795;
                                        _10498 = _795;
                                        _10500 = _795;
                                        _10502 = _795;
                                        _10504 = _795;
                                        _10506 = _795;
                                        _10508 = _795;
                                        _10510 = _795;
                                        _10512 = _795;
                                        _10514 = _795;
                                        _10516 = _795;
                                        _10518 = _795;
                                        break;
                                    }
                                    _5935 = _5720;
                                    _5936 = _5930;
                                }
                                else
                                {
                                    _5935 = _5716;
                                    _5936 = _5122;
                                }
                                precise float _5944 = tex2d_92_640.SampleCmpLevelZero(_61, float2(_5569, _5572), asfloat(_5567)).xxxx.x + asfloat(_5935);
                                _5946 = asuint(_5944);
                                _5947 = _5935;
                                _5948 = _5936;
                            }
                            float _5949 = asfloat(_5946);
                            precise float _5950 = _5949 * _5137;
                            float _5953 = ((_5949 == 0.0f) || _5149) ? 0.0f : _5950;
                            float _5954 = asfloat(_5632);
                            precise float _5955 = _5953 * _5954;
                            bool _5956 = _5953 == 0.0f;
                            uint _5960 = asuint((_5956 || (_5954 == 0.0f)) ? 0.0f : _5955);
                            float _5961 = asfloat(_5633);
                            precise float _5962 = _5953 * _5961;
                            uint _5966 = asuint((_5956 || (_5961 == 0.0f)) ? 0.0f : _5962);
                            float _5967 = asfloat(_5634);
                            precise float _5968 = _5953 * _5967;
                            uint _5972 = asuint(_5968);
                            _10569 = _5960;
                            _10570 = _5966;
                            _10571 = _5972;
                            _10572 = _5966;
                            _10573 = _5960;
                            _10574 = _5972;
                            _10575 = _5715;
                            _10576 = _5190;
                            _10577 = _5193;
                            _10578 = _5947;
                            _10579 = asuint(_5635);
                            _10580 = _5948;
                        }
                        else
                        {
                            _10569 = _4067;
                            _10570 = _4067;
                            _10571 = _4067;
                            _10572 = _4067;
                            _10573 = _4067;
                            _10574 = _4067;
                            _10575 = _5186;
                            _10576 = _5190;
                            _10577 = _5193;
                            _10578 = _5127;
                            _10579 = _5131;
                            _10580 = _5122;
                        }
                        _5980 = _10569;
                        _5981 = _10570;
                        _5982 = _10571;
                        _5983 = _10572;
                        _5984 = _10573;
                        _5985 = _10574;
                        _5986 = _10575;
                        _5987 = _10576;
                        _5988 = _10577;
                        _5989 = _10578;
                        _5990 = _10579;
                        _5991 = _10580;
                    }
                    else
                    {
                        _5980 = _4967;
                        _5981 = _5119;
                        _5982 = _5121;
                        _5983 = asuint(_4925);
                        _5984 = _4857;
                        _5985 = _4859;
                        _5986 = _5021;
                        _5987 = _5107;
                        _5988 = _5064;
                        _5989 = _5127;
                        _5990 = _5131;
                        _5991 = _5122;
                    }
                    uint _10549;
                    uint _10552;
                    uint _10555;
                    uint _10558;
                    uint _10561;
                    uint _10564;
                    if (_5132)
                    {
                        _10549 = _5980;
                        _10552 = _5981;
                        _10555 = _5982;
                        _10558 = _5983;
                        _10561 = _5984;
                        _10564 = _5985;
                    }
                    else
                    {
                        float _5992 = asfloat(_5991);
                        bool _5993 = 0.0f > _5992;
                        bool _5994 = 1.0f < _5992;
                        bool _5996 = _5994 ? false : (!_5993);
                        uint _10548;
                        uint _10551;
                        uint _10554;
                        uint _10557;
                        uint _10560;
                        uint _10563;
                        if (4294967295u == (_5996 ? (((abs(asfloat(_5996 ? (_5111 ? _5987 : (_5996 ? (_5110 ? _5988 : (_5996 ? (_5109 ? _5986 : _5980) : _5980)) : _5980)) : _5980)) <= 0.5f) && (_5994 ? false : (_5993 ? false : true))) ? 4294967295u : 0u) : 0u))
                        {
                            float _6026 = asfloat(_5989);
                            float _6027 = asfloat(_5990);
                            float4 _6029 = tex2d_92_2144.SampleLevel(_60, float2(_6026, _6027), 0.0f);
                            uint _6116;
                            uint _6117;
                            uint _6118;
                            if (_5992 <= _6029.y)
                            {
                                uint _6072;
                                uint _6073;
                                uint _6074;
                                if (tex2d_92_1600.SampleLevel(_60, float2(_6026, _6027), 0.0f).x < _5992)
                                {
                                    float4 _6064 = tex2d_92_1344.SampleLevel(_54, float2(_6026, _6027), 0.0f);
                                    _6072 = asuint(_6064.x);
                                    _6073 = asuint(_6064.y);
                                    _6074 = asuint(_6064.z);
                                }
                                else
                                {
                                    _6072 = 1065353216u;
                                    _6073 = 1065353216u;
                                    _6074 = 1065353216u;
                                }
                                uint _10566;
                                uint _10567;
                                uint _10568;
                                if (_5992 >= _6029.x)
                                {
                                    float4 _6092 = tex2d_92_640.SampleCmpLevelZero(_61, float2(_6026, _6027), _5992).xxxx;
                                    float _6093 = _6092.x;
                                    float _6094 = asfloat(_6072);
                                    precise float _6095 = _6093 * _6094;
                                    bool _6096 = _6093 == 0.0f;
                                    float _6101 = asfloat(_6073);
                                    precise float _6102 = _6093 * _6101;
                                    float _6107 = asfloat(_6074);
                                    precise float _6108 = _6093 * _6107;
                                    _10566 = asuint(_6095);
                                    _10567 = asuint((_6096 || (_6101 == 0.0f)) ? 0.0f : _6102);
                                    _10568 = asuint(_6108);
                                }
                                else
                                {
                                    _10566 = _6072;
                                    _10567 = _6073;
                                    _10568 = _6074;
                                }
                                _6116 = _10566;
                                _6117 = _10567;
                                _6118 = _10568;
                            }
                            else
                            {
                                _6116 = 0u;
                                _6117 = 0u;
                                _6118 = 0u;
                            }
                            _10548 = _6116;
                            _10551 = _6117;
                            _10554 = _6118;
                            _10557 = _6117;
                            _10560 = _6116;
                            _10563 = _6118;
                        }
                        else
                        {
                            _10548 = _4067;
                            _10551 = _4067;
                            _10554 = _4067;
                            _10557 = _4067;
                            _10560 = _4067;
                            _10563 = _4067;
                        }
                        _10549 = _10548;
                        _10552 = _10551;
                        _10555 = _10554;
                        _10558 = _10557;
                        _10561 = _10560;
                        _10564 = _10563;
                    }
                    _10550 = _10549;
                    _10553 = _10552;
                    _10556 = _10555;
                    _10559 = _10558;
                    _10562 = _10561;
                    _10565 = _10564;
                }
                else
                {
                    _10550 = 1065353216u;
                    _10553 = 1065353216u;
                    _10556 = 1065353216u;
                    _10559 = _4067;
                    _10562 = _4067;
                    _10565 = _4067;
                }
                _6125 = _10550;
                _6126 = _10553;
                _6127 = _10556;
                _6128 = _10559;
                _6129 = _10562;
                _6130 = _10565;
            }
            precise float _6131 = 0.00012500000593718141317367553710938f * _1699;
            bool _6133 = _1699 == 0.0f;
            float _6135 = log2(_6133 ? 0.0f : _6131);
            uint _6136 = 1024u + _737;
            float _6144 = asfloat(ld_a81);
            uint _6145 = 1028u + _737;
            uint _6179 = 8u + _6178;
            float _6186 = asfloat(ld_a82);
            uint _6187 = 1996u + _737;
            uint _6196 = 2000u + _737;
            uint _6204 = 2004u + _737;
            float _6212 = asfloat(ld_a83);
            precise float _6213 = 0.25f * _6135;
            float _6217 = mad(_6212, _4366, asfloat(ld_a84));
            float _6218 = mad(_6212, _4367, asfloat(ld_a85));
            float4 _6233 = tex2darray_92_992.SampleLevel(_54, float3(_6217, _6218, 0.0f), 0.0f);
            float4 _6251 = tex2darray_92_1152.SampleLevel(_54, float3(_6217, _6218, 0.0f), 0.0f);
            float _6253 = _6251.x;
            float _6254 = _6251.y;
            float _6255 = _6251.z;
            uint _6282 = 144u + _6281;
            float _6289 = asfloat(ld_a86);
            uint _6290 = 148u + _6281;
            float _6298 = asfloat(ld_a87);
            uint _6299 = 152u + _6281;
            float _6307 = asfloat(ld_a88);
            uint _6308 = 156u + _6281;
            float _6316 = asfloat(ld_a89);
            float4 _6332 = tex1d_92_2848.SampleLevel(_54, exp2((_6135 == 0.0f) ? 0.0f : _6213), 0.0f);
            float _6333 = _6332.x;
            float _6334 = _6332.y;
            float _6335 = _6332.z;
            uint _6339 = min((_115 + 1104u), 2147483584u) >> 2u;
            float4 _6352 = asfloat(uint4(ld_a90, ld_a91, ld_a92, ld_a93));
            float _6353 = _6352.x;
            float _6354 = _6352.y;
            float _6355 = _6352.z;
            float4 _6364 = asfloat(uint4(_795, _795, _795, ld_a94));
            float _6365 = _6364.w;
            precise float _6366 = _6233.y - _6254;
            precise float _6367 = _6233.x - _6253;
            precise float _6368 = 0.886227548122406005859375f * _6254;
            float _6371 = _6368;
            precise float _6372 = _6233.z - _6255;
            precise float _6373 = _6365 * _1699;
            float _6377 = clamp(_6373, 0.0f, 1.0f);
            precise float _6378 = 0.886227548122406005859375f * _6366;
            float _6380 = _6378;
            precise float _6381 = 0.886227548122406005859375f * _6253;
            float _6383 = _6381;
            precise float _6384 = _6186 * _6371;
            precise float _6389 = 0.886227548122406005859375f * _6367;
            float _6391 = _6389;
            precise float _6392 = 0.886227548122406005859375f * _6372;
            float _6394 = _6392;
            precise float _6395 = _6186 * _6380;
            precise float _6399 = _6186 * _6383;
            precise float _6403 = 0.886227548122406005859375f * _6255;
            float _6405 = _6403;
            precise float _6406 = _6186 * _6391;
            precise float _6410 = _6186 * _6394;
            float _6414 = mad(_6395, _6377, _6384);
            uint _6415 = 240u + _6281;
            float _6422 = asfloat(ld_a95);
            precise float _6423 = _6186 * _6405;
            float _6427 = mad(_6406, _6377, _6399);
            precise float _6429 = asfloat(_6129) - _4597;
            precise float _6430 = _6414 * _4066;
            float _6433 = _6430;
            precise float _6436 = asfloat(_6128) - _4597;
            float _6437 = mad(_6410, _6377, _6423);
            precise float _6438 = _6427 * _4066;
            float _6441 = _6438;
            precise float _6444 = _6433 * _6433;
            precise float _6446 = asfloat(_6130) - _4597;
            precise float _6447 = _6437 * _4066;
            float _6450 = _6447;
            precise float _6452 = _6353 * _6333;
            float _6456 = _6452;
            float _6457 = log2(mad(asfloat(ld_a96), _1689, 1.0f));
            precise float _6459 = _6354 * _6334;
            float _6463 = ((_6354 == 0.0f) || (_6334 == 0.0f)) ? 0.0f : _6459;
            precise float _6464 = _6355 * _6335;
            float _6468 = _6464;
            float _6469 = mad(_1325, _6446, _4597);
            float _6470 = mad(_1325, _6436, _4597);
            float _6472 = mad(_1325, _6429, _4597);
            precise float _6473 = _6316 * _6463;
            bool _6475 = _6463 == 0.0f;
            float _6477 = _6473;
            precise float _6478 = _6316 * _6456;
            float _6481 = _6478;
            precise float _6482 = _6144 * _6457;
            float _6486 = ((_6144 == 0.0f) || (_6457 == 0.0f)) ? 0.0f : _6482;
            float _6487 = sqrt(mad(_6450, _6450, mad(_6441, _6441, _6444)));
            precise float _6488 = _6316 * _6468;
            float _6491 = _6488;
            uint _6601;
            uint _6602;
            uint _6603;
            if (1.0f > _6486)
            {
                float _6497 = asfloat(ld_a97);
                uint _6498 = 1012u + _737;
                precise float _6509 = 1.0f / float(ld_a98);
                precise float _6510 = _6486 - _6509;
                precise float _6512 = (-0.949999988079071044921875f) + _6486;
                precise float _6518 = 19.999996185302734375f * _6512;
                float _6522 = clamp(_6518, 0.0f, 1.0f);
                float4 _6537 = tex3d_92_2528.SampleLevel(_54, float3(_512, _495, ((asuint(_6510) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _6510)), 0.0f);
                float _6539 = _6537.x;
                float _6540 = _6537.y;
                float _6541 = _6537.z;
                precise float _6542 = 0.886227548122406005859375f * _6541;
                float _6544 = _6542;
                precise float _6546 = 0.886227548122406005859375f * _6540;
                float _6548 = _6546;
                precise float _6550 = 0.886227548122406005859375f * _6539;
                float _6552 = _6550;
                float _6557 = ((asuint(_6544) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _6544);
                float _6561 = ((asuint(_6548) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _6548);
                float _6565 = ((asuint(_6552) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _6552);
                precise float _6566 = (-0.0f) - _6497;
                precise float _6568 = _6497 * _6557;
                precise float _6574 = _6497 * _6565;
                precise float _6579 = _6497 * _6561;
                float _6583 = mad(mad(_6566, _6557, _6437), _6522, _6568);
                float _6584 = mad(mad(_6566, _6565, _6427), _6522, _6574);
                float _6585 = mad(mad(_6566, _6561, _6414), _6522, _6579);
                precise float _6586 = _6583 * _4066;
                precise float _6591 = _6584 * _4066;
                precise float _6596 = _6585 * _4066;
                _6601 = asuint(_6596);
                _6602 = asuint(_6586);
                _6603 = asuint(_6591);
            }
            else
            {
                _6601 = asuint(_6433);
                _6602 = asuint(_6450);
                _6603 = asuint(_6441);
            }
            bool _6605 = 0.0f < asfloat(_3463);
            float3 _6614 = asfloat(uint3(_795, _795, ld_a99));
            float _6615 = _6614.z;
            float _6616 = asfloat(_3800);
            precise float _6617 = _6615 * _6616;
            float _6621 = _6617;
            float _6622 = asfloat(_6603);
            precise float _6623 = _6621 * _6622;
            float _6627 = _6623;
            float _6628 = asfloat(_6601);
            precise float _6629 = _6621 * _6628;
            float _6632 = _6629;
            float _6633 = asfloat(_6602);
            precise float _6634 = _6621 * _6633;
            float _6637 = _6634;
            precise float _6638 = _2085 * _6627;
            precise float _6643 = _2085 * _6632;
            precise float _6647 = _2085 * _6637;
            uint _6693;
            uint _6694;
            uint _6695;
            if (_6605)
            {
                float _6656 = asfloat(ld_a15);
                float4 _6673 = tex3d_92_3104.SampleLevel(_56, float3(mad(_6656, _1698, 0.5f), mad(_6656, _1697, 0.5f), _1728), 0.0f);
                float _6675 = _6673.x;
                float _6676 = _6673.y;
                float _6677 = _6673.z;
                precise float _6678 = _6186 * _6675;
                precise float _6683 = _6186 * _6676;
                precise float _6688 = _6186 * _6677;
                _6693 = asuint(_6688);
                _6694 = asuint(_6683);
                _6695 = asuint(_6678);
            }
            else
            {
                _6693 = 0u;
                _6694 = 0u;
                _6695 = 0u;
            }
            float _6696 = asfloat(_1661);
            float _6697 = asfloat(_4365);
            float _6698 = asfloat(_4364);
            float _6705 = (((_1661 | _4365) & 2147483647u) == 0u) ? asfloat(_1661 & _4365) : max(_6696, _6697);
            uint _6707 = asuint(_6705);
            uint _6717 = min((_115 + 2368u), 2147483584u) >> 2u;
            float4 _6725 = asfloat(uint4(_795, _795, ld_a100, ld_a101));
            float _6728 = mad(_6725.z, (((_6707 | _4364) & 2147483647u) == 0u) ? asfloat(_6707 & _4364) : max(_6705, _6698), -1.0f);
            precise float _6729 = _6728 * (-2.0f);
            float _6732 = clamp((_6728 == 0.0f) ? 0.0f : _6729, 0.0f, 1.0f);
            precise float _6733 = _6732 * _4061;
            float _6737 = ((_6732 == 0.0f) || (_4061 == 0.0f)) ? 0.0f : _6733;
            precise float _6740 = (-0.0f) - _6737;
            float _6741 = mad(_6740, _6737, 1.0f);
            float _6742 = log2(mad(_1490, _6737, mad(_6737, _6737, 1.0f)));
            precise float _6743 = 1.5f * _6742;
            precise float _6747 = 1.0f / exp2((_6742 == 0.0f) ? 0.0f : _6743);
            precise float _6748 = _6741 * _6747;
            float _6752 = ((_6741 == 0.0f) || (_6747 == 0.0f)) ? 0.0f : _6748;
            precise float _6753 = 0.079577468335628509521484375f * _6752;
            float _6755 = (_6752 == 0.0f) ? 0.0f : _6753;
            uint _6783;
            uint _6784;
            uint _6785;
            if (0.0f < _4087)
            {
                precise float _6757 = 0.3125f * _4092;
                float4 _6762 = tex2d_1465.SampleLevel(_54, float2((_4092 == 0.0f) ? 0.0f : _6757, _1574), 0.0f);
                float _6764 = _6762.x;
                float _6765 = _6762.y;
                float _6766 = _6762.z;
                precise float _6767 = _6764 * _4087;
                bool _6769 = _4087 == 0.0f;
                precise float _6773 = _6765 * _4087;
                precise float _6778 = _6766 * _4087;
                _6783 = asuint(_6778);
                _6784 = asuint(((_6765 == 0.0f) || _6769) ? 0.0f : _6773);
                _6785 = asuint(_6767);
            }
            else
            {
                _6783 = 0u;
                _6784 = 0u;
                _6785 = 0u;
            }
            bool _6786 = 0.0f < _4097;
            precise float _6787 = 1.25f * _1728;
            float _6792 = _6786 ? clamp((_1728 == 0.0f) ? 0.0f : _6787, 0.0f, 1.0f) : _1728;
            precise float _6793 = _1594 * _4097;
            bool _6795 = _4097 == 0.0f;
            precise float _6799 = _1598 * _4097;
            precise float _6804 = _1602 * _4097;
            float _6809 = asfloat(_6785);
            float _6811 = _6786 ? mad(_6786 ? (_6793) : _4087, _6792, _6809) : _6809;
            float _6812 = asfloat(_6784);
            float _6814 = _6786 ? mad(_6786 ? (((_1598 == 0.0f) || _6795) ? 0.0f : _6799) : _4092, _6792, _6812) : _6812;
            float _6815 = asfloat(_6783);
            float _6817 = _6786 ? mad(_6786 ? (_6804) : _4097, _6792, _6815) : _6815;
            precise float _6818 = _6472 * _4606;
            bool _6820 = _4606 == 0.0f;
            float _6822 = _6818;
            precise float _6823 = _6470 * _4606;
            bool _6824 = _6470 == 0.0f;
            float _6826 = (_6824 || _6820) ? 0.0f : _6823;
            precise float _6827 = _4606 + (-0.5f);
            precise float _6828 = _6827 * 2.0f;
            float _6829 = clamp(_6828, 0.0f, 1.0f);
            float _6830 = _6616 * _1582;
            float _6833 = _6830;
            precise float _6834 = _6469 * _4606;
            float _6837 = _6834;
            precise float _6838 = _6822 * _6456;
            float _6841 = _6838;
            precise float _6842 = _6826 * _6463;
            float _6845 = ((_6826 == 0.0f) || _6475) ? 0.0f : _6842;
            precise float _6846 = _6829 * _6811;
            float _6851 = mad(_6829, _6811, _6755);
            float _6852 = mad(_6829, _6814, _6755);
            precise float _6853 = _6422 * _6841;
            bool _6854 = _6422 == 0.0f;
            float _6857 = _6853;
            precise float _6858 = _6422 * _6845;
            float _6861 = (_6854 || (_6845 == 0.0f)) ? 0.0f : _6858;
            precise float _6862 = _6829 * _6814;
            precise float _6866 = _6829 * _6817;
            float _6870 = mad(_6829, _6817, _6755);
            float _6871 = _6833 * _6472;
            float _6874 = _6871;
            precise float _6875 = _6857 * _6851;
            precise float _6880 = _6861 * _6852;
            float _6885 = _6833 * _6470;
            float _6887 = _6885;
            float _6888 = _6833 * _6469;
            float _6890 = _6888;
            precise float _6891 = _6837 * _6468;
            float _6894 = _6891;
            float _6895 = _6874 * _6487;
            float _6899 = _6895;
            precise float _6900 = 1.0f - _4606;
            float _6901 = _6887 * _6487;
            float _6904 = _6901;
            float _6905 = _6890 * _6487;
            float _6908 = _6905;
            precise float _6909 = _6422 * _6894;
            float _6912 = _6909;
            float _6913 = _6289 * _6899;
            float _6917 = _6913;
            float _6918 = mad(0.5f, _6900, _4606);
            float _6919 = _6298 * _6904;
            float _6923 = _6919;
            float _6924 = _6307 * _6908;
            float _6928 = _6924;
            precise float _6929 = _6912 * _6870;
            float _6934 = _6917 * _6918;
            float _6939 = _6923 * _6918;
            float _6943 = _6928 * _6918;
            uint _8282;
            uint _8283;
            uint _8284;
            if (_6605)
            {
                float _6956 = (((_1637 | _1640) & 2147483647u) == 0u) ? asfloat(_1637 & _1640) : max(asfloat(_1637), asfloat(_1640));
                uint _6958 = asuint(_6956);
                precise float _6965 = (-0.0f) - _1689;
                precise float _6966 = 0.00019999999494757503271102905273438f * _6965;
                precise float _6970 = ((_6965 == 0.0f) ? 0.0f : _6966) + 1.0f;
                float _6971 = clamp(_6970, 0.0f, 1.0f);
                float _6972 = sqrt((((_6958 | _1642) & 2147483647u) == 0u) ? asfloat(_6958 & _1642) : max(_6956, asfloat(_1642)));
                precise float _6973 = 8.0f * _6971;
                float _6976 = (_6971 == 0.0f) ? 0.0f : _6973;
                precise float _6977 = _6976 * _6972;
                float _6981 = ((_6976 == 0.0f) || (_6972 == 0.0f)) ? 0.0f : _6977;
                uint _6982 = asuint(_6981);
                uint _6991 = uint(int((((1082130432u | _6982) & 2147483647u) == 0u) ? asfloat(1082130432u & _6982) : max(4.0f, _6981)));
                uint _8051;
                uint _8052;
                uint _8053;
                if (int(0u) < int(_6991))
                {
                    uint _6996 = min((_115 + 1184u), 2147483584u) >> 2u;
                    float3 _7006 = asfloat(uint3(bab_116.Load((_6996) << 2u), bab_116.Load((_6996 + 1u) << 2u), bab_116.Load((_6996 + 2u) << 2u)));
                    float _7007 = _7006.x;
                    float _7008 = _7006.y;
                    float _7009 = _7006.z;
                    float _7016 = asfloat(bab_116.Load(min((_115 + 3072u), 2147483584u)));
                    float _7023 = asfloat(bab_116.Load(min((_115 + 3184u), 2147483584u)));
                    float _7030 = asfloat(bab_116.Load(min((_115 + 3296u), 2147483584u)));
                    float _7037 = asfloat(bab_116.Load(min((_115 + 3408u), 2147483584u)));
                    uint _7041;
                    uint _7043;
                    uint _7045;
                    uint _7047;
                    bool _10464;
                    bool _10466;
                    uint _7038 = 0u;
                    uint _7040 = 0u;
                    uint _7042 = 1065353216u;
                    uint _7044 = 1065353216u;
                    uint _7046 = 1065353216u;
                    uint _7048 = 0u;
                    uint _7049;
                    float _7063;
                    float _7064;
                    float _7065;
                    float _7069;
                    float _7080;
                    bool _7084;
                    // Constants this loop re-read each pass, read once here.
                    uint ld_b0 = bab_116.Load(((min((_115 + 1968u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b1 = bab_116.Load(((min((_115 + 1968u), 2147483584u) >> 2u) + 1u) << 2u);
                    uint ld_b2 = bab_116.Load(((min((_115 + 1968u), 2147483584u) >> 2u) + 2u) << 2u);
                    uint ld_b3 = bab_116.Load(((min((_115 + 1984u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b4 = bab_116.Load(((min((_115 + 1984u), 2147483584u) >> 2u) + 1u) << 2u);
                    uint ld_b5 = bab_116.Load(((min((_115 + 1984u), 2147483584u) >> 2u) + 2u) << 2u);
                    uint ld_b6 = bab_116.Load(((min((_115 + 2384u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b7 = bab_116.Load(((min((_115 + 2384u), 2147483584u) >> 2u) + 1u) << 2u);
                    uint ld_b8 = bab_116.Load(((min((_115 + 2384u), 2147483584u) >> 2u) + 2u) << 2u);
                    uint ld_b9 = bab_116.Load(((min((_115 + 2384u), 2147483584u) >> 2u) + 3u) << 2u);
                    uint ld_b10 = bab_116.Load(((min((_115 + 2976u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b11 = bab_116.Load(((min((_115 + 2976u), 2147483584u) >> 2u) + 1u) << 2u);
                    uint ld_b12 = bab_116.Load(((min((_115 + 2976u), 2147483584u) >> 2u) + 3u) << 2u);
                    uint ld_b13 = bab_116.Load(((min((_115 + 2992u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b14 = bab_116.Load(((min((_115 + 2992u), 2147483584u) >> 2u) + 1u) << 2u);
                    uint ld_b15 = bab_116.Load(((min((_115 + 2992u), 2147483584u) >> 2u) + 3u) << 2u);
                    uint ld_b16 = bab_116.Load(((min((_115 + 3008u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b17 = bab_116.Load(((min((_115 + 3008u), 2147483584u) >> 2u) + 2u) << 2u);
                    uint ld_b18 = bab_116.Load(((min((_115 + 3008u), 2147483584u) >> 2u) + 3u) << 2u);
                    uint ld_b19 = bab_116.Load(((min((_115 + 3024u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b20 = bab_116.Load(((min((_115 + 3024u), 2147483584u) >> 2u) + 1u) << 2u);
                    uint ld_b21 = bab_116.Load(((min((_115 + 3024u), 2147483584u) >> 2u) + 3u) << 2u);
                    uint ld_b22 = bab_116.Load(((min((_115 + 3040u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b23 = bab_116.Load(((min((_115 + 3040u), 2147483584u) >> 2u) + 1u) << 2u);
                    uint ld_b24 = bab_116.Load(((min((_115 + 3040u), 2147483584u) >> 2u) + 3u) << 2u);
                    uint ld_b25 = bab_116.Load(((min((_115 + 3088u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b26 = bab_116.Load(((min((_115 + 3088u), 2147483584u) >> 2u) + 1u) << 2u);
                    uint ld_b27 = bab_116.Load(((min((_115 + 3088u), 2147483584u) >> 2u) + 3u) << 2u);
                    uint ld_b28 = bab_116.Load(((min((_115 + 3104u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b29 = bab_116.Load(((min((_115 + 3104u), 2147483584u) >> 2u) + 1u) << 2u);
                    uint ld_b30 = bab_116.Load(((min((_115 + 3104u), 2147483584u) >> 2u) + 3u) << 2u);
                    uint ld_b31 = bab_116.Load(((min((_115 + 3120u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b32 = bab_116.Load(((min((_115 + 3120u), 2147483584u) >> 2u) + 2u) << 2u);
                    uint ld_b33 = bab_116.Load(((min((_115 + 3120u), 2147483584u) >> 2u) + 3u) << 2u);
                    uint ld_b34 = bab_116.Load(((min((_115 + 3136u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b35 = bab_116.Load(((min((_115 + 3136u), 2147483584u) >> 2u) + 1u) << 2u);
                    uint ld_b36 = bab_116.Load(((min((_115 + 3136u), 2147483584u) >> 2u) + 3u) << 2u);
                    uint ld_b37 = bab_116.Load(((min((_115 + 3152u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b38 = bab_116.Load(((min((_115 + 3152u), 2147483584u) >> 2u) + 1u) << 2u);
                    uint ld_b39 = bab_116.Load(((min((_115 + 3152u), 2147483584u) >> 2u) + 3u) << 2u);
                    uint ld_b40 = bab_116.Load(((min((_115 + 3200u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b41 = bab_116.Load(((min((_115 + 3200u), 2147483584u) >> 2u) + 1u) << 2u);
                    uint ld_b42 = bab_116.Load(((min((_115 + 3200u), 2147483584u) >> 2u) + 3u) << 2u);
                    uint ld_b43 = bab_116.Load(((min((_115 + 3216u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b44 = bab_116.Load(((min((_115 + 3216u), 2147483584u) >> 2u) + 1u) << 2u);
                    uint ld_b45 = bab_116.Load(((min((_115 + 3216u), 2147483584u) >> 2u) + 3u) << 2u);
                    uint ld_b46 = bab_116.Load(((min((_115 + 3232u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b47 = bab_116.Load(((min((_115 + 3232u), 2147483584u) >> 2u) + 2u) << 2u);
                    uint ld_b48 = bab_116.Load(((min((_115 + 3232u), 2147483584u) >> 2u) + 3u) << 2u);
                    uint ld_b49 = bab_116.Load(((min((_115 + 3248u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b50 = bab_116.Load(((min((_115 + 3248u), 2147483584u) >> 2u) + 1u) << 2u);
                    uint ld_b51 = bab_116.Load(((min((_115 + 3248u), 2147483584u) >> 2u) + 3u) << 2u);
                    uint ld_b52 = bab_116.Load(((min((_115 + 3264u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b53 = bab_116.Load(((min((_115 + 3264u), 2147483584u) >> 2u) + 1u) << 2u);
                    uint ld_b54 = bab_116.Load(((min((_115 + 3264u), 2147483584u) >> 2u) + 3u) << 2u);
                    uint ld_b55 = bab_116.Load(((min((_115 + 3312u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b56 = bab_116.Load(((min((_115 + 3312u), 2147483584u) >> 2u) + 1u) << 2u);
                    uint ld_b57 = bab_116.Load(((min((_115 + 3312u), 2147483584u) >> 2u) + 3u) << 2u);
                    uint ld_b58 = bab_116.Load(((min((_115 + 3328u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b59 = bab_116.Load(((min((_115 + 3328u), 2147483584u) >> 2u) + 1u) << 2u);
                    uint ld_b60 = bab_116.Load(((min((_115 + 3328u), 2147483584u) >> 2u) + 3u) << 2u);
                    uint ld_b61 = bab_116.Load(((min((_115 + 3344u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b62 = bab_116.Load(((min((_115 + 3344u), 2147483584u) >> 2u) + 2u) << 2u);
                    uint ld_b63 = bab_116.Load(((min((_115 + 3344u), 2147483584u) >> 2u) + 3u) << 2u);
                    uint ld_b64 = bab_116.Load(((min((_115 + 3360u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b65 = bab_116.Load(((min((_115 + 3360u), 2147483584u) >> 2u) + 1u) << 2u);
                    uint ld_b66 = bab_116.Load(((min((_115 + 3360u), 2147483584u) >> 2u) + 3u) << 2u);
                    uint ld_b67 = bab_116.Load(((min((_115 + 3376u), 2147483584u) >> 2u)) << 2u);
                    uint ld_b68 = bab_116.Load(((min((_115 + 3376u), 2147483584u) >> 2u) + 1u) << 2u);
                    uint ld_b69 = bab_116.Load(((min((_115 + 3376u), 2147483584u) >> 2u) + 3u) << 2u);
                    for (;;)
                    {
                        precise float _7051 = 0.5f + float(int(_7040));
                        precise float _7053 = 1.0f / float(int(_6991));
                        precise float _7054 = _7051 * _7053;
                        float _7058 = ((_7051 == 0.0f) || (_7053 == 0.0f)) ? 0.0f : _7054;
                        precise float _7059 = _7058 * _7058;
                        precise float _7060 = 500.0f * _7059;
                        _7063 = (_7059 == 0.0f) ? 0.0f : _7060;
                        _7049 = asuint(_7063);
                        _7064 = mad(_7008, _7063, _1697);
                        _7065 = mad(_7007, _7063, _1698);
                        precise float _7066 = _7064 - _773;
                        precise float _7067 = _7065 - _764;
                        precise float _7068 = _7066 * _7066;
                        _7069 = mad(_7009, _7063, _1699);
                        precise float _7071 = _809 + _7069;
                        precise float _7074 = sqrt(mad(_7071, _7071, mad(_7067, _7067, _7068))) - _809;
                        precise float _7075 = _7074 - _788;
                        precise float _7076 = _7075 * _790;
                        _7080 = clamp(((_7075 == 0.0f) || _1725) ? 0.0f : _7076, 0.0f, 1.0f);
                        _7084 = (1.0f > _7080) ? (!(0.0f < _7080)) : true;
                        uint _7999;
                        uint _8000;
                        uint _8001;
                        if (_7084)
                        {
                            _7999 = 0u;
                            _8000 = 0u;
                            _8001 = 0u;
                        }
                        else
                        {
                            float _7090 = asfloat(ld_a15);
                            float4 _7107 = tex3d_92_832.SampleLevel(_56, float3(mad(_7090, _7065, 0.5f), mad(_7090, _7064, 0.5f), _7080), 0.0f);
                            float _7109 = _7107.x;
                            float _7110 = _7107.y;
                            float _7111 = _7107.z;
                            float _7112 = _7107.w;
                            uint _7960;
                            if ((0.0f < _7112) ? false : ((0.0f < _7111) ? false : ((0.0f < _7109) ? false : (!(0.0f < _7110)))))
                            {
                                _7960 = 0u;
                            }
                            else
                            {
                                uint _7123 = min((_115 + 1968u), 2147483584u) >> 2u;
                                float3 _7133 = asfloat(uint3(ld_b0, ld_b1, ld_b2));
                                float _7137 = _151.x;
                                float _7138 = _151.y;
                                uint _7141 = min((_115 + 1984u), 2147483584u) >> 2u;
                                float3 _7151 = asfloat(uint3(ld_b3, ld_b4, ld_b5));
                                float4 _7175 = tex3d_92_768.SampleLevel(_58, float3(mad(_7137, _7065, _7133.x), mad(_7137, _7064, _7133.y), mad(_7137, _7069, _7133.z)), 2.0f);
                                float4 _7179 = tex3d_92_768.SampleLevel(_58, float3(mad(_7138, _7065, _7151.x), mad(_7138, _7064, _7151.y), mad(_7138, _7069, _7151.z)), 2.0f);
                                precise float _7183 = 32.0f * _7080;
                                float _7186 = clamp((_7080 == 0.0f) ? 0.0f : _7183, 0.0f, 1.0f);
                                precise float _7187 = _7186 * _7109;
                                bool _7188 = _7186 == 0.0f;
                                float _7191 = (_7188 || (_7109 == 0.0f)) ? 0.0f : _7187;
                                precise float _7192 = _7186 * _7110;
                                float _7195 = (_7188 || (_7110 == 0.0f)) ? 0.0f : _7192;
                                precise float _7196 = _7186 * _7111;
                                float _7199 = (_7188 || (_7111 == 0.0f)) ? 0.0f : _7196;
                                precise float _7200 = _7186 * _7112;
                                float _7203 = (_7188 || (_7112 == 0.0f)) ? 0.0f : _7200;
                                float _7204 = mad(_7175.x, 2.0f, -1.0f);
                                float _7205 = mad(_7175.y, 2.0f, -1.0f);
                                float _7206 = mad(_7179.y, 2.0f, -1.0f);
                                float _7207 = mad(_7179.x, 2.0f, -1.0f);
                                uint _7393;
                                if ((0.0f < _7191) ? false : true)
                                {
                                    _7393 = 0u;
                                }
                                else
                                {
                                    uint _7212 = min((_115 + 2384u), 2147483584u) >> 2u;
                                    float4 _7225 = asfloat(uint4(ld_b6, ld_b7, ld_b8, ld_b9));
                                    float _7228 = _7225.z;
                                    uint _7232 = min((_115 + 2976u), 2147483584u) >> 2u;
                                    float4 _7242 = asfloat(uint4(ld_b10, ld_b11, _795, ld_b12));
                                    float _7243 = _7242.x;
                                    float _7244 = _7242.y;
                                    float _7245 = _7242.w;
                                    uint _7248 = min((_115 + 2992u), 2147483584u) >> 2u;
                                    float4 _7258 = asfloat(uint4(ld_b13, ld_b14, _795, ld_b15));
                                    uint _7264 = min((_115 + 3008u), 2147483584u) >> 2u;
                                    float4 _7274 = asfloat(uint4(ld_b16, _795, ld_b17, ld_b18));
                                    float _7275 = _7274.x;
                                    uint _7280 = min((_115 + 3024u), 2147483584u) >> 2u;
                                    float4 _7290 = asfloat(uint4(ld_b19, ld_b20, _795, ld_b21));
                                    float _7291 = _7290.x;
                                    float _7292 = _7290.y;
                                    float _7293 = _7290.w;
                                    uint _7296 = min((_115 + 3040u), 2147483584u) >> 2u;
                                    float4 _7306 = asfloat(uint4(ld_b22, ld_b23, _795, ld_b24));
                                    precise float _7310 = _7258.y - _7244;
                                    precise float _7312 = _7306.w - _7293;
                                    precise float _7314 = _7258.x - _7243;
                                    precise float _7316 = _7258.w - _7245;
                                    precise float _7318 = _7292 * _7207;
                                    float _7324 = clamp(mad(_7080, _7274.w, _7274.z), 0.0f, 1.0f);
                                    uint _7325 = WaveReadLaneFirst(asuint(_7312));
                                    uint _7326 = WaveReadLaneFirst(asuint(_7310));
                                    uint _7327 = WaveReadLaneFirst(asuint(_7316));
                                    uint _7328 = WaveReadLaneFirst(asuint(_7314));
                                    precise float _7329 = _7291 * _7204;
                                    float _7340 = mad(asfloat(_7327), _7324, _7245);
                                    precise float _7341 = _7275 * _7191;
                                    float _7346 = clamp(((_7275 == 0.0f) || (_7191 == 0.0f)) ? 0.0f : _7341, 0.0f, 1.0f);
                                    precise float _7351 = _7340 * _7346;
                                    float _7355 = ((_7340 == 0.0f) || (_7346 == 0.0f)) ? 0.0f : _7351;
                                    float _7356 = mad(mad(_7306.x, _7205, ((_7291 == 0.0f) || (_7204 == 0.0f)) ? 0.0f : _7329), mad(asfloat(_7328), _7324, _7243), mad(mad(_7306.y, _7206, ((_7292 == 0.0f) || (_7207 == 0.0f)) ? 0.0f : _7318), mad(asfloat(_7326), _7324, _7244), mad(asfloat(_7325), _7191, _7293)));
                                    precise float _7357 = _7225.w - _7228;
                                    precise float _7359 = _7355 * _7356;
                                    float _7363 = ((_7355 == 0.0f) || (_7356 == 0.0f)) ? 0.0f : _7359;
                                    uint _7365 = WaveReadLaneFirst(asuint(_7357));
                                    float _7369 = ((asuint(_7363) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _7363);
                                    precise float _7370 = (-0.0f) - _7369;
                                    precise float _7372 = _7016 * _7369;
                                    float _7376 = ((_7016 == 0.0f) || (_7369 == 0.0f)) ? 0.0f : _7372;
                                    float _7381 = mad(asfloat(_7365), clamp(mad(abs(mad(_7370, _7016, _7191)), _7225.y, _7225.x), 0.0f, 1.0f), _7228);
                                    precise float _7382 = _7381 * _7376;
                                    float _7386 = ((_7381 == 0.0f) || (_7376 == 0.0f)) ? 0.0f : _7382;
                                    _7393 = asuint(((asuint(_7386) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _7386));
                                }
                                uint _7583;
                                if ((0.0f < _7195) ? false : true)
                                {
                                    _7583 = _7393;
                                }
                                else
                                {
                                    uint _7398 = min((_115 + 2384u), 2147483584u) >> 2u;
                                    float4 _7411 = asfloat(uint4(ld_b6, ld_b7, ld_b8, ld_b9));
                                    float _7414 = _7411.z;
                                    uint _7418 = min((_115 + 3088u), 2147483584u) >> 2u;
                                    float4 _7428 = asfloat(uint4(ld_b25, ld_b26, _795, ld_b27));
                                    float _7429 = _7428.x;
                                    float _7430 = _7428.y;
                                    float _7431 = _7428.w;
                                    uint _7434 = min((_115 + 3104u), 2147483584u) >> 2u;
                                    float4 _7444 = asfloat(uint4(ld_b28, ld_b29, _795, ld_b30));
                                    uint _7450 = min((_115 + 3120u), 2147483584u) >> 2u;
                                    float4 _7460 = asfloat(uint4(ld_b31, _795, ld_b32, ld_b33));
                                    float _7461 = _7460.x;
                                    uint _7466 = min((_115 + 3136u), 2147483584u) >> 2u;
                                    float4 _7476 = asfloat(uint4(ld_b34, ld_b35, _795, ld_b36));
                                    float _7477 = _7476.x;
                                    float _7478 = _7476.y;
                                    float _7479 = _7476.w;
                                    uint _7482 = min((_115 + 3152u), 2147483584u) >> 2u;
                                    float4 _7492 = asfloat(uint4(ld_b37, ld_b38, _795, ld_b39));
                                    precise float _7496 = _7444.y - _7430;
                                    precise float _7498 = _7492.w - _7479;
                                    precise float _7500 = _7444.x - _7429;
                                    precise float _7502 = _7444.w - _7431;
                                    precise float _7504 = _7478 * _7207;
                                    float _7510 = clamp(mad(_7080, _7460.w, _7460.z), 0.0f, 1.0f);
                                    uint _7511 = WaveReadLaneFirst(asuint(_7498));
                                    uint _7512 = WaveReadLaneFirst(asuint(_7496));
                                    uint _7513 = WaveReadLaneFirst(asuint(_7502));
                                    uint _7514 = WaveReadLaneFirst(asuint(_7500));
                                    precise float _7515 = _7477 * _7204;
                                    float _7526 = mad(asfloat(_7513), _7510, _7431);
                                    precise float _7527 = _7461 * _7195;
                                    float _7532 = clamp(((_7461 == 0.0f) || (_7195 == 0.0f)) ? 0.0f : _7527, 0.0f, 1.0f);
                                    precise float _7537 = _7526 * _7532;
                                    float _7541 = ((_7526 == 0.0f) || (_7532 == 0.0f)) ? 0.0f : _7537;
                                    float _7542 = mad(mad(_7492.x, _7205, ((_7477 == 0.0f) || (_7204 == 0.0f)) ? 0.0f : _7515), mad(asfloat(_7514), _7510, _7429), mad(mad(_7492.y, _7206, ((_7478 == 0.0f) || (_7207 == 0.0f)) ? 0.0f : _7504), mad(asfloat(_7512), _7510, _7430), mad(asfloat(_7511), _7195, _7479)));
                                    precise float _7543 = _7411.w - _7414;
                                    precise float _7545 = _7541 * _7542;
                                    float _7549 = ((_7541 == 0.0f) || (_7542 == 0.0f)) ? 0.0f : _7545;
                                    uint _7551 = WaveReadLaneFirst(asuint(_7543));
                                    float _7555 = ((asuint(_7549) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _7549);
                                    precise float _7556 = (-0.0f) - _7555;
                                    precise float _7558 = _7023 * _7555;
                                    float _7562 = ((_7023 == 0.0f) || (_7555 == 0.0f)) ? 0.0f : _7558;
                                    float _7567 = mad(asfloat(_7551), clamp(mad(abs(mad(_7556, _7023, _7195)), _7411.y, _7411.x), 0.0f, 1.0f), _7414);
                                    precise float _7568 = _7567 * _7562;
                                    float _7572 = ((_7567 == 0.0f) || (_7562 == 0.0f)) ? 0.0f : _7568;
                                    uint _7573 = asuint(_7572);
                                    _7583 = asuint((((_7393 | _7573) & 2147483647u) == 0u) ? asfloat(_7393 & _7573) : max(asfloat(_7393), _7572));
                                }
                                uint _7773;
                                if ((0.0f < _7199) ? false : true)
                                {
                                    _7773 = _7583;
                                }
                                else
                                {
                                    uint _7588 = min((_115 + 2384u), 2147483584u) >> 2u;
                                    float4 _7601 = asfloat(uint4(ld_b6, ld_b7, ld_b8, ld_b9));
                                    float _7604 = _7601.z;
                                    uint _7608 = min((_115 + 3200u), 2147483584u) >> 2u;
                                    float4 _7618 = asfloat(uint4(ld_b40, ld_b41, _795, ld_b42));
                                    float _7619 = _7618.x;
                                    float _7620 = _7618.y;
                                    float _7621 = _7618.w;
                                    uint _7624 = min((_115 + 3216u), 2147483584u) >> 2u;
                                    float4 _7634 = asfloat(uint4(ld_b43, ld_b44, _795, ld_b45));
                                    uint _7640 = min((_115 + 3232u), 2147483584u) >> 2u;
                                    float4 _7650 = asfloat(uint4(ld_b46, _795, ld_b47, ld_b48));
                                    float _7651 = _7650.x;
                                    uint _7656 = min((_115 + 3248u), 2147483584u) >> 2u;
                                    float4 _7666 = asfloat(uint4(ld_b49, ld_b50, _795, ld_b51));
                                    float _7667 = _7666.x;
                                    float _7668 = _7666.y;
                                    float _7669 = _7666.w;
                                    uint _7672 = min((_115 + 3264u), 2147483584u) >> 2u;
                                    float4 _7682 = asfloat(uint4(ld_b52, ld_b53, _795, ld_b54));
                                    precise float _7686 = _7634.y - _7620;
                                    precise float _7688 = _7682.w - _7669;
                                    precise float _7690 = _7634.x - _7619;
                                    precise float _7692 = _7634.w - _7621;
                                    precise float _7694 = _7668 * _7207;
                                    float _7700 = clamp(mad(_7080, _7650.w, _7650.z), 0.0f, 1.0f);
                                    uint _7701 = WaveReadLaneFirst(asuint(_7688));
                                    uint _7702 = WaveReadLaneFirst(asuint(_7686));
                                    uint _7703 = WaveReadLaneFirst(asuint(_7692));
                                    uint _7704 = WaveReadLaneFirst(asuint(_7690));
                                    precise float _7705 = _7667 * _7204;
                                    float _7716 = mad(asfloat(_7703), _7700, _7621);
                                    precise float _7717 = _7651 * _7199;
                                    float _7722 = clamp(((_7651 == 0.0f) || (_7199 == 0.0f)) ? 0.0f : _7717, 0.0f, 1.0f);
                                    precise float _7727 = _7716 * _7722;
                                    float _7731 = ((_7716 == 0.0f) || (_7722 == 0.0f)) ? 0.0f : _7727;
                                    float _7732 = mad(mad(_7682.x, _7205, ((_7667 == 0.0f) || (_7204 == 0.0f)) ? 0.0f : _7705), mad(asfloat(_7704), _7700, _7619), mad(mad(_7682.y, _7206, ((_7668 == 0.0f) || (_7207 == 0.0f)) ? 0.0f : _7694), mad(asfloat(_7702), _7700, _7620), mad(asfloat(_7701), _7199, _7669)));
                                    precise float _7733 = _7601.w - _7604;
                                    precise float _7735 = _7731 * _7732;
                                    float _7739 = ((_7731 == 0.0f) || (_7732 == 0.0f)) ? 0.0f : _7735;
                                    uint _7741 = WaveReadLaneFirst(asuint(_7733));
                                    float _7745 = ((asuint(_7739) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _7739);
                                    precise float _7746 = (-0.0f) - _7745;
                                    precise float _7748 = _7030 * _7745;
                                    float _7752 = ((_7030 == 0.0f) || (_7745 == 0.0f)) ? 0.0f : _7748;
                                    float _7757 = mad(asfloat(_7741), clamp(mad(abs(mad(_7746, _7030, _7199)), _7601.y, _7601.x), 0.0f, 1.0f), _7604);
                                    precise float _7758 = _7757 * _7752;
                                    float _7762 = ((_7757 == 0.0f) || (_7752 == 0.0f)) ? 0.0f : _7758;
                                    uint _7763 = asuint(_7762);
                                    _7773 = asuint((((_7583 | _7763) & 2147483647u) == 0u) ? asfloat(_7583 & _7763) : max(asfloat(_7583), _7762));
                                }
                                uint _10547;
                                if ((0.0f < _7203) ? false : true)
                                {
                                    _10547 = _7773;
                                }
                                else
                                {
                                    uint _7778 = min((_115 + 2384u), 2147483584u) >> 2u;
                                    float4 _7791 = asfloat(uint4(ld_b6, ld_b7, ld_b8, ld_b9));
                                    float _7794 = _7791.z;
                                    uint _7798 = min((_115 + 3312u), 2147483584u) >> 2u;
                                    float4 _7808 = asfloat(uint4(ld_b55, ld_b56, _795, ld_b57));
                                    float _7809 = _7808.x;
                                    float _7810 = _7808.y;
                                    float _7811 = _7808.w;
                                    uint _7814 = min((_115 + 3328u), 2147483584u) >> 2u;
                                    float4 _7824 = asfloat(uint4(ld_b58, ld_b59, _795, ld_b60));
                                    uint _7830 = min((_115 + 3344u), 2147483584u) >> 2u;
                                    float4 _7840 = asfloat(uint4(ld_b61, _795, ld_b62, ld_b63));
                                    float _7841 = _7840.x;
                                    uint _7846 = min((_115 + 3360u), 2147483584u) >> 2u;
                                    float4 _7856 = asfloat(uint4(ld_b64, ld_b65, _795, ld_b66));
                                    float _7857 = _7856.x;
                                    float _7858 = _7856.y;
                                    float _7859 = _7856.w;
                                    uint _7862 = min((_115 + 3376u), 2147483584u) >> 2u;
                                    float4 _7872 = asfloat(uint4(ld_b67, ld_b68, _795, ld_b69));
                                    precise float _7876 = _7791.w - _7794;
                                    precise float _7877 = _7824.y - _7810;
                                    precise float _7879 = _7872.w - _7859;
                                    precise float _7881 = _7824.x - _7809;
                                    precise float _7883 = _7824.w - _7811;
                                    precise float _7885 = _7858 * _7207;
                                    float _7891 = clamp(mad(_7080, _7840.w, _7840.z), 0.0f, 1.0f);
                                    uint _7892 = WaveReadLaneFirst(asuint(_7877));
                                    uint _7893 = WaveReadLaneFirst(asuint(_7879));
                                    uint _7894 = WaveReadLaneFirst(asuint(_7883));
                                    uint _7895 = WaveReadLaneFirst(asuint(_7881));
                                    precise float _7896 = _7857 * _7204;
                                    float _7908 = mad(asfloat(_7894), _7891, _7811);
                                    precise float _7909 = _7841 * _7203;
                                    float _7914 = clamp(((_7841 == 0.0f) || (_7203 == 0.0f)) ? 0.0f : _7909, 0.0f, 1.0f);
                                    precise float _7918 = _7908 * _7914;
                                    float _7922 = ((_7908 == 0.0f) || (_7914 == 0.0f)) ? 0.0f : _7918;
                                    float _7923 = mad(mad(_7872.x, _7205, ((_7857 == 0.0f) || (_7204 == 0.0f)) ? 0.0f : _7896), mad(asfloat(_7895), _7891, _7809), mad(mad(_7872.y, _7206, ((_7858 == 0.0f) || (_7207 == 0.0f)) ? 0.0f : _7885), mad(asfloat(_7892), _7891, _7810), mad(asfloat(_7893), _7203, _7859)));
                                    precise float _7924 = _7922 * _7923;
                                    float _7928 = ((_7922 == 0.0f) || (_7923 == 0.0f)) ? 0.0f : _7924;
                                    float _7933 = ((asuint(_7928) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _7928);
                                    precise float _7934 = (-0.0f) - _7933;
                                    precise float _7936 = _7037 * _7933;
                                    float _7940 = ((_7037 == 0.0f) || (_7933 == 0.0f)) ? 0.0f : _7936;
                                    float _7944 = mad(_7876, clamp(mad(abs(mad(_7934, _7037, _7203)), _7791.y, _7791.x), 0.0f, 1.0f), _7794);
                                    precise float _7945 = _7944 * _7940;
                                    float _7949 = ((_7944 == 0.0f) || (_7940 == 0.0f)) ? 0.0f : _7945;
                                    uint _7950 = asuint(_7949);
                                    _10547 = asuint((((_7773 | _7950) & 2147483647u) == 0u) ? asfloat(_7773 & _7950) : max(asfloat(_7773), _7949));
                                }
                                _7960 = _10547;
                            }
                            float _7961 = asfloat(_7960);
                            float _7966 = clamp(((_7960 & 2147483647u) == 0u) ? _7961 : max(_7961, _7961), 0.0f, 1.0f);
                            uint _7969 = min((_115 + 944u), 2147483584u) >> 2u;
                            float3 _7979 = asfloat(uint3(ld_a22, ld_a23, ld_a24));
                            float _7980 = _7979.x;
                            float _7981 = _7979.y;
                            float _7982 = _7979.z;
                            precise float _7983 = _7980 * _7966;
                            bool _7985 = _7966 == 0.0f;
                            precise float _7989 = _7981 * _7966;
                            precise float _7994 = _7982 * _7966;
                            _7999 = asuint(((_7982 == 0.0f) || _7985) ? 0.0f : _7994);
                            _8000 = asuint(((_7981 == 0.0f) || _7985) ? 0.0f : _7989);
                            _8001 = asuint(((_7980 == 0.0f) || _7985) ? 0.0f : _7983);
                        }
                        precise float _8003 = _7063 - asfloat(_7048);
                        precise float _8004 = (-1.44269502162933349609375f) * _8003;
                        float _8006 = (_8003 == 0.0f) ? 0.0f : _8004;
                        float _8007 = asfloat(_8001);
                        precise float _8008 = _8006 * _8007;
                        bool _8009 = _8006 == 0.0f;
                        float _8013 = asfloat(_8000);
                        precise float _8014 = _8006 * _8013;
                        float _8018 = asfloat(_7999);
                        precise float _8019 = _8006 * _8018;
                        float _8023 = exp2((_8009 || (_8007 == 0.0f)) ? 0.0f : _8008);
                        float _8024 = exp2((_8009 || (_8013 == 0.0f)) ? 0.0f : _8014);
                        float _8025 = exp2((_8009 || (_8018 == 0.0f)) ? 0.0f : _8019);
                        float _8026 = asfloat(_7046);
                        precise float _8027 = _8023 * _8026;
                        float _8031 = ((_8023 == 0.0f) || (_8026 == 0.0f)) ? 0.0f : _8027;
                        _7047 = asuint(_8031);
                        float _8032 = asfloat(_7044);
                        precise float _8033 = _8024 * _8032;
                        float _8037 = ((_8024 == 0.0f) || (_8032 == 0.0f)) ? 0.0f : _8033;
                        _7045 = asuint(_8037);
                        float _8039 = asfloat(_7042);
                        precise float _8040 = _8025 * _8039;
                        float _8044 = ((_8025 == 0.0f) || (_8039 == 0.0f)) ? 0.0f : _8040;
                        _7043 = asuint(_8044);
                        if ((0.0f == _8044) || ((0.0f == _8037) || (0.0f == _8031)))
                        {
                            _10464 = false;
                            _10466 = false;
                            break;
                        }
                        _7041 = _7040 + 1u;
                        if (int(_7041) >= int(_6991))
                        {
                            _10464 = true;
                            _10466 = false;
                            break;
                        }
                        else
                        {
                            uint _7039 = _7038 + 1u;
                            if (_7039 < 4096u)
                            {
                                _7038 = _7039;
                                _7040 = _7041;
                                _7042 = _7043;
                                _7044 = _7045;
                                _7046 = _7047;
                                _7048 = _7049;
                                continue;
                            }
                            else
                            {
                                _10464 = _10604;
                                _10466 = true;
                                break;
                            }
                        }
                    }
                    if (_10466)
                    {
                        _10458 = false;
                        _10474 = _795;
                        _10476 = _795;
                        _10478 = _795;
                        _10480 = _795;
                        _10482 = _795;
                        _10484 = _795;
                        _10486 = _795;
                        _10488 = _795;
                        _10490 = _795;
                        _10492 = _795;
                        _10494 = _795;
                        _10496 = _795;
                        _10498 = _795;
                        _10500 = _795;
                        _10502 = _795;
                        _10504 = _795;
                        _10506 = _795;
                        _10508 = _795;
                        _10510 = _795;
                        _10512 = _795;
                        _10514 = _795;
                        _10516 = _795;
                        _10518 = _795;
                        break;
                    }
                    uint _10544;
                    uint _10545;
                    uint _10546;
                    if (_10464)
                    {
                        _10544 = _7043;
                        _10545 = _7045;
                        _10546 = _7047;
                    }
                    else
                    {
                        _10544 = _7043;
                        _10545 = _7045;
                        _10546 = _7047;
                    }
                    _8051 = _10544;
                    _8052 = _10545;
                    _8053 = _10546;
                }
                else
                {
                    _8051 = 1065353216u;
                    _8052 = 1065353216u;
                    _8053 = 1065353216u;
                }
                precise float _8054 = (-0.100000001490116119384765625f) + _4590;
                precise float _8057 = (-0.00999999977648258209228515625f) + asfloat(_8053);
                precise float _8060 = (-0.00999999977648258209228515625f) + asfloat(_8052);
                precise float _8062 = (-0.00999999977648258209228515625f) + asfloat(_8051);
                precise float _8063 = _8054 + (_4601);
                precise float _8064 = 1.01010096073150634765625f * _8057;
                float _8068 = clamp(_8064, 0.0f, 1.0f);
                precise float _8069 = (-0.0f) - _8057;
                precise float _8070 = _8069 * 1.01010096073150634765625f;
                precise float _8073 = (_8070) + 1.0f;
                precise float _8075 = 1.01010096073150634765625f * _8062;
                float _8078 = clamp(_8075, 0.0f, 1.0f);
                precise float _8079 = (-0.0f) - _8062;
                precise float _8080 = _8079 * 1.01010096073150634765625f;
                precise float _8083 = (_8080) + 1.0f;
                precise float _8085 = 1.01010096073150634765625f * _8060;
                float _8088 = clamp(_8085, 0.0f, 1.0f);
                precise float _8089 = (-0.0f) - _8060;
                precise float _8090 = _8089 * 1.01010096073150634765625f;
                precise float _8093 = (_8090) + 1.0f;
                precise float _8095 = 1.111111164093017578125f * _8063;
                float _8099 = clamp(_8095, 0.0f, 1.0f);
                float _8109 = (((_3458 | _3457) & 2147483647u) == 0u) ? asfloat(_3458 & _3457) : max(asfloat(_3458), asfloat(_3457));
                uint _8111 = asuint(_8109);
                float _8117 = (((_8111 | _3456) & 2147483647u) == 0u) ? asfloat(_8111 & _3456) : max(_8109, asfloat(_3456));
                float _8118 = mad(0.5f, clamp(_8083, 0.0f, 1.0f), _8078);
                float _8119 = mad(0.5f, clamp(_8073, 0.0f, 1.0f), _8068);
                float _8120 = mad(0.5f, clamp(_8093, 0.0f, 1.0f), _8088);
                float _8121 = asfloat(_6125);
                precise float _8122 = _8099 * _8121;
                uint _8131 = min((_115 + 2080u), 2147483584u) >> 2u;
                float3 _8141 = asfloat(uint3(ld_a102, ld_a103, ld_a104));
                uint _8148 = min((_115 + 2096u), 2147483584u) >> 2u;
                float3 _8158 = asfloat(uint3(ld_a105, ld_a106, ld_a107));
                float _8162 = _8119 * _6917;
                float _8166 = _8120 * _6923;
                float _8170 = _8118 * _6928;
                float _8174 = asfloat(_6126);
                precise float _8176 = _8099 * _8174;
                float _8180 = asfloat(_6127);
                precise float _8181 = _8099 * _8180;
                float _8186 = abs(_6352.w);
                float _8187 = mad(_8186, mad(_8099, _8121, -1.0f), 1.0f);
                float _8188 = mad(_8186, mad(_8099, _8174, -1.0f), 1.0f);
                precise float _8189 = _6481 * _8068;
                float _8193 = _8189;
                precise float _8194 = _6477 * _8088;
                float _8198 = _8194;
                float _8199 = mad(_8186, mad(_8099, _8180, -1.0f), 1.0f);
                precise float _8200 = _8187 * _8068;
                precise float _8204 = (-0.0f) - _8187;
                precise float _8206 = _8188 * _8088;
                precise float _8210 = (-0.0f) - _8188;
                precise float _8212 = _6491 * _8078;
                float _8216 = _8212;
                precise float _8217 = _8199 * _8078;
                float _8224 = clamp(mad(_8117, _8141.x, _8158.x), 0.0f, 1.0f);
                precise float _8227 = (-0.0f) - _8199;
                float _8231 = clamp(mad(_8117, _8141.z, _8158.z), 0.0f, 1.0f);
                float _8232 = _8224 * _1588;
                float _8238 = asfloat(_6695);
                precise float _8239 = _8231 * _8238;
                float _8244 = mad(0.3183098733425140380859375f, clamp(mad(_8117, _8141.y, _8158.y), 0.0f, 1.0f), _8232);
                float _8245 = _8244 + (_6846);
                float _8246 = _8244 + (_6862);
                float _8247 = _8244 + (_6866);
                float _8248 = _8193 * _8245;
                float _8253 = _8198 * _8246;
                float _8258 = _8216 * _8247;
                float _8263 = asfloat(_6694);
                precise float _8264 = _8231 * _8263;
                float _8268 = asfloat(_6693);
                precise float _8269 = _8231 * _8268;
                _8282 = asuint(mad(_8269, mad(0.75f, mad(_8227, _8078, 1.0f), _8217), mad(_8258, _8181, _8170)));
                _8283 = asuint(mad(_8264, mad(0.75f, mad(_8210, _8088, 1.0f), _8206), mad(_8253, _8176, _8166)));
                _8284 = asuint(mad(_8239, mad(0.75f, mad(_8204, _8068, 1.0f), _8200), mad(_8248, _8122, _8162)));
            }
            else
            {
                _8282 = 0u;
                _8283 = 0u;
                _8284 = 0u;
            }
            uint _8288 = min((_115 + 2176u), 2147483584u) >> 2u;
            float3 _8298 = asfloat(uint3(ld_a108, ld_a109, ld_a110));
            uint _8315 = min((_115 + 2224u), 2147483584u) >> 2u;
            float4 _8328 = asfloat(uint4(ld_a111, ld_a112, ld_a113, ld_a114));
            uint _8336 = min((_115 + 2240u), 2147483584u) >> 2u;
            float4 _8349 = asfloat(uint4(ld_a115, ld_a116, ld_a117, ld_a118));
            float _8352 = _8349.z;
            precise float _8354 = 1.0f / asfloat(uint3(_795, _795, ld_a119)).z;
            uint _8360 = min((_115 + 2256u), 2147483584u) >> 2u;
            float4 _8373 = asfloat(uint4(ld_a120, ld_a121, ld_a122, ld_a123));
            float _8376 = _8373.z;
            float _8377 = _8373.w;
            precise float _8378 = _1699 * _8354;
            precise float _8384 = 1.0f + log2((_6133 || (_8354 == 0.0f)) ? 0.0f : _8378);
            precise float _8385 = _6725.w + _8384;
            float4 _8406 = tex2d_92_2112.SampleLevel(_59, float2(mad(_8328.z, _1698, _8328.x), mad(_8328.w, _1697, _8328.y)), ((asuint(_8385) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _8385));
            uint _8414 = min((_115 + 2192u), 2147483584u) >> 2u;
            float4 _8425 = asfloat(uint4(_795, ld_a124, ld_a125, ld_a126));
            float _8428 = _8425.w;
            precise float _8429 = _4367 * _4367;
            uint _8433 = min((_115 + 2880u), 2147483584u) >> 2u;
            float4 _8444 = asfloat(uint4(_795, ld_a127, ld_a128, ld_a129));
            precise float _8449 = _8349.w - _8352;
            precise float _8453 = 1.0f - mad(_8425.z, _1699, _8425.y);
            float _8457 = log2(clamp(_8453, 0.0f, 1.0f));
            float _8458 = mad(_8449, clamp(mad(sqrt(mad(_4368, _4368, mad(_4366, _4366, _8429))), _8349.x, _8349.y), 0.0f, 1.0f), _8352);
            precise float _8459 = _8428 * _8457;
            float _8464 = exp2(((_8428 == 0.0f) || (_8457 == 0.0f)) ? 0.0f : _8459);
            float _8465 = mad(_8298.x, _8406.x, _8444.y);
            float _8466 = mad(_8298.y, _8406.y, _8444.z);
            float _8467 = mad(_8298.z, _8406.z, _8444.w);
            precise float _8468 = _8464 * _8465;
            bool _8469 = _8464 == 0.0f;
            float _8472 = _8468;
            precise float _8473 = _8464 * _8466;
            float _8476 = (_8469 || (_8466 == 0.0f)) ? 0.0f : _8473;
            precise float _8477 = _8464 * _8467;
            float _8480 = _8477;
            precise float _8481 = _8472 * _8458;
            bool _8483 = _8458 == 0.0f;
            float _8485 = _8481;
            precise float _8486 = _8476 * _8458;
            float _8489 = ((_8476 == 0.0f) || _8483) ? 0.0f : _8486;
            precise float _8490 = _8480 * _8458;
            float _8493 = _8490;
            uint _8514;
            if (_8376 == (-1.0f))
            {
                _8514 = 1065353216u;
            }
            else
            {
                precise float _8494 = _1697 - _8373.y;
                precise float _8495 = _1698 - _8373.x;
                precise float _8496 = 1.0f - _8377;
                precise float _8497 = _8494 * _8494;
                precise float _8500 = 1.0f / _8496;
                precise float _8501 = (-0.0f) - _8377;
                float _8502 = mad(_8376, sqrt(mad(_8495, _8495, _8497)), _8501);
                precise float _8503 = _8502 * _8500;
                float _8508 = clamp(((_8502 == 0.0f) || (_8500 == 0.0f)) ? 0.0f : _8503, 0.0f, 1.0f);
                precise float _8509 = (-2.0f) * _8508;
                precise float _8510 = _8509 + 3.0f;
                precise float _8511 = _8508 * _8508;
                _8514 = asuint(mad(_8511, _8510, 9.9999997473787516355514526367188e-05f));
            }
            precise float _8515 = (-0.25f) + _4606;
            float _8517 = asfloat(_8514);
            precise float _8518 = _8489 * _8517;
            bool _8520 = _8517 == 0.0f;
            float _8522 = ((_8489 == 0.0f) || _8520) ? 0.0f : _8518;
            precise float _8524 = _8485 * _8517;
            float _8527 = _8524;
            precise float _8528 = _8493 * _8517;
            float _8531 = _8528;
            float _8532 = _2179 * _6470;
            float _8535 = _8532;
            precise float _8536 = 1.33333337306976318359375f * _8515;
            float _8540 = clamp(_8536, 0.0f, 1.0f);
            float _8541 = asfloat(_4585 ? _4067 : 1065353216u);
            float _8542 = mad(_8541, _8522, ((_6861 == 0.0f) || (_6852 == 0.0f)) ? 0.0f : _6880);
            _1663 = asuint(_8542);
            precise float _8543 = _8522 * _6616;
            float _8547 = _2175 * _6472;
            float _8550 = _8547;
            float _8551 = _2155 * _6469;
            float _8554 = _8551;
            precise float _8557 = _8527 * _6616;
            precise float _8561 = _8531 * _6616;
            float _8566 = _8535 * _8540;
            float _8570 = _8566;
            float _8572 = asfloat(_8283);
            float _8573 = asfloat(_3457);
            float _8574 = _8572 * _8573;
            float _8579 = _6627 + (_6934);
            uint _8580 = 1224u + _267;
            float _8588 = asfloat(ld_a130);
            float _8590 = _6632 + (_6939);
            float _8591 = _6637 + (_6943);
            float _8592 = asfloat(_8284);
            float _8593 = asfloat(_3458);
            float _8594 = _8592 * _8593;
            float _8600 = _8550 * _8540;
            float _8603 = _8600;
            float _8605 = asfloat(_8282);
            float _8606 = asfloat(_3456);
            float _8607 = _8605 * _8606;
            float _8613 = _8554 * _8540;
            float _8616 = _8613;
            precise float _8618 = _8593 + _2125;
            precise float _8619 = _8573 + _2130;
            precise float _8620 = _8606 + _2135;
            precise float _8627 = _8618 + _6696;
            uint _8628 = asuint(_8627);
            precise float _8629 = _8619 + _6697;
            uint _8630 = asuint(_8629);
            float _8631 = min(_8570, 0.0f);
            bool _8639 = (asuint(_8588) & 2147483647u) > 2139095040u;
            float _8641 = (((asuint(_8570) & 2147483647u) > 2139095040u) || _8639) ? min(_8631, _8588) : max(_8631, min(max(_8570, 0.0f), _8588));
            float _8642 = min(_8603, 0.0f);
            float _8650 = (((asuint(_8603) & 2147483647u) > 2139095040u) || _8639) ? min(_8642, _8588) : max(_8642, min(max(_8603, 0.0f), _8588));
            float _8651 = min(_8616, 0.0f);
            float _8659 = (((asuint(_8616) & 2147483647u) > 2139095040u) || _8639) ? min(_8651, _8588) : max(_8651, min(max(_8616, 0.0f), _8588));
            float _8662 = _8641 * _6616;
            precise float _8666 = _1687 + _1666;
            _1614 = asuint(_8666);
            float _8667 = _8650 * _6616;
            float _8672 = _8659 * _6616;
            precise float _8676 = _8620 + _6698;
            uint _8677 = asuint(_8676);
            float _8678 = asfloat(_1201);
            float _8681 = mad(_8667, _8541, mad(mad(mad(_8541, _8527, _6875), _6616, _8579), _6696, mad(mad(_8557, _8541, _6638), _2125, _8594)));
            float _8682 = mad(_8662, _8541, mad(mad(_8542, _6616, _8590), _6697, mad(mad(_8543, _8541, _6643), _2130, _8574)));
            float _8683 = mad(_8672, _8541, mad(mad(mad(_8541, _8531, _6929), _6616, _8591), _6698, mad(mad(_8561, _8541, _6647), _2135, _8607)));
            float _8690 = (((_8628 | _8630) & 2147483647u) == 0u) ? asfloat(_8628 & _8630) : max(_8627, _8629);
            uint _8692 = asuint(_8690);
            float _8698 = (((_8692 | _8677) & 2147483647u) == 0u) ? asfloat(_8692 & _8677) : max(_8690, _8676);
            uint _8699 = asuint(_8698);
            float _8700 = asfloat(_4362);
            float _8709 = (((897988541u | _4362) & 2147483647u) == 0u) ? asfloat(897988541u & _4362) : max(9.9999999747524270787835121154785e-07f, _8700);
            float _8710 = asfloat(_4361);
            float _8717 = (((897988541u | _4361) & 2147483647u) == 0u) ? asfloat(897988541u & _4361) : max(9.9999999747524270787835121154785e-07f, _8710);
            float _8718 = asfloat(_4363);
            float _8725 = (((897988541u | _4363) & 2147483647u) == 0u) ? asfloat(897988541u & _4363) : max(9.9999999747524270787835121154785e-07f, _8718);
            if ((_8678 < _8666) ? (!(_1666 < _8678)) : true)
            {
                _1632 = _1631;
                _1634 = _1633;
                _1636 = _1635;
                _1646 = _1645;
                _1650 = _1649;
                _1652 = _1651;
                _1654 = _1653;
            }
            else
            {
                precise float _8728 = _8678 - _1666;
                float _8729 = rcp(_8709);
                precise float _8730 = (-1.44269502162933349609375f) * _8728;
                float _8732 = _8730;
                float _8733 = rcp(_8717);
                precise float _8734 = _8732 * _8700;
                precise float _8739 = _8732 * _8710;
                precise float _8743 = _8732 * _8718;
                float _8747 = rcp(_8725);
                float _8748 = exp2(_8734);
                float _8749 = exp2(_8739);
                float _8750 = exp2(_8743);
                precise float _8751 = 1.0f - _8748;
                precise float _8752 = 1.0f - _8749;
                float _8753 = _8751 * _8681;
                float _8757 = _8753;
                float _8758 = asfloat(_1637);
                precise float _8759 = _8748 * _8758;
                precise float _8765 = 1.0f - _8750;
                float _8766 = _8752 * _8682;
                float _8770 = _8766;
                float _8771 = _8757 * _8729;
                float _8776 = _8765 * _8683;
                float _8780 = _8776;
                float _8781 = _8770 * _8733;
                float _8786 = asfloat(_1642);
                precise float _8787 = _8750 * _8786;
                float _8796 = _8780 * _8747;
                float _8801 = asfloat(_1640);
                precise float _8802 = _8749 * _8801;
                _1632 = 1u;
                _1634 = asuint(mad(_8796, _8786, asfloat(_1611)));
                _1636 = asuint(mad(_8781, _8801, asfloat(_1609)));
                _1646 = asuint(mad(_8771, _8758, asfloat(_1607)));
                _1650 = asuint(_8787);
                _1652 = asuint(_8759);
                _1654 = asuint(_8802);
            }
            precise float _8814 = (-1.44269502162933349609375f) * _1687;
            float _8816 = (_1687 == 0.0f) ? 0.0f : _8814;
            float _8817 = asfloat(_3453);
            float _8818 = rcp(_8817);
            bool _8819 = 0.0f < _8817;
            float _8820 = asfloat(_1629);
            precise float _8821 = _1666 - _8820;
            precise float _8823 = 1.0f + asfloat(_1664);
            _1665 = asuint(_8823);
            precise float _8824 = _8816 * _8700;
            bool _8825 = _8816 == 0.0f;
            precise float _8829 = _8816 * _8718;
            precise float _8833 = _8816 * _8710;
            float _8837 = rcp(_8709);
            float _8838 = asfloat(_3455);
            float _8839 = _8838 * _8818;
            float _8845 = asfloat(_3452);
            float _8846 = _8845 * _8818;
            float _8851 = exp2((_8825 || (_8700 == 0.0f)) ? 0.0f : _8824);
            float _8852 = exp2((_8825 || (_8710 == 0.0f)) ? 0.0f : _8833);
            float _8853 = exp2((_8825 || (_8718 == 0.0f)) ? 0.0f : _8829);
            precise float _8854 = 1.0f - _8851;
            float _8855 = rcp(_8725);
            float _8856 = _8854 * _8681;
            float _8860 = _8856;
            precise float _8861 = 1.0f - _8852;
            float _8862 = asfloat(_3454);
            float _8863 = _8862 * _8818;
            precise float _8868 = 1.0f - _8853;
            float _8869 = rcp(_8717);
            float _8870 = _8861 * _8682;
            float _8874 = _8870;
            float _8875 = _8860 * _8837;
            float _8879 = _8875;
            uint _8880 = asuint(_8879);
            float _8881 = _8868 * _8683;
            float _8885 = _8881;
            precise float _8886 = 1.0f / _1218;
            float _8887 = asfloat(_1637);
            float _8889 = mad(_8879, _8887, asfloat(_1607));
            _1608 = asuint(_8889);
            precise float _8890 = _8851 * _8887;
            float _8894 = ((_8851 == 0.0f) || (_8887 == 0.0f)) ? 0.0f : _8890;
            _1639 = asuint(_8894);
            float _8895 = _8885 * _8855;
            float _8899 = _8895;
            uint _8900 = asuint(_8899);
            float _8901 = _8874 * _8869;
            float _8905 = _8901;
            uint _8906 = asuint(_8905);
            float _8909 = asfloat(_1642);
            float _8911 = mad(_8899, _8909, asfloat(_1611));
            _1612 = asuint(_8911);
            float _8918 = (((_8880 | _8906) & 2147483647u) == 0u) ? asfloat(_8880 & _8906) : max(_8879, _8905);
            uint _8920 = asuint(_8918);
            float _8926 = (((_8920 | _8900) & 2147483647u) == 0u) ? asfloat(_8920 & _8900) : max(_8918, _8899);
            uint _8927 = asuint(_8926);
            float _8928 = asfloat(_1640);
            float _8930 = mad(_8905, _8928, asfloat(_1609));
            _1610 = asuint(_8930);
            precise float _8931 = _8894 * _8894;
            precise float _8932 = _8853 * _8909;
            float _8936 = ((_8853 == 0.0f) || (_8909 == 0.0f)) ? 0.0f : _8932;
            _1643 = asuint(_8936);
            float _8946 = (((730643660u | _8927) & 2147483647u) == 0u) ? asfloat(730643660u & _8927) : max(9.9999999600419720025001879548654e-13f, _8926);
            precise float _8947 = _8666 * _8886;
            bool _8948 = _8666 == 0.0f;
            float _8952 = clamp((_8948 || (_8886 == 0.0f)) ? 0.0f : _8947, 0.0f, 1.0f);
            precise float _8953 = _8931 * _8931;
            precise float _8954 = _8852 * _8928;
            float _8958 = ((_8852 == 0.0f) || (_8928 == 0.0f)) ? 0.0f : _8954;
            _1641 = asuint(_8958);
            _1620 = asuint(mad(_8946, _1666, asfloat(_1619)));
            float _8962 = _8946 + asfloat(_1617);
            _1618 = asuint(_8962);
            _1626 = asuint(mad(asfloat(_8819 ? asuint(_8839) : 0u), _8946, asfloat(_1625)));
            _1624 = asuint(mad(asfloat(_8819 ? asuint(_8863) : 0u), _8946, asfloat(_1623)));
            _1622 = asuint(mad(asfloat(_8819 ? asuint(_8846) : 0u), _8946, asfloat(_1621)));
            _1630 = asuint(mad(_8953, _8821, _8820));
            float _8974 = _8946 + asfloat(_1627);
            _1628 = asuint(_8974);
            uint _9216;
            if (1.0f > _8952)
            {
                precise float _8976 = _1304 + (-1.0f);
                uint _8980 = min((_115 + 2464u), 2147483584u) >> 2u;
                float4 _8993 = asfloat(uint4(ld_a131, ld_a132, ld_a133, ld_a134));
                float _8994 = _8993.x;
                float _8995 = _8993.y;
                float _8997 = _8993.w;
                uint _9001 = min((_115 + 2480u), 2147483584u) >> 2u;
                float4 _9014 = asfloat(uint4(ld_a135, ld_a136, ld_a137, ld_a138));
                float _9021 = _9014.w;
                float3 _9030 = asfloat(uint3(_795, _795, ld_a139));
                float _9031 = _9030.z;
                float _9040 = float(asuint(_9014.y));
                float _9041 = float(asuint(_9014.x));
                float _9042 = float(asuint(_9014.z));
                float _9043 = log2(mad(_8993.z, _8666, 1.0f));
                precise float _9044 = (-1.0f) + _9040;
                precise float _9046 = _9040 * _495;
                precise float _9050 = (-1.0f) + _9041;
                precise float _9052 = _9041 * _512;
                precise float _9056 = (-1.0f) + _9042;
                float _9058 = floor(((_9040 == 0.0f) || _1129) ? 0.0f : _9046);
                float _9060 = floor(((_9041 == 0.0f) || _1124) ? 0.0f : _9052);
                precise float _9062 = _8997 * _9043;
                float _9066 = ((_8997 == 0.0f) || (_9043 == 0.0f)) ? 0.0f : _9062;
                uint _9068 = asuint(_9044) | asuint(_9058);
                precise float _9073 = _1303 + (-1.0f);
                uint _9075 = asuint(_9050) | asuint(_9060);
                precise float _9080 = _9042 * _9066;
                float _9105 = floor(((_9042 == 0.0f) || (_9066 == 0.0f)) ? 0.0f : _9080);
                float _9107 = asfloat(_1655);
                precise float _9108 = 1.0f - _9107;
                uint _9112 = asuint(_9056) | asuint(_9105);
                float _9123 = (((_1639 | _1641) & 2147483647u) == 0u) ? asfloat(_1639 & _1641) : max(_8894, _8958);
                uint _9125 = asuint(_9123);
                uint _9132 = uint(int(((_9112 & 2147483647u) == 0u) ? asfloat(_9112) : min(_9056, _9105)));
                precise float _9133 = 1.0f - ((((_9125 | _1643) & 2147483647u) == 0u) ? asfloat(_9125 & _1643) : max(_9123, _8936));
                float _9150 = float(int(_9132));
                precise float _9151 = _8994 * _8666;
                precise float _9155 = _9031 * _9150;
                float _9159 = ((_9031 == 0.0f) || (_9150 == 0.0f)) ? 0.0f : _9155;
                precise float _9161 = _9021 * _9159;
                precise float _9167 = (-1.0f) + exp2(((_8994 == 0.0f) || _8948) ? 0.0f : _9151);
                precise float _9168 = _8995 * _9167;
                precise float _9174 = (-1.0f) + exp2(((_9021 == 0.0f) || (_9159 == 0.0f)) ? 0.0f : _9161);
                float _9175 = mad(clamp(((_8995 == 0.0f) || (_9167 == 0.0f)) ? 0.0f : _9168, 0.0f, 1.0f), mad(mad(_8952, _9073, 1.0f), _1302, -0.100000001490116119384765625f), 0.100000001490116119384765625f);
                precise float _9177 = (-0.0f) - asfloat(ld_a140);
                float _9178 = mad(_9174, _9177, _8666);
                precise float _9184 = (-0.0f) - clamp(_9108, 0.0f, 1.0f);
                float _9186 = clamp(mad(_9184, _8952, tex3d_92_1120.SampleLevel(_54, float3(_512, _495, _9066), 0.0f).x), 0.0f, 1.0f);
                float _9187 = mad(0.100000001490116119384765625f, _9133, 1.0f);
                float _9188 = mad(_8976, _9186, 1.0f);
                precise float _9189 = _9107 - _9186;
                precise float _9196 = tex3d_92_1696.Load(int4(uint3(uint(int(((_9075 & 2147483647u) == 0u) ? asfloat(_9075) : min(_9050, _9060))), uint(int(((_9068 & 2147483647u) == 0u) ? asfloat(_9068) : min(_9044, _9058))), _9132), 0u)).x - (((asuint(_9178) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _9178));
                precise float _9197 = _9188 * _9175;
                float _9201 = ((_9188 == 0.0f) || (_9175 == 0.0f)) ? 0.0f : _9197;
                precise float _9203 = _9187 * _9196;
                float _9207 = ((_9187 == 0.0f) || (_9196 == 0.0f)) ? 0.0f : _9203;
                uint _9210 = asuint(_9201) | asuint(_9207);
                _1656 = asuint(((asuint(_9189) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _9189));
                _9216 = asuint(((_9210 & 2147483647u) == 0u) ? asfloat(_9210) : min(_9201, _9207));
            }
            else
            {
                _1656 = _1655;
                _9216 = _1688;
            }
            _1659 = asuint((((1036831949u | _9216) & 2147483647u) == 0u) ? asfloat(1036831949u & _9216) : max(0.100000001490116119384765625f, asfloat(_9216)));
            if (_583)
            {
                precise float _9225 = 68.0f * _746;
                float _9228 = (_746 == 0.0f) ? 0.0f : _9225;
                uint _9229 = 576u + _737;
                precise float _9238 = 1.0f / asfloat(ld_a141);
                float _9239 = asfloat(_1644);
                precise float _9240 = _9239 * _9238;
                bool _9242 = _9238 == 0.0f;
                precise float _9246 = _8666 * _9238;
                float _9252 = log2(mad(clamp(((_9239 == 0.0f) || _9242) ? 0.0f : _9240, 0.0f, 1.0f), _755, 1.0f));
                float _9253 = log2(mad(clamp((_8948 || _9242) ? 0.0f : _9246, 0.0f, 1.0f), _755, 1.0f));
                precise float _9254 = _9228 * _9252;
                bool _9255 = _9228 == 0.0f;
                precise float _9259 = _9228 * _9253;
                uint _9263 = uint(int((_9255 || (_9252 == 0.0f)) ? 0.0f : _9254));
                uint _9264 = uint(int((_9255 || (_9253 == 0.0f)) ? 0.0f : _9259));
                if (int(_9263) < int(_9264))
                {
                    bool _10468;
                    uint _9266 = 0u;
                    uint _9268 = _9263;
                    uint _9269;
                    bool _9300;
                    for (;;)
                    {
                        rwtex3d_91_384[uint3(_412, _413, _9268)] = float4(_8889, _8930, _8911, 0.0f);
                        rwtex3d_91_352[uint3(_412, _413, _9268)] = float4(_8894, _8958, _8936, 1.0f);
                        _9269 = 1u + _9268;
                        _9300 = _9269 == _9264;
                        if (_9300)
                        {
                            _10468 = false;
                            break;
                        }
                        else
                        {
                            uint _9267 = _9266 + 1u;
                            if (_9267 < 4096u)
                            {
                                _9266 = _9267;
                                _9268 = _9269;
                                continue;
                            }
                            else
                            {
                                _10468 = true;
                                break;
                            }
                        }
                    }
                    if (_10468)
                    {
                        _10458 = false;
                        _10474 = _1608;
                        _10476 = _1610;
                        _10478 = _1612;
                        _10480 = _1614;
                        _10482 = _795;
                        _10484 = _1618;
                        _10486 = _1620;
                        _10488 = _1622;
                        _10490 = _1624;
                        _10492 = _1626;
                        _10494 = _1628;
                        _10496 = _1630;
                        _10498 = _1632;
                        _10500 = _1634;
                        _10502 = _1636;
                        _10504 = _1639;
                        _10506 = _1641;
                        _10508 = _1643;
                        _10510 = _1646;
                        _10512 = _1650;
                        _10514 = _1652;
                        _10516 = _1654;
                        _10518 = _1665;
                        break;
                    }
                }
            }
            _1606 = _1605 + 1u;
            float _9315 = asfloat(_1648);
            _1616 = (_8666 > _1167) ? _1615 : asuint((((_1615 | _8699) & 2147483647u) == 0u) ? asfloat(_1615 & _8699) : max(asfloat(_1615), _8698));
            if ((int(_1606) > int(9999u)) ? false : (((0.0f < _9315) || (0.0f > _9315)) ? false : ((_8666 > _1101) ? false : ((_1217 >= _8936) ? ((_1217 >= _8958) ? (!(_1217 >= _8894)) : true) : true))))
            {
                uint _1604 = _1603 + 1u;
                if (_1604 < 4096u)
                {
                    _1603 = _1604;
                    _1605 = _1606;
                    _1607 = _1608;
                    _1609 = _1610;
                    _1611 = _1612;
                    _1613 = _1614;
                    _1615 = _1616;
                    _1617 = _1618;
                    _1619 = _1620;
                    _1621 = _1622;
                    _1623 = _1624;
                    _1625 = _1626;
                    _1627 = _1628;
                    _1629 = _1630;
                    _1631 = _1632;
                    _1633 = _1634;
                    _1635 = _1636;
                    _1637 = _1639;
                    _1640 = _1641;
                    _1642 = _1643;
                    _1644 = _1614;
                    _1645 = _1646;
                    _1647 = _1648;
                    _1649 = _1650;
                    _1651 = _1652;
                    _1653 = _1654;
                    _1655 = _1656;
                    _1657 = _1659;
                    _1660 = _1661;
                    _1662 = _1663;
                    _1664 = _1665;
                    continue;
                }
                else
                {
                    _10458 = false;
                    _10474 = _1608;
                    _10476 = _1610;
                    _10478 = _1612;
                    _10480 = _1614;
                    _10482 = _1616;
                    _10484 = _1618;
                    _10486 = _1620;
                    _10488 = _1622;
                    _10490 = _1624;
                    _10492 = _1626;
                    _10494 = _1628;
                    _10496 = _1630;
                    _10498 = _1632;
                    _10500 = _1634;
                    _10502 = _1636;
                    _10504 = _1639;
                    _10506 = _1641;
                    _10508 = _1643;
                    _10510 = _1646;
                    _10512 = _1650;
                    _10514 = _1652;
                    _10516 = _1654;
                    _10518 = _1665;
                    break;
                }
            }
            else
            {
                _10458 = true;
                _10474 = _1608;
                _10476 = _1610;
                _10478 = _1612;
                _10480 = _1614;
                _10482 = _1616;
                _10484 = _1618;
                _10486 = _1620;
                _10488 = _1622;
                _10490 = _1624;
                _10492 = _1626;
                _10494 = _1628;
                _10496 = _1630;
                _10498 = _1632;
                _10500 = _1634;
                _10502 = _1636;
                _10504 = _1639;
                _10506 = _1641;
                _10508 = _1643;
                _10510 = _1646;
                _10512 = _1650;
                _10514 = _1652;
                _10516 = _1654;
                _10518 = _1665;
                break;
            }
        }
        uint _10519;
        uint _10520;
        uint _10521;
        uint _10522;
        uint _10523;
        uint _10524;
        uint _10525;
        uint _10526;
        uint _10527;
        uint _10528;
        uint _10529;
        uint _10530;
        uint _10531;
        uint _10532;
        uint _10533;
        uint _10534;
        uint _10535;
        uint _10536;
        uint _10537;
        uint _10538;
        uint _10539;
        uint _10540;
        uint _10541;
        uint _10542;
        uint _10543;
        bool _10603;
        if (_10458)
        {
            _10519 = _10474;
            _10520 = _10476;
            _10521 = _10478;
            _10522 = _10482;
            _10523 = _10484;
            _10524 = _10486;
            _10525 = _10488;
            _10526 = _10490;
            _10527 = _10492;
            _10528 = _10494;
            _10529 = _10496;
            _10530 = _10498;
            _10531 = _10500;
            _10532 = _10502;
            _10533 = _10504;
            _10534 = _10506;
            _10535 = _10508;
            _10536 = _10510;
            _10537 = _1648;
            _10538 = _10512;
            _10539 = _10514;
            _10540 = _10516;
            _10541 = _10480;
            _10542 = _10518;
            _10543 = _10480;
            _10603 = true;
        }
        else
        {
            _10519 = _795;
            _10520 = _795;
            _10521 = _795;
            _10522 = _795;
            _10523 = _795;
            _10524 = _795;
            _10525 = _795;
            _10526 = _795;
            _10527 = _795;
            _10528 = _795;
            _10529 = _795;
            _10530 = _795;
            _10531 = _795;
            _10532 = _795;
            _10533 = _795;
            _10534 = _795;
            _10535 = _795;
            _10536 = _795;
            _10537 = _795;
            _10538 = _795;
            _10539 = _795;
            _10540 = _795;
            _10541 = _795;
            _10542 = _795;
            _10543 = _795;
            _10603 = false;
        }
        _9329 = _10519;
        _9330 = _10520;
        _9331 = _10521;
        _9332 = _10522;
        _9333 = _10523;
        _9334 = _10524;
        _9335 = _10525;
        _9336 = _10526;
        _9337 = _10527;
        _9338 = _10528;
        _9339 = _10529;
        _9340 = _10530;
        _9341 = _10531;
        _9342 = _10532;
        _9343 = _10533;
        _9344 = _10534;
        _9345 = _10535;
        _9346 = _10536;
        _9347 = _10537;
        _9348 = _10538;
        _9349 = _10539;
        _9350 = _10540;
        _9351 = _10541;
        _9352 = _10542;
        _9353 = _10543;
        _10456 = _10603;
    }
    if (_10456)
    {
        bool _10470;
        if (_583)
        {
            uint _9354 = 576u + _737;
            precise float _9362 = 1.0f / asfloat(heap_bab(_726).Load(min(((_9354 < _737) ? 576u : _9354), 2147483584u)));
            float _9363 = asfloat(_9353);
            precise float _9364 = _9363 * _9362;
            bool _9366 = _9362 == 0.0f;
            precise float _9371 = 68.0f * _746;
            float _9373 = (_746 == 0.0f) ? 0.0f : _9371;
            float _9374 = log2(mad(clamp(((_9363 == 0.0f) || _9366) ? 0.0f : _9364, 0.0f, 1.0f), _755, 1.0f));
            precise float _9375 = _9373 * _9374;
            bool _9376 = _9373 == 0.0f;
            uint _9380 = uint(int((_9376 || (_9374 == 0.0f)) ? 0.0f : _9375));
            bool _10606;
            if (int(68u) > int(_9380))
            {
                precise float _9382 = _1101 * _9362;
                float _9388 = log2(mad(clamp(_9382, 0.0f, 1.0f), _755, 1.0f));
                precise float _9389 = _9373 * _9388;
                uint _9393 = uint(int(_9389));
                bool _10472;
                uint _9394 = 0u;
                uint _9396 = _9380;
                uint _9397;
                bool _9435;
                for (;;)
                {
                    heap_rwtex3d(min(_44.Load(min((((_91 + 384u) >> 5u) << 2u), 2147483584u)), NULL_SLOT))[uint3(_412, _413, _9396)] = float4(asfloat(_9329), asfloat(_9330), asfloat(_9331), 0.0f);
                    heap_rwtex3d(min(_44.Load(min((((_91 + 352u) >> 5u) << 2u), 2147483584u)), NULL_SLOT))[uint3(_412, _413, _9396)] = float4(asfloat(_9343), asfloat(_9344), asfloat(_9345), asfloat((int(_9396) > int(_9393)) ? 0u : 1065353216u));
                    _9397 = 1u + _9396;
                    _9435 = 68u == _9397;
                    if (_9435)
                    {
                        _10472 = true;
                        break;
                    }
                    else
                    {
                        uint _9395 = _9394 + 1u;
                        if (_9395 < 4096u)
                        {
                            _9394 = _9395;
                            _9396 = _9397;
                            continue;
                        }
                        else
                        {
                            _10472 = false;
                            break;
                        }
                    }
                }
                bool _10605;
                if (_10472)
                {
                    _10605 = true;
                }
                else
                {
                    _10605 = false;
                }
                _10606 = _10605;
            }
            else
            {
                _10606 = true;
            }
            _10470 = _10606;
        }
        else
        {
            _10470 = true;
        }
        if (_10470)
        {
            precise float _9437 = 1.0f - _1217;
            precise float _9439 = asfloat(_9344) - _1217;
            precise float _9441 = asfloat(_9345) - _1217;
            precise float _9443 = asfloat(_9350) - _1217;
            precise float _9445 = asfloat(_9348) - _1217;
            float _9446 = rcp(_9437);
            uint _9448 = WaveReadLaneFirst(asuint(_9446));
            uint _9449 = 56u + _196;
            uint _9460 = (_9448 >> 23u) & 255u;
            bool _9465 = _9460 == 255u;
            bool _9466 = (_9448 & 8388607u) == 0u;
            uint _9474 = _9465 ? 9u : ((_9460 == 0u) ? (_9466 ? 6u : 7u) : 8u);
            precise float _9489 = asfloat(_9343) - _1217;
            precise float _9491 = asfloat(_9349) - _1217;
            float _9494 = asfloat((((516u >> (((!_9466) && _9465) ? uint((_9448 & 4194304u) != 0u) : (((_9448 >> 31u) != 0u) ? (11u - _9474) : _9474))) & 1u) != 0u) ? (_9448 & 2147483647u) : _9448);
            float _9495 = _9494 * _9439;
            float _9500 = clamp(_9495, 0.0f, 1.0f);
            float _9502 = _9494 * _9489;
            float _9506 = clamp(_9502, 0.0f, 1.0f);
            float _9508 = _9494 * _9441;
            float _9512 = clamp(_9508, 0.0f, 1.0f);
            float _9514 = _9494 * _9491;
            float _9520 = _9494 * _9443;
            float _9526 = _9494 * _9445;
            float _9532 = asfloat(_9351);
            uint _9712;
            uint _9713;
            uint _9714;
            uint _9715;
            uint _9716;
            uint _9717;
            uint _9718;
            uint _9719;
            uint _9720;
            if ((asfloat(heap_bab(_183).Load(min(((_9449 < _196) ? 56u : _9449), 2147483584u))) < _9532) ? (!(0.0f < asfloat(_9347))) : true)
            {
                _9712 = asuint(_9512);
                _9713 = _9329;
                _9714 = _9330;
                _9715 = _9331;
                _9716 = _9333;
                _9717 = _9334;
                _9718 = _9339;
                _9719 = asuint(_9506);
                _9720 = asuint(_9500);
            }
            else
            {
                uint _9538 = 1772u + _267;
                uint _9547 = 1776u + _267;
                uint _9556 = 1760u + _267;
                uint _9565 = 1764u + _267;
                float4 _9590 = heap_tex2d(min(_44.Load(min((((_92 + 608u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).SampleLevel(_54, float2(mad(asfloat(heap_bab(_256).Load(min(((_9556 < _267) ? 1760u : _9556), 2147483584u))), mad(_9532, _584, _811), asfloat(heap_bab(_256).Load(min(((_9538 < _267) ? 1772u : _9538), 2147483584u)))), mad(asfloat(heap_bab(_256).Load(min(((_9565 < _267) ? 1764u : _9565), 2147483584u))), mad(_9532, _585, _820), asfloat(heap_bab(_256).Load(min(((_9547 < _267) ? 1776u : _9547), 2147483584u))))), 0.0f);
                float _9592 = _9590.x;
                float _9593 = _9590.y;
                float _9594 = _9590.z;
                uint _9597 = min((_115 + 2576u), 2147483584u) >> 2u;
                float2 _9604 = asfloat(uint2(heap_bab(_116).Load((_9597) << 2u), heap_bab(_116).Load((_9597 + 1u) << 2u)));
                uint _9615 = _44.Load(min((((_92 + 192u) >> 5u) << 2u), 2147483584u));
                bool _9617 = (_9615 >> 31u) != 0u;
                uint _9631 = _9617 ? (_9615 << 4u) : _45.Load(min((min(_9615, 2097151u) << 2u), 2147483584u));
                uint _9632 = 8u + _9631;
                float _9639 = asfloat(heap_bab(min((_9617 ? HEAP_VIEW_SLOT : _9615), NULL_SLOT)).Load(min(((_9632 < _9631) ? 8u : _9632), 2147483584u)));
                float _9641 = clamp(mad(_9532, _9604.x, _9604.y), 0.0f, 1.0f);
                uint _9642 = asuint(_9641);
                float _9650 = (((1028443341u | _9642) & 2147483647u) == 0u) ? asfloat(1028443341u & _9642) : max(0.0500000007450580596923828125f, _9641);
                precise float _9651 = _9639 * _9593;
                float _9655 = _9651;
                uint _9656 = asuint(_9655);
                precise float _9657 = _9639 * _9594;
                float _9660 = _9657;
                uint _9661 = asuint(_9660);
                precise float _9662 = _9639 * _9592;
                float _9665 = _9662;
                uint _9666 = asuint(_9665);
                float _9667 = _9655 * _9500;
                float _9672 = _9660 * _9512;
                float _9677 = _9665 * _9506;
                float _9688 = (((_9666 | _9656) & 2147483647u) == 0u) ? asfloat(_9666 & _9656) : max(_9665, _9655);
                uint _9690 = asuint(_9688);
                float _9696 = (((_9690 | _9661) & 2147483647u) == 0u) ? asfloat(_9690 & _9661) : max(_9688, _9660);
                float _9710 = _9696 + asfloat(_9333);
                _9712 = 0u;
                _9713 = asuint(mad(_9677, _9650, asfloat(_9329)));
                _9714 = asuint(mad(_9667, _9650, asfloat(_9330)));
                _9715 = asuint(mad(_9672, _9650, asfloat(_9331)));
                _9716 = asuint(_9710);
                _9717 = asuint(mad(_9696, _9532, asfloat(_9334)));
                _9718 = _9351;
                _9719 = 0u;
                _9720 = 0u;
            }
            precise float _9723 = _810 + _810;
            bool _9724 = (0u != _9340) || (0u == _1202);
            float _9729 = asfloat(_9718);
            uint _9731 = _9718 | _397;
            uint _9783;
            uint _9784;
            uint _9785;
            if (_9723 > _396)
            {
                uint _9744 = min((_115 + 2576u), 2147483584u) >> 2u;
                float2 _9751 = asfloat(uint2(heap_bab(_116).Load((_9744) << 2u), heap_bab(_116).Load((_9744 + 1u) << 2u)));
                float _9755 = clamp(mad(_396, _9751.x, _9751.y), 0.0f, 1.0f);
                uint _9756 = asuint(_9755);
                float _9763 = (((1028443341u | _9756) & 2147483647u) == 0u) ? asfloat(1028443341u & _9756) : max(0.0500000007450580596923828125f, _9755);
                float _9764 = asfloat(_9719);
                float _9765 = _9763 * _9764;
                float _9771 = asfloat(_9720);
                float _9772 = _9763 * _9771;
                float _9777 = asfloat(_9712);
                float _9778 = _9763 * _9777;
                _9783 = asuint(_9778);
                _9784 = asuint(_9765);
                _9785 = asuint(_9772);
            }
            else
            {
                _9783 = _9712;
                _9784 = _9719;
                _9785 = _9720;
            }
            float _9786 = asfloat(_9716);
            float _9787 = rcp(_9786);
            bool _9788 = 0.0f < _9786;
            float _9789 = asfloat(_9338);
            float _9790 = rcp(_9789);
            bool _9791 = 0.0f < _9789;
            float _9800 = asfloat(_9717);
            float _9801 = _9800 * _9787;
            float _9807 = asfloat(_9337);
            float _9808 = _9807 * _9790;
            uint _9814 = _9788 ? asuint(_9801) : _9717;
            float _9817 = asfloat(_9336);
            float _9818 = _9817 * _9790;
            float _9823 = asfloat(_9335);
            float _9824 = _9823 * _9790;
            precise float _9830 = 0.5f - _495;
            uint _9834 = min((_115 + 2576u), 2147483584u) >> 2u;
            float2 _9841 = asfloat(uint2(heap_bab(_116).Load((_9834) << 2u), heap_bab(_116).Load((_9834 + 1u) << 2u)));
            uint _9847 = min((_690 + 416u), 2147483584u) >> 2u;
            float4 _9857 = asfloat(uint4(heap_bab(_691).Load((_9847) << 2u), heap_bab(_691).Load((_9847 + 1u) << 2u), _795, heap_bab(_691).Load((_9847 + 3u) << 2u)));
            float _9858 = _9857.x;
            float _9859 = _9857.y;
            float _9860 = _9857.w;
            uint _9863 = min((_690 + 432u), 2147483584u) >> 2u;
            float4 _9873 = asfloat(uint4(heap_bab(_691).Load((_9863) << 2u), heap_bab(_691).Load((_9863 + 1u) << 2u), _795, heap_bab(_691).Load((_9863 + 3u) << 2u)));
            uint _9879 = min((_690 + 448u), 2147483584u) >> 2u;
            float4 _9889 = asfloat(uint4(heap_bab(_691).Load((_9879) << 2u), heap_bab(_691).Load((_9879 + 1u) << 2u), _795, heap_bab(_691).Load((_9879 + 3u) << 2u)));
            uint _9896 = min((_690 + 464u), 2147483584u) >> 2u;
            float4 _9906 = asfloat(uint4(heap_bab(_691).Load((_9896) << 2u), heap_bab(_691).Load((_9896 + 1u) << 2u), _795, heap_bab(_691).Load((_9896 + 3u) << 2u)));
            float _9912 = asfloat((_9788 || (0.0f > _9786)) ? _9814 : ((_9729 > _1203) ? asuint(((_9731 & 2147483647u) == 0u) ? asfloat(_9731) : min(_9729, _396)) : _397));
            uint _9924 = _44.Load(min((((_92 + 192u) >> 5u) << 2u), 2147483584u));
            bool _9926 = (_9924 >> 31u) != 0u;
            uint _9940 = _9926 ? (_9924 << 4u) : _45.Load(min((min(_9924, 2097151u) << 2u), 2147483584u));
            uint _9941 = 4u + _9940;
            float _9948 = asfloat(heap_bab(min((_9926 ? HEAP_VIEW_SLOT : _9924), NULL_SLOT)).Load(min(((_9941 < _9940) ? 4u : _9941), 2147483584u)));
            float _9950 = mad(_9912, _584, _811) + asfloat(_9791 ? asuint(_9808) : 0u);
            float _9952 = mad(_9912, _585, _820) + asfloat(_9791 ? asuint(_9818) : 0u);
            float _9953 = rcp(((((1065353216u | _9352) & 2147483647u) == 0u) ? asfloat(1065353216u & _9352) : max(1.0f, asfloat(_9352))));
            precise float _9954 = 0.5f - _512;
            float _9956 = mad(_9912, _586, _830) + asfloat(_9791 ? asuint(_9824) : 0u);
            float _9957 = _709 + _9950;
            float _9958 = _710 + _9952;
            float _9959 = _711 + _9956;
            float _9962 = clamp(mad(asfloat(_1201), _9841.x, _9841.y), 0.0f, 1.0f);
            uint _9963 = asuint(_9962);
            float _9964 = _9786 * _9953;
            float _9969 = _9860 * _9957;
            float _9974 = _9858 * _9957;
            float _9978 = _9859 * _9957;
            float _9988 = (((1028443341u | _9963) & 2147483647u) == 0u) ? asfloat(1028443341u & _9963) : max(0.0500000007450580596923828125f, _9962);
            float _9992 = asfloat(_9713);
            float _9993 = _9948 * _9992;
            float _9997 = _9993;
            float _9998 = asfloat(_9724 ? asuint(clamp(_9514, 0.0f, 1.0f)) : _9719);
            float _9999 = _9988 * _9998;
            float _10007 = asfloat(_9724 ? asuint(clamp(_9520, 0.0f, 1.0f)) : _9720);
            float _10008 = _9988 * _10007;
            float _10012 = asfloat(_9724 ? asuint(clamp(_9526, 0.0f, 1.0f)) : _9712);
            float _10013 = _9988 * _10012;
            float _10017 = _9906.w + mad(_9889.w, _9959, mad(_9873.w, _9958, _9969));
            float _10018 = _9906.x + mad(_9889.x, _9959, mad(_9873.x, _9958, _9974));
            float _10019 = _9906.y + mad(_9889.y, _9959, mad(_9873.y, _9958, _9978));
            float _10020 = asfloat(_9715);
            float _10021 = _9948 * _10020;
            float _10024 = _10021;
            float _10025 = asfloat(_9714);
            float _10026 = _9948 * _10025;
            float _10029 = _10026;
            float _10030 = rcp(_10017);
            float _10031 = asfloat(_9724 ? _9346 : _9713);
            float _10032 = _9948 * _10031;
            float _10036 = asfloat(_9724 ? _9342 : _9714);
            float _10037 = _9948 * _10036;
            float _10041 = asfloat(_9724 ? _9341 : _9715);
            float _10042 = _9948 * _10041;
            heap_rwtex2d(min(_44.Load(min((((_91 + 512u) >> 5u) << 2u), 2147483584u)), NULL_SLOT))[uint2(_377, _376)] = float4(_9997, _10029, _10024, 0.0f);
            float _10061 = 0.7153999805450439453125f * _10029;
            heap_rwtex2d(min(_44.Load(min((((_91 + 448u) >> 5u) << 2u), 2147483584u)), NULL_SLOT))[uint2(_377, _376)] = float4(_10032, _10037, _10042, 0.0f);
            float _10079 = asfloat(_9784);
            float _10080 = asfloat(_9785);
            float _10081 = asfloat(_9783);
            heap_rwtex2d(min(_44.Load(min((((_91 + 320u) >> 5u) << 2u), 2147483584u)), NULL_SLOT))[uint2(_377, _376)] = float4(_10079, _10080, _10081, 0.0f);
            float _10097 = _10018 * _10030;
            float _10102 = _10019 * _10030;
            heap_rwtex2d(min(_44.Load(min((((_91 + 288u) >> 5u) << 2u), 2147483584u)), NULL_SLOT))[uint2(_377, _376)] = float4(_9999, _10008, _10013, 0.0f);
            float _10140 = (((_9784 | _9785) & 2147483647u) == 0u) ? asfloat(_9784 & _9785) : max(_10079, _10080);
            uint _10142 = asuint(_10140);
            heap_rwtex2d(min(_44.Load(min((((_91 + 480u) >> 5u) << 2u), 2147483584u)), NULL_SLOT))[uint2(_377, _376)] = float4(mad(0.5f, _10097, _9954), mad(-0.5f, _10102, _9830), asfloat(_9814), _9964);
            uint _10173 = min(_44.Load(min((((_91 + 576u) >> 5u) << 2u), 2147483584u)), NULL_SLOT);
            heap_rwtex2df(_10173)[uint2(_377, _376)] = float4((((897988541u | _9332) & 2147483647u) == 0u) ? asfloat(897988541u & _9332) : max(9.9999999747524270787835121154785e-07f, asfloat(_9332)), heap_rwtex2df(_10173)[uint2(_377, _376)].xxxx.yzw).x;
            uint _10193 = min(_44.Load(min((((_91 + 416u) >> 5u) << 2u), 2147483584u)), NULL_SLOT);
            float4 _10196 = heap_rwtex2df(_10193)[uint2(_377, _376)].xxxx;
            heap_rwtex2df(_10193)[uint2(_377, _376)] = float4(mad(_10196.x, (((_10142 | _9783) & 2147483647u) == 0u) ? asfloat(_10142 & _9783) : max(_10140, _10081), mad(0.07209999859333038330078125f, _10024, mad(0.2125000059604644775390625f, _9997, _10061))), _10196.yzw).x;
            heap_rwtex2d(min(_44.Load(min((((_91 + 544u) >> 5u) << 2u), 2147483584u)), NULL_SLOT))[uint2(_377, _376)] = 0.0f.xxxx;
            return;
        }
    }
}

[numthreads(8, 4, 1)]
void main(SPIRV_Cross_Input stage_input)
{
    gl_WorkGroupID = stage_input.gl_WorkGroupID;
    gl_LocalInvocationID = stage_input.gl_LocalInvocationID;
    comp_main();
}
