// 26319e68357cef57, pixel: a visibility-buffer-style material resolve
// (five render targets, SV_Barycentrics in the signature). What the
// values mean is not read here; the arithmetic is the translation's,
// which is the console's.
//
// The code: the translation decompiled in two steps (dxil-spirv, then
// SPIRV-Cross). No SPIR-V surgery was needed: this program has no
// first-lane reads, so dxil-spirv's ballot helper does not appear.
// Bindings restored as the translation makes them (README "Bindings"):
// user data b0 space0, 16 dwords, of which dwords 8, 9 and 10 are read
// as view tables' bases (through t252) and dword 14 as a byte offset
// into constant data; t252 and t253 space1; no immediate samplers
// (samplers come from the sampler heap); heap views typed as the
// translation's handles (ByteAddressBuffer, Texture2D<float4>,
// Texture2DArray<float4>, SamplerState). The signature is the
// translation's, register for register: SV_Position (register 0,
// noperspective), COLOR0 (1), COLOR1 (2), COLOR2 (3), TEXCOORD0 (4),
// TEXCOORD1 and TEXCOORD9 (5), TEXCOORD3 to TEXCOORD8 (6 to 11),
// TEXCOORD19 (12), TEXCOORD20 (13, nointerpolation), COLOR3 (14),
// SV_IsFrontFace (15, unread, redeclared), SV_Barycentrics (in the
// signature, never loaded by the translation either; redeclared, and
// the one signature difference: its Used flag reads NO here, YES in
// the translation); SV_Target0 to SV_Target4 (SV_Target4 xy).
//
// Changes from the translation, marked where they are:
// - the 19 reads of the t252 slot table, which name only 14 distinct
//   (table, offset) pairs, are read once each at the top of frag_main
//   (tbl_0 to tbl_13) and reused.
// - one t253 shift load read at five sites (ld_0, the shift of the
//   tbl_6 view) is read once beside them and reused. Two further
//   duplicate-load groups stay: hoisting them would duplicate nested
//   loads in their declarations. The table bases are user-data
//   dwords, the reads are pure, and an out-of-bounds
//   ByteAddressBuffer load returns 0, so reading each once,
//   unconditionally, changes nothing observable. The program writes
//   nothing but its render targets, so no aliasing assumption is
//   needed.
// - eight uint4 and six uint3 groups of consecutive scalar loads,
//   which SPIRV-Cross split from the translation's vector loads, are
//   single Load4/Load3 reads at the same byte addresses. Groups with
//   an undef component (_519) stay scalar.
//   Compiled: 121 rawBufferLoads against the translation's 116 (the
//   decompile's remaining split vector loads cost more than the
//   dedup saves; phase C alone was 130), heap handles 40 against 41.
//
// Visual-comparison round (Drake approved, eyeball gate): the zero-guarded
// multiplies are plain a * b (0 x inf/NaN is NaN again, not 0), and the
// manual quad derivatives (the two SampleGrad gradient pairs and the LOD
// group) are ddx()/ddy(). The quad-wide OR reduction and the
// QuadReadAcrossX/Y sum reductions stay exact, as do the divisions. There are no
// loops, no waterfall loops and no manual float-to-half conversions
// in this program.
//
// Not established:
// - The decompile is taken to compute what the translation computes
//   (dxil-spirv and SPIRV-Cross); the results were not compared with
//   the translation's or the console's by running either. The
//   compiled samples (14 + 4 level + 5 grad), output stores (19),
//   quad reads (26), quad ops (5), discards (7) and helper-lane
//   reads (2) match the translation's in number.
// - No pipeline was made of this file offline; the signature was
//   compared part for part with the translation's (registers, masks,
//   types, interpolation modes) and matches but for the barycentrics
//   Used flag above, and the resource bindings match. If the log
//   shows "host pipeline refused", that flag is the first suspect.

#include "view_heap_layout.hlsli"

static uint _519;

cbuffer UserData : register(b0, space0) { uint4 ud[4]; };

ByteAddressBuffer _24 : register(t252, space1);   // the tables' lists of view slots
ByteAddressBuffer _25 : register(t253, space1);   // per slot, the raw view's shift

ByteAddressBuffer heap_bab(uint i) { ByteAddressBuffer r = ResourceDescriptorHeap[i]; return r; }
Texture2D<float4> heap_tex2d(uint i) { Texture2D<float4> r = ResourceDescriptorHeap[i]; return r; }
Texture2DArray<float4> heap_tex2darray(uint i) { Texture2DArray<float4> r = ResourceDescriptorHeap[i]; return r; }
SamplerState heap_sampler(uint i) { SamplerState r = SamplerDescriptorHeap[i]; return r; }

static float4 gl_FragCoord;
static float4 COLOR;
static float4 COLOR_1;
static float4 COLOR_2;
static float4 TEXCOORD;
static float3 TEXCOORD_1;
static float TEXCOORD_9;
static float3 TEXCOORD_3;
static float3 TEXCOORD_4;
static float3 TEXCOORD_5;
static float3 TEXCOORD_6;
static float3 TEXCOORD_7;
static float3 TEXCOORD_8;
static float4 TEXCOORD_19;
static float4 TEXCOORD_20;
static float4 COLOR_3;
static float4 SV_Target = 0.0f.xxxx;
static float4 SV_Target_1 = 0.0f.xxxx;
static float4 SV_Target_2 = 0.0f.xxxx;
static float4 SV_Target_3 = 0.0f.xxxx;
static float2 SV_Target_4 = 0.0f.xx;

struct SPIRV_Cross_Input
{
    noperspective float4 gl_FragCoord : SV_Position;
    float4 COLOR : COLOR0;
    float4 COLOR_1 : COLOR1;
    float4 COLOR_2 : COLOR2;
    float4 TEXCOORD : TEXCOORD0;
    float3 TEXCOORD_1 : TEXCOORD1;
    float TEXCOORD_9 : TEXCOORD9;
    float3 TEXCOORD_3 : TEXCOORD3;
    float3 TEXCOORD_4 : TEXCOORD4;
    float3 TEXCOORD_5 : TEXCOORD5;
    float3 TEXCOORD_6 : TEXCOORD6;
    float3 TEXCOORD_7 : TEXCOORD7;
    float3 TEXCOORD_8 : TEXCOORD8;
    float4 TEXCOORD_19 : TEXCOORD19;
    nointerpolation float4 TEXCOORD_20 : TEXCOORD20;
    float4 COLOR_3 : COLOR3;
    nointerpolation bool SV_IsFrontFace : SV_IsFrontFace;
    float3 gl_BaryCoordEXT : SV_Barycentrics;
};

struct SPIRV_Cross_Output
{
    float4 SV_Target : SV_Target0;
    float4 SV_Target_1 : SV_Target1;
    float4 SV_Target_2 : SV_Target2;
    float4 SV_Target_3 : SV_Target3;
    float2 SV_Target_4 : SV_Target4;
};

float2 spvUnpackHalf2x16(uint value)
{
    return f16tof32(uint2(value & 0xffff, value >> 16));
}

void demote_cond(bool _4209)
{
    if (_4209)
    {
        discard;
    }
}

