// 34fb51b8a0312e82, compute: a gather-based filter pass
// ([numthreads(8, 4, 1)]; no loops, no groupshared, no barriers or
// atomics; 16 texture gathers, 14 texture loads, 2 level samples and 25
// stores into RWTexture2D outputs). What the values mean is not read
// here; the arithmetic is the translation's, which is the console's.
//
// The code: the translation decompiled in two steps (dxil-spirv, then
// SPIRV-Cross; compute has no helper lanes, so no SPIR-V change was
// needed). Bindings restored as the translation makes them (README
// "Bindings"): user data b0 space0, 8 dwords, of which dword 4 and
// dword 5 are read as view tables' bases (through t252) and no other
// dword is read; t252 and t253 space1; the immediate samplers s0 and
// s1; heap views typed as the translation's handles
// (ByteAddressBuffer, Texture2D<float4>, RWTexture2D<float4>).
//
// One bit-identical change from the translation, marked where it is
// (the tbl_* and ld_* declarations at the top of comp_main):
// duplicate reads are read
// once. The 60 table reads name 38 distinct (base, offset) pairs over
// the two uniform bases; each is read once and every site uses the
// value. Of the remaining ByteAddressBuffer loads, the ones whose
// expanded address is the same at two or more sites (14 sites, 5
// distinct addresses, proven by expanding single-assignment locals to
// the table values and thread coordinates) are likewise read once.
// Same addresses, same clamps, same values, same stores in the same
// order; only where the reads execute changes. The hoisted reads run
// unconditionally at the top, before the bounds early-out; they are
// pure clamped ByteAddressBuffer loads, and an out-of-bounds load
// returns 0 and cannot fault. The program's writes are RWTexture2D
// stores, so this assumes those UAV textures do not alias the SRV/CBV
// buffer addresses read, as the title's bindings say. The win is
// small, as expected for this program: 22 duplicate table reads and 9
// duplicate load reads removed statically, 117 raw loads in the
// translation against 111 here, 60 handle creations against 56.
//
// A second change, visually identical only, not bit-identical: the
// zero-guarded multiplies are plain multiplies. Every guarded site
// in this source (201: 158 guarding both factors of a var*var
// product, 43 guarding the one variable factor of a const*var
// product; each verified against the product's definition) drops
// its (a == 0 || b == 0) ? 0 : a*b guard, and the 54 bool temps
// that fed only those guards go with them. The console multiply
// gives 0 for 0*inf and 0*NaN where IEEE gives NaN, so if any site
// can actually see that, the result is NaN where the translation
// gave 0: black or speckled texels in the filtered/shadowed areas
// this pass writes. One look-alike stays: the saturation
// ((asuint(x) & 2147483647u) == 0u) ? 0.0f : max(x, 0.0f), which is
// not a multiply guard.
//
// A third change, also visually identical only: 15 of the 19
// divisions by a variable (all of them 1.0f / x) are rcp(x), the
// approximate reciprocal, and the precise qualifier on those
// declarations goes with them (precise strips the fast flag rcp
// needs). Four of the 15 divide by the same clamped _676, so one
// _rcp_676 is computed before the first tap and reused. Four
// divisions stay exact: the perspective divide whose quotient
// reaches a branch, the normalization whose quotient reaches a
// count, the one whose products are tested against 0.05, and the
// one whose bits are classified. The error is ~1-2 ulp in shading
// weights and colors; filtered/shadowed areas are where a wrong
// call would show.
//
// A fourth change, shader-wide fast math: precise is removed from
// 122 of the 340 precise float declarations -- every one whose value
// cannot reach an if condition or the four exact divisions' chains
// above (backward slice through assignments and selects; 218 keep
// precise, so branch conditions, the count, the 0.05 tests and the
// bit classification stay exact, and their producers stay anchored).
// What remains is shading arithmetic, now eligible for FMA
// contraction and approximate division: dxc emits 7 of the 16 fdiv
// as fdiv fast (the other rcp sites still feed kept precise
// declarations on branch-bound chains and stay exact). Filtered and
// shadowed areas are where a wrong call would show.
//
// Everything else is the translation's: the gathers,
// the first-lane broadcasts, the clamps. There are no manual
// F32-to-F16 sequences and no waterfall loops in this program, so
// neither of those changes arises.
//
// Not established:
// - The decompile is taken to compute what the translation computes
//   (dxil-spirv and SPIRV-Cross); the results were not compared with
//   the translation's or the console's by running either. The compiled
//   gathers (16), texture loads (14), texture stores (25), level
//   samples (2), typed-buffer loads (2) and first-lane reads (3)
//   match the translation's in number.
// - No pipeline was made of this file offline; the bindings were
//   compared with the translation's (cb0 8 dwords, s0 and s1,
//   t252/t253 space1, [numthreads(8, 4, 1)], no groupshared).
#include "view_heap_layout.hlsli"

static uint _142;

cbuffer UserData : register(b0, space0) { uint4 ud[2]; };

ByteAddressBuffer _20 : register(t252, space1);   // the tables' lists of view slots
ByteAddressBuffer _21 : register(t253, space1);   // per slot, the raw view's shift

ByteAddressBuffer heap_bab(uint i) { ByteAddressBuffer r = ResourceDescriptorHeap[i]; return r; }
Texture2D<float4> heap_tex2d(uint i) { Texture2D<float4> r = ResourceDescriptorHeap[i]; return r; }
RWTexture2D<float4> heap_rwtex2d(uint i) { RWTexture2D<float4> r = ResourceDescriptorHeap[i]; return r; }
SamplerState _30 : register(s0, space0);
SamplerState _31 : register(s1, space0);

static uint3 gl_WorkGroupID;
static uint3 gl_LocalInvocationID;
struct SPIRV_Cross_Input
{
    uint3 gl_WorkGroupID : SV_GroupID;
    uint3 gl_LocalInvocationID : SV_GroupThreadID;
};

