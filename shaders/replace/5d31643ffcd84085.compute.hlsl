// 5d31643ffcd84085, compute: Tier 1 program 1 (0.809 ms/frame in the
// 2026-12-06 1559 gpu-times log, heaviest unreplaced program).
// [numthreads(32, 1, 1)], WaveSize 32 in the translation. What the values
// mean is not read here; the arithmetic is the translation's, which is the
// console's.
//
// The code: the translation decompiled in two steps (dxil-spirv, then
// SPIRV-Cross; compute has no helper lanes, so no SPIR-V change was
// needed). Bindings restored as the translation makes them: user data
// b0 space0, 8 dwords, of which dword 4 and dword 5 are read as view
// tables' bases (through t252), dword 7 is added to SV_GroupID.x (the
// group base), and dword 6 is not read; t252 and t253 space1; the
// immediate samplers s0 to s6 and s7, a comparison sampler; heap views
// typed as the translation's handles (ByteAddressBuffer, Buffer<float4>,
// Texture1D/2D/3D and Texture2DArray<float4>, RWTexture2D<float4>,
// RWTexture2D<float>, RWTexture3D<float4>). No groupshared, barriers or
// atomics.
//
// Four changes from the translation. First: every view the main loop uses
// is resolved once before the loop and the resource reused inside. The
// translation re-resolved views every step (39 table reads and 41 handle
// creations in loop ranges, the same view up to four times): inline
// resolutions, named slot variables, five constant-view groups and
// pre-loop slots are declared once above the loop (26 distinct resolved
// views). Same table reads, clamps and handles; only where resolution
// executes changes. No table read or heap call remains in the loop.
//
// Second: constants the loop reads every step are read once. 408 of 438
// ByteAddressBuffer load sites in the loop read loop-invariant addresses
// (30 read index-derived addresses and stay). Addresses first read on the
// every-step path (relative brace depth at most 2) are read once above
// the loop: 147 values covering 154 sites; deeper-branch addresses stay
// (304 distinct invariant values in all; hoisting all would keep them
// live across the whole loop for mostly-exclusive branches). Same
// addresses, clamps and values; no ByteAddressBuffer stores exist here
// and the loop's writes are RWTexture stores, so this assumes those do
// not alias the constant/SRV buffer addresses read, as the title's
// bindings say. Hoisted loads run unconditionally; an out-of-bounds
// ByteAddressBuffer load returns 0 and cannot fault.
//
// Third, not bit-identical: 209 of the 461 zero-guarded multiplies found
// as statement-level sites in this decompiled source are dropped to the
// plain product (170 var-var, 39 const-factor). A guard only matters when
// one factor is 0 and the other is inf or NaN. The audit kept every
// guard whose product can reach an if condition or an address (sample
// coordinates, lod, load offsets, heap slots, store subscripts), directly
// or through assignments and loop-carried variables: 252 kept (224
// reaching an if, 180 reaching an address, 4 direct-context). Guards
// nested inside mad() arguments are not statement sites and all stay.
// Bool temps left unused by the drop are removed (35). Saturation
// selects and clamps are the translation's, exact.
//
// Fourth, also not bit-identical: 25 of the 48 divisions (every one is
// 1.0f divided by a variable; the one integer division stays) become
// rcp(...); 23 stay exact under the same audit (21 reaching an if, 23
// reaching an address). precise is dropped from the 194 precise
// declarations forward-reachable from a converted division (of 1,083),
// its own included, so the reciprocal lowers to fdiv fast; the safety
// assertion found no branch/address-feeding operand losing its last
// precise anchor. Compiled output has 22 fdiv fast: three converted
// pairs share a denominator and dxc merges them, both sides converted,
// so no exact division is merged into an approximate one.
//
// Not established: the decompile is taken to compute what the translation
// computes; results were not compared by running either. Compiled
// samples (35 level + 7 comparison), texture stores (13), typed-buffer
// loads and first-lane reads (28) match the translation; textureLoad is
// 20 against the translation's 21 (one duplicate load CSE-merged);
// rawBufferLoad static count is higher than the translation's (decompile
// branch duplication), reduced by the hoist/dedup above. No pipeline was
// made offline; bindings compared with the translation's (cb0 8 dwords,
// s0-s7 with s7 comparison, t252/t253 space1, numthreads 32,1,1).
// Picture gate and gpu-times A/B are Drake's, per TIER1-PLAN.md Step 4.

#include "view_heap_layout.hlsli"

static uint _793;
static bool _12040;

static const uint _70[67] = { 0u, 2u, 1u, 3u, 0u, 0u, 0u, 1056964608u, 0u, 0u, 0u, 1056964608u, 0u, 0u, 0u, 1056964608u, 1056964608u, 1056964608u, 0u, 1056964608u, 0u, 1056964608u, 0u, 1056964608u, 1056964608u, 1056964608u, 1056964608u, 1056964608u, 0u, 0u, 0u, 3212902400u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u, 3214868480u };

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
static uint gl_LocalInvocationIndex;
struct SPIRV_Cross_Input
{
    uint3 gl_WorkGroupID : SV_GroupID;
    uint gl_LocalInvocationIndex : SV_GroupIndex;
};

uint spvPackHalf2x16(float2 value)
{
    uint2 Packed = f32tof16(value);
    return Packed.x | (Packed.y << 16);
}

float2 spvUnpackHalf2x16(uint value)
{
    return f16tof32(uint2(value & 0xffff, value >> 16));
}

void comp_main()
{
    uint4 _83 = ud[1];
    uint _88 = WaveReadLaneFirst(gl_LocalInvocationIndex);
    uint _93 = (_88 & 4294967264u) + WaveGetLaneIndex();
    uint _99 = _83.y;
    uint _100 = _83.x;
    uint _114 = _44.Load(min((((_100 + 3232u) >> 5u) << 2u), 2147483584u));
    bool _118 = (_114 >> 31u) != 0u;
    uint _122 = _118 ? (_114 << 4u) : 0u;
    uint _123 = min((_118 ? HEAP_VIEW_SLOT : _114), NULL_SLOT);
    uint _130 = min((_122 + 432u), 2147483584u) >> 2u;
    float2 _139 = asfloat(uint2(heap_bab(_123).Load((_130) << 2u), heap_bab(_123).Load((_130 + 1u) << 2u)));
    uint _145 = min((_122 + 2400u), 2147483584u) >> 2u;
    float4 _158 = asfloat(uint4(heap_bab(_123).Load((_145) << 2u), heap_bab(_123).Load((_145 + 1u) << 2u), heap_bab(_123).Load((_145 + 2u) << 2u), heap_bab(_123).Load((_145 + 3u) << 2u)));
    uint _160 = asuint(_158.w);
    uint _164 = min((_122 + 2416u), 2147483584u) >> 2u;
    float2 _171 = asfloat(uint2(heap_bab(_123).Load((_164) << 2u), heap_bab(_123).Load((_164 + 1u) << 2u)));
    uint _185 = _44.Load(min((((_99 + 64u) >> 5u) << 2u), 2147483584u));
    bool _187 = (_185 >> 31u) != 0u;
    uint _190 = min((_187 ? HEAP_VIEW_SLOT : _185), NULL_SLOT);
    uint _203 = _187 ? (_185 << 4u) : _45.Load(min((min(_185, 2097151u) << 2u), 2147483584u));
    uint _204 = 40u + _203;
    uint _213 = 44u + _203;
    uint _222 = 48u + _203;
    uint _231 = 52u + _203;
    float _239 = asfloat(heap_bab(_190).Load(min(((_231 < _203) ? 52u : _231), 2147483584u)));
    uint _241 = 68u + _203;
    uint _250 = 72u + _203;
    uint _268 = _44.Load(min((((_100 + 288u) >> 5u) << 2u), 2147483584u));
    bool _270 = (_268 >> 31u) != 0u;
    uint _273 = min((_270 ? HEAP_VIEW_SLOT : _268), NULL_SLOT);
    uint _284 = _270 ? (_268 << 4u) : _45.Load(min((min(_268, 2097151u) << 2u), 2147483584u));
    uint _285 = 900u + _284;
    uint _295 = 904u + _284;
    uint _305 = 16u + _203;
    uint _314 = 20u + _203;
    uint _323 = 24u + _203;
    uint _332 = 28u + _203;
    uint _341 = 32u + _203;
    uint _350 = 36u + _203;
    uint _362 = heap_bab(_273).Load(min(((_285 < _284) ? 900u : _285), 2147483584u)) + 4294967295u;
    uint _365 = heap_bab(_273).Load(min(((_295 < _284) ? 904u : _295), 2147483584u)) + 4294967295u;
    uint _384 = WaveReadLaneFirst(asuint(heap_buf4(min(_44.Load(min((((_99 + 32u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(min((((asuint(_171.x) * asuint(_171.y)) * 27u) + (gl_WorkGroupID.x + _83.w)), 134217727u)).x));
    uint _392 = (((_384 >> 8u) & 255u) << 2u) + ((_93 / 8u) % 4u);
    uint _393 = ((_384 << 3u) & 2040u) + (_93 % 8u);
    uint _394 = _392 << 1u;
    uint _405 = min(_44.Load(min((((_99 + 160u) >> 5u) << 2u), 2147483584u)), NULL_SLOT);
    float4 _409 = heap_tex2d(_405).Load(int3(uint2(_393, _392), 0u));
    float _412 = _409.y;
    uint _413 = asuint(_412);
    uint _414 = _393 << 1u;
    uint _428 = uint((2863311531ull * uint64_t(_393)) >> 32ull) >> 1u;
    uint _429 = uint((2863311531ull * uint64_t(_392)) >> 32ull) >> 1u;
    uint _431 = (_428 << 1u) + _428;
    uint _433 = (_429 << 1u) + _429;
    uint _434 = 1u + _431;
    float4 _435 = heap_tex2d(_405).Load(int3(uint2(_431, _433), 0u));
    float _437 = _435.y;
    uint _439 = 2u + _431;
    uint _440 = 1u + _433;
    uint _441 = 2u + _433;
    float4 _442 = heap_tex2d(_405).Load(int3(uint2(_434, _433), 0u));
    float _444 = _442.y;
    uint _445 = asuint(_444);
    float4 _446 = heap_tex2d(_405).Load(int3(uint2(_439, _433), 0u));
    float _448 = _446.y;
    uint _449 = asuint(_448);
    float4 _450 = heap_tex2d(_405).Load(int3(uint2(_431, _440), 0u));
    float _452 = _450.y;
    uint _453 = asuint(_452);
    float4 _454 = heap_tex2d(_405).Load(int3(uint2(_434, _440), 0u));
    float _456 = _454.y;
    uint _457 = asuint(_456);
    uint _458 = uint(_409.x);
    bool _460 = 2u == _458;
    bool _461 = 3u == _458;
    uint _465 = (_461 || _460) ? (1u | _394) : _394;
    float4 _466 = heap_tex2d(_405).Load(int3(uint2(_431, _441), 0u));
    float _468 = _466.y;
    uint _469 = asuint(_468);
    float4 _470 = heap_tex2d(_405).Load(int3(uint2(_439, _440), 0u));
    float _472 = _470.y;
    uint _473 = asuint(_472);
    float4 _474 = heap_tex2d(_405).Load(int3(uint2(_434, _441), 0u));
    float _476 = _474.y;
    uint _477 = asuint(_476);
    uint _478 = _461 ? _414 : ((_460 || (1u == _458)) ? (1u | _414) : _414);
    float4 _480 = heap_tex2d(_405).Load(int3(uint2(_439, _441), 0u));
    float _482 = _480.y;
    uint _483 = asuint(_482);
    float _489 = ((asuint(_437) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _437);
    uint _490 = asuint(_489);
    precise float _492 = 0.5f + float(_465);
    float _500 = (((_490 | _445) & 2147483647u) == 0u) ? asfloat(_490 & _445) : max(_489, _444);
    uint _502 = asuint(_500);
    float _508 = (((_502 | _449) & 2147483647u) == 0u) ? asfloat(_502 & _449) : max(_500, _448);
    uint _509 = asuint(_508);
    precise float _510 = 0.5f + float(_478);
    precise float _511 = _139.y * _492;
    float _518 = (((_509 | _453) & 2147483647u) == 0u) ? asfloat(_509 & _453) : max(_508, _452);
    uint _520 = asuint(_518);
    float _526 = (((_520 | _457) & 2147483647u) == 0u) ? asfloat(_520 & _457) : max(_518, _456);
    uint _527 = asuint(_526);
    precise float _528 = _139.x * _510;
    precise float _529 = asfloat(heap_bab(_190).Load(min(((_250 < _203) ? 72u : _250), 2147483584u))) * _511;
    precise float _530 = asfloat(heap_bab(_190).Load(min(((_241 < _203) ? 68u : _241), 2147483584u))) * _528;
    uint _531 = uint(_529);
    float _532 = mad(_528, 2.0f, -1.0f);
    uint _535 = uint(_530);
    uint _536 = _531 >> 4u;
    float _566 = (((_527 | _473) & 2147483647u) == 0u) ? asfloat(_527 & _473) : max(_526, _472);
    uint _568 = asuint(_566);
    float _574 = (((_568 | _469) & 2147483647u) == 0u) ? asfloat(_568 & _469) : max(_566, _468);
    uint _575 = asuint(_574);
    float _576 = mad(_511, -2.0f, 1.0f);
    float _585 = (((_575 | _477) & 2147483647u) == 0u) ? asfloat(_575 & _477) : max(_574, _476);
    uint _587 = asuint(_585);
    bool _599 = _412 == ((((_587 | _483) & 2147483647u) == 0u) ? asfloat(_587 & _483) : max(_585, _482));
    float _600 = mad(asfloat(heap_bab(_190).Load(min(((_305 < _203) ? 16u : _305), 2147483584u))), _532, mad(_576, asfloat(heap_bab(_190).Load(min(((_314 < _203) ? 20u : _314), 2147483584u))), asfloat(heap_bab(_190).Load(min(((_323 < _203) ? 24u : _323), 2147483584u)))));
    float _601 = mad(asfloat(heap_bab(_190).Load(min(((_332 < _203) ? 28u : _332), 2147483584u))), _532, mad(_576, asfloat(heap_bab(_190).Load(min(((_341 < _203) ? 32u : _341), 2147483584u))), asfloat(heap_bab(_190).Load(min(((_350 < _203) ? 36u : _350), 2147483584u)))));
    float _602 = mad(asfloat(heap_bab(_190).Load(min(((_204 < _203) ? 40u : _204), 2147483584u))), _532, mad(_576, asfloat(heap_bab(_190).Load(min(((_213 < _203) ? 44u : _213), 2147483584u))), asfloat(heap_bab(_190).Load(min(((_222 < _203) ? 48u : _222), 2147483584u)))));
    uint _683;
    if (0u != (asuint(heap_tex2d(min(_44.Load(min((((_100 + 2272u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(int3(uint2((_362 < _535) ? _362 : _535, (_365 < _536) ? _365 : _536), 0u)).x) & (1u << ((15u & _531) & 31u))))
    {
        float4 _622 = heap_tex2d(min(_44.Load(min((((_99 + 128u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).GatherRed(_54, float2(_528, _511));
        float _623 = _622.x;
        float _625 = _622.y;
        float _627 = _622.z;
        float _629 = _622.w;
        uint _632 = asuint(_623) | asuint(_625);
        float _636 = ((_632 & 2147483647u) == 0u) ? asfloat(_632) : min(_623, _625);
        uint _639 = asuint(_636) | asuint(_627);
        float _643 = ((_639 & 2147483647u) == 0u) ? asfloat(_639) : min(_636, _627);
        uint _646 = asuint(_643) | asuint(_629);
        float _650 = ((_646 & 2147483647u) == 0u) ? asfloat(_646) : min(_643, _629);
        uint _12037;
        if (0.0f < _650)
        {
            uint _652 = 8u + _203;
            float _659 = asfloat(heap_bab(_190).Load(min(((_652 < _203) ? 8u : _652), 2147483584u)));
            uint _660 = 12u + _203;
            precise float _669 = asfloat(heap_bab(_190).Load(min(((_660 < _203) ? 12u : _660), 2147483584u))) + 1.0f;
            precise float _670 = _669 - _650;
            precise float _671 = 1.0f / _670;
            precise float _672 = _659 * _671;
            float _676 = ((_659 == 0.0f) || (_671 == 0.0f)) ? 0.0f : _672;
            _12037 = asuint(((asuint(_676) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _676));
        }
        else
        {
            _12037 = 0u;
        }
        _683 = _12037;
    }
    else
    {
        _683 = 0u;
    }
    precise float _684 = _601 * _601;
    float _686 = mad(_602, _602, mad(_600, _600, _684));
    precise float _687 = 4.0f * _686;
    float _690 = (_686 == 0.0f) ? 0.0f : _687;
    uint _701 = _44.Load(min((((_99 + 640u) >> 5u) << 2u), 2147483584u));
    bool _703 = (_701 >> 31u) != 0u;
    uint _706 = _703 ? (_701 << 4u) : 0u;
    uint _707 = min((_703 ? HEAP_VIEW_SLOT : _701), NULL_SLOT);
    uint _713 = min((_706 + 192u), 2147483584u) >> 2u;
    float3 _724 = asfloat(uint3(heap_bab(_707).Load((_713) << 2u), heap_bab(_707).Load((_713 + 1u) << 2u), heap_bab(_707).Load((_713 + 2u) << 2u)));
    float _725 = _724.x;
    float _726 = _724.y;
    float _727 = _724.z;
    uint _737 = _44.Load(min((((_100 + 256u) >> 5u) << 2u), 2147483584u));
    bool _739 = (_737 >> 31u) != 0u;
    uint _742 = min((_739 ? HEAP_VIEW_SLOT : _737), NULL_SLOT);
    uint _753 = _739 ? (_737 << 4u) : _45.Load(min((min(_737, 2097151u) << 2u), 2147483584u));
    uint _754 = 600u + _753;
    float _762 = asfloat(heap_bab(_742).Load(min(((_754 < _753) ? 600u : _754), 2147483584u)));
    uint _763 = 604u + _753;
    float _771 = asfloat(heap_bab(_742).Load(min(((_763 < _753) ? 604u : _763), 2147483584u)));
    uint _775 = min((_122 + 992u), 2147483584u) >> 2u;
    float3 _785 = asfloat(uint3(heap_bab(_123).Load((_775) << 2u), heap_bab(_123).Load((_775 + 1u) << 2u), heap_bab(_123).Load((_775 + 2u) << 2u)));
    float _786 = _785.x;
    float _788 = _785.z;
    uint _792 = min((_122 + 2320u), 2147483584u) >> 2u;
    float4 _804 = asfloat(uint4(_793, heap_bab(_123).Load((_792 + 1u) << 2u), heap_bab(_123).Load((_792 + 2u) << 2u), heap_bab(_123).Load((_792 + 3u) << 2u)));
    uint _806 = asuint(_804.y);
    float _807 = _804.z;
    float _808 = _804.w;
    precise float _809 = 0.0f - _725;
    precise float _811 = (-0.0f) - _726;
    precise float _813 = _811 - _771;
    precise float _814 = (-0.0f) - _725;
    precise float _815 = _814 - _762;
    precise float _816 = (-0.0f) - _727;
    precise float _817 = _807 + _816;
    precise float _818 = _785.y + _807;
    uint _819 = WaveReadLaneFirst(asuint(_809));
    precise float _820 = _813 * _813;
    precise float _821 = _815 * _815;
    precise float _822 = _817 * _817;
    precise float _823 = _813 * _601;
    bool _825 = _601 == 0.0f;
    precise float _828 = _818 * _818;
    precise float _829 = 0.0f - _726;
    precise float _830 = _820 + _821;
    precise float _831 = 0.0f - _727;
    precise float _833 = _822 + _830;
    precise float _835 = mad(_817, _602, mad(_815, _600, ((_813 == 0.0f) || _825) ? 0.0f : _823)) * 2.0f;
    precise float _836 = _833 - _828;
    precise float _837 = _836 * _690;
    bool _839 = _690 == 0.0f;
    precise float _842 = (-0.0f) - (((_836 == 0.0f) || _839) ? 0.0f : _837);
    float _843 = mad(_835, _835, _842);
    bool _845 = !(0.0f == _686);
    bool _846 = (0.0f > _843) ? false : _845;
    float _849 = _846 ? sqrt(_843) : (-1.0f);
    precise float _850 = _686 + _686;
    precise float _852 = 1.0f / (_846 ? _850 : (-1.0f));
    float _853 = _846 ? _852 : _843;
    precise float _854 = (-0.0f) - _835;
    precise float _855 = _854 - _849;
    float _856 = _846 ? _855 : _813;
    precise float _857 = _849 - _835;
    float _858 = _846 ? _857 : (-1.0f);
    precise float _859 = _856 * _853;
    bool _861 = _853 == 0.0f;
    float _864 = _846 ? (((_856 == 0.0f) || _861) ? 0.0f : _859) : (-1.0f);
    uint _865 = asuint(_864);
    precise float _866 = _858 * _853;
    float _870 = _846 ? (((_858 == 0.0f) || _861) ? 0.0f : _866) : (-1.0f);
    uint _871 = asuint(_870);
    precise float _872 = 0.001000000047497451305389404296875f * _831;
    float _876 = asfloat(_819);
    precise float _877 = 0.001000000047497451305389404296875f * _876;
    precise float _880 = 0.001000000047497451305389404296875f * _829;
    uint _892 = _44.Load(min((((_100 + 3168u) >> 5u) << 2u), 2147483584u));
    bool _894 = (_892 >> 31u) != 0u;
    uint _897 = _894 ? (_892 << 4u) : 0u;
    uint _898 = min((_894 ? HEAP_VIEW_SLOT : _892), NULL_SLOT);
    uint _903 = min((_897 + 32u), 2147483584u) >> 2u;
    float4 _916 = asfloat(uint4(heap_bab(_898).Load((_903) << 2u), heap_bab(_898).Load((_903 + 1u) << 2u), heap_bab(_898).Load((_903 + 2u) << 2u), heap_bab(_898).Load((_903 + 3u) << 2u)));
    float _917 = _916.x;
    precise float _921 = ((_831 == 0.0f) ? 0.0f : _872) - _916.w;
    precise float _922 = ((_876 == 0.0f) ? 0.0f : _877) - _916.y;
    precise float _923 = ((_829 == 0.0f) ? 0.0f : _880) - _916.z;
    precise float _924 = _917 + _921;
    precise float _925 = _922 * _922;
    precise float _926 = _923 * _923;
    precise float _927 = _923 * _601;
    precise float _931 = _924 * _924;
    precise float _932 = _926 + _925;
    precise float _933 = _917 * _917;
    precise float _935 = _931 + _932;
    precise float _937 = mad(_924, _602, mad(_922, _600, ((_923 == 0.0f) || _825) ? 0.0f : _927)) * 2.0f;
    precise float _938 = _935 - _933;
    precise float _939 = _938 * _690;
    precise float _943 = (-0.0f) - (((_938 == 0.0f) || _839) ? 0.0f : _939);
    float _944 = mad(_937, _937, _943);
    bool _946 = (0.0f > _944) ? false : _845;
    float _948 = _946 ? sqrt(_944) : (-1000.0f);
    precise float _951 = 1.0f / (_946 ? _850 : (-1000.0f));
    float _952 = _946 ? _951 : (-1000.0f);
    precise float _953 = (-0.0f) - _937;
    precise float _954 = _953 - _948;
    float _955 = _946 ? _954 : _944;
    precise float _956 = _948 - _937;
    float _957 = _946 ? _956 : (-1000.0f);
    precise float _958 = _957 * _952;
    bool _960 = _952 == 0.0f;
    precise float _964 = _955 * _952;
    precise float _969 = 1000.0f * (_946 ? (((_957 == 0.0f) || _960) ? 0.0f : _958) : (-1000.0f));
    float _971 = _946 ? _969 : (-1000.0f);
    uint _972 = asuint(_971);
    precise float _973 = 1000.0f * (_946 ? (((_955 == 0.0f) || _960) ? 0.0f : _964) : _937);
    float _974 = _946 ? _973 : (-1000.0f);
    uint _975 = asuint(_974);
    bool _979 = (0.0f < _971) ? (!(0.0f < _974)) : true;
    uint _1009;
    uint _1010;
    if (_979)
    {
        _1009 = _972;
        _1010 = _975;
    }
    else
    {
        uint _981 = 56u + _203;
        bool _990 = asfloat(heap_bab(_190).Load(min(((_981 < _203) ? 56u : _981), 2147483584u))) < _412;
        uint _992 = _413 | _975;
        float _996 = ((_992 & 2147483647u) == 0u) ? asfloat(_992) : min(_412, _974);
        uint _999 = asuint(_996) | _972;
        _1009 = asuint(_990 ? (((_999 & 2147483647u) == 0u) ? asfloat(_999) : min(_996, _971)) : _971);
        _1010 = (!_990) ? 1u : (_990 ? 0u : _975);
    }
    bool _1012 = 0u != (_979 ? 1u : _1010);
    float _1021 = _1012 ? ((((_865 | _871) & 2147483647u) == 0u) ? asfloat(_865 & _871) : max(_864, _870)) : asfloat(_1009);
    uint _1022 = asuint(_1021);
    uint _1026 = _413 | _1022;
    uint _1036 = _1012 ? (((0.0f < _864) ? _1012 : ((0.0f < _870) && _1012)) ? asuint(_1012 ? (((_1026 & 2147483647u) == 0u) ? asfloat(_1026) : min(_412, _1021)) : _870) : 0u) : _1022;
    uint _1065 = _44.Load(min((((_100 + 3200u) >> 5u) << 2u), 2147483584u));
    bool _1067 = (_1065 >> 31u) != 0u;
    uint _1070 = _1067 ? (_1065 << 4u) : 0u;
    uint _1071 = min((_1067 ? HEAP_VIEW_SLOT : _1065), NULL_SLOT);
    uint _1075 = min(_1070, 2147483584u) >> 2u;
    float4 _1083 = asfloat(uint4(_793, _793, heap_bab(_1071).Load((_1075 + 2u) << 2u), heap_bab(_1071).Load((_1075 + 3u) << 2u)));
    float _1084 = _1083.z;
    float _1085 = _1083.w;
    uint _1096 = min((_122 + 2048u), 2147483584u) >> 2u;
    float4 _1107 = asfloat(uint4(_793, heap_bab(_123).Load((_1096 + 1u) << 2u), heap_bab(_123).Load((_1096 + 2u) << 2u), heap_bab(_123).Load((_1096 + 3u) << 2u)));
    float _1108 = _1107.y;
    float _1109 = _1107.z;
    float _1111 = _1107.w;
    precise float _1112 = _1084 * _528;
    bool _1114 = _528 == 0.0f;
    precise float _1117 = _1085 * _511;
    bool _1119 = _511 == 0.0f;
    uint _1124 = asuint(_1109) | _1036;
    float _1128 = ((_1124 & 2147483647u) == 0u) ? asfloat(_1124) : min(_1109, asfloat(_1036));
    uint _1129 = asuint(_1128);
    uint _1130 = uint(((_1084 == 0.0f) || _1114) ? 0.0f : _1112);
    uint _1131 = uint(((_1085 == 0.0f) || _1119) ? 0.0f : _1117);
    float4 _1145 = heap_tex2d(min(_44.Load(min((((_99 + 192u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(int3(uint2(_1130, _1131), 0u));
    float _1147 = _1145.x;
    uint _1148 = WaveReadLaneFirst(uint(int(asfloat(heap_bab(_123).Load(min((_122 + 1200u), 2147483584u))))));
    uint _1160 = ((uint((uint64_t(_1148) | (uint64_t(uint(int(_1148) >> int(31u))) << 32ull)) << 2ull) + 19956u) - 19956u) >> 2u;
    float _1169 = float(int(_70[(_1160 > 66u) ? 66u : _1160]));
    uint _1172 = (_160 >> 9u) & 1u;
    precise float _1174 = 0.25f * _1169;
    precise float _1178 = ((_1169 == 0.0f) ? 0.0f : _1174) + heap_tex2darray(min(_44.Load(min((((_100 + 2400u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(int4(uint3(63u & _478, 63u & _465, 0u), 0u)).x;
    float _1179 = frac(_1178);
    float _1181 = (_1179 >= 1.0f) ? 0.999999940395355224609375f : _1179;
    uint _1202;
    uint _1203;
    if ((_160 & 512u) == 0u)
    {
        _1202 = 4294967295u;
        _1203 = _1172;
    }
    else
    {
        uint _1198 = asuint(heap_tex2d(min(_44.Load(min((((_99 + 256u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(int3(uint2(_393, _392), 0u)).x);
        _1202 = _1198;
        _1203 = _1172 & uint(4294967295u != _1198);
    }
    float _1204 = asfloat(_683);
    bool _1205 = _1204 <= _1128;
    uint _1209 = min((_122 + 1040u), 2147483584u) >> 2u;
    float4 _1217 = asfloat(uint4(_793, _793, heap_bab(_123).Load((_1209 + 2u) << 2u), heap_bab(_123).Load((_1209 + 3u) << 2u)));
    float _1218 = _1217.z;
    float _1219 = _1217.w;
    bool _1220 = _1218 < 1.0f;
    uint _10547;
    uint _10548;
    uint _10549;
    uint _10550;
    uint _10551;
    uint _10552;
    uint _10553;
    uint _10554;
    uint _10555;
    uint _10556;
    uint _10557;
    uint _10558;
    uint _10559;
    uint _10560;
    uint _10561;
    uint _10562;
    uint _10563;
    uint _10564;
    uint _10565;
    uint _10566;
    uint _10567;
    uint _10568;
    uint _10569;
    uint _10570;
    uint _10571;
    bool _11799;
    if (_1220 ? (!_1205) : true)
    {
        _10547 = 0u;
        _10548 = 0u;
        _10549 = 0u;
        _10550 = 0u;
        _10551 = 0u;
        _10552 = 0u;
        _10553 = 0u;
        _10554 = 0u;
        _10555 = 0u;
        _10556 = 0u;
        _10557 = _683;
        _10558 = 0u;
        _10559 = 0u;
        _10560 = 0u;
        _10561 = 0u;
        _10562 = 1065353216u;
        _10563 = 1065353216u;
        _10564 = 1065353216u;
        _10565 = 0u;
        _10566 = 1065353216u;
        _10567 = 1065353216u;
        _10568 = 1065353216u;
        _10569 = _683;
        _10570 = 0u;
        _10571 = 0u;
        _11799 = true;
    }
    else
    {
        float _1223 = rsqrt(_686);
        precise float _1224 = _1223 * _601;
        bool _1225 = _1223 == 0.0f;
        float _1227 = (_1225 || _825) ? 0.0f : _1224;
        precise float _1228 = _1223 * _600;
        float _1231 = (_1225 || (_600 == 0.0f)) ? 0.0f : _1228;
        precise float _1232 = _1223 * _602;
        float _1235 = (_1225 || (_602 == 0.0f)) ? 0.0f : _1232;
        uint _1239 = min((_122 + 1168u), 2147483584u) >> 2u;
        float3 _1249 = asfloat(uint3(heap_bab(_123).Load((_1239) << 2u), heap_bab(_123).Load((_1239 + 1u) << 2u), heap_bab(_123).Load((_1239 + 2u) << 2u)));
        float _1250 = _1249.x;
        float _1251 = _1249.y;
        float _1252 = _1249.z;
        uint _1256 = min((_122 + 2016u), 2147483584u) >> 2u;
        float4 _1269 = asfloat(uint4(heap_bab(_123).Load((_1256) << 2u), heap_bab(_123).Load((_1256 + 1u) << 2u), heap_bab(_123).Load((_1256 + 2u) << 2u), heap_bab(_123).Load((_1256 + 3u) << 2u)));
        float _1270 = _1269.x;
        float _1271 = _1269.y;
        float _1272 = _1269.z;
        float _1273 = _1269.w;
        float4 _1287 = heap_tex2d(min(_44.Load(min((((_100 + 1728u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(int3(uint2(_1130, _1131), 0u));
        float _1289 = _1287.y;
        uint _1294 = min((_122 + 2560u), 2147483584u) >> 2u;
        float4 _1307 = asfloat(uint4(heap_bab(_123).Load((_1294) << 2u), heap_bab(_123).Load((_1294 + 1u) << 2u), heap_bab(_123).Load((_1294 + 2u) << 2u), heap_bab(_123).Load((_1294 + 3u) << 2u)));
        float _1308 = _1307.x;
        float _1309 = _1307.y;
        float _1310 = _1307.z;
        float _1311 = _1307.w;
        uint _1315 = min((_122 + 1136u), 2147483584u) >> 2u;
        float2 _1322 = asfloat(uint2(heap_bab(_123).Load((_1315) << 2u), heap_bab(_123).Load((_1315 + 1u) << 2u)));
        uint _1330 = min((_122 + 2848u), 2147483584u) >> 2u;
        float2 _1337 = asfloat(uint2(heap_bab(_123).Load((_1330) << 2u), heap_bab(_123).Load((_1330 + 1u) << 2u)));
        float _1338 = _1337.x;
        float _1339 = _1337.y;
        uint _1343 = min((_122 + 2448u), 2147483584u) >> 2u;
        float3 _1353 = asfloat(uint3(heap_bab(_123).Load((_1343) << 2u), heap_bab(_123).Load((_1343 + 1u) << 2u), heap_bab(_123).Load((_1343 + 2u) << 2u)));
        float _1354 = _1353.x;
        float _1355 = _1353.y;
        float _1356 = _1353.z;
        float4 _1365 = asfloat(uint4(_793, _793, _793, heap_bab(_898).Load(((min((_897 + 96u), 2147483584u) >> 2u) + 3u) << 2u)));
        float _1366 = _1365.w;
        precise float _1367 = _1251 * _1227;
        bool _1368 = _1251 == 0.0f;
        bool _1369 = _1227 == 0.0f;
        precise float _1372 = 3.9102900028228759765625f + _1273;
        precise float _1374 = (-1.6715400218963623046875f) + _1273;
        precise float _1376 = 5.528250217437744140625f + _1273;
        precise float _1378 = (-0.641583025455474853515625f) + _1273;
        float _1381 = rcp(_1372);
        precise float _1382 = _1308 * _1308;
        float _1383 = mad(_1252, _1235, mad(_1250, _1231, (_1368 || _1369) ? 0.0f : _1367));
        float _1385 = rcp(_1374);
        precise float _1386 = _1366 * _1366;
        precise float _1387 = 1.0f - _1382;
        precise float _1388 = 1.0f + _1382;
        float _1389 = min(_1383, -1.0f);
        float _1397 = ((asuint(_1383) & 2147483647u) > 2139095040u) ? min(_1389, 1.0f) : max(_1389, min(max(_1383, -1.0f), 1.0f));
        float _1398 = 3.183724880218505859375f * _1381;
        float _1402 = rcp(_1376);
        precise float _1403 = 2.0f + _1386;
        precise float _1404 = 1.0f - _1386;
        float _1405 = abs(_1397);
        precise float _1409 = 1.0f - _1405;
        float _1412 = (-0.618820965290069580078125f) - (_1398);
        float _1416 = sqrt(_1409);
        float _1417 = (-0.1429086029529571533203125f) * _1385;
        bool _1421 = _1220 && _1205;
        bool _1422 = (0.0f < _1397) && _1421;
        float _1426 = 11.96409702301025390625f * _1402;
        float _1430 = mad(_1405, mad(_1405, mad(_1405, -0.0187292993068695068359375f, 0.074261002242565155029296875f), -0.212114393711090087890625f), 1.570728778839111328125f);
        float _1432 = exp2(_1412);
        precise float _1433 = _1397 + _1397;
        precise float _1434 = 0.119366206228733062744140625f * _1404;
        float _1437 = _1434;
        float _1438 = 5.229610919952392578125f - (_1426);
        precise float _1440 = 1.0f + _1386;
        precise float _1441 = _1416 * _1430;
        uint _1442 = asuint(_1441);
        precise float _1443 = (-0.0f) - _1416;
        uint _1446 = asuint(mad(_1443, _1430, 3.1415927410125732421875f));
        float _1447 = exp2(_1417);
        precise float _1448 = (-0.0f) - _1433;
        float _1451 = _1432 * _1432;
        float _1454 = rcp(_1378);
        uint _1457 = min((_1070 + 16u), 2147483584u) >> 2u;
        float2 _1464 = asfloat(uint2(heap_bab(_1071).Load((_1457) << 2u), heap_bab(_1071).Load((_1457 + 1u) << 2u)));
        float _1465 = _1464.x;
        float _1466 = _1464.y;
        float _1468 = 1.0f + _1451;
        float _1469 = asfloat(((!(_1405 >= 0.0f)) && _1421) ? _1446 : _1442);
        precise float _1470 = 2.86478900909423828125f * _1469;
        float _1475 = _1447 * _1447;
        float _1476 = rcp(_1403);
        float _1477 = mad(_1397, _1397, 1.0f);
        uint _1489 = min(_44.Load(min((((_100 + 1088u) >> 5u) << 2u), 2147483584u)), NULL_SLOT);
        float4 _1495 = heap_tex2d(_1489).SampleLevel(_54, float2(asfloat(_1422 ? 1054867456u : 1058013184u), clamp((_1469 == 0.0f) ? 0.0f : _1470, 0.0f, 1.0f)), 0.0f);
        float _1497 = _1495.x;
        float _1498 = _1495.y;
        float _1499 = _1495.z;
        float _1500 = 1.0f + _1475;
        float _1501 = 0.86429691314697265625f * _1454;
        float _1505 = log2(mad(_1308, _1448, _1388));
        precise float _1506 = 0.0596831031143665313720703125f * _1477;
        float _1509 = _1506;
        float _1512 = _1437 * _1476;
        float _1516 = _1512;
        float _1517 = log2(mad(_1448, _1432, _1468));
        float _1518 = _1451 + _1451;
        float _1519 = (-0.96067333221435546875f) - (_1501);
        precise float _1521 = _1397 * _1397;
        float _1522 = _1516 * _1477;
        float _1525 = _1522;
        float _1526 = exp2(_1438);
        precise float _1527 = 1.5f * _1505;
        float _1531 = 1.0f + _1518;
        float _1532 = 1.0f - _1451;
        float _1534 = log2(mad(_1448, _1447, _1500));
        float _1535 = 1.5f * _1517;
        float _1538 = 0.079577468335628509521484375f * _1532;
        float _1541 = _1538;
        float _1545 = 0.3333333432674407958984375f * _1526;
        float _1548 = _1545;
        float _1549 = mad(_1521, _1526, 1.0f);
        precise float _1551 = (-0.52359879016876220703125f) + asfloat(((!((-0.0f) >= _1397)) && _1421) ? _1446 : _1442);
        float _1553 = log2(mad(_1366, _1448, _1440));
        float _1554 = _1531 * _1548;
        float _1559 = 1.5f * _1534;
        float _1563 = 1.0f - _1475;
        float _1564 = 1.0f + (_1554);
        precise float _1566 = 1.5f * _1553;
        float _1569 = 0.079577468335628509521484375f * _1563;
        float _1571 = _1569;
        float _1573 = rcp(exp2(_1527));
        float _1574 = rcp(exp2(_1535));
        float _1576 = _1387 * _1573;
        float _1580 = _1576;
        float _1581 = rcp(exp2(_1559));
        float _1582 = rcp(_1564);
        float _1583 = _1541 * _1574;
        float _1587 = _1583;
        float _1588 = rcp(exp2(_1566));
        float _1589 = _1587 * _1549;
        float _1594 = _1571 * _1581;
        float _1598 = _1594;
        float _1599 = 0.079577468335628509521484375f * _1580;
        float _1601 = _1599;
        float _1602 = (-0.0f) - _1598;
        float _1604 = _1309 * _1601;
        float _1608 = _1604;
        precise float _1609 = 1.90985929965972900390625f * _1551;
        float _1613 = clamp((_1551 == 0.0f) ? 0.0f : _1609, 0.0f, 1.0f);
        float _1614 = mad(exp2(_1519), mad(_1589, _1582, _1602), _1598);
        float _1615 = min(_1289, _239);
        precise float _1629 = (((((asuint(_1289) & 2147483647u) > 2139095040u) || ((asuint(_239) & 2147483647u) > 2139095040u)) || ((asuint(_1466) & 2147483647u) > 2139095040u)) ? min(_1615, _1466) : max(_1615, min(max(_1289, _239), _1466))) - _1465;
        float _1630 = _1525 * _1588;
        float _1634 = _1630;
        precise float _1635 = 1.0f / _1629;
        float _1636 = asfloat(_1422 ? asuint(_1322.x) : asuint(_1322.y));
        precise float _1637 = _1636 * _1497;
        float _1641 = _1637;
        precise float _1642 = _1636 * _1498;
        float _1645 = _1642;
        precise float _1646 = _1636 * _1499;
        float _1649 = _1646;
        uint _1653;
        uint _1655;
        uint _1657;
        uint _1659;
        uint _1661;
        uint _1663;
        uint _1665;
        uint _1667;
        uint _1669;
        uint _1671;
        uint _1673;
        uint _1675;
        uint _1677;
        uint _1679;
        uint _1690;
        uint _1692;
        uint _1694;
        uint _1708;
        uint _1681;
        uint _1683;
        uint _1685;
        uint _1687;
        uint _1697;
        uint _1699;
        uint _1701;
        uint _1703;
        uint _1705;
        uint _1710;
        bool _11801;
        uint _11821;
        uint _11823;
        uint _11825;
        uint _11827;
        uint _11829;
        uint _11831;
        uint _11833;
        uint _11835;
        uint _11837;
        uint _11839;
        uint _11841;
        uint _11843;
        uint _11845;
        uint _11847;
        uint _11849;
        uint _11851;
        uint _11853;
        uint _11855;
        uint _11857;
        uint _11859;
        uint _11861;
        uint _11863;
        uint _11865;
        uint _1650 = 0u;
        uint _1652 = 0u;
        uint _1654 = 0u;
        uint _1656 = 0u;
        uint _1658 = 0u;
        uint _1660 = 0u;
        uint _1662 = 0u;
        uint _1664 = _683;
        uint _1666 = 0u;
        uint _1668 = 0u;
        uint _1670 = 0u;
        uint _1672 = 0u;
        uint _1674 = 0u;
        uint _1676 = 0u;
        uint _1678 = _683;
        uint _1680 = 0u;
        uint _1682 = 0u;
        uint _1684 = 0u;
        uint _1686 = 0u;
        uint _1688 = 1065353216u;
        uint _1691 = 1065353216u;
        uint _1693 = 1065353216u;
        uint _1695 = 0u;
        uint _1696 = 0u;
        uint _1698 = 1065353216u;
        uint _1700 = 1065353216u;
        uint _1702 = 1065353216u;
        uint _1704 = _806;
        uint _1706 = 1036831949u;
        uint _1709 = 0u;
        float _1711;
        float _1730;
        uint _1731;
        float _1732;
        float _1739;
        float _1740;
        float _1741;
        float _1742;
        bool _1744;
        float _1745;
        uint _1746;
        bool _1748;
        float _1749;
        uint _1750;
        float _1752;
        uint _1753;
        float _1763;
        float _1765;
        precise float _1766;
        bool _1770;
        float _1773;
        bool _1774;
        // Views the main uses, resolved once here; the translation
        // re-resolved them every step (see header).
        Texture3D<float4> tex3d_100_2784 = heap_tex3d(min(_44.Load(min((((_100 + 2784u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_100_1280 = heap_tex3d(min(_44.Load(min((((_100 + 1280u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_100_2560 = heap_tex3d(min(_44.Load(min((((_100 + 2560u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_100_2944 = heap_tex3d(min(_44.Load(min((((_100 + 2944u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_100_2656 = heap_tex3d(min(_44.Load(min((((_100 + 2656u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_100_832 = heap_tex3d(min(_44.Load(min((((_100 + 832u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_100_768 = heap_tex3d(min(_44.Load(min((((_100 + 768u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture2D<float4> tex2d_100_800 = heap_tex2d(min(_44.Load(min((((_100 + 800u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_100_1376 = heap_tex3d(min(_44.Load(min((((_100 + 1376u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture2D<float4> tex2d_100_2048 = heap_tex2d(min(_44.Load(min((((_100 + 2048u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture2D<float4> tex2d_100_1600 = heap_tex2d(min(_44.Load(min((((_100 + 1600u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture2D<float4> tex2d_100_1344 = heap_tex2d(min(_44.Load(min((((_100 + 1344u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture2D<float4> tex2d_100_2144 = heap_tex2d(min(_44.Load(min((((_100 + 2144u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture2D<float4> tex2d_100_640 = heap_tex2d(min(_44.Load(min((((_100 + 640u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture2DArray<float4> tex2darray_100_992 = heap_tex2darray(min(_44.Load(min((((_100 + 992u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture2DArray<float4> tex2darray_100_1152 = heap_tex2darray(min(_44.Load(min((((_100 + 1152u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture1D<float4> tex1d_100_2848 = heap_tex1d(min(_44.Load(min((((_100 + 2848u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_100_2528 = heap_tex3d(min(_44.Load(min((((_100 + 2528u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_100_3104 = heap_tex3d(min(_44.Load(min((((_100 + 3104u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture2D<float4> tex2d_100_2112 = heap_tex2d(min(_44.Load(min((((_100 + 2112u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_100_1120 = heap_tex3d(min(_44.Load(min((((_100 + 1120u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_100_1696 = heap_tex3d(min(_44.Load(min((((_100 + 1696u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        RWTexture3D<float4> rwtex3d_99_384 = heap_rwtex3d(min(_44.Load(min((((_99 + 384u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        RWTexture3D<float4> rwtex3d_99_352 = heap_rwtex3d(min(_44.Load(min((((_99 + 352u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Texture3D<float4> tex3d_100_1856 = heap_tex3d(min(_44.Load(min((((_100 + 1856u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        Buffer<float4> buf4_100_160 = heap_buf4(min(_44.Load(min((((_100 + 160u) >> 5u) << 2u), 2147483584u)), NULL_SLOT));
        uint _5489 = _44.Load(min((((_99 + 608u) >> 5u) << 2u), 2147483584u));
        bool _5491 = (_5489 >> 31u) != 0u;
        uint _5494 = _5491 ? (_5489 << 4u) : 0u;
        uint _5495 = min((_5491 ? HEAP_VIEW_SLOT : _5489), NULL_SLOT);
        ByteAddressBuffer bab_5495 = heap_bab(_5495);
        uint _5734 = _44.Load(min(((_99 >> 5u) << 2u), 2147483584u));
        bool _5736 = (_5734 >> 31u) != 0u;
        uint _5739 = min((_5736 ? HEAP_VIEW_SLOT : _5734), NULL_SLOT);
        uint _5750 = _5736 ? (_5734 << 4u) : _45.Load(min((min(_5734, 2097151u) << 2u), 2147483584u));
        ByteAddressBuffer bab_5739 = heap_bab(_5739);
        uint _7280 = _44.Load(min((((_100 + 192u) >> 5u) << 2u), 2147483584u));
        bool _7282 = (_7280 >> 31u) != 0u;
        uint _7285 = min((_7282 ? HEAP_VIEW_SLOT : _7280), NULL_SLOT);
        uint _7296 = _7282 ? (_7280 << 4u) : _45.Load(min((min(_7280, 2097151u) << 2u), 2147483584u));
        ByteAddressBuffer bab_7285 = heap_bab(_7285);
        uint _7383 = _44.Load(min((((_100 + 352u) >> 5u) << 2u), 2147483584u));
        bool _7385 = (_7383 >> 31u) != 0u;
        uint _7388 = min((_7385 ? HEAP_VIEW_SLOT : _7383), NULL_SLOT);
        uint _7399 = _7385 ? (_7383 << 4u) : _45.Load(min((min(_7383, 2097151u) << 2u), 2147483584u));
        ByteAddressBuffer bab_7388 = heap_bab(_7388);
        uint _7491 = _44.Load(min(((_99 >> 5u) << 2u), 2147483584u));
        bool _7493 = (_7491 >> 31u) != 0u;
        uint _7496 = min((_7493 ? HEAP_VIEW_SLOT : _7491), NULL_SLOT);
        uint _7507 = _7493 ? (_7491 << 4u) : _45.Load(min((min(_7491, 2097151u) << 2u), 2147483584u));
        ByteAddressBuffer bab_7496 = heap_bab(_7496);
        ByteAddressBuffer bab_1071 = heap_bab(_1071);
        ByteAddressBuffer bab_123 = heap_bab(_123);
        ByteAddressBuffer bab_190 = heap_bab(_190);
        ByteAddressBuffer bab_273 = heap_bab(_273);
        ByteAddressBuffer bab_742 = heap_bab(_742);
        ByteAddressBuffer bab_898 = heap_bab(_898);
        Texture2D<float4> tex2d_1489 = heap_tex2d(_1489);
        // Constants the loop reads every step, read once here; the
        // decompile re-read them each step (see header).
        uint ld_a0 = bab_898.Load(min((_897 + 80u), 2147483584u));
        uint ld_a1 = bab_898.Load(((min((_897 + 176u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a2 = bab_898.Load(((min((_897 + 176u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a3 = bab_898.Load(((min((_897 + 176u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a4 = bab_898.Load(((min((_897 + 192u), 2147483584u) >> 2u)) << 2u);
        uint ld_a5 = bab_898.Load(((min((_897 + 192u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a6 = bab_898.Load(((min((_897 + 224u), 2147483584u) >> 2u)) << 2u);
        uint ld_a7 = bab_898.Load(((min((_897 + 224u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a8 = bab_898.Load(((min((_897 + 224u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a9 = bab_123.Load(((min((_122 + 2592u), 2147483584u) >> 2u)) << 2u);
        uint ld_a10 = bab_123.Load(((min((_122 + 2592u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a11 = bab_123.Load(((min((_122 + 2592u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a12 = bab_123.Load(((min((_122 + 2592u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a13 = bab_123.Load(((min((_122 + 1152u), 2147483584u) >> 2u)) << 2u);
        uint ld_a14 = bab_123.Load(((min((_122 + 1152u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a15 = bab_123.Load(min((_122 + 1008u), 2147483584u));
        uint ld_a16 = bab_123.Load(((min((_122 + 656u), 2147483584u) >> 2u)) << 2u);
        uint ld_a17 = bab_123.Load(((min((_122 + 656u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a18 = bab_123.Load(((min((_122 + 656u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a19 = bab_123.Load(((min((_122 + 848u), 2147483584u) >> 2u)) << 2u);
        uint ld_a20 = bab_123.Load(((min((_122 + 848u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a21 = bab_123.Load(((min((_122 + 848u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a22 = bab_123.Load(((min((_122 + 944u), 2147483584u) >> 2u)) << 2u);
        uint ld_a23 = bab_123.Load(((min((_122 + 944u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a24 = bab_123.Load(((min((_122 + 944u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a25 = bab_123.Load(((min((_122 + 1952u), 2147483584u) >> 2u)) << 2u);
        uint ld_a26 = bab_123.Load(((min((_122 + 1952u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a27 = bab_123.Load(((min((_122 + 1952u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a28 = bab_273.Load(min((((1756u + _284) < _284) ? 1756u : (1756u + _284)), 2147483584u));
        uint ld_a29 = bab_123.Load(((min((_122 + 1968u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a30 = bab_123.Load(((min((_122 + 2624u), 2147483584u) >> 2u)) << 2u);
        uint ld_a31 = bab_123.Load(((min((_122 + 2624u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a32 = bab_123.Load(((min((_122 + 528u), 2147483584u) >> 2u)) << 2u);
        uint ld_a33 = bab_123.Load(((min((_122 + 528u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a34 = bab_123.Load(((min((_122 + 544u), 2147483584u) >> 2u)) << 2u);
        uint ld_a35 = bab_123.Load(((min((_122 + 544u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a36 = bab_123.Load(((min((_122 + 2672u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a37 = bab_123.Load(min((_122 + 2864u), 2147483584u));
        uint ld_a38 = bab_190.Load(min((((56u + _203) < _203) ? 56u : (56u + _203)), 2147483584u));
        uint ld_a39 = bab_123.Load(((min((_122 + 496u), 2147483584u) >> 2u)) << 2u);
        uint ld_a40 = bab_123.Load(((min((_122 + 496u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a41 = bab_123.Load(((min((_122 + 496u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a42 = bab_123.Load(((min((_122 + 496u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a43 = bab_123.Load(((min((_122 + 512u), 2147483584u) >> 2u)) << 2u);
        uint ld_a44 = bab_123.Load(((min((_122 + 512u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a45 = bab_123.Load(((min((_122 + 512u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a46 = bab_123.Load(((min((_122 + 512u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a47 = bab_123.Load(((min((_122 + 1056u), 2147483584u) >> 2u)) << 2u);
        uint ld_a48 = bab_123.Load(((min((_122 + 1056u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a49 = bab_123.Load(((min((_122 + 1056u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a50 = bab_123.Load(((min((_122 + 1072u), 2147483584u) >> 2u)) << 2u);
        uint ld_a51 = bab_123.Load(((min((_122 + 1072u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a52 = bab_123.Load(((min((_122 + 1072u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a53 = bab_123.Load(((min((_122 + 800u), 2147483584u) >> 2u)) << 2u);
        uint ld_a54 = bab_123.Load(((min((_122 + 800u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a55 = bab_123.Load(((min((_122 + 800u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a56 = bab_123.Load(((min((_122 + 896u), 2147483584u) >> 2u)) << 2u);
        uint ld_a57 = bab_123.Load(((min((_122 + 896u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a58 = bab_123.Load(((min((_122 + 896u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a59 = bab_123.Load(((min((_122 + 704u), 2147483584u) >> 2u)) << 2u);
        uint ld_a60 = bab_123.Load(((min((_122 + 704u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a61 = bab_123.Load(((min((_122 + 608u), 2147483584u) >> 2u)) << 2u);
        uint ld_a62 = bab_123.Load(((min((_122 + 608u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a63 = bab_123.Load(((min((_122 + 608u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a64 = bab_5495.Load(((min((_5494 + 528u), 2147483584u) >> 2u)) << 2u);
        uint ld_a65 = bab_5495.Load(((min((_5494 + 528u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a66 = bab_5495.Load(((min((_5494 + 528u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a67 = bab_5495.Load(((min((_5494 + 528u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a68 = bab_5495.Load(((min((_5494 + 544u), 2147483584u) >> 2u)) << 2u);
        uint ld_a69 = bab_5495.Load(((min((_5494 + 544u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a70 = bab_5495.Load(((min((_5494 + 544u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a71 = bab_5495.Load(((min((_5494 + 544u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a72 = bab_5495.Load(((min((_5494 + 560u), 2147483584u) >> 2u)) << 2u);
        uint ld_a73 = bab_5495.Load(((min((_5494 + 560u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a74 = bab_5495.Load(((min((_5494 + 560u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a75 = bab_5495.Load(((min((_5494 + 560u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a76 = bab_123.Load(((min((_122 + 1088u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a77 = bab_123.Load(((min((_122 + 1088u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a78 = bab_123.Load(((min((_122 + 2960u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a79 = bab_123.Load(((min((_122 + 2960u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a80 = bab_5495.Load(((min((_5494 + 48u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a81 = bab_742.Load(min((((1024u + _753) < _753) ? 1024u : (1024u + _753)), 2147483584u));
        uint ld_a82 = bab_7285.Load(min((((8u + _7296) < _7296) ? 8u : (8u + _7296)), 2147483584u));
        uint ld_a83 = bab_742.Load(min((((2004u + _753) < _753) ? 2004u : (2004u + _753)), 2147483584u));
        uint ld_a84 = bab_742.Load(min((((1996u + _753) < _753) ? 1996u : (1996u + _753)), 2147483584u));
        uint ld_a85 = bab_742.Load(min((((2000u + _753) < _753) ? 2000u : (2000u + _753)), 2147483584u));
        uint ld_a86 = bab_7388.Load(min((((144u + _7399) < _7399) ? 144u : (144u + _7399)), 2147483584u));
        uint ld_a87 = bab_7388.Load(min((((148u + _7399) < _7399) ? 148u : (148u + _7399)), 2147483584u));
        uint ld_a88 = bab_7388.Load(min((((152u + _7399) < _7399) ? 152u : (152u + _7399)), 2147483584u));
        uint ld_a89 = bab_7388.Load(min((((156u + _7399) < _7399) ? 156u : (156u + _7399)), 2147483584u));
        uint ld_a90 = bab_123.Load(((min((_122 + 1104u), 2147483584u) >> 2u)) << 2u);
        uint ld_a91 = bab_123.Load(((min((_122 + 1104u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a92 = bab_123.Load(((min((_122 + 1104u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a93 = bab_123.Load(((min((_122 + 1104u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a94 = bab_123.Load(((min((_122 + 2144u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a95 = bab_7496.Load(min((((332u + _7507) < _7507) ? 332u : (332u + _7507)), 2147483584u));
        uint ld_a96 = bab_7496.Load(min((((336u + _7507) < _7507) ? 336u : (336u + _7507)), 2147483584u));
        uint ld_a97 = bab_7496.Load(min((((328u + _7507) < _7507) ? 328u : (328u + _7507)), 2147483584u));
        uint ld_a98 = bab_7388.Load(min((((240u + _7399) < _7399) ? 240u : (240u + _7399)), 2147483584u));
        uint ld_a99 = bab_742.Load(min((((1028u + _753) < _753) ? 1028u : (1028u + _753)), 2147483584u));
        uint ld_a100 = bab_7285.Load(min(_7296, 2147483584u));
        uint ld_a101 = bab_742.Load(min((((1012u + _753) < _753) ? 1012u : (1012u + _753)), 2147483584u));
        uint ld_a102 = bab_123.Load(((min((_122 + 2576u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a103 = bab_123.Load(((min((_122 + 2368u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a104 = bab_123.Load(((min((_122 + 2368u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a105 = bab_123.Load(((min((_122 + 2080u), 2147483584u) >> 2u)) << 2u);
        uint ld_a106 = bab_123.Load(((min((_122 + 2080u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a107 = bab_123.Load(((min((_122 + 2080u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a108 = bab_123.Load(((min((_122 + 2096u), 2147483584u) >> 2u)) << 2u);
        uint ld_a109 = bab_123.Load(((min((_122 + 2096u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a110 = bab_123.Load(((min((_122 + 2096u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a111 = bab_123.Load(((min((_122 + 2176u), 2147483584u) >> 2u)) << 2u);
        uint ld_a112 = bab_123.Load(((min((_122 + 2176u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a113 = bab_123.Load(((min((_122 + 2176u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a114 = bab_123.Load(((min((_122 + 2224u), 2147483584u) >> 2u)) << 2u);
        uint ld_a115 = bab_123.Load(((min((_122 + 2224u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a116 = bab_123.Load(((min((_122 + 2224u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a117 = bab_123.Load(((min((_122 + 2224u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a118 = bab_123.Load(((min((_122 + 2240u), 2147483584u) >> 2u)) << 2u);
        uint ld_a119 = bab_123.Load(((min((_122 + 2240u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a120 = bab_123.Load(((min((_122 + 2240u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a121 = bab_123.Load(((min((_122 + 2240u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a122 = bab_123.Load(((min((_122 + 2208u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a123 = bab_123.Load(((min((_122 + 2256u), 2147483584u) >> 2u)) << 2u);
        uint ld_a124 = bab_123.Load(((min((_122 + 2256u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a125 = bab_123.Load(((min((_122 + 2256u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a126 = bab_123.Load(((min((_122 + 2256u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a127 = bab_123.Load(((min((_122 + 2192u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a128 = bab_123.Load(((min((_122 + 2192u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a129 = bab_123.Load(((min((_122 + 2192u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a130 = bab_123.Load(((min((_122 + 2880u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a131 = bab_123.Load(((min((_122 + 2880u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a132 = bab_123.Load(((min((_122 + 2880u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a133 = bab_273.Load(min((((1224u + _284) < _284) ? 1224u : (1224u + _284)), 2147483584u));
        uint ld_a134 = bab_123.Load(((min((_122 + 2464u), 2147483584u) >> 2u)) << 2u);
        uint ld_a135 = bab_123.Load(((min((_122 + 2464u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a136 = bab_123.Load(((min((_122 + 2464u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a137 = bab_123.Load(((min((_122 + 2464u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a138 = bab_123.Load(((min((_122 + 2480u), 2147483584u) >> 2u)) << 2u);
        uint ld_a139 = bab_123.Load(((min((_122 + 2480u), 2147483584u) >> 2u) + 1u) << 2u);
        uint ld_a140 = bab_123.Load(((min((_122 + 2480u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a141 = bab_123.Load(((min((_122 + 2480u), 2147483584u) >> 2u) + 3u) << 2u);
        uint ld_a142 = bab_123.Load(((min((_122 + 2496u), 2147483584u) >> 2u) + 2u) << 2u);
        uint ld_a143 = bab_123.Load(min((_122 + 2512u), 2147483584u));
        uint ld_a144 = bab_742.Load(min((((592u + _753) < _753) ? 592u : (592u + _753)), 2147483584u));
        uint ld_a145 = bab_742.Load(min((((596u + _753) < _753) ? 596u : (596u + _753)), 2147483584u));
        uint ld_a146 = bab_742.Load(min((((576u + _753) < _753) ? 576u : (576u + _753)), 2147483584u));
        for (;;)
        {
            _1711 = asfloat(_1664);
            precise float _1712 = _1128 - _1711;
            uint _1713 = asuint(_1712);
            float _1722 = (((1008981770u | _1713) & 2147483647u) == 0u) ? asfloat(1008981770u & _1713) : max(0.00999999977648258209228515625f, _1712);
            uint _1726 = _1706 | asuint(_1722);
            _1730 = ((_1726 & 2147483647u) == 0u) ? asfloat(_1726) : min(asfloat(_1706), _1722);
            _1731 = asuint(_1730);
            _1732 = mad(_1730, _1181, _1711);
            uint _1735 = asuint(_1732) | _1129;
            _1739 = ((_1735 & 2147483647u) == 0u) ? asfloat(_1735) : min(_1732, _1128);
            _1740 = mad(_1739, _601, _829);
            _1741 = mad(_1739, _600, _876);
            _1742 = mad(_1739, _602, _831);
            precise float _1743 = 0.001000000047497451305389404296875f * _1740;
            _1744 = _1740 == 0.0f;
            _1745 = _1744 ? 0.0f : _1743;
            _1746 = asuint(_1745);
            precise float _1747 = 0.001000000047497451305389404296875f * _1741;
            _1748 = _1741 == 0.0f;
            _1749 = _1748 ? 0.0f : _1747;
            _1750 = asuint(_1749);
            precise float _1751 = _807 + _1742;
            _1752 = mad(0.001000000047497451305389404296875f, _1742, _917);
            _1753 = asuint(_1752);
            precise float _1754 = _1740 - _771;
            precise float _1755 = _1741 - _762;
            precise float _1756 = _1754 * _1754;
            precise float _1758 = _1745 * _1745;
            precise float _1761 = 0.0500000007450580596923828125f + _917;
            _1763 = sqrt(mad(_1751, _1751, mad(_1755, _1755, _1756)));
            _1765 = sqrt(mad(_1752, _1752, mad(_1749, _1749, _1758)));
            _1766 = _1763 - _807;
            precise float _1767 = _1766 - _786;
            precise float _1768 = _1767 * _788;
            _1770 = _788 == 0.0f;
            _1773 = clamp(((_1767 == 0.0f) || _1770) ? 0.0f : _1768, 0.0f, 1.0f);
            _1774 = _1761 >= _1765;
            uint _1828;
            uint _1829;
            uint _1830;
            if (_1774)
            {
                precise float _1775 = _1765 - _917;
                float _1777 = rcp(_1765);
                float _1778 = _1745 * _1777;
                float _1782 = _1778;
                precise float _1790 = asfloat(ld_a0) - _917;
                float _1792 = min(_1775, 0.0500000007450580596923828125f);
                float _1803 = _1749 * _1777;
                float _1806 = _1803;
                float _1807 = _1752 * _1777;
                float _1810 = _1807;
                precise float _1811 = _917 + ((((asuint(_1775) & 2147483647u) > 2139095040u) || ((asuint(_1790) & 2147483647u) > 2139095040u)) ? min(_1792, _1790) : max(_1792, min(max(_1775, 0.0500000007450580596923828125f), _1790)));
                float _1812 = _1811 * _1806;
                float _1818 = _1811 * _1782;
                float _1823 = _1811 * _1810;
                _1828 = asuint(_1823);
                _1829 = asuint(_1812);
                _1830 = asuint(_1818);
            }
            else
            {
                _1828 = _1753;
                _1829 = _1750;
                _1830 = _1746;
            }
            precise float _1831 = _1111 * _1739;
            bool _1833 = _1739 == 0.0f;
            float _1836 = sqrt(((_1111 == 0.0f) || _1833) ? 0.0f : _1831);
            float _1837 = asfloat(_1830);
            float _1838 = _1251 * _1837;
            float _1842 = asfloat(_1829);
            float4 _1861 = tex3d_100_2784.SampleLevel(_55, float3(_528, _511, _1836), 0.0f);
            float _1863 = _1861.x;
            float _1864 = _1861.y;
            float _1865 = _1861.z;
            float4 _1880 = tex3d_100_1280.SampleLevel(_55, float3(_528, _511, _1836), 0.0f);
            float _1882 = _1880.x;
            float _1883 = _1880.y;
            float _1884 = _1880.z;
            float _1885 = asfloat(_1828);
            float _1886 = mad(_1252, _1885, mad(_1250, _1842, _1838));
            float4 _1900 = tex3d_100_2560.SampleLevel(_55, float3(_528, _511, _1836), 0.0f);
            float _1902 = _1900.x;
            float _1903 = _1900.y;
            float _1904 = _1900.z;
            float4 _1919 = tex3d_100_2944.SampleLevel(_55, float3(_528, _511, _1836), 0.0f);
            float _1921 = _1919.x;
            float _1922 = _1919.y;
            float _1923 = _1919.z;
            float4 _1938 = tex3d_100_2656.SampleLevel(_55, float3(_528, _511, _1836), 0.0f);
            float _1943 = (-0.0f) - _1886;
            float _1944 = mad(_1943, _1251, _1837);
            float _1945 = mad(_1943, _1250, _1842);
            float _1946 = mad(_1943, _1252, _1885);
            float _1948 = _1944 * _1944;
            precise float _1951 = 1.0f - _917;
            uint _1955 = min((_897 + 176u), 2147483584u) >> 2u;
            float4 _1966 = asfloat(uint4(_793, ld_a1, ld_a2, ld_a3));
            float _1968 = _1966.z;
            float _1969 = _1966.w;
            uint _1972 = min((_897 + 192u), 2147483584u) >> 2u;
            float2 _1979 = asfloat(uint2(ld_a4, ld_a5));
            float _1980 = _1979.x;
            uint _1984 = min((_897 + 224u), 2147483584u) >> 2u;
            float3 _1994 = asfloat(uint3(ld_a6, ld_a7, ld_a8));
            float _1995 = _1994.x;
            uint _1999 = (0.0f < _1886) ? 1065353216u : 0u;
            float _2000 = _1951 + sqrt(mad(_1946, _1946, mad(_1945, _1945, _1948)));
            float _2001 = clamp(_2000, 0.0f, 1.0f);
            uint _2002 = asuint(_2001);
            float _2010 = (((_1999 | _2002) & 2147483647u) == 0u) ? asfloat(_1999 & _2002) : max(asfloat(_1999), _2001);
            precise float _2011 = _1995 * _1739;
            float _2015 = clamp(((_1995 == 0.0f) || _1833) ? 0.0f : _2011, 0.0f, 1.0f);
            precise float _2016 = _1968 - _2015;
            precise float _2017 = _1969 * _2016;
            float _2021 = ((_1969 == 0.0f) || (_2016 == 0.0f)) ? 0.0f : _2017;
            precise float _2022 = _1863 * _1509;
            precise float _2027 = _1864 * _1509;
            precise float _2031 = _1865 * _1509;
            float _2035 = _1882 * _1634;
            float _2040 = _1883 * _1634;
            float _2044 = _1884 * _1634;
            bool _2048 = _1968 > _2015;
            precise float _2049 = _2021 + _2015;
            precise float _2051 = _1968 * _2015;
            float _2056 = _2048 ? (((_1968 == 0.0f) || (_2015 == 0.0f)) ? 0.0f : _2051) : _2015;
            precise float _2057 = 1.0f / (_2048 ? _2049 : _2021);
            float _2058 = _2048 ? _2057 : _2021;
            precise float _2059 = _2056 * _2058;
            float _2064 = _2048 ? (((_2056 == 0.0f) || (_2058 == 0.0f)) ? 0.0f : _2059) : _2015;
            bool _2065 = !_2048;
            precise float _2066 = 1.00000095367431640625f - _2064;
            precise float _2070 = 1.0f - _1968;
            float _2071 = _2065 ? _2070 : _1882;
            precise float _2072 = (-1.0f) + _2064;
            float _2073 = _2065 ? _2072 : _2064;
            precise float _2074 = (_2065 ? _2066 : asfloat(_1709)) - _2058;
            precise float _2076 = _2071 * _2073;
            precise float _2082 = 1.0f / (_2065 ? _2074 : _2058);
            float _2085 = _2065 ? mad(_2065 ? (((_2071 == 0.0f) || (_2073 == 0.0f)) ? 0.0f : _2076) : _2064, _2065 ? _2082 : _2058, 1.0f) : _2064;
            float _2087 = (_2035) + (_2022);
            float _2088 = (_2044) + (_2031);
            float _2089 = (_2040) + (_2027);
            precise float _2095 = _1966.y + (-1.0f);
            float _2098 = mad(_2087, _2010, _1938.x);
            float _2099 = mad(_2089, _2010, _1938.y);
            float _2100 = mad(_2088, _2010, _1938.z);
            float _2101 = mad(_2095, clamp(((asuint(_2085) & 2147483647u) == 0u) ? _2085 : max(_2085, _2085), 0.0f, 1.0f), 1.0f);
            precise float _2104 = 9.9999997473787516355514526367188e-05f * _2101;
            float _2107 = (_2101 == 0.0f) ? 0.0f : _2104;
            uint _2112 = min((_122 + 2592u), 2147483584u) >> 2u;
            float4 _2125 = asfloat(uint4(ld_a9, ld_a10, ld_a11, ld_a12));
            float _2126 = _2125.x;
            float _2127 = _2125.y;
            float _2128 = _2125.z;
            float _2129 = _2125.w;
            uint _2133 = min((_122 + 1152u), 2147483584u) >> 2u;
            float2 _2140 = asfloat(uint2(ld_a13, ld_a14));
            float _2141 = _2140.x;
            precise float _2143 = _1979.y - _1980;
            float _2144 = _2126 * _2098;
            float _2148 = _2144;
            float _2149 = _2127 * _2099;
            float _2153 = _2149;
            float _2154 = _2128 * _2100;
            float _2158 = _2154;
            float _2159 = mad(_2143, clamp(mad(_1763, _1994.y, _1994.z), 0.0f, 1.0f), _1980);
            precise float _2160 = _2107 * _2159;
            float _2164 = ((_2107 == 0.0f) || (_2159 == 0.0f)) ? 0.0f : _2160;
            precise float _2165 = _2164 * _1902;
            bool _2166 = _2164 == 0.0f;
            float _2169 = (_2166 || (_1902 == 0.0f)) ? 0.0f : _2165;
            uint _2170 = asuint(_2169);
            precise float _2171 = _2164 * _1903;
            float _2174 = (_2166 || (_1903 == 0.0f)) ? 0.0f : _2171;
            uint _2175 = asuint(_2174);
            precise float _2176 = _2164 * _1904;
            float _2179 = (_2166 || (_1904 == 0.0f)) ? 0.0f : _2176;
            uint _2180 = asuint(_2179);
            precise float _2181 = _2164 * _1921;
            float _2184 = _2181;
            precise float _2186 = _2164 * _1922;
            float _2189 = _2186;
            precise float _2191 = _2164 * _1923;
            float _2194 = _2191;
            float _2196 = _2158 * _2164;
            float _2199 = _2196;
            float _2206 = (((_2170 | _2175) & 2147483647u) == 0u) ? asfloat(_2170 & _2175) : max(_2169, _2174);
            uint _2208 = asuint(_2206);
            float _2214 = (((_2208 | _2180) & 2147483647u) == 0u) ? asfloat(_2208 & _2180) : max(_2206, _2179);
            float _2216 = _2148 * _2164;
            float _2219 = _2216;
            float _2220 = _2153 * _2164;
            float _2223 = _2220;
            precise float _2224 = _2141 * _2214;
            uint _3493;
            uint _3494;
            uint _3495;
            uint _3496;
            uint _3497;
            uint _3498;
            uint _3499;
            uint _3500;
            uint _3501;
            uint _3502;
            uint _3503;
            uint _3504;
            uint _3505;
            uint _3506;
            uint _3507;
            if ((_1338 > _1773) ? (!(0.0f < _1773)) : true)
            {
                _3493 = asuint(_2184);
                _3494 = asuint(_2189);
                _3495 = asuint(_2194);
                _3496 = 0u;
                _3497 = 0u;
                _3498 = 0u;
                _3499 = 0u;
                _3500 = 0u;
                _3501 = 0u;
                _3502 = 0u;
                _3503 = asuint(_2214);
                _3504 = 0u;
                _3505 = 0u;
                _3506 = 0u;
                _3507 = 0u;
            }
            else
            {
                float _2237 = asfloat(ld_a15);
                float4 _2255 = tex3d_100_832.SampleLevel(_56, float3(mad(_2237, _1741, 0.5f), mad(_2237, _1740, 0.5f), _1773), 0.0f);
                float _2257 = _2255.x;
                float _2258 = _2255.y;
                float _2259 = _2255.z;
                float _2260 = _2255.w;
                bool _2261 = 0.0f < _2258;
                bool _2262 = 0.0f < _2257;
                bool _2263 = 0.0f < _2259;
                bool _2264 = 0.0f < _2260;
                uint _3326;
                if (_2264 ? false : (_2263 ? false : (_2262 ? false : (!_2261))))
                {
                    _3326 = 0u;
                }
                else
                {
                    precise float _2269 = _726 + _1740;
                    precise float _2270 = _725 + _1741;
                    precise float _2271 = _727 + _1742;
                    precise float _2272 = _2269 * _2269;
                    uint _2278 = min((_122 + 2624u), 2147483584u) >> 2u;
                    float3 _2288 = asfloat(uint3(ld_a30, ld_a31, bab_123.Load((_2278 + 2u) << 2u)));
                    float _2291 = _2288.z;
                    float _2292 = sqrt(mad(_2271, _2271, mad(_2270, _2270, _2272)));
                    precise float _2293 = 32.0f * _1773;
                    float _2297 = clamp((_1773 == 0.0f) ? 0.0f : _2293, 0.0f, 1.0f);
                    precise float _2298 = _2297 * _2257;
                    bool _2299 = _2297 == 0.0f;
                    float _2302 = (_2299 || (_2257 == 0.0f)) ? 0.0f : _2298;
                    precise float _2303 = _2297 * _2258;
                    float _2306 = (_2299 || (_2258 == 0.0f)) ? 0.0f : _2303;
                    precise float _2307 = _2297 * _2259;
                    float _2310 = (_2299 || (_2259 == 0.0f)) ? 0.0f : _2307;
                    precise float _2311 = _2297 * _2260;
                    float _2314 = (_2299 || (_2260 == 0.0f)) ? 0.0f : _2311;
                    float _2316 = clamp(mad(_2292, _2288.x, _2288.y), 0.0f, 1.0f);
                    bool _2317 = 0.0f < _2316;
                    uint _2398;
                    uint _2399;
                    if (_2317 ? false : true)
                    {
                        _2398 = 0u;
                        _2399 = 0u;
                    }
                    else
                    {
                        precise float _2322 = _2310 + _2314;
                        float4 _2338 = tex3d_100_768.SampleLevel(_57, float3(mad(_2291, _1741, _1270), mad(_2291, _1740, _1271), mad(_2291, _1742, _1272)), 0.0f);
                        precise float _2342 = _2302 + _2306;
                        precise float _2343 = _2342 + _2322;
                        precise float _2344 = 1.0f / _2343;
                        uint _2348 = min((_122 + 2608u), 2147483584u) >> 2u;
                        float4 _2361 = asfloat(uint4(bab_123.Load((_2348) << 2u), bab_123.Load((_2348 + 1u) << 2u), bab_123.Load((_2348 + 2u) << 2u), bab_123.Load((_2348 + 3u) << 2u)));
                        float _2363 = _2361.y;
                        precise float _2366 = _2363 * _2306;
                        float _2373 = mad(_2361.z, _2310, mad(_2361.w, _2314, mad(_2361.x, _2302, ((_2363 == 0.0f) || (_2306 == 0.0f)) ? 0.0f : _2366)));
                        precise float _2374 = _2373 * _2344;
                        float _2378 = ((_2373 == 0.0f) || (_2344 == 0.0f)) ? 0.0f : _2374;
                        precise float _2379 = _2378 * _2316;
                        float _2383 = ((_2378 == 0.0f) || (_2316 == 0.0f)) ? 0.0f : _2379;
                        precise float _2384 = (-0.5f) + _2338.x;
                        precise float _2386 = (-0.5f) + _2338.y;
                        precise float _2387 = _2384 * _2383;
                        bool _2389 = _2383 == 0.0f;
                        precise float _2393 = _2386 * _2383;
                        _2398 = asuint(((_2386 == 0.0f) || _2389) ? 0.0f : _2393);
                        _2399 = asuint(((_2384 == 0.0f) || _2389) ? 0.0f : _2387);
                    }
                    bool _2403 = _2317 ? false : (_2264 || (_2263 || (_2262 || _2261)));
                    float _2406 = asfloat(_2403 ? 0u : _2399);
                    precise float _2407 = _2406 + _1742;
                    precise float _2409 = asfloat(_2403 ? 0u : _2398) + _1740;
                    precise float _2410 = _2406 + _1741;
                    uint _2414 = min((_122 + 1968u), 2147483584u) >> 2u;
                    float3 _2424 = asfloat(uint3(bab_123.Load((_2414) << 2u), bab_123.Load((_2414 + 1u) << 2u), bab_123.Load((_2414 + 2u) << 2u)));
                    uint _2431 = min((_122 + 1984u), 2147483584u) >> 2u;
                    float3 _2441 = asfloat(uint3(bab_123.Load((_2431) << 2u), bab_123.Load((_2431 + 1u) << 2u), bab_123.Load((_2431 + 2u) << 2u)));
                    float _2445 = _158.x;
                    float _2446 = _158.y;
                    float _2447 = _158.z;
                    float4 _2468 = tex3d_100_768.SampleLevel(_58, float3(mad(_2446, _2410, _2441.x), mad(_2446, _2409, _2441.y), mad(_2446, _2407, _2441.z)), 0.0f);
                    float4 _2472 = tex3d_100_768.SampleLevel(_58, float3(mad(_2445, _2410, _2424.x), mad(_2445, _2409, _2424.y), mad(_2445, _2407, _2424.z)), 0.0f);
                    uint _2506;
                    uint _2507;
                    if ((_2292 < abs(_1108)) ? false : true)
                    {
                        _2506 = 1056964608u;
                        _2507 = 1056964608u;
                    }
                    else
                    {
                        uint _2482 = min((_122 + 2000u), 2147483584u) >> 2u;
                        float3 _2492 = asfloat(uint3(bab_123.Load((_2482) << 2u), bab_123.Load((_2482 + 1u) << 2u), bab_123.Load((_2482 + 2u) << 2u)));
                        float4 _2500 = tex3d_100_768.SampleLevel(_58, float3(mad(_2447, _2410, _2492.x), mad(_2447, _2409, _2492.y), mad(_2447, _2407, _2492.z)), 0.0f);
                        _2506 = asuint(_2500.x);
                        _2507 = asuint(_2500.y);
                    }
                    float _2508 = mad(_2472.x, 2.0f, -1.0f);
                    float _2509 = mad(_2468.x, 2.0f, -1.0f);
                    float _2511 = mad(asfloat(_2506), 2.0f, -1.0f);
                    float _2512 = mad(_2472.y, 2.0f, -1.0f);
                    float _2513 = mad(_2468.y, 2.0f, -1.0f);
                    float _2515 = mad(asfloat(_2507), 2.0f, -1.0f);
                    uint _2716;
                    if ((0.0f < _2302) ? false : true)
                    {
                        _2716 = 0u;
                    }
                    else
                    {
                        uint _2521 = min((_122 + 2384u), 2147483584u) >> 2u;
                        float4 _2534 = asfloat(uint4(bab_123.Load((_2521) << 2u), bab_123.Load((_2521 + 1u) << 2u), bab_123.Load((_2521 + 2u) << 2u), bab_123.Load((_2521 + 3u) << 2u)));
                        float _2537 = _2534.z;
                        uint _2542 = min((_122 + 2976u), 2147483584u) >> 2u;
                        float4 _2555 = asfloat(uint4(bab_123.Load((_2542) << 2u), bab_123.Load((_2542 + 1u) << 2u), bab_123.Load((_2542 + 2u) << 2u), bab_123.Load((_2542 + 3u) << 2u)));
                        float _2556 = _2555.x;
                        float _2557 = _2555.y;
                        float _2558 = _2555.z;
                        float _2559 = _2555.w;
                        uint _2563 = min((_122 + 2992u), 2147483584u) >> 2u;
                        float4 _2576 = asfloat(uint4(bab_123.Load((_2563) << 2u), bab_123.Load((_2563 + 1u) << 2u), bab_123.Load((_2563 + 2u) << 2u), bab_123.Load((_2563 + 3u) << 2u)));
                        uint _2584 = min((_122 + 3008u), 2147483584u) >> 2u;
                        float4 _2594 = asfloat(uint4(bab_123.Load((_2584) << 2u), _793, bab_123.Load((_2584 + 2u) << 2u), bab_123.Load((_2584 + 3u) << 2u)));
                        float _2595 = _2594.x;
                        uint _2601 = min((_122 + 3024u), 2147483584u) >> 2u;
                        float4 _2614 = asfloat(uint4(bab_123.Load((_2601) << 2u), bab_123.Load((_2601 + 1u) << 2u), bab_123.Load((_2601 + 2u) << 2u), bab_123.Load((_2601 + 3u) << 2u)));
                        float _2615 = _2614.x;
                        float _2616 = _2614.y;
                        float _2617 = _2614.z;
                        float _2618 = _2614.w;
                        uint _2622 = min((_122 + 3040u), 2147483584u) >> 2u;
                        float4 _2635 = asfloat(uint4(bab_123.Load((_2622) << 2u), bab_123.Load((_2622 + 1u) << 2u), bab_123.Load((_2622 + 2u) << 2u), bab_123.Load((_2622 + 3u) << 2u)));
                        precise float _2640 = _2534.w - _2537;
                        precise float _2641 = _2616 * _2509;
                        precise float _2646 = _2576.y - _2557;
                        float _2648 = clamp(mad(_1773, _2594.w, _2594.z), 0.0f, 1.0f);
                        precise float _2649 = _2576.x - _2556;
                        precise float _2650 = _2615 * _2508;
                        float _2655 = mad(_2635.y, _2513, ((_2616 == 0.0f) || (_2509 == 0.0f)) ? 0.0f : _2641);
                        precise float _2656 = _2617 * _2511;
                        float _2661 = mad(_2646, _2648, _2557);
                        precise float _2662 = _2576.z - _2558;
                        precise float _2665 = _2635.w - _2618;
                        precise float _2666 = _2655 * _2661;
                        precise float _2672 = _2576.w - _2559;
                        precise float _2676 = _2595 * _2302;
                        float _2681 = clamp(((_2595 == 0.0f) || (_2302 == 0.0f)) ? 0.0f : _2676, 0.0f, 1.0f);
                        float _2682 = mad(_2672, _2648, _2559);
                        precise float _2684 = _2682 * _2681;
                        float _2688 = ((_2682 == 0.0f) || (_2681 == 0.0f)) ? 0.0f : _2684;
                        precise float _2689 = mad(_2665, _2302, _2618) + mad(mad(_2635.z, _2515, ((_2617 == 0.0f) || (_2511 == 0.0f)) ? 0.0f : _2656), mad(_2662, _2648, _2558), mad(mad(_2635.x, _2512, ((_2615 == 0.0f) || (_2508 == 0.0f)) ? 0.0f : _2650), mad(_2649, _2648, _2556), ((_2655 == 0.0f) || (_2661 == 0.0f)) ? 0.0f : _2666));
                        precise float _2690 = _2688 * _2689;
                        float _2694 = ((_2688 == 0.0f) || (_2689 == 0.0f)) ? 0.0f : _2690;
                        float _2699 = ((asuint(_2694) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _2694);
                        precise float _2700 = _2302 - _2699;
                        float _2704 = mad(_2640, clamp(mad(abs(_2700), _2534.y, _2534.x), 0.0f, 1.0f), _2537);
                        precise float _2705 = _2704 * _2699;
                        float _2709 = ((_2704 == 0.0f) || (_2699 == 0.0f)) ? 0.0f : _2705;
                        _2716 = asuint(((asuint(_2709) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _2709));
                    }
                    uint _2920;
                    if ((0.0f < _2306) ? false : true)
                    {
                        _2920 = _2716;
                    }
                    else
                    {
                        uint _2721 = min((_122 + 2384u), 2147483584u) >> 2u;
                        float4 _2734 = asfloat(uint4(bab_123.Load((_2721) << 2u), bab_123.Load((_2721 + 1u) << 2u), bab_123.Load((_2721 + 2u) << 2u), bab_123.Load((_2721 + 3u) << 2u)));
                        float _2737 = _2734.z;
                        uint _2742 = min((_122 + 3088u), 2147483584u) >> 2u;
                        float4 _2755 = asfloat(uint4(bab_123.Load((_2742) << 2u), bab_123.Load((_2742 + 1u) << 2u), bab_123.Load((_2742 + 2u) << 2u), bab_123.Load((_2742 + 3u) << 2u)));
                        float _2756 = _2755.x;
                        float _2757 = _2755.y;
                        float _2758 = _2755.z;
                        float _2759 = _2755.w;
                        uint _2763 = min((_122 + 3104u), 2147483584u) >> 2u;
                        float4 _2776 = asfloat(uint4(bab_123.Load((_2763) << 2u), bab_123.Load((_2763 + 1u) << 2u), bab_123.Load((_2763 + 2u) << 2u), bab_123.Load((_2763 + 3u) << 2u)));
                        uint _2784 = min((_122 + 3120u), 2147483584u) >> 2u;
                        float4 _2794 = asfloat(uint4(bab_123.Load((_2784) << 2u), _793, bab_123.Load((_2784 + 2u) << 2u), bab_123.Load((_2784 + 3u) << 2u)));
                        float _2795 = _2794.x;
                        uint _2801 = min((_122 + 3136u), 2147483584u) >> 2u;
                        float4 _2814 = asfloat(uint4(bab_123.Load((_2801) << 2u), bab_123.Load((_2801 + 1u) << 2u), bab_123.Load((_2801 + 2u) << 2u), bab_123.Load((_2801 + 3u) << 2u)));
                        float _2815 = _2814.x;
                        float _2816 = _2814.y;
                        float _2817 = _2814.z;
                        float _2818 = _2814.w;
                        uint _2822 = min((_122 + 3152u), 2147483584u) >> 2u;
                        float4 _2835 = asfloat(uint4(bab_123.Load((_2822) << 2u), bab_123.Load((_2822 + 1u) << 2u), bab_123.Load((_2822 + 2u) << 2u), bab_123.Load((_2822 + 3u) << 2u)));
                        precise float _2840 = _2734.w - _2737;
                        precise float _2841 = _2816 * _2509;
                        precise float _2846 = _2776.y - _2757;
                        float _2848 = clamp(mad(_1773, _2794.w, _2794.z), 0.0f, 1.0f);
                        precise float _2849 = _2776.x - _2756;
                        precise float _2850 = _2815 * _2508;
                        float _2855 = mad(_2835.y, _2513, ((_2816 == 0.0f) || (_2509 == 0.0f)) ? 0.0f : _2841);
                        precise float _2856 = _2817 * _2511;
                        float _2861 = mad(_2846, _2848, _2757);
                        precise float _2862 = _2776.z - _2758;
                        precise float _2865 = _2835.w - _2818;
                        precise float _2866 = _2855 * _2861;
                        precise float _2872 = _2776.w - _2759;
                        precise float _2876 = _2795 * _2306;
                        float _2881 = clamp(((_2795 == 0.0f) || (_2306 == 0.0f)) ? 0.0f : _2876, 0.0f, 1.0f);
                        float _2882 = mad(_2872, _2848, _2759);
                        precise float _2884 = _2882 * _2881;
                        float _2888 = ((_2882 == 0.0f) || (_2881 == 0.0f)) ? 0.0f : _2884;
                        precise float _2889 = mad(_2865, _2306, _2818) + mad(mad(_2835.z, _2515, ((_2817 == 0.0f) || (_2511 == 0.0f)) ? 0.0f : _2856), mad(_2862, _2848, _2758), mad(mad(_2835.x, _2512, ((_2815 == 0.0f) || (_2508 == 0.0f)) ? 0.0f : _2850), mad(_2849, _2848, _2756), ((_2855 == 0.0f) || (_2861 == 0.0f)) ? 0.0f : _2866));
                        precise float _2890 = _2888 * _2889;
                        float _2894 = ((_2888 == 0.0f) || (_2889 == 0.0f)) ? 0.0f : _2890;
                        float _2899 = ((asuint(_2894) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _2894);
                        precise float _2900 = _2306 - _2899;
                        float _2904 = mad(_2840, clamp(mad(abs(_2900), _2734.y, _2734.x), 0.0f, 1.0f), _2737);
                        precise float _2905 = _2904 * _2899;
                        float _2909 = ((_2904 == 0.0f) || (_2899 == 0.0f)) ? 0.0f : _2905;
                        uint _2910 = asuint(_2909);
                        _2920 = asuint((((_2716 | _2910) & 2147483647u) == 0u) ? asfloat(_2716 & _2910) : max(asfloat(_2716), _2909));
                    }
                    uint _3122;
                    if ((0.0f < _2310) ? false : true)
                    {
                        _3122 = _2920;
                    }
                    else
                    {
                        uint _2925 = min((_122 + 2384u), 2147483584u) >> 2u;
                        float4 _2938 = asfloat(uint4(bab_123.Load((_2925) << 2u), bab_123.Load((_2925 + 1u) << 2u), bab_123.Load((_2925 + 2u) << 2u), bab_123.Load((_2925 + 3u) << 2u)));
                        float _2941 = _2938.z;
                        uint _2945 = min((_122 + 3200u), 2147483584u) >> 2u;
                        float4 _2958 = asfloat(uint4(bab_123.Load((_2945) << 2u), bab_123.Load((_2945 + 1u) << 2u), bab_123.Load((_2945 + 2u) << 2u), bab_123.Load((_2945 + 3u) << 2u)));
                        float _2959 = _2958.x;
                        float _2960 = _2958.y;
                        float _2961 = _2958.z;
                        float _2962 = _2958.w;
                        uint _2966 = min((_122 + 3216u), 2147483584u) >> 2u;
                        float4 _2979 = asfloat(uint4(bab_123.Load((_2966) << 2u), bab_123.Load((_2966 + 1u) << 2u), bab_123.Load((_2966 + 2u) << 2u), bab_123.Load((_2966 + 3u) << 2u)));
                        uint _2986 = min((_122 + 3232u), 2147483584u) >> 2u;
                        float4 _2996 = asfloat(uint4(bab_123.Load((_2986) << 2u), _793, bab_123.Load((_2986 + 2u) << 2u), bab_123.Load((_2986 + 3u) << 2u)));
                        float _2997 = _2996.x;
                        uint _3003 = min((_122 + 3248u), 2147483584u) >> 2u;
                        float4 _3016 = asfloat(uint4(bab_123.Load((_3003) << 2u), bab_123.Load((_3003 + 1u) << 2u), bab_123.Load((_3003 + 2u) << 2u), bab_123.Load((_3003 + 3u) << 2u)));
                        float _3017 = _3016.x;
                        float _3018 = _3016.y;
                        float _3019 = _3016.z;
                        float _3020 = _3016.w;
                        uint _3024 = min((_122 + 3264u), 2147483584u) >> 2u;
                        float4 _3037 = asfloat(uint4(bab_123.Load((_3024) << 2u), bab_123.Load((_3024 + 1u) << 2u), bab_123.Load((_3024 + 2u) << 2u), bab_123.Load((_3024 + 3u) << 2u)));
                        precise float _3042 = _2938.w - _2941;
                        precise float _3043 = _3018 * _2509;
                        precise float _3048 = _2979.y - _2960;
                        float _3050 = clamp(mad(_1773, _2996.w, _2996.z), 0.0f, 1.0f);
                        precise float _3051 = _2979.x - _2959;
                        precise float _3052 = _3017 * _2508;
                        float _3057 = mad(_3037.y, _2513, ((_3018 == 0.0f) || (_2509 == 0.0f)) ? 0.0f : _3043);
                        precise float _3058 = _3019 * _2511;
                        float _3063 = mad(_3048, _3050, _2960);
                        precise float _3064 = _2979.z - _2961;
                        precise float _3067 = _3037.w - _3020;
                        precise float _3068 = _3057 * _3063;
                        precise float _3074 = _2979.w - _2962;
                        precise float _3078 = _2997 * _2310;
                        float _3083 = clamp(((_2997 == 0.0f) || (_2310 == 0.0f)) ? 0.0f : _3078, 0.0f, 1.0f);
                        float _3084 = mad(_3074, _3050, _2962);
                        precise float _3086 = _3084 * _3083;
                        float _3090 = ((_3084 == 0.0f) || (_3083 == 0.0f)) ? 0.0f : _3086;
                        precise float _3091 = mad(_3067, _2310, _3020) + mad(mad(_3037.z, _2515, ((_3019 == 0.0f) || (_2511 == 0.0f)) ? 0.0f : _3058), mad(_3064, _3050, _2961), mad(mad(_3037.x, _2512, ((_3017 == 0.0f) || (_2508 == 0.0f)) ? 0.0f : _3052), mad(_3051, _3050, _2959), ((_3057 == 0.0f) || (_3063 == 0.0f)) ? 0.0f : _3068));
                        precise float _3092 = _3090 * _3091;
                        float _3096 = ((_3090 == 0.0f) || (_3091 == 0.0f)) ? 0.0f : _3092;
                        float _3101 = ((asuint(_3096) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _3096);
                        precise float _3102 = _2310 - _3101;
                        float _3106 = mad(_3042, clamp(mad(abs(_3102), _2938.y, _2938.x), 0.0f, 1.0f), _2941);
                        precise float _3107 = _3106 * _3101;
                        float _3111 = ((_3106 == 0.0f) || (_3101 == 0.0f)) ? 0.0f : _3107;
                        uint _3112 = asuint(_3111);
                        _3122 = asuint((((_2920 | _3112) & 2147483647u) == 0u) ? asfloat(_2920 & _3112) : max(asfloat(_2920), _3111));
                    }
                    uint _12036;
                    if ((0.0f < _2314) ? false : true)
                    {
                        _12036 = _3122;
                    }
                    else
                    {
                        uint _3127 = min((_122 + 2384u), 2147483584u) >> 2u;
                        float4 _3140 = asfloat(uint4(bab_123.Load((_3127) << 2u), bab_123.Load((_3127 + 1u) << 2u), bab_123.Load((_3127 + 2u) << 2u), bab_123.Load((_3127 + 3u) << 2u)));
                        float _3143 = _3140.z;
                        uint _3148 = min((_122 + 3312u), 2147483584u) >> 2u;
                        float4 _3161 = asfloat(uint4(bab_123.Load((_3148) << 2u), bab_123.Load((_3148 + 1u) << 2u), bab_123.Load((_3148 + 2u) << 2u), bab_123.Load((_3148 + 3u) << 2u)));
                        float _3162 = _3161.x;
                        float _3163 = _3161.y;
                        float _3164 = _3161.z;
                        float _3165 = _3161.w;
                        uint _3169 = min((_122 + 3328u), 2147483584u) >> 2u;
                        float4 _3182 = asfloat(uint4(bab_123.Load((_3169) << 2u), bab_123.Load((_3169 + 1u) << 2u), bab_123.Load((_3169 + 2u) << 2u), bab_123.Load((_3169 + 3u) << 2u)));
                        uint _3190 = min((_122 + 3344u), 2147483584u) >> 2u;
                        float4 _3200 = asfloat(uint4(bab_123.Load((_3190) << 2u), _793, bab_123.Load((_3190 + 2u) << 2u), bab_123.Load((_3190 + 3u) << 2u)));
                        float _3201 = _3200.x;
                        uint _3207 = min((_122 + 3360u), 2147483584u) >> 2u;
                        float4 _3220 = asfloat(uint4(bab_123.Load((_3207) << 2u), bab_123.Load((_3207 + 1u) << 2u), bab_123.Load((_3207 + 2u) << 2u), bab_123.Load((_3207 + 3u) << 2u)));
                        float _3221 = _3220.x;
                        float _3222 = _3220.y;
                        float _3223 = _3220.z;
                        float _3224 = _3220.w;
                        uint _3228 = min((_122 + 3376u), 2147483584u) >> 2u;
                        float4 _3241 = asfloat(uint4(bab_123.Load((_3228) << 2u), bab_123.Load((_3228 + 1u) << 2u), bab_123.Load((_3228 + 2u) << 2u), bab_123.Load((_3228 + 3u) << 2u)));
                        precise float _3246 = _3140.w - _3143;
                        precise float _3247 = _3222 * _2509;
                        precise float _3252 = _3182.y - _3163;
                        float _3254 = clamp(mad(_1773, _3200.w, _3200.z), 0.0f, 1.0f);
                        precise float _3255 = _3182.x - _3162;
                        precise float _3256 = _3221 * _2508;
                        float _3261 = mad(_3241.y, _2513, ((_3222 == 0.0f) || (_2509 == 0.0f)) ? 0.0f : _3247);
                        precise float _3262 = _3223 * _2511;
                        float _3267 = mad(_3252, _3254, _3163);
                        precise float _3268 = _3182.z - _3164;
                        precise float _3272 = _3261 * _3267;
                        precise float _3277 = _3182.w - _3165;
                        precise float _3278 = _3241.w - _3224;
                        precise float _3280 = _3201 * _2314;
                        float _3285 = clamp(((_3201 == 0.0f) || (_2314 == 0.0f)) ? 0.0f : _3280, 0.0f, 1.0f);
                        float _3287 = mad(_3277, _3254, _3165);
                        precise float _3290 = _3287 * _3285;
                        float _3294 = ((_3287 == 0.0f) || (_3285 == 0.0f)) ? 0.0f : _3290;
                        precise float _3295 = mad(_3278, _2314, _3224) + mad(mad(_3241.z, _2515, ((_3223 == 0.0f) || (_2511 == 0.0f)) ? 0.0f : _3262), mad(_3268, _3254, _3164), mad(mad(_3241.x, _2512, ((_3221 == 0.0f) || (_2508 == 0.0f)) ? 0.0f : _3256), mad(_3255, _3254, _3162), ((_3261 == 0.0f) || (_3267 == 0.0f)) ? 0.0f : _3272));
                        precise float _3296 = _3294 * _3295;
                        float _3300 = ((_3294 == 0.0f) || (_3295 == 0.0f)) ? 0.0f : _3296;
                        float _3305 = ((asuint(_3300) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _3300);
                        precise float _3306 = _2314 - _3305;
                        float _3310 = mad(_3246, clamp(mad(abs(_3306), _3140.y, _3140.x), 0.0f, 1.0f), _3143);
                        precise float _3311 = _3310 * _3305;
                        float _3315 = ((_3310 == 0.0f) || (_3305 == 0.0f)) ? 0.0f : _3311;
                        uint _3316 = asuint(_3315);
                        _12036 = asuint((((_3122 | _3316) & 2147483647u) == 0u) ? asfloat(_3122 & _3316) : max(asfloat(_3122), _3315));
                    }
                    _3326 = _12036;
                }
                float _3327 = asfloat(_3326);
                float _3332 = clamp(((_3326 & 2147483647u) == 0u) ? _3327 : max(_3327, _3327), 0.0f, 1.0f);
                uint _3337 = min((_122 + 656u), 2147483584u) >> 2u;
                float3 _3347 = asfloat(uint3(ld_a16, ld_a17, ld_a18));
                float _3348 = _3347.x;
                float _3349 = _3347.y;
                float _3350 = _3347.z;
                uint _3354 = min((_122 + 848u), 2147483584u) >> 2u;
                float3 _3364 = asfloat(uint3(ld_a19, ld_a20, ld_a21));
                float _3365 = _3364.x;
                float _3366 = _3364.y;
                float _3367 = _3364.z;
                uint _3371 = min((_122 + 944u), 2147483584u) >> 2u;
                float3 _3381 = asfloat(uint3(ld_a22, ld_a23, ld_a24));
                float _3382 = _3381.x;
                float _3383 = _3381.y;
                float _3384 = _3381.z;
                uint _3388 = min((_122 + 1952u), 2147483584u) >> 2u;
                float3 _3398 = asfloat(uint3(ld_a25, ld_a26, ld_a27));
                precise float _3402 = _3365 * _3332;
                bool _3404 = _3332 == 0.0f;
                float _3406 = ((_3365 == 0.0f) || _3404) ? 0.0f : _3402;
                uint _3407 = asuint(_3406);
                precise float _3408 = _3366 * _3332;
                float _3411 = ((_3366 == 0.0f) || _3404) ? 0.0f : _3408;
                uint _3412 = asuint(_3411);
                precise float _3413 = _3367 * _3332;
                float _3416 = ((_3367 == 0.0f) || _3404) ? 0.0f : _3413;
                uint _3417 = asuint(_3416);
                float _3430 = (((_3407 | _3412) & 2147483647u) == 0u) ? asfloat(_3407 & _3412) : max(_3406, _3411);
                uint _3432 = asuint(_3430);
                float _3438 = (((_3432 | _3417) & 2147483647u) == 0u) ? asfloat(_3432 & _3417) : max(_3430, _3416);
                precise float _3439 = _3383 * _3438;
                bool _3441 = _3438 == 0.0f;
                float _3443 = _3439;
                precise float _3444 = _3382 * _3438;
                float _3447 = _3444;
                precise float _3448 = _3384 * _3438;
                float _3451 = _3448;
                precise float _3452 = _3348 * _3438;
                precise float _3457 = _3349 * _3438;
                precise float _3462 = _3443 * _3443;
                precise float _3463 = _3350 * _3438;
                precise float _3468 = _3438 + _2214;
                float _3472 = sqrt(mad(_3451, _3451, mad(_3447, _3447, _3462)));
                precise float _3474 = (-0.0f) - _3398.x;
                precise float _3475 = _3472 * _3474;
                precise float _3481 = (-0.0f) - _3398.y;
                precise float _3482 = _3472 * _3481;
                precise float _3487 = (-0.0f) - _3398.z;
                precise float _3488 = _3472 * _3487;
                _3493 = asuint(mad(_3382, _3332, _2184));
                _3494 = asuint(mad(_3383, _3332, _2189));
                _3495 = asuint(mad(_3384, _3332, _2194));
                _3496 = asuint(_3488);
                _3497 = asuint(_3472);
                _3498 = asuint(_3482);
                _3499 = asuint(_3475);
                _3500 = _3417;
                _3501 = _3412;
                _3502 = _3407;
                _3503 = asuint(_3468);
                _3504 = asuint(_3463);
                _3505 = asuint(((_3348 == 0.0f) || _3441) ? 0.0f : _3452);
                _3506 = asuint(((_3349 == 0.0f) || _3441) ? 0.0f : _3457);
                _3507 = asuint(_3332);
            }
            uint _3508 = 1756u + _284;
            uint _3840;
            uint _3841;
            uint _3842;
            uint _3843;
            uint _3844;
            uint _3845;
            uint _3846;
            uint _3847;
            uint _3848;
            uint _3849;
            uint _3850;
            uint _3851;
            uint _3852;
            if (asfloat(ld_a28) > _1742)
            {
                float4 _3525 = asfloat(uint4(_793, _793, _793, ld_a29));
                float _3526 = _3525.w;
                uint _3529 = min((_122 + 2624u), 2147483584u) >> 2u;
                float2 _3536 = asfloat(uint2(ld_a30, ld_a31));
                float _3540 = clamp(mad(_1739, _3536.x, _3536.y), 0.0f, 1.0f);
                precise float _3541 = _3526 * _3540;
                float _3545 = ((_3526 == 0.0f) || (_3540 == 0.0f)) ? 0.0f : _3541;
                uint _3608;
                uint _3609;
                if (0.0f < _3545)
                {
                    uint _3550 = min((_122 + 2032u), 2147483584u) >> 2u;
                    float3 _3560 = asfloat(uint3(bab_123.Load((_3550) << 2u), bab_123.Load((_3550 + 1u) << 2u), bab_123.Load((_3550 + 2u) << 2u)));
                    float3 _3572 = asfloat(uint3(_793, _793, bab_123.Load(((min((_122 + 2640u), 2147483584u) >> 2u) + 2u) << 2u)));
                    float _3573 = _3572.z;
                    float4 _3591 = tex3d_100_768.SampleLevel(_57, float3(mad(_3573, _1741, _3560.x), mad(_3573, _1740, _3560.y), mad(_3573, _1742, _3560.z)), 0.0f);
                    precise float _3595 = (-0.5f) + _3591.x;
                    precise float _3596 = (-0.5f) + _3591.y;
                    precise float _3597 = _3595 * _3545;
                    bool _3599 = _3545 == 0.0f;
                    precise float _3603 = _3596 * _3545;
                    _3608 = asuint(((_3595 == 0.0f) || _3599) ? 0.0f : _3597);
                    _3609 = asuint(((_3596 == 0.0f) || _3599) ? 0.0f : _3603);
                }
                else
                {
                    _3608 = 0u;
                    _3609 = 0u;
                }
                float _3610 = asfloat(_3608);
                precise float _3611 = _3610 + _1741;
                precise float _3613 = asfloat(_3609) + _1740;
                precise float _3614 = _3610 + _1742;
                uint _3618 = min((_122 + 528u), 2147483584u) >> 2u;
                float2 _3625 = asfloat(uint2(ld_a32, ld_a33));
                uint _3631 = min((_122 + 544u), 2147483584u) >> 2u;
                float2 _3638 = asfloat(uint2(ld_a34, ld_a35));
                uint _3658 = 56u + _203;
                precise float _3666 = 1.0f - _3638.y;
                precise float _3668 = 1.0000000116860974230803549289703e-07f + asfloat(uint4(_793, _793, _793, ld_a36)).w;
                precise float _3670 = (-0.0f) - _3625.y;
                precise float _3672 = 1.0f / _3668;
                float4 _3688 = tex2d_100_800.SampleLevel(_59, float2(mad(_3625.x, _3611, _3638.x), mad(_3613, _3670, _3666)), 0.0f);
                float _3691 = _3688.y;
                float _3692 = _3688.z;
                precise float _3695 = _3691 - asfloat(ld_a37);
                precise float _3696 = _3688.x - _3614;
                precise float _3698 = _3696 * _3672;
                float _3703 = clamp(((_3696 == 0.0f) || (_3672 == 0.0f)) ? 0.0f : _3698, 0.0f, 1.0f);
                uint _3706 = (_1742 < _3695) ? 0u : 1065353216u;
                precise float _3708 = _3703 * _3692;
                float _3712 = ((_3703 == 0.0f) || (_3692 == 0.0f)) ? 0.0f : _3708;
                uint _3713 = (asfloat(ld_a38) < _1711) ? (((_3614 < _3691) && (0.0f < _3691)) ? 1065353216u : 0u) : _1696;
                uint _12022;
                uint _12023;
                uint _12024;
                uint _12025;
                uint _12026;
                uint _12027;
                uint _12028;
                uint _12029;
                uint _12030;
                uint _12031;
                uint _12032;
                uint _12033;
                uint _12034;
                uint _12035;
                if (0.0f < _3712)
                {
                    uint _3718 = min((_122 + 624u), 2147483584u) >> 2u;
                    float3 _3728 = asfloat(uint3(bab_123.Load((_3718) << 2u), bab_123.Load((_3718 + 1u) << 2u), bab_123.Load((_3718 + 2u) << 2u)));
                    uint _3735 = min((_122 + 720u), 2147483584u) >> 2u;
                    float2 _3742 = asfloat(uint2(bab_123.Load((_3735) << 2u), bab_123.Load((_3735 + 1u) << 2u)));
                    float _3743 = _3742.x;
                    float _3744 = _3742.y;
                    uint _3748 = min((_122 + 816u), 2147483584u) >> 2u;
                    float3 _3758 = asfloat(uint3(bab_123.Load((_3748) << 2u), bab_123.Load((_3748 + 1u) << 2u), bab_123.Load((_3748 + 2u) << 2u)));
                    float _3759 = _3758.x;
                    float _3760 = _3758.y;
                    float _3761 = _3758.z;
                    uint _3765 = min((_122 + 912u), 2147483584u) >> 2u;
                    float3 _3775 = asfloat(uint3(bab_123.Load((_3765) << 2u), bab_123.Load((_3765 + 1u) << 2u), bab_123.Load((_3765 + 2u) << 2u)));
                    precise float _3779 = _3759 * _3712;
                    bool _3781 = _3712 == 0.0f;
                    float _3783 = ((_3759 == 0.0f) || _3781) ? 0.0f : _3779;
                    uint _3784 = asuint(_3783);
                    precise float _3785 = _3760 * _3712;
                    float _3788 = ((_3760 == 0.0f) || _3781) ? 0.0f : _3785;
                    uint _3789 = asuint(_3788);
                    precise float _3790 = _3761 * _3712;
                    float _3793 = ((_3761 == 0.0f) || _3781) ? 0.0f : _3790;
                    uint _3794 = asuint(_3793);
                    float _3810 = (((_3784 | _3789) & 2147483647u) == 0u) ? asfloat(_3784 & _3789) : max(_3783, _3788);
                    uint _3812 = asuint(_3810);
                    float _3818 = (((_3812 | _3794) & 2147483647u) == 0u) ? asfloat(_3812 & _3794) : max(_3810, _3793);
                    precise float _3829 = _3743 * _3818;
                    bool _3831 = _3818 == 0.0f;
                    precise float _3835 = _3744 * _3818;
                    _12022 = _3713;
                    _12023 = asuint(mad(_3775.x, _3712, asfloat(_3493)));
                    _12024 = asuint(mad(_3775.y, _3712, asfloat(_3494)));
                    _12025 = asuint(mad(_3775.z, _3712, asfloat(_3495)));
                    _12026 = _3794;
                    _12027 = _3706;
                    _12028 = _3789;
                    _12029 = _3784;
                    _12030 = asuint(mad(_3728.z, _3818, asfloat(_3504)));
                    _12031 = asuint(_3818);
                    _12032 = asuint(mad(_3728.x, _3818, asfloat(_3505)));
                    _12033 = asuint(mad(_3728.y, _3818, asfloat(_3506)));
                    _12034 = asuint(((_3744 == 0.0f) || _3831) ? 0.0f : _3835);
                    _12035 = asuint(((_3743 == 0.0f) || _3831) ? 0.0f : _3829);
                }
                else
                {
                    _12022 = _3713;
                    _12023 = _3493;
                    _12024 = _3494;
                    _12025 = _3495;
                    _12026 = 0u;
                    _12027 = _3706;
                    _12028 = 0u;
                    _12029 = 0u;
                    _12030 = _3504;
                    _12031 = 0u;
                    _12032 = _3505;
                    _12033 = _3506;
                    _12034 = 0u;
                    _12035 = 0u;
                }
                _1697 = _12022;
                _3840 = _12023;
                _3841 = _12024;
                _3842 = _12025;
                _3843 = _12026;
                _3844 = _12027;
                _3845 = _12028;
                _3846 = _12029;
                _3847 = _12030;
                _3848 = _12031;
                _3849 = _12032;
                _3850 = _12033;
                _3851 = _12034;
                _3852 = _12035;
            }
            else
            {
                _1697 = _1696;
                _3840 = _3493;
                _3841 = _3494;
                _3842 = _3495;
                _3843 = 0u;
                _3844 = 1065353216u;
                _3845 = 0u;
                _3846 = 0u;
                _3847 = _3504;
                _3848 = 0u;
                _3849 = _3505;
                _3850 = _3506;
                _3851 = 0u;
                _3852 = 0u;
            }
            precise float _3853 = _1739 - _1465;
            uint _3857 = min((_122 + 496u), 2147483584u) >> 2u;
            float4 _3870 = asfloat(uint4(ld_a39, ld_a40, ld_a41, ld_a42));
            float _3875 = _3870.w;
            uint _3878 = min((_122 + 512u), 2147483584u) >> 2u;
            float4 _3891 = asfloat(uint4(ld_a43, ld_a44, ld_a45, ld_a46));
            float _3892 = _3891.x;
            float _3893 = _3891.y;
            float _3894 = _3891.z;
            float _3895 = _3891.w;
            uint _3899 = min((_122 + 1056u), 2147483584u) >> 2u;
            float3 _3909 = asfloat(uint3(ld_a47, ld_a48, ld_a49));
            float _3911 = _3909.y;
            float _3912 = _3909.z;
            uint _3916 = min((_122 + 1072u), 2147483584u) >> 2u;
            float3 _3926 = asfloat(uint3(ld_a50, ld_a51, ld_a52));
            float _3928 = _3926.y;
            uint _3932 = min((_122 + 800u), 2147483584u) >> 2u;
            float3 _3942 = asfloat(uint3(ld_a53, ld_a54, ld_a55));
            float _3943 = _3942.x;
            float _3944 = _3942.y;
            float _3945 = _3942.z;
            uint _3949 = min((_122 + 896u), 2147483584u) >> 2u;
            float3 _3959 = asfloat(uint3(ld_a56, ld_a57, ld_a58));
            uint _3966 = min((_122 + 704u), 2147483584u) >> 2u;
            float2 _3973 = asfloat(uint2(ld_a59, ld_a60));
            precise float _3976 = _1766 - _3909.x;
            precise float _3977 = _1766 - _3926.x;
            precise float _3978 = (-0.0f) - _3976;
            precise float _3979 = _3978 * _3911;
            precise float _3984 = (((_3978 == 0.0f) || (_3911 == 0.0f)) ? 0.0f : _3979) + 1.0f;
            float _3985 = clamp(_3984, 0.0f, 1.0f);
            precise float _3986 = (-0.0f) - _3977;
            precise float _3987 = _3986 * _3928;
            precise float _3992 = (((_3986 == 0.0f) || (_3928 == 0.0f)) ? 0.0f : _3987) + 1.0f;
            float _3993 = clamp(_3992, 0.0f, 1.0f);
            precise float _3994 = _3985 * _3985;
            precise float _3995 = _3993 * _3993;
            precise float _3996 = _3994 * _3985;
            float _4000 = ((_3994 == 0.0f) || (_3985 == 0.0f)) ? 0.0f : _3996;
            precise float _4001 = _3995 * _3993;
            precise float _4006 = _3912 * _4000;
            uint _4014 = min((_122 + 608u), 2147483584u) >> 2u;
            float3 _4024 = asfloat(uint3(ld_a61, ld_a62, ld_a63));
            float _4028 = mad(_3926.z, ((_3995 == 0.0f) || (_3993 == 0.0f)) ? 0.0f : _4001, ((_3912 == 0.0f) || (_4000 == 0.0f)) ? 0.0f : _4006);
            precise float _4029 = _3943 * _4028;
            bool _4031 = _4028 == 0.0f;
            float _4033 = ((_3943 == 0.0f) || _4031) ? 0.0f : _4029;
            uint _4034 = asuint(_4033);
            precise float _4035 = _3944 * _4028;
            float _4038 = ((_3944 == 0.0f) || _4031) ? 0.0f : _4035;
            uint _4039 = asuint(_4038);
            precise float _4040 = _3945 * _4028;
            float _4043 = ((_3945 == 0.0f) || _4031) ? 0.0f : _4040;
            uint _4044 = asuint(_4043);
            uint _4047 = asuint(mad(_3943, _4028, asfloat(_3846)));
            uint _4050 = asuint(mad(_3944, _4028, asfloat(_3845)));
            uint _4053 = asuint(mad(_3945, _4028, asfloat(_3843)));
            uint _4056 = asuint(mad(_3959.x, _4028, asfloat(_3840)));
            float _4063 = (((_4034 | _4039) & 2147483647u) == 0u) ? asfloat(_4034 & _4039) : max(_4033, _4038);
            uint _4065 = asuint(_4063);
            float _4071 = (((_4065 | _4044) & 2147483647u) == 0u) ? asfloat(_4065 & _4044) : max(_4063, _4043);
            uint _4074 = asuint(mad(_3959.y, _4028, asfloat(_3841)));
            uint _4077 = asuint(mad(_3959.z, _4028, asfloat(_3842)));
            precise float _4079 = _4071 + asfloat(_3848);
            uint _4082 = asuint(mad(_4024.x, _4071, asfloat(_3849)));
            uint _4085 = asuint(mad(_4024.y, _4071, asfloat(_3850)));
            uint _4088 = asuint(mad(_4024.z, _4071, asfloat(_3847)));
            uint _4091 = asuint(mad(_3973.x, _4071, asfloat(_3852)));
            precise float _4093 = _4079 + asfloat(_3503);
            uint _4094 = asuint(_4093);
            uint _4097 = asuint(mad(_3973.y, _4071, asfloat(_3851)));
            precise float _4098 = _3853 * _1635;
            float _4103 = clamp(((_3853 == 0.0f) || (_1635 == 0.0f)) ? 0.0f : _4098, 0.0f, 1.0f);
            uint _4105 = asuint(mad(_2140.y, _4079, _2224));
            precise float _4106 = _3895 * _4079;
            uint _4111 = asuint(((_3895 == 0.0f) || (_4079 == 0.0f)) ? 0.0f : _4106);
            precise float _4112 = _725 + _1741;
            precise float _4113 = _726 + _1740;
            precise float _4114 = _727 + _1742;
            uint _5132;
            uint _5133;
            uint _5134;
            uint _5135;
            uint _5136;
            uint _5137;
            uint _5138;
            uint _5139;
            uint _5140;
            uint _5141;
            uint _5142;
            uint _5143;
            uint _5144;
            uint _5145;
            uint _5146;
            uint _5147;
            uint _5148;
            uint _5149;
            uint _5150;
            uint _5151;
            uint _5152;
            uint _5153;
            if (1.00000011920928955078125f > _4103)
            {
                precise float _4117 = 32.0f * _4103;
                uint _4120 = uint((_4103 == 0.0f) ? 0.0f : _4117);
                uint _4123 = (_4120 << 2u) + (_4120 << 1u);
                uint _4142 = WaveActiveBitOr(asuint(tex3d_100_1856.Load(int4(uint3(_1130, _1131, 5u + _4123), 0u)).x));
                uint _11979;
                uint _11981;
                uint _11983;
                uint _11985;
                uint _11987;
                uint _11989;
                uint _11991;
                uint _11993;
                uint _11995;
                uint _11997;
                uint _11999;
                uint _12001;
                uint _12003;
                uint _12005;
                uint _12007;
                uint _12009;
                uint _12011;
                uint _12013;
                uint _12015;
                uint _12017;
                uint _12019;
                uint _12021;
                if (_4142 == 0u)
                {
                    _11979 = _4056;
                    _11981 = _4074;
                    _11983 = _4077;
                    _11985 = _2180;
                    _11987 = _2175;
                    _11989 = _2170;
                    _11991 = _3500;
                    _11993 = _3501;
                    _11995 = _3502;
                    _11997 = _4053;
                    _11999 = _4050;
                    _12001 = _4047;
                    _12003 = _4105;
                    _12005 = _4088;
                    _12007 = _4082;
                    _12009 = _4085;
                    _12011 = _4097;
                    _12013 = _4091;
                    _12015 = _4111;
                    _12017 = 0u;
                    _12019 = _4094;
                    _12021 = _4094;
                }
                else
                {
                    uint _4144 = firstbithigh(_4142);
                    uint _4148 = firstbitlow(_4142);
                    uint _4149 = 31u - ((_4144 == 4294967295u) ? 4294967295u : (31u - _4144));
                    uint _11978;
                    uint _11980;
                    uint _11982;
                    uint _11984;
                    uint _11986;
                    uint _11988;
                    uint _11990;
                    uint _11992;
                    uint _11994;
                    uint _11996;
                    uint _11998;
                    uint _12000;
                    uint _12002;
                    uint _12004;
                    uint _12006;
                    uint _12008;
                    uint _12010;
                    uint _12012;
                    uint _12014;
                    uint _12016;
                    uint _12018;
                    uint _12020;
                    if (_4148 > _4149)
                    {
                        _11978 = _4056;
                        _11980 = _4074;
                        _11982 = _4077;
                        _11984 = _2180;
                        _11986 = _2175;
                        _11988 = _2170;
                        _11990 = _3500;
                        _11992 = _3501;
                        _11994 = _3502;
                        _11996 = _4053;
                        _11998 = _4050;
                        _12000 = _4047;
                        _12002 = _4105;
                        _12004 = _4088;
                        _12006 = _4082;
                        _12008 = _4085;
                        _12010 = _4097;
                        _12012 = _4091;
                        _12014 = _4111;
                        _12016 = 0u;
                        _12018 = _4094;
                        _12020 = _4094;
                    }
                    else
                    {
                        uint _4198;
                        uint _4154;
                        uint _4156;
                        uint _4158;
                        uint _4160;
                        uint _4162;
                        uint _4164;
                        uint _4166;
                        uint _4168;
                        uint _4170;
                        uint _4172;
                        uint _4174;
                        uint _4176;
                        uint _4178;
                        uint _4180;
                        uint _4182;
                        uint _4184;
                        uint _4186;
                        uint _4188;
                        uint _4190;
                        uint _4192;
                        uint _4194;
                        uint _4196;
                        bool _11805;
                        uint _11867;
                        uint _11869;
                        uint _11871;
                        uint _11873;
                        uint _11875;
                        uint _11877;
                        uint _11879;
                        uint _11881;
                        uint _11883;
                        uint _11885;
                        uint _11887;
                        uint _11889;
                        uint _11891;
                        uint _11893;
                        uint _11895;
                        uint _11897;
                        uint _11899;
                        uint _11901;
                        uint _11903;
                        uint _11905;
                        uint _11907;
                        uint _11909;
                        uint _4151 = 0u;
                        uint _4153 = _4056;
                        uint _4155 = _4074;
                        uint _4157 = _4077;
                        uint _4159 = _2180;
                        uint _4161 = _2175;
                        uint _4163 = _2170;
                        uint _4165 = _3500;
                        uint _4167 = _3501;
                        uint _4169 = _3502;
                        uint _4171 = _4053;
                        uint _4173 = _4050;
                        uint _4175 = _4047;
                        uint _4177 = _4105;
                        uint _4179 = _4088;
                        uint _4181 = _4082;
                        uint _4183 = _4085;
                        uint _4185 = _4097;
                        uint _4187 = _4091;
                        uint _4189 = _4111;
                        uint _4191 = 0u;
                        uint _4193 = _4094;
                        uint _4195 = _4094;
                        uint _4197 = _4148;
                        uint _4199;
                        uint _4205;
                        bool _4206;
                        for (;;)
                        {
                            _4199 = WaveReadLaneFirst(_4197);
                            _4205 = WaveActiveBitOr(asuint(tex3d_100_1856.Load(int4(uint3(_1130, _1131, _4199 + _4123), 0u)).x));
                            _4206 = _4205 == 0u;
                            if (_4206)
                            {
                                _4154 = _4153;
                                _4156 = _4155;
                                _4158 = _4157;
                                _4160 = _4159;
                                _4162 = _4161;
                                _4164 = _4163;
                                _4166 = _4165;
                                _4168 = _4167;
                                _4170 = _4169;
                                _4172 = _4171;
                                _4174 = _4173;
                                _4176 = _4175;
                                _4178 = _4177;
                                _4180 = _4179;
                                _4182 = _4181;
                                _4184 = _4183;
                                _4186 = _4185;
                                _4188 = _4187;
                                _4190 = _4189;
                                _4192 = _4191;
                                _4194 = _4193;
                                _4196 = _4195;
                            }
                            else
                            {
                                uint _4210;
                                uint _4212;
                                uint _4214;
                                uint _4228;
                                uint _4230;
                                uint _4232;
                                uint _4234;
                                uint _4238;
                                uint _4240;
                                uint _4242;
                                uint _4244;
                                uint _4246;
                                uint _4248;
                                uint _4250;
                                uint _4252;
                                uint _4254;
                                uint _4216;
                                uint _4218;
                                uint _4220;
                                uint _4222;
                                uint _4224;
                                uint _4226;
                                uint _4236;
                                bool _11804;
                                bool _12039;
                                uint _4207 = 0u;
                                uint _4209 = _4153;
                                uint _4211 = _4155;
                                uint _4213 = _4157;
                                uint _4215 = _4159;
                                uint _4217 = _4161;
                                uint _4219 = _4163;
                                uint _4221 = _4165;
                                uint _4223 = _4167;
                                uint _4225 = _4169;
                                uint _4227 = _4171;
                                uint _4229 = _4173;
                                uint _4231 = _4175;
                                uint _4233 = _4177;
                                uint _4235 = _4179;
                                uint _4237 = _4181;
                                uint _4239 = _4183;
                                uint _4241 = _4185;
                                uint _4243 = _4187;
                                uint _4245 = _4189;
                                uint _4247 = _4191;
                                uint _4249 = _4193;
                                uint _4251 = _4195;
                                uint _4253 = _4205;
                                uint _4255;
                                uint _4261;
                                uint _4269;
                                float _4284;
                                float _4285;
                                float _4286;
                                float _4289;
                                float _4290;
                                float _4291;
                                uint _4324;
                                uint _4333;
                                uint _4342;
                                uint _4351;
                                uint _4360;
                                float _4391;
                                float _4423;
                                float _4455;
                                bool _4516;
                                float _4537;
                                uint _4538;
                                float _4546;
                                uint _4547;
                                float _4554;
                                uint _4555;
                                for (;;)
                                {
                                    _4255 = WaveReadLaneFirst(_4253);
                                    uint _4257 = firstbitlow(_4255);
                                    uint _4258 = _4257 + (_4199 << 5u);
                                    uint _4260 = _4258 << 1u;
                                    _4261 = _4258 * 9u;
                                    uint _4266 = (_4261 + 2u) << 4u;
                                    uint _4267 = (_4261 + 7u) << 4u;
                                    _4269 = 1u << ((_4257 & 31u) & 31u);
                                    float4 _4283 = buf4_100_160.Load(min(_4260, 134217727u));
                                    _4284 = _4283.x;
                                    _4285 = _4283.y;
                                    _4286 = _4283.z;
                                    float4 _4288 = buf4_100_160.Load(min((_4260 | 1u), 134217727u));
                                    _4289 = _4288.x;
                                    _4290 = _4288.y;
                                    _4291 = _4288.z;
                                    _4324 = bab_1071.Load(min((_1070 + ((_4266 + 12u) & 4294967292u)), 2147483584u));
                                    _4333 = bab_1071.Load(min((_1070 + ((_4266 + 16u) & 4294967292u)), 2147483584u));
                                    _4342 = bab_1071.Load(min((_1070 + ((_4266 + 20u) & 4294967292u)), 2147483584u));
                                    _4351 = bab_1071.Load(min((_1070 + ((_4266 + 24u) & 4294967292u)), 2147483584u));
                                    _4360 = bab_1071.Load(min((_1070 + ((_4266 + 28u) & 4294967292u)), 2147483584u));
                                    float _4367 = asfloat(bab_1071.Load(min((_1070 + (_4267 & 4294967292u)), 2147483584u)));
                                    float _4375 = asfloat(bab_1071.Load(min((_1070 + ((_4267 + 4u) & 4294967292u)), 2147483584u)));
                                    float _4383 = asfloat(bab_1071.Load(min((_1070 + ((_4267 + 8u) & 4294967292u)), 2147483584u)));
                                    _4391 = asfloat(bab_1071.Load(min((_1070 + ((_4267 + 12u) & 4294967292u)), 2147483584u)));
                                    _4423 = asfloat(bab_1071.Load(min((_1070 + ((_4267 + 28u) & 4294967292u)), 2147483584u)));
                                    _4455 = asfloat(bab_1071.Load(min((_1070 + ((_4267 + 44u) & 4294967292u)), 2147483584u)));
                                    float _4479 = asfloat(bab_1071.Load(min((_1070 + ((_4267 + 56u) & 4294967292u)), 2147483584u)));
                                    precise float _4490 = _4112 - asfloat(bab_1071.Load(min((_1070 + (_4266 & 4294967292u)), 2147483584u)));
                                    precise float _4491 = _4113 - asfloat(bab_1071.Load(min((_1070 + ((_4266 + 4u) & 4294967292u)), 2147483584u)));
                                    precise float _4492 = _4114 - asfloat(bab_1071.Load(min((_1070 + ((_4266 + 8u) & 4294967292u)), 2147483584u)));
                                    precise float _4496 = _4383 * _4490;
                                    bool _4498 = _4490 == 0.0f;
                                    precise float _4501 = _4375 * _4490;
                                    precise float _4505 = _4367 * _4490;
                                    _4516 = ((_4360 >> 2u) & 1u) != 1u;
                                    float _4517 = asfloat(((_4479 < 0.0f) || (_4479 > 0.0f)) ? asuint(_4479) : 953267991u);
                                    precise float _4518 = _4517 + _4517;
                                    float _4519 = mad(asfloat(bab_1071.Load(min((_1070 + ((_4267 + 40u) & 4294967292u)), 2147483584u))), _4492, mad(asfloat(bab_1071.Load(min((_1070 + ((_4267 + 24u) & 4294967292u)), 2147483584u))), _4491, ((_4383 == 0.0f) || _4498) ? 0.0f : _4496));
                                    float _4520 = mad(asfloat(bab_1071.Load(min((_1070 + ((_4267 + 36u) & 4294967292u)), 2147483584u))), _4492, mad(asfloat(bab_1071.Load(min((_1070 + ((_4267 + 20u) & 4294967292u)), 2147483584u))), _4491, ((_4375 == 0.0f) || _4498) ? 0.0f : _4501));
                                    float _4521 = mad(asfloat(bab_1071.Load(min((_1070 + ((_4267 + 32u) & 4294967292u)), 2147483584u))), _4492, mad(asfloat(bab_1071.Load(min((_1070 + ((_4267 + 16u) & 4294967292u)), 2147483584u))), _4491, ((_4367 == 0.0f) || _4498) ? 0.0f : _4505));
                                    precise float _4522 = 1.0f / _4518;
                                    precise float _4524 = 4.0f * _4520;
                                    precise float _4527 = (-0.0f) - _4479;
                                    float _4528 = mad(_4527, _4520, mad(asfloat(bab_1071.Load(min((_1070 + ((_4267 + 52u) & 4294967292u)), 2147483584u))), _4519, 1.0f));
                                    precise float _4529 = _4528 * _4528;
                                    precise float _4532 = sqrt(mad(_4517, (_4520 == 0.0f) ? 0.0f : _4524, _4529)) - _4528;
                                    precise float _4533 = _4532 * _4522;
                                    _4537 = ((_4532 == 0.0f) || (_4522 == 0.0f)) ? 0.0f : _4533;
                                    _4538 = asuint(_4537);
                                    precise float _4541 = 1.0f / mad(_4537, _4479, 1.0f);
                                    precise float _4542 = _4519 * _4541;
                                    _4546 = ((_4519 == 0.0f) || (_4541 == 0.0f)) ? 0.0f : _4542;
                                    _4547 = asuint(_4546);
                                    precise float _4549 = 1.0f / mad(asfloat(bab_1071.Load(min((_1070 + ((_4267 + 48u) & 4294967292u)), 2147483584u))), _4546, mad(_4537, asfloat(bab_1071.Load(min((_1070 + ((_4267 + 60u) & 4294967292u)), 2147483584u))), 1.0f));
                                    precise float _4550 = _4521 * _4549;
                                    _4554 = ((_4521 == 0.0f) || (_4549 == 0.0f)) ? 0.0f : _4550;
                                    _4555 = asuint(_4554);
                                    uint _4564;
                                    uint _4565;
                                    uint _4566;
                                    if (_4516)
                                    {
                                        precise float _4559 = _4537 * _4537;
                                        uint _4563 = asuint(sqrt(mad(_4554, _4554, mad(_4546, _4546, _4559))));
                                        _4564 = _4563;
                                        _4565 = _4563;
                                        _4566 = _4563;
                                    }
                                    else
                                    {
                                        _4564 = 2147483647u & _4547;
                                        _4565 = 2147483647u & _4538;
                                        _4566 = 2147483647u & _4555;
                                    }
                                    _4254 = _4269 ^ _4255;
                                    precise float _4568 = (-0.0f) - asfloat(_4566);
                                    precise float _4572 = (-0.0f) - asfloat(_4565);
                                    precise float _4577 = (-0.0f) - asfloat(_4564);
                                    float2 _4582 = spvUnpackHalf2x16((_4324 >> 16u) & 65535u);
                                    float _4583 = _4582.x;
                                    float _4584 = log2(clamp(mad(_4391, _4568, _4391), 0.0f, 1.0f));
                                    float2 _4588 = spvUnpackHalf2x16(_4324 & 65535u);
                                    float _4589 = _4588.x;
                                    float _4592 = log2(clamp(mad(_4423, _4572, _4423), 0.0f, 1.0f));
                                    float2 _4595 = spvUnpackHalf2x16((_4360 >> 16u) & 65535u);
                                    float _4596 = _4595.x;
                                    float _4606 = log2(clamp(mad(_4455, _4577, _4455), 0.0f, 1.0f));
                                    precise float _4607 = _4583 * _4584;
                                    precise float _4612 = _4589 * _4592;
                                    float _4618 = clamp(exp2(((_4583 == 0.0f) || (_4584 == 0.0f)) ? 0.0f : _4607), 0.0f, 1.0f);
                                    precise float _4619 = _4596 * _4606;
                                    float _4625 = clamp(exp2(((_4589 == 0.0f) || (_4592 == 0.0f)) ? 0.0f : _4612), 0.0f, 1.0f);
                                    float2 _4627 = spvUnpackHalf2x16(_4342 & 65535u);
                                    float _4628 = _4627.x;
                                    precise float _4629 = 0.0039215688593685626983642578125f * _4618;
                                    float _4632 = (_4618 == 0.0f) ? 0.0f : _4629;
                                    float _4634 = clamp(exp2(((_4596 == 0.0f) || (_4606 == 0.0f)) ? 0.0f : _4619), 0.0f, 1.0f);
                                    float2 _4636 = spvUnpackHalf2x16((_4342 >> 16u) & 65535u);
                                    float _4637 = _4636.x;
                                    float _4639 = float(bab_1071.Load(min((_1070 + ((((_4261 + 6u) << 4u) | 12u) & 4294967292u)), 2147483584u)) & 255u);
                                    precise float _4641 = _4632 * _4625;
                                    float _4645 = ((_4632 == 0.0f) || (_4625 == 0.0f)) ? 0.0f : _4641;
                                    precise float _4648 = _4645 * _4634;
                                    float _4652 = ((_4645 == 0.0f) || (_4634 == 0.0f)) ? 0.0f : _4648;
                                    precise float _4654 = _4639 * _4652;
                                    float _4658 = ((_4639 == 0.0f) || (_4652 == 0.0f)) ? 0.0f : _4654;
                                    uint _4660 = (_4261 + 4u) << 4u;
                                    uint _4773;
                                    if ((10000.0f <= _4637) || (0.0f == _4628))
                                    {
                                        _4773 = asuint(_4658);
                                    }
                                    else
                                    {
                                        uint _4669 = bab_1071.Load(min((_1070 + (_4660 & 4294967292u)), 2147483584u));
                                        uint _4678 = bab_1071.Load(min((_1070 + ((_4660 + 4u) & 4294967292u)), 2147483584u));
                                        uint _4687 = bab_1071.Load(min((_1070 + ((_4660 + 12u) & 4294967292u)), 2147483584u));
                                        precise float _4730 = (-1.0f) + _4658;
                                        float _4732 = clamp(mad(tex3d_100_1376.SampleLevel(_58, float3(mad(spvUnpackHalf2x16((_4669 >> 16u) & 65535u).x, _4554, spvUnpackHalf2x16(_4669 & 65535u).x), mad(spvUnpackHalf2x16((_4687 >> 16u) & 65535u).x, _4537, spvUnpackHalf2x16((_4678 >> 16u) & 65535u).x), mad(spvUnpackHalf2x16(_4687 & 65535u).x, _4546, spvUnpackHalf2x16(_4678 & 65535u).x)), 0.0f).x, _4637, _4628), 0.0f, 1.0f);
                                        precise float _4733 = 1.0f / _4732;
                                        uint _4734 = asuint(_4733);
                                        precise float _4735 = _4730 + _4732;
                                        uint _4739 = (_4734 >> 23u) & 255u;
                                        bool _4744 = _4739 == 255u;
                                        bool _4745 = (_4734 & 8388607u) == 0u;
                                        uint _4751 = _4744 ? 9u : ((_4739 == 0u) ? (_4745 ? 6u : 7u) : 8u);
                                        float _4765 = asfloat((((516u >> (((!_4745) && _4744) ? uint((_4734 & 4194304u) != 0u) : (((_4734 >> 31u) != 0u) ? (11u - _4751) : _4751))) & 1u) != 0u) ? (2147483647u & _4734) : _4734);
                                        precise float _4766 = _4765 * _4735;
                                        _4773 = asuint(clamp(((_4765 == 0.0f) || (_4735 == 0.0f)) ? 0.0f : _4766, 0.0f, 1.0f));
                                    }
                                    float _4777 = asfloat(_4773);
                                    precise float _4778 = _4284 * _4777;
                                    bool _4780 = _4777 == 0.0f;
                                    float _4782 = ((_4284 == 0.0f) || _4780) ? 0.0f : _4778;
                                    uint _4783 = asuint(_4782);
                                    precise float _4785 = _4285 * _4777;
                                    float _4788 = ((_4285 == 0.0f) || _4780) ? 0.0f : _4785;
                                    uint _4789 = asuint(_4788);
                                    precise float _4790 = _4286 * _4777;
                                    float _4793 = ((_4286 == 0.0f) || _4780) ? 0.0f : _4790;
                                    uint _4794 = asuint(_4793);
                                    precise float _4795 = _4289 * _4777;
                                    float _4798 = _4795;
                                    precise float _4800 = _4290 * _4777;
                                    float _4803 = _4800;
                                    precise float _4805 = _4291 * _4777;
                                    float _4808 = _4805;
                                    float _4816 = (((_4783 | _4789) & 2147483647u) == 0u) ? asfloat(_4783 & _4789) : max(_4782, _4788);
                                    uint _4818 = asuint(_4816);
                                    float _4824 = (((_4818 | _4794) & 2147483647u) == 0u) ? asfloat(_4818 & _4794) : max(_4816, _4793);
                                    float2 _4827 = spvUnpackHalf2x16(_4333 & 65535u);
                                    float _4828 = _4827.x;
                                    uint _4844 = bab_1071.Load(min((_1070 + ((((_4261 + 5u) << 4u) | 12u) & 4294967292u)), 2147483584u));
                                    float _4847 = float((_4351 >> 8u) & 255u);
                                    float _4849 = float(_4351 & 255u);
                                    float _4856 = float(((_4360 >> 3u) & 31u) & 255u);
                                    float2 _4858 = spvUnpackHalf2x16((_4351 >> 16u) & 65535u);
                                    float _4859 = _4858.x;
                                    precise float _4860 = 0.0039215688593685626983642578125f * _4849;
                                    float _4862 = (_4849 == 0.0f) ? 0.0f : _4860;
                                    float _4864 = float(((_4360 >> 8u) & 31u) & 255u);
                                    precise float _4865 = 0.0039215688593685626983642578125f * _4847;
                                    float _4867 = (_4847 == 0.0f) ? 0.0f : _4865;
                                    precise float _4868 = _4828 * _4824;
                                    bool _4870 = _4824 == 0.0f;
                                    float _4872 = ((_4828 == 0.0f) || _4870) ? 0.0f : _4868;
                                    precise float _4874 = 0.0322580635547637939453125f * _4856;
                                    float _4877 = _4874;
                                    precise float _4878 = _4859 * _4824;
                                    float _4881 = _4878;
                                    precise float _4883 = 0.0322580635547637939453125f * _4864;
                                    precise float _4886 = _4867 * _4824;
                                    float _4889 = ((_4867 == 0.0f) || _4870) ? 0.0f : _4886;
                                    precise float _4891 = _4862 * _4824;
                                    float _4894 = ((_4862 == 0.0f) || _4870) ? 0.0f : _4891;
                                    float2 _4898 = spvUnpackHalf2x16(bab_1071.Load(min((_1070 + ((_4660 + 8u) & 4294967292u)), 2147483584u)) & 65535u);
                                    float _4899 = _4898.x;
                                    float2 _4902 = spvUnpackHalf2x16(_4844 & 65535u);
                                    float _4903 = _4902.x;
                                    float2 _4905 = spvUnpackHalf2x16((_4844 >> 16u) & 65535u);
                                    float _4906 = _4905.x;
                                    precise float _4908 = _4903 * _4824;
                                    float _4911 = ((_4903 == 0.0f) || _4870) ? 0.0f : _4908;
                                    precise float _4913 = _4906 * _4824;
                                    float _4916 = ((_4906 == 0.0f) || _4870) ? 0.0f : _4913;
                                    precise float _4918 = _4899 * _4824;
                                    float _4921 = ((_4899 == 0.0f) || _4870) ? 0.0f : _4918;
                                    uint _5066;
                                    uint _5067;
                                    uint _5068;
                                    uint _5069;
                                    uint _5070;
                                    uint _5071;
                                    uint _5072;
                                    uint _5073;
                                    uint _5074;
                                    uint _5075;
                                    uint _5076;
                                    uint _5077;
                                    uint _5078;
                                    uint _5079;
                                    if ((_4360 & 3u) == 0u)
                                    {
                                        _4216 = _4215;
                                        _4218 = _4217;
                                        _4220 = _4219;
                                        _4222 = _4221;
                                        _4224 = _4223;
                                        _4226 = _4225;
                                        _4236 = _4235;
                                        _5066 = asuint(_4798);
                                        _5067 = asuint(_4803);
                                        _5068 = asuint(_4808);
                                        _5069 = asuint(_4824);
                                        _5070 = _4789;
                                        _5071 = _4794;
                                        _5072 = _4783;
                                        _5073 = asuint(_4872);
                                        _5074 = asuint(_4881);
                                        _5075 = asuint(_4889);
                                        _5076 = asuint(_4894);
                                        _5077 = asuint(_4911);
                                        _5078 = asuint(_4916);
                                        _5079 = asuint(_4921);
                                    }
                                    else
                                    {
                                        precise float _4923 = 1.0f - _4658;
                                        precise float _4925 = _4782 - asfloat(_4231);
                                        precise float _4927 = _4788 - asfloat(_4229);
                                        precise float _4929 = _4793 - asfloat(_4227);
                                        precise float _4931 = _4798 - asfloat(_4209);
                                        precise float _4933 = _4803 - asfloat(_4211);
                                        precise float _4935 = _4808 - asfloat(_4213);
                                        precise float _4937 = _4872 - asfloat(_4251);
                                        precise float _4939 = _4881 - asfloat(_4233);
                                        precise float _4941 = _4889 - asfloat(_4239);
                                        precise float _4943 = _4894 - asfloat(_4237);
                                        precise float _4945 = _4916 - asfloat(_4243);
                                        precise float _4947 = _4911 - asfloat(_4241);
                                        precise float _4949 = _4921 - asfloat(_4245);
                                        precise float _4951 = _4824 - asfloat(_4249);
                                        precise float _4952 = _4925 * _4658;
                                        bool _4954 = _4658 == 0.0f;
                                        precise float _4958 = _4927 * _4658;
                                        precise float _4963 = _4929 * _4658;
                                        float _4968 = asfloat(_4225);
                                        precise float _4969 = _4923 * _4968;
                                        float _4975 = asfloat(_4223);
                                        precise float _4976 = _4923 * _4975;
                                        float _4981 = asfloat(_4221);
                                        precise float _4982 = _4923 * _4981;
                                        float _4987 = asfloat(_4219);
                                        precise float _4988 = _4923 * _4987;
                                        float _4993 = asfloat(_4217);
                                        precise float _4994 = _4923 * _4993;
                                        float _4999 = asfloat(_4215);
                                        precise float _5000 = _4923 * _4999;
                                        float _5005 = asfloat(_4235);
                                        precise float _5006 = _4923 * _5005;
                                        precise float _5011 = _4931 * _4658;
                                        precise float _5016 = _4933 * _4658;
                                        precise float _5021 = _4935 * _4658;
                                        precise float _5026 = _4937 * _4658;
                                        precise float _5031 = _4939 * _4658;
                                        precise float _5036 = _4941 * _4658;
                                        precise float _5041 = _4943 * _4658;
                                        precise float _5046 = _4945 * _4658;
                                        precise float _5051 = _4947 * _4658;
                                        precise float _5056 = _4949 * _4658;
                                        precise float _5061 = _4951 * _4658;
                                        _4216 = asuint(_5000);
                                        _4218 = asuint(_4994);
                                        _4220 = asuint(_4988);
                                        _4222 = asuint(_4982);
                                        _4224 = asuint(_4976);
                                        _4226 = asuint(_4969);
                                        _4236 = asuint(_5006);
                                        _5066 = asuint(_5011);
                                        _5067 = asuint(_5016);
                                        _5068 = asuint(_5021);
                                        _5069 = asuint(((_4951 == 0.0f) || _4954) ? 0.0f : _5061);
                                        _5070 = asuint(_4958);
                                        _5071 = asuint(_4963);
                                        _5072 = asuint(_4952);
                                        _5073 = asuint(((_4937 == 0.0f) || _4954) ? 0.0f : _5026);
                                        _5074 = asuint(_5031);
                                        _5075 = asuint(((_4941 == 0.0f) || _4954) ? 0.0f : _5036);
                                        _5076 = asuint(((_4943 == 0.0f) || _4954) ? 0.0f : _5041);
                                        _5077 = asuint(((_4947 == 0.0f) || _4954) ? 0.0f : _5051);
                                        _5078 = asuint(((_4945 == 0.0f) || _4954) ? 0.0f : _5046);
                                        _5079 = asuint(((_4949 == 0.0f) || _4954) ? 0.0f : _5056);
                                    }
                                    precise float _5082 = asfloat(_4227) + asfloat(_5071);
                                    _4228 = asuint(_5082);
                                    precise float _5085 = asfloat(_4229) + asfloat(_5070);
                                    _4230 = asuint(_5085);
                                    float _5086 = asfloat(_4247);
                                    precise float _5087 = _5086 - _4877;
                                    precise float _5088 = _4877 - _5086;
                                    precise float _5091 = asfloat(_4231) + asfloat(_5072);
                                    _4232 = asuint(_5091);
                                    precise float _5094 = asfloat(_4241) + asfloat(_5077);
                                    _4242 = asuint(_5094);
                                    precise float _5097 = asfloat(_4243) + asfloat(_5078);
                                    _4244 = asuint(_5097);
                                    precise float _5100 = asfloat(_4245) + asfloat(_5079);
                                    _4246 = asuint(_5100);
                                    precise float _5104 = asfloat(_4239) + asfloat(_5075);
                                    _4240 = asuint(_5104);
                                    precise float _5107 = asfloat(_4237) + asfloat(_5076);
                                    _4238 = asuint(_5107);
                                    precise float _5110 = asfloat(_4251) + asfloat(_5073);
                                    _4252 = asuint(_5110);
                                    precise float _5113 = asfloat(_4233) + asfloat(_5074);
                                    _4234 = asuint(_5113);
                                    precise float _5116 = asfloat(_4213) + asfloat(_5068);
                                    _4214 = asuint(_5116);
                                    precise float _5119 = asfloat(_4211) + asfloat(_5067);
                                    _4212 = asuint(_5119);
                                    precise float _5122 = asfloat(_4209) + asfloat(_5066);
                                    _4210 = asuint(_5122);
                                    precise float _5125 = asfloat(_5069) + asfloat(_4249);
                                    _4250 = asuint(_5125);
                                    _4248 = asuint(mad(mad(_4883, _5087, _5088), _4658, _5086));
                                    if (_4255 == _4269)
                                    {
                                        _12039 = false;
                                        _11804 = false;
                                        break;
                                    }
                                    else
                                    {
                                        uint _4208 = _4207 + 1u;
                                        if (_4208 < 4096u)
                                        {
                                            _4207 = _4208;
                                            _4209 = _4210;
                                            _4211 = _4212;
                                            _4213 = _4214;
                                            _4215 = _4216;
                                            _4217 = _4218;
                                            _4219 = _4220;
                                            _4221 = _4222;
                                            _4223 = _4224;
                                            _4225 = _4226;
                                            _4227 = _4228;
                                            _4229 = _4230;
                                            _4231 = _4232;
                                            _4233 = _4234;
                                            _4235 = _4236;
                                            _4237 = _4238;
                                            _4239 = _4240;
                                            _4241 = _4242;
                                            _4243 = _4244;
                                            _4245 = _4246;
                                            _4247 = _4248;
                                            _4249 = _4250;
                                            _4251 = _4252;
                                            _4253 = _4254;
                                            continue;
                                        }
                                        else
                                        {
                                            _12039 = true;
                                            _11804 = true;
                                            break;
                                        }
                                    }
                                }
                                if (_11804)
                                {
                                    _11805 = _12039;
                                    _11867 = _793;
                                    _11869 = _793;
                                    _11871 = _793;
                                    _11873 = _793;
                                    _11875 = _793;
                                    _11877 = _793;
                                    _11879 = _793;
                                    _11881 = _793;
                                    _11883 = _793;
                                    _11885 = _793;
                                    _11887 = _793;
                                    _11889 = _793;
                                    _11891 = _793;
                                    _11893 = _793;
                                    _11895 = _793;
                                    _11897 = _793;
                                    _11899 = _793;
                                    _11901 = _793;
                                    _11903 = _793;
                                    _11905 = _793;
                                    _11907 = _793;
                                    _11909 = _793;
                                    break;
                                }
                                _4154 = _4210;
                                _4156 = _4212;
                                _4158 = _4214;
                                _4160 = _4216;
                                _4162 = _4218;
                                _4164 = _4220;
                                _4166 = _4222;
                                _4168 = _4224;
                                _4170 = _4226;
                                _4172 = _4228;
                                _4174 = _4230;
                                _4176 = _4232;
                                _4178 = _4234;
                                _4180 = _4236;
                                _4182 = _4238;
                                _4184 = _4240;
                                _4186 = _4242;
                                _4188 = _4244;
                                _4190 = _4246;
                                _4192 = _4248;
                                _4194 = _4250;
                                _4196 = _4252;
                            }
                            _4198 = _4199 + 1u;
                            if (_4198 > _4149)
                            {
                                _11805 = false;
                                _11867 = _4154;
                                _11869 = _4156;
                                _11871 = _4158;
                                _11873 = _4160;
                                _11875 = _4162;
                                _11877 = _4164;
                                _11879 = _4166;
                                _11881 = _4168;
                                _11883 = _4170;
                                _11885 = _4172;
                                _11887 = _4174;
                                _11889 = _4176;
                                _11891 = _4178;
                                _11893 = _4180;
                                _11895 = _4182;
                                _11897 = _4184;
                                _11899 = _4186;
                                _11901 = _4188;
                                _11903 = _4190;
                                _11905 = _4192;
                                _11907 = _4194;
                                _11909 = _4196;
                                break;
                            }
                            else
                            {
                                uint _4152 = _4151 + 1u;
                                if (_4152 < 4096u)
                                {
                                    _4151 = _4152;
                                    _4153 = _4154;
                                    _4155 = _4156;
                                    _4157 = _4158;
                                    _4159 = _4160;
                                    _4161 = _4162;
                                    _4163 = _4164;
                                    _4165 = _4166;
                                    _4167 = _4168;
                                    _4169 = _4170;
                                    _4171 = _4172;
                                    _4173 = _4174;
                                    _4175 = _4176;
                                    _4177 = _4178;
                                    _4179 = _4180;
                                    _4181 = _4182;
                                    _4183 = _4184;
                                    _4185 = _4186;
                                    _4187 = _4188;
                                    _4189 = _4190;
                                    _4191 = _4192;
                                    _4193 = _4194;
                                    _4195 = _4196;
                                    _4197 = _4198;
                                    continue;
                                }
                                else
                                {
                                    _11805 = true;
                                    _11867 = _4154;
                                    _11869 = _4156;
                                    _11871 = _4158;
                                    _11873 = _4160;
                                    _11875 = _4162;
                                    _11877 = _4164;
                                    _11879 = _4166;
                                    _11881 = _4168;
                                    _11883 = _4170;
                                    _11885 = _4172;
                                    _11887 = _4174;
                                    _11889 = _4176;
                                    _11891 = _4178;
                                    _11893 = _4180;
                                    _11895 = _4182;
                                    _11897 = _4184;
                                    _11899 = _4186;
                                    _11901 = _4188;
                                    _11903 = _4190;
                                    _11905 = _4192;
                                    _11907 = _4194;
                                    _11909 = _4196;
                                    break;
                                }
                            }
                        }
                        if (_11805)
                        {
                            _11801 = false;
                            _11821 = _793;
                            _11823 = _793;
                            _11825 = _793;
                            _11827 = _793;
                            _11829 = _793;
                            _11831 = _793;
                            _11833 = _793;
                            _11835 = _793;
                            _11837 = _793;
                            _11839 = _793;
                            _11841 = _793;
                            _11843 = _793;
                            _11845 = _793;
                            _11847 = _793;
                            _11849 = _793;
                            _11851 = _793;
                            _11853 = _793;
                            _11855 = _793;
                            _11857 = _793;
                            _11859 = _793;
                            _11861 = _793;
                            _11863 = _793;
                            _11865 = _793;
                            break;
                        }
                        _11978 = _11867;
                        _11980 = _11869;
                        _11982 = _11871;
                        _11984 = _11873;
                        _11986 = _11875;
                        _11988 = _11877;
                        _11990 = _11879;
                        _11992 = _11881;
                        _11994 = _11883;
                        _11996 = _11885;
                        _11998 = _11887;
                        _12000 = _11889;
                        _12002 = _11891;
                        _12004 = _11893;
                        _12006 = _11895;
                        _12008 = _11897;
                        _12010 = _11899;
                        _12012 = _11901;
                        _12014 = _11903;
                        _12016 = _11905;
                        _12018 = _11907;
                        _12020 = _11909;
                    }
                    _11979 = _11978;
                    _11981 = _11980;
                    _11983 = _11982;
                    _11985 = _11984;
                    _11987 = _11986;
                    _11989 = _11988;
                    _11991 = _11990;
                    _11993 = _11992;
                    _11995 = _11994;
                    _11997 = _11996;
                    _11999 = _11998;
                    _12001 = _12000;
                    _12003 = _12002;
                    _12005 = _12004;
                    _12007 = _12006;
                    _12009 = _12008;
                    _12011 = _12010;
                    _12013 = _12012;
                    _12015 = _12014;
                    _12017 = _12016;
                    _12019 = _12018;
                    _12021 = _12020;
                }
                _5132 = _11979;
                _5133 = _11981;
                _5134 = _11983;
                _5135 = _11985;
                _5136 = _11987;
                _5137 = _11989;
                _5138 = _11991;
                _5139 = _11993;
                _5140 = _11995;
                _5141 = _11997;
                _5142 = _11999;
                _5143 = _12001;
                _5144 = _12003;
                _5145 = _12005;
                _5146 = _12007;
                _5147 = _12009;
                _5148 = _12011;
                _5149 = _12013;
                _5150 = _12015;
                _5151 = _12017;
                _5152 = _12019;
                _5153 = _12021;
            }
            else
            {
                _5132 = _4056;
                _5133 = _4074;
                _5134 = _4077;
                _5135 = _2180;
                _5136 = _2175;
                _5137 = _2170;
                _5138 = _3500;
                _5139 = _3501;
                _5140 = _3502;
                _5141 = _4053;
                _5142 = _4050;
                _5143 = _4047;
                _5144 = _4105;
                _5145 = _4088;
                _5146 = _4082;
                _5147 = _4085;
                _5148 = _4097;
                _5149 = _4091;
                _5150 = _4111;
                _5151 = 0u;
                _5152 = _4094;
                _5153 = _4094;
            }
            float _5154 = asfloat(_5152);
            bool _5155 = 0.0f < _5154;
            precise float _5156 = 1.0f / _5154;
            float _5157 = _5155 ? _5156 : _5154;
            float _5158 = asfloat(_5144);
            precise float _5159 = _5157 * _5158;
            bool _5160 = _5157 == 0.0f;
            float _5164 = _5155 ? (_5159) : _5158;
            float _5165 = asfloat(_5153);
            precise float _5166 = _5157 * _5165;
            float _5170 = _5155 ? ((_5160 || (_5165 == 0.0f)) ? 0.0f : _5166) : 1.0f;
            uint _5171 = asuint(_5170);
            float _5172 = asfloat(_5150);
            precise float _5173 = _5157 * _5172;
            float _5177 = _5155 ? ((_5160 || (_5172 == 0.0f)) ? 0.0f : _5173) : _5172;
            float _5178 = asfloat(_5149);
            precise float _5179 = _5157 * _5178;
            float _5183 = _5155 ? ((_5160 || (_5178 == 0.0f)) ? 0.0f : _5179) : _5178;
            float _5184 = asfloat(_5148);
            precise float _5185 = _5157 * _5184;
            float _5189 = _5155 ? ((_5160 || (_5184 == 0.0f)) ? 0.0f : _5185) : _5184;
            float _5190 = asfloat(_5146);
            precise float _5191 = _5157 * _5190;
            float _5195 = _5155 ? ((_5160 || (_5190 == 0.0f)) ? 0.0f : _5191) : _5190;
            float _5196 = asfloat(_5147);
            precise float _5197 = _5157 * _5196;
            float _5201 = _5155 ? ((_5160 || (_5196 == 0.0f)) ? 0.0f : _5197) : _5196;
            float _5202 = asfloat(_5145);
            precise float _5203 = _5157 * _5202;
            float _5207 = _5155 ? (_5203) : _5202;
            float _5209 = clamp(mad(_3870.x, _1711, _3870.y), 0.0f, 1.0f);
            uint _5476;
            uint _5477;
            uint _5478;
            uint _5479;
            uint _5480;
            if (1.0f > _5209)
            {
                uint _11972;
                uint _11973;
                uint _11974;
                uint _11975;
                uint _11976;
                uint _11977;
                if (((0.0f < _5189) || (0.0f > _5189)) ? (!((0.0f < _5183) || (0.0f > _5183))) : true)
                {
                    _11972 = _5132;
                    _11973 = _5133;
                    _11974 = _5134;
                    _11975 = _5141;
                    _11976 = _5142;
                    _11977 = _5143;
                }
                else
                {
                    precise float _5219 = 1.0f / _5189;
                    uint _5223 = min((_122 + 480u), 2147483584u) >> 2u;
                    float4 _5231 = asfloat(uint4(_793, _793, bab_123.Load((_5223 + 2u) << 2u), bab_123.Load((_5223 + 3u) << 2u)));
                    float _5232 = _5231.z;
                    float _5233 = _5231.w;
                    precise float _5234 = _5232 * _1741;
                    bool _5235 = _5232 == 0.0f;
                    float _5237 = (_5235 || _1748) ? 0.0f : _5234;
                    uint _5238 = asuint(_3870.z) * 3u;
                    precise float _5239 = _5232 * _1740;
                    float _5241 = (_5235 || _1744) ? 0.0f : _5239;
                    precise float _5243 = _5233 * _1742;
                    float _5247 = ((_5233 == 0.0f) || (_1742 == 0.0f)) ? 0.0f : _5243;
                    precise float _5256 = _3892 * _5177;
                    bool _5258 = _5177 == 0.0f;
                    float _5260 = ((_3892 == 0.0f) || _5258) ? 0.0f : _5256;
                    uint _5262 = ((uint((uint64_t(_5238) | (uint64_t(uint(int(_5238) >> int(31u))) << 32ull)) << 2ull) + 19972u) - 19956u) >> 2u;
                    uint _5267 = _5238 + 1u;
                    precise float _5268 = _3875 + (-1.0f);
                    precise float _5270 = _3893 * _5177;
                    float _5273 = ((_3893 == 0.0f) || _5258) ? 0.0f : _5270;
                    precise float _5280 = _3894 * _5177;
                    float _5283 = ((_3894 == 0.0f) || _5258) ? 0.0f : _5280;
                    precise float _5285 = _5268 * _5260;
                    bool _5286 = _5268 == 0.0f;
                    bool _5287 = _5260 == 0.0f;
                    uint _5291 = ((uint((uint64_t(_5267) | (uint64_t(uint(int(_5267) >> int(31u))) << 32ull)) << 2ull) + 19972u) - 19956u) >> 2u;
                    uint _5296 = _5238 + 2u;
                    precise float _5297 = _5268 * _5273;
                    bool _5298 = _5273 == 0.0f;
                    precise float _5302 = (-0.0f) - ((_5286 || _5287) ? 0.0f : _5285);
                    precise float _5310 = _5268 * _5283;
                    bool _5311 = _5283 == 0.0f;
                    precise float _5315 = _3875 * _5260;
                    bool _5316 = _3875 == 0.0f;
                    uint _5320 = ((uint((uint64_t(_5296) | (uint64_t(uint(int(_5296) >> int(31u))) << 32ull)) << 2ull) + 19972u) - 19956u) >> 2u;
                    uint _5325 = _5238 + 3u;
                    precise float _5326 = _3875 * _5273;
                    precise float _5330 = _3875 * _5283;
                    precise float _5339 = (-0.0f) - ((_5316 || _5287) ? 0.0f : _5315);
                    precise float _5342 = (-0.0f) - ((_5286 || _5298) ? 0.0f : _5297);
                    uint _5345 = ((uint((uint64_t(_5325) | (uint64_t(uint(int(_5325) >> int(31u))) << 32ull)) << 2ull) + 19972u) - 19956u) >> 2u;
                    uint _5350 = _5238 + 4u;
                    precise float _5351 = (-0.0f) - ((_5316 || _5298) ? 0.0f : _5326);
                    precise float _5354 = (-0.0f) - ((_5286 || _5311) ? 0.0f : _5310);
                    precise float _5362 = (-0.0f) - ((_5316 || _5311) ? 0.0f : _5330);
                    uint _5365 = _5238 + 5u;
                    uint _5367 = ((uint((uint64_t(_5350) | (uint64_t(uint(int(_5350) >> int(31u))) << 32ull)) << 2ull) + 19972u) - 19956u) >> 2u;
                    uint _5387 = ((uint((uint64_t(_5365) | (uint64_t(uint(int(_5365) >> int(31u))) << 32ull)) << 2ull) + 19972u) - 19956u) >> 2u;
                    float4 _5412 = tex3d_100_1376.SampleLevel(_58, float3(mad(asfloat(_70[(_5262 > 66u) ? 66u : _5262]), _5177, mad(_5237, 4.0f, _5339)), mad(asfloat(_70[(_5291 > 66u) ? 66u : _5291]), _5177, mad(_5241, 4.0f, _5351)), mad(asfloat(_70[(_5320 > 66u) ? 66u : _5320]), _5177, mad(_5247, 4.0f, _5362))), 0.0f);
                    float _5414 = _5412.x;
                    precise float _5418 = _5414 - _5183;
                    precise float _5419 = tex3d_100_1376.SampleLevel(_58, float3(mad(asfloat(_70[(_5345 > 66u) ? 66u : _5345]), _5177, mad(_5237, 4.0f, _5302)), mad(asfloat(_70[(_5367 > 66u) ? 66u : _5367]), _5177, mad(_5241, 4.0f, _5342)), mad(asfloat(_70[(_5387 > 66u) ? 66u : _5387]), _5177, mad(_5247, 4.0f, _5354))), 0.0f).x - _5414;
                    float _5420 = mad(_3875, _5419, _5418);
                    precise float _5421 = _5420 * _5219;
                    float _5426 = clamp(_5421, 0.0f, 1.0f);
                    precise float _5427 = _5426 * _5426;
                    precise float _5428 = (-2.0f) * _5426;
                    precise float _5429 = _5428 + 3.0f;
                    precise float _5431 = _5427 * _5429;
                    precise float _5436 = (-0.0f) - _5427;
                    float _5438 = mad(mad(_5436, _5429, 1.0f), _5209, _5431);
                    float _5439 = asfloat(_5143);
                    precise float _5440 = _5438 * _5439;
                    float _5446 = asfloat(_5142);
                    precise float _5447 = _5438 * _5446;
                    float _5452 = asfloat(_5141);
                    precise float _5453 = _5438 * _5452;
                    float _5458 = asfloat(_5132);
                    precise float _5459 = _5438 * _5458;
                    float _5464 = asfloat(_5133);
                    precise float _5465 = _5438 * _5464;
                    float _5470 = asfloat(_5134);
                    precise float _5471 = _5438 * _5470;
                    _11972 = asuint(_5459);
                    _11973 = asuint(_5465);
                    _11974 = asuint(_5471);
                    _11975 = asuint(_5453);
                    _11976 = asuint(_5447);
                    _11977 = asuint(_5440);
                }
                _5476 = _11972;
                _5477 = _11973;
                _5478 = _11974;
                _5479 = _11975;
                _5480 = _11976;
                _1710 = _11977;
            }
            else
            {
                _5476 = _5132;
                _5477 = _5133;
                _5478 = _5134;
                _5479 = _5141;
                _5480 = _5142;
                _1710 = _5143;
            }
            uint _5500 = min((_5494 + 528u), 2147483584u) >> 2u;
            float4 _5513 = asfloat(uint4(ld_a64, ld_a65, ld_a66, ld_a67));
            float _5514 = _5513.x;
            uint _5520 = min((_5494 + 544u), 2147483584u) >> 2u;
            float4 _5533 = asfloat(uint4(ld_a68, ld_a69, ld_a70, ld_a71));
            float _5534 = _5533.x;
            uint _5541 = min((_5494 + 560u), 2147483584u) >> 2u;
            float4 _5554 = asfloat(uint4(ld_a72, ld_a73, ld_a74, ld_a75));
            float _5555 = _5554.x;
            precise float _5559 = _5514 * _4112;
            bool _5561 = _4112 == 0.0f;
            precise float _5564 = _5534 * _4112;
            precise float _5568 = _5555 * _4112;
            precise float _5578 = _5513.w + mad(_5513.z, _4114, mad(_5513.y, _4113, ((_5514 == 0.0f) || _5561) ? 0.0f : _5559));
            precise float _5579 = _5533.w + mad(_5533.z, _4114, mad(_5533.y, _4113, ((_5534 == 0.0f) || _5561) ? 0.0f : _5564));
            precise float _5580 = _5554.w + mad(_5554.z, _4114, mad(_5554.y, _4113, _5568));
            float _5581 = mad(_5578, 2.0f, -1.0f);
            float _5583 = mad(_5579, 2.0f, -1.0f);
            uint _5589 = 2147483647u & asuint(_5581);
            uint _5590 = 2147483647u & asuint(_5583);
            uint _5630;
            uint _5631;
            uint _5632;
            uint _5633;
            if ((abs(_5583) > 1.0f) || (abs(_5581) > 1.0f))
            {
                _5630 = 1065353216u;
                _5631 = 0u;
                _5632 = 0u;
                _5633 = 0u;
            }
            else
            {
                float4 _5605 = tex2d_100_2048.SampleLevel(_54, float2(_5578, _5579), 1.0f);
                precise float _5622 = (-0.89999997615814208984375f) + ((((_5589 | _5590) & 2147483647u) == 0u) ? asfloat(_5589 & _5590) : max(asfloat(_5589), asfloat(_5590)));
                precise float _5624 = 10.0f * _5622;
                _5630 = asuint(clamp(_5624, 0.0f, 1.0f));
                _5631 = asuint(_5605.x);
                _5632 = asuint(_5605.y);
                _5633 = asuint(_5605.z);
            }
            precise float _5636 = (-0.0f) - asfloat(_5631);
            float _5637 = mad(asfloat(_5632), _5580, _5636);
            float _5642 = ((asuint(_5637) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _5637);
            uint _5646 = _5633 | asuint(_5642);
            float _5650 = ((_5646 & 2147483647u) == 0u) ? asfloat(_5646) : min(asfloat(_5633), _5642);
            precise float _5651 = (-1.44269502162933349609375f) * _5650;
            uint _5657 = min((_122 + 1088u), 2147483584u) >> 2u;
            float3 _5665 = asfloat(uint3(_793, ld_a76, ld_a77));
            uint _5671 = min((_122 + 2960u), 2147483584u) >> 2u;
            float4 _5679 = asfloat(uint4(_793, _793, ld_a78, ld_a79));
            precise float _5693 = _5665.y + exp2(_5651);
            float _5696 = clamp(mad(_1711, _5679.z, _5679.w), 0.0f, 1.0f);
            bool _5697 = (uint4(_793, _793, _793, ld_a80)).w == 0u;
            float _5702 = clamp(((asuint(_5693) & 2147483647u) == 0u) ? _5693 : max(_5693, _5693), 0.0f, 1.0f);
            precise float _5703 = 1.0f - _5693;
            float _5704 = clamp(_5703, 0.0f, 1.0f);
            precise float _5705 = _5696 * _5170;
            float _5709 = _5705;
            uint _5710 = asuint(_5709);
            precise float _5711 = _5665.z - _5702;
            float _5712 = asfloat(_5630);
            precise float _5713 = _5704 * _5712;
            float _5718 = mad(_5711, _5712, _5702);
            uint _7236;
            uint _7237;
            uint _7238;
            uint _7239;
            uint _7240;
            uint _7241;
            if (_5697)
            {
                _7236 = 1065353216u;
                _7237 = 1065353216u;
                _7238 = 1065353216u;
                _7239 = _5710;
                _7240 = _5710;
                _7241 = _5710;
            }
            else
            {
                uint _11941;
                uint _11944;
                uint _11947;
                uint _11950;
                uint _11953;
                uint _11956;
                if (_1310 > _1732)
                {
                    precise float _5720 = (-16.0f) + _1711;
                    precise float _5722 = 0.071428574621677398681640625f * _5720;
                    uint _5751 = 272u + _5750;
                    uint _5760 = 276u + _5750;
                    uint _5769 = 280u + _5750;
                    uint _5788 = (uint2(_793, bab_5495.Load(((min((_5494 + 448u), 2147483584u) >> 2u) + 1u) << 2u))).y;
                    float3 _5797 = asfloat(uint3(_793, _793, bab_5495.Load(((min((_5494 + 368u), 2147483584u) >> 2u) + 2u) << 2u)));
                    float _5798 = _5797.z;
                    precise float _5799 = (-0.0f) - asfloat(bab_5739.Load(min(((_5760 < _5750) ? 276u : _5760), 2147483584u)));
                    precise float _5800 = _1227 * _5799;
                    bool _5804 = _5788 != 0u;
                    precise float _5805 = _5798 + _5798;
                    precise float _5806 = (-0.0f) - asfloat(bab_5739.Load(min(((_5751 < _5750) ? 272u : _5751), 2147483584u)));
                    precise float _5809 = 0.5f - _5805;
                    precise float _5810 = (-0.0f) - asfloat(bab_5739.Load(min(((_5769 < _5750) ? 280u : _5769), 2147483584u)));
                    float _5811 = mad(_1235, _5810, mad(_1231, _5806, (_1369 || (_5799 == 0.0f)) ? 0.0f : _5800));
                    uint _5813 = min(_5494, 2147483584u) >> 2u;
                    float3 _5823 = asfloat(uint3(bab_5495.Load((_5813) << 2u), bab_5495.Load((_5813 + 1u) << 2u), bab_5495.Load((_5813 + 2u) << 2u)));
                    float _5824 = _5823.x;
                    float _5825 = _5823.y;
                    float _5826 = _5823.z;
                    uint _5829 = min((_5494 + 16u), 2147483584u) >> 2u;
                    float3 _5839 = asfloat(uint3(bab_5495.Load((_5829) << 2u), bab_5495.Load((_5829 + 1u) << 2u), bab_5495.Load((_5829 + 2u) << 2u)));
                    float _5840 = _5839.x;
                    float _5841 = _5839.y;
                    float _5842 = _5839.z;
                    uint _5845 = min((_5494 + 32u), 2147483584u) >> 2u;
                    float3 _5855 = asfloat(uint3(bab_5495.Load((_5845) << 2u), bab_5495.Load((_5845 + 1u) << 2u), bab_5495.Load((_5845 + 2u) << 2u)));
                    float _5856 = _5855.x;
                    float _5857 = _5855.y;
                    float _5858 = _5855.z;
                    precise float _5859 = _5811 * _5811;
                    precise float _5865 = _1339 + (-2.0f);
                    precise float _5866 = (-0.0f) - mad(mad(_5859, -0.698131024837493896484375f, -0.872663974761962890625f), _5811, 1.57079637050628662109375f);
                    precise float _5867 = 0.3183098733425140380859375f * _5866;
                    precise float _5871 = ((_5866 == 0.0f) ? 0.0f : _5867) + 1.0f;
                    float _5872 = clamp(_5871, 0.0f, 1.0f);
                    precise float _5873 = _5824 * _4112;
                    bool _5874 = _5824 == 0.0f;
                    precise float _5877 = _5825 * _4112;
                    bool _5878 = _5825 == 0.0f;
                    precise float _5881 = _5826 * _4112;
                    bool _5882 = _5826 == 0.0f;
                    uint _5892 = min((_5494 + 144u), 2147483584u) >> 2u;
                    float3 _5902 = asfloat(uint3(bab_5495.Load((_5892) << 2u), bab_5495.Load((_5892 + 1u) << 2u), bab_5495.Load((_5892 + 2u) << 2u)));
                    float _5903 = _5902.x;
                    float _5904 = _5902.y;
                    float _5905 = _5902.z;
                    uint _5908 = min((_5494 + 160u), 2147483584u) >> 2u;
                    float3 _5918 = asfloat(uint3(bab_5495.Load((_5908) << 2u), bab_5495.Load((_5908 + 1u) << 2u), bab_5495.Load((_5908 + 2u) << 2u)));
                    float _5919 = _5918.x;
                    float _5920 = _5918.y;
                    float _5921 = _5918.z;
                    uint _5924 = min((_5494 + 176u), 2147483584u) >> 2u;
                    float3 _5934 = asfloat(uint3(bab_5495.Load((_5924) << 2u), bab_5495.Load((_5924 + 1u) << 2u), bab_5495.Load((_5924 + 2u) << 2u)));
                    float _5935 = _5934.x;
                    float _5936 = _5934.y;
                    float _5937 = _5934.z;
                    uint _5940 = min((_5494 + 192u), 2147483584u) >> 2u;
                    float3 _5950 = asfloat(uint3(bab_5495.Load((_5940) << 2u), bab_5495.Load((_5940 + 1u) << 2u), bab_5495.Load((_5940 + 2u) << 2u)));
                    float _5951 = _5950.x;
                    float _5952 = _5950.y;
                    float _5953 = _5950.z;
                    uint _5957 = min((_5494 + 208u), 2147483584u) >> 2u;
                    float3 _5967 = asfloat(uint3(bab_5495.Load((_5957) << 2u), bab_5495.Load((_5957 + 1u) << 2u), bab_5495.Load((_5957 + 2u) << 2u)));
                    float _5968 = _5967.x;
                    uint _5969 = asuint(_5968);
                    float _5970 = _5967.y;
                    uint _5971 = asuint(_5970);
                    float _5972 = _5967.z;
                    uint _5973 = asuint(_5972);
                    uint _5976 = min((_5494 + 224u), 2147483584u) >> 2u;
                    float3 _5986 = asfloat(uint3(bab_5495.Load((_5976) << 2u), bab_5495.Load((_5976 + 1u) << 2u), bab_5495.Load((_5976 + 2u) << 2u)));
                    float _5987 = _5986.x;
                    float _5988 = _5986.y;
                    float _5989 = _5986.z;
                    uint _5993 = min((_5494 + 240u), 2147483584u) >> 2u;
                    float3 _6003 = asfloat(uint3(bab_5495.Load((_5993) << 2u), bab_5495.Load((_5993 + 1u) << 2u), bab_5495.Load((_5993 + 2u) << 2u)));
                    float _6004 = _6003.x;
                    float _6005 = _6003.y;
                    float _6006 = _6003.z;
                    uint _6009 = min((_5494 + 256u), 2147483584u) >> 2u;
                    float3 _6019 = asfloat(uint3(bab_5495.Load((_6009) << 2u), bab_5495.Load((_6009 + 1u) << 2u), bab_5495.Load((_6009 + 2u) << 2u)));
                    float _6020 = _6019.x;
                    float _6021 = _6019.y;
                    float _6022 = _6019.z;
                    precise float _6023 = (-0.0f) - _5872;
                    float _6025 = mad(_5856, _4114, mad(_5840, _4113, (_5874 || _5561) ? 0.0f : _5873));
                    float _6026 = mad(_5857, _4114, mad(_5841, _4113, (_5878 || _5561) ? 0.0f : _5877));
                    float _6027 = mad(_5858, _4114, mad(_5842, _4113, (_5882 || _5561) ? 0.0f : _5881));
                    float _6029 = round(mad(mad(_6023, _5865, -1.0f), clamp((_5720 == 0.0f) ? 0.0f : _5722, 0.0f, 1.0f), mad(_5872, _5865, 2.0f)));
                    uint _6030 = asuint(_6029);
                    float _6037 = (((1065353216u | _6030) & 2147483647u) == 0u) ? asfloat(1065353216u & _6030) : max(1.0f, _6029);
                    float _6039 = mad(_5903, _6025, _5968);
                    float _6041 = mad(_5904, _6026, _5970);
                    float _6043 = mad(_5905, _6027, _5972);
                    float _6045 = abs(_6039);
                    float _6046 = abs(_6041);
                    uint _6048 = asuint(_6045);
                    uint _6049 = asuint(_6046);
                    float _6055 = (((_6048 | _6049) & 2147483647u) == 0u) ? asfloat(_6048 & _6049) : max(_6045, _6046);
                    uint _6056 = asuint(_6055);
                    uint _6079;
                    if (_5788 == 0u)
                    {
                        _6079 = _6056;
                    }
                    else
                    {
                        precise float _6057 = (-0.5f) + _6043;
                        precise float _6059 = (-0.4000000059604644775390625f) + abs(_6057);
                        float _6065 = ((asuint(_6059) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _6059);
                        precise float _6066 = 5.000000476837158203125f * _6065;
                        float _6069 = (_6065 == 0.0f) ? 0.0f : _6066;
                        uint _6070 = asuint(_6069);
                        _6079 = asuint((((_6070 | _6056) & 2147483647u) == 0u) ? asfloat(_6070 & _6056) : max(_6069, _6055));
                    }
                    uint _6094;
                    if (_5809 > asfloat(_6079))
                    {
                        uint _6082 = 1324u + _284;
                        _6094 = (bab_273.Load(min(((_6082 < _284) ? 1324u : _6082), 2147483584u)) == 1065353216u) ? 9u : 8u;
                    }
                    else
                    {
                        _6094 = 8u;
                    }
                    float _6095 = mad(_5919, _6025, _5987);
                    float _6097 = mad(_5920, _6026, _5988);
                    float _6099 = mad(_5921, _6027, _5989);
                    float _6101 = abs(_6095);
                    float _6102 = abs(_6097);
                    uint _6104 = asuint(_6101);
                    uint _6105 = asuint(_6102);
                    float _6111 = (((_6104 | _6105) & 2147483647u) == 0u) ? asfloat(_6104 & _6105) : max(_6101, _6102);
                    uint _6112 = asuint(_6111);
                    uint _6133;
                    if (_5804)
                    {
                        precise float _6113 = (-0.5f) + _6099;
                        precise float _6115 = (-0.4000000059604644775390625f) + abs(_6113);
                        float _6120 = ((asuint(_6115) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _6115);
                        precise float _6121 = 5.000000476837158203125f * _6120;
                        float _6123 = (_6120 == 0.0f) ? 0.0f : _6121;
                        uint _6124 = asuint(_6123);
                        _6133 = asuint((((_6124 | _6112) & 2147483647u) == 0u) ? asfloat(_6124 & _6112) : max(_6123, _6111));
                    }
                    else
                    {
                        _6133 = _6112;
                    }
                    uint _6137 = (_5809 > asfloat(_6133)) ? (2u | _6094) : _6094;
                    float _6138 = mad(_5935, _6025, _6004);
                    float _6140 = mad(_5936, _6026, _6005);
                    float _6142 = mad(_5937, _6027, _6006);
                    float _6144 = abs(_6138);
                    float _6145 = abs(_6140);
                    uint _6147 = asuint(_6144);
                    uint _6148 = asuint(_6145);
                    float _6154 = (((_6147 | _6148) & 2147483647u) == 0u) ? asfloat(_6147 & _6148) : max(_6144, _6145);
                    uint _6155 = asuint(_6154);
                    uint _6176;
                    if (_5804)
                    {
                        precise float _6156 = (-0.5f) + _6142;
                        precise float _6158 = (-0.4000000059604644775390625f) + abs(_6156);
                        float _6163 = ((asuint(_6158) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _6158);
                        precise float _6164 = 5.000000476837158203125f * _6163;
                        float _6166 = (_6163 == 0.0f) ? 0.0f : _6164;
                        uint _6167 = asuint(_6166);
                        _6176 = asuint((((_6167 | _6155) & 2147483647u) == 0u) ? asfloat(_6167 & _6155) : max(_6166, _6154));
                    }
                    else
                    {
                        _6176 = _6155;
                    }
                    float _6181 = mad(_5952, _6026, _6021);
                    float _6183 = mad(_5951, _6025, _6020);
                    float _6185 = mad(_5953, _6027, _6022);
                    float _6187 = abs(_6183);
                    float _6188 = abs(_6181);
                    uint _6190 = asuint(_6187);
                    uint _6191 = asuint(_6188);
                    float _6197 = (((_6190 | _6191) & 2147483647u) == 0u) ? asfloat(_6190 & _6191) : max(_6187, _6188);
                    uint _6198 = asuint(_6197);
                    uint _6219;
                    if (_5804)
                    {
                        precise float _6199 = (-0.5f) + _6185;
                        precise float _6201 = (-0.4000000059604644775390625f) + abs(_6199);
                        float _6206 = ((asuint(_6201) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _6201);
                        precise float _6207 = 5.000000476837158203125f * _6206;
                        float _6209 = (_6206 == 0.0f) ? 0.0f : _6207;
                        uint _6210 = asuint(_6209);
                        _6219 = asuint((((_6210 | _6198) & 2147483647u) == 0u) ? asfloat(_6210 & _6198) : max(_6209, _6197));
                    }
                    else
                    {
                        _6219 = _6198;
                    }
                    uint _6220 = firstbitlow((_5809 > asfloat(_6176)) ? (4u | _6137) : _6137);
                    bool _6221 = 1u == _6220;
                    bool _6222 = 2u == _6220;
                    bool _6223 = 3u == _6220;
                    precise float _6228 = 0.5f + float(int(_6220));
                    uint _6231 = _6222 ? asuint(_6142) : (_6221 ? asuint(_6099) : asuint(_6043));
                    uint _6233 = _6223 ? asuint(_6183) : (_6222 ? asuint(_6138) : (_6221 ? asuint(_6095) : asuint(_6039)));
                    uint _6234 = _6223 ? asuint(_6185) : _6231;
                    precise float _6236 = _6228 + asfloat(_6223 ? asuint(_6181) : (_6222 ? asuint(_6140) : (_6221 ? asuint(_6097) : asuint(_6041))));
                    precise float _6238 = 0.5f + asfloat(_6233);
                    uint _6239 = asuint(_6238);
                    precise float _6240 = 0.25f * _6236;
                    float _6242 = (_6236 == 0.0f) ? 0.0f : _6240;
                    uint _6243 = asuint(_6242);
                    bool _6244 = 1.0f < _6037;
                    uint _7091;
                    uint _7092;
                    uint _7093;
                    uint _7094;
                    uint _7095;
                    uint _7096;
                    uint _7097;
                    uint _7098;
                    uint _7099;
                    uint _7100;
                    uint _7101;
                    uint _7102;
                    if (_6244)
                    {
                        precise float _6245 = _1730 + _1711;
                        precise float _6249 = 1.0f / _6037;
                        precise float _6252 = _725 + mad(_1711, _600, _876);
                        precise float _6254 = _726 + mad(_1711, _601, _829);
                        precise float _6255 = _725 + mad(_6245, _600, _876);
                        precise float _6256 = _726 + mad(_6245, _601, _829);
                        precise float _6257 = _727 + mad(_6245, _602, _831);
                        precise float _6258 = _727 + mad(_1711, _602, _831);
                        precise float _6259 = _1181 * _6249;
                        bool _6261 = _6249 == 0.0f;
                        float _6263 = ((_1181 == 0.0f) || _6261) ? 0.0f : _6259;
                        precise float _6264 = _5824 * _6252;
                        bool _6265 = _6252 == 0.0f;
                        precise float _6268 = _5825 * _6252;
                        precise float _6271 = _5826 * _6252;
                        precise float _6274 = _5824 * _6255;
                        bool _6275 = _6255 == 0.0f;
                        precise float _6278 = _5825 * _6255;
                        precise float _6281 = _5826 * _6255;
                        float _6290 = mad(_5856, _6258, mad(_5840, _6254, (_5874 || _6265) ? 0.0f : _6264));
                        float _6292 = mad(_5857, _6258, mad(_5841, _6254, (_5878 || _6265) ? 0.0f : _6268));
                        float _6294 = mad(_5858, _6258, mad(_5842, _6254, (_5882 || _6265) ? 0.0f : _6271));
                        precise float _6295 = (-1.0f) + _1181;
                        precise float _6297 = mad(_5856, _6257, mad(_5840, _6256, (_5874 || _6275) ? 0.0f : _6274)) - _6290;
                        uint _6298 = asuint(_6297);
                        precise float _6299 = mad(_5857, _6257, mad(_5841, _6256, (_5878 || _6275) ? 0.0f : _6278)) - _6292;
                        uint _6300 = asuint(_6299);
                        precise float _6301 = _6295 + _6037;
                        uint _6302 = asuint(_6301);
                        precise float _6303 = mad(_5858, _6257, mad(_5842, _6256, (_5882 || _6275) ? 0.0f : _6281)) - _6294;
                        float _6304 = mad(_6263, _6297, _6290);
                        uint _6305 = asuint(_6304);
                        float _6306 = mad(_6263, _6299, _6292);
                        precise float _6307 = _6301 * _6249;
                        float _6310 = ((_6301 == 0.0f) || _6261) ? 0.0f : _6307;
                        float _6311 = mad(_6263, _6303, _6294);
                        float _6312 = mad(_5903, _6304, _5968);
                        float _6314 = mad(_5904, _6306, _5970);
                        float _6316 = mad(_6310, _6297, _6290);
                        float _6317 = mad(_6310, _6299, _6292);
                        float _6318 = mad(_6310, _6303, _6294);
                        float _6319 = mad(_5905, _6311, _5972);
                        float _6321 = abs(_6312);
                        float _6322 = abs(_6314);
                        uint _6324 = asuint(_6321);
                        uint _6325 = asuint(_6322);
                        float _6331 = (((_6324 | _6325) & 2147483647u) == 0u) ? asfloat(_6324 & _6325) : max(_6321, _6322);
                        uint _6332 = asuint(_6331);
                        uint _6353;
                        if (_5804)
                        {
                            precise float _6333 = (-0.5f) + _6319;
                            precise float _6335 = (-0.4000000059604644775390625f) + abs(_6333);
                            float _6340 = ((asuint(_6335) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _6335);
                            precise float _6341 = 5.000000476837158203125f * _6340;
                            float _6343 = (_6340 == 0.0f) ? 0.0f : _6341;
                            uint _6344 = asuint(_6343);
                            _6353 = asuint((((_6344 | _6332) & 2147483647u) == 0u) ? asfloat(_6344 & _6332) : max(_6343, _6331));
                        }
                        else
                        {
                            _6353 = _6332;
                        }
                        uint _6367;
                        if (_5809 > asfloat(_6353))
                        {
                            uint _6356 = 1324u + _284;
                            _6367 = (bab_273.Load(min(((_6356 < _284) ? 1324u : _6356), 2147483584u)) == 1065353216u) ? 9u : 8u;
                        }
                        else
                        {
                            _6367 = 8u;
                        }
                        float _6368 = mad(_5919, _6304, _5987);
                        float _6370 = mad(_5920, _6306, _5988);
                        float _6372 = mad(_5921, _6311, _5989);
                        float _6374 = abs(_6368);
                        float _6375 = abs(_6370);
                        uint _6377 = asuint(_6374);
                        uint _6378 = asuint(_6375);
                        float _6384 = (((_6377 | _6378) & 2147483647u) == 0u) ? asfloat(_6377 & _6378) : max(_6374, _6375);
                        uint _6385 = asuint(_6384);
                        uint _6406;
                        if (_5804)
                        {
                            precise float _6386 = (-0.5f) + _6372;
                            precise float _6388 = (-0.4000000059604644775390625f) + abs(_6386);
                            float _6393 = ((asuint(_6388) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _6388);
                            precise float _6394 = 5.000000476837158203125f * _6393;
                            float _6396 = (_6393 == 0.0f) ? 0.0f : _6394;
                            uint _6397 = asuint(_6396);
                            _6406 = asuint((((_6397 | _6385) & 2147483647u) == 0u) ? asfloat(_6397 & _6385) : max(_6396, _6384));
                        }
                        else
                        {
                            _6406 = _6385;
                        }
                        uint _6410 = (_5809 > asfloat(_6406)) ? (2u | _6367) : _6367;
                        float _6411 = mad(_5935, _6304, _6004);
                        float _6413 = mad(_5936, _6306, _6005);
                        float _6415 = mad(_5937, _6311, _6006);
                        float _6417 = abs(_6411);
                        float _6418 = abs(_6413);
                        uint _6420 = asuint(_6417);
                        uint _6421 = asuint(_6418);
                        float _6427 = (((_6420 | _6421) & 2147483647u) == 0u) ? asfloat(_6420 & _6421) : max(_6417, _6418);
                        uint _6428 = asuint(_6427);
                        uint _6449;
                        if (_5804)
                        {
                            precise float _6429 = (-0.5f) + _6415;
                            precise float _6431 = (-0.4000000059604644775390625f) + abs(_6429);
                            float _6436 = ((asuint(_6431) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _6431);
                            precise float _6437 = 5.000000476837158203125f * _6436;
                            float _6439 = (_6436 == 0.0f) ? 0.0f : _6437;
                            uint _6440 = asuint(_6439);
                            _6449 = asuint((((_6440 | _6428) & 2147483647u) == 0u) ? asfloat(_6440 & _6428) : max(_6439, _6427));
                        }
                        else
                        {
                            _6449 = _6428;
                        }
                        float _6454 = mad(_5951, _6304, _6020);
                        float _6456 = mad(_5952, _6306, _6021);
                        float _6458 = mad(_5953, _6311, _6022);
                        float _6460 = abs(_6454);
                        float _6461 = abs(_6456);
                        uint _6463 = asuint(_6460);
                        uint _6464 = asuint(_6461);
                        float _6470 = (((_6463 | _6464) & 2147483647u) == 0u) ? asfloat(_6463 & _6464) : max(_6460, _6461);
                        uint _6471 = asuint(_6470);
                        uint _6492;
                        if (_5804)
                        {
                            precise float _6472 = (-0.5f) + _6458;
                            precise float _6474 = (-0.4000000059604644775390625f) + abs(_6472);
                            float _6479 = ((asuint(_6474) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _6474);
                            precise float _6480 = 5.000000476837158203125f * _6479;
                            float _6482 = (_6479 == 0.0f) ? 0.0f : _6480;
                            uint _6483 = asuint(_6482);
                            _6492 = asuint((((_6483 | _6471) & 2147483647u) == 0u) ? asfloat(_6483 & _6471) : max(_6482, _6470));
                        }
                        else
                        {
                            _6492 = _6471;
                        }
                        uint _6493 = firstbitlow((_5809 > asfloat(_6449)) ? (4u | _6410) : _6410);
                        bool _6494 = 1u == _6493;
                        bool _6495 = 2u == _6493;
                        bool _6496 = 3u == _6493;
                        precise float _6503 = 0.5f + float(int(_6493));
                        float _6507 = mad(_5903, _6316, _5968);
                        float _6509 = mad(_5904, _6317, _5970);
                        precise float _6512 = _6503 + asfloat(_6496 ? asuint(_6456) : (_6495 ? asuint(_6413) : (_6494 ? asuint(_6370) : asuint(_6314))));
                        float _6514 = mad(_5905, _6318, _5972);
                        precise float _6517 = 0.5f + asfloat(_6496 ? asuint(_6454) : (_6495 ? asuint(_6411) : (_6494 ? asuint(_6368) : asuint(_6312))));
                        float _6518 = abs(_6507);
                        float _6519 = abs(_6509);
                        uint _6521 = asuint(_6518);
                        uint _6522 = asuint(_6519);
                        float _6528 = (((_6521 | _6522) & 2147483647u) == 0u) ? asfloat(_6521 & _6522) : max(_6518, _6519);
                        uint _6529 = asuint(_6528);
                        precise float _6530 = 0.25f * _6512;
                        float _6532 = (_6512 == 0.0f) ? 0.0f : _6530;
                        uint _6553;
                        if (_5804)
                        {
                            precise float _6533 = (-0.5f) + _6514;
                            precise float _6535 = (-0.4000000059604644775390625f) + abs(_6533);
                            float _6540 = ((asuint(_6535) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _6535);
                            precise float _6541 = 5.000000476837158203125f * _6540;
                            float _6543 = (_6540 == 0.0f) ? 0.0f : _6541;
                            uint _6544 = asuint(_6543);
                            _6553 = asuint((((_6544 | _6529) & 2147483647u) == 0u) ? asfloat(_6544 & _6529) : max(_6543, _6528));
                        }
                        else
                        {
                            _6553 = _6529;
                        }
                        uint _6567;
                        if (_5809 > asfloat(_6553))
                        {
                            uint _6556 = 1324u + _284;
                            _6567 = (bab_273.Load(min(((_6556 < _284) ? 1324u : _6556), 2147483584u)) == 1065353216u) ? 9u : 8u;
                        }
                        else
                        {
                            _6567 = 8u;
                        }
                        float _6568 = mad(_5919, _6316, _5987);
                        float _6570 = mad(_5920, _6317, _5988);
                        float _6572 = mad(_5921, _6318, _5989);
                        float _6574 = abs(_6568);
                        float _6575 = abs(_6570);
                        uint _6577 = asuint(_6574);
                        uint _6578 = asuint(_6575);
                        float _6584 = (((_6577 | _6578) & 2147483647u) == 0u) ? asfloat(_6577 & _6578) : max(_6574, _6575);
                        uint _6585 = asuint(_6584);
                        uint _6606;
                        if (_5804)
                        {
                            precise float _6586 = (-0.5f) + _6572;
                            precise float _6588 = (-0.4000000059604644775390625f) + abs(_6586);
                            float _6593 = ((asuint(_6588) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _6588);
                            precise float _6594 = 5.000000476837158203125f * _6593;
                            float _6596 = (_6593 == 0.0f) ? 0.0f : _6594;
                            uint _6597 = asuint(_6596);
                            _6606 = asuint((((_6597 | _6585) & 2147483647u) == 0u) ? asfloat(_6597 & _6585) : max(_6596, _6584));
                        }
                        else
                        {
                            _6606 = _6585;
                        }
                        uint _6610 = (_5809 > asfloat(_6606)) ? (2u | _6567) : _6567;
                        float _6611 = mad(_5935, _6316, _6004);
                        float _6613 = mad(_5936, _6317, _6005);
                        float _6615 = mad(_5937, _6318, _6006);
                        float _6617 = abs(_6611);
                        float _6618 = abs(_6613);
                        uint _6620 = asuint(_6617);
                        uint _6621 = asuint(_6618);
                        float _6627 = (((_6620 | _6621) & 2147483647u) == 0u) ? asfloat(_6620 & _6621) : max(_6617, _6618);
                        uint _6628 = asuint(_6627);
                        uint _6649;
                        if (_5804)
                        {
                            precise float _6629 = (-0.5f) + _6615;
                            precise float _6631 = (-0.4000000059604644775390625f) + abs(_6629);
                            float _6636 = ((asuint(_6631) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _6631);
                            precise float _6637 = 5.000000476837158203125f * _6636;
                            float _6639 = (_6636 == 0.0f) ? 0.0f : _6637;
                            uint _6640 = asuint(_6639);
                            _6649 = asuint((((_6640 | _6628) & 2147483647u) == 0u) ? asfloat(_6640 & _6628) : max(_6639, _6627));
                        }
                        else
                        {
                            _6649 = _6628;
                        }
                        float _6653 = asfloat(_6496 ? asuint(_6458) : (_6495 ? asuint(_6415) : (_6494 ? asuint(_6372) : asuint(_6319))));
                        bool _6654 = 1.0f < _6653;
                        bool _6656 = 0.0f > _6653;
                        uint _6657 = firstbitlow((_5809 > asfloat(_6649)) ? (4u | _6610) : _6610);
                        bool _6658 = 1u == _6657;
                        bool _6659 = 2u == _6657;
                        bool _6660 = 3u == _6657;
                        precise float _6671 = 0.5f + float(int(_6657));
                        uint _6676 = _6660 ? asuint(mad(_5951, _6316, _6020)) : (_6659 ? asuint(_6611) : (_6658 ? asuint(_6568) : asuint(_6507)));
                        precise float _6678 = _6671 + asfloat(_6660 ? asuint(mad(_5952, _6317, _6021)) : (_6659 ? asuint(_6613) : (_6658 ? asuint(_6570) : asuint(_6509))));
                        uint _6679 = _6660 ? asuint(mad(_5953, _6318, _6022)) : (_6659 ? asuint(_6615) : (_6658 ? asuint(_6572) : asuint(_6514)));
                        precise float _6681 = 0.5f + asfloat(_6676);
                        precise float _6682 = 0.25f * _6678;
                        float _6684 = (_6678 == 0.0f) ? 0.0f : _6682;
                        bool _6686 = _6656 ? false : (!_6654);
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
                        if (4294967295u == (_6686 ? (((abs(asfloat(_6686 ? (_6496 ? _6492 : (_6686 ? (_6495 ? _6449 : (_6686 ? (_6494 ? _6406 : _6353) : _6676)) : _6676)) : _6676)) <= 0.5f) && (_6656 ? false : (_6654 ? false : true))) ? 4294967295u : 0u) : 0u))
                        {
                            uint _6744;
                            uint _6745;
                            uint _6746;
                            if (tex2d_100_1600.SampleLevel(_60, float2(_6238, _6242), 0.0f).x < asfloat(_6234))
                            {
                                float4 _6736 = tex2d_100_1344.SampleLevel(_54, float2(_6238, _6242), 0.0f);
                                _6744 = asuint(_6736.x);
                                _6745 = asuint(_6736.y);
                                _6746 = asuint(_6736.z);
                            }
                            else
                            {
                                _6744 = 1065353216u;
                                _6745 = 1065353216u;
                                _6746 = 1065353216u;
                            }
                            precise float _6747 = (-1.0f) + _6037;
                            bool _6749 = 1.0f < _6747;
                            uint _6770 = asuint(tex2d_100_640.SampleCmpLevelZero(_61, float2(_6517, _6532), _6653).xxxx.x);
                            bool _6771 = _6493 == _6657;
                            uint _6822;
                            uint _6823;
                            uint _6824;
                            uint _6825;
                            uint _6826;
                            uint _6827;
                            if (_6771)
                            {
                                uint _6808;
                                uint _6809;
                                uint _6810;
                                uint _6811;
                                uint _6812;
                                if (_6749)
                                {
                                    bool _11807;
                                    uint _6772 = 0u;
                                    uint _6774 = 1065353216u;
                                    uint _6776 = _6770;
                                    uint _6775;
                                    uint _6777;
                                    uint _6783;
                                    uint _6795;
                                    uint _6797;
                                    bool _6806;
                                    for (;;)
                                    {
                                        precise float _6778 = 1.0f / _6747;
                                        precise float _6779 = _6678 - _6512;
                                        precise float _6780 = _6681 - _6517;
                                        precise float _6782 = asfloat(_6679) - _6653;
                                        _6783 = asuint(_6782);
                                        precise float _6784 = 0.25f * _6779;
                                        float _6787 = asfloat(_6774);
                                        precise float _6788 = _6787 * _6778;
                                        float _6792 = ((_6787 == 0.0f) || (_6778 == 0.0f)) ? 0.0f : _6788;
                                        precise float _6793 = 1.0f + _6787;
                                        _6775 = asuint(_6793);
                                        float _6794 = mad(_6792, _6780, _6517);
                                        _6795 = asuint(_6794);
                                        float _6796 = mad((_6779 == 0.0f) ? 0.0f : _6784, _6792, _6532);
                                        _6797 = asuint(_6796);
                                        precise float _6805 = tex2d_100_640.SampleCmpLevelZero(_61, float2(_6794, _6796), mad(_6792, _6782, _6653)).xxxx.x + asfloat(_6776);
                                        _6777 = asuint(_6805);
                                        _6806 = _6793 >= _6747;
                                        if (_6806)
                                        {
                                            _11807 = false;
                                            break;
                                        }
                                        else
                                        {
                                            uint _6773 = _6772 + 1u;
                                            if (_6773 < 4096u)
                                            {
                                                _6772 = _6773;
                                                _6774 = _6775;
                                                _6776 = _6777;
                                                continue;
                                            }
                                            else
                                            {
                                                _11807 = true;
                                                break;
                                            }
                                        }
                                    }
                                    if (_11807)
                                    {
                                        _11801 = false;
                                        _11821 = _793;
                                        _11823 = _793;
                                        _11825 = _793;
                                        _11827 = _793;
                                        _11829 = _793;
                                        _11831 = _793;
                                        _11833 = _793;
                                        _11835 = _793;
                                        _11837 = _793;
                                        _11839 = _793;
                                        _11841 = _793;
                                        _11843 = _793;
                                        _11845 = _793;
                                        _11847 = _793;
                                        _11849 = _793;
                                        _11851 = _793;
                                        _11853 = _793;
                                        _11855 = _793;
                                        _11857 = _793;
                                        _11859 = _793;
                                        _11861 = _793;
                                        _11863 = _793;
                                        _11865 = _793;
                                        break;
                                    }
                                    _6808 = _6797;
                                    _6809 = _6795;
                                    _6810 = _6783;
                                    _6811 = _6775;
                                    _6812 = _6777;
                                }
                                else
                                {
                                    _6808 = _5971;
                                    _6809 = _5973;
                                    _6810 = _6302;
                                    _6811 = _6298;
                                    _6812 = _6770;
                                }
                                precise float _6820 = tex2d_100_640.SampleCmpLevelZero(_61, float2(_6681, _6684), asfloat(_6679)).xxxx.x + asfloat(_6812);
                                _6822 = asuint(_6820);
                                _6823 = _6808;
                                _6824 = _6809;
                                _6825 = _6810;
                                _6826 = _6811;
                                _6827 = _6812;
                            }
                            else
                            {
                                _6822 = _5969;
                                _6823 = _5971;
                                _6824 = _5973;
                                _6825 = _6302;
                                _6826 = _6298;
                                _6827 = _6770;
                            }
                            uint _7057;
                            uint _7058;
                            uint _7059;
                            if (_6771)
                            {
                                _7057 = _6822;
                                _7058 = _6827;
                                _7059 = _6234;
                            }
                            else
                            {
                                uint _7046;
                                uint _7047;
                                if (_6749)
                                {
                                    uint _6831;
                                    uint _6833;
                                    uint _7041;
                                    bool _11809;
                                    uint _6828 = 0u;
                                    uint _6830 = _6827;
                                    uint _6832 = 1065353216u;
                                    float _6841;
                                    float _6861;
                                    float _6862;
                                    float _6863;
                                    uint _6866;
                                    uint _6869;
                                    float _6871;
                                    uint _6872;
                                    float _6883;
                                    uint _6884;
                                    for (;;)
                                    {
                                        precise float _6835 = asfloat(_6825) - _1181;
                                        precise float _6836 = 1.0f / _6747;
                                        precise float _6837 = _6835 * _6249;
                                        float _6840 = ((_6835 == 0.0f) || _6261) ? 0.0f : _6837;
                                        _6841 = asfloat(_6832);
                                        precise float _6842 = _6841 * _6836;
                                        float _6846 = ((_6841 == 0.0f) || (_6836 == 0.0f)) ? 0.0f : _6842;
                                        float _6847 = asfloat(_6826);
                                        precise float _6848 = _6847 * _6840;
                                        bool _6850 = _6840 == 0.0f;
                                        precise float _6853 = _6299 * _6840;
                                        precise float _6857 = _6303 * _6840;
                                        _6861 = mad(_6846, ((_6847 == 0.0f) || _6850) ? 0.0f : _6848, _6304);
                                        _6862 = mad(_6846, ((_6299 == 0.0f) || _6850) ? 0.0f : _6853, _6306);
                                        _6863 = mad(_6846, ((_6303 == 0.0f) || _6850) ? 0.0f : _6857, _6311);
                                        float _6865 = mad(_5903, _6861, asfloat(_6822));
                                        _6866 = asuint(_6865);
                                        float _6868 = mad(_5904, _6862, asfloat(_6823));
                                        _6869 = asuint(_6868);
                                        _6871 = mad(_5905, _6863, asfloat(_6824));
                                        _6872 = asuint(_6871);
                                        float _6873 = abs(_6865);
                                        float _6874 = abs(_6868);
                                        uint _6876 = asuint(_6873);
                                        uint _6877 = asuint(_6874);
                                        _6883 = (((_6876 | _6877) & 2147483647u) == 0u) ? asfloat(_6876 & _6877) : max(_6873, _6874);
                                        _6884 = asuint(_6883);
                                        uint _6905;
                                        if (_5804)
                                        {
                                            precise float _6885 = (-0.5f) + _6871;
                                            precise float _6887 = (-0.4000000059604644775390625f) + abs(_6885);
                                            float _6892 = ((asuint(_6887) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _6887);
                                            precise float _6893 = 5.000000476837158203125f * _6892;
                                            float _6895 = (_6892 == 0.0f) ? 0.0f : _6893;
                                            uint _6896 = asuint(_6895);
                                            _6905 = asuint((((_6896 | _6884) & 2147483647u) == 0u) ? asfloat(_6896 & _6884) : max(_6895, _6883));
                                        }
                                        else
                                        {
                                            _6905 = _6884;
                                        }
                                        uint _6919;
                                        if (_5809 > asfloat(_6905))
                                        {
                                            uint _6908 = 1324u + _284;
                                            _6919 = (bab_273.Load(min(((_6908 < _284) ? 1324u : _6908), 2147483584u)) == 1065353216u) ? 9u : 8u;
                                        }
                                        else
                                        {
                                            _6919 = 8u;
                                        }
                                        float _6920 = mad(_5919, _6861, _5987);
                                        float _6922 = mad(_5920, _6862, _5988);
                                        float _6924 = mad(_5921, _6863, _5989);
                                        float _6926 = abs(_6920);
                                        float _6927 = abs(_6922);
                                        uint _6929 = asuint(_6926);
                                        uint _6930 = asuint(_6927);
                                        float _6936 = (((_6929 | _6930) & 2147483647u) == 0u) ? asfloat(_6929 & _6930) : max(_6926, _6927);
                                        uint _6937 = asuint(_6936);
                                        uint _6958;
                                        if (_5804)
                                        {
                                            precise float _6938 = (-0.5f) + _6924;
                                            precise float _6940 = (-0.4000000059604644775390625f) + abs(_6938);
                                            float _6945 = ((asuint(_6940) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _6940);
                                            precise float _6946 = 5.000000476837158203125f * _6945;
                                            float _6948 = (_6945 == 0.0f) ? 0.0f : _6946;
                                            uint _6949 = asuint(_6948);
                                            _6958 = asuint((((_6949 | _6937) & 2147483647u) == 0u) ? asfloat(_6949 & _6937) : max(_6948, _6936));
                                        }
                                        else
                                        {
                                            _6958 = _6937;
                                        }
                                        uint _6962 = (_5809 > asfloat(_6958)) ? (2u | _6919) : _6919;
                                        float _6963 = mad(_5935, _6861, _6004);
                                        float _6965 = mad(_5936, _6862, _6005);
                                        float _6967 = mad(_5937, _6863, _6006);
                                        float _6969 = abs(_6963);
                                        float _6970 = abs(_6965);
                                        uint _6972 = asuint(_6969);
                                        uint _6973 = asuint(_6970);
                                        float _6979 = (((_6972 | _6973) & 2147483647u) == 0u) ? asfloat(_6972 & _6973) : max(_6969, _6970);
                                        uint _6980 = asuint(_6979);
                                        uint _7001;
                                        if (_5804)
                                        {
                                            precise float _6981 = (-0.5f) + _6967;
                                            precise float _6983 = (-0.4000000059604644775390625f) + abs(_6981);
                                            float _6988 = ((asuint(_6983) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _6983);
                                            precise float _6989 = 5.000000476837158203125f * _6988;
                                            float _6991 = (_6988 == 0.0f) ? 0.0f : _6989;
                                            uint _6992 = asuint(_6991);
                                            _7001 = asuint((((_6992 | _6980) & 2147483647u) == 0u) ? asfloat(_6992 & _6980) : max(_6991, _6979));
                                        }
                                        else
                                        {
                                            _7001 = _6980;
                                        }
                                        precise float _7006 = 1.0f + _6841;
                                        _6833 = asuint(_7006);
                                        uint _7007 = firstbitlow((_5809 > asfloat(_7001)) ? (4u | _6962) : _6962);
                                        bool _7008 = 1u == _7007;
                                        bool _7009 = 2u == _7007;
                                        bool _7010 = 3u == _7007;
                                        precise float _7021 = 0.5f + float(int(_7007));
                                        precise float _7028 = _7021 + asfloat(_7010 ? asuint(mad(_5952, _6862, _6021)) : (_7009 ? asuint(_6965) : (_7008 ? asuint(_6922) : _6869)));
                                        precise float _7031 = 0.5f + asfloat(_7010 ? asuint(mad(_5951, _6861, _6020)) : (_7009 ? asuint(_6963) : (_7008 ? asuint(_6920) : _6866)));
                                        precise float _7032 = 0.25f * _7028;
                                        float4 _7039 = tex2d_100_640.SampleCmpLevelZero(_61, float2(_7031, (_7028 == 0.0f) ? 0.0f : _7032), asfloat(_7010 ? asuint(mad(_5953, _6863, _6022)) : (_7009 ? asuint(_6967) : (_7008 ? asuint(_6924) : _6872)))).xxxx;
                                        float _7040 = _7039.x;
                                        _7041 = asuint(_7040);
                                        precise float _7043 = _7040 + asfloat(_6830);
                                        _6831 = asuint(_7043);
                                        if (_7006 >= _6747)
                                        {
                                            _11809 = false;
                                            break;
                                        }
                                        else
                                        {
                                            uint _6829 = _6828 + 1u;
                                            if (_6829 < 4096u)
                                            {
                                                _6828 = _6829;
                                                _6830 = _6831;
                                                _6832 = _6833;
                                                continue;
                                            }
                                            else
                                            {
                                                _11809 = true;
                                                break;
                                            }
                                        }
                                    }
                                    if (_11809)
                                    {
                                        _11801 = false;
                                        _11821 = _793;
                                        _11823 = _793;
                                        _11825 = _793;
                                        _11827 = _793;
                                        _11829 = _793;
                                        _11831 = _793;
                                        _11833 = _793;
                                        _11835 = _793;
                                        _11837 = _793;
                                        _11839 = _793;
                                        _11841 = _793;
                                        _11843 = _793;
                                        _11845 = _793;
                                        _11847 = _793;
                                        _11849 = _793;
                                        _11851 = _793;
                                        _11853 = _793;
                                        _11855 = _793;
                                        _11857 = _793;
                                        _11859 = _793;
                                        _11861 = _793;
                                        _11863 = _793;
                                        _11865 = _793;
                                        break;
                                    }
                                    _7046 = _6831;
                                    _7047 = _7041;
                                }
                                else
                                {
                                    _7046 = _6827;
                                    _7047 = _6234;
                                }
                                precise float _7055 = tex2d_100_640.SampleCmpLevelZero(_61, float2(_6681, _6684), asfloat(_6679)).xxxx.x + asfloat(_7046);
                                _7057 = asuint(_7055);
                                _7058 = _7046;
                                _7059 = _7047;
                            }
                            float _7060 = asfloat(_7057);
                            precise float _7061 = _7060 * _6249;
                            float _7064 = ((_7060 == 0.0f) || _6261) ? 0.0f : _7061;
                            float _7065 = asfloat(_6744);
                            precise float _7066 = _7064 * _7065;
                            bool _7067 = _7064 == 0.0f;
                            uint _7071 = asuint((_7067 || (_7065 == 0.0f)) ? 0.0f : _7066);
                            float _7072 = asfloat(_6745);
                            precise float _7073 = _7064 * _7072;
                            uint _7077 = asuint(_7073);
                            float _7078 = asfloat(_6746);
                            precise float _7079 = _7064 * _7078;
                            uint _7083 = asuint(_7079);
                            _11960 = _7071;
                            _11961 = _7077;
                            _11962 = _7083;
                            _11963 = _7077;
                            _11964 = _7071;
                            _11965 = _7083;
                            _11966 = _6825;
                            _11967 = _6300;
                            _11968 = _6305;
                            _11969 = _7058;
                            _11970 = asuint(_6747);
                            _11971 = _7059;
                        }
                        else
                        {
                            _11960 = _5171;
                            _11961 = _5171;
                            _11962 = _5171;
                            _11963 = _5171;
                            _11964 = _5171;
                            _11965 = _5171;
                            _11966 = _6302;
                            _11967 = _6300;
                            _11968 = _6305;
                            _11969 = _6243;
                            _11970 = _6239;
                            _11971 = _6234;
                        }
                        _7091 = _11960;
                        _7092 = _11961;
                        _7093 = _11962;
                        _7094 = _11963;
                        _7095 = _11964;
                        _7096 = _11965;
                        _7097 = _11966;
                        _7098 = _11967;
                        _7099 = _11968;
                        _7100 = _11969;
                        _7101 = _11970;
                        _7102 = _11971;
                    }
                    else
                    {
                        _7091 = _6079;
                        _7092 = _6231;
                        _7093 = _6233;
                        _7094 = asuint(_6037);
                        _7095 = _5969;
                        _7096 = _5971;
                        _7097 = _6133;
                        _7098 = _6219;
                        _7099 = _6176;
                        _7100 = _6243;
                        _7101 = _6239;
                        _7102 = _6234;
                    }
                    uint _11940;
                    uint _11943;
                    uint _11946;
                    uint _11949;
                    uint _11952;
                    uint _11955;
                    if (_6244)
                    {
                        _11940 = _7091;
                        _11943 = _7092;
                        _11946 = _7093;
                        _11949 = _7094;
                        _11952 = _7095;
                        _11955 = _7096;
                    }
                    else
                    {
                        float _7103 = asfloat(_7102);
                        bool _7104 = 0.0f > _7103;
                        bool _7105 = 1.0f < _7103;
                        bool _7107 = _7105 ? false : (!_7104);
                        uint _11939;
                        uint _11942;
                        uint _11945;
                        uint _11948;
                        uint _11951;
                        uint _11954;
                        if (4294967295u == (_7107 ? (((abs(asfloat(_7107 ? (_6223 ? _7098 : (_7107 ? (_6222 ? _7099 : (_7107 ? (_6221 ? _7097 : _7091) : _7091)) : _7091)) : _7091)) <= 0.5f) && (_7105 ? false : (_7104 ? false : true))) ? 4294967295u : 0u) : 0u))
                        {
                            float _7137 = asfloat(_7101);
                            float _7138 = asfloat(_7100);
                            float4 _7140 = tex2d_100_2144.SampleLevel(_60, float2(_7137, _7138), 0.0f);
                            uint _7227;
                            uint _7228;
                            uint _7229;
                            if (_7103 <= _7140.y)
                            {
                                uint _7183;
                                uint _7184;
                                uint _7185;
                                if (tex2d_100_1600.SampleLevel(_60, float2(_7137, _7138), 0.0f).x < _7103)
                                {
                                    float4 _7175 = tex2d_100_1344.SampleLevel(_54, float2(_7137, _7138), 0.0f);
                                    _7183 = asuint(_7175.x);
                                    _7184 = asuint(_7175.y);
                                    _7185 = asuint(_7175.z);
                                }
                                else
                                {
                                    _7183 = 1065353216u;
                                    _7184 = 1065353216u;
                                    _7185 = 1065353216u;
                                }
                                uint _11957;
                                uint _11958;
                                uint _11959;
                                if (_7103 >= _7140.x)
                                {
                                    float4 _7203 = tex2d_100_640.SampleCmpLevelZero(_61, float2(_7137, _7138), _7103).xxxx;
                                    float _7204 = _7203.x;
                                    float _7205 = asfloat(_7183);
                                    precise float _7206 = _7204 * _7205;
                                    float _7212 = asfloat(_7184);
                                    precise float _7213 = _7204 * _7212;
                                    float _7218 = asfloat(_7185);
                                    precise float _7219 = _7204 * _7218;
                                    _11957 = asuint(_7206);
                                    _11958 = asuint(_7213);
                                    _11959 = asuint(_7219);
                                }
                                else
                                {
                                    _11957 = _7183;
                                    _11958 = _7184;
                                    _11959 = _7185;
                                }
                                _7227 = _11957;
                                _7228 = _11958;
                                _7229 = _11959;
                            }
                            else
                            {
                                _7227 = 0u;
                                _7228 = 0u;
                                _7229 = 0u;
                            }
                            _11939 = _7227;
                            _11942 = _7228;
                            _11945 = _7229;
                            _11948 = _7228;
                            _11951 = _7227;
                            _11954 = _7229;
                        }
                        else
                        {
                            _11939 = _5171;
                            _11942 = _5171;
                            _11945 = _5171;
                            _11948 = _5171;
                            _11951 = _5171;
                            _11954 = _5171;
                        }
                        _11940 = _11939;
                        _11943 = _11942;
                        _11946 = _11945;
                        _11949 = _11948;
                        _11952 = _11951;
                        _11955 = _11954;
                    }
                    _11941 = _11940;
                    _11944 = _11943;
                    _11947 = _11946;
                    _11950 = _11949;
                    _11953 = _11952;
                    _11956 = _11955;
                }
                else
                {
                    _11941 = 1065353216u;
                    _11944 = 1065353216u;
                    _11947 = 1065353216u;
                    _11950 = _5171;
                    _11953 = _5171;
                    _11956 = _5171;
                }
                _7236 = _11941;
                _7237 = _11944;
                _7238 = _11947;
                _7239 = _11950;
                _7240 = _11953;
                _7241 = _11956;
            }
            precise float _7242 = 0.00012500000593718141317367553710938f * _1742;
            bool _7244 = _1742 == 0.0f;
            precise float _7247 = asfloat(_7239) - _5709;
            precise float _7249 = asfloat(_7240) - _5709;
            precise float _7251 = asfloat(_7241) - _5709;
            float _7252 = log2(_7244 ? 0.0f : _7242);
            float _7253 = mad(_1311, _7247, _5709);
            uint _7254 = 1024u + _753;
            float _7262 = asfloat(ld_a81);
            uint _7263 = 1028u + _753;
            uint _7297 = 8u + _7296;
            float _7304 = asfloat(ld_a82);
            uint _7305 = 1996u + _753;
            uint _7314 = 2000u + _753;
            uint _7322 = 2004u + _753;
            float _7330 = asfloat(ld_a83);
            precise float _7331 = 0.25f * _7252;
            float _7335 = mad(_7330, _4112, asfloat(ld_a84));
            float _7336 = mad(_7330, _4113, asfloat(ld_a85));
            float4 _7351 = tex2darray_100_992.SampleLevel(_54, float3(_7335, _7336, 0.0f), 0.0f);
            float4 _7369 = tex2darray_100_1152.SampleLevel(_54, float3(_7335, _7336, 0.0f), 0.0f);
            float _7371 = _7369.x;
            float _7372 = _7369.y;
            float _7373 = _7369.z;
            uint _7400 = 144u + _7399;
            float _7407 = asfloat(ld_a86);
            uint _7408 = 148u + _7399;
            float _7416 = asfloat(ld_a87);
            uint _7417 = 152u + _7399;
            float _7425 = asfloat(ld_a88);
            uint _7426 = 156u + _7399;
            float _7434 = asfloat(ld_a89);
            float4 _7450 = tex1d_100_2848.SampleLevel(_54, exp2((_7252 == 0.0f) ? 0.0f : _7331), 0.0f);
            float _7451 = _7450.x;
            float _7452 = _7450.y;
            float _7453 = _7450.z;
            uint _7457 = min((_122 + 1104u), 2147483584u) >> 2u;
            float4 _7470 = asfloat(uint4(ld_a90, ld_a91, ld_a92, ld_a93));
            float _7471 = _7470.x;
            float _7472 = _7470.y;
            float _7473 = _7470.z;
            float4 _7482 = asfloat(uint4(_793, _793, _793, ld_a94));
            float _7483 = _7482.w;
            uint _7508 = 328u + _7507;
            uint _7517 = 332u + _7507;
            uint _7526 = 336u + _7507;
            precise float _7535 = asfloat(ld_a95) + (-1.0f);
            precise float _7536 = asfloat(ld_a96) + (-1.0f);
            float _7537 = asfloat(_5151);
            float _7538 = mad(_7535, _7537, 1.0f);
            float _7539 = mad(_7536, _7537, 1.0f);
            precise float _7540 = _7351.y - _7372;
            precise float _7541 = _7351.x - _7371;
            precise float _7542 = 0.886227548122406005859375f * _7372;
            float _7545 = _7542;
            precise float _7546 = _7351.z - _7373;
            precise float _7547 = _7483 * _1742;
            float _7551 = clamp(_7547, 0.0f, 1.0f);
            precise float _7552 = 0.886227548122406005859375f * _7540;
            float _7554 = _7552;
            precise float _7555 = 0.886227548122406005859375f * _7371;
            float _7557 = _7555;
            precise float _7558 = _7304 * _7545;
            precise float _7563 = 0.886227548122406005859375f * _7541;
            float _7565 = _7563;
            precise float _7566 = 0.886227548122406005859375f * _7546;
            float _7568 = _7566;
            precise float _7569 = _7304 * _7554;
            precise float _7573 = _7304 * _7557;
            precise float _7577 = 0.886227548122406005859375f * _7373;
            float _7579 = _7577;
            precise float _7580 = _7304 * _7565;
            precise float _7584 = asfloat(ld_a97) + (-1.0f);
            float _7585 = mad(_7569, _7551, _7558);
            precise float _7586 = _7304 * _7568;
            precise float _7590 = _7304 * _7579;
            float _7594 = mad(_7580, _7551, _7573);
            float _7595 = mad(_7584, _7537, 1.0f);
            precise float _7596 = _7585 * _5170;
            float _7599 = _7596;
            float _7602 = mad(_7586, _7551, _7590);
            precise float _7603 = _7594 * _5170;
            float _7606 = _7603;
            uint _7608 = 240u + _7399;
            float _7615 = asfloat(ld_a98);
            precise float _7616 = _7599 * _7599;
            float _7617 = log2(mad(asfloat(ld_a99), _1732, 1.0f));
            precise float _7618 = _7602 * _5170;
            float _7621 = _7618;
            precise float _7623 = _7471 * _7595;
            float _7627 = _7623;
            precise float _7628 = _7473 * _7539;
            float _7632 = _7628;
            precise float _7634 = _7472 * _7538;
            float _7638 = _7634;
            precise float _7639 = _7627 * _7451;
            float _7643 = _7639;
            precise float _7644 = _7632 * _7453;
            float _7648 = _7644;
            precise float _7650 = _7638 * _7452;
            float _7654 = _7650;
            precise float _7655 = _7262 * _7617;
            float _7659 = ((_7262 == 0.0f) || (_7617 == 0.0f)) ? 0.0f : _7655;
            float _7660 = mad(_1311, _7251, _5709);
            float _7661 = mad(_1311, _7249, _5709);
            float _7662 = sqrt(mad(_7621, _7621, mad(_7606, _7606, _7616)));
            precise float _7663 = _7434 * _7648;
            float _7667 = _7663;
            precise float _7668 = _7434 * _7654;
            float _7671 = _7668;
            precise float _7672 = _7434 * _7643;
            float _7675 = _7672;
            uint _7785;
            uint _7786;
            uint _7787;
            if (1.0f > _7659)
            {
                float _7681 = asfloat(ld_a100);
                uint _7682 = 1012u + _753;
                precise float _7693 = 1.0f / float(ld_a101);
                precise float _7694 = _7659 - _7693;
                precise float _7696 = (-0.949999988079071044921875f) + _7659;
                precise float _7702 = 19.999996185302734375f * _7696;
                float _7706 = clamp(_7702, 0.0f, 1.0f);
                float4 _7721 = tex3d_100_2528.SampleLevel(_54, float3(_528, _511, ((asuint(_7694) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _7694)), 0.0f);
                float _7723 = _7721.x;
                float _7724 = _7721.y;
                float _7725 = _7721.z;
                precise float _7726 = 0.886227548122406005859375f * _7725;
                float _7728 = _7726;
                precise float _7730 = 0.886227548122406005859375f * _7724;
                float _7732 = _7730;
                precise float _7734 = 0.886227548122406005859375f * _7723;
                float _7736 = _7734;
                float _7741 = ((asuint(_7728) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _7728);
                float _7745 = ((asuint(_7732) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _7732);
                float _7749 = ((asuint(_7736) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _7736);
                precise float _7750 = (-0.0f) - _7681;
                precise float _7752 = _7681 * _7741;
                precise float _7758 = _7681 * _7745;
                precise float _7763 = _7681 * _7749;
                float _7767 = mad(mad(_7750, _7741, _7602), _7706, _7752);
                float _7768 = mad(mad(_7750, _7745, _7585), _7706, _7758);
                float _7769 = mad(mad(_7750, _7749, _7594), _7706, _7763);
                precise float _7770 = _7767 * _5170;
                precise float _7775 = _7768 * _5170;
                precise float _7780 = _7769 * _5170;
                _7785 = asuint(_7775);
                _7786 = asuint(_7780);
                _7787 = asuint(_7770);
            }
            else
            {
                _7785 = asuint(_7599);
                _7786 = asuint(_7606);
                _7787 = asuint(_7621);
            }
            bool _7789 = 0.0f < asfloat(_3507);
            float3 _7798 = asfloat(uint3(_793, _793, ld_a102));
            float _7799 = _7798.z;
            float _7800 = asfloat(_3844);
            precise float _7801 = _7799 * _7800;
            bool _7803 = _7800 == 0.0f;
            float _7805 = _7801;
            float _7806 = asfloat(_7785);
            precise float _7807 = _7805 * _7806;
            float _7811 = _7807;
            float _7812 = asfloat(_7786);
            precise float _7813 = _7805 * _7812;
            float _7816 = _7813;
            float _7817 = asfloat(_7787);
            precise float _7818 = _7805 * _7817;
            float _7821 = _7818;
            precise float _7822 = _2129 * _7811;
            bool _7823 = _2129 == 0.0f;
            precise float _7827 = _2129 * _7816;
            precise float _7831 = _2129 * _7821;
            uint _7877;
            uint _7878;
            uint _7879;
            if (_7789)
            {
                float _7840 = asfloat(ld_a15);
                float4 _7857 = tex3d_100_3104.SampleLevel(_56, float3(mad(_7840, _1741, 0.5f), mad(_7840, _1740, 0.5f), _1773), 0.0f);
                float _7859 = _7857.x;
                float _7860 = _7857.y;
                float _7861 = _7857.z;
                precise float _7862 = _7304 * _7859;
                precise float _7867 = _7304 * _7860;
                precise float _7872 = _7304 * _7861;
                _7877 = asuint(_7872);
                _7878 = asuint(_7867);
                _7879 = asuint(_7862);
            }
            else
            {
                _7877 = 0u;
                _7878 = 0u;
                _7879 = 0u;
            }
            float _7880 = asfloat(_1710);
            float _7881 = asfloat(_5480);
            float _7882 = asfloat(_5479);
            float _7889 = (((_1710 | _5480) & 2147483647u) == 0u) ? asfloat(_1710 & _5480) : max(_7880, _7881);
            uint _7891 = asuint(_7889);
            uint _7901 = min((_122 + 2368u), 2147483584u) >> 2u;
            float4 _7909 = asfloat(uint4(_793, _793, ld_a103, ld_a104));
            float _7912 = mad(_7909.z, (((_7891 | _5479) & 2147483647u) == 0u) ? asfloat(_7891 & _5479) : max(_7889, _7882), -1.0f);
            precise float _7913 = _7912 * (-2.0f);
            float _7916 = clamp(_7913, 0.0f, 1.0f);
            precise float _7917 = _7916 * _5164;
            float _7921 = _7917;
            precise float _7924 = (-0.0f) - _7921;
            float _7925 = mad(_7924, _7921, 1.0f);
            float _7926 = log2(mad(_1448, _7921, mad(_7921, _7921, 1.0f)));
            precise float _7927 = 1.5f * _7926;
            float _7931 = rcp(exp2(_7927));
            float _7932 = _7925 * _7931;
            float _7936 = _7932;
            float _7937 = 0.079577468335628509521484375f * _7936;
            float _7939 = _7937;
            uint _7967;
            uint _7968;
            uint _7969;
            if (0.0f < _5195)
            {
                precise float _7941 = 0.3125f * _5201;
                float4 _7946 = tex2d_1489.SampleLevel(_54, float2((_5201 == 0.0f) ? 0.0f : _7941, _1613), 0.0f);
                float _7948 = _7946.x;
                float _7949 = _7946.y;
                float _7950 = _7946.z;
                precise float _7951 = _7948 * _5195;
                precise float _7957 = _7949 * _5195;
                precise float _7962 = _7950 * _5195;
                _7967 = asuint(_7962);
                _7968 = asuint(_7957);
                _7969 = asuint(_7951);
            }
            else
            {
                _7967 = 0u;
                _7968 = 0u;
                _7969 = 0u;
            }
            bool _7970 = 0.0f < _5207;
            precise float _7971 = 1.25f * _1773;
            float _7976 = _7970 ? clamp(_7971, 0.0f, 1.0f) : _1773;
            precise float _7977 = _1641 * _5207;
            precise float _7983 = _1645 * _5207;
            precise float _7988 = _1649 * _5207;
            float _7993 = asfloat(_7969);
            float _7995 = _7970 ? mad(_7970 ? (_7977) : _5195, _7976, _7993) : _7993;
            float _7996 = asfloat(_7968);
            float _7998 = _7970 ? mad(_7970 ? (_7983) : _5201, _7976, _7996) : _7996;
            float _7999 = asfloat(_7967);
            float _8001 = _7970 ? mad(_7970 ? (_7988) : _5207, _7976, _7999) : _7999;
            precise float _8002 = _7661 * _5718;
            bool _8003 = _7661 == 0.0f;
            float _8006 = _8002;
            precise float _8007 = _5718 + (-0.5f);
            precise float _8008 = _8007 * 2.0f;
            float _8009 = clamp(_8008, 0.0f, 1.0f);
            precise float _8010 = _7253 * _5718;
            bool _8011 = _7253 == 0.0f;
            float _8013 = _8010;
            float _8014 = _7800 * _1608;
            float _8017 = _8014;
            precise float _8018 = _8006 * _7643;
            float _8021 = _8018;
            precise float _8022 = _8009 * _7995;
            precise float _8027 = _8013 * _7654;
            float _8030 = _8027;
            float _8031 = mad(_8009, _7995, _7939);
            float _8032 = mad(_8009, _7998, _7939);
            precise float _8033 = _7615 * _8021;
            float _8037 = _8033;
            precise float _8038 = _8009 * _7998;
            precise float _8042 = _8009 * _8001;
            float _8046 = mad(_8009, _8001, _7939);
            float _8047 = _8017 * _7661;
            float _8050 = _8047;
            float _8051 = _8037 * _8031;
            float _8056 = _8017 * _7253;
            float _8058 = _8056;
            precise float _8059 = _7615 * _8030;
            float _8062 = _8059;
            float _8063 = _8017 * _7660;
            bool _8064 = _7660 == 0.0f;
            float _8066 = _8063;
            float _8067 = _8050 * _7595;
            float _8070 = _8067;
            precise float _8071 = _7660 * _5718;
            float _8073 = _8071;
            float _8074 = _8058 * _7538;
            float _8077 = _8074;
            float _8078 = _8062 * _8032;
            float _8083 = _8066 * _7539;
            float _8086 = _8083;
            float _8087 = _8070 * _7662;
            float _8091 = _8087;
            precise float _8092 = _8073 * _7648;
            float _8095 = _8092;
            precise float _8096 = 1.0f - _5718;
            float _8097 = _8077 * _7662;
            float _8100 = _8097;
            float _8101 = _8086 * _7662;
            float _8104 = _8101;
            float _8105 = _7407 * _8091;
            float _8109 = _8105;
            float _8110 = mad(0.5f, _8096, _5718);
            precise float _8111 = _7615 * _8095;
            float _8114 = _8111;
            float _8115 = _7416 * _8100;
            float _8119 = _8115;
            float _8120 = _7425 * _8104;
            float _8124 = _8120;
            float _8125 = _8109 * _8110;
            bool _8126 = _8109 == 0.0f;
            bool _8127 = _8110 == 0.0f;
            float _8130 = _8114 * _8046;
            float _8135 = _8119 * _8110;
            bool _8136 = _8119 == 0.0f;
            float _8139 = _8124 * _8110;
            bool _8140 = _8124 == 0.0f;
            uint _9478;
            uint _9479;
            uint _9480;
            if (_7789)
            {
                float _8152 = (((_1688 | _1691) & 2147483647u) == 0u) ? asfloat(_1688 & _1691) : max(asfloat(_1688), asfloat(_1691));
                uint _8154 = asuint(_8152);
                precise float _8161 = (-0.0f) - _1732;
                precise float _8162 = 0.00019999999494757503271102905273438f * _8161;
                precise float _8166 = ((_8161 == 0.0f) ? 0.0f : _8162) + 1.0f;
                float _8167 = clamp(_8166, 0.0f, 1.0f);
                float _8168 = sqrt((((_8154 | _1693) & 2147483647u) == 0u) ? asfloat(_8154 & _1693) : max(_8152, asfloat(_1693)));
                precise float _8169 = 8.0f * _8167;
                float _8172 = (_8167 == 0.0f) ? 0.0f : _8169;
                precise float _8173 = _8172 * _8168;
                float _8177 = ((_8172 == 0.0f) || (_8168 == 0.0f)) ? 0.0f : _8173;
                uint _8178 = asuint(_8177);
                uint _8187 = uint(int((((1082130432u | _8178) & 2147483647u) == 0u) ? asfloat(1082130432u & _8178) : max(4.0f, _8177)));
                uint _9247;
                uint _9248;
                uint _9249;
                if (int(0u) < int(_8187))
                {
                    uint _8192 = min((_122 + 1184u), 2147483584u) >> 2u;
                    float3 _8202 = asfloat(uint3(bab_123.Load((_8192) << 2u), bab_123.Load((_8192 + 1u) << 2u), bab_123.Load((_8192 + 2u) << 2u)));
                    float _8203 = _8202.x;
                    float _8204 = _8202.y;
                    float _8205 = _8202.z;
                    float _8212 = asfloat(bab_123.Load(min((_122 + 3072u), 2147483584u)));
                    float _8219 = asfloat(bab_123.Load(min((_122 + 3184u), 2147483584u)));
                    float _8226 = asfloat(bab_123.Load(min((_122 + 3296u), 2147483584u)));
                    float _8233 = asfloat(bab_123.Load(min((_122 + 3408u), 2147483584u)));
                    uint _8237;
                    uint _8239;
                    uint _8241;
                    uint _8243;
                    bool _11811;
                    bool _11813;
                    uint _8234 = 0u;
                    uint _8236 = 0u;
                    uint _8238 = 1065353216u;
                    uint _8240 = 1065353216u;
                    uint _8242 = 1065353216u;
                    uint _8244 = 0u;
                    uint _8245;
                    float _8259;
                    float _8260;
                    float _8261;
                    float _8265;
                    float _8276;
                    bool _8280;
                    for (;;)
                    {
                        precise float _8247 = 0.5f + float(int(_8236));
                        precise float _8249 = 1.0f / float(int(_8187));
                        precise float _8250 = _8247 * _8249;
                        float _8254 = ((_8247 == 0.0f) || (_8249 == 0.0f)) ? 0.0f : _8250;
                        precise float _8255 = _8254 * _8254;
                        precise float _8256 = 500.0f * _8255;
                        _8259 = (_8255 == 0.0f) ? 0.0f : _8256;
                        _8245 = asuint(_8259);
                        _8260 = mad(_8204, _8259, _1740);
                        _8261 = mad(_8203, _8259, _1741);
                        precise float _8262 = _8260 - _771;
                        precise float _8263 = _8261 - _762;
                        precise float _8264 = _8262 * _8262;
                        _8265 = mad(_8205, _8259, _1742);
                        precise float _8267 = _807 + _8265;
                        precise float _8270 = sqrt(mad(_8267, _8267, mad(_8263, _8263, _8264))) - _807;
                        precise float _8271 = _8270 - _786;
                        precise float _8272 = _8271 * _788;
                        _8276 = clamp(((_8271 == 0.0f) || _1770) ? 0.0f : _8272, 0.0f, 1.0f);
                        _8280 = (1.0f > _8276) ? (!(0.0f < _8276)) : true;
                        uint _9195;
                        uint _9196;
                        uint _9197;
                        if (_8280)
                        {
                            _9195 = 0u;
                            _9196 = 0u;
                            _9197 = 0u;
                        }
                        else
                        {
                            float _8286 = asfloat(ld_a15);
                            float4 _8303 = tex3d_100_832.SampleLevel(_56, float3(mad(_8286, _8261, 0.5f), mad(_8286, _8260, 0.5f), _8276), 0.0f);
                            float _8305 = _8303.x;
                            float _8306 = _8303.y;
                            float _8307 = _8303.z;
                            float _8308 = _8303.w;
                            uint _9156;
                            if ((0.0f < _8308) ? false : ((0.0f < _8307) ? false : ((0.0f < _8305) ? false : (!(0.0f < _8306)))))
                            {
                                _9156 = 0u;
                            }
                            else
                            {
                                uint _8319 = min((_122 + 1968u), 2147483584u) >> 2u;
                                float3 _8329 = asfloat(uint3(bab_123.Load((_8319) << 2u), bab_123.Load((_8319 + 1u) << 2u), bab_123.Load((_8319 + 2u) << 2u)));
                                float _8333 = _158.x;
                                float _8334 = _158.y;
                                uint _8337 = min((_122 + 1984u), 2147483584u) >> 2u;
                                float3 _8347 = asfloat(uint3(bab_123.Load((_8337) << 2u), bab_123.Load((_8337 + 1u) << 2u), bab_123.Load((_8337 + 2u) << 2u)));
                                float4 _8371 = tex3d_100_768.SampleLevel(_58, float3(mad(_8333, _8261, _8329.x), mad(_8333, _8260, _8329.y), mad(_8333, _8265, _8329.z)), 2.0f);
                                float4 _8375 = tex3d_100_768.SampleLevel(_58, float3(mad(_8334, _8261, _8347.x), mad(_8334, _8260, _8347.y), mad(_8334, _8265, _8347.z)), 2.0f);
                                precise float _8379 = 32.0f * _8276;
                                float _8382 = clamp((_8276 == 0.0f) ? 0.0f : _8379, 0.0f, 1.0f);
                                precise float _8383 = _8382 * _8305;
                                bool _8384 = _8382 == 0.0f;
                                float _8387 = (_8384 || (_8305 == 0.0f)) ? 0.0f : _8383;
                                precise float _8388 = _8382 * _8306;
                                float _8391 = (_8384 || (_8306 == 0.0f)) ? 0.0f : _8388;
                                precise float _8392 = _8382 * _8307;
                                float _8395 = (_8384 || (_8307 == 0.0f)) ? 0.0f : _8392;
                                precise float _8396 = _8382 * _8308;
                                float _8399 = (_8384 || (_8308 == 0.0f)) ? 0.0f : _8396;
                                float _8400 = mad(_8371.x, 2.0f, -1.0f);
                                float _8401 = mad(_8371.y, 2.0f, -1.0f);
                                float _8402 = mad(_8375.y, 2.0f, -1.0f);
                                float _8403 = mad(_8375.x, 2.0f, -1.0f);
                                uint _8589;
                                if ((0.0f < _8387) ? false : true)
                                {
                                    _8589 = 0u;
                                }
                                else
                                {
                                    uint _8408 = min((_122 + 2384u), 2147483584u) >> 2u;
                                    float4 _8421 = asfloat(uint4(bab_123.Load((_8408) << 2u), bab_123.Load((_8408 + 1u) << 2u), bab_123.Load((_8408 + 2u) << 2u), bab_123.Load((_8408 + 3u) << 2u)));
                                    float _8424 = _8421.z;
                                    uint _8428 = min((_122 + 2976u), 2147483584u) >> 2u;
                                    float4 _8438 = asfloat(uint4(bab_123.Load((_8428) << 2u), bab_123.Load((_8428 + 1u) << 2u), _793, bab_123.Load((_8428 + 3u) << 2u)));
                                    float _8439 = _8438.x;
                                    float _8440 = _8438.y;
                                    float _8441 = _8438.w;
                                    uint _8444 = min((_122 + 2992u), 2147483584u) >> 2u;
                                    float4 _8454 = asfloat(uint4(bab_123.Load((_8444) << 2u), bab_123.Load((_8444 + 1u) << 2u), _793, bab_123.Load((_8444 + 3u) << 2u)));
                                    uint _8460 = min((_122 + 3008u), 2147483584u) >> 2u;
                                    float4 _8470 = asfloat(uint4(bab_123.Load((_8460) << 2u), _793, bab_123.Load((_8460 + 2u) << 2u), bab_123.Load((_8460 + 3u) << 2u)));
                                    float _8471 = _8470.x;
                                    uint _8476 = min((_122 + 3024u), 2147483584u) >> 2u;
                                    float4 _8486 = asfloat(uint4(bab_123.Load((_8476) << 2u), bab_123.Load((_8476 + 1u) << 2u), _793, bab_123.Load((_8476 + 3u) << 2u)));
                                    float _8487 = _8486.x;
                                    float _8488 = _8486.y;
                                    float _8489 = _8486.w;
                                    uint _8492 = min((_122 + 3040u), 2147483584u) >> 2u;
                                    float4 _8502 = asfloat(uint4(bab_123.Load((_8492) << 2u), bab_123.Load((_8492 + 1u) << 2u), _793, bab_123.Load((_8492 + 3u) << 2u)));
                                    precise float _8506 = _8454.y - _8440;
                                    precise float _8508 = _8502.w - _8489;
                                    precise float _8510 = _8454.x - _8439;
                                    precise float _8512 = _8454.w - _8441;
                                    precise float _8514 = _8488 * _8403;
                                    float _8520 = clamp(mad(_8276, _8470.w, _8470.z), 0.0f, 1.0f);
                                    uint _8521 = WaveReadLaneFirst(asuint(_8508));
                                    uint _8522 = WaveReadLaneFirst(asuint(_8506));
                                    uint _8523 = WaveReadLaneFirst(asuint(_8512));
                                    uint _8524 = WaveReadLaneFirst(asuint(_8510));
                                    precise float _8525 = _8487 * _8400;
                                    float _8536 = mad(asfloat(_8523), _8520, _8441);
                                    precise float _8537 = _8471 * _8387;
                                    float _8542 = clamp(((_8471 == 0.0f) || (_8387 == 0.0f)) ? 0.0f : _8537, 0.0f, 1.0f);
                                    precise float _8547 = _8536 * _8542;
                                    float _8551 = ((_8536 == 0.0f) || (_8542 == 0.0f)) ? 0.0f : _8547;
                                    float _8552 = mad(mad(_8502.x, _8401, ((_8487 == 0.0f) || (_8400 == 0.0f)) ? 0.0f : _8525), mad(asfloat(_8524), _8520, _8439), mad(mad(_8502.y, _8402, ((_8488 == 0.0f) || (_8403 == 0.0f)) ? 0.0f : _8514), mad(asfloat(_8522), _8520, _8440), mad(asfloat(_8521), _8387, _8489)));
                                    precise float _8553 = _8421.w - _8424;
                                    precise float _8555 = _8551 * _8552;
                                    float _8559 = ((_8551 == 0.0f) || (_8552 == 0.0f)) ? 0.0f : _8555;
                                    uint _8561 = WaveReadLaneFirst(asuint(_8553));
                                    float _8565 = ((asuint(_8559) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _8559);
                                    precise float _8566 = (-0.0f) - _8565;
                                    precise float _8568 = _8212 * _8565;
                                    float _8572 = ((_8212 == 0.0f) || (_8565 == 0.0f)) ? 0.0f : _8568;
                                    float _8577 = mad(asfloat(_8561), clamp(mad(abs(mad(_8566, _8212, _8387)), _8421.y, _8421.x), 0.0f, 1.0f), _8424);
                                    precise float _8578 = _8577 * _8572;
                                    float _8582 = ((_8577 == 0.0f) || (_8572 == 0.0f)) ? 0.0f : _8578;
                                    _8589 = asuint(((asuint(_8582) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _8582));
                                }
                                uint _8779;
                                if ((0.0f < _8391) ? false : true)
                                {
                                    _8779 = _8589;
                                }
                                else
                                {
                                    uint _8594 = min((_122 + 2384u), 2147483584u) >> 2u;
                                    float4 _8607 = asfloat(uint4(bab_123.Load((_8594) << 2u), bab_123.Load((_8594 + 1u) << 2u), bab_123.Load((_8594 + 2u) << 2u), bab_123.Load((_8594 + 3u) << 2u)));
                                    float _8610 = _8607.z;
                                    uint _8614 = min((_122 + 3088u), 2147483584u) >> 2u;
                                    float4 _8624 = asfloat(uint4(bab_123.Load((_8614) << 2u), bab_123.Load((_8614 + 1u) << 2u), _793, bab_123.Load((_8614 + 3u) << 2u)));
                                    float _8625 = _8624.x;
                                    float _8626 = _8624.y;
                                    float _8627 = _8624.w;
                                    uint _8630 = min((_122 + 3104u), 2147483584u) >> 2u;
                                    float4 _8640 = asfloat(uint4(bab_123.Load((_8630) << 2u), bab_123.Load((_8630 + 1u) << 2u), _793, bab_123.Load((_8630 + 3u) << 2u)));
                                    uint _8646 = min((_122 + 3120u), 2147483584u) >> 2u;
                                    float4 _8656 = asfloat(uint4(bab_123.Load((_8646) << 2u), _793, bab_123.Load((_8646 + 2u) << 2u), bab_123.Load((_8646 + 3u) << 2u)));
                                    float _8657 = _8656.x;
                                    uint _8662 = min((_122 + 3136u), 2147483584u) >> 2u;
                                    float4 _8672 = asfloat(uint4(bab_123.Load((_8662) << 2u), bab_123.Load((_8662 + 1u) << 2u), _793, bab_123.Load((_8662 + 3u) << 2u)));
                                    float _8673 = _8672.x;
                                    float _8674 = _8672.y;
                                    float _8675 = _8672.w;
                                    uint _8678 = min((_122 + 3152u), 2147483584u) >> 2u;
                                    float4 _8688 = asfloat(uint4(bab_123.Load((_8678) << 2u), bab_123.Load((_8678 + 1u) << 2u), _793, bab_123.Load((_8678 + 3u) << 2u)));
                                    precise float _8692 = _8640.y - _8626;
                                    precise float _8694 = _8688.w - _8675;
                                    precise float _8696 = _8640.x - _8625;
                                    precise float _8698 = _8640.w - _8627;
                                    precise float _8700 = _8674 * _8403;
                                    float _8706 = clamp(mad(_8276, _8656.w, _8656.z), 0.0f, 1.0f);
                                    uint _8707 = WaveReadLaneFirst(asuint(_8694));
                                    uint _8708 = WaveReadLaneFirst(asuint(_8692));
                                    uint _8709 = WaveReadLaneFirst(asuint(_8698));
                                    uint _8710 = WaveReadLaneFirst(asuint(_8696));
                                    precise float _8711 = _8673 * _8400;
                                    float _8722 = mad(asfloat(_8709), _8706, _8627);
                                    precise float _8723 = _8657 * _8391;
                                    float _8728 = clamp(((_8657 == 0.0f) || (_8391 == 0.0f)) ? 0.0f : _8723, 0.0f, 1.0f);
                                    precise float _8733 = _8722 * _8728;
                                    float _8737 = ((_8722 == 0.0f) || (_8728 == 0.0f)) ? 0.0f : _8733;
                                    float _8738 = mad(mad(_8688.x, _8401, ((_8673 == 0.0f) || (_8400 == 0.0f)) ? 0.0f : _8711), mad(asfloat(_8710), _8706, _8625), mad(mad(_8688.y, _8402, ((_8674 == 0.0f) || (_8403 == 0.0f)) ? 0.0f : _8700), mad(asfloat(_8708), _8706, _8626), mad(asfloat(_8707), _8391, _8675)));
                                    precise float _8739 = _8607.w - _8610;
                                    precise float _8741 = _8737 * _8738;
                                    float _8745 = ((_8737 == 0.0f) || (_8738 == 0.0f)) ? 0.0f : _8741;
                                    uint _8747 = WaveReadLaneFirst(asuint(_8739));
                                    float _8751 = ((asuint(_8745) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _8745);
                                    precise float _8752 = (-0.0f) - _8751;
                                    precise float _8754 = _8219 * _8751;
                                    float _8758 = ((_8219 == 0.0f) || (_8751 == 0.0f)) ? 0.0f : _8754;
                                    float _8763 = mad(asfloat(_8747), clamp(mad(abs(mad(_8752, _8219, _8391)), _8607.y, _8607.x), 0.0f, 1.0f), _8610);
                                    precise float _8764 = _8763 * _8758;
                                    float _8768 = ((_8763 == 0.0f) || (_8758 == 0.0f)) ? 0.0f : _8764;
                                    uint _8769 = asuint(_8768);
                                    _8779 = asuint((((_8589 | _8769) & 2147483647u) == 0u) ? asfloat(_8589 & _8769) : max(asfloat(_8589), _8768));
                                }
                                uint _8969;
                                if ((0.0f < _8395) ? false : true)
                                {
                                    _8969 = _8779;
                                }
                                else
                                {
                                    uint _8784 = min((_122 + 2384u), 2147483584u) >> 2u;
                                    float4 _8797 = asfloat(uint4(bab_123.Load((_8784) << 2u), bab_123.Load((_8784 + 1u) << 2u), bab_123.Load((_8784 + 2u) << 2u), bab_123.Load((_8784 + 3u) << 2u)));
                                    float _8800 = _8797.z;
                                    uint _8804 = min((_122 + 3200u), 2147483584u) >> 2u;
                                    float4 _8814 = asfloat(uint4(bab_123.Load((_8804) << 2u), bab_123.Load((_8804 + 1u) << 2u), _793, bab_123.Load((_8804 + 3u) << 2u)));
                                    float _8815 = _8814.x;
                                    float _8816 = _8814.y;
                                    float _8817 = _8814.w;
                                    uint _8820 = min((_122 + 3216u), 2147483584u) >> 2u;
                                    float4 _8830 = asfloat(uint4(bab_123.Load((_8820) << 2u), bab_123.Load((_8820 + 1u) << 2u), _793, bab_123.Load((_8820 + 3u) << 2u)));
                                    uint _8836 = min((_122 + 3232u), 2147483584u) >> 2u;
                                    float4 _8846 = asfloat(uint4(bab_123.Load((_8836) << 2u), _793, bab_123.Load((_8836 + 2u) << 2u), bab_123.Load((_8836 + 3u) << 2u)));
                                    float _8847 = _8846.x;
                                    uint _8852 = min((_122 + 3248u), 2147483584u) >> 2u;
                                    float4 _8862 = asfloat(uint4(bab_123.Load((_8852) << 2u), bab_123.Load((_8852 + 1u) << 2u), _793, bab_123.Load((_8852 + 3u) << 2u)));
                                    float _8863 = _8862.x;
                                    float _8864 = _8862.y;
                                    float _8865 = _8862.w;
                                    uint _8868 = min((_122 + 3264u), 2147483584u) >> 2u;
                                    float4 _8878 = asfloat(uint4(bab_123.Load((_8868) << 2u), bab_123.Load((_8868 + 1u) << 2u), _793, bab_123.Load((_8868 + 3u) << 2u)));
                                    precise float _8882 = _8830.y - _8816;
                                    precise float _8884 = _8878.w - _8865;
                                    precise float _8886 = _8830.x - _8815;
                                    precise float _8888 = _8830.w - _8817;
                                    precise float _8890 = _8864 * _8403;
                                    float _8896 = clamp(mad(_8276, _8846.w, _8846.z), 0.0f, 1.0f);
                                    uint _8897 = WaveReadLaneFirst(asuint(_8884));
                                    uint _8898 = WaveReadLaneFirst(asuint(_8882));
                                    uint _8899 = WaveReadLaneFirst(asuint(_8888));
                                    uint _8900 = WaveReadLaneFirst(asuint(_8886));
                                    precise float _8901 = _8863 * _8400;
                                    float _8912 = mad(asfloat(_8899), _8896, _8817);
                                    precise float _8913 = _8847 * _8395;
                                    float _8918 = clamp(((_8847 == 0.0f) || (_8395 == 0.0f)) ? 0.0f : _8913, 0.0f, 1.0f);
                                    precise float _8923 = _8912 * _8918;
                                    float _8927 = ((_8912 == 0.0f) || (_8918 == 0.0f)) ? 0.0f : _8923;
                                    float _8928 = mad(mad(_8878.x, _8401, ((_8863 == 0.0f) || (_8400 == 0.0f)) ? 0.0f : _8901), mad(asfloat(_8900), _8896, _8815), mad(mad(_8878.y, _8402, ((_8864 == 0.0f) || (_8403 == 0.0f)) ? 0.0f : _8890), mad(asfloat(_8898), _8896, _8816), mad(asfloat(_8897), _8395, _8865)));
                                    precise float _8929 = _8797.w - _8800;
                                    precise float _8931 = _8927 * _8928;
                                    float _8935 = ((_8927 == 0.0f) || (_8928 == 0.0f)) ? 0.0f : _8931;
                                    uint _8937 = WaveReadLaneFirst(asuint(_8929));
                                    float _8941 = ((asuint(_8935) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _8935);
                                    precise float _8942 = (-0.0f) - _8941;
                                    precise float _8944 = _8226 * _8941;
                                    float _8948 = ((_8226 == 0.0f) || (_8941 == 0.0f)) ? 0.0f : _8944;
                                    float _8953 = mad(asfloat(_8937), clamp(mad(abs(mad(_8942, _8226, _8395)), _8797.y, _8797.x), 0.0f, 1.0f), _8800);
                                    precise float _8954 = _8953 * _8948;
                                    float _8958 = ((_8953 == 0.0f) || (_8948 == 0.0f)) ? 0.0f : _8954;
                                    uint _8959 = asuint(_8958);
                                    _8969 = asuint((((_8779 | _8959) & 2147483647u) == 0u) ? asfloat(_8779 & _8959) : max(asfloat(_8779), _8958));
                                }
                                uint _11938;
                                if ((0.0f < _8399) ? false : true)
                                {
                                    _11938 = _8969;
                                }
                                else
                                {
                                    uint _8974 = min((_122 + 2384u), 2147483584u) >> 2u;
                                    float4 _8987 = asfloat(uint4(bab_123.Load((_8974) << 2u), bab_123.Load((_8974 + 1u) << 2u), bab_123.Load((_8974 + 2u) << 2u), bab_123.Load((_8974 + 3u) << 2u)));
                                    float _8990 = _8987.z;
                                    uint _8994 = min((_122 + 3312u), 2147483584u) >> 2u;
                                    float4 _9004 = asfloat(uint4(bab_123.Load((_8994) << 2u), bab_123.Load((_8994 + 1u) << 2u), _793, bab_123.Load((_8994 + 3u) << 2u)));
                                    float _9005 = _9004.x;
                                    float _9006 = _9004.y;
                                    float _9007 = _9004.w;
                                    uint _9010 = min((_122 + 3328u), 2147483584u) >> 2u;
                                    float4 _9020 = asfloat(uint4(bab_123.Load((_9010) << 2u), bab_123.Load((_9010 + 1u) << 2u), _793, bab_123.Load((_9010 + 3u) << 2u)));
                                    uint _9026 = min((_122 + 3344u), 2147483584u) >> 2u;
                                    float4 _9036 = asfloat(uint4(bab_123.Load((_9026) << 2u), _793, bab_123.Load((_9026 + 2u) << 2u), bab_123.Load((_9026 + 3u) << 2u)));
                                    float _9037 = _9036.x;
                                    uint _9042 = min((_122 + 3360u), 2147483584u) >> 2u;
                                    float4 _9052 = asfloat(uint4(bab_123.Load((_9042) << 2u), bab_123.Load((_9042 + 1u) << 2u), _793, bab_123.Load((_9042 + 3u) << 2u)));
                                    float _9053 = _9052.x;
                                    float _9054 = _9052.y;
                                    float _9055 = _9052.w;
                                    uint _9058 = min((_122 + 3376u), 2147483584u) >> 2u;
                                    float4 _9068 = asfloat(uint4(bab_123.Load((_9058) << 2u), bab_123.Load((_9058 + 1u) << 2u), _793, bab_123.Load((_9058 + 3u) << 2u)));
                                    precise float _9072 = _8987.w - _8990;
                                    precise float _9073 = _9020.y - _9006;
                                    precise float _9075 = _9068.w - _9055;
                                    precise float _9077 = _9020.x - _9005;
                                    precise float _9079 = _9020.w - _9007;
                                    precise float _9081 = _9054 * _8403;
                                    float _9087 = clamp(mad(_8276, _9036.w, _9036.z), 0.0f, 1.0f);
                                    uint _9088 = WaveReadLaneFirst(asuint(_9073));
                                    uint _9089 = WaveReadLaneFirst(asuint(_9075));
                                    uint _9090 = WaveReadLaneFirst(asuint(_9079));
                                    uint _9091 = WaveReadLaneFirst(asuint(_9077));
                                    precise float _9092 = _9053 * _8400;
                                    float _9104 = mad(asfloat(_9090), _9087, _9007);
                                    precise float _9105 = _9037 * _8399;
                                    float _9110 = clamp(((_9037 == 0.0f) || (_8399 == 0.0f)) ? 0.0f : _9105, 0.0f, 1.0f);
                                    precise float _9114 = _9104 * _9110;
                                    float _9118 = ((_9104 == 0.0f) || (_9110 == 0.0f)) ? 0.0f : _9114;
                                    float _9119 = mad(mad(_9068.x, _8401, ((_9053 == 0.0f) || (_8400 == 0.0f)) ? 0.0f : _9092), mad(asfloat(_9091), _9087, _9005), mad(mad(_9068.y, _8402, ((_9054 == 0.0f) || (_8403 == 0.0f)) ? 0.0f : _9081), mad(asfloat(_9088), _9087, _9006), mad(asfloat(_9089), _8399, _9055)));
                                    precise float _9120 = _9118 * _9119;
                                    float _9124 = ((_9118 == 0.0f) || (_9119 == 0.0f)) ? 0.0f : _9120;
                                    float _9129 = ((asuint(_9124) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _9124);
                                    precise float _9130 = (-0.0f) - _9129;
                                    precise float _9132 = _8233 * _9129;
                                    float _9136 = ((_8233 == 0.0f) || (_9129 == 0.0f)) ? 0.0f : _9132;
                                    float _9140 = mad(_9072, clamp(mad(abs(mad(_9130, _8233, _8399)), _8987.y, _8987.x), 0.0f, 1.0f), _8990);
                                    precise float _9141 = _9140 * _9136;
                                    float _9145 = ((_9140 == 0.0f) || (_9136 == 0.0f)) ? 0.0f : _9141;
                                    uint _9146 = asuint(_9145);
                                    _11938 = asuint((((_8969 | _9146) & 2147483647u) == 0u) ? asfloat(_8969 & _9146) : max(asfloat(_8969), _9145));
                                }
                                _9156 = _11938;
                            }
                            float _9157 = asfloat(_9156);
                            float _9162 = clamp(((_9156 & 2147483647u) == 0u) ? _9157 : max(_9157, _9157), 0.0f, 1.0f);
                            uint _9165 = min((_122 + 944u), 2147483584u) >> 2u;
                            float3 _9175 = asfloat(uint3(ld_a22, ld_a23, ld_a24));
                            float _9176 = _9175.x;
                            float _9177 = _9175.y;
                            float _9178 = _9175.z;
                            precise float _9179 = _9176 * _9162;
                            bool _9181 = _9162 == 0.0f;
                            precise float _9185 = _9177 * _9162;
                            precise float _9190 = _9178 * _9162;
                            _9195 = asuint(((_9178 == 0.0f) || _9181) ? 0.0f : _9190);
                            _9196 = asuint(((_9177 == 0.0f) || _9181) ? 0.0f : _9185);
                            _9197 = asuint(((_9176 == 0.0f) || _9181) ? 0.0f : _9179);
                        }
                        precise float _9199 = _8259 - asfloat(_8244);
                        precise float _9200 = (-1.44269502162933349609375f) * _9199;
                        float _9202 = (_9199 == 0.0f) ? 0.0f : _9200;
                        float _9203 = asfloat(_9197);
                        precise float _9204 = _9202 * _9203;
                        bool _9205 = _9202 == 0.0f;
                        float _9209 = asfloat(_9196);
                        precise float _9210 = _9202 * _9209;
                        float _9214 = asfloat(_9195);
                        precise float _9215 = _9202 * _9214;
                        float _9219 = exp2((_9205 || (_9203 == 0.0f)) ? 0.0f : _9204);
                        float _9220 = exp2((_9205 || (_9209 == 0.0f)) ? 0.0f : _9210);
                        float _9221 = exp2((_9205 || (_9214 == 0.0f)) ? 0.0f : _9215);
                        float _9222 = asfloat(_8242);
                        precise float _9223 = _9219 * _9222;
                        float _9227 = ((_9219 == 0.0f) || (_9222 == 0.0f)) ? 0.0f : _9223;
                        _8243 = asuint(_9227);
                        float _9228 = asfloat(_8240);
                        precise float _9229 = _9220 * _9228;
                        float _9233 = ((_9220 == 0.0f) || (_9228 == 0.0f)) ? 0.0f : _9229;
                        _8241 = asuint(_9233);
                        float _9235 = asfloat(_8238);
                        precise float _9236 = _9221 * _9235;
                        float _9240 = ((_9221 == 0.0f) || (_9235 == 0.0f)) ? 0.0f : _9236;
                        _8239 = asuint(_9240);
                        if ((0.0f == _9240) || ((0.0f == _9233) || (0.0f == _9227)))
                        {
                            _11811 = false;
                            _11813 = false;
                            break;
                        }
                        _8237 = _8236 + 1u;
                        if (int(_8237) >= int(_8187))
                        {
                            _11811 = true;
                            _11813 = false;
                            break;
                        }
                        else
                        {
                            uint _8235 = _8234 + 1u;
                            if (_8235 < 4096u)
                            {
                                _8234 = _8235;
                                _8236 = _8237;
                                _8238 = _8239;
                                _8240 = _8241;
                                _8242 = _8243;
                                _8244 = _8245;
                                continue;
                            }
                            else
                            {
                                _11811 = _12040;
                                _11813 = true;
                                break;
                            }
                        }
                    }
                    if (_11813)
                    {
                        _11801 = false;
                        _11821 = _793;
                        _11823 = _793;
                        _11825 = _793;
                        _11827 = _793;
                        _11829 = _793;
                        _11831 = _793;
                        _11833 = _793;
                        _11835 = _793;
                        _11837 = _793;
                        _11839 = _793;
                        _11841 = _793;
                        _11843 = _793;
                        _11845 = _793;
                        _11847 = _793;
                        _11849 = _793;
                        _11851 = _793;
                        _11853 = _793;
                        _11855 = _793;
                        _11857 = _793;
                        _11859 = _793;
                        _11861 = _793;
                        _11863 = _793;
                        _11865 = _793;
                        break;
                    }
                    uint _11935;
                    uint _11936;
                    uint _11937;
                    if (_11811)
                    {
                        _11935 = _8239;
                        _11936 = _8241;
                        _11937 = _8243;
                    }
                    else
                    {
                        _11935 = _8239;
                        _11936 = _8241;
                        _11937 = _8243;
                    }
                    _9247 = _11935;
                    _9248 = _11936;
                    _9249 = _11937;
                }
                else
                {
                    _9247 = 1065353216u;
                    _9248 = 1065353216u;
                    _9249 = 1065353216u;
                }
                precise float _9250 = (-0.100000001490116119384765625f) + _5702;
                precise float _9253 = (-0.00999999977648258209228515625f) + asfloat(_9249);
                precise float _9256 = (-0.00999999977648258209228515625f) + asfloat(_9248);
                precise float _9258 = (-0.00999999977648258209228515625f) + asfloat(_9247);
                precise float _9259 = _9250 + (_5713);
                precise float _9260 = 1.01010096073150634765625f * _9253;
                float _9264 = clamp(_9260, 0.0f, 1.0f);
                precise float _9265 = (-0.0f) - _9253;
                precise float _9266 = _9265 * 1.01010096073150634765625f;
                precise float _9269 = (_9266) + 1.0f;
                precise float _9271 = 1.01010096073150634765625f * _9258;
                float _9274 = clamp(_9271, 0.0f, 1.0f);
                precise float _9275 = (-0.0f) - _9258;
                precise float _9276 = _9275 * 1.01010096073150634765625f;
                precise float _9279 = (_9276) + 1.0f;
                precise float _9281 = 1.01010096073150634765625f * _9256;
                float _9284 = clamp(_9281, 0.0f, 1.0f);
                precise float _9285 = (-0.0f) - _9256;
                precise float _9286 = _9285 * 1.01010096073150634765625f;
                precise float _9289 = (_9286) + 1.0f;
                precise float _9291 = 1.111111164093017578125f * _9259;
                float _9295 = clamp(_9291, 0.0f, 1.0f);
                float _9305 = (((_5140 | _5139) & 2147483647u) == 0u) ? asfloat(_5140 & _5139) : max(asfloat(_5140), asfloat(_5139));
                uint _9307 = asuint(_9305);
                float _9313 = (((_9307 | _5138) & 2147483647u) == 0u) ? asfloat(_9307 & _5138) : max(_9305, asfloat(_5138));
                float _9314 = mad(0.5f, clamp(_9279, 0.0f, 1.0f), _9274);
                float _9315 = mad(0.5f, clamp(_9269, 0.0f, 1.0f), _9264);
                float _9316 = mad(0.5f, clamp(_9289, 0.0f, 1.0f), _9284);
                float _9317 = asfloat(_7236);
                precise float _9318 = _9295 * _9317;
                uint _9327 = min((_122 + 2080u), 2147483584u) >> 2u;
                float3 _9337 = asfloat(uint3(ld_a105, ld_a106, ld_a107));
                uint _9344 = min((_122 + 2096u), 2147483584u) >> 2u;
                float3 _9354 = asfloat(uint3(ld_a108, ld_a109, ld_a110));
                float _9358 = _9315 * _8109;
                float _9362 = _9316 * _8119;
                float _9366 = _9314 * _8124;
                float _9370 = asfloat(_7237);
                precise float _9372 = _9295 * _9370;
                float _9376 = asfloat(_7238);
                precise float _9377 = _9295 * _9376;
                float _9382 = abs(_7470.w);
                float _9383 = mad(_9382, mad(_9295, _9317, -1.0f), 1.0f);
                float _9384 = mad(_9382, mad(_9295, _9370, -1.0f), 1.0f);
                precise float _9385 = _7675 * _9264;
                float _9389 = _9385;
                precise float _9390 = _7671 * _9284;
                float _9394 = _9390;
                float _9395 = mad(_9382, mad(_9295, _9376, -1.0f), 1.0f);
                precise float _9396 = _9383 * _9264;
                precise float _9400 = (-0.0f) - _9383;
                precise float _9402 = _9384 * _9284;
                precise float _9406 = (-0.0f) - _9384;
                precise float _9408 = _7667 * _9274;
                float _9412 = _9408;
                precise float _9413 = _9395 * _9274;
                float _9420 = clamp(mad(_9313, _9337.x, _9354.x), 0.0f, 1.0f);
                precise float _9423 = (-0.0f) - _9395;
                float _9427 = clamp(mad(_9313, _9337.z, _9354.z), 0.0f, 1.0f);
                float _9428 = _9420 * _1614;
                float _9434 = asfloat(_7879);
                precise float _9435 = _9427 * _9434;
                float _9440 = mad(0.3183098733425140380859375f, clamp(mad(_9313, _9337.y, _9354.y), 0.0f, 1.0f), _9428);
                float _9441 = _9440 + (_8022);
                float _9442 = _9440 + (_8038);
                float _9443 = _9440 + (_8042);
                float _9444 = _9389 * _9441;
                float _9449 = _9394 * _9442;
                float _9454 = _9412 * _9443;
                float _9459 = asfloat(_7878);
                precise float _9460 = _9427 * _9459;
                float _9464 = asfloat(_7877);
                precise float _9465 = _9427 * _9464;
                _9478 = asuint(mad(_9465, mad(0.75f, mad(_9423, _9274, 1.0f), _9413), mad(_9454, _9377, _9366)));
                _9479 = asuint(mad(_9460, mad(0.75f, mad(_9406, _9284, 1.0f), _9402), mad(_9449, _9372, _9362)));
                _9480 = asuint(mad(_9435, mad(0.75f, mad(_9400, _9264, 1.0f), _9396), mad(_9444, _9318, _9358)));
            }
            else
            {
                _9478 = 0u;
                _9479 = 0u;
                _9480 = 0u;
            }
            uint _9484 = min((_122 + 2176u), 2147483584u) >> 2u;
            float3 _9494 = asfloat(uint3(ld_a111, ld_a112, ld_a113));
            uint _9511 = min((_122 + 2224u), 2147483584u) >> 2u;
            float4 _9524 = asfloat(uint4(ld_a114, ld_a115, ld_a116, ld_a117));
            uint _9532 = min((_122 + 2240u), 2147483584u) >> 2u;
            float4 _9545 = asfloat(uint4(ld_a118, ld_a119, ld_a120, ld_a121));
            float _9548 = _9545.z;
            precise float _9550 = 1.0f / asfloat(uint3(_793, _793, ld_a122)).z;
            uint _9556 = min((_122 + 2256u), 2147483584u) >> 2u;
            float4 _9569 = asfloat(uint4(ld_a123, ld_a124, ld_a125, ld_a126));
            float _9572 = _9569.z;
            float _9573 = _9569.w;
            precise float _9574 = _1742 * _9550;
            precise float _9580 = 1.0f + log2((_7244 || (_9550 == 0.0f)) ? 0.0f : _9574);
            precise float _9581 = _7909.w + _9580;
            float4 _9602 = tex2d_100_2112.SampleLevel(_59, float2(mad(_9524.z, _1741, _9524.x), mad(_9524.w, _1740, _9524.y)), ((asuint(_9581) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _9581));
            uint _9610 = min((_122 + 2192u), 2147483584u) >> 2u;
            float4 _9621 = asfloat(uint4(_793, ld_a127, ld_a128, ld_a129));
            float _9624 = _9621.w;
            precise float _9625 = _4113 * _4113;
            uint _9629 = min((_122 + 2880u), 2147483584u) >> 2u;
            float4 _9640 = asfloat(uint4(_793, ld_a130, ld_a131, ld_a132));
            precise float _9645 = _9545.w - _9548;
            precise float _9649 = 1.0f - mad(_9621.z, _1742, _9621.y);
            float _9653 = log2(clamp(_9649, 0.0f, 1.0f));
            float _9654 = mad(_9645, clamp(mad(sqrt(mad(_4114, _4114, mad(_4112, _4112, _9625))), _9545.x, _9545.y), 0.0f, 1.0f), _9548);
            precise float _9655 = _9624 * _9653;
            float _9660 = exp2(_9655);
            float _9661 = mad(_9494.x, _9602.x, _9640.y);
            float _9662 = mad(_9494.y, _9602.y, _9640.z);
            float _9663 = mad(_9494.z, _9602.z, _9640.w);
            precise float _9664 = _9660 * _9661;
            float _9668 = _9664;
            precise float _9669 = _9660 * _9662;
            float _9672 = _9669;
            precise float _9673 = _9660 * _9663;
            float _9676 = _9673;
            precise float _9677 = _9668 * _9654;
            float _9681 = _9677;
            precise float _9682 = _9672 * _9654;
            float _9685 = _9682;
            precise float _9686 = _9676 * _9654;
            float _9689 = _9686;
            uint _9710;
            if (_9572 == (-1.0f))
            {
                _9710 = 1065353216u;
            }
            else
            {
                precise float _9690 = _1740 - _9569.y;
                precise float _9691 = _1741 - _9569.x;
                precise float _9692 = 1.0f - _9573;
                precise float _9693 = _9690 * _9690;
                float _9696 = rcp(_9692);
                precise float _9697 = (-0.0f) - _9573;
                float _9698 = mad(_9572, sqrt(mad(_9691, _9691, _9693)), _9697);
                float _9699 = _9698 * _9696;
                float _9704 = clamp(_9699, 0.0f, 1.0f);
                float _9705 = (-2.0f) * _9704;
                float _9706 = _9705 + 3.0f;
                float _9707 = _9704 * _9704;
                _9710 = asuint(mad(_9707, _9706, 9.9999997473787516355514526367188e-05f));
            }
            float _9711 = asfloat(_9710);
            float _9712 = _9685 * _9711;
            bool _9714 = _9711 == 0.0f;
            float _9716 = ((_9685 == 0.0f) || _9714) ? 0.0f : _9712;
            float _9718 = _7821 + ((_8140 || _8127) ? 0.0f : _8139);
            precise float _9719 = (-0.25f) + _5718;
            float _9721 = _9681 * _9711;
            float _9724 = ((_9681 == 0.0f) || _9714) ? 0.0f : _9721;
            float _9725 = _9689 * _9711;
            float _9728 = ((_9689 == 0.0f) || _9714) ? 0.0f : _9725;
            float _9729 = _7816 + ((_8126 || _8127) ? 0.0f : _8125);
            float _9730 = _2223 * _7253;
            float _9733 = ((_2223 == 0.0f) || _8011) ? 0.0f : _9730;
            float _9734 = asfloat(_5697 ? _5171 : 1065353216u);
            float _9736 = _9716 * _7800;
            precise float _9740 = 1.33333337306976318359375f * _9719;
            float _9744 = clamp((_9719 == 0.0f) ? 0.0f : _9740, 0.0f, 1.0f);
            float _9745 = _7811 + ((_8136 || _8127) ? 0.0f : _8135);
            float _9748 = _2219 * _7661;
            float _9751 = ((_2219 == 0.0f) || _8003) ? 0.0f : _9748;
            float _9752 = _2199 * _7660;
            float _9755 = ((_2199 == 0.0f) || _8064) ? 0.0f : _9752;
            float _9756 = _9724 * _7800;
            float _9760 = _9728 * _7800;
            uint _9765 = 1224u + _284;
            float _9773 = asfloat(ld_a133);
            float _9775 = _9733 * _9744;
            bool _9777 = _9744 == 0.0f;
            float _9779 = ((_9733 == 0.0f) || _9777) ? 0.0f : _9775;
            float _9781 = asfloat(_9479);
            float _9782 = asfloat(_5139);
            float _9783 = _9781 * _9782;
            float _9788 = asfloat(_9480);
            float _9789 = asfloat(_5140);
            float _9790 = _9788 * _9789;
            float _9796 = _9751 * _9744;
            float _9799 = ((_9751 == 0.0f) || _9777) ? 0.0f : _9796;
            float _9801 = asfloat(_9478);
            float _9802 = asfloat(_5138);
            float _9803 = _9801 * _9802;
            float _9809 = _9755 * _9744;
            float _9812 = ((_9755 == 0.0f) || _9777) ? 0.0f : _9809;
            float _9814 = asfloat(_5137);
            precise float _9815 = _9789 + _9814;
            float _9816 = asfloat(_5136);
            precise float _9817 = _9782 + _9816;
            float _9818 = asfloat(_5135);
            precise float _9819 = _9802 + _9818;
            precise float _9826 = _9815 + _7880;
            uint _9827 = asuint(_9826);
            precise float _9828 = _9817 + _7881;
            uint _9829 = asuint(_9828);
            float _9830 = min(_9779, 0.0f);
            bool _9838 = (asuint(_9773) & 2147483647u) > 2139095040u;
            float _9840 = (((asuint(_9779) & 2147483647u) > 2139095040u) || _9838) ? min(_9830, _9773) : max(_9830, min(max(_9779, 0.0f), _9773));
            float _9841 = min(_9799, 0.0f);
            float _9849 = (((asuint(_9799) & 2147483647u) > 2139095040u) || _9838) ? min(_9841, _9773) : max(_9841, min(max(_9799, 0.0f), _9773));
            float _9850 = min(_9812, 0.0f);
            float _9858 = (((asuint(_9812) & 2147483647u) > 2139095040u) || _9838) ? min(_9850, _9773) : max(_9850, min(max(_9812, 0.0f), _9773));
            float _9861 = _9840 * _7800;
            precise float _9865 = _1730 + _1711;
            _1665 = asuint(_9865);
            float _9866 = _9849 * _7800;
            float _9871 = _9858 * _7800;
            precise float _9875 = _9819 + _7882;
            uint _9876 = asuint(_9875);
            float _9877 = asfloat(_1202);
            float _9880 = mad(((_9849 == 0.0f) || _7803) ? 0.0f : _9866, _9734, mad(mad(mad(_9734, _9724, ((_8037 == 0.0f) || (_8031 == 0.0f)) ? 0.0f : _8051), _7800, _9729), _7880, mad(mad(((_9724 == 0.0f) || _7803) ? 0.0f : _9756, _9734, (_7823 || (_7816 == 0.0f)) ? 0.0f : _7827), _9814, ((_9788 == 0.0f) || (_9789 == 0.0f)) ? 0.0f : _9790)));
            float _9881 = mad(((_9840 == 0.0f) || _7803) ? 0.0f : _9861, _9734, mad(mad(mad(_9734, _9716, ((_8062 == 0.0f) || (_8032 == 0.0f)) ? 0.0f : _8078), _7800, _9745), _7881, mad(mad(((_9716 == 0.0f) || _7803) ? 0.0f : _9736, _9734, (_7823 || (_7811 == 0.0f)) ? 0.0f : _7822), _9816, ((_9781 == 0.0f) || (_9782 == 0.0f)) ? 0.0f : _9783)));
            float _9882 = mad(((_9858 == 0.0f) || _7803) ? 0.0f : _9871, _9734, mad(mad(mad(_9734, _9728, ((_8114 == 0.0f) || (_8046 == 0.0f)) ? 0.0f : _8130), _7800, _9718), _7882, mad(mad(((_9728 == 0.0f) || _7803) ? 0.0f : _9760, _9734, (_7823 || (_7821 == 0.0f)) ? 0.0f : _7831), _9818, ((_9801 == 0.0f) || (_9802 == 0.0f)) ? 0.0f : _9803)));
            float _9889 = (((_9827 | _9829) & 2147483647u) == 0u) ? asfloat(_9827 & _9829) : max(_9826, _9828);
            uint _9891 = asuint(_9889);
            float _9897 = (((_9891 | _9876) & 2147483647u) == 0u) ? asfloat(_9891 & _9876) : max(_9889, _9875);
            uint _9898 = asuint(_9897);
            float _9899 = asfloat(_5476);
            float _9908 = (((897988541u | _5476) & 2147483647u) == 0u) ? asfloat(897988541u & _5476) : max(9.9999999747524270787835121154785e-07f, _9899);
            float _9909 = asfloat(_5477);
            float _9916 = (((897988541u | _5477) & 2147483647u) == 0u) ? asfloat(897988541u & _5477) : max(9.9999999747524270787835121154785e-07f, _9909);
            float _9917 = asfloat(_5478);
            float _9924 = (((897988541u | _5478) & 2147483647u) == 0u) ? asfloat(897988541u & _5478) : max(9.9999999747524270787835121154785e-07f, _9917);
            if ((_9877 < _9865) ? (!(_1711 < _9877)) : true)
            {
                _1681 = _1680;
                _1683 = _1682;
                _1685 = _1684;
                _1687 = _1686;
                _1699 = _1698;
                _1701 = _1700;
                _1703 = _1702;
            }
            else
            {
                precise float _9927 = _9877 - _1711;
                float _9928 = rcp(_9908);
                precise float _9929 = (-1.44269502162933349609375f) * _9927;
                float _9931 = (_9927 == 0.0f) ? 0.0f : _9929;
                float _9932 = rcp(_9924);
                precise float _9933 = _9931 * _9899;
                bool _9934 = _9931 == 0.0f;
                precise float _9938 = _9931 * _9909;
                precise float _9942 = _9931 * _9917;
                float _9946 = rcp(_9916);
                float _9947 = exp2((_9934 || (_9899 == 0.0f)) ? 0.0f : _9933);
                float _9948 = exp2((_9934 || (_9909 == 0.0f)) ? 0.0f : _9938);
                float _9949 = exp2((_9934 || (_9917 == 0.0f)) ? 0.0f : _9942);
                precise float _9950 = 1.0f - _9947;
                precise float _9951 = 1.0f - _9948;
                float _9952 = _9950 * _9880;
                float _9956 = ((_9950 == 0.0f) || (_9880 == 0.0f)) ? 0.0f : _9952;
                float _9957 = asfloat(_1688);
                precise float _9958 = _9947 * _9957;
                precise float _9964 = 1.0f - _9949;
                float _9965 = _9951 * _9881;
                float _9969 = ((_9951 == 0.0f) || (_9881 == 0.0f)) ? 0.0f : _9965;
                float _9970 = _9956 * _9928;
                float _9975 = _9964 * _9882;
                float _9979 = ((_9964 == 0.0f) || (_9882 == 0.0f)) ? 0.0f : _9975;
                float _9980 = _9969 * _9946;
                float _9985 = asfloat(_1693);
                precise float _9986 = _9949 * _9985;
                float _9995 = _9979 * _9932;
                float _10000 = asfloat(_1691);
                precise float _10001 = _9948 * _10000;
                _1681 = 1u;
                _1683 = asuint(mad(((_9979 == 0.0f) || (_9932 == 0.0f)) ? 0.0f : _9995, _9985, asfloat(_1662)));
                _1685 = asuint(mad(((_9969 == 0.0f) || (_9946 == 0.0f)) ? 0.0f : _9980, _10000, asfloat(_1660)));
                _1687 = asuint(mad(((_9956 == 0.0f) || (_9928 == 0.0f)) ? 0.0f : _9970, _9957, asfloat(_1658)));
                _1699 = asuint(((_9949 == 0.0f) || (_9985 == 0.0f)) ? 0.0f : _9986);
                _1701 = asuint(((_9947 == 0.0f) || (_9957 == 0.0f)) ? 0.0f : _9958);
                _1703 = asuint(((_9948 == 0.0f) || (_10000 == 0.0f)) ? 0.0f : _10001);
            }
            precise float _10013 = (-1.44269502162933349609375f) * _1730;
            float _10015 = (_1730 == 0.0f) ? 0.0f : _10013;
            float _10016 = asfloat(_3497);
            float _10017 = rcp(_10016);
            bool _10018 = 0.0f < _10016;
            float _10019 = asfloat(_1678);
            precise float _10020 = _1711 - _10019;
            precise float _10021 = _10015 * _9899;
            bool _10022 = _10015 == 0.0f;
            precise float _10026 = _10015 * _9909;
            precise float _10030 = _10015 * _9917;
            float _10034 = rcp(_9908);
            float _10035 = asfloat(_3499);
            float _10036 = _10035 * _10017;
            bool _10038 = _10017 == 0.0f;
            float _10042 = asfloat(_3496);
            float _10043 = _10042 * _10017;
            float _10048 = exp2((_10022 || (_9899 == 0.0f)) ? 0.0f : _10021);
            precise float _10050 = asfloat(_1652) + 1.0f;
            float _10052 = exp2((_10022 || (_9909 == 0.0f)) ? 0.0f : _10026);
            _1653 = WaveReadLaneFirst(asuint(_10050));
            float _10053 = exp2((_10022 || (_9917 == 0.0f)) ? 0.0f : _10030);
            precise float _10054 = 1.0f - _10048;
            float _10055 = rcp(_9924);
            float _10056 = _10054 * _9880;
            float _10060 = ((_10054 == 0.0f) || (_9880 == 0.0f)) ? 0.0f : _10056;
            precise float _10061 = 1.0f - _10052;
            float _10062 = asfloat(_3498);
            float _10063 = _10062 * _10017;
            precise float _10068 = 1.0f - _10053;
            float _10069 = rcp(_9916);
            float _10070 = _10061 * _9881;
            float _10074 = ((_10061 == 0.0f) || (_9881 == 0.0f)) ? 0.0f : _10070;
            float _10075 = _10060 * _10034;
            float _10079 = ((_10060 == 0.0f) || (_10034 == 0.0f)) ? 0.0f : _10075;
            uint _10080 = asuint(_10079);
            float _10081 = _10068 * _9882;
            float _10085 = ((_10068 == 0.0f) || (_9882 == 0.0f)) ? 0.0f : _10081;
            precise float _10086 = 1.0f / _1219;
            float _10087 = asfloat(_1688);
            float _10089 = mad(_10079, _10087, asfloat(_1658));
            _1659 = asuint(_10089);
            precise float _10090 = _10048 * _10087;
            float _10094 = ((_10048 == 0.0f) || (_10087 == 0.0f)) ? 0.0f : _10090;
            _1690 = asuint(_10094);
            float _10095 = _10085 * _10055;
            float _10099 = ((_10085 == 0.0f) || (_10055 == 0.0f)) ? 0.0f : _10095;
            uint _10100 = asuint(_10099);
            float _10101 = _10074 * _10069;
            float _10105 = ((_10074 == 0.0f) || (_10069 == 0.0f)) ? 0.0f : _10101;
            uint _10106 = asuint(_10105);
            float _10110 = asfloat(_1693);
            float _10112 = mad(_10099, _10110, asfloat(_1662));
            _1663 = asuint(_10112);
            float _10119 = (((_10080 | _10106) & 2147483647u) == 0u) ? asfloat(_10080 & _10106) : max(_10079, _10105);
            uint _10121 = asuint(_10119);
            float _10127 = (((_10121 | _10100) & 2147483647u) == 0u) ? asfloat(_10121 & _10100) : max(_10119, _10099);
            uint _10128 = asuint(_10127);
            float _10129 = asfloat(_1691);
            float _10131 = mad(_10105, _10129, asfloat(_1660));
            _1661 = asuint(_10131);
            precise float _10132 = _10094 * _10094;
            precise float _10133 = _10052 * _10129;
            float _10137 = ((_10052 == 0.0f) || (_10129 == 0.0f)) ? 0.0f : _10133;
            _1692 = asuint(_10137);
            precise float _10138 = _9865 * _10086;
            bool _10139 = _9865 == 0.0f;
            float _10143 = clamp((_10139 || (_10086 == 0.0f)) ? 0.0f : _10138, 0.0f, 1.0f);
            float _10152 = (((730643660u | _10128) & 2147483647u) == 0u) ? asfloat(730643660u & _10128) : max(9.9999999600419720025001879548654e-13f, _10127);
            precise float _10153 = _10053 * _10110;
            float _10157 = ((_10053 == 0.0f) || (_10110 == 0.0f)) ? 0.0f : _10153;
            _1694 = asuint(_10157);
            precise float _10158 = _10132 * _10132;
            _1673 = asuint(mad(_10152, _1711, asfloat(_1672)));
            float _10162 = _10152 + asfloat(_1666);
            _1667 = asuint(_10162);
            _1675 = asuint(mad(asfloat(_10018 ? asuint(((_10035 == 0.0f) || _10038) ? 0.0f : _10036) : 0u), _10152, asfloat(_1674)));
            _1671 = asuint(mad(asfloat(_10018 ? asuint(((_10062 == 0.0f) || _10038) ? 0.0f : _10063) : 0u), _10152, asfloat(_1670)));
            _1669 = asuint(mad(asfloat(_10018 ? asuint(((_10042 == 0.0f) || _10038) ? 0.0f : _10043) : 0u), _10152, asfloat(_1668)));
            _1679 = asuint(mad(_10158, _10020, _10019));
            float _10174 = _10152 + asfloat(_1676);
            _1677 = asuint(_10174);
            uint _10416;
            if (1.0f > _10143)
            {
                precise float _10176 = _1356 + (-1.0f);
                uint _10180 = min((_122 + 2464u), 2147483584u) >> 2u;
                float4 _10193 = asfloat(uint4(ld_a134, ld_a135, ld_a136, ld_a137));
                float _10194 = _10193.x;
                float _10195 = _10193.y;
                float _10197 = _10193.w;
                uint _10201 = min((_122 + 2480u), 2147483584u) >> 2u;
                float4 _10214 = asfloat(uint4(ld_a138, ld_a139, ld_a140, ld_a141));
                float _10221 = _10214.w;
                float3 _10230 = asfloat(uint3(_793, _793, ld_a142));
                float _10231 = _10230.z;
                float _10240 = float(asuint(_10214.y));
                float _10241 = float(asuint(_10214.x));
                float _10242 = float(asuint(_10214.z));
                float _10243 = log2(mad(_10193.z, _9865, 1.0f));
                precise float _10244 = (-1.0f) + _10240;
                precise float _10246 = _10240 * _511;
                precise float _10250 = (-1.0f) + _10241;
                precise float _10252 = _10241 * _528;
                precise float _10256 = (-1.0f) + _10242;
                float _10258 = floor(((_10240 == 0.0f) || _1119) ? 0.0f : _10246);
                float _10260 = floor(((_10241 == 0.0f) || _1114) ? 0.0f : _10252);
                precise float _10262 = _10197 * _10243;
                float _10266 = ((_10197 == 0.0f) || (_10243 == 0.0f)) ? 0.0f : _10262;
                uint _10268 = asuint(_10244) | asuint(_10258);
                precise float _10273 = _1355 + (-1.0f);
                uint _10275 = asuint(_10250) | asuint(_10260);
                precise float _10280 = _10242 * _10266;
                float _10305 = floor(((_10242 == 0.0f) || (_10266 == 0.0f)) ? 0.0f : _10280);
                float _10307 = asfloat(_1704);
                precise float _10308 = 1.0f - _10307;
                uint _10312 = asuint(_10256) | asuint(_10305);
                float _10323 = (((_1690 | _1692) & 2147483647u) == 0u) ? asfloat(_1690 & _1692) : max(_10094, _10137);
                uint _10325 = asuint(_10323);
                uint _10332 = uint(int(((_10312 & 2147483647u) == 0u) ? asfloat(_10312) : min(_10256, _10305)));
                precise float _10333 = 1.0f - ((((_10325 | _1694) & 2147483647u) == 0u) ? asfloat(_10325 & _1694) : max(_10323, _10157));
                float _10350 = float(int(_10332));
                precise float _10351 = _10194 * _9865;
                precise float _10355 = _10231 * _10350;
                float _10359 = ((_10231 == 0.0f) || (_10350 == 0.0f)) ? 0.0f : _10355;
                precise float _10361 = _10221 * _10359;
                precise float _10367 = (-1.0f) + exp2(((_10194 == 0.0f) || _10139) ? 0.0f : _10351);
                precise float _10368 = _10195 * _10367;
                precise float _10374 = (-1.0f) + exp2(((_10221 == 0.0f) || (_10359 == 0.0f)) ? 0.0f : _10361);
                float _10375 = mad(clamp(((_10195 == 0.0f) || (_10367 == 0.0f)) ? 0.0f : _10368, 0.0f, 1.0f), mad(mad(_10143, _10273, 1.0f), _1354, -0.100000001490116119384765625f), 0.100000001490116119384765625f);
                precise float _10377 = (-0.0f) - asfloat(ld_a143);
                float _10378 = mad(_10374, _10377, _9865);
                precise float _10384 = (-0.0f) - clamp(_10308, 0.0f, 1.0f);
                float _10386 = clamp(mad(_10384, _10143, tex3d_100_1120.SampleLevel(_54, float3(_528, _511, _10266), 0.0f).x), 0.0f, 1.0f);
                float _10387 = mad(0.100000001490116119384765625f, _10333, 1.0f);
                float _10388 = mad(_10176, _10386, 1.0f);
                precise float _10389 = _10307 - _10386;
                precise float _10396 = tex3d_100_1696.Load(int4(uint3(uint(int(((_10275 & 2147483647u) == 0u) ? asfloat(_10275) : min(_10250, _10260))), uint(int(((_10268 & 2147483647u) == 0u) ? asfloat(_10268) : min(_10244, _10258))), _10332), 0u)).x - (((asuint(_10378) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _10378));
                precise float _10397 = _10388 * _10375;
                float _10401 = ((_10388 == 0.0f) || (_10375 == 0.0f)) ? 0.0f : _10397;
                precise float _10403 = _10387 * _10396;
                float _10407 = ((_10387 == 0.0f) || (_10396 == 0.0f)) ? 0.0f : _10403;
                uint _10410 = asuint(_10401) | asuint(_10407);
                _1705 = asuint(((asuint(_10389) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _10389));
                _10416 = asuint(((_10410 & 2147483647u) == 0u) ? asfloat(_10410) : min(_10401, _10407));
            }
            else
            {
                _1705 = _1704;
                _10416 = _1731;
            }
            _1708 = asuint((((1036831949u | _10416) & 2147483647u) == 0u) ? asfloat(1036831949u & _10416) : max(0.100000001490116119384765625f, asfloat(_10416)));
            if (_599)
            {
                uint _10425 = 576u + _753;
                uint _10434 = 592u + _753;
                float _10442 = asfloat(ld_a144);
                uint _10443 = 596u + _753;
                float _10451 = asfloat(ld_a145);
                precise float _10452 = 1.0f / asfloat(ld_a146);
                precise float _10453 = 68.0f * _10442;
                float _10456 = (_10442 == 0.0f) ? 0.0f : _10453;
                float _10457 = asfloat(_1695);
                precise float _10458 = _10457 * _10452;
                bool _10460 = _10452 == 0.0f;
                precise float _10464 = _9865 * _10452;
                float _10470 = log2(mad(clamp(((_10457 == 0.0f) || _10460) ? 0.0f : _10458, 0.0f, 1.0f), _10451, 1.0f));
                float _10471 = log2(mad(clamp((_10139 || _10460) ? 0.0f : _10464, 0.0f, 1.0f), _10451, 1.0f));
                precise float _10472 = _10456 * _10470;
                bool _10473 = _10456 == 0.0f;
                precise float _10477 = _10456 * _10471;
                uint _10481 = uint(int((_10473 || (_10470 == 0.0f)) ? 0.0f : _10472));
                uint _10482 = uint(int((_10473 || (_10471 == 0.0f)) ? 0.0f : _10477));
                if (int(_10481) < int(_10482))
                {
                    bool _11815;
                    uint _10484 = 0u;
                    uint _10486 = _10481;
                    uint _10487;
                    bool _10518;
                    for (;;)
                    {
                        rwtex3d_99_384[uint3(_428, _429, _10486)] = float4(_10089, _10131, _10112, 0.0f);
                        rwtex3d_99_352[uint3(_428, _429, _10486)] = float4(_10094, _10137, _10157, 1.0f);
                        _10487 = 1u + _10486;
                        _10518 = _10487 == _10482;
                        if (_10518)
                        {
                            _11815 = false;
                            break;
                        }
                        else
                        {
                            uint _10485 = _10484 + 1u;
                            if (_10485 < 4096u)
                            {
                                _10484 = _10485;
                                _10486 = _10487;
                                continue;
                            }
                            else
                            {
                                _11815 = true;
                                break;
                            }
                        }
                    }
                    if (_11815)
                    {
                        _11801 = false;
                        _11821 = _1653;
                        _11823 = _793;
                        _11825 = _1659;
                        _11827 = _1661;
                        _11829 = _1663;
                        _11831 = _1665;
                        _11833 = _1667;
                        _11835 = _1669;
                        _11837 = _1671;
                        _11839 = _1673;
                        _11841 = _1675;
                        _11843 = _1677;
                        _11845 = _1679;
                        _11847 = _1681;
                        _11849 = _1683;
                        _11851 = _1685;
                        _11853 = _1687;
                        _11855 = _1690;
                        _11857 = _1692;
                        _11859 = _1694;
                        _11861 = _1699;
                        _11863 = _1701;
                        _11865 = _1703;
                        break;
                    }
                }
            }
            _1655 = _1654 + 1u;
            float _10533 = asfloat(_1697);
            _1657 = (_9865 > _1147) ? _1656 : asuint((((_1656 | _9898) & 2147483647u) == 0u) ? asfloat(_1656 & _9898) : max(asfloat(_1656), _9897));
            if ((int(_1655) > int(9999u)) ? false : (((0.0f < _10533) || (0.0f > _10533)) ? false : ((_9865 > _1128) ? false : ((_1218 >= _10157) ? ((_1218 >= _10137) ? (!(_1218 >= _10094)) : true) : true))))
            {
                uint _1651 = _1650 + 1u;
                if (_1651 < 4096u)
                {
                    _1650 = _1651;
                    _1652 = _1653;
                    _1654 = _1655;
                    _1656 = _1657;
                    _1658 = _1659;
                    _1660 = _1661;
                    _1662 = _1663;
                    _1664 = _1665;
                    _1666 = _1667;
                    _1668 = _1669;
                    _1670 = _1671;
                    _1672 = _1673;
                    _1674 = _1675;
                    _1676 = _1677;
                    _1678 = _1679;
                    _1680 = _1681;
                    _1682 = _1683;
                    _1684 = _1685;
                    _1686 = _1687;
                    _1688 = _1690;
                    _1691 = _1692;
                    _1693 = _1694;
                    _1695 = _1665;
                    _1696 = _1697;
                    _1698 = _1699;
                    _1700 = _1701;
                    _1702 = _1703;
                    _1704 = _1705;
                    _1706 = _1708;
                    _1709 = _1710;
                    continue;
                }
                else
                {
                    _11801 = false;
                    _11821 = _1653;
                    _11823 = _1657;
                    _11825 = _1659;
                    _11827 = _1661;
                    _11829 = _1663;
                    _11831 = _1665;
                    _11833 = _1667;
                    _11835 = _1669;
                    _11837 = _1671;
                    _11839 = _1673;
                    _11841 = _1675;
                    _11843 = _1677;
                    _11845 = _1679;
                    _11847 = _1681;
                    _11849 = _1683;
                    _11851 = _1685;
                    _11853 = _1687;
                    _11855 = _1690;
                    _11857 = _1692;
                    _11859 = _1694;
                    _11861 = _1699;
                    _11863 = _1701;
                    _11865 = _1703;
                    break;
                }
            }
            else
            {
                _11801 = true;
                _11821 = _1653;
                _11823 = _1657;
                _11825 = _1659;
                _11827 = _1661;
                _11829 = _1663;
                _11831 = _1665;
                _11833 = _1667;
                _11835 = _1669;
                _11837 = _1671;
                _11839 = _1673;
                _11841 = _1675;
                _11843 = _1677;
                _11845 = _1679;
                _11847 = _1681;
                _11849 = _1683;
                _11851 = _1685;
                _11853 = _1687;
                _11855 = _1690;
                _11857 = _1692;
                _11859 = _1694;
                _11861 = _1699;
                _11863 = _1701;
                _11865 = _1703;
                break;
            }
        }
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
        uint _11930;
        uint _11931;
        uint _11932;
        uint _11933;
        uint _11934;
        bool _12038;
        if (_11801)
        {
            _11910 = _11823;
            _11911 = _11825;
            _11912 = _11827;
            _11913 = _11829;
            _11914 = _11833;
            _11915 = _11835;
            _11916 = _11837;
            _11917 = _11839;
            _11918 = _11841;
            _11919 = _11843;
            _11920 = _11845;
            _11921 = _11847;
            _11922 = _11849;
            _11923 = _11851;
            _11924 = _11853;
            _11925 = _11855;
            _11926 = _11857;
            _11927 = _11859;
            _11928 = _1697;
            _11929 = _11861;
            _11930 = _11863;
            _11931 = _11865;
            _11932 = _11831;
            _11933 = _11821;
            _11934 = _11831;
            _12038 = true;
        }
        else
        {
            _11910 = _793;
            _11911 = _793;
            _11912 = _793;
            _11913 = _793;
            _11914 = _793;
            _11915 = _793;
            _11916 = _793;
            _11917 = _793;
            _11918 = _793;
            _11919 = _793;
            _11920 = _793;
            _11921 = _793;
            _11922 = _793;
            _11923 = _793;
            _11924 = _793;
            _11925 = _793;
            _11926 = _793;
            _11927 = _793;
            _11928 = _793;
            _11929 = _793;
            _11930 = _793;
            _11931 = _793;
            _11932 = _793;
            _11933 = _793;
            _11934 = _793;
            _12038 = false;
        }
        _10547 = _11910;
        _10548 = _11911;
        _10549 = _11912;
        _10550 = _11913;
        _10551 = _11914;
        _10552 = _11915;
        _10553 = _11916;
        _10554 = _11917;
        _10555 = _11918;
        _10556 = _11919;
        _10557 = _11920;
        _10558 = _11921;
        _10559 = _11922;
        _10560 = _11923;
        _10561 = _11924;
        _10562 = _11925;
        _10563 = _11926;
        _10564 = _11927;
        _10565 = _11928;
        _10566 = _11929;
        _10567 = _11930;
        _10568 = _11931;
        _10569 = _11932;
        _10570 = _11933;
        _10571 = _11934;
        _11799 = _12038;
    }
    if (_11799)
    {
        bool _11817;
        if (_599)
        {
            uint _10572 = 576u + _753;
            uint _10580 = 592u + _753;
            float _10587 = asfloat(heap_bab(_742).Load(min(((_10580 < _753) ? 592u : _10580), 2147483584u)));
            uint _10588 = 596u + _753;
            float _10595 = asfloat(heap_bab(_742).Load(min(((_10588 < _753) ? 596u : _10588), 2147483584u)));
            precise float _10596 = 1.0f / asfloat(heap_bab(_742).Load(min(((_10572 < _753) ? 576u : _10572), 2147483584u)));
            float _10597 = asfloat(_10571);
            precise float _10598 = _10597 * _10596;
            bool _10600 = _10596 == 0.0f;
            precise float _10605 = 68.0f * _10587;
            float _10607 = (_10587 == 0.0f) ? 0.0f : _10605;
            float _10608 = log2(mad(clamp(((_10597 == 0.0f) || _10600) ? 0.0f : _10598, 0.0f, 1.0f), _10595, 1.0f));
            precise float _10609 = _10607 * _10608;
            bool _10610 = _10607 == 0.0f;
            uint _10614 = uint(int((_10610 || (_10608 == 0.0f)) ? 0.0f : _10609));
            bool _12042;
            if (int(68u) > int(_10614))
            {
                precise float _10616 = _1128 * _10596;
                float _10622 = log2(mad(clamp(((_1128 == 0.0f) || _10600) ? 0.0f : _10616, 0.0f, 1.0f), _10595, 1.0f));
                precise float _10623 = _10607 * _10622;
                uint _10627 = uint(int((_10610 || (_10622 == 0.0f)) ? 0.0f : _10623));
                bool _11819;
                uint _10628 = 0u;
                uint _10630 = _10614;
                uint _10631;
                bool _10669;
                for (;;)
                {
                    heap_rwtex3d(min(_44.Load(min((((_99 + 384u) >> 5u) << 2u), 2147483584u)), NULL_SLOT))[uint3(_428, _429, _10630)] = float4(asfloat(_10548), asfloat(_10549), asfloat(_10550), 0.0f);
                    heap_rwtex3d(min(_44.Load(min((((_99 + 352u) >> 5u) << 2u), 2147483584u)), NULL_SLOT))[uint3(_428, _429, _10630)] = float4(asfloat(_10562), asfloat(_10563), asfloat(_10564), asfloat((int(_10630) > int(_10627)) ? 0u : 1065353216u));
                    _10631 = 1u + _10630;
                    _10669 = 68u == _10631;
                    if (_10669)
                    {
                        _11819 = true;
                        break;
                    }
                    else
                    {
                        uint _10629 = _10628 + 1u;
                        if (_10629 < 4096u)
                        {
                            _10628 = _10629;
                            _10630 = _10631;
                            continue;
                        }
                        else
                        {
                            _11819 = false;
                            break;
                        }
                    }
                }
                bool _12041;
                if (_11819)
                {
                    _12041 = true;
                }
                else
                {
                    _12041 = false;
                }
                _12042 = _12041;
            }
            else
            {
                _12042 = true;
            }
            _11817 = _12042;
        }
        else
        {
            _11817 = true;
        }
        if (_11817)
        {
            precise float _10671 = 1.0f - _1218;
            precise float _10673 = asfloat(_10563) - _1218;
            precise float _10675 = asfloat(_10564) - _1218;
            precise float _10677 = asfloat(_10567) - _1218;
            precise float _10679 = asfloat(_10568) - _1218;
            float _10680 = rcp(_10671);
            uint _10682 = WaveReadLaneFirst(asuint(_10680));
            uint _10683 = 56u + _203;
            uint _10693 = (_10682 >> 23u) & 255u;
            bool _10697 = _10693 == 255u;
            bool _10698 = (_10682 & 8388607u) == 0u;
            uint _10703 = _10697 ? 9u : ((_10693 == 0u) ? (_10698 ? 6u : 7u) : 8u);
            precise float _10716 = asfloat(_10562) - _1218;
            precise float _10718 = asfloat(_10566) - _1218;
            float _10721 = asfloat((((516u >> (((!_10698) && _10697) ? uint((_10682 & 4194304u) != 0u) : (((_10682 >> 31u) != 0u) ? (11u - _10703) : _10703))) & 1u) != 0u) ? (_10682 & 2147483647u) : _10682);
            float _10722 = _10721 * _10679;
            bool _10723 = _10721 == 0.0f;
            float _10729 = _10721 * _10716;
            float _10733 = clamp((_10723 || (_10716 == 0.0f)) ? 0.0f : _10729, 0.0f, 1.0f);
            float _10735 = _10721 * _10675;
            float _10739 = clamp((_10723 || (_10675 == 0.0f)) ? 0.0f : _10735, 0.0f, 1.0f);
            float _10741 = _10721 * _10673;
            float _10745 = clamp((_10723 || (_10673 == 0.0f)) ? 0.0f : _10741, 0.0f, 1.0f);
            float _10747 = _10721 * _10677;
            float _10753 = _10721 * _10718;
            float _10759 = asfloat(_10569);
            uint _10939;
            uint _10940;
            uint _10941;
            uint _10942;
            uint _10943;
            uint _10944;
            uint _10945;
            uint _10946;
            uint _10947;
            if ((asfloat(heap_bab(_190).Load(min(((_10683 < _203) ? 56u : _10683), 2147483584u))) < _10759) ? (!(0.0f < asfloat(_10565))) : true)
            {
                _10939 = asuint(_10739);
                _10940 = asuint(_10745);
                _10941 = _10548;
                _10942 = _10549;
                _10943 = _10550;
                _10944 = _10551;
                _10945 = _10554;
                _10946 = _10557;
                _10947 = asuint(_10733);
            }
            else
            {
                uint _10765 = 1772u + _284;
                uint _10774 = 1776u + _284;
                uint _10783 = 1760u + _284;
                uint _10792 = 1764u + _284;
                float4 _10817 = heap_tex2d(min(_44.Load(min((((_100 + 608u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).SampleLevel(_54, float2(mad(asfloat(heap_bab(_273).Load(min(((_10783 < _284) ? 1760u : _10783), 2147483584u))), mad(_10759, _600, _876), asfloat(heap_bab(_273).Load(min(((_10765 < _284) ? 1772u : _10765), 2147483584u)))), mad(asfloat(heap_bab(_273).Load(min(((_10792 < _284) ? 1764u : _10792), 2147483584u))), mad(_10759, _601, _829), asfloat(heap_bab(_273).Load(min(((_10774 < _284) ? 1776u : _10774), 2147483584u))))), 0.0f);
                float _10819 = _10817.x;
                float _10820 = _10817.y;
                float _10821 = _10817.z;
                uint _10824 = min((_122 + 2576u), 2147483584u) >> 2u;
                float2 _10831 = asfloat(uint2(heap_bab(_123).Load((_10824) << 2u), heap_bab(_123).Load((_10824 + 1u) << 2u)));
                uint _10842 = _44.Load(min((((_100 + 192u) >> 5u) << 2u), 2147483584u));
                bool _10844 = (_10842 >> 31u) != 0u;
                uint _10858 = _10844 ? (_10842 << 4u) : _45.Load(min((min(_10842, 2097151u) << 2u), 2147483584u));
                uint _10859 = 8u + _10858;
                float _10866 = asfloat(heap_bab(min((_10844 ? HEAP_VIEW_SLOT : _10842), NULL_SLOT)).Load(min(((_10859 < _10858) ? 8u : _10859), 2147483584u)));
                float _10868 = clamp(mad(_10759, _10831.x, _10831.y), 0.0f, 1.0f);
                uint _10869 = asuint(_10868);
                float _10877 = (((1028443341u | _10869) & 2147483647u) == 0u) ? asfloat(1028443341u & _10869) : max(0.0500000007450580596923828125f, _10868);
                precise float _10878 = _10866 * _10819;
                bool _10879 = _10866 == 0.0f;
                float _10882 = (_10879 || (_10819 == 0.0f)) ? 0.0f : _10878;
                uint _10883 = asuint(_10882);
                precise float _10884 = _10866 * _10820;
                float _10887 = (_10879 || (_10820 == 0.0f)) ? 0.0f : _10884;
                uint _10888 = asuint(_10887);
                precise float _10889 = _10866 * _10821;
                float _10892 = (_10879 || (_10821 == 0.0f)) ? 0.0f : _10889;
                uint _10893 = asuint(_10892);
                float _10894 = _10882 * _10733;
                float _10899 = _10887 * _10745;
                float _10904 = _10892 * _10739;
                float _10915 = (((_10883 | _10888) & 2147483647u) == 0u) ? asfloat(_10883 & _10888) : max(_10882, _10887);
                uint _10917 = asuint(_10915);
                float _10923 = (((_10917 | _10893) & 2147483647u) == 0u) ? asfloat(_10917 & _10893) : max(_10915, _10892);
                float _10937 = _10923 + asfloat(_10551);
                _10939 = 0u;
                _10940 = 0u;
                _10941 = asuint(mad(((_10882 == 0.0f) || (_10733 == 0.0f)) ? 0.0f : _10894, _10877, asfloat(_10548)));
                _10942 = asuint(mad(((_10887 == 0.0f) || (_10745 == 0.0f)) ? 0.0f : _10899, _10877, asfloat(_10549)));
                _10943 = asuint(mad(((_10892 == 0.0f) || (_10739 == 0.0f)) ? 0.0f : _10904, _10877, asfloat(_10550)));
                _10944 = asuint(_10937);
                _10945 = asuint(mad(_10923, _10759, asfloat(_10554)));
                _10946 = _10569;
                _10947 = 0u;
            }
            precise float _10950 = _808 + _808;
            bool _10951 = (0u != _10558) || (0u == _1203);
            float _10956 = asfloat(_10946);
            uint _10958 = _10946 | _413;
            uint _11010;
            uint _11011;
            uint _11012;
            if (_10950 > _412)
            {
                uint _10971 = min((_122 + 2576u), 2147483584u) >> 2u;
                float2 _10978 = asfloat(uint2(heap_bab(_123).Load((_10971) << 2u), heap_bab(_123).Load((_10971 + 1u) << 2u)));
                float _10982 = clamp(mad(_412, _10978.x, _10978.y), 0.0f, 1.0f);
                uint _10983 = asuint(_10982);
                float _10990 = (((1028443341u | _10983) & 2147483647u) == 0u) ? asfloat(1028443341u & _10983) : max(0.0500000007450580596923828125f, _10982);
                float _10991 = asfloat(_10947);
                float _10992 = _10990 * _10991;
                bool _10993 = _10990 == 0.0f;
                float _10998 = asfloat(_10940);
                float _10999 = _10990 * _10998;
                float _11004 = asfloat(_10939);
                float _11005 = _10990 * _11004;
                _11010 = asuint((_10993 || (_11004 == 0.0f)) ? 0.0f : _11005);
                _11011 = asuint((_10993 || (_10998 == 0.0f)) ? 0.0f : _10999);
                _11012 = asuint((_10993 || (_10991 == 0.0f)) ? 0.0f : _10992);
            }
            else
            {
                _11010 = _10939;
                _11011 = _10940;
                _11012 = _10947;
            }
            float _11013 = asfloat(_10944);
            float _11014 = rcp(_11013);
            bool _11015 = 0.0f < _11013;
            float _11016 = asfloat(_10556);
            float _11017 = rcp(_11016);
            bool _11018 = 0.0f < _11016;
            float _11027 = asfloat(_10945);
            float _11028 = _11027 * _11014;
            float _11034 = asfloat(_10555);
            float _11035 = _11034 * _11017;
            bool _11037 = _11017 == 0.0f;
            uint _11041 = _11015 ? asuint(((_11027 == 0.0f) || (_11014 == 0.0f)) ? 0.0f : _11028) : _10945;
            float _11044 = asfloat(_10553);
            float _11045 = _11044 * _11017;
            float _11050 = asfloat(_10552);
            float _11051 = _11050 * _11017;
            precise float _11057 = 0.5f - _528;
            uint _11061 = min((_122 + 2576u), 2147483584u) >> 2u;
            float2 _11068 = asfloat(uint2(heap_bab(_123).Load((_11061) << 2u), heap_bab(_123).Load((_11061 + 1u) << 2u)));
            uint _11074 = min((_706 + 416u), 2147483584u) >> 2u;
            float4 _11084 = asfloat(uint4(heap_bab(_707).Load((_11074) << 2u), heap_bab(_707).Load((_11074 + 1u) << 2u), _793, heap_bab(_707).Load((_11074 + 3u) << 2u)));
            float _11085 = _11084.x;
            float _11086 = _11084.y;
            float _11087 = _11084.w;
            uint _11090 = min((_706 + 432u), 2147483584u) >> 2u;
            float4 _11100 = asfloat(uint4(heap_bab(_707).Load((_11090) << 2u), heap_bab(_707).Load((_11090 + 1u) << 2u), _793, heap_bab(_707).Load((_11090 + 3u) << 2u)));
            uint _11106 = min((_706 + 448u), 2147483584u) >> 2u;
            float4 _11116 = asfloat(uint4(heap_bab(_707).Load((_11106) << 2u), heap_bab(_707).Load((_11106 + 1u) << 2u), _793, heap_bab(_707).Load((_11106 + 3u) << 2u)));
            uint _11123 = min((_706 + 464u), 2147483584u) >> 2u;
            float4 _11133 = asfloat(uint4(heap_bab(_707).Load((_11123) << 2u), heap_bab(_707).Load((_11123 + 1u) << 2u), _793, heap_bab(_707).Load((_11123 + 3u) << 2u)));
            float _11139 = asfloat((_11015 || (0.0f > _11013)) ? _11041 : ((_10956 > _1204) ? asuint(((_10958 & 2147483647u) == 0u) ? asfloat(_10958) : min(_10956, _412)) : _413));
            uint _11151 = _44.Load(min((((_100 + 192u) >> 5u) << 2u), 2147483584u));
            bool _11153 = (_11151 >> 31u) != 0u;
            uint _11167 = _11153 ? (_11151 << 4u) : _45.Load(min((min(_11151, 2097151u) << 2u), 2147483584u));
            uint _11168 = 4u + _11167;
            float _11175 = asfloat(heap_bab(min((_11153 ? HEAP_VIEW_SLOT : _11151), NULL_SLOT)).Load(min(((_11168 < _11167) ? 4u : _11168), 2147483584u)));
            precise float _11176 = 0.5f - _511;
            float _11178 = mad(_11139, _600, _876) + asfloat(_11018 ? asuint(((_11034 == 0.0f) || _11037) ? 0.0f : _11035) : 0u);
            float _11180 = mad(_11139, _601, _829) + asfloat(_11018 ? asuint(((_11044 == 0.0f) || _11037) ? 0.0f : _11045) : 0u);
            float _11181 = rcp(((((1065353216u | _10570) & 2147483647u) == 0u) ? asfloat(1065353216u & _10570) : max(1.0f, asfloat(_10570))));
            float _11183 = mad(_11139, _602, _831) + asfloat(_11018 ? asuint(((_11050 == 0.0f) || _11037) ? 0.0f : _11051) : 0u);
            float _11184 = _725 + _11178;
            float _11185 = _726 + _11180;
            float _11186 = _727 + _11183;
            float _11189 = clamp(mad(asfloat(_1202), _11068.x, _11068.y), 0.0f, 1.0f);
            uint _11190 = asuint(_11189);
            float _11191 = _11013 * _11181;
            float _11196 = _11087 * _11184;
            bool _11198 = _11184 == 0.0f;
            float _11201 = _11085 * _11184;
            float _11205 = _11086 * _11184;
            float _11215 = (((1028443341u | _11190) & 2147483647u) == 0u) ? asfloat(1028443341u & _11190) : max(0.0500000007450580596923828125f, _11189);
            float _11219 = asfloat(_10941);
            float _11220 = _11175 * _11219;
            bool _11221 = _11175 == 0.0f;
            float _11224 = (_11221 || (_11219 == 0.0f)) ? 0.0f : _11220;
            float _11225 = asfloat(_10951 ? asuint(clamp((_10723 || (_10677 == 0.0f)) ? 0.0f : _10747, 0.0f, 1.0f)) : _10947);
            float _11226 = _11215 * _11225;
            bool _11227 = _11215 == 0.0f;
            float _11234 = asfloat(_10951 ? asuint(clamp((_10723 || (_10718 == 0.0f)) ? 0.0f : _10753, 0.0f, 1.0f)) : _10939);
            float _11235 = _11215 * _11234;
            float _11239 = asfloat(_10951 ? asuint(clamp((_10723 || (_10679 == 0.0f)) ? 0.0f : _10722, 0.0f, 1.0f)) : _10940);
            float _11240 = _11215 * _11239;
            float _11244 = _11133.w + mad(_11116.w, _11186, mad(_11100.w, _11185, ((_11087 == 0.0f) || _11198) ? 0.0f : _11196));
            float _11245 = _11133.x + mad(_11116.x, _11186, mad(_11100.x, _11185, ((_11085 == 0.0f) || _11198) ? 0.0f : _11201));
            float _11246 = _11133.y + mad(_11116.y, _11186, mad(_11100.y, _11185, ((_11086 == 0.0f) || _11198) ? 0.0f : _11205));
            float _11247 = asfloat(_10942);
            float _11248 = _11175 * _11247;
            float _11251 = (_11221 || (_11247 == 0.0f)) ? 0.0f : _11248;
            float _11252 = asfloat(_10943);
            float _11253 = _11175 * _11252;
            float _11256 = (_11221 || (_11252 == 0.0f)) ? 0.0f : _11253;
            float _11257 = rcp(_11244);
            float _11258 = asfloat(_10951 ? _10561 : _10941);
            float _11259 = _11175 * _11258;
            float _11263 = asfloat(_10951 ? _10560 : _10942);
            float _11264 = _11175 * _11263;
            float _11268 = asfloat(_10951 ? _10559 : _10943);
            float _11269 = _11175 * _11268;
            heap_rwtex2d(min(_44.Load(min((((_99 + 512u) >> 5u) << 2u), 2147483584u)), NULL_SLOT))[uint2(_393, _392)] = float4(_11224, _11251, _11256, 0.0f);
            float _11288 = 0.7153999805450439453125f * _11251;
            heap_rwtex2d(min(_44.Load(min((((_99 + 448u) >> 5u) << 2u), 2147483584u)), NULL_SLOT))[uint2(_393, _392)] = float4((_11221 || (_11258 == 0.0f)) ? 0.0f : _11259, (_11221 || (_11263 == 0.0f)) ? 0.0f : _11264, (_11221 || (_11268 == 0.0f)) ? 0.0f : _11269, 0.0f);
            float _11306 = asfloat(_11012);
            float _11307 = asfloat(_11011);
            float _11308 = asfloat(_11010);
            heap_rwtex2d(min(_44.Load(min((((_99 + 320u) >> 5u) << 2u), 2147483584u)), NULL_SLOT))[uint2(_393, _392)] = float4(_11306, _11307, _11308, 0.0f);
            float _11324 = _11245 * _11257;
            bool _11326 = _11257 == 0.0f;
            float _11329 = _11246 * _11257;
            heap_rwtex2d(min(_44.Load(min((((_99 + 288u) >> 5u) << 2u), 2147483584u)), NULL_SLOT))[uint2(_393, _392)] = float4((_11227 || (_11225 == 0.0f)) ? 0.0f : _11226, (_11227 || (_11239 == 0.0f)) ? 0.0f : _11240, (_11227 || (_11234 == 0.0f)) ? 0.0f : _11235, 0.0f);
            float _11367 = (((_11012 | _11011) & 2147483647u) == 0u) ? asfloat(_11012 & _11011) : max(_11306, _11307);
            uint _11369 = asuint(_11367);
            heap_rwtex2d(min(_44.Load(min((((_99 + 480u) >> 5u) << 2u), 2147483584u)), NULL_SLOT))[uint2(_393, _392)] = float4(mad(0.5f, ((_11245 == 0.0f) || _11326) ? 0.0f : _11324, _11057), mad(-0.5f, ((_11246 == 0.0f) || _11326) ? 0.0f : _11329, _11176), asfloat(_11041), ((_11013 == 0.0f) || (_11181 == 0.0f)) ? 0.0f : _11191);
            uint _11400 = min(_44.Load(min((((_99 + 576u) >> 5u) << 2u), 2147483584u)), NULL_SLOT);
            heap_rwtex2df(_11400)[uint2(_393, _392)] = float4((((897988541u | _10547) & 2147483647u) == 0u) ? asfloat(897988541u & _10547) : max(9.9999999747524270787835121154785e-07f, asfloat(_10547)), heap_rwtex2df(_11400)[uint2(_393, _392)].xxxx.yzw).x;
            uint _11420 = min(_44.Load(min((((_99 + 416u) >> 5u) << 2u), 2147483584u)), NULL_SLOT);
            float4 _11423 = heap_rwtex2df(_11420)[uint2(_393, _392)].xxxx;
            heap_rwtex2df(_11420)[uint2(_393, _392)] = float4(mad(_11423.x, (((_11369 | _11010) & 2147483647u) == 0u) ? asfloat(_11369 & _11010) : max(_11367, _11308), mad(0.07209999859333038330078125f, _11256, mad(0.2125000059604644775390625f, _11224, (_11251 == 0.0f) ? 0.0f : _11288))), _11423.yzw).x;
            heap_rwtex2d(min(_44.Load(min((((_99 + 544u) >> 5u) << 2u), 2147483584u)), NULL_SLOT))[uint2(_393, _392)] = 0.0f.xxxx;
            return;
        }
    }
}

[numthreads(32, 1, 1)]
void main(SPIRV_Cross_Input stage_input)
{
    gl_WorkGroupID = stage_input.gl_WorkGroupID;
    gl_LocalInvocationIndex = stage_input.gl_LocalInvocationIndex;
    comp_main();
}