void frag_main()
{
    uint4 _80 = ud[2];
    uint _81 = _80.y;
    uint _82 = _80.x;
    uint tbl_0 = _24.Load(min((((_82 + 1760u) >> 5u) << 2u), 2147483584u));
    uint tbl_1 = _24.Load(min(((_81 >> 5u) << 2u), 2147483584u));
    uint tbl_2 = _24.Load(min((((_82 + 2752u) >> 5u) << 2u), 2147483584u));
    uint tbl_3 = _24.Load(min((((_81 + 64u) >> 5u) << 2u), 2147483584u));
    uint tbl_4 = _24.Load(min(((_80.z >> 5u) << 2u), 2147483584u));
    uint tbl_5 = _24.Load(min((((_82 + 2848u) >> 5u) << 2u), 2147483584u));
    uint tbl_6 = _24.Load(min((((_82 + 448u) >> 5u) << 2u), 2147483584u));
    uint tbl_7 = _24.Load(min((((_82 + 5056u) >> 5u) << 2u), 2147483584u));
    uint tbl_8 = _24.Load(min((((_82 + 1120u) >> 5u) << 2u), 2147483584u));
    uint tbl_9 = _24.Load(min((((_82 + 1632u) >> 5u) << 2u), 2147483584u));
    uint tbl_10 = _24.Load(min((((_81 + 256u) >> 5u) << 2u), 2147483584u));
    uint tbl_11 = _24.Load(min((((_82 + 1600u) >> 5u) << 2u), 2147483584u));
    uint tbl_12 = _24.Load(min((((_82 + 3136u) >> 5u) << 2u), 2147483584u));
    uint tbl_13 = _24.Load(min((((_81 + 160u) >> 5u) << 2u), 2147483584u));
    uint ld_0 = _25.Load(min((min((tbl_6), 2097151u) << 2u), 2147483584u));
    uint _96 = tbl_0;
    bool _99 = (_96 >> 31u) != 0u;
    uint _103 = min((_99 ? HEAP_VIEW_SLOT : _96), NULL_SLOT);
    uint _117 = _99 ? (_96 << 4u) : _25.Load(min((min(_96, 2097151u) << 2u), 2147483584u));
    uint _118 = 1520u + _117;
    uint _127 = heap_bab(_103).Load(min(((_118 < _117) ? 1520u : _118), 2147483584u));
    uint _135 = tbl_1;
    bool _137 = (_135 >> 31u) != 0u;
    uint _151 = _137 ? (_135 << 4u) : _25.Load(min((min(_135, 2097151u) << 2u), 2147483584u));
    uint _152 = 32u + _151;
    float _169 = float(((_127 + 9u) & 63u) & 255u);
    float _170 = mad(5.588237762451171875f, _169, gl_FragCoord.y);
    precise float _173 = 0.005837149918079376220703125f * _170;
    float _180 = frac(mad(0.067110560834407806396484375f, mad(5.588237762451171875f, _169, gl_FragCoord.x), _173));
    float _182 = (_180 >= 1.0f) ? 0.999999940395355224609375f : _180;
    precise float _187 = 52.98291778564453125f * _182;
    precise float _191 = 1.0f - TEXCOORD_20.x;
    float _193 = frac(_187);
    bool _198 = ((_193 >= 1.0f) ? 0.999999940395355224609375f : _193) > asfloat((heap_bab(min((_137 ? HEAP_VIEW_SLOT : _135), NULL_SLOT)).Load(min(((_152 < _151) ? 32u : _152), 2147483584u)) != 0u) ? asuint(_191) : asuint(TEXCOORD_20.x));
    bool _199 = !_198;
    bool _200 = IsHelperLane();
    uint _203 = uint(_199 && (!_200));
    uint4 _215 = ud[3];
    uint _216 = _215.z;
    uint _219 = asuint(TEXCOORD.y);
    uint _222 = asuint(TEXCOORD.w);
    uint _225 = asuint(TEXCOORD.x);
    uint _228 = asuint(TEXCOORD.z);
    uint _232 = asuint(TEXCOORD_8.x);
    uint _235 = asuint(TEXCOORD_8.y);
    uint _238 = asuint(TEXCOORD_8.z);
    uint _241 = asuint(TEXCOORD_7.x);
    uint _244 = asuint(TEXCOORD_7.y);
    uint _247 = asuint(TEXCOORD_7.z);
    uint _250 = asuint(TEXCOORD_6.x);
    uint _253 = asuint(TEXCOORD_6.y);
    uint _256 = asuint(TEXCOORD_6.z);
    uint _259 = asuint(TEXCOORD_5.x);
    uint _262 = asuint(TEXCOORD_5.y);
    uint _265 = asuint(TEXCOORD_5.z);
    uint _269 = asuint(TEXCOORD_20.z);
    uint _272 = asuint(TEXCOORD_20.w);
    if (((((_203 | QuadReadLaneAt(_203, 0u)) | QuadReadLaneAt(_203, 1u)) | QuadReadLaneAt(_203, 2u)) | QuadReadLaneAt(_203, 3u)) != 0u)
    {
        uint _318 = _216 + 8u;
        uint _320 = _216 + 12u;
        uint _322 = _216 + 16u;
        uint _324 = _216 + 20u;
        uint _326 = _216 + 24u;
        uint _328 = _216 + 28u;
        uint _330 = _216 + 32u;
        uint _331 = _216 + 36u;
        uint _333 = _216 + 40u;
        uint _335 = _216 + 44u;
        uint _346 = tbl_2;
        bool _348 = (_346 >> 31u) != 0u;
        uint _351 = min((_348 ? HEAP_VIEW_SLOT : _346), NULL_SLOT);
        uint _362 = _348 ? (_346 << 4u) : _25.Load(min((min(_346, 2097151u) << 2u), 2147483584u));
        uint _363 = _216 + _362;
        uint _372 = _318 + _362;
        uint _381 = _320 + _362;
        uint _390 = _322 + _362;
        uint _399 = _324 + _362;
        uint _408 = _326 + _362;
        uint _417 = _328 + _362;
        uint _426 = _330 + _362;
        uint _435 = _331 + _362;
        uint _444 = _333 + _362;
        uint _453 = _335 + _362;
        uint _471 = tbl_3;
        bool _473 = (_471 >> 31u) != 0u;
        uint _476 = min((_473 ? HEAP_VIEW_SLOT : _471), NULL_SLOT);
        uint _487 = _473 ? (_471 << 4u) : _25.Load(min((min(_471, 2097151u) << 2u), 2147483584u));
        uint _488 = 20u + _487;
        uint _496 = heap_bab(_476).Load(min(((_488 < _487) ? 20u : _488), 2147483584u));
        uint _504 = tbl_4;
        bool _506 = (_504 >> 31u) != 0u;
        uint _509 = _506 ? (_504 << 4u) : 0u;
        uint _510 = min((_506 ? HEAP_VIEW_SLOT : _504), NULL_SLOT);
        uint _516 = min((_509 + 272u), 2147483584u) >> 2u;
        float3 _525 = asfloat(uint3(heap_bab(_510).Load((_516) << 2u), _519, heap_bab(_510).Load((_516 + 2u) << 2u)));
        float _526 = _525.x;
        float _527 = _525.z;
        uint _530 = min((_509 + 32u), 2147483584u) >> 2u;
        float4 _543 = asfloat(heap_bab(_510).Load4((_530) << 2u));
        float _544 = _543.x;
        float _545 = _543.y;
        float _546 = _543.z;
        uint _552 = min((_509 + 48u), 2147483584u) >> 2u;
        float3 _562 = asfloat(heap_bab(_510).Load3((_552) << 2u));
        float _563 = _562.x;
        uint _570 = min((_509 + 144u), 2147483584u) >> 2u;
        float2 _578 = asfloat(uint2(heap_bab(_510).Load((_570) << 2u), heap_bab(_510).Load((_570 + 1u) << 2u)));
        float _581 = _578.y;
        uint _582 = heap_bab(_351).Load(min(((_381 < _362) ? _320 : _381), 2147483584u)) << 5u;
        uint _584 = heap_bab(_351).Load(min(((_390 < _362) ? _322 : _390), 2147483584u)) << 5u;
        uint _588 = (_496 * 48u) | 12u;
        uint _598 = tbl_5;
        bool _600 = (_598 >> 31u) != 0u;
        uint _603 = min((_600 ? HEAP_VIEW_SLOT : _598), NULL_SLOT);
        uint _614 = _600 ? (_598 << 4u) : _25.Load(min((min(_598, 2097151u) << 2u), 2147483584u));
        uint _615 = _588 + _614;
        uint _624 = _588 + 4u;
        uint _625 = _624 + _614;
        uint _637 = min((_509 + 80u), 2147483584u) >> 2u;
        float4 _650 = asfloat(heap_bab(_510).Load4((_637) << 2u));
        uint _658 = min((_509 + 96u), 2147483584u) >> 2u;
        float4 _671 = asfloat(heap_bab(_510).Load4((_658) << 2u));
        float _673 = _671.y;
        uint _680 = min((_509 + 112u), 2147483584u) >> 2u;
        float4 _690 = asfloat(uint4(heap_bab(_510).Load((_680) << 2u), heap_bab(_510).Load((_680 + 1u) << 2u), _519, heap_bab(_510).Load((_680 + 3u) << 2u)));
        uint _697 = min((_509 + 128u), 2147483584u) >> 2u;
        float4 _710 = asfloat(heap_bab(_510).Load4((_697) << 2u));
        uint _715 = heap_bab(_603).Load(min(((_615 < _614) ? _588 : _615), 2147483584u)) >> 16u;
        bool _716 = asuint(_562.z) == 1065353216u;
        float _718 = _650.w + (-1.0f);
        bool _720 = asuint(_671.w) == 1065353216u;
        uint _724 = min((_509 + 160u), 2147483584u) >> 2u;
        float4 _737 = asfloat(heap_bab(_510).Load4((_724) << 2u));
        float _739 = _737.y;
        uint _741 = asuint(_737.z);
        uint _746 = min((_509 + 176u), 2147483584u) >> 2u;
        float4 _759 = asfloat(heap_bab(_510).Load4((_746) << 2u));
        float _760 = _759.x;
        float _761 = _759.y;
        float _763 = _759.z;
        bool _766 = asuint(_578.x) == 1065353216u;
        precise float _773 = 1.0f - asfloat(_720 ? _219 : _222);
        precise float _775 = _690.x * asfloat(_720 ? _225 : _228);
        uint _783 = _716 ? _225 : _228;
        uint _784 = _716 ? _219 : _222;
        precise float _788 = (-0.0f) - _690.y;
        precise float _790 = _788 * _773;
        precise float _791 = _790 + 1.0f;
        float _796 = _710.w + (-1.0f);
        uint _912;
        if (asuint(_761) != 1065353216u)
        {
            _912 = _741;
        }
        else
        {
            bool _799 = (_546 < 0.0f) || (_546 > 0.0f);
            uint _854;
            if (_799)
            {
                _854 = _269;
            }
            else
            {
                uint _800 = 36u + _487;
                uint _4090;
                if (heap_bab(_476).Load(min(((_800 < _487) ? 36u : _800), 2147483584u)) != 0u)
                {
                    _4090 = _269;
                }
                else
                {
                    uint _810 = _715 << 5u;
                    uint _820 = tbl_6;
                    bool _822 = (_820 >> 31u) != 0u;
                    uint _836 = _822 ? (_820 << 4u) : ld_0;
                    uint _837 = _810 + _836;
                    float _848 = float((heap_bab(min((_822 ? HEAP_VIEW_SLOT : _820), NULL_SLOT)).Load(min(((_837 < _836) ? _810 : _837), 2147483584u)) >> 24u) & 255u);
                    precise float _849 = 0.0039215688593685626983642578125f * _848;
                    _4090 = asuint(_849);
                }
                _854 = _4090;
            }
            bool _856 = !(1.0f > asfloat(_854));
            uint _4089;
            if (_856 || _799)
            {
                _4089 = _856 ? _741 : _269;
            }
            else
            {
                uint _859 = 36u + _487;
                uint _4088;
                if (heap_bab(_476).Load(min(((_859 < _487) ? 36u : _859), 2147483584u)) != 0u)
                {
                    _4088 = _269;
                }
                else
                {
                    uint _869 = _715 << 5u;
                    uint _878 = tbl_6;
                    bool _880 = (_878 >> 31u) != 0u;
                    uint _894 = _880 ? (_878 << 4u) : ld_0;
                    uint _895 = _869 + _894;
                    float _906 = float((heap_bab(min((_880 ? HEAP_VIEW_SLOT : _878), NULL_SLOT)).Load(min(((_895 < _894) ? _869 : _895), 2147483584u)) >> 24u) & 255u);
                    precise float _907 = 0.0039215688593685626983642578125f * _906;
                    _4088 = asuint(_907);
                }
                _4089 = _4088;
            }
            _912 = _4089;
        }
        precise float _913 = _760 * _760;
        uint _914 = asuint(_913);
        float _935 = rcp((((981668463u | _914) & 2147483647u) == 0u) ? asfloat(981668463u & _914) : max(0.001000000047497451305389404296875f, _913));
        uint _944 = min(67u, 2047u);
        float4 _954 = heap_tex2d(min(min(((heap_bab(_351).Load(min(((_453 < _362) ? _335 : _453), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_944), float2(asfloat(_766 ? _225 : _228), asfloat(_766 ? _219 : _222)));
        float _957 = _954.y;
        bool _962 = (_546 < 0.0f) || (_546 > 0.0f);
        precise float _963 = 1.0f - _935;
        precise float _964 = _739 * _957;
        float _972 = mad(asfloat(_912), _954.z, mad(_737.w, _954.w, mad(_737.x, _954.x, _964)));
        precise float _974 = 1.0f - _972;
        float _979 = clamp(mad(asfloat(((_581 < 0.0f) || (_581 > 0.0f)) ? asuint(_974) : asuint(_972)), COLOR_1.x, COLOR_1.x), 0.0f, 1.0f);
        float _980 = mad(_963, _979, _935);
        uint _981 = asuint(_980);
        float _991 = rcp((((1008981770u | _981) & 2147483647u) == 0u) ? asfloat(1008981770u & _981) : max(0.00999999977648258209228515625f, _980));
        precise float _992 = _979 * _991;
        uint _1050;
        if (_962)
        {
            _1050 = _269;
        }
        else
        {
            uint _998 = 36u + _487;
            uint _4087;
            if (heap_bab(_476).Load(min(((_998 < _487) ? 36u : _998), 2147483584u)) != 0u)
            {
                _4087 = _269;
            }
            else
            {
                uint _1008 = _715 << 5u;
                uint _1017 = tbl_6;
                bool _1019 = (_1017 >> 31u) != 0u;
                uint _1033 = _1019 ? (_1017 << 4u) : ld_0;
                uint _1034 = _1008 + _1033;
                float _1045 = float((heap_bab(min((_1019 ? HEAP_VIEW_SLOT : _1017), NULL_SLOT)).Load(min(((_1034 < _1033) ? _1008 : _1034), 2147483584u)) >> 24u) & 255u);
                precise float _1046 = 0.0039215688593685626983642578125f * _1045;
                _4087 = asuint(_1046);
            }
            _1050 = _4087;
        }
        float _1051 = asfloat(_1050);
        precise float _1052 = 3.0f * _1051;
        float _1055 = _1052;
        precise float _1057 = _761 + _1051;
        uint _1059 = asuint(_763) | asuint(_1055);
        float _1069 = clamp(mad(clamp(_992, 0.0f, 1.0f), asfloat((1.0f > _1057) ? _1050 : asuint(((_1059 & 2147483647u) == 0u) ? asfloat(_1059) : min(_763, _1055))), _759.w), 0.0f, 1.0f);
        uint _1074 = min((_509 + 288u), 2147483584u) >> 2u;
        float2 _1081 = asfloat(uint2(heap_bab(_510).Load((_1074) << 2u), heap_bab(_510).Load((_1074 + 1u) << 2u)));
        float _1082 = _1081.x;
        bool _1086 = (_1082 < 0.0f) || (_1082 > 0.0f);
        uint _1106;
        if (_1086)
        {
            _1106 = asuint(_1069);
        }
        else
        {
            float4 _1097 = heap_tex2d(min(min((_584 >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(min(75u, 2047u)), float2(_775, _791));
            float _1099 = _1097.w;
            precise float _1100 = _1099 * _1069;
            _1106 = asuint(_1100);
        }
        float _1107 = asfloat(_1106);
        precise float _1108 = _1107 - COLOR_1.y;
        uint _1109 = asuint(_1108);
        uint _1114 = min((_509 + 352u), 2147483584u) >> 2u;
        float4 _1125 = asfloat(uint4(_519, heap_bab(_510).Load((_1114 + 1u) << 2u), heap_bab(_510).Load((_1114 + 2u) << 2u), heap_bab(_510).Load((_1114 + 3u) << 2u)));
        float _1126 = _1125.y;
        float _1127 = _1125.z;
        float _1128 = _1125.w;
        uint _1132 = min((_509 + 368u), 2147483584u) >> 2u;
        float4 _1145 = asfloat(heap_bab(_510).Load4((_1132) << 2u));
        float _1146 = _1145.x;
        uint _1152 = min(75u, 2047u);
        float _1155 = asfloat(_783);
        float _1156 = asfloat(_784);
        float4 _1158 = heap_tex2d(min(min(((heap_bab(_351).Load(min(((_363 < _362) ? _216 : _363), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_1152), float2(_1155, _1156));
        float _1160 = _1158.x;
        float _1161 = _1158.y;
        float _1162 = _1158.z;
        float _1163 = _1158.w;
        uint _1168 = min((_509 + 432u), 2147483584u) >> 2u;
        float4 _1179 = asfloat(uint4(_519, heap_bab(_510).Load((_1168 + 1u) << 2u), heap_bab(_510).Load((_1168 + 2u) << 2u), heap_bab(_510).Load((_1168 + 3u) << 2u)));
        float _1180 = _1179.y;
        float _1181 = _1179.z;
        float _1182 = _1179.w;
        uint _1185 = min((_509 + 448u), 2147483584u) >> 2u;
        float4 _1198 = asfloat(heap_bab(_510).Load4((_1185) << 2u));
        float _1199 = _1198.x;
        bool _1206 = 0.0f != _1163;
        uint _1782;
        uint _1783;
        uint _1784;
        uint _1785;
        uint _1786;
        uint _1787;
        uint _1788;
        uint _1789;
        uint _1790;
        uint _1791;
        uint _1792;
        uint _1793;
        uint _1794;
        if (_1206 ? false : true)
        {
            _1782 = 0u;
            _1783 = 0u;
            _1784 = 0u;
            _1785 = 0u;
            _1786 = 0u;
            _1787 = 0u;
            _1788 = 0u;
            _1789 = 0u;
            _1790 = 0u;
            _1791 = 0u;
            _1792 = 0u;
            _1793 = 0u;
            _1794 = 0u;
        }
        else
        {
            float _1212 = COLOR_2.x - COLOR.x;
            float _1213 = COLOR_2.y - COLOR.y;
            float _1214 = COLOR_2.z - COLOR.z;
            float _1217 = asfloat(((0.100000001490116119384765625f > _718) && _1206) ? 0u : 1065353216u);
            float _1220 = (-0.0f) - _1162;
            float4 _1228 = heap_tex2d(min(min(((heap_bab(_351).Load(min(((_408 < _362) ? _326 : _408), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_1152), float2(_1155, _1156));
            float _1230 = _1228.x;
            float _1231 = _1228.y;
            float4 _1238 = heap_tex2d(min(min(((heap_bab(_351).Load(min(((_417 < _362) ? _328 : _417), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_944), float2(_1155, _1156));
            float _1240 = _1238.x;
            float _1241 = _1238.y;
            float _1242 = _1238.z;
            float4 _1250 = heap_tex2d(min(min(((heap_bab(_351).Load(min(((_435 < _362) ? _331 : _435), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_944), float2(_1155, _1156));
            float _1255 = _1145.y;
            float _1258 = _1145.w;
            precise float _1261 = 1.0f - _1238.w;
            float _1263 = (-0.0f) - _1161;
            precise float _1265 = 16.0f * _1241;
            float _1269 = (-0.0f) - _526;
            float _1270 = _1269 * _1261;
            float _1271 = _1270 + 1.0f;
            float _1273 = (-0.0f) - _1160;
            precise float _1275 = _1261 - _526;
            float _1277 = _562.y * _1271;
            precise float _1278 = clamp(_1275, 0.0f, 1.0f) + _650.z;
            uint _1323;
            uint _1324;
            if (asuint(_1258) == 0u)
            {
                _1323 = _784;
                _1324 = _783;
            }
            else
            {
                precise float _1287 = 0.002777777612209320068359375f * _1258;
                precise float _1292 = (-0.0f) - trunc(_1287);
                float _1293 = mad(0.002777777612209320068359375f, _1258, _1292);
                precise float _1295 = _1293 - round(_1293);
                float _1297 = (_1293 == 0.0f) ? _1293 : _1295;
                precise float _1298 = _1297 * 6.283185482025146484375f;
                float _1301 = abs(_1297);
                float _1304 = (_1301 == 0.5f) ? 0.0f : sin(_1298);
                float _1308 = (_1301 == 0.25f) ? 0.0f : cos(_1298);
                precise float _1309 = _1304 * _1155;
                bool _1310 = _1304 == 0.0f;
                precise float _1314 = _1304 * _1156;
                precise float _1320 = (-0.0f) - (_1314);
                _1323 = asuint(mad(_1308, _1156, _1309));
                _1324 = asuint(mad(_1308, _1155, _1320));
            }
            uint _1570;
            uint _1571;
            uint _1572;
            if ((24.0f == _1128) && (24.0f == _1127))
            {
                _1570 = 0u;
                _1571 = 0u;
                _1572 = 1056964608u;
            }
            else
            {
                precise float _1330 = _1146 - _1240;
                precise float _1331 = _1127 * TEXCOORD_9;
                bool _1333 = TEXCOORD_9 == 0.0f;
                float _1335 = _1331;
                precise float _1336 = _1128 * TEXCOORD_9;
                float _1339 = _1336;
                float _1344 = mad(asfloat(((_1146 < 0.0f) && _1206) ? 0u : 1065353216u), _1330, _1240);
                uint _1381;
                if (_1255 >= 0.0f)
                {
                    _1381 = asuint(_1255);
                }
                else
                {
                    uint _1350 = min((_509 + 416u), 2147483584u) >> 2u;
                    float3 _1360 = asfloat(heap_bab(_510).Load3((_1350) << 2u));
                    uint _1367 = (uint(_1265) << 1u) & 31u;
                    _1381 = asuint(float((((((asuint(_1360.y) >> _1367) & 3u) << 2u) | ((asuint(_1360.x) >> _1367) & 3u)) | (((asuint(_1360.z) >> _1367) & 3u) << 4u)) & 255u));
                }
                float _1385 = asfloat(_1324);
                precise float _1386 = _1335 * _1385;
                float _1390 = _1386;
                uint _1391 = asuint(_1390);
                float _1392 = asfloat(_1323);
                precise float _1393 = _1339 * _1392;
                float _1397 = _1393;
                uint _1398 = asuint(_1397);
                float _1399 = round(trunc(asfloat(_1381)));
                uint _1541;
                uint _1542;
                uint _1543;
                if (_1145.z == 0.0f)
                {
                    float4 _1533 = heap_tex2darray(min(min((_582 >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_1152), float3(_1390, _1397, _1399));
                    _1541 = asuint(_1533.x);
                    _1542 = asuint(_1533.y);
                    _1543 = asuint(_1533.z);
                }
                else
                {
                    precise float _1400 = 0.0199999995529651641845703125f * _1390;
                    precise float _1404 = 0.0199999995529651641845703125f * _1397;
                    float4 _1428 = heap_tex2darray(min(tbl_7, NULL_SLOT)).SampleLevel(heap_sampler(min(66u, 2047u)), float3(_1400, _1404, 0.0f), 0.0f);
                    float _1430 = _1428.x;
                    precise float _1435 = ddx(_1390);
                    precise float _1439 = ddx(_1397);
                    precise float _1442 = ddy(_1390);
                    precise float _1445 = ddy(_1397);
                    precise float _1446 = 8.0f * _1430;
                    float _1449 = _1446;
                    float _1450 = frac(_1449);
                    float _1453 = floor(_1449);
                    precise float _1454 = 0.47746479511260986328125f * _1453;
                    precise float _1458 = 1.0f + _1453;
                    precise float _1460 = (-0.0f) - trunc(_1454);
                    float _1461 = mad(0.47746479511260986328125f, _1453, _1460);
                    precise float _1462 = 0.47746479511260986328125f * _1458;
                    precise float _1466 = _1461 - round(_1461);
                    float _1468 = (_1461 == 0.0f) ? _1461 : _1466;
                    precise float _1469 = _1468 * 6.283185482025146484375f;
                    float _1473 = (abs(_1468) == 0.5f) ? 0.0f : sin(_1469);
                    precise float _1475 = (-0.0f) - trunc(_1462);
                    float _1476 = mad(0.47746479511260986328125f, _1458, _1475);
                    precise float _1478 = _1476 - round(_1476);
                    float _1480 = (_1476 == 0.0f) ? _1476 : _1478;
                    precise float _1481 = _1480 * 6.283185482025146484375f;
                    float _1485 = (abs(_1480) == 0.5f) ? 0.0f : sin(_1481);
                    precise float _1486 = _1473 + _1390;
                    precise float _1487 = _1473 + _1397;
                    uint _1490 = min(min((_582 >> 5u), TITLE_LIMIT), NULL_SLOT);
                    float4 _1494 = heap_tex2darray(_1490).SampleGrad(heap_sampler(_1152), float3(_1486, _1487, _1399), float2(_1435, _1439), float2(_1442, _1445));
                    float _1498 = _1494.x;
                    float _1499 = _1494.y;
                    float _1500 = _1494.z;
                    precise float _1501 = _1485 + _1390;
                    precise float _1502 = _1485 + _1397;
                    float4 _1503 = heap_tex2darray(_1490).SampleGrad(heap_sampler(_1152), float3(_1501, _1502, _1399), float2(_1435, _1439), float2(_1442, _1445));
                    float _1507 = _1503.x;
                    float _1508 = _1503.y;
                    float _1509 = _1503.z;
                    precise float _1510 = _1498 + _1500;
                    precise float _1511 = _1510 + _1499;
                    precise float _1512 = _1509 - _1500;
                    precise float _1513 = _1511 - _1509;
                    precise float _1514 = _1513 - _1507;
                    precise float _1515 = _1514 - _1508;
                    precise float _1516 = _1507 - _1498;
                    float _1519 = clamp(mad(-0.100000001490116119384765625f, _1515, (_1450 >= 1.0f) ? 0.999999940395355224609375f : _1450), 0.0f, 1.0f);
                    precise float _1520 = _1508 - _1499;
                    _1541 = asuint(mad(_1516, _1519, _1498));
                    _1542 = asuint(mad(_1520, _1519, _1499));
                    _1543 = asuint(mad(_1512, _1519, _1500));
                }
                float _1545 = mad(asfloat(_1541), 2.0f, -1.0f);
                precise float _1548 = (-0.5f) + asfloat(_1543);
                precise float _1550 = _1126 * _1344;
                float _1554 = _1550;
                float _1556 = mad(asfloat(_1542), 2.0f, -1.0f);
                precise float _1559 = _1554 * _1545;
                bool _1560 = _1554 == 0.0f;
                precise float _1565 = _1554 * _1556;
                _1570 = asuint(_1565);
                _1571 = asuint(_1559);
                _1572 = asuint(mad(_1548, _1344, 0.5f));
            }
            float _1574 = mad(_1231, 2.0f, -1.0f);
            precise float _1576 = TEXCOORD_3.y * TEXCOORD_3.y;
            float _1577 = asfloat(_1570);
            precise float _1578 = _1574 * _1577;
            precise float _1583 = (-0.5f) + _1231;
            precise float _1584 = (-0.5f) + _1230;
            float _1585 = _1242 + _1242;
            float _1587 = asfloat(_1571);
            precise float _1588 = (-0.0f) - _1587;
            precise float _1589 = (-0.0f) - (_1578);
            float _1592 = asfloat(_1572);
            precise float _1593 = _1592 * (-2.0f);
            precise float _1595 = _1593 + 1.0f;
            precise float _1598 = 2.0f + mad(mad(_1230, 2.0f, -1.0f), _1588, _1589);
            float _1599 = 1.0f - _1242;
            float _1600 = _1599 * 2.0f;
            float _1601 = (-0.0f) - _1585;
            float _1603 = 1.0f - _1592;
            float _1606 = mad(_1583, _1598, _1577);
            float _1608 = mad(_1584, _1598, _1587);
            float _1610 = rsqrt(mad(TEXCOORD_3.z, TEXCOORD_3.z, mad(TEXCOORD_3.x, TEXCOORD_3.x, _1576)));
            precise float _1623 = (-0.0f) - _1606;
            precise float _1625 = _563 * _1606;
            bool _1626 = _563 == 0.0f;
            uint _1634 = min((_509 + 384u), 2147483584u) >> 2u;
            float3 _1642 = asfloat(uint3(_519, heap_bab(_510).Load((_1634 + 1u) << 2u), heap_bab(_510).Load((_1634 + 2u) << 2u)));
            precise float _1654 = _563 * _1608;
            precise float _1660 = (-0.0f) - _1608;
            float _1661 = mad(_1660, _1608, mad(_1623, _1606, 1.0f));
            uint _1662 = asuint(_1661);
            bool _1663 = ((_563 < 1.0f) || (_563 > 1.0f)) && _1206;
            precise float _1665 = TEXCOORD_3.y * _1610;
            bool _1667 = _1610 == 0.0f;
            float _1669 = _1665;
            precise float _1671 = TEXCOORD_3.x * _1610;
            float _1684 = asfloat(_1663 ? asuint(_1625) : asuint(_1606));
            float _1685 = asfloat(_716 ? _253 : _235);
            precise float _1686 = _1684 * _1685;
            bool _1687 = _1684 == 0.0f;
            precise float _1691 = TEXCOORD_3.z * _1610;
            float _1695 = asfloat(_716 ? _250 : _232);
            precise float _1696 = _1684 * _1695;
            float _1700 = asfloat(_716 ? _256 : _238);
            precise float _1701 = _1684 * _1700;
            float _1705 = sqrt((((953267991u | _1662) & 2147483647u) == 0u) ? asfloat(953267991u & _1662) : max(9.9999997473787516355514526367188e-05f, _1661));
            float _1706 = asfloat(_1663 ? asuint(_1654) : asuint(_1608));
            float _1709 = (-0.0f) - _1600;
            float _1715 = 0.4941176474094390869140625f + _650.x;
            float _1718 = clamp(mad(_1592, 2.0f, -1.0f), 0.0f, 1.0f);
            float _1720 = (-0.0f) - _1242;
            float _1722 = (-0.4941176474094390869140625f) + _1242;
            float _1724 = mad(_1705, TEXCOORD_4.y, mad(_1706, asfloat(_716 ? _262 : _244), _1686));
            float _1725 = mad(_1705, TEXCOORD_4.x, mad(_1706, asfloat(_716 ? _259 : _241), _1696));
            float _1726 = mad(_1705, TEXCOORD_4.z, mad(_1706, asfloat(_716 ? _265 : _247), _1701));
            precise float _1729 = 0.5f * _1718;
            precise float _1732 = _1724 * _1724;
            precise float _1733 = _650.y + 1.0f;
            float _1736 = clamp(mad(_1729, _1642.z, mad(_1642.y, clamp(_1595, 0.0f, 1.0f), _1250.y)), 0.0f, 1.0f);
            precise float _1740 = (-0.0f) - _1736;
            float _1741 = mad(_1736, _1733, _1740);
            float _1743 = rsqrt(mad(_1726, _1726, mad(_1725, _1725, _1732)));
            precise float _1744 = _1724 * _1743;
            bool _1746 = _1743 == 0.0f;
            float _1748 = _1744;
            precise float _1750 = _1725 * _1743;
            float _1753 = _1750;
            precise float _1755 = _1726 * _1743;
            float _1758 = _1755;
            precise float _1760 = _1748 * _1669;
            precise float _1765 = (-0.0f) - (_1671);
            precise float _1766 = (-0.0f) - (_1760);
            precise float _1768 = (-0.0f) - _1758;
            precise float _1770 = 1.0f - mad(_1768, _1691, mad(_1753, _1765, _1766));
            float _1771 = clamp(_1770, 0.0f, 1.0f);
            precise float _1772 = _1771 * _1771;
            precise float _1773 = _1772 * _1772;
            precise float _1774 = _1772 * _1741;
            precise float _1779 = _1773 * _1773;
            _1782 = asuint(_1250.x);
            _1783 = asuint(mad(_1779, _1774, _1736));
            _1784 = asuint(mad(_1277, mad(_1162, mad(_1217, _1214, COLOR.z), _1220), _1162));
            _1785 = asuint(mad(_1277, mad(_1161, mad(_1217, _1213, COLOR.y), _1263), _1161));
            _1786 = asuint(mad(_1277, mad(_1160, mad(_1217, _1212, COLOR.x), _1273), _1160));
            _1787 = asuint(clamp(_1278, 0.0f, 1.0f));
            _1788 = asuint(_1748);
            _1789 = asuint(_1753);
            _1790 = asuint(_1758);
            _1791 = asuint(_543.w);
            _1792 = asuint(mad(asfloat(uint4(_519, _519, _519, heap_bab(_510).Load(((min((_509 + 64u), 2147483584u) >> 2u) + 3u) << 2u))).w, mad(asfloat(uint4(_519, _519, _519, heap_bab(_510).Load(((min((_509 + 400u), 2147483584u) >> 2u) + 3u) << 2u))).w, mad(mad(_1709, _1603, mad(_1601, _1592, 1.0f)), asfloat(((0.5f > _1242) && _1206) ? 0u : 1065353216u), mad(_1585, _1592, _1720)), _1722), _1715));
            _1793 = asuint(_1271);
            _1794 = _1572;
        }
        float4 _1802 = heap_tex2d(min(min((_584 >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_1152), float2(_775, _791));
        float _1804 = _1802.x;
        float _1805 = _1802.y;
        float _1806 = _1802.z;
        bool _1813 = 0.0f != asfloat(((_1081.y != 0.0f) || (_1086 ? false : true)) ? asuint(_1802.w) : asuint(_1163));
        uint _2470;
        uint _2471;
        uint _2472;
        uint _2473;
        uint _2474;
        uint _2475;
        uint _2476;
        uint _2477;
        uint _2478;
        uint _2479;
        uint _2480;
        uint _2481;
        if (_1813 ? false : true)
        {
            _2470 = _1782;
            _2471 = _1783;
            _2472 = _1784;
            _2473 = _1785;
            _2474 = _1786;
            _2475 = _1787;
            _2476 = _1788;
            _2477 = _1789;
            _2478 = _1790;
            _2479 = _1791;
            _2480 = _1792;
            _2481 = _1793;
        }
        else
        {
            float _1816 = COLOR_2.x - COLOR.x;
            float _1817 = COLOR_2.y - COLOR.y;
            float _1818 = COLOR_2.z - COLOR.z;
            float _1821 = asfloat(((0.100000001490116119384765625f > _796) && _1813) ? 0u : 1065353216u);
            float _1825 = (-0.0f) - _1804;
            float _1826 = mad(_1804, mad(_1821, _1816, COLOR.x), _1825);
            float _1827 = (-0.0f) - _1805;
            float _1828 = mad(_1805, mad(_1821, _1817, COLOR.y), _1827);
            float4 _1835 = heap_tex2d(min(min(((heap_bab(_351).Load(min(((_444 < _362) ? _333 : _444), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_1152), float2(_775, _791));
            float _1837 = _1835.x;
            float _1838 = _1835.y;
            float4 _1845 = heap_tex2d(min(min(((heap_bab(_351).Load(min(((_399 < _362) ? _324 : _399), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_944), float2(_775, _791));
            float _1847 = _1845.x;
            float _1848 = _1845.y;
            float _1849 = _1845.z;
            float4 _1857 = heap_tex2d(min(min(((heap_bab(_351).Load(min(((_372 < _362) ? _318 : _372), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_944), float2(_775, _791));
            float _1861 = _1198.y;
            float _1864 = _1198.w;
            uint _1869 = min((_509 + 464u), 2147483584u) >> 2u;
            float3 _1879 = asfloat(heap_bab(_510).Load3((_1869) << 2u));
            precise float _1884 = 1.0f - _1845.w;
            float _1885 = (-0.0f) - _526;
            float _1886 = _1885 * _1884;
            float _1887 = _1886 + 1.0f;
            precise float _1888 = _1884 - _526;
            float _1890 = (-0.0f) - _1806;
            float _1891 = mad(_1806, mad(_1821, _1818, COLOR.z), _1890);
            float _1892 = _671.z * _1887;
            precise float _1893 = clamp(_1888, 0.0f, 1.0f) + _710.z;
            float _1895 = _1892 * _1826;
            bool _1896 = _1892 == 0.0f;
            float _1900 = _1892 * _1828;
            float _1904 = _1892 * _1891;
            precise float _1908 = 16.0f * _1848;
            uint _1943;
            uint _1944;
            if (asuint(_1864) == 0u)
            {
                _1943 = asuint(_791);
                _1944 = asuint(_775);
            }
            else
            {
                precise float _1911 = 0.002777777612209320068359375f * _1864;
                precise float _1915 = (-0.0f) - trunc(_1911);
                float _1916 = mad(0.002777777612209320068359375f, _1864, _1915);
                precise float _1918 = _1916 - round(_1916);
                float _1920 = (_1916 == 0.0f) ? _1916 : _1918;
                precise float _1921 = _1920 * 6.283185482025146484375f;
                float _1923 = abs(_1920);
                float _1925 = (_1923 == 0.5f) ? 0.0f : sin(_1921);
                float _1928 = (_1923 == 0.25f) ? 0.0f : cos(_1921);
                precise float _1929 = _1925 * _775;
                bool _1930 = _1925 == 0.0f;
                precise float _1934 = _1925 * _791;
                precise float _1940 = (-0.0f) - (_1934);
                _1943 = asuint(mad(_1928, _791, _1929));
                _1944 = asuint(mad(_1928, _775, _1940));
            }
            uint _2179;
            uint _2180;
            uint _2181;
            if ((24.0f == _1182) && (24.0f == _1181))
            {
                _2179 = 1056964608u;
                _2180 = 0u;
                _2181 = 0u;
            }
            else
            {
                precise float _1949 = _1199 - _1847;
                precise float _1950 = _1181 * TEXCOORD_9;
                bool _1952 = TEXCOORD_9 == 0.0f;
                float _1954 = _1950;
                precise float _1955 = _1182 * TEXCOORD_9;
                float _1958 = _1955;
                float _1963 = mad(asfloat(((_1199 < 0.0f) && _1813) ? 0u : 1065353216u), _1949, _1847);
                uint _2000;
                if (_1861 >= 0.0f)
                {
                    _2000 = asuint(_1861);
                }
                else
                {
                    uint _1969 = min((_509 + 496u), 2147483584u) >> 2u;
                    float3 _1979 = asfloat(heap_bab(_510).Load3((_1969) << 2u));
                    uint _1986 = (uint(_1908) << 1u) & 31u;
                    _2000 = asuint(float((((((asuint(_1979.y) >> _1986) & 3u) << 2u) | ((asuint(_1979.x) >> _1986) & 3u)) | (((asuint(_1979.z) >> _1986) & 3u) << 4u)) & 255u));
                }
                float _2004 = asfloat(_1944);
                precise float _2005 = _1954 * _2004;
                float _2009 = _2005;
                uint _2010 = asuint(_2009);
                float _2011 = asfloat(_1943);
                precise float _2012 = _1958 * _2011;
                float _2016 = _2012;
                uint _2017 = asuint(_2016);
                float _2018 = round(trunc(asfloat(_2000)));
                uint _2152;
                uint _2153;
                uint _2154;
                if (_1198.z == 0.0f)
                {
                    float4 _2144 = heap_tex2darray(min(min((_582 >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_1152), float3(_2009, _2016, _2018));
                    _2152 = asuint(_2144.x);
                    _2153 = asuint(_2144.y);
                    _2154 = asuint(_2144.z);
                }
                else
                {
                    precise float _2019 = 0.0199999995529651641845703125f * _2009;
                    precise float _2022 = 0.0199999995529651641845703125f * _2016;
                    float4 _2043 = heap_tex2darray(min(tbl_7, NULL_SLOT)).SampleLevel(heap_sampler(min(66u, 2047u)), float3(_2019, _2022, 0.0f), 0.0f);
                    float _2045 = _2043.x;
                    precise float _2050 = ddy(_2009);
                    precise float _2052 = ddx(_2009);
                    precise float _2057 = ddx(_2016);
                    precise float _2059 = ddy(_2016);
                    precise float _2060 = 8.0f * _2045;
                    float _2062 = _2060;
                    float _2063 = frac(_2062);
                    float _2066 = floor(_2062);
                    precise float _2067 = 0.47746479511260986328125f * _2066;
                    precise float _2070 = 1.0f + _2066;
                    precise float _2072 = (-0.0f) - trunc(_2067);
                    float _2073 = mad(0.47746479511260986328125f, _2066, _2072);
                    precise float _2074 = 0.47746479511260986328125f * _2070;
                    precise float _2078 = _2073 - round(_2073);
                    float _2080 = (_2073 == 0.0f) ? _2073 : _2078;
                    precise float _2081 = _2080 * 6.283185482025146484375f;
                    float _2085 = (abs(_2080) == 0.5f) ? 0.0f : sin(_2081);
                    precise float _2087 = (-0.0f) - trunc(_2074);
                    float _2088 = mad(0.47746479511260986328125f, _2070, _2087);
                    precise float _2090 = _2088 - round(_2088);
                    float _2092 = (_2088 == 0.0f) ? _2088 : _2090;
                    precise float _2093 = _2092 * 6.283185482025146484375f;
                    float _2097 = (abs(_2092) == 0.5f) ? 0.0f : sin(_2093);
                    precise float _2098 = _2085 + _2009;
                    precise float _2099 = _2085 + _2016;
                    uint _2102 = min(min((_582 >> 5u), TITLE_LIMIT), NULL_SLOT);
                    float4 _2106 = heap_tex2darray(_2102).SampleGrad(heap_sampler(_1152), float3(_2098, _2099, _2018), float2(_2052, _2057), float2(_2050, _2059));
                    float _2110 = _2106.x;
                    float _2111 = _2106.y;
                    float _2112 = _2106.z;
                    precise float _2113 = _2097 + _2009;
                    precise float _2114 = _2097 + _2016;
                    float4 _2115 = heap_tex2darray(_2102).SampleGrad(heap_sampler(_1152), float3(_2113, _2114, _2018), float2(_2052, _2057), float2(_2050, _2059));
                    float _2119 = _2115.x;
                    float _2120 = _2115.y;
                    float _2121 = _2115.z;
                    precise float _2122 = _2110 + _2112;
                    precise float _2123 = _2122 + _2111;
                    precise float _2124 = _2120 - _2111;
                    precise float _2125 = _2123 - _2121;
                    precise float _2126 = _2121 - _2112;
                    precise float _2127 = _2125 - _2119;
                    precise float _2128 = _2127 - _2120;
                    float _2130 = clamp(mad(-0.100000001490116119384765625f, _2128, (_2063 >= 1.0f) ? 0.999999940395355224609375f : _2063), 0.0f, 1.0f);
                    precise float _2131 = _2119 - _2110;
                    _2152 = asuint(mad(_2131, _2130, _2110));
                    _2153 = asuint(mad(_2124, _2130, _2111));
                    _2154 = asuint(mad(_2126, _2130, _2112));
                }
                precise float _2156 = (-0.5f) + asfloat(_2154);
                float _2158 = mad(asfloat(_2152), 2.0f, -1.0f);
                precise float _2159 = _1180 * _1963;
                float _2163 = _2159;
                float _2165 = mad(asfloat(_2153), 2.0f, -1.0f);
                precise float _2168 = _2163 * _2158;
                bool _2169 = _2163 == 0.0f;
                precise float _2174 = _2163 * _2165;
                _2179 = asuint(mad(_2156, _1963, 0.5f));
                _2180 = asuint(_2174);
                _2181 = asuint(_2168);
            }
            float _2182 = mad(_1838, 2.0f, -1.0f);
            precise float _2184 = (-0.5f) + _1837;
            float _2185 = asfloat(_2180);
            precise float _2186 = _2182 * _2185;
            float _2191 = asfloat(_2179);
            precise float _2192 = _2191 * (-2.0f);
            precise float _2193 = _2192 + 1.0f;
            float _2195 = asfloat(_1786);
            float _2196 = _1804 - _2195;
            float _2197 = asfloat(_1785);
            float _2198 = _1805 - _2197;
            float _2199 = asfloat(_1784);
            float _2200 = _1806 - _2199;
            float _2201 = asfloat(_2181);
            precise float _2202 = (-0.0f) - _2201;
            precise float _2203 = (-0.0f) - (_2186);
            precise float _2205 = (-0.5f) + _1838;
            float _2206 = _2196 + (_1895);
            float _2207 = _2198 + (_1900);
            float _2208 = _2200 + (_1904);
            precise float _2209 = 2.0f + mad(mad(_1837, 2.0f, -1.0f), _2202, _2203);
            float _2210 = mad(_2206, _1107, _2195);
            float _2211 = mad(_2207, _1107, _2197);
            float _2212 = mad(_2208, _1107, _2199);
            float _2213 = mad(_2205, _2209, _2185);
            float _2215 = mad(_2184, _2209, _2201);
            float _2222 = asfloat(heap_bab(_510).Load(min((_509 + 384u), 2147483584u)));
            precise float _2236 = (-0.0f) - _2213;
            precise float _2238 = _673 * _2213;
            bool _2239 = _673 == 0.0f;
            precise float _2244 = _673 * _2215;
            float _2249 = asfloat(_1791);
            float _2250 = _671.x - _2249;
            precise float _2251 = (-0.0f) - _2215;
            float _2252 = mad(_2251, _2215, mad(_2236, _2213, 1.0f));
            uint _2253 = asuint(_2252);
            bool _2254 = ((_673 < 1.0f) || (_673 > 1.0f)) && _1813;
            float _2267 = asfloat(_2254 ? asuint(_2238) : asuint(_2213));
            float _2268 = asfloat(_720 ? _253 : _235);
            precise float _2269 = _2267 * _2268;
            bool _2270 = _2267 == 0.0f;
            float _2274 = sqrt((((953267991u | _2253) & 2147483647u) == 0u) ? asfloat(953267991u & _2253) : max(9.9999997473787516355514526367188e-05f, _2252));
            float _2275 = asfloat(_2254 ? asuint(_2244) : asuint(_2215));
            float _2278 = asfloat(_720 ? _250 : _232);
            precise float _2279 = _2267 * _2278;
            precise float _2283 = TEXCOORD_3.y * TEXCOORD_3.y;
            float _2286 = asfloat(_720 ? _256 : _238);
            precise float _2287 = _2267 * _2286;
            float _2292 = mad(_2274, TEXCOORD_4.y, mad(_2275, asfloat(_720 ? _262 : _244), _2269));
            float _2293 = mad(_2274, TEXCOORD_4.x, mad(_2275, asfloat(_720 ? _259 : _241), _2279));
            precise float _2297 = _2292 * _2292;
            float _2298 = mad(_2274, TEXCOORD_4.z, mad(_2275, asfloat(_720 ? _265 : _247), _2287));
            float _2299 = rsqrt(mad(TEXCOORD_3.z, TEXCOORD_3.z, mad(TEXCOORD_3.x, TEXCOORD_3.x, _2283)));
            precise float _2302 = TEXCOORD_3.y * _2299;
            bool _2304 = _2299 == 0.0f;
            float _2306 = _2302;
            float _2307 = rsqrt(mad(_2298, _2298, mad(_2293, _2293, _2297)));
            precise float _2308 = TEXCOORD_3.x * _2299;
            precise float _2312 = TEXCOORD_3.z * _2299;
            precise float _2316 = _2292 * _2307;
            bool _2318 = _2307 == 0.0f;
            float _2320 = _2316;
            precise float _2321 = _2293 * _2307;
            float _2325 = asfloat(_1788);
            precise float _2326 = (-0.0f) - _2325;
            float _2328 = asfloat(_1789);
            precise float _2329 = (-0.0f) - _2328;
            precise float _2331 = _2320 * _2306;
            precise float _2336 = _2298 * _2307;
            float _2340 = asfloat((COLOR_1.y < _1107) ? _1109 : asuint(((_1109 & 2147483647u) == 0u) ? 0.0f : max(0.0f, _1108)));
            float _2341 = mad(mad(_2292, _2307, _2326), _2340, _2325);
            float _2342 = asfloat(_1790);
            precise float _2343 = (-0.0f) - _2342;
            float _2345 = mad(mad(_2293, _2307, _2329), _2340, _2328);
            precise float _2346 = (-0.0f) - (_2308);
            precise float _2347 = (-0.0f) - (_2331);
            float _2350 = clamp(mad(_2191, 2.0f, -1.0f), 0.0f, 1.0f);
            float _2351 = _1849 + _1849;
            precise float _2352 = _2341 * _2341;
            float _2353 = mad(mad(_2298, _2307, _2343), _2340, _2342);
            precise float _2354 = (-0.0f) - (_2336);
            precise float _2357 = 0.5f * _2350;
            float _2360 = (-0.0f) - _2351;
            float _2362 = asfloat(_1794);
            precise float _2368 = 1.0f - mad(_2354, _2312, mad(_2321, _2346, _2347));
            float _2369 = clamp(_2368, 0.0f, 1.0f);
            float _2370 = 1.0f - _2191;
            float _2371 = 1.0f - _1849;
            float _2372 = _2371 * 2.0f;
            float _2374 = (-0.0f) - _1849;
            float _2377 = clamp(mad(_2357, _1879.z, mad(_1879.y, clamp(_2193, 0.0f, 1.0f), _1857.y)), 0.0f, 1.0f);
            float _2378 = mad(clamp(((_1794 & 2147483647u) == 0u) ? _2362 : max(_2362, _2362), 0.0f, 1.0f), 2.0f, -1.0f);
            float _2381 = (-0.0f) - _2372;
            precise float _2383 = _2369 * _2369;
            precise float _2389 = _710.y + 1.0f;
            float _2393 = (-0.4941176474094390869140625f) + _1849;
            float _2394 = 0.4941176474094390869140625f + _710.x;
            precise float _2395 = (-0.0f) - _2377;
            float _2396 = mad(_2377, _2389, _2395);
            float _2397 = _2222 * _2378;
            precise float _2403 = _2383 * _2383;
            float _2404 = rsqrt(mad(_2353, _2353, mad(_2345, _2345, _2352)));
            float _2406 = asfloat(_1792);
            float _2407 = _2394 - _2406;
            float _2408 = (-0.0f) - (_2397);
            precise float _2411 = _2383 * _2396;
            float _2416 = asfloat(_1783);
            precise float _2417 = _2377 - _2416;
            precise float _2418 = _2403 * _2403;
            float _2419 = asfloat(_1782);
            float _2420 = _1857.x - _2419;
            float _2421 = mad(mad(mad(clamp(((_2179 & 2147483647u) == 0u) ? _2191 : max(_2191, _2191), 0.0f, 1.0f), 2.0f, -1.0f), _1879.x, _2408), _1107, mad(_2378, _2222, 1.0f));
            float _2422 = asfloat(_1787);
            precise float _2423 = clamp(_1893, 0.0f, 1.0f) - _2422;
            float _2424 = asfloat(_1793);
            float _2425 = _1887 - _2424;
            float _2434 = _2421 * _2212;
            bool _2435 = _2421 == 0.0f;
            float _2440 = _2421 * _2211;
            float _2445 = _2421 * _2210;
            precise float _2452 = _2404 * _2353;
            bool _2453 = _2404 == 0.0f;
            precise float _2458 = _2404 * _2341;
            precise float _2463 = _2404 * _2345;
            _2470 = asuint(mad(_2420, _1107, _2419));
            _2471 = asuint(mad(mad(_2418, _2411, _2417), _1107, _2416));
            _2472 = asuint(_2434);
            _2473 = asuint(_2440);
            _2474 = asuint(_2445);
            _2475 = asuint(mad(_2423, _1107, _2422));
            _2476 = asuint(_2458);
            _2477 = asuint(_2463);
            _2478 = asuint(_2452);
            _2479 = asuint(mad(_2250, _1107, _2249));
            _2480 = asuint(mad(mad(_690.w, mad(asfloat(uint4(_519, _519, _519, heap_bab(_510).Load(((min((_509 + 480u), 2147483584u) >> 2u) + 3u) << 2u))).w, mad(mad(_2381, _2370, mad(_2360, _2191, 1.0f)), asfloat(((0.5f > _1849) && _1813) ? 0u : 1065353216u), mad(_2351, _2191, _2374)), _2393), _2407), _1107, _2406));
            _2481 = asuint(mad(_2425, _1107, _2424));
        }
        float _2482 = asfloat(_2473);
        float _2483 = 0.7153999805450439453125f * _2482;
        float _2487 = asfloat(_2474);
        float _2490 = asfloat(_2472);
        float _2491 = mad(0.07209999859333038330078125f, _2490, mad(0.2125000059604644775390625f, _2487, _2483));
        uint _2496 = min((_509 + 224u), 2147483584u) >> 2u;
        float2 _2503 = asfloat(uint2(heap_bab(_510).Load((_2496) << 2u), heap_bab(_510).Load((_2496 + 1u) << 2u)));
        float4 _2512 = heap_tex2d(min(min(((heap_bab(_351).Load(min(((_426 < _362) ? _330 : _426), 2147483584u)) << 5u) >> 5u), TITLE_LIMIT), NULL_SLOT)).Sample(heap_sampler(_1152), float2(TEXCOORD.z, TEXCOORD.w));
        float _2514 = _2512.x;
        uint _2515 = asuint(_2514);
        float _2516 = _2512.y;
        uint _2517 = asuint(_2516);
        float _2518 = _2512.z;
        uint _2519 = asuint(_2518);
        float _2520 = _2512.w;
        float _2521 = _545 * _2491;
        float _2525 = _2521;
        float _2526 = (-0.0f) - _2482;
        float _2528 = asfloat(_2481);
        float _2529 = _2528 * COLOR_3.w;
        float _2533 = _2529;
        float _2534 = (-0.0f) - _2490;
        float _2536 = (-0.0f) - _2487;
        float _2538 = _544 * _2533;
        float _2542 = _2538;
        float _2544 = mad(mad(_2525, COLOR_3.x, _2536), _2542, _2487);
        float _2546 = mad(mad(_2525, COLOR_3.y, _2526), _2542, _2482);
        float _2548 = mad(mad(_2525, COLOR_3.z, _2534), _2542, _2490);
        uint _2775;
        uint _2776;
        uint _2777;
        if (_2503.y == 0.0f)
        {
            _2775 = _2519;
            _2776 = _2517;
            _2777 = _2515;
        }
        else
        {
            uint _2550 = (heap_bab(_603).Load(min(((_625 < _614) ? _624 : _625), 2147483584u)) & 65535u) << 3u;
            uint _2560 = tbl_8;
            bool _2562 = (_2560 >> 31u) != 0u;
            uint _2576 = _2562 ? (_2560 << 4u) : _25.Load(min((min(_2560, 2097151u) << 2u), 2147483584u));
            uint _2577 = _2550 + _2576;
            uint _2585 = heap_bab(min((_2562 ? HEAP_VIEW_SLOT : _2560), NULL_SLOT)).Load(min(((_2577 < _2576) ? _2550 : _2577), 2147483584u));
            uint _4084;
            uint _4085;
            uint _4086;
            if (int(_2585) < int(0u))
            {
                _4084 = _2519;
                _4085 = _2517;
                _4086 = _2515;
            }
            else
            {
                uint _2587 = _2585 * 36u;
                float _2588 = 0.7153999805450439453125f * _2516;
                uint _2591 = _2587 + 12u;
                uint _2592 = _2587 + 24u;
                float _2594 = mad(0.07209999859333038330078125f, _2518, mad(0.2125000059604644775390625f, _2514, _2588));
                uint _2598 = min((_509 + 240u), 2147483584u) >> 2u;
                float3 _2608 = asfloat(heap_bab(_510).Load3((_2598) << 2u));
                float _2609 = _2608.x;
                float _2610 = _2608.y;
                uint _2621 = tbl_9;
                bool _2623 = (_2621 >> 31u) != 0u;
                uint _2626 = min((_2623 ? HEAP_VIEW_SLOT : _2621), NULL_SLOT);
                uint _2637 = _2623 ? (_2621 << 4u) : _25.Load(min((min(_2621, 2097151u) << 2u), 2147483584u));
                uint _2638 = _2591 + _2637;
                uint _2646 = _2591 + 4u;
                uint _2647 = _2646 + _2637;
                uint _2655 = _2591 + 8u;
                uint _2656 = _2655 + _2637;
                uint _2664 = _2587 + _2637;
                float _2671 = asfloat(heap_bab(_2626).Load(min(((_2664 < _2637) ? _2587 : _2664), 2147483584u)));
                uint _2672 = _2587 + 4u;
                uint _2673 = _2672 + _2637;
                float _2680 = asfloat(heap_bab(_2626).Load(min(((_2673 < _2637) ? _2672 : _2673), 2147483584u)));
                uint _2681 = _2587 + 8u;
                uint _2682 = _2681 + _2637;
                float _2689 = asfloat(heap_bab(_2626).Load(min(((_2682 < _2637) ? _2681 : _2682), 2147483584u)));
                uint _2690 = _2592 + _2637;
                uint _2698 = _2592 + 4u;
                uint _2699 = _2698 + _2637;
                uint _2707 = _2592 + 8u;
                uint _2708 = _2707 + _2637;
                float _2716 = _2610 - _2609;
                uint _2717 = asuint(_2716);
                float _2718 = _2594 - _2609;
                float _2720 = _2608.z - _2610;
                uint _2721 = asuint(_2720);
                float _2722 = _2594 - _2610;
                float _2724 = asfloat(heap_bab(_2626).Load(min(((_2638 < _2637) ? _2591 : _2638), 2147483584u))) - _2671;
                float _2735 = ((asuint(_2718) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _2718);
                float _2743 = asfloat(heap_bab(_2626).Load(min(((_2656 < _2637) ? _2655 : _2656), 2147483584u))) - _2689;
                float _2747 = ((asuint(_2722) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _2722);
                float _2748 = rcp((((953267991u | _2717) & 2147483647u) == 0u) ? asfloat(953267991u & _2717) : max(9.9999997473787516355514526367188e-05f, _2716));
                float _2749 = rcp((((953267991u | _2721) & 2147483647u) == 0u) ? asfloat(953267991u & _2721) : max(9.9999997473787516355514526367188e-05f, _2720));
                float _2750 = _2735 * _2748;
                float _2755 = clamp(_2750, 0.0f, 1.0f);
                float _2756 = asfloat(heap_bab(_2626).Load(min(((_2647 < _2637) ? _2646 : _2647), 2147483584u))) - _2680;
                float _2757 = mad(_2724, _2755, _2671);
                float _2758 = mad(_2743, _2755, _2689);
                float _2759 = mad(_2756, _2755, _2680);
                float _2760 = _2747 * _2749;
                float _2765 = clamp(_2760, 0.0f, 1.0f);
                float _2766 = asfloat(heap_bab(_2626).Load(min(((_2690 < _2637) ? _2592 : _2690), 2147483584u))) - _2757;
                float _2767 = asfloat(heap_bab(_2626).Load(min(((_2708 < _2637) ? _2707 : _2708), 2147483584u))) - _2758;
                float _2768 = asfloat(heap_bab(_2626).Load(min(((_2699 < _2637) ? _2698 : _2699), 2147483584u))) - _2759;
                _4084 = asuint(mad(_2767, _2765, _2758));
                _4085 = asuint(mad(_2768, _2765, _2759));
                _4086 = asuint(mad(_2766, _2765, _2757));
            }
            _2775 = _4084;
            _2776 = _4085;
            _2777 = _4086;
        }
        precise float _2778 = _2520 * COLOR.w;
        float _2782 = _2778;
        uint _2835;
        if (_962)
        {
            _2835 = _272;
        }
        else
        {
            uint _2783 = 36u + _487;
            uint _4083;
            if (heap_bab(_476).Load(min(((_2783 < _487) ? 36u : _2783), 2147483584u)) != 0u)
            {
                _4083 = _272;
            }
            else
            {
                uint _2793 = _715 << 5u;
                uint _2802 = tbl_6;
                bool _2804 = (_2802 >> 31u) != 0u;
                uint _2818 = _2804 ? (_2802 << 4u) : ld_0;
                uint _2819 = _2793 + _2818;
                float _2830 = float((heap_bab(min((_2804 ? HEAP_VIEW_SLOT : _2802), NULL_SLOT)).Load(min(((_2819 < _2818) ? _2793 : _2819), 2147483584u)) >> 16u) & 255u);
                precise float _2831 = 0.0039215688593685626983642578125f * _2830;
                _4083 = asuint(_2831);
            }
            _2835 = _4083;
        }
        bool _2837 = 1.0f > asfloat(_2835);
        uint _2891;
        if (_2837 ? false : true)
        {
            _2891 = _272;
        }
        else
        {
            bool _4079;
            uint _4081;
            if (_962)
            {
                _4081 = _519;
                _4079 = true;
            }
            else
            {
                uint _2839 = 36u + _487;
                uint _4080;
                bool _4091;
                if (heap_bab(_476).Load(min(((_2839 < _487) ? 36u : _2839), 2147483584u)) != 0u)
                {
                    _4080 = _519;
                    _4091 = true;
                }
                else
                {
                    uint _2849 = _715 << 5u;
                    uint _2858 = tbl_6;
                    bool _2860 = (_2858 >> 31u) != 0u;
                    uint _2874 = _2860 ? (_2858 << 4u) : ld_0;
                    uint _2875 = _2849 + _2874;
                    float _2886 = float((heap_bab(min((_2860 ? HEAP_VIEW_SLOT : _2858), NULL_SLOT)).Load(min(((_2875 < _2874) ? _2849 : _2875), 2147483584u)) >> 16u) & 255u);
                    precise float _2887 = 0.0039215688593685626983642578125f * _2886;
                    _4080 = asuint(_2887);
                    _4091 = false;
                }
                _4081 = _4080;
                _4079 = _4091;
            }
            uint _4082;
            if (_4079)
            {
                _4082 = _272;
            }
            else
            {
                _4082 = _4081;
            }
            _2891 = _4082;
        }
        uint _2900;
        if (_2837)
        {
            _2900 = _2891;
        }
        else
        {
            _2900 = heap_bab(_510).Load(min((_509 + 192u), 2147483584u));
        }
        uint _2903 = min((_509 + 192u), 2147483584u) >> 2u;
        float4 _2914 = asfloat(uint4(_519, heap_bab(_510).Load((_2903 + 1u) << 2u), heap_bab(_510).Load((_2903 + 2u) << 2u), heap_bab(_510).Load((_2903 + 3u) << 2u)));
        float _2916 = _2914.z;
        uint _2921 = min((_509 + 208u), 2147483584u) >> 2u;
        float3 _2931 = asfloat(heap_bab(_510).Load3((_2921) << 2u));
        float _2932 = _2931.x;
        uint _2951;
        if (_2914.y == 0.0f)
        {
            float _2944 = asfloat(_2900);
            precise float _2945 = _2944 * _2782;
            _2951 = asuint(_2945);
        }
        else
        {
            precise float _2934 = (-1.0f) + _2782;
            precise float _2936 = _2934 + asfloat(_2900);
            precise float _2937 = _2916 * _2936;
            _2951 = asuint(clamp(_2937, 0.0f, 1.0f));
        }
        float _2952 = asfloat(_2951);
        bool _2955 = (0.0f < _2952) || (0.0f > _2952);
        uint _3060;
        uint _3061;
        uint _3062;
        uint _3063;
        uint _3064;
        uint _3065;
        if (_2955 ? false : true)
        {
            _3060 = _2470;
            _3061 = _2471;
            _3062 = asuint(_2548);
            _3063 = asuint(_2546);
            _3064 = asuint(_2544);
            _3065 = _2475;
        }
        else
        {
            float _2960 = _2932 * _2952;
            float _2964 = _2960;
            uint _3027;
            uint _3028;
            uint _3029;
            if (_2914.w == 0.0f)
            {
                _3027 = _2775;
                _3028 = _2776;
                _3029 = _2777;
            }
            else
            {
                float _2965 = 0.7153999805450439453125f * _2546;
                float _2968 = asfloat(_2777);
                float _2969 = 1.0f - _2968;
                float _2970 = _2969 * 2.0f;
                float _2971 = asfloat(_2776);
                float _2972 = 1.0f - _2971;
                float _2973 = _2972 * 2.0f;
                float _2975 = asfloat(_2775);
                float _2976 = 1.0f - _2975;
                float _2977 = _2976 * 2.0f;
                float _2979 = mad(0.07209999859333038330078125f, _2548, mad(0.2125000059604644775390625f, _2544, _2965));
                float _2980 = _2979 - _2544;
                float _2981 = _2979 - _2546;
                float _2982 = _2979 - _2548;
                float _2983 = mad(_2980, _2964, _2544);
                float _2984 = mad(_2981, _2964, _2546);
                float _2985 = mad(_2982, _2964, _2548);
                float _2986 = _2983 + _2983;
                float _2987 = 1.0f - _2983;
                float _2988 = _2984 + _2984;
                float _2989 = 1.0f - _2984;
                float _2990 = _2985 + _2985;
                float _2991 = _2968 * _2986;
                float _2997 = (-0.0f) - _2970;
                float _3000 = 1.0f - _2985;
                float _3001 = _2971 * _2988;
                float _3007 = (-0.0f) - _2973;
                float _3010 = _2975 * _2990;
                float _3019 = (-0.0f) - _2977;
                _3027 = ((0.5f > _2975) && _2955) ? asuint(_3010) : asuint(mad(_3019, _3000, 1.0f));
                _3028 = ((0.5f > _2971) && _2955) ? asuint(_3001) : asuint(mad(_3007, _2989, 1.0f));
                _3029 = ((0.5f > _2968) && _2955) ? asuint(_2991) : asuint(mad(_2997, _2987, 1.0f));
            }
            float _3031 = asfloat(_3029) - _2544;
            float _3033 = asfloat(_3028) - _2546;
            float _3035 = asfloat(_3027) - _2548;
            precise float _3036 = (-0.0f) - _2931.z;
            float _3037 = mad(_3036, _2952, 1.0f);
            float _3048 = (-0.0f) - _2503.x;
            float _3053 = asfloat(_2475);
            precise float _3054 = _3037 * _3053;
            _3060 = asuint(clamp(mad(_3048, _2952, asfloat(_2470)), 0.0f, 1.0f));
            _3061 = asuint(clamp(mad(_2931.y, _2952, asfloat(_2471)), 0.0f, 1.0f));
            _3062 = asuint(mad(_3035, _2964, _2548));
            _3063 = asuint(mad(_3033, _2964, _2546));
            _3064 = asuint(mad(_3031, _2964, _2544));
            _3065 = asuint(_3054);
        }
        uint _3066 = 304u + _117;
        float _3074 = asfloat(heap_bab(_103).Load(min(((_3066 < _117) ? 304u : _3066), 2147483584u)));
        uint _3075 = 308u + _117;
        float _3083 = asfloat(heap_bab(_103).Load(min(((_3075 < _117) ? 308u : _3075), 2147483584u)));
        uint _3084 = 312u + _117;
        float _3092 = asfloat(heap_bab(_103).Load(min(((_3084 < _117) ? 312u : _3084), 2147483584u)));
        uint _3093 = 316u + _117;
        uint _3102 = 320u + _117;
        float _3110 = asfloat(heap_bab(_103).Load(min(((_3102 < _117) ? 320u : _3102), 2147483584u)));
        uint _3111 = 324u + _117;
        float _3119 = asfloat(heap_bab(_103).Load(min(((_3111 < _117) ? 324u : _3111), 2147483584u)));
        precise float _3125 = asfloat(heap_bab(_103).Load(min(((_3093 < _117) ? 316u : _3093), 2147483584u))) - _3092;
        precise float _3126 = (1.0f / gl_FragCoord.w) - _3092;
        precise float _3128 = 1.0f / _3125;
        uint _3129 = asuint(_3128);
        float _3131 = sqrt(abs(_3110));
        uint _3136 = (_3129 >> 23u) & 255u;
        bool _3141 = _3136 == 255u;
        bool _3142 = (_3129 & 8388607u) == 0u;
        uint _3150 = _3141 ? 9u : ((_3136 == 0u) ? (_3142 ? 6u : 7u) : 8u);
        float _3164 = asfloat((((516u >> (((!_3142) && _3141) ? uint((_3129 & 4194304u) != 0u) : (((_3129 >> 31u) != 0u) ? (11u - _3150) : _3150))) & 1u) != 0u) ? (2147483647u & _3129) : _3129);
        precise float _3165 = _3164 * _3126;
        float _3170 = clamp(_3165, 0.0f, 1.0f);
        uint _3178;
        uint _3179;
        if ((_3110 > 0.0f) ? false : true)
        {
            float _3176 = 1.0f - _3131;
            _3178 = asuint(_3131);
            _3179 = asuint(_3176);
        }
        else
        {
            float _3172 = 1.0f - _3131;
            float _3174 = rcp(_3172);
            _3178 = asuint(_3172);
            _3179 = asuint(_3174);
        }
        float _3180 = _3119 - _3170;
        float _3181 = asfloat(_3179);
        float _3182 = _3180 * _3181;
        float _3186 = _3182;
        bool _3187 = _3119 > _3170;
        float _3188 = _3186 + _3170;
        float _3189 = asfloat(_3178);
        float _3191 = _3119 * _3170;
        float _3196 = _3187 ? (_3191) : _3170;
        float _3197 = rcp(_3187 ? _3188 : _3189);
        float _3198 = _3187 ? _3197 : _3189;
        float _3199 = _3196 * _3198;
        float _3204 = _3187 ? (_3199) : _3170;
        bool _3205 = _3187 ? false : true;
        float _3206 = 1.00000095367431640625f - _3204;
        float _3209 = (-1.0f) + _3204;
        float _3210 = _3205 ? _3209 : _3204;
        float _3211 = (_3205 ? _3206 : _3180) - _3186;
        float _3213 = 1.0f - _3119;
        float _3214 = _3205 ? _3213 : _3180;
        float _3215 = rcp(_3205 ? _3211 : _3198);
        float _3217 = _3214 * _3210;
        float _3224 = _3205 ? mad(_3205 ? (_3217) : _3204, _3205 ? _3215 : _3198, 1.0f) : _3204;
        float _3228 = TEXCOORD_3.y * TEXCOORD_3.y;
        float _3232 = clamp(mad(0.039999999105930328369140625f, asfloat(_2479), 0.039999999105930328369140625f), 0.0f, 1.0f);
        float _3234 = 1.0f - asfloat(heap_bab(_476).Load(min(_487, 2147483584u)));
        float _3240 = _3083 - _3074;
        uint _3251 = tbl_10;
        bool _3253 = (_3251 >> 31u) != 0u;
        uint _3257 = min((_3253 ? HEAP_VIEW_SLOT : _3251), NULL_SLOT);
        uint _3262 = min(((_3253 ? (_3251 << 4u) : 0u) + 192u), 2147483584u) >> 2u;
        float2 _3269 = asfloat(uint2(heap_bab(_3257).Load((_3262) << 2u), heap_bab(_3257).Load((_3262 + 1u) << 2u)));
        uint _3281 = tbl_11;
        bool _3283 = (_3281 >> 31u) != 0u;
        uint _3286 = min((_3283 ? HEAP_VIEW_SLOT : _3281), NULL_SLOT);
        uint _3297 = _3283 ? (_3281 << 4u) : _25.Load(min((min(_3281, 2097151u) << 2u), 2147483584u));
        uint _3298 = 536u + _3297;
        float _3306 = asfloat(heap_bab(_3286).Load(min(((_3298 < _3297) ? 536u : _3298), 2147483584u)));
        uint _3307 = 548u + _3297;
        uint _3316 = heap_bab(_3286).Load(min(((_3307 < _3297) ? 548u : _3307), 2147483584u));
        uint _3317 = 504u + _3297;
        float _3327 = rsqrt(mad(TEXCOORD_3.z, TEXCOORD_3.z, mad(TEXCOORD_3.x, TEXCOORD_3.x, _3228)));
        float _3328 = mad(_3240, clamp(((asuint(_3224) & 2147483647u) == 0u) ? _3224 : max(_3224, _3224), 0.0f, 1.0f), _3074);
        float _3329 = TEXCOORD_3.x - _3269.x;
        float _3330 = TEXCOORD_3.y - _3269.y;
        float2 _3332 = spvUnpackHalf2x16(_3316 & 65535u);
        float _3333 = _3332.x;
        uint _3335 = uint(_198);
        uint _3338 = 232u + _3297;
        uint _3348 = 352u + _3297;
        float _3355 = asfloat(heap_bab(_3286).Load(min(((_3348 < _3297) ? 352u : _3348), 2147483584u)));
        float _3357 = float(((_127 + 19u) & 63u) & 255u);
        float4 _3375 = heap_tex2d(min(tbl_12, NULL_SLOT)).SampleLevel(heap_sampler(min(66u, 2047u)), float2(mad(_3306, _3329, 0.5f), mad(_3306, _3330, 0.5f)), 0.0f);
        float _3377 = _3375.x;
        float _3381 = (-0.4941176474094390869140625f) + asfloat(_2480);
        float2 _3383 = spvUnpackHalf2x16((_3316 >> 16u) & 65535u);
        float _3384 = _3383.x;
        float _3386 = mad(5.588237762451171875f, _3357, gl_FragCoord.y);
        uint _3387 = QuadReadAcrossX(_3335);
        uint _3396 = tbl_13;
        bool _3398 = (_3396 >> 31u) != 0u;
        uint _3401 = min((_3398 ? HEAP_VIEW_SLOT : _3396), NULL_SLOT);
        uint _3412 = _3398 ? (_3396 << 4u) : _25.Load(min((min(_3396, 2097151u) << 2u), 2147483584u));
        uint _3413 = 68u + _3412;
        float _3421 = asfloat(heap_bab(_3401).Load(min(((_3413 < _3412) ? 68u : _3413), 2147483584u)));
        uint _3422 = 72u + _3412;
        float _3430 = asfloat(heap_bab(_3401).Load(min(((_3422 < _3412) ? 72u : _3422), 2147483584u)));
        float _3432 = 0.005837149918079376220703125f * _3386;
        uint _3435 = _3335 + _3387;
        float _3436 = rcp(TEXCOORD_19.w);
        float _3438 = mad(0.067110560834407806396484375f, mad(5.588237762451171875f, _3357, gl_FragCoord.x), _3432);
        float _3440 = TEXCOORD_4.z - asfloat(heap_bab(_3286).Load(min(((_3338 < _3297) ? 232u : _3338), 2147483584u)));
        float _3441 = TEXCOORD_3.x * _3327;
        bool _3443 = _3327 == 0.0f;
        float _3445 = _3441;
        float _3447 = 1.53846156597137451171875f * _3440;
        float _3451 = clamp(_3447, 0.0f, 1.0f);
        float _3452 = TEXCOORD_19.x * _3436;
        bool _3454 = _3436 == 0.0f;
        float _3456 = _3452;
        float _3457 = min(_3377, _3333);
        float _3471 = ((((asuint(_3377) & 2147483647u) > 2139095040u) || ((asuint(_3333) & 2147483647u) > 2139095040u)) || ((asuint(_3384) & 2147483647u) > 2139095040u)) ? min(_3457, _3384) : max(_3457, min(max(_3377, _3333), _3384));
        float _3472 = _3471 * _3234;
        float _3476 = _3472;
        float _3480 = (-0.0f) - spvUnpackHalf2x16(heap_bab(_3286).Load(min(((_3317 < _3297) ? 504u : _3317), 2147483584u)) >> 16u).x;
        float _3481 = mad(0.503921568393707275390625f, 1.0f, _3480);
        float _3484 = _3476 * _3451;
        float _3488 = _3484;
        float _3490 = _3328 * _3381;
        float _3494 = _3490;
        float _3495 = TEXCOORD_3.y * _3327;
        float _3498 = _3495;
        float _3499 = TEXCOORD_3.z * _3327;
        uint _3503 = QuadReadAcrossY(_3435);
        float _3504 = _3488 * _3481;
        precise float _3509 = TEXCOORD_19.y * _3436;
        float _3512 = _3509;
        float _3513 = TEXCOORD_4.y * _3498;
        float _3518 = (-0.0f) - (_3504);
        float _3519 = 10.0f * _3518;
        float _3523 = (_3519) + 1.0f;
        float _3524 = clamp(_3523, 0.0f, 1.0f);
        float _3526 = (-0.0f) - _3445;
        float _3527 = (-0.0f) - (_3513);
        float _3529 = frac(_3438);
        float _3531 = (_3529 >= 1.0f) ? 0.999999940395355224609375f : _3529;
        float _3532 = _3355 * _3524;
        float _3538 = (-0.0f) - TEXCOORD_4.z;
        float _3539 = mad(_3538, _3499, mad(TEXCOORD_4.x, _3526, _3527));
        uint _3540 = asuint(_3539);
        float _3541 = 52.98291778564453125f * _3531;
        float _3544 = _3421 * 0.5f;
        float _3546 = _3544;
        float _3547 = (-0.0f) - (_3532);
        float _3548 = mad(_3488, _3481, _3547);
        float _3550 = _3430 * 0.5f;
        float _3561 = (((1043451567u | _3540) & 2147483647u) == 0u) ? asfloat(1043451567u & _3540) : max(0.17363999783992767333984375f, _3539);
        float _3562 = min(_3548, -1.0f);
        float _3570 = frac(_3541);
        float _3572 = (_3570 >= 1.0f) ? 0.999999940395355224609375f : _3570;
        uint _3584;
        bool _3585;
        if (_3435 != (-_3503))
        {
            _3584 = asuint(_3488);
            _3585 = 0.0f < asfloat(_3065);
        }
        else
        {
            precise float _3576 = asfloat(QuadReadAcrossX(_3065)) + asfloat(_3065);
            uint _3578 = QuadReadAcrossY(asuint(_3576));
            precise float _3580 = _3576 + asfloat(_3578);
            _3584 = _3578;
            _3585 = 0.0f < _3580;
        }
        uint _3587 = uint(_3585);
        uint _3663;
        uint _3664;
        uint _3665;
        uint _3666;
        uint _3667;
        uint _3668;
        uint _3669;
        uint _3670;
        if (_527 <= 0.0f)
        {
            _3663 = _3061;
            _3664 = _3584;
            _3665 = _3435;
            _3666 = asuint(_3436);
            _3667 = asuint(_3481);
            _3668 = _3503;
            _3669 = asuint(_3438);
            _3670 = asuint(_3445);
        }
        else
        {
            uint _3594 = QuadReadLaneAt(_2478, 0u);
            precise float _3599 = ddx(asfloat(_2476));
            precise float _3601 = ddy(asfloat(_2476));
            uint _3602 = 1568u + _117;
            precise float _3613 = ddx(asfloat(_2477));
            precise float _3615 = _3599 * _3599;
            precise float _3617 = ddy(asfloat(_2477));
            precise float _3618 = _3601 * _3601;
            precise float _3621 = ddx(asfloat(_2478));
            precise float _3624 = ddy(asfloat(_2478));
            precise float _3630 = mad(_3624, _3624, mad(_3617, _3617, _3618)) + mad(_3621, _3621, mad(_3613, _3613, _3615));
            precise float _3631 = _527 * 0.15915493667125701904296875f;
            float _3634 = _3631;
            precise float _3635 = asfloat(heap_bab(_103).Load(min(((_3602 < _117) ? 1568u : _3602), 2147483584u))) + 1.0f;
            precise float _3637 = _3634 * _3630;
            float _3641 = _3637;
            precise float _3642 = _3641 * _3635;
            float _3646 = _3642;
            uint _3650 = 1043878380u | asuint(_3646);
            float _3655 = ((_3650 & 2147483647u) == 0u) ? asfloat(_3650) : min(0.180000007152557373046875f, _3646);
            float _3657 = sqrt(_3655);
            precise float _3660 = _3657 + asfloat(_3061);
            _3663 = asuint(clamp(_3660, 0.0f, 1.0f));
            _3664 = asuint(_3655);
            _3665 = asuint(_3657);
            _3666 = asuint(_3635);
            _3667 = asuint(_3613);
            _3668 = asuint(_3621);
            _3669 = asuint(_3624);
            _3670 = _3594;
        }
        float _3671 = _3512 - gl_FragCoord.y;
        float _3673 = asfloat(_2476);
        float _3675 = asfloat(_2477);
        precise float _3677 = abs(_3673) + abs(_3675);
        float _3679 = _3456 - gl_FragCoord.x;
        float _3681 = 2.879520893096923828125f * _3561;
        float _3685 = _199 ? (_3681) : _3456;
        float _3686 = asfloat(_3663);
        float _3687 = 1.0f - _3686;
        float _3690 = asfloat(_2478);
        precise float _3692 = (_199 ? _3677 : _3512) + abs(_3690);
        float _3694 = (_199 ? _3679 : gl_FragCoord.x) + _3546;
        float _3696 = _3083 * _3685;
        float _3702 = asfloat(_3064);
        float _3703 = asfloat(_3063);
        float _3704 = asfloat(_3062);
        float _3711 = (((_3064 | _3063) & 2147483647u) == 0u) ? asfloat(_3064 & _3063) : max(_3702, _3703);
        uint _3713 = asuint(_3711);
        float _3721 = rcp(_199 ? _3692 : _3686);
        float _3722 = _199 ? _3721 : _3686;
        float _3724 = (_199 ? _3671 : gl_FragCoord.y) + (_3550);
        float _3730 = _199 ? mad(_3572, 0.007843137718737125396728515625f, -0.0039215688593685626983642578125f) : _3572;
        bool _3731 = (0u != _3587) && _199;
        float _3734 = rcp(_199 ? (_3696) : _3456);
        float _3735 = _199 ? _3734 : _3512;
        uint _3736 = 1728u + _117;
        float _3744 = asfloat(heap_bab(_103).Load(min(((_3736 < _117) ? 1728u : _3736), 2147483584u)));
        uint _3745 = 1732u + _117;
        float _3754 = _3730 + (((asuint(_3548) & 2147483647u) > 2139095040u) ? min(_3562, 1.0f) : max(_3562, min(max(_3548, -1.0f), 1.0f)));
        float _3758 = _3675 * _3722;
        bool _3760 = _3722 == 0.0f;
        float _3763 = asfloat(_3664);
        float _3765 = (-0.0f) - _3722;
        float _3766 = _3690 * _3765;
        float _3772 = _199 ? clamp(_3766, 0.0f, 1.0f) : _3456;
        precise float _3773 = _3673 * _3722;
        float _3778 = _199 ? (_3773) : asfloat(_3665);
        precise float _3780 = asfloat(heap_bab(_103).Load(min(((_3745 < _117) ? 1732u : _3745), 2147483584u))) - _3744;
        float _3781 = asfloat(_3587);
        float _3783 = (_199 ? ((((_3713 | _3062) & 2147483647u) == 0u) ? asfloat(_3713 & _3062) : max(_3711, _3704)) : gl_FragCoord.x) - _3744;
        float _3784 = _199 ? _3783 : gl_FragCoord.x;
        precise float _3786 = 1.0f / (_199 ? _3780 : _3781);
        uint _3788 = asuint(_199 ? _3786 : _3781);
        float _3790 = (-0.0f) - _3772;
        float _3798 = asfloat(_3666);
        uint _3801 = (_3788 >> 23u) & 255u;
        bool _3805 = _3801 == 255u;
        bool _3806 = (_3788 & 8388607u) == 0u;
        uint _3811 = _3805 ? 9u : ((_3801 == 0u) ? (_3806 ? 6u : 7u) : 8u);
        uint _3825 = _199 ? (2147483647u & _3788) : asuint(_3722);
        float _3829 = asfloat(_3060);
        float _3830 = 1.0f - _3829;
        float _3832 = asfloat(_3825);
        float _3833 = _199 ? clamp(_3830, 0.0f, 1.0f) : _3832;
        float _3834 = asfloat(_199 ? (((((516u >> (((!_3806) && _3805) ? uint((_3788 & 4194304u) != 0u) : (((_3788 >> 31u) != 0u) ? (11u - _3811) : _3811))) & 1u) != 0u) && _199) ? _3825 : _3788) : asuint(_3778));
        float _3835 = _3834 * _3784;
        float _3842 = _3833 * _3702;
        bool _3843 = _3833 == 0.0f;
        float _3848 = _3833 * _3703;
        float _3853 = _3833 * _3704;
        float _3860 = _199 ? float(_496 & 255u) : _3832;
        float _3861 = (-0.0f) - (_199 ? clamp(_3835, 0.0f, 1.0f) : gl_FragCoord.x);
        float _3865 = _199 ? mad(_3861, _3232, 1.0f) : _3456;
        float _3870 = _3494 * _3735;
        float _3875 = _199 ? (_3870) : gl_FragCoord.x;
        uint _3876 = asuint(_3875);
        float _3879 = _199 ? mad(2047.5f, _199 ? mad(_3675, _3722, _199 ? (((0.0f <= (_199 ? (_3758) : _3763)) && _199) ? _3772 : _3790) : _3763) : _3763, 2047.5f) : _3494;
        float _3881 = (-0.0f) - (_199 ? mad(_3861, _3232, _3702) : _3702);
        float _3884 = (-0.0f) - (_199 ? mad(_3861, _3232, _3703) : _3703);
        float _3887 = (-0.0f) - (_199 ? mad(_3861, _3232, _3704) : _3704);
        float _3889 = _199 ? mad(_3887, _3829, _3865) : _3456;
        float _3896 = _199 ? mad(2047.5f, _199 ? mad(_3673, _3722, _199 ? (((0.0f <= _3778) && _199) ? _3772 : _3790) : _3798) : _3798, 2047.5f) : _3512;
        float _3901 = _199 ? float((_496 >> 8u) & 255u) : _3829;
        uint _3904 = _199 ? uint(_3879) : asuint(_3879);
        float _3905 = 0.0039215688593685626983642578125f * _3860;
        uint _3915 = _199 ? uint(_3896) : asuint(_3896);
        float _3916 = 0.0039215688593685626983642578125f * _3901;
        float _3922 = _199 ? float(_3904 & 255u) : _3832;
        uint _3932 = _199 ? ((_3915 << 12u) | _3904) : asuint(_3901);
        float _3933 = 0.0039215688593685626983642578125f * _3922;
        float _3937 = 1.0f - (_199 ? sqrt(_3889) : _3232);
        float _3941 = 1.0f - (_199 ? sqrt(_199 ? mad(_3829, _3884, _3865) : _3703) : _3703);
        float _3943 = 1.0f - (_199 ? sqrt(_199 ? mad(_3829, _3881, _3865) : _3702) : _3702);
        float _3954 = _199 ? float((_3932 >> 8u) & 255u) : _3702;
        float _3959 = _199 ? float((_3932 >> 16u) & 255u) : asfloat(_3932);
        float _3960 = (_199 ? clamp(mad(asfloat(_199 ? ((2147483648u & _3876) | (2147483647u & asuint(_199 ? sqrt(abs(_3875)) : _3704))) : _3876), 0.5f, 0.5f), 0.0f, 1.0f) : _3232) + _3730;
        bool _3963 = !_199;
        demote_cond(_3963);
        SV_Target.x = _199 ? (_3842) : _3834;
        SV_Target.y = _199 ? (_3848) : _3673;
        SV_Target.z = _199 ? (_3853) : _3781;
        SV_Target.w = asfloat(_199 ? (_3731 ? 1017159841u : 0u) : asuint(_3889));
        float _3973 = 0.0039215688593685626983642578125f * _3954;
        float _3978 = 0.0039215688593685626983642578125f * _3959;
        demote_cond(_3963);
        SV_Target_1.x = _199 ? _3687 : _3561;
        SV_Target_1.y = _199 ? (_3933) : _3798;
        SV_Target_1.z = _199 ? (_3973) : asfloat(_3667);
        SV_Target_1.w = _199 ? (_3978) : asfloat(_3668);
        demote_cond(_3963);
        SV_Target_2.x = _199 ? sqrt(_199 ? _3943 : _3704) : asfloat(_3904);
        SV_Target_2.y = _199 ? sqrt(_199 ? _3941 : _3703) : asfloat(_3915);
        SV_Target_2.z = _199 ? sqrt(_199 ? _3937 : _3232) : _3690;
        SV_Target_2.w = asfloat(_199 ? (_3731 ? _3065 : 1056964608u) : _3065);
        demote_cond(_3963);
        SV_Target_3.x = _199 ? clamp(_3960, 0.0f, 1.0f) : _3572;
        SV_Target_3.y = _199 ? clamp(_3754, 0.0f, 1.0f) : asfloat(_3669);
        SV_Target_3.z = _199 ? (_3905) : _3763;
        SV_Target_3.w = _199 ? (_3916) : _3675;
        demote_cond(_3963);
        SV_Target_4.x = _199 ? _3694 : _3546;
        SV_Target_4.y = _199 ? _3724 : asfloat(_3670);
        return;
    }
    else
    {
        demote_cond(!_199);
        return;
    }
}

SPIRV_Cross_Output main(SPIRV_Cross_Input stage_input)
{
    gl_FragCoord = stage_input.gl_FragCoord;
    gl_FragCoord.w = 1.0 / gl_FragCoord.w;
    COLOR = stage_input.COLOR;
    COLOR_1 = stage_input.COLOR_1;
    COLOR_2 = stage_input.COLOR_2;
    TEXCOORD = stage_input.TEXCOORD;
    TEXCOORD_1 = stage_input.TEXCOORD_1;
    TEXCOORD_9 = stage_input.TEXCOORD_9;
    TEXCOORD_3 = stage_input.TEXCOORD_3;
    TEXCOORD_4 = stage_input.TEXCOORD_4;
    TEXCOORD_5 = stage_input.TEXCOORD_5;
    TEXCOORD_6 = stage_input.TEXCOORD_6;
    TEXCOORD_7 = stage_input.TEXCOORD_7;
    TEXCOORD_8 = stage_input.TEXCOORD_8;
    TEXCOORD_19 = stage_input.TEXCOORD_19;
    TEXCOORD_20 = stage_input.TEXCOORD_20;
    COLOR_3 = stage_input.COLOR_3;
    frag_main();
    SPIRV_Cross_Output stage_output;
    stage_output.SV_Target = SV_Target;
    stage_output.SV_Target_1 = SV_Target_1;
    stage_output.SV_Target_2 = SV_Target_2;
    stage_output.SV_Target_3 = SV_Target_3;
    stage_output.SV_Target_4 = SV_Target_4;
    return stage_output;
}