void comp_main()
{
    uint4 _51 = ud[1];
    uint _52 = _51.y;
    uint _55 = (gl_WorkGroupID.x << 3u) + gl_LocalInvocationID.x;
    uint _57 = (gl_WorkGroupID.y << 2u) + gl_LocalInvocationID.y;
    float _58 = float(_55);
    float _60 = float(_57);
    uint _115 = _51.x;
    uint tbl_0 = _20.Load(min((((_52 + 896u) >> 5u) << 2u), 2147483584u));
    uint tbl_1 = _20.Load(min((((_115 + 2752u) >> 5u) << 2u), 2147483584u));
    uint tbl_2 = _20.Load(min((((_52 + 704u) >> 5u) << 2u), 2147483584u));
    uint tbl_3 = _20.Load(min((((_52 + 672u) >> 5u) << 2u), 2147483584u));
    uint tbl_4 = _20.Load(min((((_52 + 736u) >> 5u) << 2u), 2147483584u));
    uint tbl_5 = _20.Load(min((((_52 + 640u) >> 5u) << 2u), 2147483584u));
    uint tbl_6 = _20.Load(min(((_52 >> 5u) << 2u), 2147483584u));
    uint tbl_7 = _20.Load(min((((_52 + 512u) >> 5u) << 2u), 2147483584u));
    uint tbl_8 = _20.Load(min((((_52 + 576u) >> 5u) << 2u), 2147483584u));
    uint tbl_9 = _20.Load(min((((_115 + 3936u) >> 5u) << 2u), 2147483584u));
    uint tbl_10 = _20.Load(min((((_115 + 1792u) >> 5u) << 2u), 2147483584u));
    uint tbl_11 = _20.Load(min((((_52 + 64u) >> 5u) << 2u), 2147483584u));
    uint tbl_12 = _20.Load(min((((_52 + 192u) >> 5u) << 2u), 2147483584u));
    uint tbl_13 = _20.Load(min((((_115 + 736u) >> 5u) << 2u), 2147483584u));
    uint tbl_14 = _20.Load(min((((_115 + 1856u) >> 5u) << 2u), 2147483584u));
    uint tbl_15 = _20.Load(min((((_52 + 480u) >> 5u) << 2u), 2147483584u));
    uint tbl_16 = _20.Load(min((((_115 + 2080u) >> 5u) << 2u), 2147483584u));
    uint tbl_17 = _20.Load(min((((_52 + 32u) >> 5u) << 2u), 2147483584u));
    uint tbl_18 = _20.Load(min((((_52 + 448u) >> 5u) << 2u), 2147483584u));
    uint tbl_19 = _20.Load(min((((_52 + 128u) >> 5u) << 2u), 2147483584u));
    uint tbl_20 = _20.Load(min((((_52 + 864u) >> 5u) << 2u), 2147483584u));
    uint tbl_21 = _20.Load(min((((_115 + 1216u) >> 5u) << 2u), 2147483584u));
    uint tbl_22 = _20.Load(min((((_52 + 288u) >> 5u) << 2u), 2147483584u));
    uint tbl_23 = _20.Load(min((((_52 + 224u) >> 5u) << 2u), 2147483584u));
    uint tbl_24 = _20.Load(min((((_52 + 256u) >> 5u) << 2u), 2147483584u));
    uint tbl_25 = _20.Load(min((((_52 + 544u) >> 5u) << 2u), 2147483584u));
    uint tbl_26 = _20.Load(min((((_52 + 352u) >> 5u) << 2u), 2147483584u));
    uint tbl_27 = _20.Load(min((((_115 + 2560u) >> 5u) << 2u), 2147483584u));
    uint tbl_28 = _20.Load(min((((_115 + 3840u) >> 5u) << 2u), 2147483584u));
    uint tbl_29 = _20.Load(min((((_52 + 160u) >> 5u) << 2u), 2147483584u));
    uint tbl_30 = _20.Load(min((((_52 + 800u) >> 5u) << 2u), 2147483584u));
    uint tbl_31 = _20.Load(min((((_52 + 608u) >> 5u) << 2u), 2147483584u));
    uint tbl_32 = _20.Load(min((((_52 + 768u) >> 5u) << 2u), 2147483584u));
    uint tbl_33 = _20.Load(min((((_52 + 96u) >> 5u) << 2u), 2147483584u));
    uint tbl_34 = _20.Load(min((((_52 + 416u) >> 5u) << 2u), 2147483584u));
    uint tbl_35 = _20.Load(min((((_52 + 384u) >> 5u) << 2u), 2147483584u));
    uint tbl_36 = _20.Load(min((((_52 + 320u) >> 5u) << 2u), 2147483584u));
    uint tbl_37 = _20.Load(min((((_52 + 832u) >> 5u) << 2u), 2147483584u));
    uint ld_0 = _21.Load(min((min((tbl_6), 2097151u) << 2u), 2147483584u));
    uint ld_1 = heap_bab((min(((((tbl_0) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_0)), NULL_SLOT))).Load(((min((((((tbl_0) >> 31u) != 0u) ? ((tbl_0) << 4u) : 0u) + 256u), 2147483584u) >> 2u) + 3u) << 2u);
    uint ld_2 = heap_bab((min(((((tbl_0) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_0)), NULL_SLOT))).Load(((min((((((tbl_0) >> 31u) != 0u) ? ((tbl_0) << 4u) : 0u) + 32u), 2147483584u) >> 2u) + 3u) << 2u);
    uint ld_3 = heap_bab(min(((((tbl_6) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_6)), NULL_SLOT)).Load(min((((56u + ((((tbl_6) >> 31u) != 0u) ? ((tbl_6) << 4u) : ld_0)) < ((((tbl_6) >> 31u) != 0u) ? ((tbl_6) << 4u) : ld_0)) ? 56u : (56u + ((((tbl_6) >> 31u) != 0u) ? ((tbl_6) << 4u) : ld_0))), 2147483584u));
    uint ld_4 = heap_bab(min(((((tbl_28) >> 31u) != 0u) ? HEAP_VIEW_SLOT : (tbl_28)), NULL_SLOT)).Load(min((((((tbl_28) >> 31u) != 0u) ? ((tbl_28) << 4u) : 0u) + 672u), 2147483584u));
    uint _74 = tbl_0;
    bool _78 = (_74 >> 31u) != 0u;
    uint _83 = _78 ? (_74 << 4u) : 0u;
    uint _84 = min((_78 ? HEAP_VIEW_SLOT : _74), NULL_SLOT);
    uint _91 = min((_83 + 16u), 2147483584u) >> 2u;
    float4 _104 = asfloat(uint4(heap_bab(_84).Load((_91) << 2u), heap_bab(_84).Load((_91 + 1u) << 2u), heap_bab(_84).Load((_91 + 2u) << 2u), heap_bab(_84).Load((_91 + 3u) << 2u)));
    float _105 = _104.x;
    float _106 = _104.y;
    float _107 = _104.z;
    float _108 = _104.w;
    precise float _109 = _105 + (-1.0f);
    precise float _111 = _106 + (-1.0f);
    if (!((_111 < _60) || (_109 < _58)))
    {
        float4 _131 = heap_tex2d(min(tbl_1, NULL_SLOT)).Load(int3(uint2(_55, _57), 0u));
        float _134 = _131.x;
        bool _136 = 0.0f == _134;
        uint _276;
        uint _277;
        if (_136)
        {
            if ((uint4(_142, _142, _142, ld_2)).w == 0u)
            {
                heap_rwtex2d(min(tbl_2, NULL_SLOT))[uint2(_55, _57)] = 0.0f.xxxx;
                heap_rwtex2d(min(tbl_3, NULL_SLOT))[uint2(_55, _57)] = 0.0f.xxxx;
            }
            else
            {
                heap_rwtex2d(min(tbl_4, NULL_SLOT))[uint2(_55, _57)] = 0.0f.xxxx;
                heap_rwtex2d(min(tbl_5, NULL_SLOT))[uint2(_55, _57)] = 0.0f.xxxx;
            }
            uint _219 = tbl_6;
            bool _221 = (_219 >> 31u) != 0u;
            uint _236 = _221 ? (_219 << 4u) : ld_0;
            uint _237 = 56u + _236;
            heap_rwtex2d(min(tbl_7, NULL_SLOT))[uint2(_55, _57)] = asfloat(ld_3).xxxx;
            heap_rwtex2d(min(tbl_8, NULL_SLOT))[uint2(_55, _57)] = 0.0f.xxxx;
            _276 = 0u;
            _277 = 0u;
        }
        else
        {
            _276 = asuint(_134);
            _277 = asuint(_58);
        }
        if (!_136)
        {
            precise float _281 = 0.5f + asfloat(_277);
            precise float _283 = 0.5f + _60;
            precise float _286 = _107 * _281;
            float _292 = clamp(_286, 0.0f, 1.0f);
            precise float _293 = _108 * _283;
            float _298 = clamp(_293, 0.0f, 1.0f);
            uint _308 = tbl_9;
            bool _310 = (_308 >> 31u) != 0u;
            uint _314 = min((_310 ? HEAP_VIEW_SLOT : _308), NULL_SLOT);
            uint _320 = min(((_310 ? (_308 << 4u) : 0u) + 2512u), 2147483584u) >> 2u;
            float4 _328 = asfloat(uint4(_142, _142, heap_bab(_314).Load((_320 + 2u) << 2u), heap_bab(_314).Load((_320 + 3u) << 2u)));
            uint _357;
            if ((asuint(_328.w) == 0u) || (asuint(_328.z) == 0u))
            {
                _357 = 0u;
            }
            else
            {
                _357 = uint(0u != asuint(heap_tex2d(min(tbl_10, NULL_SLOT)).Load(int3(uint2(_55 >> 4u, _57 >> 4u), 0u)).x));
            }
            bool _358 = 0u == _357;
            uint _4145;
            uint _4146;
            if (_358)
            {
                float _359 = mad(_298, -2.0f, 1.0f);
                float4 _374 = heap_tex2d(min(tbl_11, NULL_SLOT)).Load(int3(uint2(_55, _57), 0u));
                float _376 = _374.x;
                float _377 = _374.y;
                float _378 = _374.z;
                uint _395 = asuint(heap_tex2d(min(tbl_12, NULL_SLOT)).Load(int3(uint2(_55, _57), 0u)).x);
                uint _404 = tbl_13;
                bool _406 = (_404 >> 31u) != 0u;
                uint _409 = min((_406 ? HEAP_VIEW_SLOT : _404), NULL_SLOT);
                uint _420 = _406 ? (_404 << 4u) : _21.Load(min((min(_404, 2097151u) << 2u), 2147483584u));
                float _425 = asfloat(heap_bab(_409).Load(min(_420, 2147483584u)));
                uint _426 = 4u + _420;
                float _433 = asfloat(heap_bab(_409).Load(min(((_426 < _420) ? 4u : _426), 2147483584u)));
                uint _450 = asuint(heap_tex2d(min(tbl_14, NULL_SLOT)).Load(int3(uint2(_55, _57), 0u)).y);
                float4 _464 = heap_tex2d(min(tbl_15, NULL_SLOT)).Load(int3(uint2(_55, _57), 0u));
                float _466 = _464.x;
                float _467 = _464.y;
                float _468 = _464.z;
                uint _476 = tbl_6;
                bool _478 = (_476 >> 31u) != 0u;
                uint _481 = min((_478 ? HEAP_VIEW_SLOT : _476), NULL_SLOT);
                uint _492 = _478 ? (_476 << 4u) : ld_0;
                uint _493 = 8u + _492;
                float _501 = asfloat(heap_bab(_481).Load(min(((_493 < _492) ? 8u : _493), 2147483584u)));
                uint _502 = 12u + _492;
                uint _511 = 16u + _492;
                uint _519 = 20u + _492;
                uint _528 = 24u + _492;
                uint _537 = 28u + _492;
                uint _546 = 32u + _492;
                uint _554 = 36u + _492;
                uint _563 = 40u + _492;
                uint _572 = 44u + _492;
                uint _581 = 48u + _492;
                precise float _590 = asfloat(heap_bab(_481).Load(min(((_502 < _492) ? 12u : _502), 2147483584u))) + 1.0f;
                precise float _594 = _590 - asfloat(_276);
                float _595 = rcp(_594);
                precise float _596 = 255.0f * _376;
                precise float _600 = 255.0f * _377;
                precise float _603 = 255.0f * _378;
                uint _609 = (uint(_600) << 8u) | uint(_596);
                float _621 = _425 * _467;
                float _625 = _621;
                uint _626 = asuint(_625);
                float _627 = _425 * _466;
                float _630 = _627;
                uint _631 = asuint(_630);
                float _634 = float(((_395 >> 4u) & 7u) & 255u);
                float _636 = mad(0.0004884005174972116947174072265625f, float(4095u & _609), -1.0f);
                uint _638 = 7u & _450;
                precise float _639 = 0.14285714924335479736328125f * _634;
                float _642 = _639;
                float _643 = mad(0.0004884005174972116947174072265625f, float((((uint(_603) << 16u) | _609) >> 12u) & 4095u), -1.0f);
                precise float _645 = 1.0f - abs(_636);
                precise float _648 = _645 - abs(_643);
                precise float _649 = (-0.0f) - _648;
                float _657 = clamp(((asuint(_649) & 2147483647u) == 0u) ? _649 : max(_649, _649), 0.0f, 1.0f);
                precise float _658 = (-0.0f) - _657;
                precise float _661 = ((0.0f <= _643) ? _658 : _657) + _643;
                precise float _666 = _661 * _661;
                precise float _667 = ((0.0f <= _636) ? _658 : _657) + _636;
                float _668 = mad(_292, 2.0f, -1.0f);
                precise float _672 = _501 * _595;
                float _676 = _672;
                uint _677 = asuint(_676);
                float _679 = mad(asfloat(heap_bab(_481).Load(min(((_511 < _492) ? 16u : _511), 2147483584u))), _668, mad(asfloat(heap_bab(_481).Load(min(((_519 < _492) ? 20u : _519), 2147483584u))), _359, asfloat(heap_bab(_481).Load(min(((_528 < _492) ? 24u : _528), 2147483584u)))));
                uint _680 = 3u & _450;
                float _682 = float((15u & _395) & 255u);
                float _685 = mad(asfloat(heap_bab(_481).Load(min(((_563 < _492) ? 40u : _563), 2147483584u))), _668, mad(_359, asfloat(heap_bab(_481).Load(min(((_572 < _492) ? 44u : _572), 2147483584u))), asfloat(heap_bab(_481).Load(min(((_581 < _492) ? 48u : _581), 2147483584u)))));
                float _686 = mad(asfloat(heap_bab(_481).Load(min(((_537 < _492) ? 28u : _537), 2147483584u))), _668, mad(asfloat(heap_bab(_481).Load(min(((_546 < _492) ? 32u : _546), 2147483584u))), _359, asfloat(heap_bab(_481).Load(min(((_554 < _492) ? 36u : _554), 2147483584u)))));
                precise float _687 = _679 * _676;
                float _691 = _687;
                float _692 = rsqrt(mad(_648, _648, mad(_667, _667, _666)));
                precise float _693 = _685 * _676;
                float _696 = _693;
                float _697 = _425 * _468;
                float _700 = _697;
                uint _701 = asuint(_700);
                precise float _702 = _686 * _676;
                float _705 = _702;
                bool _706 = 1u == _680;
                precise float _709 = 0.066666670143604278564453125f * _682;
                float _712 = _709;
                uint _713 = asuint(_712);
                precise float _714 = _692 * _648;
                float _718 = _714;
                precise float _719 = _661 * _692;
                float _722 = _719;
                precise float _723 = _667 * _692;
                float _726 = _723;
                bool _727 = 1u != _680;
                bool _730 = (2u != _638) && _727;
                uint _741 = _730 ? (((1u == (_730 ? (1u & (_730 ? (_450 >> 6u) : _680)) : _680)) ? _730 : ((3u == _638) && _730)) ? 3u : 0u) : (_727 ? 2u : 1u);
                uint _742 = 76u + _492;
                uint _751 = 80u + _492;
                uint _762 = min((_83 + 32u), 2147483584u) >> 2u;
                float4 _769 = asfloat(uint4(heap_bab(_84).Load((_762) << 2u), _142, _142, ld_2));
                uint _774 = reversebits(1u);
                float4 _791 = heap_tex2d(min(tbl_16, NULL_SLOT)).SampleLevel(_30, float2(_292, _298), 0.0f);
                float _797 = mad(asfloat(heap_bab(_481).Load(min(((_742 < _492) ? 76u : _742), 2147483584u))), _791.x, _292);
                float _799 = mad(asfloat(heap_bab(_481).Load(min(((_751 < _492) ? 80u : _751), 2147483584u))), _791.y, _298);
                float _801 = mad(_105, _797, -0.5f);
                float _803 = mad(_106, _799, -0.5f);
                precise float _806 = 1.0f + floor(_801);
                precise float _807 = 1.0f + floor(_803);
                precise float _808 = _107 * _806;
                float _811 = _808;
                precise float _813 = _108 * _807;
                float _816 = _813;
                uint _2538;
                uint _2539;
                uint _2540;
                uint _2541;
                uint _2542;
                uint _2543;
                uint _2544;
                uint _2545;
                uint _2546;
                uint _2547;
                uint _2548;
                if (asuint(_769.x) == 0u)
                {
                    _2538 = 0u;
                    _2539 = _701;
                    _2540 = _626;
                    _2541 = _631;
                    _2542 = 0u;
                    _2543 = 0u;
                    _2544 = 0u;
                    _2545 = 0u;
                    _2546 = 1065353216u;
                    _2547 = 1u;
                    _2548 = _774;
                }
                else
                {
                    bool _821 = abs(mad(_797, 2.0f, -1.0f)) < 1.0f;
                    bool _823 = abs(mad(_799, -2.0f, 1.0f)) < 1.0f;
                    uint _4356;
                    uint _4357;
                    uint _4358;
                    uint _4359;
                    uint _4360;
                    uint _4361;
                    uint _4362;
                    uint _4363;
                    uint _4364;
                    uint _4365;
                    uint _4366;
                    if (_823 ? (!_821) : true)
                    {
                        _4356 = 0u;
                        _4357 = _701;
                        _4358 = _626;
                        _4359 = _631;
                        _4360 = 0u;
                        _4361 = 0u;
                        _4362 = 0u;
                        _4363 = 0u;
                        _4364 = 1065353216u;
                        _4365 = 1u;
                        _4366 = _774;
                    }
                    else
                    {
                        precise float _827 = (-0.5f) + _797;
                        float4 _842 = heap_tex2d(min(tbl_17, NULL_SLOT)).GatherRed(_30, float2(_811, _816));
                        float _845 = _842.y;
                        uint _861 = min(tbl_18, NULL_SLOT);
                        float4 _866 = heap_tex2d(_861).GatherRed(_30, float2(_811, _816));
                        float4 _872 = heap_tex2d(_861).GatherGreen(_30, float2(_811, _816));
                        float4 _892 = heap_tex2d(min(tbl_19, NULL_SLOT)).GatherRed(_30, float2(_811, _816));
                        uint _894 = asuint(_892.x);
                        uint _896 = asuint(_892.y);
                        uint _898 = asuint(_892.z);
                        uint _900 = asuint(_892.w);
                        uint _910 = tbl_20;
                        bool _912 = (_910 >> 31u) != 0u;
                        uint _915 = _912 ? (_910 << 4u) : 0u;
                        uint _916 = min((_912 ? HEAP_VIEW_SLOT : _910), NULL_SLOT);
                        uint _922 = min((_915 + 416u), 2147483584u) >> 2u;
                        float4 _932 = asfloat(uint4(heap_bab(_916).Load((_922) << 2u), heap_bab(_916).Load((_922 + 1u) << 2u), _142, heap_bab(_916).Load((_922 + 3u) << 2u)));
                        float _933 = _932.x;
                        float _934 = _932.y;
                        float _935 = _932.w;
                        uint _939 = min((_915 + 432u), 2147483584u) >> 2u;
                        float4 _949 = asfloat(uint4(heap_bab(_916).Load((_939) << 2u), heap_bab(_916).Load((_939 + 1u) << 2u), _142, heap_bab(_916).Load((_939 + 3u) << 2u)));
                        uint _955 = min((_915 + 448u), 2147483584u) >> 2u;
                        float4 _965 = asfloat(uint4(heap_bab(_916).Load((_955) << 2u), heap_bab(_916).Load((_955 + 1u) << 2u), _142, heap_bab(_916).Load((_955 + 3u) << 2u)));
                        uint _972 = min((_915 + 464u), 2147483584u) >> 2u;
                        float4 _982 = asfloat(uint4(heap_bab(_916).Load((_972) << 2u), heap_bab(_916).Load((_972 + 1u) << 2u), _142, heap_bab(_916).Load((_972 + 3u) << 2u)));
                        precise float _986 = _935 * _691;
                        precise float _991 = _934 * _691;
                        precise float _995 = _933 * _691;
                        precise float _1005 = _982.w + mad(_965.w, _696, mad(_949.w, _705, _986));
                        precise float _1006 = _982.y + mad(_965.y, _696, mad(_949.y, _705, _991));
                        precise float _1007 = _982.x + mad(_965.x, _696, mad(_949.x, _705, _995));
                        precise float _1008 = 1.0f / _1005;
                        precise float _1009 = _1006 * _1008;
                        precise float _1014 = _1007 * _1008;
                        float _1019 = mad(-0.5f, _1014, _827);
                        precise float _1020 = _799 - mad(_1009, -0.5f, 0.5f);
                        precise float _1021 = _1019 * _1019;
                        float _1022 = frac(_803);
                        float _1024 = (_1022 >= 1.0f) ? 0.999999940395355224609375f : _1022;
                        float _1027 = sqrt(mad(_1020, _1020, _1021));
                        uint _1028 = 2147483647u & asuint(_842.w);
                        uint _1029 = 2147483647u & asuint(_842.z);
                        uint _1030 = 2147483647u & asuint(_842.x);
                        float _1031 = frac(_801);
                        float _1033 = (_1031 >= 1.0f) ? 0.999999940395355224609375f : _1031;
                        precise float _1035 = 999.99993896484375f * _1027;
                        float _1039 = clamp(_1035, 0.0f, 1.0f);
                        float _1040 = asfloat(_1028);
                        float _1041 = asfloat(_1029);
                        float _1042 = asfloat(_1030);
                        float _1049 = (((_1028 | _1029) & 2147483647u) == 0u) ? asfloat(_1028 & _1029) : max(_1040, _1041);
                        uint _1051 = asuint(_1049);
                        float _1057 = (((_1051 | _1030) & 2147483647u) == 0u) ? asfloat(_1051 & _1030) : max(_1049, _1042);
                        uint _1058 = asuint(_1057);
                        float _1059 = abs(_845);
                        uint _1061 = asuint(_1059);
                        bool _1068 = 0.5f < _1039;
                        uint _1081;
                        if (_1068)
                        {
                            _1081 = (uint3(_142, _142, heap_bab(_84).Load(((min((_83 + 256u), 2147483584u) >> 2u) + 2u) << 2u))).z;
                        }
                        else
                        {
                            _1081 = 0u;
                        }
                        uint _1093;
                        if (_1068)
                        {
                            _1093 = _1081;
                        }
                        else
                        {
                            _1093 = (uint4(_142, _142, _142, heap_bab(_84).Load(((min((_83 + 112u), 2147483584u) >> 2u) + 3u) << 2u))).w;
                        }
                        uint _1096 = min((_83 + 128u), 2147483584u) >> 2u;
                        float4 _1107 = asfloat(uint4(_142, heap_bab(_84).Load((_1096 + 1u) << 2u), heap_bab(_84).Load((_1096 + 2u) << 2u), heap_bab(_84).Load((_1096 + 3u) << 2u)));
                        float _1112 = _1107.w;
                        uint _1113 = uint(int(_801));
                        uint _1114 = uint(int(_803));
                        uint _1115 = uint(int(_109));
                        precise float _1116 = 250.0f * _1027;
                        float _1119 = clamp(_1116, 0.0f, 1.0f);
                        uint _1120 = uint(int(_111));
                        bool _1122 = int(_1115) <= int(_1113);
                        bool _1123 = int(_1120) <= int(_1114);
                        precise float _1124 = 1.0f - _1033;
                        precise float _1126 = 1.0f - _1024;
                        precise float _1128 = _1124 * _1024;
                        float _1132 = _1128;
                        precise float _1133 = _1126 * _1033;
                        float _1137 = _1133;
                        precise float _1138 = _1112 * _1119;
                        float _1142 = _1138;
                        precise float _1143 = _1024 * _1033;
                        float _1145 = _1143;
                        float _rcp_676 = rcp(((((925353388u | _677) & 2147483647u) == 0u) ? asfloat(925353388u & _677) : max(9.9999997473787516355514526367188e-06f, _676)));
                        uint _1328;
                        uint _1329;
                        uint _1330;
                        uint _1331;
                        uint _1332;
                        if ((0.0f == _1040) || ((int(0u) > int(_1113 | _1114)) || (_1123 || _1122)))
                        {
                            _1328 = 0u;
                            _1329 = 0u;
                            _1330 = 0u;
                            _1331 = 0u;
                            _1332 = 0u;
                        }
                        else
                        {
                            precise float _1167 = _1040 - _676;
                            float _1169 = _rcp_676;
                            precise float _1170 = asfloat(uint4(_142, _142, _142, ld_1)).w + _1167;
                            float _1171 = abs(_1167);
                            precise float _1172 = _1171 * _1169;
                            float _1176 = _1172;
                            float _1179 = abs(_1170);
                            precise float _1180 = _1179 * _1169;
                            float _1183 = _1180;
                            uint _1190 = asuint(_1176) | asuint(_1183);
                            float _1194 = ((_1190 & 2147483647u) == 0u) ? asfloat(_1190) : min(_1176, _1183);
                            float _1196 = float(((_900 >> 4u) & 3u) & 255u);
                            precise float _1197 = _1126 * _1124;
                            float _1199 = _1197;
                            float _1200 = asfloat(_1093);
                            precise float _1201 = _1194 * _1200;
                            precise float _1208 = 0.3333333432674407958984375f * _1196;
                            bool _1213 = _823 && _821;
                            uint _1215 = (((_900 >> 6u) == _741) && _1213) ? asuint(clamp(_1201, 0.0f, 1.0f)) : 1065353216u;
                            uint _1297;
                            uint _1298;
                            if (_1112 <= 0.0f)
                            {
                                _1297 = 0u;
                                _1298 = _1215;
                            }
                            else
                            {
                                float _1216 = mad(_866.w, 2.0f, -1.0f);
                                float _1217 = mad(_872.w, 2.0f, -1.0f);
                                precise float _1219 = 1.0f - abs(_1216);
                                precise float _1222 = _1219 - abs(_1217);
                                precise float _1223 = (-0.0f) - _1222;
                                float _1229 = clamp(((asuint(_1223) & 2147483647u) == 0u) ? _1223 : max(_1223, _1223), 0.0f, 1.0f);
                                precise float _1231 = (-0.0f) - _1229;
                                precise float _1234 = (((0.0f <= _1217) && _1213) ? _1231 : _1229) + _1217;
                                precise float _1237 = (((0.0f <= _1216) && _1213) ? _1231 : _1229) + _1216;
                                precise float _1238 = _1234 * _1234;
                                float _1241 = rsqrt(mad(_1222, _1222, mad(_1237, _1237, _1238)));
                                precise float _1242 = _1234 * _1241;
                                float _1246 = _1242;
                                precise float _1247 = _1237 * _1241;
                                precise float _1251 = _1246 * _722;
                                precise float _1256 = _1241 * _1222;
                                float _1259 = _1256;
                                float _1263 = mad(_1259, _718, mad(_1247, _726, _1251));
                                bool _1264 = 2u > (4294967295u + _741);
                                precise float _1265 = 0.00999999977648258209228515625f - _1142;
                                precise float _1268 = (_1264 ? _1265 : _1259) + _1263;
                                float _1269 = _1264 ? _1268 : _1259;
                                precise float _1270 = 100.0f * _1269;
                                float _1274 = _1264 ? (_1270) : _1259;
                                uint _1286 = ((0.75f > _1263) && _1213) ? 1065353216u : 0u;
                                _1297 = asuint(_1264 ? clamp(((asuint(_1274) & 2147483647u) == 0u) ? 0.0f : max(_1274, 0.0f), 0.0f, 1.0f) : 1.0f);
                                _1298 = asuint((((_1215 | _1286) & 2147483647u) == 0u) ? asfloat(_1215 & _1286) : max(asfloat(_1215), asfloat(_1286)));
                            }
                            precise float _1299 = 64.0f * _1194;
                            float _1302 = clamp(_1299, 0.0f, 1.0f);
                            precise float _1304 = 1.0f - asfloat(_1298);
                            precise float _1305 = (-0.5f) * _1302;
                            precise float _1308 = _1199 * _1304;
                            float _1312 = _1308;
                            float _1315 = float((15u & _900) & 255u);
                            float _1316 = mad(_1305, _1039, 1.0f);
                            precise float _1317 = _1312 * _1315;
                            precise float _1323 = _1316 * _1312;
                            _1328 = asuint(_1312);
                            _1329 = asuint(_1208);
                            _1330 = _1297;
                            _1331 = asuint(_1317);
                            _1332 = asuint(_1323);
                        }
                        uint _1333 = 1u + _1113;
                        bool _1336 = int(_1115) <= int(_1333);
                        uint _1511;
                        uint _1512;
                        uint _1513;
                        uint _1514;
                        uint _1515;
                        uint _1516;
                        if ((int(0u) > int(_1333 | _1114)) || (_1336 || ((0.0f == _1041) || _1123)))
                        {
                            _1511 = 0u;
                            _1512 = 0u;
                            _1513 = _1328;
                            _1514 = _1330;
                            _1515 = _1331;
                            _1516 = _1332;
                        }
                        else
                        {
                            precise float _1357 = _1041 - _676;
                            float _1359 = _rcp_676;
                            precise float _1361 = asfloat(uint4(_142, _142, _142, ld_1)).w + _1357;
                            float _1362 = abs(_1357);
                            precise float _1363 = _1362 * _1359;
                            float _1367 = _1363;
                            float _1370 = abs(_1361);
                            precise float _1371 = _1370 * _1359;
                            float _1374 = _1371;
                            uint _1379 = asuint(_1367) | asuint(_1374);
                            float _1383 = ((_1379 & 2147483647u) == 0u) ? asfloat(_1379) : min(_1367, _1374);
                            float _1385 = float(((_898 >> 4u) & 3u) & 255u);
                            float _1387 = asfloat(_1093);
                            precise float _1388 = _1383 * _1387;
                            precise float _1395 = 0.3333333432674407958984375f * _1385;
                            bool _1399 = _823 && _821;
                            uint _1401 = (((_898 >> 6u) == _741) && _1399) ? asuint(clamp(_1388, 0.0f, 1.0f)) : 1065353216u;
                            uint _1483;
                            uint _1484;
                            if (_1112 <= 0.0f)
                            {
                                _1483 = _1401;
                                _1484 = _1330;
                            }
                            else
                            {
                                float _1402 = mad(_866.z, 2.0f, -1.0f);
                                float _1403 = mad(_872.z, 2.0f, -1.0f);
                                precise float _1405 = 1.0f - abs(_1402);
                                precise float _1408 = _1405 - abs(_1403);
                                precise float _1409 = (-0.0f) - _1408;
                                float _1415 = clamp(((asuint(_1409) & 2147483647u) == 0u) ? _1409 : max(_1409, _1409), 0.0f, 1.0f);
                                precise float _1417 = (-0.0f) - _1415;
                                precise float _1420 = (((0.0f <= _1403) && _1399) ? _1417 : _1415) + _1403;
                                precise float _1423 = (((0.0f <= _1402) && _1399) ? _1417 : _1415) + _1402;
                                precise float _1424 = _1420 * _1420;
                                float _1427 = rsqrt(mad(_1408, _1408, mad(_1423, _1423, _1424)));
                                precise float _1428 = _1420 * _1427;
                                float _1432 = _1428;
                                precise float _1433 = _1423 * _1427;
                                precise float _1437 = _1432 * _722;
                                precise float _1442 = _1427 * _1408;
                                float _1448 = mad(_1442, _718, mad(_1433, _726, _1437));
                                bool _1449 = 2u > (4294967295u + _741);
                                precise float _1450 = 0.00999999977648258209228515625f - _1142;
                                precise float _1452 = (_1449 ? _1450 : 1.0f) + _1448;
                                float _1453 = _1449 ? _1452 : 1.0f;
                                precise float _1454 = 100.0f * _1453;
                                float _1458 = _1449 ? clamp(_1454, 0.0f, 1.0f) : 1.0f;
                                uint _1459 = asuint(_1458);
                                uint _1472 = ((0.75f > _1448) && _1399) ? 1065353216u : 0u;
                                _1483 = asuint((((_1401 | _1472) & 2147483647u) == 0u) ? asfloat(_1401 & _1472) : max(asfloat(_1401), asfloat(_1472)));
                                _1484 = asuint(_1449 ? ((((_1330 | _1459) & 2147483647u) == 0u) ? asfloat(_1330 & _1459) : max(asfloat(_1330), _1458)) : 1.0f);
                            }
                            precise float _1485 = 64.0f * _1383;
                            float _1487 = clamp(_1485, 0.0f, 1.0f);
                            precise float _1489 = 1.0f - asfloat(_1483);
                            precise float _1492 = (-0.5f) * _1487;
                            precise float _1495 = _1137 * _1489;
                            float _1499 = _1495;
                            _1511 = asuint(_1499);
                            _1512 = asuint(_1395);
                            _1513 = asuint(mad(_1137, _1489, asfloat(_1328)));
                            _1514 = _1484;
                            _1515 = asuint(mad(_1499, float((15u & _898) & 255u), asfloat(_1331)));
                            _1516 = asuint(mad(mad(_1492, _1039, 1.0f), _1499, asfloat(_1332)));
                        }
                        uint _1517 = 1u + _1114;
                        bool _1520 = int(_1120) <= int(_1517);
                        uint _1696;
                        uint _1697;
                        uint _1698;
                        uint _1699;
                        uint _1700;
                        uint _1701;
                        uint _1702;
                        if ((int(0u) > int(_1517 | _1113)) || (_1520 || ((0.0f == _1042) || _1122)))
                        {
                            _1696 = 0u;
                            _1697 = 0u;
                            _1698 = _1513;
                            _1699 = _894;
                            _1700 = _1514;
                            _1701 = _1515;
                            _1702 = _1516;
                        }
                        else
                        {
                            precise float _1541 = _1042 - _676;
                            float _1542 = _rcp_676;
                            precise float _1543 = asfloat(uint4(_142, _142, _142, ld_1)).w + _1541;
                            float _1544 = abs(_1541);
                            precise float _1545 = _1544 * _1542;
                            float _1549 = _1545;
                            float _1552 = abs(_1543);
                            precise float _1553 = _1552 * _1542;
                            float _1556 = _1553;
                            uint _1561 = asuint(_1549) | asuint(_1556);
                            float _1565 = ((_1561 & 2147483647u) == 0u) ? asfloat(_1561) : min(_1549, _1556);
                            float _1567 = float(((_894 >> 4u) & 3u) & 255u);
                            float _1570 = asfloat(_1093);
                            precise float _1571 = _1565 * _1570;
                            precise float _1578 = 0.3333333432674407958984375f * _1567;
                            bool _1583 = _823 && _821;
                            uint _1585 = (((_894 >> 6u) == _741) && _1583) ? asuint(clamp(_1571, 0.0f, 1.0f)) : 1065353216u;
                            uint _1667;
                            uint _1668;
                            if (_1112 <= 0.0f)
                            {
                                _1667 = _1585;
                                _1668 = _1514;
                            }
                            else
                            {
                                float _1586 = mad(_866.x, 2.0f, -1.0f);
                                float _1587 = mad(_872.x, 2.0f, -1.0f);
                                precise float _1589 = 1.0f - abs(_1586);
                                precise float _1592 = _1589 - abs(_1587);
                                precise float _1593 = (-0.0f) - _1592;
                                float _1599 = clamp(((asuint(_1593) & 2147483647u) == 0u) ? _1593 : max(_1593, _1593), 0.0f, 1.0f);
                                precise float _1601 = (-0.0f) - _1599;
                                precise float _1604 = (((0.0f <= _1587) && _1583) ? _1601 : _1599) + _1587;
                                precise float _1607 = (((0.0f <= _1586) && _1583) ? _1601 : _1599) + _1586;
                                precise float _1608 = _1604 * _1604;
                                float _1611 = rsqrt(mad(_1592, _1592, mad(_1607, _1607, _1608)));
                                precise float _1612 = _1604 * _1611;
                                float _1616 = _1612;
                                precise float _1617 = _1607 * _1611;
                                precise float _1621 = _1616 * _722;
                                precise float _1626 = _1611 * _1592;
                                float _1632 = mad(_1626, _718, mad(_1617, _726, _1621));
                                bool _1633 = 2u > (4294967295u + _741);
                                precise float _1634 = 0.00999999977648258209228515625f - _1142;
                                precise float _1636 = (_1633 ? _1634 : 1.0f) + _1632;
                                float _1637 = _1633 ? _1636 : 1.0f;
                                precise float _1638 = 100.0f * _1637;
                                float _1642 = _1633 ? clamp(_1638, 0.0f, 1.0f) : 1.0f;
                                uint _1643 = asuint(_1642);
                                uint _1656 = ((0.75f > _1632) && _1583) ? 1065353216u : 0u;
                                _1667 = asuint((((_1585 | _1656) & 2147483647u) == 0u) ? asfloat(_1585 & _1656) : max(asfloat(_1585), asfloat(_1656)));
                                _1668 = asuint(_1633 ? ((((_1514 | _1643) & 2147483647u) == 0u) ? asfloat(_1514 & _1643) : max(asfloat(_1514), _1642)) : 1.0f);
                            }
                            precise float _1669 = 64.0f * _1565;
                            float _1671 = clamp(_1669, 0.0f, 1.0f);
                            precise float _1673 = 1.0f - asfloat(_1667);
                            float _1675 = float((15u & _894) & 255u);
                            precise float _1677 = (-0.5f) * _1671;
                            precise float _1680 = _1132 * _1673;
                            float _1684 = _1680;
                            _1696 = asuint(_1684);
                            _1697 = asuint(_1578);
                            _1698 = asuint(mad(_1132, _1673, asfloat(_1513)));
                            _1699 = asuint(_1675);
                            _1700 = _1668;
                            _1701 = asuint(mad(_1684, _1675, asfloat(_1515)));
                            _1702 = asuint(mad(mad(_1677, _1039, 1.0f), _1684, asfloat(_1516)));
                        }
                        float _1704 = asfloat(2147483647u & asuint(_845));
                        uint _1881;
                        uint _1882;
                        uint _1883;
                        uint _1884;
                        uint _1885;
                        uint _1886;
                        uint _1887;
                        if ((int(0u) > int(_1333 | _1517)) || ((0.0f == _1704) || (_1520 || _1336)))
                        {
                            _1881 = 0u;
                            _1882 = 0u;
                            _1883 = _1698;
                            _1884 = _1699;
                            _1885 = _1700;
                            _1886 = _1701;
                            _1887 = _1702;
                        }
                        else
                        {
                            precise float _1726 = _1704 - _676;
                            float _1728 = _rcp_676;
                            precise float _1730 = asfloat(uint4(_142, _142, _142, ld_1)).w + _1726;
                            float _1731 = abs(_1726);
                            precise float _1732 = _1731 * _1728;
                            float _1736 = _1732;
                            float _1739 = abs(_1730);
                            precise float _1740 = _1739 * _1728;
                            float _1743 = _1740;
                            uint _1748 = asuint(_1736) | asuint(_1743);
                            float _1752 = ((_1748 & 2147483647u) == 0u) ? asfloat(_1748) : min(_1736, _1743);
                            float _1754 = float(((_896 >> 4u) & 3u) & 255u);
                            float _1756 = asfloat(_1093);
                            precise float _1757 = _1752 * _1756;
                            uint _1763 = asuint(clamp(_1757, 0.0f, 1.0f));
                            precise float _1764 = 0.3333333432674407958984375f * _1754;
                            bool _1768 = _823 && _821;
                            uint _1770 = (((_896 >> 6u) == _741) && _1768) ? _1763 : 1065353216u;
                            uint _1852;
                            uint _1853;
                            uint _1854;
                            if (_1112 <= 0.0f)
                            {
                                _1852 = _1770;
                                _1853 = _1763;
                                _1854 = _1700;
                            }
                            else
                            {
                                float _1771 = mad(_866.y, 2.0f, -1.0f);
                                float _1772 = mad(_872.y, 2.0f, -1.0f);
                                precise float _1774 = 1.0f - abs(_1771);
                                precise float _1777 = _1774 - abs(_1772);
                                precise float _1778 = (-0.0f) - _1777;
                                float _1784 = clamp(((asuint(_1778) & 2147483647u) == 0u) ? _1778 : max(_1778, _1778), 0.0f, 1.0f);
                                precise float _1786 = (-0.0f) - _1784;
                                precise float _1789 = (((0.0f <= _1772) && _1768) ? _1786 : _1784) + _1772;
                                precise float _1792 = _1789 * _1789;
                                precise float _1793 = (((0.0f <= _1771) && _1768) ? _1786 : _1784) + _1771;
                                float _1796 = rsqrt(mad(_1777, _1777, mad(_1793, _1793, _1792)));
                                precise float _1797 = _1789 * _1796;
                                float _1801 = _1797;
                                precise float _1802 = _1793 * _1796;
                                precise float _1806 = _1796 * _1777;
                                uint _1810 = 4294967295u + _741;
                                precise float _1811 = _1801 * _722;
                                float _1817 = mad(_1806, _718, mad(_1802, _726, _1811));
                                bool _1818 = 2u > _1810;
                                precise float _1819 = 0.00999999977648258209228515625f - _1142;
                                precise float _1821 = (_1818 ? _1819 : 1.0f) + _1817;
                                float _1822 = _1818 ? _1821 : 1.0f;
                                precise float _1823 = 100.0f * _1822;
                                float _1827 = _1818 ? clamp(_1823, 0.0f, 1.0f) : 1.0f;
                                uint _1828 = asuint(_1827);
                                uint _1841 = ((0.75f > _1817) && _1768) ? 1065353216u : 0u;
                                _1852 = asuint((((_1770 | _1841) & 2147483647u) == 0u) ? asfloat(_1770 & _1841) : max(asfloat(_1770), asfloat(_1841)));
                                _1853 = _1810;
                                _1854 = asuint(_1818 ? ((((_1700 | _1828) & 2147483647u) == 0u) ? asfloat(_1700 & _1828) : max(asfloat(_1700), _1827)) : 1.0f);
                            }
                            precise float _1855 = 64.0f * _1752;
                            float _1857 = clamp(_1855, 0.0f, 1.0f);
                            precise float _1859 = 1.0f - asfloat(_1852);
                            precise float _1862 = (-0.5f) * _1857;
                            precise float _1865 = _1145 * _1859;
                            float _1869 = _1865;
                            _1881 = asuint(_1869);
                            _1882 = asuint(_1764);
                            _1883 = asuint(mad(_1145, _1859, asfloat(_1698)));
                            _1884 = _1853;
                            _1885 = _1854;
                            _1886 = asuint(mad(_1869, float((15u & _896) & 255u), asfloat(_1701)));
                            _1887 = asuint(mad(mad(_1862, _1039, 1.0f), _1869, asfloat(_1702)));
                        }
                        float _1888 = asfloat(_1883);
                        bool _1889 = 0.0f < _1888;
                        precise float _1890 = 1.0f / _1888;
                        float _1892 = _1889 ? _1890 : asfloat(_1884);
                        float _1896 = _1889 ? mad(asfloat(_1886), _1892, 0.5f) : 1.4012984643248170709237295832899e-45f;
                        uint _1898 = asuint(_1896);
                        float _1899 = asfloat(_1887);
                        precise float _1900 = _1899 * _1892;
                        float _1905 = _1889 ? (_1900) : 1.0f;
                        float _1906 = asfloat(_1328);
                        precise float _1907 = _1906 * _1892;
                        float _1911 = _1889 ? (_1907) : _1906;
                        float _1913 = asfloat(_1511);
                        precise float _1914 = _1913 * _1892;
                        float _1918 = _1889 ? (_1914) : _1913;
                        float _1920 = asfloat(_1696);
                        precise float _1921 = _1920 * _1892;
                        float _1925 = _1889 ? (_1921) : _1920;
                        float _1929 = asfloat(_1881);
                        precise float _1930 = _1929 * _1892;
                        float _1934 = _1889 ? (_1930) : _1929;
                        float _1936 = asfloat(_1885);
                        precise float _1937 = _1905 * _1936;
                        float _1942 = _1889 ? (_1937) : 1.0f;
                        uint _1945 = _1889 ? (1u + (_1889 ? uint(int(_1896)) : _1898)) : _1898;
                        precise float _1959 = 1.0f / ((((981668463u | _677) & 2147483647u) == 0u) ? asfloat(981668463u & _677) : max(0.001000000047497451305389404296875f, _676));
                        uint _1969 = tbl_21;
                        bool _1971 = (_1969 >> 31u) != 0u;
                        float _1990 = asfloat(heap_bab(min((_1971 ? HEAP_VIEW_SLOT : _1969), NULL_SLOT)).Load(min((_1971 ? (_1969 << 4u) : _21.Load(min((min(_1969, 2097151u) << 2u), 2147483584u))), 2147483584u)));
                        uint _2001 = min(tbl_22, NULL_SLOT);
                        float4 _2007 = heap_tex2d(_2001).GatherRed(_31, float2(_811, _816));
                        float4 _2017 = heap_tex2d(_2001).GatherGreen(_31, float2(_811, _816));
                        float4 _2027 = heap_tex2d(_2001).GatherBlue(_31, float2(_811, _816));
                        uint _2046 = min(tbl_23, NULL_SLOT);
                        float4 _2051 = heap_tex2d(_2046).GatherGreen(_31, float2(_292, _298));
                        uint _2058 = min((_83 + 512u), 2147483584u) >> 2u;
                        float3 _2068 = asfloat(uint3(heap_bab(_84).Load((_2058) << 2u), heap_bab(_84).Load((_2058 + 1u) << 2u), heap_bab(_84).Load((_2058 + 2u) << 2u)));
                        float _2074 = frac(mad(_2068.x, _292, -0.5f));
                        float _2076 = (_2074 >= 1.0f) ? 0.999999940395355224609375f : _2074;
                        float _2077 = frac(mad(_2068.y, _298, -0.5f));
                        float _2079 = (_2077 >= 1.0f) ? 0.999999940395355224609375f : _2077;
                        precise float _2080 = 1.0f - _2076;
                        precise float _2081 = 1.0f - _2079;
                        bool _2082 = _823 && _821;
                        bool _2083 = (0.0f < _1918) && _2082;
                        bool _2086 = (0.0f < _1911) && _2082;
                        precise float _2088 = _2051.x - _676;
                        precise float _2089 = _2051.y - _676;
                        float _2090 = asfloat(_2083 ? asuint(_2007.z) : 0u);
                        float _2091 = _2090 * _1918;
                        float _2096 = asfloat(_2083 ? asuint(_2017.z) : 0u);
                        float _2097 = _2096 * _1918;
                        float _2102 = abs(_2088);
                        precise float _2103 = _2102 * _1959;
                        precise float _2109 = _2051.z - _676;
                        float _2110 = abs(_2089);
                        precise float _2111 = _2110 * _1959;
                        precise float _2115 = _2051.w - _676;
                        float _2120 = abs(_2109);
                        precise float _2121 = _2120 * _1959;
                        float _2126 = abs(_2115);
                        precise float _2127 = _2126 * _1959;
                        float _2136 = asfloat(_2083 ? asuint(_2027.z) : 0u);
                        float _2137 = _2136 * _1918;
                        bool _2141 = (0.0f < _1934) && _2082;
                        float _2151 = asfloat(((0.0500000007450580596923828125f > (_2103)) && _2082) ? 1065353216u : 0u);
                        precise float _2152 = _2079 * _2151;
                        float _2156 = _2152;
                        float _2157 = asfloat(((0.0500000007450580596923828125f > (_2111)) && _2082) ? 1065353216u : 0u);
                        precise float _2158 = _2076 * _2157;
                        float _2162 = _2158;
                        bool _2168 = (0.0f < _1925) && _2082;
                        float _2171 = asfloat(((0.0500000007450580596923828125f > (_2121)) && _2082) ? 1065353216u : 0u);
                        precise float _2172 = _2076 * _2171;
                        float _2175 = _2172;
                        precise float _2178 = _2162 * _2079;
                        float _2181 = _2178;
                        float _2183 = mad(asfloat(_2168 ? asuint(_2017.x) : 0u), _1925, mad(asfloat(_2141 ? asuint(_2017.y) : 0u), _1934, mad(asfloat(_2086 ? asuint(_2017.w) : 0u), _1911, _2097)));
                        precise float _2184 = _2156 * _2080;
                        float _2188 = _2184;
                        float _2190 = asfloat(((0.0500000007450580596923828125f > (_2127)) && _2082) ? 1065353216u : 0u);
                        precise float _2191 = _2080 * _2190;
                        float _2194 = _2191;
                        precise float _2198 = _2175 * _2081;
                        float _2202 = _2198;
                        precise float _2204 = _2194 * _2081;
                        float _2207 = _2204;
                        float _2210 = mad(asfloat(_2168 ? asuint(_2007.x) : 0u), _1925, mad(asfloat(_2141 ? asuint(_2007.y) : 0u), _1934, mad(asfloat(_2086 ? asuint(_2007.w) : 0u), _1911, _2091)));
                        float _2212 = mad(asfloat(_2168 ? asuint(_2027.x) : 0u), _1925, mad(asfloat(_2141 ? asuint(_2027.y) : 0u), _1934, mad(asfloat(_2086 ? asuint(_2027.w) : 0u), _1911, _2137)));
                        float _2215 = _1990 * _2210;
                        float _2219 = _2215;
                        float _2221 = _1990 * _2183;
                        float _2224 = _2221;
                        float _2226 = _1990 * _2212;
                        float _2229 = _2226;
                        uint _2261;
                        if ((0.0f < _2207) ? false : ((0.0f < _2202) ? false : ((0.0f < _2181) ? false : (!(0.0f < _2188)))))
                        {
                            _2261 = 1065353216u;
                        }
                        else
                        {
                            float4 _2238 = heap_tex2d(_2046).GatherRed(_31, float2(_292, _298));
                            float _2240 = _2238.y;
                            precise float _2243 = _2188 + _2181;
                            precise float _2244 = _2202 + _2207;
                            precise float _2245 = _2243 + _2244;
                            float _2246 = rcp(_2245);
                            precise float _2247 = _2240 * _2181;
                            float _2254 = mad(_2238.z, _2202, mad(_2238.w, _2207, mad(_2238.x, _2188, _2247)));
                            precise float _2255 = _2254 * _2246;
                            _2261 = asuint(_2255);
                        }
                        uint _2265 = min((_83 + 176u), 2147483584u) >> 2u;
                        float4 _2273 = asfloat(uint4(_142, _142, heap_bab(_84).Load((_2265 + 2u) << 2u), heap_bab(_84).Load((_2265 + 3u) << 2u)));
                        float _2275 = _2273.w;
                        float _2276 = asfloat(_1512);
                        precise float _2277 = _2276 * _1918;
                        bool _2294 = 0.5f > asfloat(_1889 ? 0u : 1065353216u);
                        float _2295 = asfloat(_2261);
                        float _2300 = clamp(((_2261 & 2147483647u) == 0u) ? _2295 : max(_2295, _2295), 0.0f, 1.0f);
                        precise float _2304 = (-1.0f) + _642;
                        precise float _2305 = _2300 * _2300;
                        float _2308 = mad(_2068.z, _2304, 1.0f);
                        precise float _2309 = _2305 * _2305;
                        precise float _2312 = _2273.z - _2275;
                        precise float _2313 = _642 - mad(asfloat(_1697), _1925, mad(asfloat(_1882), _1934, mad(asfloat(_1329), _1911, _2277)));
                        precise float _2314 = _2309 * _1942;
                        float _2318 = _2314;
                        precise float _2320 = 1.0f / _2312;
                        precise float _2323 = abs(_2313) - _2275;
                        uint _2326 = WaveReadLaneFirst(asuint(_2320));
                        uint _2329 = (_2326 >> 23u) & 255u;
                        bool _2334 = _2329 == 255u;
                        bool _2335 = (_2326 & 8388607u) == 0u;
                        uint _2341 = _2334 ? 9u : ((_2329 == 0u) ? (_2335 ? 6u : 7u) : 8u);
                        float _2358 = asfloat(((((516u >> (((!_2335) && _2334) ? uint((_2326 & 4194304u) != 0u) : (((_2326 >> 31u) != 0u) ? (11u - _2341) : _2341))) & 1u) != 0u) && _2082) ? (_2326 & 2147483647u) : _2326);
                        precise float _2359 = _2358 * _2323;
                        float _2364 = clamp(_2359, 0.0f, 1.0f);
                        bool _2365 = 2u == _638;
                        precise float _2366 = _2318 * _2364;
                        float _2370 = _2366;
                        precise float _2371 = _2370 * _2308;
                        uint _2407;
                        if (_2365 ? false : (!_706))
                        {
                            _2407 = _713;
                        }
                        else
                        {
                            uint _2388 = min((_83 + 400u), 2147483584u) >> 2u;
                            float2 _2395 = asfloat(uint2(heap_bab(_84).Load((_2388) << 2u), heap_bab(_84).Load((_2388 + 1u) << 2u)));
                            precise float _2398 = 1.0f - _712;
                            _2407 = ((_2395.x > 0.0f) && (_2365 ? _2082 : (_823 && (_821 && _706)))) ? asuint(mad(_2395.y, _2398, _712)) : _713;
                        }
                        float3 _2415 = asfloat(uint3(_142, _142, heap_bab(_84).Load(((min((_83 + 480u), 2147483584u) >> 2u) + 2u) << 2u)));
                        float _2416 = _2415.z;
                        float _2417 = asfloat(_2407);
                        float _2418 = _2416 * _2417;
                        float _2424 = asfloat(((5u != _638) && ((0.0f < asfloat((1u == (1u & (_395 >> 7u))) ? 0u : 1065353216u)) && ((asfloat(uint4(_142, _142, _142, heap_bab(_84).Load(((min((_83 + 208u), 2147483584u) >> 2u) + 3u) << 2u))).w > 0.0f) && ((3u != (23u & _450)) && (_2294 && _2082))))) ? asuint(_2371) : asuint(_1942));
                        precise float _2425 = 16.0f * _2424;
                        float _2429 = _2294 ? (_2425) : _2424;
                        precise float _2430 = _2429 * _2417;
                        float _2434 = _2294 ? (_2430) : _2424;
                        precise float _2435 = _2416 * _2434;
                        float _2439 = _2294 ? (_2435) : _2424;
                        uint _2440 = asuint(_2439);
                        float _2448 = _2294 ? ((((1065353216u | _2440) & 2147483647u) == 0u) ? asfloat(1065353216u & _2440) : max(1.0f, _2439)) : _2424;
                        uint _2451 = _2294 ? uint(int(_2448)) : asuint(_2448);
                        uint _2454 = _2294 ? ((int(_2451) < int(_1945)) ? _2451 : _1945) : 1u;
                        uint _2460 = (_2365 ? (_823 ? (_821 ? true : _706) : _706) : _706) ? asuint(_1107.z) : asuint(_1107.y);
                        float _2477 = rcp(float(int((int(_2460) < int(_2454)) ? _2460 : _2454)));
                        precise float _2488 = 1.0f - _2477;
                        float _2491 = asfloat(((1.0f < _630) && _2082) ? asuint(sqrt(_630)) : _631);
                        float _2492 = asfloat(((1.0f < _2219) && _2082) ? asuint(sqrt(_2219)) : asuint(_2219)) - _2491;
                        float _2496 = mad(_2492, _2488, _2491);
                        float _2499 = asfloat(((1.0f < _625) && _2082) ? asuint(sqrt(_625)) : _626);
                        float _2500 = asfloat(((1.0f < _2224) && _2082) ? asuint(sqrt(_2224)) : asuint(_2224)) - _2499;
                        float _2504 = mad(_2500, _2488, _2499);
                        float _2507 = asfloat(((1.0f < _700) && _2082) ? asuint(sqrt(_700)) : _701);
                        float _2508 = asfloat(((1.0f < _2229) && _2082) ? asuint(sqrt(_2229)) : asuint(_2229)) - _2507;
                        float _2509 = _2496 * _2496;
                        float _2511 = _2504 * _2504;
                        float _2513 = mad(_2508, _2488, _2507);
                        float _2518 = 0.0f - ((((_1058 | _1061) & 2147483647u) == 0u) ? asfloat(_1058 & _1061) : max(_1057, _1059));
                        float _2520 = _2513 * _2513;
                        _4356 = asuint(_1911);
                        _4357 = ((1.0f < _2513) && _2082) ? asuint(_2520) : asuint(_2513);
                        _4358 = ((1.0f < _2504) && _2082) ? asuint(_2511) : asuint(_2504);
                        _4359 = ((1.0f < _2496) && _2082) ? asuint(_2509) : asuint(_2496);
                        _4360 = asuint(_1918);
                        _4361 = asuint(_1925);
                        _4362 = asuint(_1934);
                        _4363 = asuint(_2488);
                        _4364 = asuint(_2418);
                        _4365 = _2454;
                        _4366 = asuint(_2518);
                    }
                    _2538 = _4356;
                    _2539 = _4357;
                    _2540 = _4358;
                    _2541 = _4359;
                    _2542 = _4360;
                    _2543 = _4361;
                    _2544 = _4362;
                    _2545 = _4363;
                    _2546 = _4364;
                    _2547 = _4365;
                    _2548 = _4366;
                }
                float _2549 = asfloat(_2539);
                float _2550 = _433 * _2549;
                float _2554 = _2550;
                uint _2555 = asuint(_2554);
                float _2556 = asfloat(_2540);
                float _2557 = _433 * _2556;
                float _2560 = _2557;
                uint _2561 = asuint(_2560);
                float _2562 = asfloat(_2541);
                float _2563 = _433 * _2562;
                float _2566 = _2563;
                uint _2567 = asuint(_2566);
                uint _2584 = asuint(heap_tex2d(min(tbl_24, NULL_SLOT)).Load(int3(uint2(_55, _57), 0u)).y);
                bool _2587 = 1u == (1u & (_2584 >> 2u));
                uint _2682;
                uint _2683;
                uint _2684;
                uint _2685;
                uint _2686;
                if (asuint(_769.w) == 0u)
                {
                    _2682 = _2567;
                    _2683 = _2561;
                    _2684 = _2555;
                    _2685 = 0u;
                    _2686 = tbl_2;
                }
                else
                {
                    float _2588 = min(_2566, 0.0f);
                    float _2597 = ((_2567 & 2147483647u) > 2139095040u) ? min(_2588, 65408.0f) : max(_2588, min(max(_2566, 0.0f), 65408.0f));
                    uint _2598 = asuint(_2597);
                    float _2599 = min(_2560, 0.0f);
                    float _2606 = ((_2561 & 2147483647u) > 2139095040u) ? min(_2599, 65408.0f) : max(_2599, min(max(_2560, 0.0f), 65408.0f));
                    uint _2607 = asuint(_2606);
                    float _2608 = min(_2554, 0.0f);
                    float _2615 = ((_2555 & 2147483647u) > 2139095040u) ? min(_2608, 65408.0f) : max(_2608, min(max(_2554, 0.0f), 65408.0f));
                    uint _2616 = asuint(_2615);
                    float _2625 = (((931135488u | _2598) & 2147483647u) == 0u) ? asfloat(931135488u & _2598) : max(1.52587890625e-05f, _2597);
                    uint _2627 = asuint(_2625);
                    float _2633 = (((_2627 | _2607) & 2147483647u) == 0u) ? asfloat(_2627 & _2607) : max(_2625, _2606);
                    uint _2634 = asuint(_2633);
                    uint _2645 = 2139095040u & (125845504u + asuint((((_2634 | _2616) & 2147483647u) == 0u) ? asfloat(_2634 & _2616) : max(_2633, _2615)));
                    float _2646 = asfloat(_2645);
                    float _2647 = _2646 + _2606;
                    float _2649 = _2646 + _2597;
                    float _2651 = _2646 + _2615;
                    uint _2663 = (((asuint(_2651) << 18u) | ((_2645 << 4u) + 268435456u)) | (asuint(_2647) << 9u)) | (511u & asuint(_2649));
                    _2682 = _2663;
                    _2683 = _2663;
                    _2684 = _2663;
                    _2685 = _2663;
                    _2686 = tbl_4;
                }
                uint _2690 = min((_83 + 336u), 2147483584u) >> 2u;
                float3 _2700 = asfloat(uint3(heap_bab(_84).Load((_2690) << 2u), heap_bab(_84).Load((_2690 + 1u) << 2u), heap_bab(_84).Load((_2690 + 2u) << 2u)));
                uint _2707 = min((_83 + 352u), 2147483584u) >> 2u;
                float3 _2717 = asfloat(uint3(heap_bab(_84).Load((_2707) << 2u), heap_bab(_84).Load((_2707 + 1u) << 2u), heap_bab(_84).Load((_2707 + 2u) << 2u)));
                uint _2724 = min((_83 + 368u), 2147483584u) >> 2u;
                float3 _2734 = asfloat(uint3(heap_bab(_84).Load((_2724) << 2u), heap_bab(_84).Load((_2724 + 1u) << 2u), heap_bab(_84).Load((_2724 + 2u) << 2u)));
                float _2738 = mad(_799, -2.0f, 1.0f);
                heap_rwtex2d(min(_2686, NULL_SLOT))[uint2(_55, _57)] = float4(asfloat(_2682), asfloat(_2683), asfloat(_2684), asfloat(_2685));
                float _2748 = mad(_797, 2.0f, -1.0f);
                float _2749 = _691 * _691;
                float _2752 = abs(_722) + abs(_726);
                float _2753 = 0.4285714626312255859375f * _634;
                float _2758 = _2752 + abs(_718);
                float _2761 = rcp(_2758);
                float _2766 = mad(_2717.x, _2748, mad(_2717.y, _2738, _2717.z));
                float _2767 = mad(_2700.x, _2748, mad(_2700.y, _2738, _2700.z));
                float _2768 = mad(_2734.x, _2748, mad(_2734.y, _2738, _2734.z));
                float _2769 = _722 * _2761;
                float _2774 = asfloat(_2548);
                float _2775 = _2774 * _2766;
                float _2779 = _2775;
                float _2780 = _2774 * _2767;
                float _2783 = _2780;
                float _2784 = _2774 * _2768;
                float _2787 = _2784;
                float _2788 = rsqrt(mad(_696, _696, mad(_705, _705, _2749)));
                float _2789 = _2779 * _2779;
                float _2790 = (-0.0f) - _2761;
                float _2791 = _718 * _2790;
                float _2796 = clamp(_2791, 0.0f, 1.0f);
                float _2799 = _2788 * _705;
                float _2803 = _2799;
                float _2804 = (-0.0f) - _691;
                float _2805 = _2788 * _2804;
                float _2810 = _2788 * _696;
                float _2814 = (-0.0f) - _2796;
                float _2816 = rsqrt(mad(_2787, _2787, mad(_2783, _2783, _2789)));
                float _2818 = _2816 * _2779;
                float _2822 = _2818;
                float _2823 = _2816 * _2783;
                float _2827 = _2816 * _2787;
                float _2833 = _2803 * _2822;
                float _2838 = _726 * _2761;
                float _2842 = asfloat(_2587 ? 3212836864u : 1065353216u);
                float _2843 = _2842 * _676;
                float _2847 = (-0.0f) - (_2833);
                float _2853 = (-0.0f) - (_2810);
                float _2858 = (-0.99500000476837158203125f) + mad(_2853, _2827, mad(_2805, _2823, _2847));
                float _2861 = 200.0001983642578125f * _2858;
                float _2865 = clamp(_2861, 0.0f, 1.0f);
                heap_rwtex2d(min(tbl_7, NULL_SLOT))[uint2(_55, _57)] = (_2843).xxxx;
                heap_rwtex2d(min(tbl_8, NULL_SLOT))[uint2(_55, _57)] = float4(mad(mad(_726, _2761, (0.0f <= (_2838)) ? _2796 : _2814), 0.5f, 0.5f), mad(mad(_722, _2761, (0.0f <= (_2769)) ? _2796 : _2814), 0.5f, 0.5f), 0.0f, 0.0f);
                heap_rwtex2d(min(tbl_25, NULL_SLOT))[uint2(_55, _57)] = asfloat(((_741 << 6u) | (uint(_2753) << 4u)) | ((int(15u) < int(_2547)) ? 15u : _2547)).xxxx;
                if (_2587)
                {
                    float4 _2925 = heap_tex2d(min(tbl_26, NULL_SLOT)).Load(int3(uint2(_55, _57), 0u));
                    float _2927 = _2925.x;
                    float _2928 = _2925.y;
                    float _2929 = _2925.z;
                    float4 _2943 = heap_tex2d(min(tbl_27, NULL_SLOT)).Load(int3(uint2(0u, 0u), 0u));
                    float _2945 = _2943.x;
                    uint _2955 = tbl_28;
                    bool _2957 = (_2955 >> 31u) != 0u;
                    uint _2960 = _2957 ? (_2955 << 4u) : 0u;
                    uint _2961 = min((_2957 ? HEAP_VIEW_SLOT : _2955), NULL_SLOT);
                    float _2970 = asfloat(heap_bab(_2961).Load(min((_2960 + 144u), 2147483584u)));
                    float _2971 = _425 * _2928;
                    float _2974 = _2971;
                    float _2975 = _425 * _2927;
                    float _2978 = _2975;
                    float _2979 = _425 * _2929;
                    float _2982 = _2979;
                    float _2983 = _2970 * _2945;
                    float _2987 = _2983;
                    float _2988 = 0.7153999805450439453125f * _2974;
                    float _2997 = rcp(mad(_2987, mad(0.07209999859333038330078125f, _2982, mad(0.2125000059604644775390625f, _2978, _2988)), 1.0f));
                    float _2998 = _2997 * _2974;
                    float _3001 = _2998;
                    float _3003 = _2997 * _2978;
                    float _3006 = _3003;
                    float _3008 = _2997 * _2982;
                    float _3011 = _3008;
                    float _3013 = asfloat(_2545);
                    uint _3187;
                    uint _3188;
                    uint _3189;
                    if (0.0f < _3013)
                    {
                        float _3015 = asfloat(_2538);
                        bool _3016 = 0.0f < _3015;
                        uint _3027 = min(tbl_29, NULL_SLOT);
                        float4 _3033 = heap_tex2d(_3027).GatherRed(_31, float2(_811, _816));
                        float4 _3043 = heap_tex2d(_3027).GatherGreen(_31, float2(_811, _816));
                        float4 _3053 = heap_tex2d(_3027).GatherBlue(_31, float2(_811, _816));
                        float _3062 = asfloat(_2542);
                        bool _3063 = 0.0f < _3062;
                        float _3064 = asfloat(_2544);
                        bool _3065 = 0.0f < _3064;
                        float _3066 = asfloat(_2543);
                        bool _3067 = 0.0f < _3066;
                        float _3073 = asfloat(_3063 ? asuint(_3033.z) : 0u);
                        float _3074 = _3073 * _3062;
                        float _3079 = asfloat(_3063 ? asuint(_3043.z) : 0u);
                        float _3080 = _3079 * _3062;
                        uint _3093 = tbl_21;
                        bool _3095 = (_3093 >> 31u) != 0u;
                        float _3114 = asfloat(heap_bab(min((_3095 ? HEAP_VIEW_SLOT : _3093), NULL_SLOT)).Load(min((_3095 ? (_3093 << 4u) : _21.Load(min((min(_3093, 2097151u) << 2u), 2147483584u))), 2147483584u)));
                        float _3125 = asfloat(_3063 ? asuint(_3053.z) : 0u);
                        float _3126 = _3125 * _3062;
                        float _3134 = asfloat(_2546);
                        float _3135 = _3013 * _3134;
                        float _3139 = _3135;
                        float _3143 = mad(asfloat(_3067 ? asuint(_3043.x) : 0u), _3066, mad(asfloat(_3065 ? asuint(_3043.y) : 0u), _3064, mad(asfloat(_3016 ? asuint(_3043.w) : 0u), _3015, _3080)));
                        float _3145 = mad(asfloat(_3067 ? asuint(_3033.x) : 0u), _3066, mad(asfloat(_3065 ? asuint(_3033.y) : 0u), _3064, mad(asfloat(_3016 ? asuint(_3033.w) : 0u), _3015, _3074)));
                        float _3146 = _3139 * _2865;
                        float _3150 = _3146;
                        float _3153 = _3114 * _3143;
                        float _3157 = _3153;
                        float _3158 = _3114 * _3145;
                        float _3161 = _3158;
                        float _3163 = mad(asfloat(_3067 ? asuint(_3053.x) : 0u), _3066, mad(asfloat(_3065 ? asuint(_3053.y) : 0u), _3064, mad(asfloat(_3016 ? asuint(_3053.w) : 0u), _3015, _3126)));
                        float _3164 = _3114 * _3163;
                        float _3167 = _3164;
                        float _3168 = 0.7153999805450439453125f * _3157;
                        float _3174 = rcp(mad(mad(0.07209999859333038330078125f, _3167, mad(0.2125000059604644775390625f, _3161, _3168)), _2987, 1.0f));
                        float _3175 = (-0.0f) - _3006;
                        float _3177 = (-0.0f) - _3001;
                        float _3179 = (-0.0f) - _3011;
                        _3187 = asuint(mad(mad(_3167, _3174, _3179), _3150, _3011));
                        _3188 = asuint(mad(mad(_3157, _3174, _3177), _3150, _3001));
                        _3189 = asuint(mad(mad(_3161, _3174, _3175), _3150, _3006));
                    }
                    else
                    {
                        _3187 = asuint(_3011);
                        _3188 = asuint(_3001);
                        _3189 = asuint(_3006);
                    }
                    float _3190 = asfloat(_3188);
                    float _3191 = 0.7153999805450439453125f * _3190;
                    float _3201 = asfloat(_3189);
                    float _3203 = asfloat(_3187);
                    float _3205 = (-0.0f) - mad(0.07209999859333038330078125f, _3203, mad(0.2125000059604644775390625f, _3201, _3191));
                    float _3207 = rcp(mad(_3205, _2987, 1.0f));
                    float _3209 = _3207 * _3201;
                    float _3213 = _3209;
                    float _3214 = _3207 * _3190;
                    float _3216 = _3214;
                    float _3217 = _3207 * _3203;
                    float _3220 = _3217;
                    float _3221 = _433 * _3213;
                    float _3224 = _3221;
                    float _3226 = _433 * _3216;
                    float _3229 = _3226;
                    float _3231 = _433 * _3220;
                    float _3234 = _3231;
                    if (heap_bab(_2961).Load(min((_2960 + 672u), 2147483584u)) == 0u)
                    {
                        heap_rwtex2d(min(tbl_30, NULL_SLOT))[uint2(_55, _57)] = float4(_3224, _3229, _3234, 0.0f);
                    }
                    else
                    {
                        float _3236 = min(_3224, 0.0f);
                        float _3243 = ((asuint(_3224) & 2147483647u) > 2139095040u) ? min(_3236, 65408.0f) : max(_3236, min(max(_3224, 0.0f), 65408.0f));
                        uint _3244 = asuint(_3243);
                        float _3245 = min(_3229, 0.0f);
                        float _3252 = ((asuint(_3229) & 2147483647u) > 2139095040u) ? min(_3245, 65408.0f) : max(_3245, min(max(_3229, 0.0f), 65408.0f));
                        uint _3253 = asuint(_3252);
                        float _3254 = min(_3234, 0.0f);
                        float _3261 = ((asuint(_3234) & 2147483647u) > 2139095040u) ? min(_3254, 65408.0f) : max(_3254, min(max(_3234, 0.0f), 65408.0f));
                        uint _3262 = asuint(_3261);
                        float _3269 = (((931135488u | _3244) & 2147483647u) == 0u) ? asfloat(931135488u & _3244) : max(1.52587890625e-05f, _3243);
                        uint _3271 = asuint(_3269);
                        float _3277 = (((_3271 | _3253) & 2147483647u) == 0u) ? asfloat(_3271 & _3253) : max(_3269, _3252);
                        uint _3278 = asuint(_3277);
                        uint _3288 = 2139095040u & (125845504u + asuint((((_3278 | _3262) & 2147483647u) == 0u) ? asfloat(_3278 & _3262) : max(_3277, _3261)));
                        float _3289 = asfloat(_3288);
                        float _3290 = _3289 + _3252;
                        float _3292 = _3289 + _3243;
                        float _3294 = _3289 + _3261;
                        heap_rwtex2d(min(tbl_31, NULL_SLOT))[uint2(_55, _57)] = asfloat((((asuint(_3294) << 18u) | ((_3288 << 4u) + 268435456u)) | (asuint(_3290) << 9u)) | (511u & asuint(_3292))).xxxx;
                    }
                    heap_rwtex2d(min(tbl_32, NULL_SLOT))[uint2(_55, _57)] = float4(_3224, _3229, _3234, 0.0f);
                }
                bool _3351 = 0u == (8u & _2584);
                uint _3450;
                uint _3451;
                uint _3452;
                uint _3453;
                if (_3351)
                {
                    uint _3360 = tbl_28;
                    bool _3362 = (_3360 >> 31u) != 0u;
                    uint _4352;
                    uint _4353;
                    uint _4354;
                    uint _4355;
                    if (ld_4 == 0u)
                    {
                        heap_rwtex2d(min(tbl_3, NULL_SLOT))[uint2(_55, _57)] = 0.0f.xxxx;
                        _4352 = 0u;
                        _4353 = 0u;
                        _4354 = 0u;
                        _4355 = 0u;
                    }
                    else
                    {
                        float _3380 = max(min(0.0f, 0.0f), min(max(0.0f, 0.0f), 65408.0f));
                        uint _3381 = asuint(_3380);
                        float _3388 = (((931135488u | _3381) & 2147483647u) == 0u) ? asfloat(931135488u & _3381) : max(1.52587890625e-05f, _3380);
                        uint _3390 = asuint(_3388);
                        float _3396 = (((_3390 | _3381) & 2147483647u) == 0u) ? asfloat(_3390 & _3381) : max(_3388, _3380);
                        uint _3397 = asuint(_3396);
                        uint _3408 = (WaveReadLaneFirst(asuint((((_3381 | _3397) & 2147483647u) == 0u) ? asfloat(_3381 & _3397) : max(_3380, _3396))) + 125845504u) & 2139095040u;
                        precise float _3410 = asfloat(_3408) + _3380;
                        uint _3414 = WaveReadLaneFirst(asuint(_3410));
                        uint _3420 = (((_3414 << 18u) | ((_3408 << 4u) + 268435456u)) | (_3414 << 9u)) | (_3414 & 511u);
                        heap_rwtex2d(min(tbl_5, NULL_SLOT))[uint2(_55, _57)] = asfloat(_3420).xxxx;
                        _4352 = _3420;
                        _4353 = _3420;
                        _4354 = _3420;
                        _4355 = _3420;
                    }
                    _3450 = _4352;
                    _3451 = _4353;
                    _3452 = _4354;
                    _3453 = _4355;
                }
                else
                {
                    _3450 = asuint(_811);
                    _3451 = asuint(_816);
                    _3452 = asuint(_2865);
                    _3453 = _2538;
                }
                if (!_3351)
                {
                    float4 _3467 = heap_tex2d(min(tbl_33, NULL_SLOT)).Load(int3(uint2(_55, _57), 0u));
                    float _3469 = _3467.x;
                    float _3470 = _3467.y;
                    float _3471 = _3467.z;
                    float _3472 = _425 * _3470;
                    float _3475 = _3472;
                    float _3477 = _425 * _3469;
                    float _3480 = _3477;
                    float _3482 = _425 * _3471;
                    float _3485 = _3482;
                    float _3487 = asfloat(_2545);
                    uint _3820;
                    uint _3821;
                    uint _3822;
                    if (0.0f < _3487)
                    {
                        uint _3498 = min(tbl_34, NULL_SLOT);
                        float _3502 = asfloat(_3450);
                        float _3503 = asfloat(_3451);
                        float4 _3506 = heap_tex2d(_3498).GatherGreen(_31, float2(_3502, _3503));
                        float _3507 = _3506.x;
                        float _3509 = _3506.y;
                        float _3511 = _3506.z;
                        float _3513 = _3506.w;
                        float4 _3516 = heap_tex2d(_3498).GatherRed(_31, float2(_3502, _3503));
                        float _3517 = _3516.x;
                        float _3519 = _3516.y;
                        float _3521 = _3516.z;
                        float _3523 = _3516.w;
                        float4 _3526 = heap_tex2d(_3498).GatherBlue(_31, float2(_3502, _3503));
                        float _3527 = _3526.x;
                        float _3529 = _3526.y;
                        float _3531 = _3526.z;
                        float _3533 = _3526.w;
                        uint _3543 = tbl_28;
                        bool _3545 = (_3543 >> 31u) != 0u;
                        float _3557 = asfloat(heap_bab(min((_3545 ? HEAP_VIEW_SLOT : _3543), NULL_SLOT)).Load(min(((_3545 ? (_3543 << 4u) : 0u) + 144u), 2147483584u)));
                        float4 _3570 = heap_tex2d(min(tbl_27, NULL_SLOT)).Load(int3(uint2(0u, 0u), 0u));
                        float _3572 = _3570.x;
                        precise float _3573 = _3511 + _3521;
                        precise float _3574 = _3513 + _3523;
                        precise float _3575 = _3509 + _3519;
                        precise float _3576 = _3507 + _3517;
                        precise float _3577 = _3573 + _3531;
                        precise float _3578 = _3574 + _3533;
                        precise float _3579 = _3576 + _3527;
                        precise float _3581 = _3575 + _3529;
                        float _3584 = asfloat((0.0f < _3577) ? 1065353216u : 0u);
                        float _3585 = asfloat(_2542);
                        precise float _3586 = _3584 * _3585;
                        float _3590 = _3586;
                        float _3593 = asfloat((0.0f < _3578) ? 1065353216u : 0u);
                        float _3594 = asfloat(_3453);
                        precise float _3595 = _3593 * _3594;
                        float _3599 = _3595;
                        bool _3601 = 0.0f < _3590;
                        bool _3602 = 0.0f < _3599;
                        float _3603 = asfloat((0.0f < _3581) ? 1065353216u : 0u);
                        float _3604 = asfloat(_2544);
                        precise float _3605 = _3603 * _3604;
                        float _3609 = _3605;
                        bool _3614 = 0.0f < _3609;
                        float _3615 = asfloat(_3601 ? asuint(_3511) : 0u);
                        precise float _3616 = _3615 * _3590;
                        float _3622 = asfloat(_3601 ? asuint(_3521) : 0u);
                        precise float _3623 = _3622 * _3590;
                        float _3627 = asfloat(_3601 ? asuint(_3531) : 0u);
                        precise float _3628 = _3627 * _3590;
                        float _3646 = 0.7153999805450439453125f * _3475;
                        float _3649 = asfloat((0.0f < _3579) ? 1065353216u : 0u);
                        float _3650 = asfloat(_2543);
                        precise float _3651 = _3649 * _3650;
                        float _3655 = _3651;
                        bool _3663 = 0.0f < _3655;
                        float _3664 = _3557 * _3572;
                        float _3668 = _3664;
                        precise float _3669 = mad(_3593, _3594, _3590) + mad(_3649, _3650, _3609);
                        float _3674 = rcp(_3669);
                        float _3677 = mad(asfloat(_3663 ? asuint(_3517) : 0u), _3655, mad(asfloat(_3614 ? asuint(_3519) : 0u), _3609, mad(asfloat(_3602 ? asuint(_3523) : 0u), _3599, _3623)));
                        float _3679 = mad(asfloat(_3663 ? asuint(_3507) : 0u), _3655, mad(asfloat(_3614 ? asuint(_3509) : 0u), _3609, mad(asfloat(_3602 ? asuint(_3513) : 0u), _3599, _3616)));
                        float _3681 = mad(asfloat(_3663 ? asuint(_3527) : 0u), _3655, mad(asfloat(_3614 ? asuint(_3529) : 0u), _3609, mad(asfloat(_3602 ? asuint(_3533) : 0u), _3599, _3628)));
                        float _3682 = rcp(mad(_3668, mad(0.07209999859333038330078125f, _3485, mad(0.2125000059604644775390625f, _3480, _3646)), 1.0f));
                        precise float _3683 = _3677 * _3674;
                        float _3687 = _3683;
                        precise float _3688 = _3679 * _3674;
                        float _3691 = _3688;
                        precise float _3692 = _3681 * _3674;
                        float _3695 = _3692;
                        float _3699 = _3682 * _3485;
                        float _3703 = _3699;
                        float _3705 = _3682 * _3475;
                        float _3707 = _3705;
                        float _3709 = _3682 * _3480;
                        float _3712 = _3709;
                        uint _3791;
                        uint _3792;
                        uint _3793;
                        if ((0.0f < _3695) ? false : ((0.0f < _3691) ? false : (!(0.0f < _3687))))
                        {
                            _3791 = asuint(_3707);
                            _3792 = asuint(_3703);
                            _3793 = asuint(_3712);
                        }
                        else
                        {
                            uint _3725 = tbl_21;
                            bool _3727 = (_3725 >> 31u) != 0u;
                            float _3746 = asfloat(heap_bab(min((_3727 ? HEAP_VIEW_SLOT : _3725), NULL_SLOT)).Load(min((_3727 ? (_3725 << 4u) : _21.Load(min((min(_3725, 2097151u) << 2u), 2147483584u))), 2147483584u)));
                            float _3747 = asfloat(_2546);
                            float _3748 = _3487 * _3747;
                            float _3752 = _3748;
                            float _3753 = asfloat(_3452);
                            float _3754 = _3752 * _3753;
                            float _3758 = _3754;
                            float _3759 = _3746 * _3691;
                            float _3763 = _3759;
                            float _3764 = _3746 * _3687;
                            float _3767 = _3764;
                            float _3768 = _3746 * _3695;
                            float _3771 = _3768;
                            float _3772 = 0.7153999805450439453125f * _3763;
                            float _3778 = rcp(mad(mad(0.07209999859333038330078125f, _3771, mad(0.2125000059604644775390625f, _3767, _3772)), _3668, 1.0f));
                            float _3779 = (-0.0f) - _3707;
                            float _3781 = (-0.0f) - _3712;
                            float _3785 = (-0.0f) - _3703;
                            _3791 = asuint(mad(mad(_3763, _3778, _3779), _3758, _3707));
                            _3792 = asuint(mad(mad(_3771, _3778, _3785), _3758, _3703));
                            _3793 = asuint(mad(mad(_3767, _3778, _3781), _3758, _3712));
                        }
                        float _3794 = asfloat(_3791);
                        float _3795 = 0.7153999805450439453125f * _3794;
                        float _3798 = asfloat(_3793);
                        float _3800 = asfloat(_3792);
                        float _3802 = (-0.0f) - mad(0.07209999859333038330078125f, _3800, mad(0.2125000059604644775390625f, _3798, _3795));
                        float _3804 = rcp(mad(_3802, _3668, 1.0f));
                        float _3805 = _3804 * _3798;
                        float _3811 = _3804 * _3794;
                        float _3815 = _3804 * _3800;
                        _3820 = asuint(_3811);
                        _3821 = asuint(_3805);
                        _3822 = asuint(_3815);
                    }
                    else
                    {
                        _3820 = asuint(_3475);
                        _3821 = asuint(_3480);
                        _3822 = asuint(_3485);
                    }
                    uint _3831 = tbl_28;
                    bool _3833 = (_3831 >> 31u) != 0u;
                    float _3847 = asfloat(_3821);
                    float _3848 = _433 * _3847;
                    float _3851 = _3848;
                    float _3853 = asfloat(_3820);
                    float _3854 = _433 * _3853;
                    float _3857 = _3854;
                    float _3859 = asfloat(_3822);
                    float _3860 = _433 * _3859;
                    float _3863 = _3860;
                    if (ld_4 == 0u)
                    {
                        heap_rwtex2d(min(tbl_3, NULL_SLOT))[uint2(_55, _57)] = float4(_3851, _3857, _3863, 0.0f);
                    }
                    else
                    {
                        float _3866 = min(_3851, 0.0f);
                        float _3873 = ((asuint(_3851) & 2147483647u) > 2139095040u) ? min(_3866, 65408.0f) : max(_3866, min(max(_3851, 0.0f), 65408.0f));
                        uint _3874 = asuint(_3873);
                        float _3875 = min(_3857, 0.0f);
                        float _3882 = ((asuint(_3857) & 2147483647u) > 2139095040u) ? min(_3875, 65408.0f) : max(_3875, min(max(_3857, 0.0f), 65408.0f));
                        uint _3883 = asuint(_3882);
                        float _3884 = min(_3863, 0.0f);
                        float _3891 = ((asuint(_3863) & 2147483647u) > 2139095040u) ? min(_3884, 65408.0f) : max(_3884, min(max(_3863, 0.0f), 65408.0f));
                        uint _3892 = asuint(_3891);
                        float _3899 = (((931135488u | _3874) & 2147483647u) == 0u) ? asfloat(931135488u & _3874) : max(1.52587890625e-05f, _3873);
                        uint _3901 = asuint(_3899);
                        float _3907 = (((_3901 | _3883) & 2147483647u) == 0u) ? asfloat(_3901 & _3883) : max(_3899, _3882);
                        uint _3908 = asuint(_3907);
                        uint _3918 = 2139095040u & (125845504u + asuint((((_3908 | _3892) & 2147483647u) == 0u) ? asfloat(_3908 & _3892) : max(_3907, _3891)));
                        float _3919 = asfloat(_3918);
                        float _3920 = _3919 + _3882;
                        float _3922 = _3919 + _3873;
                        float _3924 = _3919 + _3891;
                        heap_rwtex2d(min(tbl_5, NULL_SLOT))[uint2(_55, _57)] = asfloat((((asuint(_3924) << 18u) | ((_3918 << 4u) + 268435456u)) | (asuint(_3920) << 9u)) | (511u & asuint(_3922))).xxxx;
                    }
                }
                uint _4350;
                uint _4351;
                if (0u == (1u & (_57 | _55)))
                {
                    uint _3995 = asuint(heap_tex2d(min(tbl_35, NULL_SLOT)).Load(int3(uint2(_55 >> 1u, _57 >> 1u), 0u)).x);
                    float _4004 = float((63u & _3995) & 255u);
                    float _4006 = float(((_3995 >> 6u) & 31u) & 255u);
                    float _4008 = float(((_3995 >> 11u) & 31u) & 255u);
                    float _4009 = 0.01587301678955554962158203125f * _4004;
                    float _4013 = clamp(_4009, 0.0f, 1.0f);
                    float _4015 = 0.0322580635547637939453125f * _4006;
                    float _4019 = clamp(_4015, 0.0f, 1.0f);
                    float _4021 = 0.0322580635547637939453125f * _4008;
                    float _4024 = clamp(_4021, 0.0f, 1.0f);
                    uint _4088;
                    uint _4089;
                    uint _4090;
                    if ((clamp(((asuint(_799) & 2147483647u) == 0u) ? _799 : max(_799, _799), 0.0f, 1.0f) == _799) ? (!(clamp(((asuint(_797) & 2147483647u) == 0u) ? _797 : max(_797, _797), 0.0f, 1.0f) == _797)) : true)
                    {
                        _4088 = asuint(_4013);
                        _4089 = asuint(_4024);
                        _4090 = asuint(_4019);
                    }
                    else
                    {
                        float _4028 = 0.5f * _801;
                        float _4031 = 0.5f * _803;
                        uint _4054 = asuint(heap_tex2d(min(tbl_36, NULL_SLOT)).Load(int3(uint2(uint(round(_4028)), uint(round(_4031))), 0u)).x);
                        float _4061 = float(((_4054 >> 6u) & 31u) & 255u);
                        float _4063 = float(((_4054 >> 11u) & 31u) & 255u);
                        float _4065 = float((63u & _4054) & 255u);
                        float _4066 = 0.0322580635547637939453125f * _4061;
                        float _4070 = 0.0322580635547637939453125f * _4063;
                        float _4074 = 0.01587301678955554962158203125f * _4065;
                        float _4078 = clamp(_4066, 0.0f, 1.0f) - _4019;
                        float _4079 = clamp(_4070, 0.0f, 1.0f) - _4024;
                        float _4080 = clamp(_4074, 0.0f, 1.0f) - _4013;
                        float _4081 = asfloat(_2545);
                        _4088 = asuint(mad(_4080, _4081, _4013));
                        _4089 = asuint(mad(_4079, _4081, _4024));
                        _4090 = asuint(mad(_4078, _4081, _4019));
                    }
                    float _4091 = asfloat(_4090);
                    float _4096 = clamp(((_4090 & 2147483647u) == 0u) ? _4091 : max(_4091, _4091), 0.0f, 1.0f);
                    float _4097 = asfloat(_4089);
                    float _4102 = clamp(((_4089 & 2147483647u) == 0u) ? _4097 : max(_4097, _4097), 0.0f, 1.0f);
                    float _4103 = asfloat(_4088);
                    float _4108 = clamp(((_4088 & 2147483647u) == 0u) ? _4103 : max(_4103, _4103), 0.0f, 1.0f);
                    float _4109 = 31.0f * _4096;
                    float _4113 = 31.0f * _4102;
                    float _4116 = 63.0f * _4108;
                    uint _4122 = uint(_4116);
                    uint _4124 = uint(_4113) << 11u;
                    heap_rwtex2d(min(tbl_37, NULL_SLOT))[uint2((1u + _55) >> 1u, (1u + _57) >> 1u)] = asfloat(((uint(_4109) << 6u) | _4122) | _4124).xxxx;
                    _4350 = _4122;
                    _4351 = _4124;
                }
                else
                {
                    _4350 = _55;
                    _4351 = _57;
                }
                _4145 = _4350;
                _4146 = _4351;
            }
            else
            {
                _4145 = _55;
                _4146 = _57;
            }
            if (!_358)
            {
                if ((uint4(_142, _142, _142, ld_2)).w == 0u)
                {
                    heap_rwtex2d(min(tbl_2, NULL_SLOT))[uint2(_4145, _4146)] = 0.0f.xxxx;
                    heap_rwtex2d(min(tbl_3, NULL_SLOT))[uint2(_4145, _4146)] = 0.0f.xxxx;
                }
                else
                {
                    heap_rwtex2d(min(tbl_4, NULL_SLOT))[uint2(_4145, _4146)] = 0.0f.xxxx;
                    heap_rwtex2d(min(tbl_5, NULL_SLOT))[uint2(_4145, _4146)] = 0.0f.xxxx;
                }
                uint _4221 = tbl_6;
                bool _4223 = (_4221 >> 31u) != 0u;
                uint _4237 = _4223 ? (_4221 << 4u) : ld_0;
                uint _4238 = 56u + _4237;
                heap_rwtex2d(min(tbl_7, NULL_SLOT))[uint2(_4145, _4146)] = asfloat(ld_3).xxxx;
                heap_rwtex2d(min(tbl_8, NULL_SLOT))[uint2(_4145, _4146)] = 0.0f.xxxx;
            }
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
