// 2dc364df5d3278b8, compute: Tier 1 program 3 (0.183 ms/frame in the
// 2026-12-06 1559 gpu-times log). [numthreads(8, 4, 1)], no WaveSize
// in the translation, and none added here. What the values mean is
// not read here; the arithmetic is the translation's, which is the
// console's.
//
// The code: the translation decompiled in two steps (dxil-spirv, then
// SPIRV-Cross; no SPIR-V change was needed). Bindings restored as the
// translation makes them: user data b0 space0, 8 dwords, of which
// dwords 4 and 5 are view-table bases (through t252) and dword 6 is
// the group base added to SV_GroupID.x; t252 and t253 space1;
// samplers s0 and s1; heap views typed as the translation's handles
// (ByteAddressBuffer, Buffer<float4>, Texture2D<float4>,
// RWTexture2D<float4>). Fully unrolled in the translation: no loops,
// no groupshared, barriers or atomics.
//
// Changes from the translation, in order. Bit-identical: the eight
// table slots read more than once through t252 (24 sites) are read
// once, after both table bases are known, and the values reused.
// Visually identical, not bit-identical: 72 of 248 statement-level
// zero-guarded multiplies drop to the plain product; a guard is kept
// wherever its product can reach a branch (if or switch) or an
// address (load/sample arguments, heap slots, subscripts), directly
// or through assignments, and saturation selects are untouched.
// Dropping a guard changes the result only when one factor is 0 and
// the other is inf or NaN (NaN instead of 0). Also visually
// identical: 4 of 31 divisions become rcp() under the same keep rule
// (27 stay exact, one of them force-kept because converting it would
// strip precise from a chain that anchors a branch-feeding operand),
// and precise is dropped from the 76 declarations forward-reachable
// from the converted divisions, which is what lets dxc lower them to
// fdiv fast; the strip is asserted to unanchor no branch- or
// address-feeding operand.
//
// See NOTES-2dc364df-replacement.md in the dump folder for counts,
// backups and the picture-gate risks.

#include "view_heap_layout.hlsli"

static uint _88;
static int _5856;

cbuffer UserData : register(b0, space0) { uint4 ud[2]; };

ByteAddressBuffer _24 : register(t252, space1);   // the tables' lists of view slots
ByteAddressBuffer _25 : register(t253, space1);   // per slot, the raw view's shift

ByteAddressBuffer heap_bab(uint i) { ByteAddressBuffer r = ResourceDescriptorHeap[i]; return r; }
Buffer<float4> heap_buf4(uint i) { Buffer<float4> r = ResourceDescriptorHeap[i]; return r; }
Texture2D<float4> heap_tex2d(uint i) { Texture2D<float4> r = ResourceDescriptorHeap[i]; return r; }
RWTexture2D<float4> heap_rwtex2d(uint i) { RWTexture2D<float4> r = ResourceDescriptorHeap[i]; return r; }
SamplerState _34 : register(s0, space0);
SamplerState _35 : register(s1, space0);

static uint3 gl_WorkGroupID;
static uint3 gl_LocalInvocationID;
struct SPIRV_Cross_Input
{
    uint3 gl_WorkGroupID : SV_GroupID;
    uint3 gl_LocalInvocationID : SV_GroupThreadID;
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
    uint4 _48 = ud[1];
    uint _50 = gl_WorkGroupID.x + _48.z;
    uint _56 = _48.y;
    uint _70 = _24.Load(min((((_56 + 576u) >> 5u) << 2u), 2147483584u));
    bool _74 = (_70 >> 31u) != 0u;
    uint _79 = _74 ? (_70 << 4u) : 0u;
    uint _80 = min((_74 ? HEAP_VIEW_SLOT : _70), NULL_SLOT);
    uint _87 = min((_79 + 496u), 2147483584u) >> 2u;
    float4 _100 = asfloat(uint4(_88, heap_bab(_80).Load((_87 + 1u) << 2u), heap_bab(_80).Load((_87 + 2u) << 2u), heap_bab(_80).Load((_87 + 3u) << 2u)));
    uint _102 = asuint(_100.y);
    uint _104 = asuint(_100.z);
    bool _105 = _104 != 0u;
    uint _134 = ((_50 << 3u) & 8u) + gl_LocalInvocationID.x;
    uint _136 = (((_105 ? 2u : 6u) & _50) << 1u) + gl_LocalInvocationID.y;
    uint _137 = WaveReadLaneFirst(asuint(heap_buf4(min(_24.Load(min((((_56 + 32u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(min((_50 >> ((_105 ? 2u : 3u) & 31u)), 134217727u)).x));
    uint _138 = _137 >> 16u;
    uint _141 = _48.x;
    uint tbl_x_1120 = _24.Load(min((((_141 + 1120u) >> 5u) << 2u), 2147483584u));
    uint tbl_y_448 = _24.Load(min((((_56 + 448u) >> 5u) << 2u), 2147483584u));
    uint tbl_y_480 = _24.Load(min((((_56 + 480u) >> 5u) << 2u), 2147483584u));
    uint tbl_x_1056 = _24.Load(min((((_141 + 1056u) >> 5u) << 2u), 2147483584u));
    uint tbl_x_736 = _24.Load(min((((_141 + 736u) >> 5u) << 2u), 2147483584u));
    uint tbl_x_3008 = _24.Load(min((((_141 + 3008u) >> 5u) << 2u), 2147483584u));
    uint tbl_y_384 = _24.Load(min((((_56 + 384u) >> 5u) << 2u), 2147483584u));
    uint tbl_x_2528 = _24.Load(min((((_141 + 2528u) >> 5u) << 2u), 2147483584u));
    uint _149;
    if (_104 == 0u)
    {
        _149 = _138 + _136;
    }
    else
    {
        _149 = ((1u & (_137 + _134)) + _138) + (_136 << 1u);
    }
    uint _152 = min((_79 + 16u), 2147483584u) >> 2u;
    float4 _165 = asfloat(uint4(heap_bab(_80).Load((_152) << 2u), heap_bab(_80).Load((_152 + 1u) << 2u), heap_bab(_80).Load((_152 + 2u) << 2u), heap_bab(_80).Load((_152 + 3u) << 2u)));
    uint _172 = (_137 & 65535u) + _134;
    float _173 = float(_172);
    precise float _175 = _165.x + (-1.0f);
    precise float _177 = _165.y + (-1.0f);
    float _179 = float(_149);
    if (!((_177 < _179) || (_175 < _173)))
    {
        uint _193 = min(_24.Load(min((((_141 + 2752u) >> 5u) << 2u), 2147483584u)), NULL_SLOT);
        bool _201 = 0.0f == heap_tex2d(_193).Load(int3(uint2(_172, _149), 0u)).x;
        uint _245;
        uint _246;
        uint _247;
        if (_201)
        {
            if ((uint4(_88, _88, _88, heap_bab(_80).Load(((min((_79 + 32u), 2147483584u) >> 2u) + 3u) << 2u))).w == 0u)
            {
                heap_rwtex2d(min(tbl_y_448, NULL_SLOT))[uint2(_172, _149)] = 0.0f.xxxx;
            }
            else
            {
                heap_rwtex2d(min(tbl_y_480, NULL_SLOT))[uint2(_172, _149)] = 0.0f.xxxx;
            }
            _245 = 0u;
            _246 = 0u;
            _247 = 0u;
        }
        else
        {
            _245 = asuint(_179);
            _246 = _134;
            _247 = asuint(_173);
        }
        if (!_201)
        {
            precise float _249 = 0.5f + asfloat(_247);
            precise float _252 = 0.5f + asfloat(_245);
            precise float _253 = _249 * _165.z;
            precise float _256 = _252 * _165.w;
            uint _267 = _24.Load(min((((_141 + 3936u) >> 5u) << 2u), 2147483584u));
            bool _269 = (_267 >> 31u) != 0u;
            uint _272 = _269 ? (_267 << 4u) : 0u;
            uint _273 = min((_269 ? HEAP_VIEW_SLOT : _267), NULL_SLOT);
            uint _279 = min((_272 + 2512u), 2147483584u) >> 2u;
            float4 _287 = asfloat(uint4(_88, _88, heap_bab(_273).Load((_279 + 2u) << 2u), heap_bab(_273).Load((_279 + 3u) << 2u)));
            uint _316;
            if ((asuint(_287.w) == 0u) || (asuint(_287.z) == 0u))
            {
                _316 = 0u;
            }
            else
            {
                _316 = uint(0u != asuint(heap_tex2d(min(_24.Load(min((((_141 + 1792u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(int3(uint2(_172 >> 4u, _149 >> 4u), 0u)).x));
            }
            uint _5626;
            uint _5627;
            bool _5628;
            if (0u == _316)
            {
                bool _331 = ((uint2(_88, heap_bab(_80).Load(((min((_79 + 320u), 2147483584u) >> 2u) + 1u) << 2u))).y & 1u) == 0u;
                uint _341 = _24.Load(min((((_56 + 96u) >> 5u) << 2u), 2147483584u));
                bool _343 = (_341 >> 31u) != 0u;
                uint _346 = min((_343 ? HEAP_VIEW_SLOT : _341), NULL_SLOT);
                uint _358 = _343 ? (_341 << 4u) : _25.Load(min((min(_341, 2097151u) << 2u), 2147483584u));
                uint _359 = 68u + _358;
                uint _368 = 72u + _358;
                float _376 = asfloat(heap_bab(_346).Load(min(((_368 < _358) ? 72u : _368), 2147483584u)));
                uint _377 = 76u + _358;
                float _385 = asfloat(heap_bab(_346).Load(min(((_377 < _358) ? 76u : _377), 2147483584u)));
                uint _386 = 80u + _358;
                float _394 = asfloat(heap_bab(_346).Load(min(((_386 < _358) ? 80u : _386), 2147483584u)));
                uint _395 = 8u + _358;
                float _402 = asfloat(heap_bab(_346).Load(min(((_395 < _358) ? 8u : _395), 2147483584u)));
                uint _403 = 12u + _358;
                uint _412 = 16u + _358;
                float _419 = asfloat(heap_bab(_346).Load(min(((_412 < _358) ? 16u : _412), 2147483584u)));
                uint _420 = 20u + _358;
                float _428 = asfloat(heap_bab(_346).Load(min(((_420 < _358) ? 20u : _420), 2147483584u)));
                uint _429 = 24u + _358;
                float _437 = asfloat(heap_bab(_346).Load(min(((_429 < _358) ? 24u : _429), 2147483584u)));
                uint _438 = 28u + _358;
                float _446 = asfloat(heap_bab(_346).Load(min(((_438 < _358) ? 28u : _438), 2147483584u)));
                uint _447 = 32u + _358;
                float _454 = asfloat(heap_bab(_346).Load(min(((_447 < _358) ? 32u : _447), 2147483584u)));
                uint _455 = 36u + _358;
                float _463 = asfloat(heap_bab(_346).Load(min(((_455 < _358) ? 36u : _455), 2147483584u)));
                uint _464 = 40u + _358;
                float _472 = asfloat(heap_bab(_346).Load(min(((_464 < _358) ? 40u : _464), 2147483584u)));
                uint _473 = 44u + _358;
                float _481 = asfloat(heap_bab(_346).Load(min(((_473 < _358) ? 44u : _473), 2147483584u)));
                uint _482 = 48u + _358;
                float _490 = asfloat(heap_bab(_346).Load(min(((_482 < _358) ? 48u : _482), 2147483584u)));
                precise float _491 = _376 * clamp(_256, 0.0f, 1.0f);
                precise float _492 = asfloat(heap_bab(_346).Load(min(((_359 < _358) ? 68u : _359), 2147483584u))) * clamp(_253, 0.0f, 1.0f);
                precise float _493 = _394 + _394;
                precise float _494 = _385 + _385;
                uint _496 = uint(_491);
                uint _497 = uint(_492);
                uint _498 = WaveReadLaneFirst(asuint(_494));
                precise float _500 = 0.5f + float(_496);
                precise float _501 = (-0.0f) - _493;
                float _503 = mad(_501, _500, 1.0f);
                precise float _506 = 0.5f + float(_497);
                float _508 = asfloat(_498);
                float _509 = mad(_508, _506, -1.0f);
                float _511 = mad(_419, _509, mad(_428, _503, _437));
                float _512 = mad(_446, _509, mad(_454, _503, _463));
                float _513 = mad(_472, _509, mad(_503, _481, _490));
                uint _537;
                if (_331)
                {
                    _537 = asuint(heap_tex2d(_193).Load(int3(uint2(_497, _496), 0u)).x);
                }
                else
                {
                    _537 = 2147483647u & asuint(heap_tex2d(min(tbl_x_3008, NULL_SLOT)).Load(int3(uint2(_497, _496), 0u)).x);
                }
                uint _540 = min((_79 + 32u), 2147483584u) >> 2u;
                float4 _548 = asfloat(uint4(_88, _88, heap_bab(_80).Load((_540 + 2u) << 2u), heap_bab(_80).Load((_540 + 3u) << 2u)));
                precise float _556 = asfloat(heap_bab(_346).Load(min(((_403 < _358) ? 12u : _403), 2147483584u))) + 1.0f;
                precise float _562 = _556 - asfloat(_537);
                float3 _571 = asfloat(uint3(_88, _88, heap_bab(_80).Load(((min((_79 + 96u), 2147483584u) >> 2u) + 2u) << 2u)));
                float _572 = _571.z;
                float4 _586 = heap_tex2d(min(_24.Load(min((((_56 + 160u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(int3(uint2(_172, _149), 0u));
                float _588 = _586.x;
                float _589 = _586.y;
                float _590 = _586.z;
                float _591 = _586.w;
                uint _601 = _24.Load(min((((_56 + 544u) >> 5u) << 2u), 2147483584u));
                bool _603 = (_601 >> 31u) != 0u;
                uint _606 = _603 ? (_601 << 4u) : 0u;
                uint _607 = min((_603 ? HEAP_VIEW_SLOT : _601), NULL_SLOT);
                uint _613 = min((_606 + 192u), 2147483584u) >> 2u;
                float3 _623 = asfloat(uint3(heap_bab(_607).Load((_613) << 2u), heap_bab(_607).Load((_613 + 1u) << 2u), heap_bab(_607).Load((_613 + 2u) << 2u)));
                uint _640 = _24.Load(min((((_141 + 992u) >> 5u) << 2u), 2147483584u));
                bool _642 = (_640 >> 31u) != 0u;
                uint _645 = min((_642 ? HEAP_VIEW_SLOT : _640), NULL_SLOT);
                uint _656 = _642 ? (_640 << 4u) : _25.Load(min((min(_640, 2097151u) << 2u), 2147483584u));
                uint _657 = 1772u + _656;
                uint _666 = 1776u + _656;
                uint _703 = _24.Load(min((((_141 + 896u) >> 5u) << 2u), 2147483584u));
                bool _705 = (_703 >> 31u) != 0u;
                uint _708 = min((_705 ? HEAP_VIEW_SLOT : _703), NULL_SLOT);
                uint _719 = _705 ? (_703 << 4u) : _25.Load(min((min(_703, 2097151u) << 2u), 2147483584u));
                uint _720 = 1988u + _719;
                uint _729 = 1744u + _656;
                float _737 = asfloat(heap_bab(_645).Load(min(((_729 < _656) ? 1744u : _729), 2147483584u)));
                uint _754 = asuint(heap_buf4(min(_24.Load(min((((_141 + 1536u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(min((((16256u & (_149 << 7u)) | (127u & (_137 + _246))) | ((asuint(_548.z) << 14u) & 114688u)), 134217727u)).x);
                precise float _755 = 1.0f / _562;
                uint _756 = 1756u + _656;
                uint _765 = 1760u + _656;
                uint _774 = 1764u + _656;
                precise float _783 = _402 * _755;
                bool _784 = _402 == 0.0f;
                float _787 = (_784 || (_755 == 0.0f)) ? 0.0f : _783;
                uint _788 = asuint(_787);
                precise float _789 = (-0.0f) - _623.y;
                float _790 = mad(_787, _512, _789);
                precise float _791 = (-0.0f) - _623.x;
                float _792 = mad(_787, _511, _791);
                precise float _793 = _787 * _512;
                bool _794 = _787 == 0.0f;
                bool _795 = _512 == 0.0f;
                float _797 = (_794 || _795) ? 0.0f : _793;
                precise float _798 = _787 * _511;
                bool _799 = _511 == 0.0f;
                float _802 = mad(asfloat(heap_bab(_645).Load(min(((_765 < _656) ? 1760u : _765), 2147483584u))), _792, asfloat(heap_bab(_645).Load(min(((_657 < _656) ? 1772u : _657), 2147483584u))));
                float _803 = mad(asfloat(heap_bab(_645).Load(min(((_774 < _656) ? 1764u : _774), 2147483584u))), _790, asfloat(heap_bab(_645).Load(min(((_666 < _656) ? 1776u : _666), 2147483584u))));
                precise float _804 = asfloat(heap_bab(_645).Load(min(((_756 < _656) ? 1756u : _756), 2147483584u))) - _737;
                float4 _838 = heap_tex2d(min(_24.Load(min((((_141 + 3424u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).SampleLevel(_34, float2(_802, _803), 0.0f);
                float _840 = _838.x;
                uint _841 = 1796u + _719;
                uint _850 = heap_bab(_708).Load(min(((_841 < _719) ? 1796u : _841), 2147483584u));
                uint _851 = 1800u + _719;
                uint _860 = heap_bab(_708).Load(min(((_851 < _719) ? 1800u : _851), 2147483584u));
                uint _861 = 1804u + _719;
                uint _871 = 1944u + _719;
                uint _880 = 1948u + _719;
                uint _889 = 1952u + _719;
                float _897 = asfloat(heap_bab(_708).Load(min(((_889 < _719) ? 1952u : _889), 2147483584u)));
                uint _898 = 1956u + _719;
                float _906 = asfloat(heap_bab(_708).Load(min(((_898 < _719) ? 1956u : _898), 2147483584u)));
                uint _907 = 1960u + _719;
                float _915 = asfloat(heap_bab(_708).Load(min(((_907 < _719) ? 1960u : _907), 2147483584u)));
                uint _916 = 1964u + _719;
                float _924 = asfloat(heap_bab(_708).Load(min(((_916 < _719) ? 1964u : _916), 2147483584u)));
                uint _925 = 1968u + _719;
                float _933 = asfloat(heap_bab(_708).Load(min(((_925 < _719) ? 1968u : _925), 2147483584u)));
                uint _934 = 1972u + _719;
                uint _943 = 1976u + _719;
                uint _952 = 1980u + _719;
                float _961 = float(heap_bab(_708).Load(min(((_861 < _719) ? 1804u : _861), 2147483584u)));
                precise float _962 = asfloat(heap_bab(_708).Load(min(((_934 < _719) ? 1972u : _934), 2147483584u))) - _915;
                precise float _963 = asfloat(heap_bab(_708).Load(min(((_943 < _719) ? 1976u : _943), 2147483584u))) - _924;
                precise float _964 = asfloat(heap_bab(_708).Load(min(((_952 < _719) ? 1980u : _952), 2147483584u))) - _933;
                precise float _965 = 255.0f * _588;
                precise float _969 = 255.0f * _589;
                precise float _972 = 255.0f * _590;
                precise float _975 = 255.0f * _591;
                uint _983 = (uint((_589 == 0.0f) ? 0.0f : _969) << 8u) | uint((_588 == 0.0f) ? 0.0f : _965);
                precise float _997 = 0.5f + float((_754 >> 8u) & 255u);
                bool _998 = 1u == (1u & (asuint(heap_tex2d(min(_24.Load(min((((_141 + 1856u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(int3(uint2(_497, _496), 0u)).y) >> 3u));
                float _1000 = float((127u & uint((_591 == 0.0f) ? 0.0f : _975)) & 255u);
                precise float _1004 = 0.00390625f * _997;
                precise float _1009 = 0.0078740157186985015869140625f * _1000;
                float _1012 = (_1000 == 0.0f) ? 0.0f : _1009;
                float _1014 = mad(0.0004884005174972116947174072265625f, float(4095u & _983), -1.0f);
                precise float _1016 = 0.5f + float((_754 >> 16u) & 255u);
                precise float _1017 = _1012 * _1012;
                uint _1018 = asuint(_1017);
                float _1019 = mad(0.0004884005174972116947174072265625f, float((((uint((_590 == 0.0f) ? 0.0f : _972) << 16u) | _983) >> 12u) & 4095u), -1.0f);
                precise float _1021 = 1.0f - abs(_1014);
                precise float _1022 = 0.5f + float(_754 & 255u);
                float _1023 = rcp(_897);
                precise float _1027 = _1021 - abs(_1019);
                precise float _1028 = 0.00390625f * _1022;
                precise float _1029 = _1004 * 2.0f;
                precise float _1031 = _1029 + (-1.0f);
                precise float _1032 = (-0.0f) - _623.z;
                float _1033 = mad(_787, _513, _1032);
                precise float _1036 = (-0.0f) - _1027;
                float _1042 = clamp(((asuint(_1036) & 2147483647u) == 0u) ? _1036 : max(_1036, _1036), 0.0f, 1.0f);
                precise float _1043 = _1028 * 2.0f;
                precise float _1044 = _1043 + (-1.0f);
                precise float _1045 = _572 * _1031;
                uint _1046 = WaveReadLaneFirst(asuint(_1023));
                precise float _1047 = _1033 - _737;
                precise float _1048 = (-0.0f) - _1042;
                precise float _1051 = _572 * _1044;
                precise float _1052 = _961 * _1045;
                precise float _1053 = _1052 + _491;
                float _1056 = asfloat(_998 ? 1065353216u : 0u);
                precise float _1057 = 1.0f - _1056;
                precise float _1059 = ((0.0f <= _1019) ? _1048 : _1042) + _1019;
                precise float _1060 = _512 * _512;
                precise float _1061 = (-0.0f) - _804;
                precise float _1063 = _1057 - clamp(mad(_787, asfloat(heap_bab(_708).Load(min(((_871 < _719) ? 1944u : _871), 2147483584u))), asfloat(heap_bab(_708).Load(min(((_880 < _719) ? 1948u : _880), 2147483584u)))), 0.0f, 1.0f);
                precise float _1065 = _961 * _1051;
                precise float _1066 = _1065 + _492;
                uint _1067 = uint(_1053);
                precise float _1068 = ((0.0f <= _1014) ? _1048 : _1042) + _1014;
                precise float _1069 = _1059 * _1059;
                precise float _1072 = mad(_1061, heap_tex2d(min(_24.Load(min((((_141 + 1664u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).SampleLevel(_34, float2(_802, _803), 0.0f).x, _1047) - asfloat(heap_bab(_708).Load(min(((_720 < _719) ? 1988u : _720), 2147483584u)));
                uint _1073 = uint(_1066);
                float _1078 = ((asuint(_1063) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _1063);
                uint _1082 = (_1046 >> 23u) & 255u;
                bool _1087 = _1082 == 255u;
                bool _1088 = (_1046 & 8388607u) == 0u;
                uint _1094 = _1087 ? 9u : ((_1082 == 0u) ? (_1088 ? 6u : 7u) : 8u);
                float _1109 = mad(_962, _1078, _915);
                float _1110 = mad(_963, _1078, _924);
                float _1111 = mad(_964, _1078, _933);
                precise float _1113 = 0.5f + float(_1067);
                precise float _1114 = (-0.0f) - _897;
                float _1115 = mad(_1114, _840, _1072);
                precise float _1118 = 1.0f - _1110;
                float _1119 = mad(_501, _1113, 1.0f);
                float _1120 = rsqrt(mad(_513, _513, mad(_511, _511, _1060)));
                float _1121 = asfloat((((516u >> (((!_1088) && _1087) ? uint((_1046 & 4194304u) != 0u) : (((_1046 >> 31u) != 0u) ? (11u - _1094) : _1094))) & 1u) != 0u) ? (_1046 & 2147483647u) : _1046);
                float _1122 = _1121 * _1115;
                float _1127 = clamp(_1122, 0.0f, 1.0f);
                precise float _1128 = (-1.0f) + _1110;
                precise float _1129 = 1.0f - _1111;
                precise float _1130 = (-1.0f) + _1111;
                precise float _1131 = 1.0f - _1109;
                precise float _1132 = (-1.0f) + _1109;
                precise float _1133 = 0.5f + float(_1073);
                float _1134 = rsqrt(mad(_1027, _1027, mad(_1068, _1068, _1069)));
                precise float _1135 = _840 * _906;
                float _1140 = clamp(_1135, 0.0f, 1.0f);
                float _1144 = mad(_508, _1133, -1.0f);
                precise float _1148 = _1120 * _513;
                bool _1149 = _1120 == 0.0f;
                bool _1150 = _513 == 0.0f;
                float _1152 = (_1149 || _1150) ? 0.0f : _1148;
                precise float _1153 = _1120 * _512;
                float _1155 = (_1149 || _795) ? 0.0f : _1153;
                precise float _1156 = _1120 * _511;
                float _1158 = (_1149 || _799) ? 0.0f : _1156;
                precise float _1159 = 0.00390625f * _1016;
                uint _1160 = asuint(_1159);
                precise float _1170 = _787 * _513;
                float _1172 = (_794 || _1150) ? 0.0f : _1170;
                float _1173 = mad(mad(_1129, _1127, _1130), _1140, 1.0f);
                float _1174 = mad(mad(_1118, _1127, _1128), _1140, 1.0f);
                float _1175 = mad(mad(_1131, _1127, _1132), _1140, 1.0f);
                float _1176 = mad(_472, _1144, mad(_1119, _481, _490));
                float _1177 = mad(_446, _1144, mad(_454, _1119, _463));
                float _1178 = mad(_419, _1144, mad(_428, _1119, _437));
                precise float _1179 = _1134 * _1027;
                bool _1180 = _1134 == 0.0f;
                float _1183 = (_1180 || (_1027 == 0.0f)) ? 0.0f : _1179;
                uint _1184 = asuint(_1183);
                precise float _1185 = _1059 * _1134;
                float _1188 = ((_1059 == 0.0f) || _1180) ? 0.0f : _1185;
                uint _1189 = asuint(_1188);
                precise float _1190 = _1068 * _1134;
                float _1193 = ((_1068 == 0.0f) || _1180) ? 0.0f : _1190;
                uint _1194 = asuint(_1193);
                uint _1216;
                if (_331)
                {
                    _1216 = asuint(heap_tex2d(_193).Load(int3(uint2(_1073, _1067), 0u)).x);
                }
                else
                {
                    _1216 = 2147483647u & asuint(heap_tex2d(min(tbl_x_3008, NULL_SLOT)).Load(int3(uint2(_1073, _1067), 0u)).x);
                }
                precise float _1217 = _797 * _1188;
                bool _1219 = _1188 == 0.0f;
                precise float _1224 = _556 - asfloat(_1216);
                precise float _1225 = (-0.0f) - _1172;
                precise float _1226 = (-0.0f) - mad((_794 || _799) ? 0.0f : _798, _1193, ((_797 == 0.0f) || _1219) ? 0.0f : _1217);
                float _1227 = mad(_1225, _1183, _1226);
                precise float _1228 = 1.0f / _1224;
                precise float _1229 = _402 * _1228;
                float _1232 = (_784 || (_1228 == 0.0f)) ? 0.0f : _1229;
                precise float _1233 = _1232 * _1176;
                bool _1234 = _1232 == 0.0f;
                precise float _1238 = _1232 * _1177;
                precise float _1242 = _1232 * _1178;
                precise float _1248 = 1.0f / _961;
                precise float _1250 = 1.0f / _787;
                precise float _1251 = _492 * _1248;
                bool _1253 = _1248 == 0.0f;
                precise float _1256 = _491 * _1248;
                float _1260 = abs(mad((_1234 || (_1178 == 0.0f)) ? 0.0f : _1242, _1193, mad((_1234 || (_1177 == 0.0f)) ? 0.0f : _1238, _1188, mad((_1234 || (_1176 == 0.0f)) ? 0.0f : _1233, _1183, _1227))));
                precise float _1261 = _1260 * _1250;
                bool _1263 = _1250 == 0.0f;
                float _1265 = ((_1260 == 0.0f) || _1263) ? 0.0f : _1261;
                precise float _1266 = _1265 * _1265;
                precise float _1267 = (-10000.0f) * _1266;
                float _1272 = mad(exp2((_1266 == 0.0f) ? 0.0f : _1267), 0.75f, 0.25f);
                float _1275 = mad(_1272, _1045, ((_491 == 0.0f) || _1253) ? 0.0f : _1256);
                float _1276 = mad(_1272, _1051, ((_492 == 0.0f) || _1253) ? 0.0f : _1251);
                precise float _1277 = (-0.5f) + _1275;
                precise float _1279 = (-0.5f) + _1276;
                uint _1281;
                uint _1321;
                uint _1322;
                uint _1324;
                uint _1284;
                uint _1286;
                uint _1288;
                uint _1290;
                uint _1292;
                uint _1294;
                uint _1296;
                uint _1298;
                uint _1300;
                uint _1302;
                uint _1304;
                uint _1306;
                uint _1307;
                uint _1309;
                uint _1310;
                uint _1311;
                uint _1312;
                uint _1313;
                uint _1314;
                uint _1315;
                uint _1316;
                uint _1317;
                uint _1318;
                uint _1319;
                uint _1320;
                uint _1280 = 0u;
                uint _1282 = 4294967295u;
                uint _1285 = 4294967295u;
                uint _1287 = 4294967295u;
                uint _1289 = 4294967295u;
                uint _1291 = 0u;
                uint _1293 = 0u;
                uint _1295 = 0u;
                uint _1297 = 0u;
                uint _1299 = 4294967295u;
                uint _1301 = 4294967295u;
                uint _1303 = 0u;
                uint _1305 = 0u;
                for (;;)
                {
                    _1307 = 0u;
                    _1309 = _1282;
                    _1310 = _1285;
                    _1311 = _1287;
                    _1312 = _1289;
                    _1313 = _1291;
                    _1314 = _1293;
                    _1315 = _1295;
                    _1316 = _1297;
                    _1317 = _1299;
                    _1318 = _1301;
                    _1319 = _1303;
                    _1320 = _1305;
                    bool _1325;
                    for (;;)
                    {
                        _1321 = _850 + 4294967295u;
                        _1322 = _860 + 4294967295u;
                        _1324 = (int(_102) > int(0u)) ? 4294967295u : 0u;
                        _1325 = int(_102) < int(1u);
                        if (_1325)
                        {
                            _1284 = _1309;
                            _1286 = _1310;
                            _1288 = _1311;
                            _1290 = _1312;
                            _1292 = _1313;
                            _1294 = _1314;
                            _1296 = _1315;
                            _1298 = _1316;
                            _1300 = _1317;
                            _1302 = _1318;
                            _1304 = _1319;
                            _1306 = _1320;
                        }
                        else
                        {
                            uint _1328 = _1307 + uint(int(_1277));
                            uint _1329 = _1280 + uint(int(_1279));
                            uint _1331 = (int(_1328) < int(0u)) ? _1328 : 0u;
                            uint _1333 = (int(_1328) > int(0u)) ? _1328 : 0u;
                            uint _1335 = (int(_1333) < int(_1322)) ? _1333 : _1322;
                            uint _1339 = (int(_1329) < int(0u)) ? _1329 : 0u;
                            uint _1341 = (int(_1329) > int(0u)) ? _1329 : 0u;
                            uint _1343 = (int(_1341) < int(_1321)) ? _1341 : _1321;
                            uint _1347 = (_850 * ((int(_1331) > int(_1335)) ? _1331 : _1335)) + ((int(_1339) > int(_1343)) ? _1339 : _1343);
                            uint _1352;
                            uint _1354;
                            uint _1356;
                            uint _1358;
                            uint _1360;
                            uint _1362;
                            uint _1364;
                            uint _1366;
                            uint _1368;
                            uint _1370;
                            uint _1372;
                            uint _1374;
                            _1352 = _1309;
                            _1354 = _1310;
                            _1356 = _1311;
                            _1358 = _1312;
                            _1360 = _1313;
                            _1362 = _1314;
                            _1364 = _1315;
                            _1366 = _1316;
                            _1368 = _1317;
                            _1370 = _1318;
                            _1372 = _1319;
                            _1374 = _1320;
                            uint _1369;
                            uint _1375;
                            uint _1353;
                            uint _1355;
                            uint _1357;
                            uint _1359;
                            uint _1361;
                            uint _1363;
                            uint _1365;
                            uint _1367;
                            uint _1371;
                            uint _1373;
                            int _5853;
                            uint _5862;
                            uint _5865;
                            uint _5868;
                            uint _5871;
                            uint _5874;
                            uint _5877;
                            uint _5880;
                            uint _5883;
                            uint _5886;
                            uint _5889;
                            uint _5892;
                            uint _5895;
                            uint _1348 = 0u;
                            uint _1350 = 0u;
                            uint _1378;
                            uint _1422;
                            float _1423;
                            uint _1425;
                            bool _1426;
                            for (;;)
                            {
                                _1378 = ((_850 * _1350) * _860) + _1347;
                                uint _1379 = _1378 * 12u;
                                uint _1389 = tbl_x_1120;
                                bool _1391 = (_1389 >> 31u) != 0u;
                                uint _1402 = _1391 ? (_1389 << 4u) : _25.Load(min((min(_1389, 2097151u) << 2u), 2147483584u));
                                uint _1403 = _1379 + _1402;
                                uint _1406 = min((_1391 ? HEAP_VIEW_SLOT : _1389), NULL_SLOT);
                                uint _1410 = min(((_1403 < _1402) ? _1379 : _1403), 2147483584u) >> 2u;
                                float3 _1420 = asfloat(uint3(heap_bab(_1406).Load((_1410) << 2u), heap_bab(_1406).Load((_1410 + 1u) << 2u), heap_bab(_1406).Load((_1410 + 2u) << 2u)));
                                _1422 = asuint(_1420.x);
                                _1423 = _1420.y;
                                _1425 = asuint(_1420.z);
                                _1426 = 0.0f > _1423;
                                _5895 = _88;
                                _5892 = _88;
                                _5889 = _88;
                                _5886 = _88;
                                _5883 = _88;
                                _5880 = _88;
                                _5877 = _88;
                                _5874 = _88;
                                _5871 = _88;
                                _5868 = _88;
                                _5865 = _88;
                                _5862 = _88;
                                if (_1426)
                                {
                                    _5853 = 0;
                                    break;
                                }
                                float _1442 = mad(0.007843137718737125396728515625f, float((_1425 >> 8u) & 255u), -1.0f);
                                float _1444 = mad(0.007843137718737125396728515625f, float(_1425 & 255u), -1.0f);
                                float _1445 = mad(0.007843137718737125396728515625f, float((_1425 >> 16u) & 255u), -1.0f);
                                precise float _1446 = 0.5f + float((_1422 >> 13u) & 8191u);
                                precise float _1447 = 0.5f + float(8191u & _1422);
                                precise float _1448 = _1442 * _1442;
                                precise float _1450 = _394 * _1446;
                                float _1454 = ((_394 == 0.0f) || (_1446 == 0.0f)) ? 0.0f : _1450;
                                precise float _1455 = _385 * _1447;
                                float _1459 = ((_385 == 0.0f) || (_1447 == 0.0f)) ? 0.0f : _1455;
                                float _1462 = mad(_1454, -2.0f, 1.0f);
                                float _1464 = mad(_1459, 2.0f, -1.0f);
                                precise float _1466 = (-0.0f) - _1275;
                                float _1470 = rsqrt(mad(_1445, _1445, mad(_1444, _1444, _1448)));
                                precise float _1472 = (-0.0f) - _1276;
                                float _1474 = mad(_472, _1464, mad(_1462, _481, _490));
                                float _1475 = mad(_446, _1464, mad(_454, _1462, _463));
                                float _1476 = abs(mad(float(_860), _1454, _1466));
                                precise float _1477 = _1476 * _1476;
                                float _1478 = mad(_419, _1464, mad(_428, _1462, _437));
                                precise float _1479 = _1474 * _1423;
                                bool _1481 = _1423 == 0.0f;
                                precise float _1484 = _1475 * _1423;
                                precise float _1488 = _1470 * _1442;
                                bool _1489 = _1470 == 0.0f;
                                float _1492 = (_1489 || (_1442 == 0.0f)) ? 0.0f : _1488;
                                precise float _1493 = _1478 * _1423;
                                precise float _1497 = _1470 * _1444;
                                float _1502 = abs(mad(float(_850), _1459, _1472));
                                float _1503 = mad(_1502, _1502, _1477);
                                precise float _1504 = _1492 * _1188;
                                precise float _1508 = _1445 * _1470;
                                precise float _1512 = _1423 - _787;
                                precise float _1514 = (-2.8853900432586669921875f) * _1503;
                                float _1529 = exp2((_1503 == 0.0f) ? 0.0f : _1514);
                                float _1530 = mad(((_1445 == 0.0f) || _1489) ? 0.0f : _1508, _1183, mad((_1489 || (_1444 == 0.0f)) ? 0.0f : _1497, _1193, ((_1492 == 0.0f) || _1219) ? 0.0f : _1504));
                                float _1532 = abs(mad(((_1478 == 0.0f) || _1481) ? 0.0f : _1493, _1193, mad(((_1475 == 0.0f) || _1481) ? 0.0f : _1484, _1188, mad(((_1474 == 0.0f) || _1481) ? 0.0f : _1479, _1183, _1227))));
                                precise float _1533 = _1532 * _1250;
                                float _1536 = ((_1532 == 0.0f) || _1263) ? 0.0f : _1533;
                                float _1540 = ((asuint(_1530) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _1530);
                                uint _1541 = asuint(_1540);
                                precise float _1542 = _1536 * _1536;
                                precise float _1543 = 1.0f / ((((925353388u | _788) & 2147483647u) == 0u) ? asfloat(925353388u & _788) : max(9.9999997473787516355514526367188e-06f, _787));
                                float _1544 = abs(_1512);
                                precise float _1545 = _1544 + 1.0f;
                                precise float _1546 = _1540 * _1540;
                                precise float _1547 = (-500000.0f) * _1542;
                                precise float _1551 = 1.0f / _1545;
                                precise float _1552 = _1546 * _1529;
                                float _1556 = ((_1546 == 0.0f) || (_1529 == 0.0f)) ? 0.0f : _1552;
                                precise float _1557 = _1544 * _1543;
                                float _1562 = exp2((_1542 == 0.0f) ? 0.0f : _1547);
                                float _1570 = (((1056964608u | _1541) & 2147483647u) == 0u) ? asfloat(1056964608u & _1541) : max(0.5f, _1540);
                                precise float _1571 = (-0.0f) - (((_1544 == 0.0f) || (_1543 == 0.0f)) ? 0.0f : _1557);
                                precise float _1572 = 1.33333337306976318359375f * _1571;
                                precise float _1576 = ((_1571 == 0.0f) ? 0.0f : _1572) + 1.0f;
                                float _1577 = clamp(_1576, 0.0f, 1.0f);
                                precise float _1578 = _1556 * _1562;
                                float _1582 = ((_1556 == 0.0f) || (_1562 == 0.0f)) ? 0.0f : _1578;
                                precise float _1583 = _1570 * _1551;
                                float _1587 = ((_1570 == 0.0f) || (_1551 == 0.0f)) ? 0.0f : _1583;
                                uint _1588 = asuint(_1587);
                                precise float _1589 = _1582 * _1577;
                                float _1593 = ((_1582 == 0.0f) || (_1577 == 0.0f)) ? 0.0f : _1589;
                                uint _1594 = asuint(_1593);
                                float _1595 = asfloat(_1374);
                                _1375 = asuint((((_1588 | _1374) & 2147483647u) == 0u) ? asfloat(_1588 & _1374) : max(_1587, _1595));
                                _1369 = (_1587 > _1595) ? _1378 : _1368;
                                _5886 = _1369;
                                _5895 = _1375;
                                if (0.0f < _1593)
                                {
                                    bool _1608 = asfloat(_1364) < asfloat(_1366);
                                    precise float _1610 = _1593 + asfloat(_1372);
                                    uint _1616 = ((((_1378 + _1160) << 8u) >> 8u) * 12616645u) + 1013904223u;
                                    precise float _1619 = 1.0f / _1610;
                                    uint _1625 = (((((_1616 >> 12u) ^ _1616) << 8u) >> 8u) * 12616645u) + 1289706101u;
                                    bool _1632 = asfloat(_1362) < asfloat(_1608 ? _1364 : _1366);
                                    uint _1636 = (((((_1625 >> 12u) ^ _1625) << 8u) >> 8u) * 12616645u) + 1640531513u;
                                    uint _1638 = _1632 ? 2u : uint(_1608);
                                    float _1645 = float((16777215u & _1636) ^ (_1636 >> 12u));
                                    bool _1649 = asfloat(_1360) < asfloat(_1632 ? _1362 : ((1u == _1638) ? _1364 : _1366));
                                    precise float _1650 = 5.9604644775390625e-08f * _1645;
                                    float _1653 = (_1645 == 0.0f) ? 0.0f : _1650;
                                    uint _1654 = _1649 ? 3u : _1638;
                                    precise float _1655 = 1.0f / _1593;
                                    bool _1656 = 1u == _1654;
                                    float _1657 = log2(_1653);
                                    bool _1658 = 2u == _1654;
                                    precise float _1660 = _1657 * _1655;
                                    precise float _1665 = _1593 * _1619;
                                    bool _1676 = exp2(((_1657 == 0.0f) || (_1655 == 0.0f)) ? 0.0f : _1660) > asfloat(_1649 ? _1360 : (_1658 ? _1362 : (_1656 ? _1364 : _1366)));
                                    bool _1686 = (0u == _1654) && _1676;
                                    _1353 = _1676 ? (_1649 ? _1378 : _1352) : _1352;
                                    _1355 = _1676 ? (_1658 ? _1378 : _1354) : _1354;
                                    _1357 = _1676 ? (_1656 ? _1378 : _1356) : _1356;
                                    _1359 = _1676 ? (_1686 ? _1378 : _1358) : _1358;
                                    _1361 = _1676 ? (_1649 ? _1594 : _1360) : _1360;
                                    _1363 = _1676 ? (_1658 ? _1594 : _1362) : _1362;
                                    _1365 = _1676 ? (_1656 ? _1594 : _1364) : _1364;
                                    _1367 = _1676 ? (_1686 ? _1594 : _1366) : _1366;
                                    _1371 = (_1653 < (((_1593 == 0.0f) || (_1619 == 0.0f)) ? 0.0f : _1665)) ? _1378 : _1370;
                                    _1373 = asuint(_1610);
                                }
                                else
                                {
                                    _1353 = _1352;
                                    _1355 = _1354;
                                    _1357 = _1356;
                                    _1359 = _1358;
                                    _1361 = _1360;
                                    _1363 = _1362;
                                    _1365 = _1364;
                                    _1367 = _1366;
                                    _1371 = _1370;
                                    _1373 = _1372;
                                }
                                _5862 = _1353;
                                _5865 = _1355;
                                _5868 = _1357;
                                _5871 = _1359;
                                _5874 = _1361;
                                _5877 = _1363;
                                _5880 = _1365;
                                _5883 = _1367;
                                _5889 = _1371;
                                _5892 = _1373;
                                if (int(4294967295u) < int(_1422))
                                {
                                    _5853 = 1;
                                    break;
                                }
                                else
                                {
                                    uint _1351 = _1350 + 1u;
                                    uint _1349 = _1348 + 1u;
                                    if ((int(_1351) >= int(_102)) || (_1349 >= 4096u))
                                    {
                                        _5853 = 2;
                                        break;
                                    }
                                    else
                                    {
                                        _1348 = _1349;
                                        _1350 = _1351;
                                        _1352 = _1353;
                                        _1354 = _1355;
                                        _1356 = _1357;
                                        _1358 = _1359;
                                        _1360 = _1361;
                                        _1362 = _1363;
                                        _1364 = _1365;
                                        _1366 = _1367;
                                        _1368 = _1369;
                                        _1370 = _1371;
                                        _1372 = _1373;
                                        _1374 = _1375;
                                        continue;
                                    }
                                }
                            }
                            uint _6023;
                            uint _6024;
                            uint _6025;
                            uint _6026;
                            uint _6027;
                            uint _6028;
                            uint _6029;
                            uint _6030;
                            uint _6031;
                            uint _6032;
                            uint _6033;
                            uint _6034;
                            switch (_5853)
                            {
                                case 0:
                                {
                                    _6023 = _1352;
                                    _6024 = _1354;
                                    _6025 = _1356;
                                    _6026 = _1358;
                                    _6027 = _1360;
                                    _6028 = _1362;
                                    _6029 = _1364;
                                    _6030 = _1366;
                                    _6031 = _1368;
                                    _6032 = _1370;
                                    _6033 = _1372;
                                    _6034 = _1374;
                                    break;
                                }
                                case 1:
                                {
                                    _6023 = _5862;
                                    _6024 = _5865;
                                    _6025 = _5868;
                                    _6026 = _5871;
                                    _6027 = _5874;
                                    _6028 = _5877;
                                    _6029 = _5880;
                                    _6030 = _5883;
                                    _6031 = _5886;
                                    _6032 = _5889;
                                    _6033 = _5892;
                                    _6034 = _5895;
                                    break;
                                }
                                case 2:
                                {
                                    _6023 = _5862;
                                    _6024 = _5865;
                                    _6025 = _5868;
                                    _6026 = _5871;
                                    _6027 = _5874;
                                    _6028 = _5877;
                                    _6029 = _5880;
                                    _6030 = _5883;
                                    _6031 = _5886;
                                    _6032 = _5889;
                                    _6033 = _5892;
                                    _6034 = _5895;
                                    break;
                                }
                                default:
                                {
                                    _6023 = _88;
                                    _6024 = _88;
                                    _6025 = _88;
                                    _6026 = _88;
                                    _6027 = _88;
                                    _6028 = _88;
                                    _6029 = _88;
                                    _6030 = _88;
                                    _6031 = _88;
                                    _6032 = _88;
                                    _6033 = _88;
                                    _6034 = _88;
                                    break;
                                }
                            }
                            _1284 = _6023;
                            _1286 = _6024;
                            _1288 = _6025;
                            _1290 = _6026;
                            _1292 = _6027;
                            _1294 = _6028;
                            _1296 = _6029;
                            _1298 = _6030;
                            _1300 = _6031;
                            _1302 = _6032;
                            _1304 = _6033;
                            _1306 = _6034;
                        }
                        uint _1308 = _1307 + 1u;
                        if (_1308 == 2u)
                        {
                            break;
                        }
                        else
                        {
                            _1307 = _1308;
                            _1309 = _1284;
                            _1310 = _1286;
                            _1311 = _1288;
                            _1312 = _1290;
                            _1313 = _1292;
                            _1314 = _1294;
                            _1315 = _1296;
                            _1316 = _1298;
                            _1317 = _1300;
                            _1318 = _1302;
                            _1319 = _1304;
                            _1320 = _1306;
                            continue;
                        }
                    }
                    _1281 = _1280 + 1u;
                    if (_1281 == 2u)
                    {
                        break;
                    }
                    else
                    {
                        _1280 = _1281;
                        _1282 = _1284;
                        _1285 = _1286;
                        _1287 = _1288;
                        _1289 = _1290;
                        _1291 = _1292;
                        _1293 = _1294;
                        _1295 = _1296;
                        _1297 = _1298;
                        _1299 = _1300;
                        _1301 = _1302;
                        _1303 = _1304;
                        _1305 = _1306;
                        continue;
                    }
                }
                uint _2480;
                uint _2481;
                uint _2482;
                uint _2483;
                uint _2484;
                uint _2485;
                uint _2486;
                uint _2487;
                uint _2488;
                uint _2489;
                uint _2490;
                if (0.0f == asfloat(_1304))
                {
                    precise float _1717 = 0.5f - _1275;
                    uint _1719 = uint(int(_1275));
                    precise float _1721 = _1717 + floor(_1275);
                    uint _1722 = uint(int(_1276));
                    bool _1723 = uint(_1324 == 4294967295u) != 1u;
                    uint _2097;
                    uint _2098;
                    uint _2099;
                    uint _2100;
                    uint _2101;
                    uint _2102;
                    uint _2103;
                    uint _2104;
                    uint _2105;
                    uint _2106;
                    uint _2107;
                    uint _2108;
                    if (_1723)
                    {
                        _2097 = _1284;
                        _2098 = _1286;
                        _2099 = _1288;
                        _2100 = _1290;
                        _2101 = _1292;
                        _2102 = _1294;
                        _2103 = _1296;
                        _2104 = _1298;
                        _2105 = _1300;
                        _2106 = _1302;
                        _2107 = 0u;
                        _2108 = _1306;
                    }
                    else
                    {
                        precise float _1725 = 0.5f - _1276;
                        uint _1727 = (int(_1719) < int(0u)) ? _1719 : 0u;
                        uint _1729 = (int(_1719) > int(0u)) ? _1719 : 0u;
                        uint _1731 = (int(_1729) < int(_1322)) ? _1729 : _1322;
                        precise float _1734 = _1725 + floor(_1276);
                        uint _1740 = (((0.0f > _1734) ? 4294967295u : 0u) + _1722) + uint(0.0f < _1734);
                        uint _1743 = (int(_1740) < int(0u)) ? _1740 : 0u;
                        uint _1745 = (int(_1740) > int(0u)) ? _1740 : 0u;
                        uint _1747 = (int(_1745) < int(_1321)) ? _1745 : _1321;
                        uint _1750 = (_850 * ((int(_1727) > int(_1731)) ? _1727 : _1731)) + ((int(_1743) > int(_1747)) ? _1743 : _1747);
                        uint _1755;
                        uint _1757;
                        uint _1759;
                        uint _1761;
                        uint _1763;
                        uint _1765;
                        uint _1767;
                        uint _1769;
                        uint _1771;
                        uint _1773;
                        uint _1775;
                        uint _1777;
                        _1755 = _1284;
                        _1757 = _1286;
                        _1759 = _1288;
                        _1761 = _1290;
                        _1763 = _1292;
                        _1765 = _1294;
                        _1767 = _1296;
                        _1769 = _1298;
                        _1771 = _1300;
                        _1773 = _1302;
                        _1775 = 0u;
                        _1777 = _1306;
                        uint _1772;
                        uint _1778;
                        uint _1756;
                        uint _1758;
                        uint _1760;
                        uint _1762;
                        uint _1764;
                        uint _1766;
                        uint _1768;
                        uint _1770;
                        uint _1774;
                        uint _1776;
                        int _5859;
                        uint _5898;
                        uint _5901;
                        uint _5904;
                        uint _5907;
                        uint _5910;
                        uint _5913;
                        uint _5916;
                        uint _5919;
                        uint _5922;
                        uint _5925;
                        uint _5928;
                        uint _5931;
                        uint _1751 = 0u;
                        uint _1753 = 0u;
                        uint _1781;
                        uint _1824;
                        float _1825;
                        uint _1827;
                        bool _1828;
                        for (;;)
                        {
                            _1781 = ((_850 * _1753) * _860) + _1750;
                            uint _1782 = _1781 * 12u;
                            uint _1791 = tbl_x_1120;
                            bool _1793 = (_1791 >> 31u) != 0u;
                            uint _1804 = _1793 ? (_1791 << 4u) : _25.Load(min((min(_1791, 2097151u) << 2u), 2147483584u));
                            uint _1805 = _1782 + _1804;
                            uint _1808 = min((_1793 ? HEAP_VIEW_SLOT : _1791), NULL_SLOT);
                            uint _1812 = min(((_1805 < _1804) ? _1782 : _1805), 2147483584u) >> 2u;
                            float3 _1822 = asfloat(uint3(heap_bab(_1808).Load((_1812) << 2u), heap_bab(_1808).Load((_1812 + 1u) << 2u), heap_bab(_1808).Load((_1812 + 2u) << 2u)));
                            _1824 = asuint(_1822.x);
                            _1825 = _1822.y;
                            _1827 = asuint(_1822.z);
                            _1828 = 0.0f > _1825;
                            _5931 = _88;
                            _5928 = _88;
                            _5925 = _88;
                            _5922 = _88;
                            _5919 = _88;
                            _5916 = _88;
                            _5913 = _88;
                            _5910 = _88;
                            _5907 = _88;
                            _5904 = _88;
                            _5901 = _88;
                            _5898 = _88;
                            if (_1828)
                            {
                                _5859 = 0;
                                break;
                            }
                            float _1842 = mad(0.007843137718737125396728515625f, float((_1827 >> 8u) & 255u), -1.0f);
                            float _1843 = mad(0.007843137718737125396728515625f, float(_1827 & 255u), -1.0f);
                            float _1844 = mad(0.007843137718737125396728515625f, float((_1827 >> 16u) & 255u), -1.0f);
                            precise float _1845 = 0.5f + float((_1824 >> 13u) & 8191u);
                            precise float _1846 = 0.5f + float(8191u & _1824);
                            precise float _1847 = _1842 * _1842;
                            precise float _1849 = _394 * _1845;
                            float _1853 = ((_394 == 0.0f) || (_1845 == 0.0f)) ? 0.0f : _1849;
                            precise float _1854 = _385 * _1846;
                            float _1858 = ((_385 == 0.0f) || (_1846 == 0.0f)) ? 0.0f : _1854;
                            float _1861 = mad(_1853, -2.0f, 1.0f);
                            float _1862 = mad(_1858, 2.0f, -1.0f);
                            precise float _1864 = (-0.0f) - _1275;
                            float _1868 = rsqrt(mad(_1844, _1844, mad(_1843, _1843, _1847)));
                            precise float _1870 = (-0.0f) - _1276;
                            float _1872 = mad(_472, _1862, mad(_1861, _481, _490));
                            float _1873 = mad(_446, _1862, mad(_454, _1861, _463));
                            float _1874 = abs(mad(float(_860), _1853, _1864));
                            precise float _1875 = _1874 * _1874;
                            float _1876 = mad(_419, _1862, mad(_428, _1861, _437));
                            precise float _1877 = _1872 * _1825;
                            bool _1879 = _1825 == 0.0f;
                            precise float _1882 = _1873 * _1825;
                            precise float _1886 = _1868 * _1842;
                            bool _1887 = _1868 == 0.0f;
                            float _1890 = (_1887 || (_1842 == 0.0f)) ? 0.0f : _1886;
                            precise float _1891 = _1876 * _1825;
                            precise float _1895 = _1868 * _1843;
                            float _1900 = abs(mad(float(_850), _1858, _1870));
                            float _1901 = mad(_1900, _1900, _1875);
                            precise float _1902 = _1890 * _1188;
                            precise float _1906 = _1844 * _1868;
                            precise float _1910 = _1825 - _787;
                            precise float _1912 = (-2.8853900432586669921875f) * _1901;
                            float _1924 = exp2((_1901 == 0.0f) ? 0.0f : _1912);
                            float _1925 = mad(((_1844 == 0.0f) || _1887) ? 0.0f : _1906, _1183, mad((_1887 || (_1843 == 0.0f)) ? 0.0f : _1895, _1193, ((_1890 == 0.0f) || _1219) ? 0.0f : _1902));
                            float _1927 = abs(mad(((_1876 == 0.0f) || _1879) ? 0.0f : _1891, _1193, mad(((_1873 == 0.0f) || _1879) ? 0.0f : _1882, _1188, mad(((_1872 == 0.0f) || _1879) ? 0.0f : _1877, _1183, _1227))));
                            precise float _1928 = _1927 * _1250;
                            float _1931 = ((_1927 == 0.0f) || _1263) ? 0.0f : _1928;
                            float _1935 = ((asuint(_1925) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _1925);
                            uint _1936 = asuint(_1935);
                            precise float _1937 = _1931 * _1931;
                            precise float _1938 = 1.0f / ((((925353388u | _788) & 2147483647u) == 0u) ? asfloat(925353388u & _788) : max(9.9999997473787516355514526367188e-06f, _787));
                            float _1939 = abs(_1910);
                            precise float _1940 = _1939 + 1.0f;
                            precise float _1941 = _1935 * _1935;
                            precise float _1942 = (-500000.0f) * _1937;
                            precise float _1945 = 1.0f / _1940;
                            precise float _1946 = _1941 * _1924;
                            float _1950 = ((_1941 == 0.0f) || (_1924 == 0.0f)) ? 0.0f : _1946;
                            precise float _1951 = _1939 * _1938;
                            float _1956 = exp2((_1937 == 0.0f) ? 0.0f : _1942);
                            float _1963 = (((1056964608u | _1936) & 2147483647u) == 0u) ? asfloat(1056964608u & _1936) : max(0.5f, _1935);
                            precise float _1964 = (-0.0f) - (((_1939 == 0.0f) || (_1938 == 0.0f)) ? 0.0f : _1951);
                            precise float _1965 = 1.33333337306976318359375f * _1964;
                            precise float _1968 = ((_1964 == 0.0f) ? 0.0f : _1965) + 1.0f;
                            float _1969 = clamp(_1968, 0.0f, 1.0f);
                            precise float _1970 = _1950 * _1956;
                            float _1974 = ((_1950 == 0.0f) || (_1956 == 0.0f)) ? 0.0f : _1970;
                            precise float _1975 = _1963 * _1945;
                            float _1979 = ((_1963 == 0.0f) || (_1945 == 0.0f)) ? 0.0f : _1975;
                            uint _1980 = asuint(_1979);
                            precise float _1981 = _1974 * _1969;
                            float _1985 = ((_1974 == 0.0f) || (_1969 == 0.0f)) ? 0.0f : _1981;
                            uint _1986 = asuint(_1985);
                            float _1987 = asfloat(_1777);
                            _1778 = asuint((((_1980 | _1777) & 2147483647u) == 0u) ? asfloat(_1980 & _1777) : max(_1979, _1987));
                            _1772 = (_1979 > _1987) ? _1781 : _1771;
                            _5922 = _1772;
                            _5931 = _1778;
                            if (0.0f < _1985)
                            {
                                bool _2000 = asfloat(_1767) < asfloat(_1769);
                                precise float _2002 = _1985 + asfloat(_1775);
                                uint _2007 = ((((_1781 + _1160) << 8u) >> 8u) * 12616645u) + 1013904223u;
                                precise float _2009 = 1.0f / _2002;
                                uint _2015 = (((((_2007 >> 12u) ^ _2007) << 8u) >> 8u) * 12616645u) + 1289706101u;
                                bool _2021 = asfloat(_1765) < asfloat(_2000 ? _1767 : _1769);
                                uint _2025 = (((((_2015 >> 12u) ^ _2015) << 8u) >> 8u) * 12616645u) + 1640531513u;
                                uint _2026 = _2021 ? 2u : uint(_2000);
                                float _2032 = float((16777215u & _2025) ^ (_2025 >> 12u));
                                bool _2036 = asfloat(_1763) < asfloat(_2021 ? _1765 : ((1u == _2026) ? _1767 : _1769));
                                precise float _2037 = 5.9604644775390625e-08f * _2032;
                                float _2039 = (_2032 == 0.0f) ? 0.0f : _2037;
                                uint _2040 = _2036 ? 3u : _2026;
                                precise float _2041 = 1.0f / _1985;
                                bool _2042 = 1u == _2040;
                                float _2043 = log2(_2039);
                                bool _2044 = 2u == _2040;
                                precise float _2046 = _2043 * _2041;
                                precise float _2051 = _1985 * _2009;
                                bool _2062 = exp2(((_2043 == 0.0f) || (_2041 == 0.0f)) ? 0.0f : _2046) > asfloat(_2036 ? _1763 : (_2044 ? _1765 : (_2042 ? _1767 : _1769)));
                                bool _2072 = (0u == _2040) && _2062;
                                _1756 = _2062 ? (_2036 ? _1781 : _1755) : _1755;
                                _1758 = _2062 ? (_2044 ? _1781 : _1757) : _1757;
                                _1760 = _2062 ? (_2042 ? _1781 : _1759) : _1759;
                                _1762 = _2062 ? (_2072 ? _1781 : _1761) : _1761;
                                _1764 = _2062 ? (_2036 ? _1986 : _1763) : _1763;
                                _1766 = _2062 ? (_2044 ? _1986 : _1765) : _1765;
                                _1768 = _2062 ? (_2042 ? _1986 : _1767) : _1767;
                                _1770 = _2062 ? (_2072 ? _1986 : _1769) : _1769;
                                _1774 = (_2039 < (((_1985 == 0.0f) || (_2009 == 0.0f)) ? 0.0f : _2051)) ? _1781 : _1773;
                                _1776 = asuint(_2002);
                            }
                            else
                            {
                                _1756 = _1755;
                                _1758 = _1757;
                                _1760 = _1759;
                                _1762 = _1761;
                                _1764 = _1763;
                                _1766 = _1765;
                                _1768 = _1767;
                                _1770 = _1769;
                                _1774 = _1773;
                                _1776 = _1775;
                            }
                            _5898 = _1756;
                            _5901 = _1758;
                            _5904 = _1760;
                            _5907 = _1762;
                            _5910 = _1764;
                            _5913 = _1766;
                            _5916 = _1768;
                            _5919 = _1770;
                            _5925 = _1774;
                            _5928 = _1776;
                            if (int(4294967295u) < int(_1824))
                            {
                                _5859 = 1;
                                break;
                            }
                            else
                            {
                                uint _1754 = _1753 + 1u;
                                uint _1752 = _1751 + 1u;
                                if ((int(_1754) >= int(_102)) || (_1752 >= 4096u))
                                {
                                    _5859 = 2;
                                    break;
                                }
                                else
                                {
                                    _1751 = _1752;
                                    _1753 = _1754;
                                    _1755 = _1756;
                                    _1757 = _1758;
                                    _1759 = _1760;
                                    _1761 = _1762;
                                    _1763 = _1764;
                                    _1765 = _1766;
                                    _1767 = _1768;
                                    _1769 = _1770;
                                    _1771 = _1772;
                                    _1773 = _1774;
                                    _1775 = _1776;
                                    _1777 = _1778;
                                    continue;
                                }
                            }
                        }
                        uint _6011;
                        uint _6012;
                        uint _6013;
                        uint _6014;
                        uint _6015;
                        uint _6016;
                        uint _6017;
                        uint _6018;
                        uint _6019;
                        uint _6020;
                        uint _6021;
                        uint _6022;
                        switch (_5859)
                        {
                            case 0:
                            {
                                _6011 = _1755;
                                _6012 = _1757;
                                _6013 = _1759;
                                _6014 = _1761;
                                _6015 = _1763;
                                _6016 = _1765;
                                _6017 = _1767;
                                _6018 = _1769;
                                _6019 = _1771;
                                _6020 = _1773;
                                _6021 = _1775;
                                _6022 = _1777;
                                break;
                            }
                            case 1:
                            {
                                _6011 = _5898;
                                _6012 = _5901;
                                _6013 = _5904;
                                _6014 = _5907;
                                _6015 = _5910;
                                _6016 = _5913;
                                _6017 = _5916;
                                _6018 = _5919;
                                _6019 = _5922;
                                _6020 = _5925;
                                _6021 = _5928;
                                _6022 = _5931;
                                break;
                            }
                            case 2:
                            {
                                _6011 = _5898;
                                _6012 = _5901;
                                _6013 = _5904;
                                _6014 = _5907;
                                _6015 = _5910;
                                _6016 = _5913;
                                _6017 = _5916;
                                _6018 = _5919;
                                _6019 = _5922;
                                _6020 = _5925;
                                _6021 = _5928;
                                _6022 = _5931;
                                break;
                            }
                            default:
                            {
                                _6011 = _88;
                                _6012 = _88;
                                _6013 = _88;
                                _6014 = _88;
                                _6015 = _88;
                                _6016 = _88;
                                _6017 = _88;
                                _6018 = _88;
                                _6019 = _88;
                                _6020 = _88;
                                _6021 = _88;
                                _6022 = _88;
                                break;
                            }
                        }
                        _2097 = _6011;
                        _2098 = _6012;
                        _2099 = _6013;
                        _2100 = _6014;
                        _2101 = _6015;
                        _2102 = _6016;
                        _2103 = _6017;
                        _2104 = _6018;
                        _2105 = _6019;
                        _2106 = _6020;
                        _2107 = _6021;
                        _2108 = _6022;
                    }
                    uint _5980;
                    uint _5983;
                    uint _5986;
                    uint _5989;
                    uint _5992;
                    uint _5995;
                    uint _5998;
                    uint _6001;
                    uint _6004;
                    uint _6007;
                    uint _6010;
                    if (0.0f == asfloat(_2107))
                    {
                        uint _5979;
                        uint _5982;
                        uint _5985;
                        uint _5988;
                        uint _5991;
                        uint _5994;
                        uint _5997;
                        uint _6000;
                        uint _6003;
                        uint _6006;
                        uint _6009;
                        if (_1723)
                        {
                            _5979 = _2097;
                            _5982 = _2098;
                            _5985 = _2099;
                            _5988 = _2100;
                            _5991 = _2101;
                            _5994 = _2102;
                            _5997 = _2103;
                            _6000 = _2104;
                            _6003 = _2105;
                            _6006 = _2106;
                            _6009 = _2107;
                        }
                        else
                        {
                            uint _2116 = (((0.0f > _1721) ? 4294967295u : 0u) + _1719) + uint(0.0f < _1721);
                            uint _2118 = (int(_2116) < int(0u)) ? _2116 : 0u;
                            uint _2120 = (int(_2116) > int(0u)) ? _2116 : 0u;
                            uint _2122 = (int(_2120) < int(_1322)) ? _2120 : _1322;
                            uint _2126 = (int(_1722) < int(0u)) ? _1722 : 0u;
                            uint _2128 = (int(_1722) > int(0u)) ? _1722 : 0u;
                            uint _2130 = (int(_2128) < int(_1321)) ? _2128 : _1321;
                            uint _2134 = (_850 * ((int(_2118) > int(_2122)) ? _2118 : _2122)) + ((int(_2126) > int(_2130)) ? _2126 : _2130);
                            uint _2139;
                            uint _2141;
                            uint _2143;
                            uint _2145;
                            uint _2147;
                            uint _2149;
                            uint _2151;
                            uint _2153;
                            uint _2155;
                            uint _2157;
                            uint _2159;
                            _2139 = _2097;
                            _2141 = _2098;
                            _2143 = _2099;
                            _2145 = _2100;
                            _2147 = _2101;
                            _2149 = _2102;
                            _2151 = _2103;
                            _2153 = _2104;
                            _2155 = _2105;
                            _2157 = _2106;
                            _2159 = 0u;
                            uint _2156;
                            uint _2162;
                            uint _2140;
                            uint _2142;
                            uint _2144;
                            uint _2146;
                            uint _2148;
                            uint _2150;
                            uint _2152;
                            uint _2154;
                            uint _2158;
                            uint _2160;
                            int _5861;
                            uint _5934;
                            uint _5937;
                            uint _5940;
                            uint _5943;
                            uint _5946;
                            uint _5949;
                            uint _5952;
                            uint _5955;
                            uint _5958;
                            uint _5961;
                            uint _5964;
                            uint _2135 = 0u;
                            uint _2137 = 0u;
                            uint _2161 = _2108;
                            uint _2165;
                            uint _2208;
                            float _2209;
                            uint _2211;
                            bool _2212;
                            for (;;)
                            {
                                _2165 = ((_850 * _2137) * _860) + _2134;
                                uint _2166 = _2165 * 12u;
                                uint _2175 = tbl_x_1120;
                                bool _2177 = (_2175 >> 31u) != 0u;
                                uint _2188 = _2177 ? (_2175 << 4u) : _25.Load(min((min(_2175, 2097151u) << 2u), 2147483584u));
                                uint _2189 = _2166 + _2188;
                                uint _2192 = min((_2177 ? HEAP_VIEW_SLOT : _2175), NULL_SLOT);
                                uint _2196 = min(((_2189 < _2188) ? _2166 : _2189), 2147483584u) >> 2u;
                                float3 _2206 = asfloat(uint3(heap_bab(_2192).Load((_2196) << 2u), heap_bab(_2192).Load((_2196 + 1u) << 2u), heap_bab(_2192).Load((_2196 + 2u) << 2u)));
                                _2208 = asuint(_2206.x);
                                _2209 = _2206.y;
                                _2211 = asuint(_2206.z);
                                _2212 = 0.0f > _2209;
                                _5964 = _88;
                                _5961 = _88;
                                _5958 = _88;
                                _5955 = _88;
                                _5952 = _88;
                                _5949 = _88;
                                _5946 = _88;
                                _5943 = _88;
                                _5940 = _88;
                                _5937 = _88;
                                _5934 = _88;
                                if (_2212)
                                {
                                    _5861 = 0;
                                    break;
                                }
                                float _2226 = mad(0.007843137718737125396728515625f, float((_2211 >> 8u) & 255u), -1.0f);
                                float _2227 = mad(0.007843137718737125396728515625f, float(_2211 & 255u), -1.0f);
                                float _2228 = mad(0.007843137718737125396728515625f, float((_2211 >> 16u) & 255u), -1.0f);
                                precise float _2229 = 0.5f + float((_2208 >> 13u) & 8191u);
                                precise float _2230 = 0.5f + float(8191u & _2208);
                                precise float _2231 = _2226 * _2226;
                                precise float _2234 = _394 * _2229;
                                float _2238 = ((_394 == 0.0f) || (_2229 == 0.0f)) ? 0.0f : _2234;
                                precise float _2239 = _385 * _2230;
                                float _2243 = ((_385 == 0.0f) || (_2230 == 0.0f)) ? 0.0f : _2239;
                                float _2245 = mad(_2238, -2.0f, 1.0f);
                                float _2246 = mad(_2243, 2.0f, -1.0f);
                                precise float _2248 = (-0.0f) - _1275;
                                precise float _2250 = (-0.0f) - _1276;
                                float _2254 = rsqrt(mad(_2228, _2228, mad(_2227, _2227, _2231)));
                                float _2256 = abs(mad(float(_860), _2238, _2248));
                                precise float _2257 = _2256 * _2256;
                                float _2258 = mad(_472, _2246, mad(_2245, _481, _490));
                                float _2259 = mad(_446, _2246, mad(_454, _2245, _463));
                                float _2260 = mad(_419, _2246, mad(_428, _2245, _437));
                                float _2261 = abs(mad(float(_850), _2243, _2250));
                                float _2262 = mad(_2261, _2261, _2257);
                                precise float _2263 = _2258 * _2209;
                                bool _2265 = _2209 == 0.0f;
                                precise float _2268 = _2259 * _2209;
                                precise float _2272 = _2254 * _2226;
                                bool _2273 = _2254 == 0.0f;
                                float _2276 = (_2273 || (_2226 == 0.0f)) ? 0.0f : _2272;
                                precise float _2277 = _2260 * _2209;
                                precise float _2281 = _2254 * _2227;
                                precise float _2286 = _2228 * _2254;
                                precise float _2290 = _2276 * _1188;
                                precise float _2301 = (-2.8853900432586669921875f) * _2262;
                                precise float _2306 = _2209 - _787;
                                float _2308 = mad(((_2228 == 0.0f) || _2273) ? 0.0f : _2286, _1183, mad((_2273 || (_2227 == 0.0f)) ? 0.0f : _2281, _1193, ((_2276 == 0.0f) || _1219) ? 0.0f : _2290));
                                float _2310 = abs(mad(((_2260 == 0.0f) || _2265) ? 0.0f : _2277, _1193, mad(((_2259 == 0.0f) || _2265) ? 0.0f : _2268, _1188, mad(((_2258 == 0.0f) || _2265) ? 0.0f : _2263, _1183, _1227))));
                                precise float _2311 = _2310 * _1250;
                                float _2314 = ((_2310 == 0.0f) || _1263) ? 0.0f : _2311;
                                float _2315 = exp2((_2262 == 0.0f) ? 0.0f : _2301);
                                float _2319 = ((asuint(_2308) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _2308);
                                uint _2320 = asuint(_2319);
                                precise float _2321 = _2314 * _2314;
                                precise float _2322 = 1.0f / ((((925353388u | _788) & 2147483647u) == 0u) ? asfloat(925353388u & _788) : max(9.9999997473787516355514526367188e-06f, _787));
                                float _2323 = abs(_2306);
                                precise float _2324 = _2323 + 1.0f;
                                precise float _2325 = _2319 * _2319;
                                precise float _2326 = (-500000.0f) * _2321;
                                precise float _2329 = 1.0f / _2324;
                                precise float _2330 = _2325 * _2315;
                                float _2334 = ((_2325 == 0.0f) || (_2315 == 0.0f)) ? 0.0f : _2330;
                                precise float _2335 = _2323 * _2322;
                                float _2340 = exp2((_2321 == 0.0f) ? 0.0f : _2326);
                                float _2347 = (((1056964608u | _2320) & 2147483647u) == 0u) ? asfloat(1056964608u & _2320) : max(0.5f, _2319);
                                precise float _2348 = (-0.0f) - (((_2323 == 0.0f) || (_2322 == 0.0f)) ? 0.0f : _2335);
                                precise float _2349 = 1.33333337306976318359375f * _2348;
                                precise float _2352 = ((_2348 == 0.0f) ? 0.0f : _2349) + 1.0f;
                                float _2353 = clamp(_2352, 0.0f, 1.0f);
                                precise float _2354 = _2334 * _2340;
                                float _2358 = ((_2334 == 0.0f) || (_2340 == 0.0f)) ? 0.0f : _2354;
                                precise float _2359 = _2347 * _2329;
                                float _2363 = ((_2347 == 0.0f) || (_2329 == 0.0f)) ? 0.0f : _2359;
                                uint _2364 = asuint(_2363);
                                precise float _2365 = _2358 * _2353;
                                float _2369 = ((_2358 == 0.0f) || (_2353 == 0.0f)) ? 0.0f : _2365;
                                uint _2370 = asuint(_2369);
                                float _2371 = asfloat(_2161);
                                _2162 = asuint((((_2364 | _2161) & 2147483647u) == 0u) ? asfloat(_2364 & _2161) : max(_2363, _2371));
                                _2156 = (_2363 > _2371) ? _2165 : _2155;
                                _5958 = _2156;
                                if (0.0f < _2369)
                                {
                                    bool _2384 = asfloat(_2151) < asfloat(_2153);
                                    precise float _2386 = _2369 + asfloat(_2159);
                                    uint _2391 = ((((_2165 + _1160) << 8u) >> 8u) * 12616645u) + 1013904223u;
                                    precise float _2393 = 1.0f / _2386;
                                    uint _2399 = (((((_2391 >> 12u) ^ _2391) << 8u) >> 8u) * 12616645u) + 1289706101u;
                                    bool _2405 = asfloat(_2149) < asfloat(_2384 ? _2151 : _2153);
                                    uint _2409 = (((((_2399 >> 12u) ^ _2399) << 8u) >> 8u) * 12616645u) + 1640531513u;
                                    uint _2410 = _2405 ? 2u : uint(_2384);
                                    float _2416 = float((16777215u & _2409) ^ (_2409 >> 12u));
                                    bool _2420 = asfloat(_2147) < asfloat(_2405 ? _2149 : ((1u == _2410) ? _2151 : _2153));
                                    precise float _2421 = 5.9604644775390625e-08f * _2416;
                                    float _2423 = (_2416 == 0.0f) ? 0.0f : _2421;
                                    uint _2424 = _2420 ? 3u : _2410;
                                    precise float _2425 = 1.0f / _2369;
                                    bool _2426 = 1u == _2424;
                                    float _2427 = log2(_2423);
                                    bool _2428 = 2u == _2424;
                                    precise float _2430 = _2427 * _2425;
                                    precise float _2435 = _2369 * _2393;
                                    bool _2446 = exp2(((_2427 == 0.0f) || (_2425 == 0.0f)) ? 0.0f : _2430) > asfloat(_2420 ? _2147 : (_2428 ? _2149 : (_2426 ? _2151 : _2153)));
                                    bool _2456 = (0u == _2424) && _2446;
                                    _2140 = _2446 ? (_2420 ? _2165 : _2139) : _2139;
                                    _2142 = _2446 ? (_2428 ? _2165 : _2141) : _2141;
                                    _2144 = _2446 ? (_2426 ? _2165 : _2143) : _2143;
                                    _2146 = _2446 ? (_2456 ? _2165 : _2145) : _2145;
                                    _2148 = _2446 ? (_2420 ? _2370 : _2147) : _2147;
                                    _2150 = _2446 ? (_2428 ? _2370 : _2149) : _2149;
                                    _2152 = _2446 ? (_2426 ? _2370 : _2151) : _2151;
                                    _2154 = _2446 ? (_2456 ? _2370 : _2153) : _2153;
                                    _2158 = (_2423 < (((_2369 == 0.0f) || (_2393 == 0.0f)) ? 0.0f : _2435)) ? _2165 : _2157;
                                    _2160 = asuint(_2386);
                                }
                                else
                                {
                                    _2140 = _2139;
                                    _2142 = _2141;
                                    _2144 = _2143;
                                    _2146 = _2145;
                                    _2148 = _2147;
                                    _2150 = _2149;
                                    _2152 = _2151;
                                    _2154 = _2153;
                                    _2158 = _2157;
                                    _2160 = _2159;
                                }
                                _5934 = _2140;
                                _5937 = _2142;
                                _5940 = _2144;
                                _5943 = _2146;
                                _5946 = _2148;
                                _5949 = _2150;
                                _5952 = _2152;
                                _5955 = _2154;
                                _5961 = _2158;
                                _5964 = _2160;
                                if (int(4294967295u) < int(_2208))
                                {
                                    _5861 = 1;
                                    break;
                                }
                                else
                                {
                                    uint _2138 = _2137 + 1u;
                                    uint _2136 = _2135 + 1u;
                                    if ((int(_2138) >= int(_102)) || (_2136 >= 4096u))
                                    {
                                        _5861 = 2;
                                        break;
                                    }
                                    else
                                    {
                                        _2135 = _2136;
                                        _2137 = _2138;
                                        _2139 = _2140;
                                        _2141 = _2142;
                                        _2143 = _2144;
                                        _2145 = _2146;
                                        _2147 = _2148;
                                        _2149 = _2150;
                                        _2151 = _2152;
                                        _2153 = _2154;
                                        _2155 = _2156;
                                        _2157 = _2158;
                                        _2159 = _2160;
                                        _2161 = _2162;
                                        continue;
                                    }
                                }
                            }
                            uint _5978;
                            uint _5981;
                            uint _5984;
                            uint _5987;
                            uint _5990;
                            uint _5993;
                            uint _5996;
                            uint _5999;
                            uint _6002;
                            uint _6005;
                            uint _6008;
                            switch (_5861)
                            {
                                case 0:
                                {
                                    _5978 = _2139;
                                    _5981 = _2141;
                                    _5984 = _2143;
                                    _5987 = _2145;
                                    _5990 = _2147;
                                    _5993 = _2149;
                                    _5996 = _2151;
                                    _5999 = _2153;
                                    _6002 = _2155;
                                    _6005 = _2157;
                                    _6008 = _2159;
                                    break;
                                }
                                case 1:
                                {
                                    _5978 = _5934;
                                    _5981 = _5937;
                                    _5984 = _5940;
                                    _5987 = _5943;
                                    _5990 = _5946;
                                    _5993 = _5949;
                                    _5996 = _5952;
                                    _5999 = _5955;
                                    _6002 = _5958;
                                    _6005 = _5961;
                                    _6008 = _5964;
                                    break;
                                }
                                case 2:
                                {
                                    _5978 = _5934;
                                    _5981 = _5937;
                                    _5984 = _5940;
                                    _5987 = _5943;
                                    _5990 = _5946;
                                    _5993 = _5949;
                                    _5996 = _5952;
                                    _5999 = _5955;
                                    _6002 = _5958;
                                    _6005 = _5961;
                                    _6008 = _5964;
                                    break;
                                }
                                default:
                                {
                                    _5978 = _88;
                                    _5981 = _88;
                                    _5984 = _88;
                                    _5987 = _88;
                                    _5990 = _88;
                                    _5993 = _88;
                                    _5996 = _88;
                                    _5999 = _88;
                                    _6002 = _88;
                                    _6005 = _88;
                                    _6008 = _88;
                                    break;
                                }
                            }
                            _5979 = _5978;
                            _5982 = _5981;
                            _5985 = _5984;
                            _5988 = _5987;
                            _5991 = _5990;
                            _5994 = _5993;
                            _5997 = _5996;
                            _6000 = _5999;
                            _6003 = _6002;
                            _6006 = _6005;
                            _6009 = _6008;
                        }
                        _5980 = _5979;
                        _5983 = _5982;
                        _5986 = _5985;
                        _5989 = _5988;
                        _5992 = _5991;
                        _5995 = _5994;
                        _5998 = _5997;
                        _6001 = _6000;
                        _6004 = _6003;
                        _6007 = _6006;
                        _6010 = _6009;
                    }
                    else
                    {
                        _5980 = _2097;
                        _5983 = _2098;
                        _5986 = _2099;
                        _5989 = _2100;
                        _5992 = _2101;
                        _5995 = _2102;
                        _5998 = _2103;
                        _6001 = _2104;
                        _6004 = _2105;
                        _6007 = _2106;
                        _6010 = _2107;
                    }
                    _2480 = _5980;
                    _2481 = _5983;
                    _2482 = _5986;
                    _2483 = _5989;
                    _2484 = _5992;
                    _2485 = _5995;
                    _2486 = _5998;
                    _2487 = _6001;
                    _2488 = _6004;
                    _2489 = _6007;
                    _2490 = _6010;
                }
                else
                {
                    _2480 = _1284;
                    _2481 = _1286;
                    _2482 = _1288;
                    _2483 = _1290;
                    _2484 = _1292;
                    _2485 = _1294;
                    _2486 = _1296;
                    _2487 = _1298;
                    _2488 = _1300;
                    _2489 = _1302;
                    _2490 = _1304;
                }
                uint _2491 = 1u + _172;
                uint _2493 = 1u + _149;
                uint _2507 = min(_24.Load(min((((_141 + 3200u) >> 5u) << 2u), 2147483584u)), NULL_SLOT);
                float4 _2510 = heap_tex2d(_2507).Load(int3(uint2(_2491, _149), 0u));
                float4 _2515 = heap_tex2d(_2507).Load(int3(uint2(4294967295u + _172, _149), 0u));
                float4 _2520 = heap_tex2d(_2507).Load(int3(uint2(_172, _2493), 0u));
                float4 _2525 = heap_tex2d(_2507).Load(int3(uint2(_172, 4294967295u + _149), 0u));
                float4 _2530 = heap_tex2d(_2507).Load(int3(uint2(_172, _149), 0u));
                float _2535 = mad(_2510.y, 2.0f, -1.0f);
                float _2536 = mad(_2515.y, 2.0f, -1.0f);
                float _2537 = mad(_2510.x, 2.0f, -1.0f);
                float _2538 = mad(_2520.y, 2.0f, -1.0f);
                float _2539 = mad(_2510.z, 2.0f, -1.0f);
                precise float _2540 = _1188 * _2535;
                float _2544 = mad(_2515.x, 2.0f, -1.0f);
                precise float _2545 = _1188 * _2536;
                float _2549 = mad(_2515.z, 2.0f, -1.0f);
                float _2550 = mad(_2525.y, 2.0f, -1.0f);
                float _2552 = mad(_2520.x, 2.0f, -1.0f);
                precise float _2554 = _1188 * _2538;
                float _2558 = mad(_2520.z, 2.0f, -1.0f);
                float _2560 = mad(_2525.x, 2.0f, -1.0f);
                float _2563 = mad(_2525.z, 2.0f, -1.0f);
                precise float _2565 = _1188 * _2550;
                float _2569 = mad(_2530.y, 2.0f, -1.0f);
                float _2571 = mad(_2530.x, 2.0f, -1.0f);
                precise float _2575 = _2569 * _2569;
                float _2576 = mad(_2530.z, 2.0f, -1.0f);
                float _2577 = asfloat((0.0f < mad(_1183, _2539, mad(_1193, _2537, (_1219 || (_2535 == 0.0f)) ? 0.0f : _2540))) ? 1065353216u : 0u);
                precise float _2583 = _2535 * _2535;
                precise float _2584 = 0.800000011920928955078125f * _2577;
                float _2586 = (_2577 == 0.0f) ? 0.0f : _2584;
                float _2587 = asfloat((0.0f < mad(_1183, _2549, mad(_1193, _2544, (_1219 || (_2536 == 0.0f)) ? 0.0f : _2545))) ? 1065353216u : 0u);
                precise float _2593 = _2536 * _2536;
                precise float _2595 = 0.800000011920928955078125f * _2587;
                float _2597 = (_2587 == 0.0f) ? 0.0f : _2595;
                float _2599 = asfloat((0.0f < mad(_1183, _2558, mad(_1193, _2552, (_1219 || (_2538 == 0.0f)) ? 0.0f : _2554))) ? 1065353216u : 0u);
                precise float _2603 = _2538 * _2538;
                float _2605 = asfloat((0.0f < mad(_1183, _2563, mad(_1193, _2560, (_1219 || (_2550 == 0.0f)) ? 0.0f : _2565))) ? 1065353216u : 0u);
                precise float _2609 = 0.800000011920928955078125f * _2599;
                float _2611 = (_2599 == 0.0f) ? 0.0f : _2609;
                precise float _2615 = _2550 * _2550;
                precise float _2619 = 0.800000011920928955078125f * _2605;
                float _2621 = (_2605 == 0.0f) ? 0.0f : _2619;
                float _2627 = mad(_2621, _2550, mad(_2611, _2538, mad(_2597, _2536, mad(_2586, _2535, _2569))));
                precise float _2628 = 1.0f / mad(0.800000011920928955078125f, _2605, mad(0.800000011920928955078125f, _2599, mad(0.800000011920928955078125f, _2587, mad(0.800000011920928955078125f, _2577, 1.0f))));
                float _2631 = mad(_2621, _2560, mad(_2611, _2552, mad(_2597, _2544, mad(_2586, _2537, _2571))));
                float _2635 = mad(_2621, _2563, mad(_2611, _2558, mad(_2597, _2549, mad(_2586, _2539, _2576))));
                uint _2636 = (4294967295u != _2489) ? _2489 : _2488;
                precise float _2638 = _2627 * _2628;
                bool _2640 = _2628 == 0.0f;
                float _2642 = ((_2627 == 0.0f) || _2640) ? 0.0f : _2638;
                precise float _2646 = _2631 * _2628;
                float _2649 = ((_2631 == 0.0f) || _2640) ? 0.0f : _2646;
                precise float _2650 = _2642 * _2642;
                precise float _2652 = _2635 * _2628;
                float _2655 = ((_2635 == 0.0f) || _2640) ? 0.0f : _2652;
                float _2657 = mad(_2621, sqrt(mad(_2563, _2563, mad(_2560, _2560, _2615))), mad(_2611, sqrt(mad(_2558, _2558, mad(_2552, _2552, _2603))), mad(_2597, sqrt(mad(_2549, _2549, mad(_2544, _2544, _2593))), mad(_2586, sqrt(mad(_2539, _2539, mad(_2537, _2537, _2583))), sqrt(mad(_2576, _2576, mad(_2571, _2571, _2575)))))));
                precise float _2659 = _2657 * _2628;
                float _2662 = ((_2657 == 0.0f) || _2640) ? 0.0f : _2659;
                float _2663 = rsqrt(mad(_2655, _2655, mad(_2649, _2649, _2650)));
                precise float _2664 = _2662 * _2642;
                bool _2665 = _2662 == 0.0f;
                float _2668 = (_2665 || (_2642 == 0.0f)) ? 0.0f : _2664;
                precise float _2669 = _2662 * _2649;
                float _2672 = (_2665 || (_2649 == 0.0f)) ? 0.0f : _2669;
                precise float _2673 = _2662 * _2655;
                float _2676 = (_2665 || (_2655 == 0.0f)) ? 0.0f : _2673;
                precise float _2677 = _2668 * _2663;
                bool _2679 = _2663 == 0.0f;
                float _2681 = ((_2668 == 0.0f) || _2679) ? 0.0f : _2677;
                precise float _2682 = _2672 * _2663;
                float _2685 = ((_2672 == 0.0f) || _2679) ? 0.0f : _2682;
                precise float _2686 = _2676 * _2663;
                float _2689 = ((_2676 == 0.0f) || _2679) ? 0.0f : _2686;
                precise float _2690 = _2681 * _2681;
                float _2693 = sqrt(mad(_2689, _2689, mad(_2685, _2685, _2690)));
                uint _2813;
                uint _2814;
                uint _2815;
                uint _2816;
                uint _2817;
                if (1.0f > _2693)
                {
                    float2 _2703 = asfloat(uint2(_88, heap_bab(_607).Load(((min((_606 + 80u), 2147483584u) >> 2u) + 1u) << 2u)));
                    float _2704 = _2703.y;
                    precise float _2705 = 0.0500000007450580596923828125f * _2704;
                    float _2708 = (_2704 == 0.0f) ? 0.0f : _2705;
                    precise float _2709 = _376 * _2708;
                    float _2713 = ((_376 == 0.0f) || (_2708 == 0.0f)) ? 0.0f : _2709;
                    precise float _2714 = _2713 * _1250;
                    uint _2730;
                    if (_998)
                    {
                        _2730 = (uint2(_88, heap_bab(_80).Load(((min((_79 + 224u), 2147483584u) >> 2u) + 1u) << 2u))).y;
                    }
                    else
                    {
                        _2730 = asuint(_2642);
                    }
                    uint _2733;
                    if (_998)
                    {
                        _2733 = _2730;
                    }
                    else
                    {
                        _2733 = asuint(_100.w);
                    }
                    float _2749 = asfloat(heap_bab(_80).Load(min((_79 + 224u), 2147483584u)));
                    float _2750 = log2(_2693);
                    precise float _2752 = asfloat(_2733) - _2749;
                    float _2753 = mad(_2752, clamp(((_2713 == 0.0f) || _1263) ? 0.0f : _2714, 0.0f, 1.0f), _2749);
                    precise float _2754 = _2753 * _2750;
                    float _2759 = exp2(((_2753 == 0.0f) || (_2750 == 0.0f)) ? 0.0f : _2754);
                    precise float _2761 = (-1.0f) + _2759;
                    float _2762 = mad(asfloat(uint4(_88, _88, _88, heap_bab(_80).Load(((min((_79 + 208u), 2147483584u) >> 2u) + 3u) << 2u))).w, _2761, 1.0f);
                    uint _2807;
                    uint _2808;
                    uint _2809;
                    if (0.0f < _2762)
                    {
                        float _2764 = rcp(_2759);
                        float _2765 = _2681 * _2764;
                        precise float _2770 = (-0.0f) - _2681;
                        float _2772 = _2685 * _2764;
                        precise float _2776 = (-0.0f) - _2685;
                        float _2778 = _2689 * _2764;
                        precise float _2782 = (-0.0f) - _2689;
                        float _2784 = mad(mad(_2764, _2770, _1188), _2762, _2765);
                        float _2785 = mad(mad(_2764, _2776, _1193), _2762, _2772);
                        float _2786 = mad(mad(_2764, _2782, _1183), _2762, _2778);
                        float _2787 = _2784 * _2784;
                        float _2790 = rsqrt(mad(_2786, _2786, mad(_2785, _2785, _2787)));
                        float _2791 = _2790 * _2785;
                        float _2797 = _2784 * _2790;
                        float _2802 = _2786 * _2790;
                        _2807 = asuint(_2802);
                        _2808 = asuint(_2791);
                        _2809 = asuint(_2797);
                    }
                    else
                    {
                        _2807 = _1184;
                        _2808 = _1194;
                        _2809 = _1189;
                    }
                    precise float _2810 = 1.0f - _2762;
                    _2813 = _2807;
                    _2814 = asuint(_2759);
                    _2815 = _2808;
                    _2816 = _2809;
                    _2817 = asuint(clamp(_2810, 0.0f, 1.0f));
                }
                else
                {
                    _2813 = _1184;
                    _2814 = asuint(_2693);
                    _2815 = _1194;
                    _2816 = _1189;
                    _2817 = 3212836864u;
                }
                float _2819 = asfloat(_2817);
                precise float _2820 = _2819 * _2819;
                precise float _2821 = (-0.0f) - _2819;
                float _2822 = mad(_2821, _2819, 1.0f);
                float _2823 = asfloat(_2815);
                float _2824 = 2.094395160675048828125f * _2823;
                float _2827 = _2824;
                float _2828 = asfloat(_2813);
                float _2829 = _2828 * _2828;
                precise float _2830 = (-0.0f) - _2820;
                float _2831 = mad(_2830, _2819, 1.0f);
                precise float _2832 = _2822 + _2822;
                precise float _2834 = 0.48860251903533935546875f * _2831;
                float _2837 = _2834;
                float _2838 = asfloat(_2816);
                float _2839 = 2.094395160675048828125f * _2838;
                float _2841 = _2839;
                precise float _2842 = (-0.0f) - _2832;
                float _2843 = mad(3.0f, mad(_2830, _2820, 1.0f), _2842);
                float _2845 = 0.85808551311492919921875f * _2823;
                float _2847 = _2845;
                float _2848 = mad(_2829, 0.74312388896942138671875f, -0.24770796298980712890625f);
                precise float _2851 = 0.88622701168060302734375f * _2822;
                float _2854 = _2851;
                float _2855 = _2841 * _2837;
                float _2859 = _2855;
                float _2860 = 2.094395160675048828125f * _2828;
                float _2862 = _2860;
                float _2863 = _2847 * _2828;
                float _2866 = _2863;
                float _2867 = _2847 * _2838;
                float _2869 = _2867;
                float _2870 = _2862 * _2837;
                float _2873 = _2870;
                float _2874 = _2866 * _2843;
                float _2878 = _2874;
                float _2879 = _2838 * _2838;
                float _2880 = _2827 * _2837;
                float _2883 = _2880;
                float _2884 = _2869 * _2843;
                float _2887 = _2884;
                float _2888 = (-0.0f) - _2879;
                float _2889 = mad(_2823, _2823, _2888);
                float _2890 = 0.429042756557464599609375f * _2889;
                float _2893 = _2890;
                float _2894 = _2893 * _2843;
                float _2897 = _2894;
                float _2898 = 0.85808551311492919921875f * _2838;
                float _2899 = _2898;
                float _2900 = _2899 * _2828;
                float _2903 = _2900;
                float _2904 = _2903 * _2843;
                float _2907 = _2904;
                float _2908 = _2848 * _2843;
                float _2911 = _2908;
                uint _3199;
                uint _2917;
                uint _2919;
                uint _2921;
                uint _2923;
                uint _2912 = 0u;
                uint _2914 = _2487;
                uint _2916 = 0u;
                uint _2918 = 0u;
                uint _2920 = 0u;
                uint _2922 = 0u;
                float _2924;
                bool _2925;
                for (;;)
                {
                    _2924 = asfloat(_2914);
                    _2925 = 0.0f < _2924;
                    uint _3195;
                    uint _3196;
                    uint _3197;
                    uint _3198;
                    if (_2925)
                    {
                        uint _2929 = (_2912 == 3u) ? _2480 : ((_2912 == 2u) ? _2481 : _2483);
                        uint _5974;
                        uint _5975;
                        uint _5976;
                        uint _5977;
                        if (4294967295u != _2929)
                        {
                            uint _2931 = _2929 * 56u;
                            uint _2942 = tbl_x_1056;
                            bool _2944 = (_2942 >> 31u) != 0u;
                            uint _2955 = _2944 ? (_2942 << 4u) : _25.Load(min((min(_2942, 2097151u) << 2u), 2147483584u));
                            uint _2956 = _2931 + _2955;
                            uint _2959 = min((_2944 ? HEAP_VIEW_SLOT : _2942), NULL_SLOT);
                            uint _2963 = min(((_2956 < _2955) ? _2931 : _2956), 2147483584u) >> 2u;
                            float4 _2976 = asfloat(uint4(heap_bab(_2959).Load((_2963) << 2u), heap_bab(_2959).Load((_2963 + 1u) << 2u), heap_bab(_2959).Load((_2963 + 2u) << 2u), heap_bab(_2959).Load((_2963 + 3u) << 2u)));
                            uint _2978 = asuint(_2976.x);
                            uint _2980 = asuint(_2976.y);
                            uint _2982 = asuint(_2976.z);
                            uint _2984 = asuint(_2976.w);
                            uint _2985 = _2931 + 16u;
                            uint _2986 = _2985 + _2955;
                            uint _2990 = min(((_2986 < _2955) ? _2985 : _2986), 2147483584u) >> 2u;
                            float4 _3003 = asfloat(uint4(heap_bab(_2959).Load((_2990) << 2u), heap_bab(_2959).Load((_2990 + 1u) << 2u), heap_bab(_2959).Load((_2990 + 2u) << 2u), heap_bab(_2959).Load((_2990 + 3u) << 2u)));
                            uint _3005 = asuint(_3003.x);
                            uint _3007 = asuint(_3003.y);
                            uint _3009 = asuint(_3003.z);
                            uint _3011 = asuint(_3003.w);
                            uint _3012 = _2931 + 32u;
                            uint _3013 = _3012 + _2955;
                            uint _3017 = min(((_3013 < _2955) ? _3012 : _3013), 2147483584u) >> 2u;
                            float4 _3030 = asfloat(uint4(heap_bab(_2959).Load((_3017) << 2u), heap_bab(_2959).Load((_3017 + 1u) << 2u), heap_bab(_2959).Load((_3017 + 2u) << 2u), heap_bab(_2959).Load((_3017 + 3u) << 2u)));
                            uint _3032 = asuint(_3030.x);
                            uint _3034 = asuint(_3030.y);
                            uint _3036 = asuint(_3030.z);
                            uint _3038 = asuint(_3030.w);
                            uint _3039 = _2931 + 48u;
                            uint _3040 = _3039 + _2955;
                            uint _3044 = min(((_3040 < _2955) ? _3039 : _3040), 2147483584u) >> 2u;
                            float2 _3051 = asfloat(uint2(heap_bab(_2959).Load((_3044) << 2u), heap_bab(_2959).Load((_3044 + 1u) << 2u)));
                            uint _3053 = asuint(_3051.x);
                            precise float _3057 = _2924 + asfloat(_2916);
                            float _3145 = mad(spvUnpackHalf2x16(_3053).x, _2911, mad(spvUnpackHalf2x16(_3036).x, _2887, mad(spvUnpackHalf2x16(_3032).x, _2907, mad(spvUnpackHalf2x16(_3011 >> 16u).x, _2897, mad(spvUnpackHalf2x16(_3009).x, _2878, mad(spvUnpackHalf2x16(_3005).x, _2873, mad(spvUnpackHalf2x16(_2982).x, _2859, mad(spvUnpackHalf2x16(_2980 >> 16u).x, _2883, mad(spvUnpackHalf2x16(_2978).x, _2854, 0.0f)))))))));
                            float _3150 = mad(spvUnpackHalf2x16(_3053 >> 16u).x, _2911, mad(spvUnpackHalf2x16(_3036 >> 16u).x, _2887, mad(spvUnpackHalf2x16(_3034 >> 16u).x, _2897, mad(spvUnpackHalf2x16(_3032 >> 16u).x, _2907, mad(spvUnpackHalf2x16(_3009 >> 16u).x, _2878, mad(spvUnpackHalf2x16(_3005 >> 16u).x, _2873, mad(spvUnpackHalf2x16(_2984 >> 16u).x, _2883, mad(spvUnpackHalf2x16(_2982 >> 16u).x, _2859, mad(spvUnpackHalf2x16(_2978 >> 16u).x, _2854, 0.0f)))))))));
                            float _3154 = mad(spvUnpackHalf2x16(asuint(_3051.y)).x, _2911, mad(spvUnpackHalf2x16(_3038 >> 16u).x, _2897, mad(spvUnpackHalf2x16(_3038).x, _2887, mad(spvUnpackHalf2x16(_3034).x, _2907, mad(spvUnpackHalf2x16(_3011).x, _2878, mad(spvUnpackHalf2x16(_3007 >> 16u).x, _2883, mad(spvUnpackHalf2x16(_3007).x, _2873, mad(spvUnpackHalf2x16(_2984).x, _2859, mad(spvUnpackHalf2x16(_2980).x, _2854, 0.0f)))))))));
                            float _3159 = ((asuint(_3145) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _3145);
                            float _3164 = ((asuint(_3150) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _3150);
                            float _3169 = ((asuint(_3154) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _3154);
                            _5974 = asuint(_3057);
                            _5975 = asuint(mad(asfloat((1.0f < _3169) ? asuint(sqrt(_3169)) : asuint(_3169)), _2924, asfloat(_2918)));
                            _5976 = asuint(mad(asfloat((1.0f < _3164) ? asuint(sqrt(_3164)) : asuint(_3164)), _2924, asfloat(_2920)));
                            _5977 = asuint(mad(asfloat((1.0f < _3159) ? asuint(sqrt(_3159)) : asuint(_3159)), _2924, asfloat(_2922)));
                        }
                        else
                        {
                            _5974 = _2916;
                            _5975 = _2918;
                            _5976 = _2920;
                            _5977 = _2922;
                        }
                        _3195 = _5974;
                        _3196 = _5975;
                        _3197 = _5976;
                        _3198 = _5977;
                    }
                    else
                    {
                        _3195 = _2916;
                        _3196 = _2918;
                        _3197 = _2920;
                        _3198 = _2922;
                    }
                    _3199 = _2912 + 1u;
                    bool _3200 = _3199 == 2u;
                    bool _3201 = _3199 == 3u;
                    float _3204 = asfloat(_3201 ? _2484 : (_3200 ? _2485 : _2486));
                    if (0.0f < _3204)
                    {
                        uint _3207 = _3201 ? _2480 : (_3200 ? _2481 : _2482);
                        uint _5970;
                        uint _5971;
                        uint _5972;
                        uint _5973;
                        if (4294967295u != _3207)
                        {
                            uint _3209 = _3207 * 56u;
                            uint _3218 = tbl_x_1056;
                            bool _3220 = (_3218 >> 31u) != 0u;
                            uint _3231 = _3220 ? (_3218 << 4u) : _25.Load(min((min(_3218, 2097151u) << 2u), 2147483584u));
                            uint _3232 = _3209 + _3231;
                            uint _3235 = min((_3220 ? HEAP_VIEW_SLOT : _3218), NULL_SLOT);
                            uint _3239 = min(((_3232 < _3231) ? _3209 : _3232), 2147483584u) >> 2u;
                            float4 _3252 = asfloat(uint4(heap_bab(_3235).Load((_3239) << 2u), heap_bab(_3235).Load((_3239 + 1u) << 2u), heap_bab(_3235).Load((_3239 + 2u) << 2u), heap_bab(_3235).Load((_3239 + 3u) << 2u)));
                            uint _3254 = asuint(_3252.x);
                            uint _3256 = asuint(_3252.y);
                            uint _3258 = asuint(_3252.z);
                            uint _3260 = asuint(_3252.w);
                            uint _3261 = _3209 + 16u;
                            uint _3262 = _3261 + _3231;
                            uint _3266 = min(((_3262 < _3231) ? _3261 : _3262), 2147483584u) >> 2u;
                            float4 _3279 = asfloat(uint4(heap_bab(_3235).Load((_3266) << 2u), heap_bab(_3235).Load((_3266 + 1u) << 2u), heap_bab(_3235).Load((_3266 + 2u) << 2u), heap_bab(_3235).Load((_3266 + 3u) << 2u)));
                            uint _3281 = asuint(_3279.x);
                            uint _3283 = asuint(_3279.y);
                            uint _3285 = asuint(_3279.z);
                            uint _3287 = asuint(_3279.w);
                            uint _3288 = _3209 + 32u;
                            uint _3289 = _3288 + _3231;
                            uint _3293 = min(((_3289 < _3231) ? _3288 : _3289), 2147483584u) >> 2u;
                            float4 _3306 = asfloat(uint4(heap_bab(_3235).Load((_3293) << 2u), heap_bab(_3235).Load((_3293 + 1u) << 2u), heap_bab(_3235).Load((_3293 + 2u) << 2u), heap_bab(_3235).Load((_3293 + 3u) << 2u)));
                            uint _3308 = asuint(_3306.x);
                            uint _3310 = asuint(_3306.y);
                            uint _3312 = asuint(_3306.z);
                            uint _3314 = asuint(_3306.w);
                            uint _3315 = _3209 + 48u;
                            uint _3316 = _3315 + _3231;
                            uint _3320 = min(((_3316 < _3231) ? _3315 : _3316), 2147483584u) >> 2u;
                            float2 _3327 = asfloat(uint2(heap_bab(_3235).Load((_3320) << 2u), heap_bab(_3235).Load((_3320 + 1u) << 2u)));
                            uint _3329 = asuint(_3327.x);
                            precise float _3333 = _3204 + asfloat(_3195);
                            float _3421 = mad(spvUnpackHalf2x16(_3329).x, _2911, mad(spvUnpackHalf2x16(_3312).x, _2887, mad(spvUnpackHalf2x16(_3308).x, _2907, mad(spvUnpackHalf2x16(_3287 >> 16u).x, _2897, mad(spvUnpackHalf2x16(_3285).x, _2878, mad(spvUnpackHalf2x16(_3281).x, _2873, mad(spvUnpackHalf2x16(_3258).x, _2859, mad(spvUnpackHalf2x16(_3256 >> 16u).x, _2883, mad(spvUnpackHalf2x16(_3254).x, _2854, 0.0f)))))))));
                            float _3426 = mad(spvUnpackHalf2x16(_3329 >> 16u).x, _2911, mad(spvUnpackHalf2x16(_3312 >> 16u).x, _2887, mad(spvUnpackHalf2x16(_3310 >> 16u).x, _2897, mad(spvUnpackHalf2x16(_3308 >> 16u).x, _2907, mad(spvUnpackHalf2x16(_3285 >> 16u).x, _2878, mad(spvUnpackHalf2x16(_3281 >> 16u).x, _2873, mad(spvUnpackHalf2x16(_3260 >> 16u).x, _2883, mad(spvUnpackHalf2x16(_3258 >> 16u).x, _2859, mad(spvUnpackHalf2x16(_3254 >> 16u).x, _2854, 0.0f)))))))));
                            float _3430 = mad(spvUnpackHalf2x16(asuint(_3327.y)).x, _2911, mad(spvUnpackHalf2x16(_3314 >> 16u).x, _2897, mad(spvUnpackHalf2x16(_3314).x, _2887, mad(spvUnpackHalf2x16(_3310).x, _2907, mad(spvUnpackHalf2x16(_3287).x, _2878, mad(spvUnpackHalf2x16(_3283 >> 16u).x, _2883, mad(spvUnpackHalf2x16(_3283).x, _2873, mad(spvUnpackHalf2x16(_3260).x, _2859, mad(spvUnpackHalf2x16(_3256).x, _2854, 0.0f)))))))));
                            float _3435 = ((asuint(_3421) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _3421);
                            float _3440 = ((asuint(_3426) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _3426);
                            float _3445 = ((asuint(_3430) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _3430);
                            _5970 = asuint(_3333);
                            _5971 = asuint(mad(asfloat((1.0f < _3445) ? asuint(sqrt(_3445)) : asuint(_3445)), _3204, asfloat(_3196)));
                            _5972 = asuint(mad(asfloat((1.0f < _3440) ? asuint(sqrt(_3440)) : asuint(_3440)), _3204, asfloat(_3197)));
                            _5973 = asuint(mad(asfloat((1.0f < _3435) ? asuint(sqrt(_3435)) : asuint(_3435)), _3204, asfloat(_3198)));
                        }
                        else
                        {
                            _5970 = _3195;
                            _5971 = _3196;
                            _5972 = _3197;
                            _5973 = _3198;
                        }
                        _2917 = _5970;
                        _2919 = _5971;
                        _2921 = _5972;
                        _2923 = _5973;
                    }
                    else
                    {
                        _2917 = _3195;
                        _2919 = _3196;
                        _2921 = _3197;
                        _2923 = _3198;
                    }
                    uint _2913 = _3199 + 1u;
                    if (_2913 == 4u)
                    {
                        break;
                    }
                    else
                    {
                        _2912 = _2913;
                        _2914 = (_2913 == 3u) ? _2484 : _2485;
                        _2916 = _2917;
                        _2918 = _2919;
                        _2920 = _2921;
                        _2922 = _2923;
                        continue;
                    }
                }
                float _3473 = asfloat(_2917);
                bool _3474 = 0.0f < _3473;
                uint _3567;
                uint _3568;
                uint _3569;
                if (_3474)
                {
                    precise float _3475 = 1.0f / _3473;
                    uint _3485 = tbl_x_736;
                    bool _3487 = (_3485 >> 31u) != 0u;
                    float _3506 = asfloat(heap_bab(min((_3487 ? HEAP_VIEW_SLOT : _3485), NULL_SLOT)).Load(min((_3487 ? (_3485 << 4u) : _25.Load(min((min(_3485, 2097151u) << 2u), 2147483584u))), 2147483584u)));
                    float _3507 = asfloat(_2923);
                    float _3508 = _3507 * _3475;
                    float _3512 = _3508;
                    float _3514 = asfloat(_2921);
                    float _3515 = _3514 * _3475;
                    float _3518 = _3515;
                    float _3520 = asfloat(_2919);
                    float _3521 = _3520 * _3475;
                    float _3524 = _3521;
                    float _3526 = _3512 * _3512;
                    float _3529 = _3518 * _3518;
                    float _3531 = _3524 * _3524;
                    float _3535 = asfloat((1.0f < _3512) ? asuint(_3526) : asuint(_3512));
                    float _3536 = 0.3183098733425140380859375f * _3535;
                    float _3539 = _3536;
                    float _3542 = asfloat((1.0f < _3518) ? asuint(_3529) : asuint(_3518));
                    float _3543 = 0.3183098733425140380859375f * _3542;
                    float _3545 = _3543;
                    float _3547 = asfloat((1.0f < _3524) ? asuint(_3531) : asuint(_3524));
                    float _3548 = 0.3183098733425140380859375f * _3547;
                    float _3550 = _3548;
                    float _3551 = _3506 * _3539;
                    float _3557 = _3506 * _3545;
                    float _3562 = _3506 * _3550;
                    _3567 = asuint(_3551);
                    _3568 = asuint(_3557);
                    _3569 = asuint(_3562);
                }
                else
                {
                    _3567 = _2480;
                    _3568 = _2481;
                    _3569 = _2482;
                }
                uint _3857;
                uint _3858;
                uint _3859;
                if (_3474)
                {
                    _3857 = _3567;
                    _3858 = _3568;
                    _3859 = _3569;
                }
                else
                {
                    uint _3570 = _2636 * 56u;
                    uint _3579 = tbl_x_1056;
                    bool _3581 = (_3579 >> 31u) != 0u;
                    uint _3592 = _3581 ? (_3579 << 4u) : _25.Load(min((min(_3579, 2097151u) << 2u), 2147483584u));
                    uint _3593 = _3570 + _3592;
                    uint _3596 = min((_3581 ? HEAP_VIEW_SLOT : _3579), NULL_SLOT);
                    uint _3600 = min(((_3593 < _3592) ? _3570 : _3593), 2147483584u) >> 2u;
                    float4 _3613 = asfloat(uint4(heap_bab(_3596).Load((_3600) << 2u), heap_bab(_3596).Load((_3600 + 1u) << 2u), heap_bab(_3596).Load((_3600 + 2u) << 2u), heap_bab(_3596).Load((_3600 + 3u) << 2u)));
                    uint _3615 = asuint(_3613.x);
                    uint _3617 = asuint(_3613.y);
                    uint _3619 = asuint(_3613.z);
                    uint _3621 = asuint(_3613.w);
                    uint _3622 = _3570 + 16u;
                    uint _3623 = _3622 + _3592;
                    uint _3627 = min(((_3623 < _3592) ? _3622 : _3623), 2147483584u) >> 2u;
                    float4 _3640 = asfloat(uint4(heap_bab(_3596).Load((_3627) << 2u), heap_bab(_3596).Load((_3627 + 1u) << 2u), heap_bab(_3596).Load((_3627 + 2u) << 2u), heap_bab(_3596).Load((_3627 + 3u) << 2u)));
                    uint _3642 = asuint(_3640.x);
                    uint _3644 = asuint(_3640.y);
                    uint _3646 = asuint(_3640.z);
                    uint _3648 = asuint(_3640.w);
                    uint _3649 = _3570 + 32u;
                    uint _3650 = _3649 + _3592;
                    uint _3654 = min(((_3650 < _3592) ? _3649 : _3650), 2147483584u) >> 2u;
                    float4 _3667 = asfloat(uint4(heap_bab(_3596).Load((_3654) << 2u), heap_bab(_3596).Load((_3654 + 1u) << 2u), heap_bab(_3596).Load((_3654 + 2u) << 2u), heap_bab(_3596).Load((_3654 + 3u) << 2u)));
                    uint _3669 = asuint(_3667.x);
                    uint _3671 = asuint(_3667.y);
                    uint _3673 = asuint(_3667.z);
                    uint _3675 = asuint(_3667.w);
                    uint _3676 = _3570 + 48u;
                    uint _3677 = _3676 + _3592;
                    uint _3681 = min(((_3677 < _3592) ? _3676 : _3677), 2147483584u) >> 2u;
                    float2 _3688 = asfloat(uint2(heap_bab(_3596).Load((_3681) << 2u), heap_bab(_3596).Load((_3681 + 1u) << 2u)));
                    uint _3690 = asuint(_3688.x);
                    uint _3701 = tbl_x_736;
                    bool _3703 = (_3701 >> 31u) != 0u;
                    float _3722 = asfloat(heap_bab(min((_3703 ? HEAP_VIEW_SLOT : _3701), NULL_SLOT)).Load(min((_3703 ? (_3701 << 4u) : _25.Load(min((min(_3701, 2097151u) << 2u), 2147483584u))), 2147483584u)));
                    float _3809 = mad(spvUnpackHalf2x16(_3690).x, _2911, mad(spvUnpackHalf2x16(_3673).x, _2887, mad(spvUnpackHalf2x16(_3669).x, _2907, mad(spvUnpackHalf2x16(_3648 >> 16u).x, _2897, mad(spvUnpackHalf2x16(_3646).x, _2878, mad(spvUnpackHalf2x16(_3642).x, _2873, mad(spvUnpackHalf2x16(_3619).x, _2859, mad(spvUnpackHalf2x16(_3617 >> 16u).x, _2883, mad(spvUnpackHalf2x16(_3615).x, _2854, 0.0f)))))))));
                    float _3814 = mad(spvUnpackHalf2x16(_3690 >> 16u).x, _2911, mad(spvUnpackHalf2x16(_3673 >> 16u).x, _2887, mad(spvUnpackHalf2x16(_3671 >> 16u).x, _2897, mad(spvUnpackHalf2x16(_3669 >> 16u).x, _2907, mad(spvUnpackHalf2x16(_3646 >> 16u).x, _2878, mad(spvUnpackHalf2x16(_3642 >> 16u).x, _2873, mad(spvUnpackHalf2x16(_3621 >> 16u).x, _2883, mad(spvUnpackHalf2x16(_3619 >> 16u).x, _2859, mad(spvUnpackHalf2x16(_3615 >> 16u).x, _2854, 0.0f)))))))));
                    float _3818 = mad(spvUnpackHalf2x16(asuint(_3688.y)).x, _2911, mad(spvUnpackHalf2x16(_3675 >> 16u).x, _2897, mad(spvUnpackHalf2x16(_3675).x, _2887, mad(spvUnpackHalf2x16(_3671).x, _2907, mad(spvUnpackHalf2x16(_3648).x, _2878, mad(spvUnpackHalf2x16(_3644 >> 16u).x, _2883, mad(spvUnpackHalf2x16(_3644).x, _2873, mad(spvUnpackHalf2x16(_3621).x, _2859, mad(spvUnpackHalf2x16(_3617).x, _2854, 0.0f)))))))));
                    float _3823 = ((asuint(_3809) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _3809);
                    float _3827 = ((asuint(_3814) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _3814);
                    float _3831 = ((asuint(_3818) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _3818);
                    float _3832 = 0.3183098733425140380859375f * _3823;
                    float _3834 = _3832;
                    float _3835 = 0.3183098733425140380859375f * _3827;
                    float _3837 = _3835;
                    float _3838 = 0.3183098733425140380859375f * _3831;
                    float _3840 = _3838;
                    float _3841 = _3722 * _3834;
                    float _3847 = _3722 * _3837;
                    float _3852 = _3722 * _3840;
                    _3857 = asuint(_3841);
                    _3858 = asuint(_3847);
                    _3859 = asuint(_3852);
                }
                uint _3860 = 1860u + _719;
                float _3868 = asfloat(heap_bab(_708).Load(min(((_3860 < _719) ? 1860u : _3860), 2147483584u)));
                uint _3872 = min((_79 + 416u), 2147483584u) >> 2u;
                float4 _3885 = asfloat(uint4(heap_bab(_80).Load((_3872) << 2u), heap_bab(_80).Load((_3872 + 1u) << 2u), heap_bab(_80).Load((_3872 + 2u) << 2u), heap_bab(_80).Load((_3872 + 3u) << 2u)));
                float _3903 = clamp(mad(_787, _3885.x, _3885.y), 0.0f, 1.0f);
                uint _3904 = 2016u + _719;
                uint _3913 = 2020u + _719;
                uint _3922 = 2024u + _719;
                precise float _3931 = clamp(mad(_787, _3885.z, _3885.w), 0.0f, 1.0f) - _3903;
                float _3932 = mad(asfloat(uint3(_88, _88, heap_bab(_80).Load(((min((_79 + 464u), 2147483584u) >> 2u) + 2u) << 2u))).z, _3931, _3903);
                precise float _3934 = _3932 * _1056;
                float _3938 = _3934;
                float _3940 = mad(asfloat(heap_bab(_708).Load(min(((_3904 < _719) ? 2016u : _3904), 2147483584u))), _3938, asfloat(_3857));
                float _3943 = mad(asfloat(heap_bab(_708).Load(min(((_3913 < _719) ? 2020u : _3913), 2147483584u))), _3938, asfloat(_3858));
                float _3946 = mad(asfloat(heap_bab(_708).Load(min(((_3922 < _719) ? 2024u : _3922), 2147483584u))), _3938, asfloat(_3859));
                uint _4187;
                uint _4188;
                uint _4189;
                if (_3868 <= 0.0f)
                {
                    _4187 = asuint(_3940);
                    _4188 = asuint(_3943);
                    _4189 = asuint(_3946);
                }
                else
                {
                    uint _3951 = min((_79 + 432u), 2147483584u) >> 2u;
                    float2 _3958 = asfloat(uint2(heap_bab(_80).Load((_3951) << 2u), heap_bab(_80).Load((_3951 + 1u) << 2u)));
                    uint _3961 = 1868u + _719;
                    float _3969 = asfloat(heap_bab(_708).Load(min(((_3961 < _719) ? 1868u : _3961), 2147483584u)));
                    float4 _3978 = asfloat(uint4(_88, _88, _88, heap_bab(_273).Load(((min((_272 + 2208u), 2147483584u) >> 2u) + 3u) << 2u)));
                    float _3979 = _3978.w;
                    uint _3983 = min((_272 + 2224u), 2147483584u) >> 2u;
                    float4 _3996 = asfloat(uint4(heap_bab(_273).Load((_3983) << 2u), heap_bab(_273).Load((_3983 + 1u) << 2u), heap_bab(_273).Load((_3983 + 2u) << 2u), heap_bab(_273).Load((_3983 + 3u) << 2u)));
                    uint _4001 = 1276u + _656;
                    float _4009 = asfloat(heap_bab(_645).Load(min(((_4001 < _656) ? 1276u : _4001), 2147483584u)));
                    uint _4010 = 1280u + _656;
                    float _4018 = asfloat(heap_bab(_645).Load(min(((_4010 < _656) ? 1280u : _4010), 2147483584u)));
                    uint _4019 = 1284u + _656;
                    float _4027 = asfloat(heap_bab(_645).Load(min(((_4019 < _656) ? 1284u : _4019), 2147483584u)));
                    float _4032 = log2(clamp(mad(_1033, _3958.x, _3958.y), 0.0f, 1.0f));
                    precise float _4033 = _3969 * _4032;
                    float _4038 = exp2(((_3969 == 0.0f) || (_4032 == 0.0f)) ? 0.0f : _4033);
                    precise float _4039 = 1.0f - _4038;
                    float _4040 = clamp(_4039, 0.0f, 1.0f);
                    precise float _4041 = _3979 * _4040;
                    float _4046 = asfloat(_2814);
                    precise float _4047 = _3932 * _4046;
                    float _4050 = _4047;
                    precise float _4051 = 0.100000001490116119384765625f - _1183;
                    float4 _4069 = heap_tex2d(min(_24.Load(min((((_141 + 2944u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).SampleLevel(_35, float2(mad(_3996.z, _792, _3996.x), mad(_3996.w, _790, _3996.y)), ((_3979 == 0.0f) || (_4040 == 0.0f)) ? 0.0f : _4041);
                    uint _4077 = min((_272 + 2256u), 2147483584u) >> 2u;
                    float4 _4090 = asfloat(uint4(heap_bab(_273).Load((_4077) << 2u), heap_bab(_273).Load((_4077 + 1u) << 2u), heap_bab(_273).Load((_4077 + 2u) << 2u), heap_bab(_273).Load((_4077 + 3u) << 2u)));
                    float _4093 = _4090.z;
                    float _4094 = _4090.w;
                    uint _4098 = min((_272 + 2880u), 2147483584u) >> 2u;
                    float4 _4109 = asfloat(uint4(_88, heap_bab(_273).Load((_4098 + 1u) << 2u), heap_bab(_273).Load((_4098 + 2u) << 2u), heap_bab(_273).Load((_4098 + 3u) << 2u)));
                    precise float _4113 = _3868 * _4050;
                    float _4117 = _4113;
                    precise float _4123 = 1.0f - _4051;
                    float _4125 = mad(clamp(_4123, 0.0f, 1.0f), _4038, clamp(((asuint(_4051) & 2147483647u) == 0u) ? _4051 : max(_4051, _4051), 0.0f, 1.0f));
                    float _4127 = mad(_4069.z, _4117, _4109.w);
                    float _4128 = mad(_4069.y, _4117, _4109.z);
                    float _4129 = mad(_4069.x, _4117, _4109.y);
                    precise float _4130 = _4027 * _4127;
                    float _4134 = _4130;
                    precise float _4135 = _4018 * _4128;
                    float _4139 = _4135;
                    precise float _4140 = _4009 * _4129;
                    float _4144 = _4140;
                    precise float _4145 = _4134 * _4125;
                    precise float _4150 = _4139 * _4125;
                    precise float _4154 = _4144 * _4125;
                    uint _4179;
                    if (_4093 == (-1.0f))
                    {
                        _4179 = 1065353216u;
                    }
                    else
                    {
                        precise float _4158 = _790 - _4090.y;
                        precise float _4159 = _792 - _4090.x;
                        precise float _4160 = 1.0f - _4094;
                        precise float _4161 = _4158 * _4158;
                        float _4164 = rcp(_4160);
                        precise float _4165 = (-0.0f) - _4094;
                        float _4166 = mad(_4093, sqrt(mad(_4159, _4159, _4161)), _4165);
                        float _4167 = _4166 * _4164;
                        float _4172 = clamp(_4167, 0.0f, 1.0f);
                        float _4173 = (-2.0f) * _4172;
                        float _4174 = _4173 + 3.0f;
                        float _4175 = _4172 * _4172;
                        _4179 = asuint(mad(_4175, _4174, 9.9999997473787516355514526367188e-05f));
                    }
                    float _4180 = asfloat(_4179);
                    _4187 = asuint(mad(_4154, _4180, _3940));
                    _4188 = asuint(mad(_4150, _4180, _3943));
                    _4189 = asuint(mad(_4145, _4180, _3946));
                }
                uint _4198 = tbl_x_736;
                bool _4200 = (_4198 >> 31u) != 0u;
                uint _4214 = _4200 ? (_4198 << 4u) : _25.Load(min((min(_4198, 2097151u) << 2u), 2147483584u));
                uint _4215 = 4u + _4214;
                float _4222 = asfloat(heap_bab(min((_4200 ? HEAP_VIEW_SLOT : _4198), NULL_SLOT)).Load(min(((_4215 < _4214) ? 4u : _4215), 2147483584u)));
                float _4223 = asfloat(_4187);
                float _4224 = _4223 * _1175;
                float _4228 = _4224;
                float _4229 = asfloat(_4188);
                float _4230 = _4229 * _1174;
                float _4234 = _4230;
                float _4235 = asfloat(_4189);
                float _4236 = _4235 * _1173;
                float _4240 = _4236;
                float _4242 = _4222 * _4228;
                float _4246 = _4242;
                float _4248 = _4222 * _4234;
                float _4251 = _4248;
                float _4253 = _4222 * _4240;
                float _4256 = _4253;
                if (asuint(_548.w) == 0u)
                {
                    heap_rwtex2d(min(tbl_y_448, NULL_SLOT))[uint2(_172, _149)] = float4(_4246, _4251, _4256, 0.0f);
                }
                else
                {
                    float _4258 = min(_4246, 0.0f);
                    float _4267 = ((asuint(_4246) & 2147483647u) > 2139095040u) ? min(_4258, 65408.0f) : max(_4258, min(max(_4246, 0.0f), 65408.0f));
                    uint _4268 = asuint(_4267);
                    float _4269 = min(_4251, 0.0f);
                    float _4276 = ((asuint(_4251) & 2147483647u) > 2139095040u) ? min(_4269, 65408.0f) : max(_4269, min(max(_4251, 0.0f), 65408.0f));
                    uint _4277 = asuint(_4276);
                    float _4278 = min(_4256, 0.0f);
                    float _4285 = ((asuint(_4256) & 2147483647u) > 2139095040u) ? min(_4278, 65408.0f) : max(_4278, min(max(_4256, 0.0f), 65408.0f));
                    uint _4286 = asuint(_4285);
                    float _4295 = (((931135488u | _4268) & 2147483647u) == 0u) ? asfloat(931135488u & _4268) : max(1.52587890625e-05f, _4267);
                    uint _4297 = asuint(_4295);
                    float _4303 = (((_4297 | _4277) & 2147483647u) == 0u) ? asfloat(_4297 & _4277) : max(_4295, _4276);
                    uint _4304 = asuint(_4303);
                    uint _4315 = 2139095040u & (125845504u + asuint((((_4304 | _4286) & 2147483647u) == 0u) ? asfloat(_4304 & _4286) : max(_4303, _4285)));
                    float _4316 = asfloat(_4315);
                    float _4317 = _4316 + _4276;
                    float _4319 = _4316 + _4267;
                    float _4321 = _4316 + _4285;
                    heap_rwtex2d(min(tbl_y_480, NULL_SLOT))[uint2(_172, _149)] = asfloat((((asuint(_4321) << 18u) | ((_4315 << 4u) + 268435456u)) | (asuint(_4317) << 9u)) | (511u & asuint(_4319))).xxxx;
                }
                float _4369 = asfloat(heap_bab(_80).Load(min((_79 + 128u), 2147483584u)));
                float _4370 = _2823 * _2693;
                float _4374 = _2828 * _2693;
                uint _4391 = min(_2636, 134217727u);
                uint _4411 = asuint(heap_tex2d(min(_24.Load(min((((_56 + 256u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(int3(uint2(_172, _149), 0u)).y);
                float _4413 = _2838 * _2693;
                float _4415 = _4413;
                float _4418 = _4415 * _1188;
                float _4422 = log2(mad(-0.0039215688593685626983642578125f, float(asuint(heap_buf4(min(_24.Load(min((((_141 + 1472u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(_4391).y)), 1.0f));
                float _4424 = mad(_4374, _1183, mad(_4370, _1193, _4418));
                precise float _4427 = _4369 * _4422;
                float _4432 = 1.1764705181121826171875f * _4424;
                float _4436 = clamp(_4432, 0.0f, 1.0f);
                float _4439 = exp2(_4427);
                float _4440 = 7.0f * _4436;
                precise float _4446 = 15.0f * _4439;
                heap_rwtex2d(min(_24.Load(min((((_56 + 352u) >> 5u) << 2u), 2147483584u)), NULL_SLOT))[uint2(_172, _149)] = float4(asfloat((uint(_4446) | ((0.0f == asfloat(_2490)) ? 128u : 0u)) | (uint(_4440) << 4u)), 0.0f, 0.0f, 0.0f);
                bool _4470 = 0u == (4u & _4411);
                uint _4486;
                if (_4470)
                {
                    heap_rwtex2d(min(tbl_y_384, NULL_SLOT))[uint2(_172, _149)] = 0.0f.xxxx;
                    _4486 = 0u;
                }
                else
                {
                    _4486 = asuint(_4436);
                }
                if (!_4470)
                {
                    precise float _4487 = 0.0199999995529651641845703125f * _787;
                    float _4489 = _4487;
                    float _4491 = asfloat(_4486);
                    uint _4499 = 1092616192u | asuint(_4489);
                    float _4504 = ((_4499 & 2147483647u) == 0u) ? asfloat(_4499) : min(10.0f, _4489);
                    float _4505 = log2(clamp(((_4486 & 2147483647u) == 0u) ? _4491 : max(_4491, _4491), 0.0f, 1.0f));
                    float4 _4518 = heap_tex2d(min(_24.Load(min((((_56 + 320u) >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(int3(uint2(_172, _149), 0u));
                    float _4520 = _4518.x;
                    float _4521 = _4518.y;
                    float _4522 = _4518.z;
                    float _4523 = _4518.w;
                    uint _4525 = (_2636 * 12u) + 8u;
                    uint _4534 = tbl_x_1120;
                    bool _4536 = (_4534 >> 31u) != 0u;
                    uint _4547 = _4536 ? (_4534 << 4u) : _25.Load(min((min(_4534, 2097151u) << 2u), 2147483584u));
                    uint _4548 = _4525 + _4547;
                    uint _4559 = heap_bab(min((_4536 ? HEAP_VIEW_SLOT : _4534), NULL_SLOT)).Load(min(((_4548 < _4547) ? _4525 : _4548), 2147483584u));
                    precise float _4560 = 255.0f * _4520;
                    precise float _4563 = 255.0f * _4521;
                    precise float _4566 = 255.0f * _4522;
                    float _4579 = mad(0.007843137718737125396728515625f, float((_4559 >> 8u) & 255u), -1.0f);
                    float _4580 = mad(0.007843137718737125396728515625f, float(_4559 & 255u), -1.0f);
                    precise float _4581 = _4523 * _4523;
                    uint _4582 = asuint(_4581);
                    uint _4584 = (uint((_4521 == 0.0f) ? 0.0f : _4563) << 8u) | uint((_4520 == 0.0f) ? 0.0f : _4560);
                    precise float _4586 = _4579 * _4579;
                    float _4587 = mad(0.007843137718737125396728515625f, float((_4559 >> 16u) & 255u), -1.0f);
                    float _4604 = mad(0.0004884005174972116947174072265625f, float(4095u & _4584), -1.0f);
                    float _4605 = rsqrt(mad(_4587, _4587, mad(_4580, _4580, _4586)));
                    float _4606 = mad(0.0004884005174972116947174072265625f, float((((uint((_4522 == 0.0f) ? 0.0f : _4566) << 16u) | _4584) >> 12u) & 4095u), -1.0f);
                    precise float _4608 = 1.0f - abs(_4604);
                    precise float _4611 = _4608 - abs(_4606);
                    precise float _4612 = _4587 * _4605;
                    bool _4614 = _4605 == 0.0f;
                    float _4616 = ((_4587 == 0.0f) || _4614) ? 0.0f : _4612;
                    precise float _4617 = _4605 * _4579;
                    float _4620 = (_4614 || (_4579 == 0.0f)) ? 0.0f : _4617;
                    precise float _4621 = _4605 * _4580;
                    float _4624 = (_4614 || (_4580 == 0.0f)) ? 0.0f : _4621;
                    precise float _4625 = (-0.0f) - _4611;
                    float _4631 = clamp(((asuint(_4625) & 2147483647u) == 0u) ? _4625 : max(_4625, _4625), 0.0f, 1.0f);
                    precise float _4632 = (-0.0f) - _4631;
                    precise float _4635 = ((0.0f <= _4606) ? _4632 : _4631) + _4606;
                    precise float _4638 = ((0.0f <= _4604) ? _4632 : _4631) + _4604;
                    precise float _4639 = _4635 * _4635;
                    uint _4643 = min((_79 + 224u), 2147483584u) >> 2u;
                    float4 _4651 = asfloat(uint4(_88, _88, heap_bab(_80).Load((_4643 + 2u) << 2u), heap_bab(_80).Load((_4643 + 3u) << 2u)));
                    float _4652 = _4651.z;
                    uint _4653 = asuint(_4652);
                    float _4654 = _4651.w;
                    float _4665 = asfloat((0.0f <= _4616) ? 1065353216u : 3212836864u);
                    precise float _4668 = 1.0f / mad(_4587, _4605, _4665);
                    float _4669 = rsqrt(mad(_4611, _4611, mad(_4638, _4638, _4639)));
                    precise float _4670 = _4620 * _4668;
                    bool _4672 = _4668 == 0.0f;
                    float _4674 = ((_4620 == 0.0f) || _4672) ? 0.0f : _4670;
                    precise float _4675 = _4668 * _4624;
                    bool _4676 = _4624 == 0.0f;
                    float _4679 = mad(asfloat(uint2(_88, heap_bab(_80).Load(((min((_79 + 256u), 2147483584u) >> 2u) + 1u) << 2u))).y, (((981668463u | _4582) & 2147483647u) == 0u) ? asfloat(981668463u & _4582) : max(0.001000000047497451305389404296875f, _4581), -0.125f);
                    precise float _4682 = _4635 * _4669;
                    bool _4684 = _4669 == 0.0f;
                    float _4686 = ((_4635 == 0.0f) || _4684) ? 0.0f : _4682;
                    precise float _4687 = _4638 * _4669;
                    float _4690 = ((_4638 == 0.0f) || _4684) ? 0.0f : _4687;
                    precise float _4691 = _4669 * _4611;
                    float _4694 = (_4684 || (_4611 == 0.0f)) ? 0.0f : _4691;
                    precise float _4695 = _4665 * _4624;
                    bool _4696 = _4665 == 0.0f;
                    float _4698 = (_4696 || _4676) ? 0.0f : _4695;
                    precise float _4699 = _4674 * _4624;
                    float _4702 = ((_4674 == 0.0f) || _4676) ? 0.0f : _4699;
                    precise float _4703 = _1155 * _4686;
                    precise float _4708 = (-0.0f) - _4665;
                    float _4714 = mad((_4672 || _4676) ? 0.0f : _4675, _4698, -1.0f);
                    precise float _4715 = _4665 * _4702;
                    bool _4716 = _4702 == 0.0f;
                    precise float _4723 = mad(_1152, _4694, mad(_1158, _4690, ((_1155 == 0.0f) || (_4686 == 0.0f)) ? 0.0f : _4703)) * 2.0f;
                    float _4724 = log2(mad(8.0f, ((asuint(_4679) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _4679), 1.0f));
                    precise float _4726 = (-0.0f) - _4723;
                    float _4727 = mad(_4690, _4726, _1158);
                    float _4728 = mad(_4686, _4726, _1155);
                    float _4729 = mad(_4694, _4726, _1152);
                    precise float _4730 = _4702 * _4727;
                    bool _4731 = _4727 == 0.0f;
                    precise float _4734 = _4714 * _4727;
                    precise float _4738 = _4624 * _4727;
                    float _4744 = mad(_4620, _4729, mad(mad(_4674, _4620, _4708), _4728, (_4716 || _4731) ? 0.0f : _4730));
                    float _4746 = mad(_4698, _4729, mad((_4696 || _4716) ? 0.0f : _4715, _4728, ((_4714 == 0.0f) || _4731) ? 0.0f : _4734));
                    float _4748 = mad(_4616, _4729, mad(_4620, _4728, (_4676 || _4731) ? 0.0f : _4738));
                    float _4749 = abs(_4746);
                    float _4750 = abs(_4744);
                    uint _4752 = asuint(_4749);
                    uint _4753 = asuint(_4750);
                    uint _4754 = _4752 | _4753;
                    bool _4756 = (_4754 & 2147483647u) == 0u;
                    float _4762 = _4756 ? asfloat(_4754) : min(_4749, _4750);
                    precise float _4764 = 1.0f - abs(_4748);
                    precise float _4768 = 5.4210108624275221700372640043497e-20f + (_4756 ? asfloat(_4752 & _4753) : max(_4749, _4750));
                    float _4770 = sqrt(_4764);
                    precise float _4771 = 1.0f / _4768;
                    precise float _4772 = _4762 * _4771;
                    float _4776 = ((_4762 == 0.0f) || (_4771 == 0.0f)) ? 0.0f : _4772;
                    uint _4786 = 1073741824u | asuint(_4724);
                    float _4791 = ((_4786 & 2147483647u) == 0u) ? asfloat(_4786) : min(2.0f, _4724);
                    float _4794 = floor(_4791);
                    float _4796 = mad(mad(mad(mad(mad(_4776, -0.0251390971243381500244140625f, 0.0419038832187652587890625f), _4776, 0.08817707002162933349609375f), _4776, -0.2473337352275848388671875f), _4776, 0.006157201714813709259033203125f), _4776, 0.63622653484344482421875f);
                    uint _4799 = 1077936128u | asuint(_4794);
                    float _4804 = ((_4799 & 2147483647u) == 0u) ? asfloat(_4799) : min(3.0f, _4794);
                    precise float _4805 = (-0.0f) - _4796;
                    precise float _4812 = 1.0f + _4804;
                    bool _4815 = 0.0f > _4748;
                    uint _4817 = 1077936128u | asuint(_4812);
                    float _4821 = ((_4817 & 2147483647u) == 0u) ? asfloat(_4817) : min(3.0f, _4812);
                    float _4822 = asfloat((_4749 < _4750) ? asuint(mad(_4805, _4776, 0.9999959468841552734375f)) : asuint(mad(_4796, _4776, 4.0675854506844189018011093139648e-06f)));
                    precise float _4823 = (-0.0f) - _4822;
                    float _4824 = mad(_4770, _4823, _4770);
                    precise float _4826 = _4822 * _4770;
                    precise float _4835 = 1.0f - _4824;
                    uint _4843 = 1812u + _719;
                    float _4851 = asfloat(heap_bab(_708).Load(min(((_4843 < _719) ? 1812u : _4843), 2147483584u)));
                    uint _4852 = 1816u + _719;
                    float _4860 = asfloat(heap_bab(_708).Load(min(((_4852 < _719) ? 1816u : _4852), 2147483584u)));
                    float _4865 = asfloat((_4815 ? asuint(mad(_4823, _4770, 1.0f)) : asuint(_4824)) ^ (2147483648u & asuint(_4746)));
                    float _4866 = asfloat((_4815 ? asuint(_4835) : asuint(((_4822 == 0.0f) || (_4770 == 0.0f)) ? 0.0f : _4826)) ^ (2147483648u & asuint(_4744)));
                    precise float _4867 = _4865 - _4866;
                    precise float _4868 = _4866 + _4865;
                    float _4869 = float(8u >> (uint(_4804) & 31u));
                    float _4870 = float(8u >> (uint(_4821) & 31u));
                    float _4873 = mad(_4867, 0.5f, 0.5f);
                    float _4874 = mad(_4868, 0.5f, 0.5f);
                    precise float _4876 = (-0.5f) + _4869;
                    precise float _4878 = (-0.5f) + _4870;
                    precise float _4880 = _4873 * _4870;
                    bool _4881 = _4873 == 0.0f;
                    bool _4882 = _4870 == 0.0f;
                    float _4884 = (_4881 || _4882) ? 0.0f : _4880;
                    precise float _4886 = _4874 * _4870;
                    bool _4887 = _4874 == 0.0f;
                    float _4889 = (_4887 || _4882) ? 0.0f : _4886;
                    precise float _4891 = _4874 * _4869;
                    bool _4892 = _4869 == 0.0f;
                    float _4894 = (_4887 || _4892) ? 0.0f : _4891;
                    precise float _4896 = _4873 * _4869;
                    float _4898 = (_4881 || _4892) ? 0.0f : _4896;
                    precise float _4902 = 1.0f / _4869;
                    precise float _4903 = 1.0f / _4870;
                    float _4904 = min(_4894, 0.5f);
                    bool _4912 = (asuint(_4876) & 2147483647u) > 2139095040u;
                    float _4914 = (((asuint(_4894) & 2147483647u) > 2139095040u) || _4912) ? min(_4904, _4876) : max(_4904, min(max(_4894, 0.5f), _4876));
                    float _4915 = min(_4898, 0.5f);
                    float _4923 = (((asuint(_4898) & 2147483647u) > 2139095040u) || _4912) ? min(_4915, _4876) : max(_4915, min(max(_4898, 0.5f), _4876));
                    float _4924 = min(_4889, 0.5f);
                    bool _4932 = (asuint(_4878) & 2147483647u) > 2139095040u;
                    float _4934 = (((asuint(_4889) & 2147483647u) > 2139095040u) || _4932) ? min(_4924, _4878) : max(_4924, min(max(_4889, 0.5f), _4878));
                    float _4935 = min(_4884, 0.5f);
                    float _4943 = (((asuint(_4884) & 2147483647u) > 2139095040u) || _4932) ? min(_4935, _4878) : max(_4935, min(max(_4884, 0.5f), _4878));
                    float _4944 = float(2040u & (_2636 << 3u));
                    precise float _4945 = 8.0f * _4914;
                    float _4948 = float(134217720u & (_2636 >> 5u));
                    precise float _4949 = 8.0f * _4923;
                    precise float _4952 = 8.0f * _4943;
                    precise float _4955 = 8.0f * _4934;
                    float _4958 = mad((_4914 == 0.0f) ? 0.0f : _4945, _4902, _4944);
                    float _4959 = mad((_4923 == 0.0f) ? 0.0f : _4949, _4902, _4948);
                    float _4960 = mad((_4943 == 0.0f) ? 0.0f : _4952, _4903, _4948);
                    float _4961 = mad((_4934 == 0.0f) ? 0.0f : _4955, _4903, _4944);
                    precise float _4962 = _4851 * _4958;
                    bool _4963 = _4851 == 0.0f;
                    precise float _4967 = 1.44269502162933349609375f * _4504;
                    precise float _4969 = _4860 * _4959;
                    bool _4970 = _4860 == 0.0f;
                    precise float _4974 = _4860 * _4960;
                    precise float _4978 = _4851 * _4961;
                    float _4984 = exp2(_4967);
                    uint _4995 = min(tbl_x_2528, NULL_SLOT);
                    float4 _4999 = heap_tex2d(_4995).SampleLevel(_34, float2((_4963 || (_4961 == 0.0f)) ? 0.0f : _4978, (_4970 || (_4960 == 0.0f)) ? 0.0f : _4974), _4821);
                    float4 _5004 = heap_tex2d(_4995).SampleLevel(_34, float2((_4963 || (_4958 == 0.0f)) ? 0.0f : _4962, (_4970 || (_4959 == 0.0f)) ? 0.0f : _4969), _4804);
                    float _5006 = _5004.x;
                    float _5007 = _5004.y;
                    float _5008 = _5004.z;
                    float _5009 = exp2(mad(-1.44269502162933349609375f, _4504, 0.0f));
                    precise float _5010 = _4984 + _5009;
                    precise float _5011 = _4984 - _5009;
                    float _5012 = rcp(_5010);
                    float _5013 = _5011 * _5012;
                    float _5014 = clamp(_5013, 0.0f, 1.0f);
                    float _5015 = _5014 * _5014;
                    float _5016 = _4654 * _5015;
                    float _5020 = _5016;
                    uint _5021 = asuint(_5020);
                    float _5028 = (((_4653 | _5021) & 2147483647u) == 0u) ? asfloat(_4653 & _5021) : max(_4652, _5020);
                    float _5029 = _4505 * _5028;
                    float _5034 = frac(_4791);
                    float _5036 = (_5034 >= 1.0f) ? 0.999999940395355224609375f : _5034;
                    float _5038 = exp2(_5029);
                    precise float _5039 = _4999.y - _5007;
                    precise float _5040 = _4999.x - _5006;
                    precise float _5041 = _4999.z - _5008;
                    float _5042 = mad(_5039, _5036, _5007);
                    float _5043 = mad(_5040, _5036, _5006);
                    float _5044 = mad(_5041, _5036, _5008);
                    float _5045 = _5042 * _5038;
                    float _5050 = _5043 * _5038;
                    float _5054 = _5044 * _5038;
                    heap_rwtex2d(min(tbl_y_384, NULL_SLOT))[uint2(_172, _149)] = float4(_5050, _5045, _5054, 0.0f);
                }
                if (1u == (1u & (_4411 >> 3u)))
                {
                    precise float _5073 = _1155 * _1188;
                    uint _5078 = 1812u + _719;
                    float _5085 = asfloat(heap_bab(_708).Load(min(((_5078 < _719) ? 1812u : _5078), 2147483584u)));
                    uint _5086 = 1816u + _719;
                    float _5093 = asfloat(heap_bab(_708).Load(min(((_5086 < _719) ? 1816u : _5086), 2147483584u)));
                    float _5097 = float(134217720u & (_2636 >> 5u));
                    uint _5099 = (_2636 * 12u) + 8u;
                    uint _5108 = tbl_x_1120;
                    bool _5110 = (_5108 >> 31u) != 0u;
                    uint _5121 = _5110 ? (_5108 << 4u) : _25.Load(min((min(_5108, 2097151u) << 2u), 2147483584u));
                    uint _5122 = _5099 + _5121;
                    uint _5133 = heap_bab(min((_5110 ? HEAP_VIEW_SLOT : _5108), NULL_SLOT)).Load(min(((_5122 < _5121) ? _5099 : _5122), 2147483584u));
                    precise float _5135 = mad(_1152, _1183, mad(_1158, _1193, ((_1155 == 0.0f) || _1219) ? 0.0f : _5073)) * 2.0f;
                    float _5136 = float(2040u & (_2636 << 3u));
                    precise float _5137 = (-0.0f) - _5135;
                    float _5138 = mad(_5137, _1193, _1158);
                    float _5139 = mad(_5137, _1188, _1155);
                    float _5140 = mad(_5137, _1183, _1152);
                    float _5149 = mad(0.007843137718737125396728515625f, float((_5133 >> 8u) & 255u), -1.0f);
                    float _5150 = mad(0.007843137718737125396728515625f, float(_5133 & 255u), -1.0f);
                    float _5151 = mad(0.007843137718737125396728515625f, float((_5133 >> 16u) & 255u), -1.0f);
                    precise float _5152 = _5149 * _5149;
                    float _5155 = rsqrt(mad(_5151, _5151, mad(_5150, _5150, _5152)));
                    precise float _5156 = _5151 * _5155;
                    bool _5158 = _5155 == 0.0f;
                    float _5160 = ((_5151 == 0.0f) || _5158) ? 0.0f : _5156;
                    precise float _5161 = _5155 * _5150;
                    float _5164 = (_5158 || (_5150 == 0.0f)) ? 0.0f : _5161;
                    precise float _5165 = _5155 * _5149;
                    float _5168 = (_5158 || (_5149 == 0.0f)) ? 0.0f : _5165;
                    float _5171 = asfloat((0.0f <= _5160) ? 1065353216u : 3212836864u);
                    precise float _5173 = _5171 * _5164;
                    bool _5174 = _5171 == 0.0f;
                    bool _5175 = _5164 == 0.0f;
                    float _5177 = (_5174 || _5175) ? 0.0f : _5173;
                    precise float _5178 = 1.0f / mad(_5151, _5155, _5171);
                    precise float _5179 = _5168 * _5178;
                    bool _5181 = _5178 == 0.0f;
                    float _5183 = ((_5168 == 0.0f) || _5181) ? 0.0f : _5179;
                    precise float _5184 = _5178 * _5164;
                    precise float _5187 = _5183 * _5164;
                    float _5190 = ((_5183 == 0.0f) || _5175) ? 0.0f : _5187;
                    float _5191 = mad((_5181 || _5175) ? 0.0f : _5184, _5177, -1.0f);
                    precise float _5192 = (-0.0f) - _5171;
                    precise float _5194 = _5190 * _5138;
                    bool _5195 = _5190 == 0.0f;
                    bool _5196 = _5138 == 0.0f;
                    precise float _5199 = _5191 * _5138;
                    precise float _5203 = _5171 * _5190;
                    precise float _5206 = _5164 * _5138;
                    float _5212 = mad(_5168, _5140, mad(mad(_5183, _5168, _5192), _5139, (_5195 || _5196) ? 0.0f : _5194));
                    float _5214 = mad(_5177, _5140, mad((_5174 || _5195) ? 0.0f : _5203, _5139, ((_5191 == 0.0f) || _5196) ? 0.0f : _5199));
                    float _5216 = mad(_5160, _5140, mad(_5168, _5139, (_5175 || _5196) ? 0.0f : _5206));
                    float _5217 = abs(_5214);
                    float _5218 = abs(_5212);
                    uint _5220 = asuint(_5217);
                    uint _5221 = asuint(_5218);
                    uint _5222 = _5220 | _5221;
                    bool _5224 = (_5222 & 2147483647u) == 0u;
                    float _5230 = _5224 ? asfloat(_5222) : min(_5217, _5218);
                    precise float _5232 = 1.0f - abs(_5216);
                    bool _5233 = 0.0f > _5216;
                    precise float _5234 = 5.4210108624275221700372640043497e-20f + (_5224 ? asfloat(_5220 & _5221) : max(_5217, _5218));
                    float _5235 = sqrt(_5232);
                    precise float _5236 = 1.0f / _5234;
                    precise float _5237 = _5230 * _5236;
                    float _5241 = ((_5230 == 0.0f) || (_5236 == 0.0f)) ? 0.0f : _5237;
                    float _5248 = mad(mad(mad(mad(mad(_5241, -0.0251390971243381500244140625f, 0.0419038832187652587890625f), _5241, 0.08817707002162933349609375f), _5241, -0.2473337352275848388671875f), _5241, 0.006157201714813709259033203125f), _5241, 0.63622653484344482421875f);
                    precise float _5251 = (-0.0f) - _5248;
                    float _5265 = asfloat((_5217 < _5218) ? asuint(mad(_5251, _5241, 0.9999959468841552734375f)) : asuint(mad(_5248, _5241, 4.0675854506844189018011093139648e-06f)));
                    precise float _5266 = (-0.0f) - _5265;
                    float _5267 = mad(_5235, _5266, _5235);
                    precise float _5269 = _5265 * _5235;
                    precise float _5277 = 1.0f - _5267;
                    float _5282 = mad(asfloat(uint2(_88, heap_bab(_80).Load(((min((_79 + 256u), 2147483584u) >> 2u) + 1u) << 2u))).y, (((981668463u | _1018) & 2147483647u) == 0u) ? asfloat(981668463u & _1018) : max(0.001000000047497451305389404296875f, _1017), -0.125f);
                    float _5289 = asfloat((_5233 ? asuint(_5277) : asuint(((_5265 == 0.0f) || (_5235 == 0.0f)) ? 0.0f : _5269)) ^ (2147483648u & asuint(_5212)));
                    float _5290 = asfloat((_5233 ? asuint(mad(_5266, _5235, 1.0f)) : asuint(_5267)) ^ (2147483648u & asuint(_5214)));
                    precise float _5291 = _5289 + _5290;
                    precise float _5292 = _5290 - _5289;
                    float _5293 = mad(_5291, 0.5f, 0.5f);
                    float _5294 = mad(_5292, 0.5f, 0.5f);
                    float _5296 = log2(mad(8.0f, ((asuint(_5282) & 2147483647u) == 0u) ? 0.0f : max(0.0f, _5282), 1.0f));
                    uint _5299 = 1073741824u | asuint(_5296);
                    float _5303 = ((_5299 & 2147483647u) == 0u) ? asfloat(_5299) : min(2.0f, _5296);
                    float _5304 = floor(_5303);
                    float _5306 = frac(_5303);
                    float _5308 = (_5306 >= 1.0f) ? 0.999999940395355224609375f : _5306;
                    uint _5310 = 1077936128u | asuint(_5304);
                    float _5314 = ((_5310 & 2147483647u) == 0u) ? asfloat(_5310) : min(3.0f, _5304);
                    precise float _5316 = 1.0f + _5314;
                    uint _5321 = 1077936128u | asuint(_5316);
                    float _5325 = ((_5321 & 2147483647u) == 0u) ? asfloat(_5321) : min(3.0f, _5316);
                    float _5326 = float(8u >> (uint(_5314) & 31u));
                    precise float _5327 = _5293 * _5326;
                    bool _5328 = _5293 == 0.0f;
                    bool _5329 = _5326 == 0.0f;
                    float _5331 = (_5328 || _5329) ? 0.0f : _5327;
                    precise float _5333 = (-0.5f) + _5326;
                    precise float _5335 = 1.0f / _5326;
                    precise float _5336 = _5294 * _5326;
                    bool _5337 = _5294 == 0.0f;
                    float _5339 = (_5337 || _5329) ? 0.0f : _5336;
                    float _5341 = min(_5331, 0.5f);
                    bool _5349 = (asuint(_5333) & 2147483647u) > 2139095040u;
                    float _5351 = (((asuint(_5331) & 2147483647u) > 2139095040u) || _5349) ? min(_5341, _5333) : max(_5341, min(max(_5331, 0.5f), _5333));
                    float _5352 = min(_5339, 0.5f);
                    float _5360 = (((asuint(_5339) & 2147483647u) > 2139095040u) || _5349) ? min(_5352, _5333) : max(_5352, min(max(_5339, 0.5f), _5333));
                    precise float _5361 = 8.0f * _5351;
                    precise float _5364 = 8.0f * _5360;
                    float _5367 = mad((_5351 == 0.0f) ? 0.0f : _5361, _5335, _5136);
                    float _5368 = mad((_5360 == 0.0f) ? 0.0f : _5364, _5335, _5097);
                    precise float _5369 = _5085 * _5367;
                    bool _5370 = _5085 == 0.0f;
                    precise float _5375 = _5093 * _5368;
                    bool _5376 = _5093 == 0.0f;
                    uint _5391 = min(tbl_x_2528, NULL_SLOT);
                    float4 _5395 = heap_tex2d(_5391).SampleLevel(_34, float2((_5370 || (_5367 == 0.0f)) ? 0.0f : _5369, (_5376 || (_5368 == 0.0f)) ? 0.0f : _5375), _5314);
                    float _5397 = _5395.x;
                    float _5398 = _5395.y;
                    float _5399 = _5395.z;
                    float _5400 = float(8u >> (uint(_5325) & 31u));
                    precise float _5401 = _5294 * _5400;
                    bool _5402 = _5400 == 0.0f;
                    float _5404 = (_5337 || _5402) ? 0.0f : _5401;
                    precise float _5406 = (-0.5f) + _5400;
                    precise float _5408 = _5293 * _5400;
                    float _5410 = (_5328 || _5402) ? 0.0f : _5408;
                    precise float _5412 = 1.0f / _5400;
                    float _5413 = min(_5404, 0.5f);
                    bool _5421 = (asuint(_5406) & 2147483647u) > 2139095040u;
                    float _5423 = (((asuint(_5404) & 2147483647u) > 2139095040u) || _5421) ? min(_5413, _5406) : max(_5413, min(max(_5404, 0.5f), _5406));
                    float _5424 = min(_5410, 0.5f);
                    float _5432 = (((asuint(_5410) & 2147483647u) > 2139095040u) || _5421) ? min(_5424, _5406) : max(_5424, min(max(_5410, 0.5f), _5406));
                    precise float _5433 = 8.0f * _5423;
                    precise float _5436 = 8.0f * _5432;
                    float _5439 = mad((_5423 == 0.0f) ? 0.0f : _5433, _5412, _5097);
                    float _5440 = mad((_5432 == 0.0f) ? 0.0f : _5436, _5412, _5136);
                    precise float _5441 = _5093 * _5439;
                    precise float _5445 = _5085 * _5440;
                    float4 _5449 = heap_tex2d(_5391).SampleLevel(_34, float2((_5370 || (_5440 == 0.0f)) ? 0.0f : _5445, (_5376 || (_5439 == 0.0f)) ? 0.0f : _5441), _5325);
                    precise float _5454 = _5449.y - _5398;
                    precise float _5455 = _5449.x - _5397;
                    precise float _5457 = _5449.z - _5399;
                    heap_rwtex2d(min(_24.Load(min((((_56 + 416u) >> 5u) << 2u), 2147483584u)), NULL_SLOT))[uint2(_172, _149)] = float4(mad(_5455, _5308, _5397), mad(_5454, _5308, _5398), mad(_5457, _5308, _5399), 0.0f);
                }
                uint _5475 = 1u & (_172 | _149);
                uint _5967;
                uint _5968;
                if (0u == _5475)
                {
                    uint _5477 = _2636 * 12u;
                    uint _5486 = tbl_x_1120;
                    bool _5488 = (_5486 >> 31u) != 0u;
                    uint _5499 = _5488 ? (_5486 << 4u) : _25.Load(min((min(_5486, 2097151u) << 2u), 2147483584u));
                    uint _5500 = _5477 + _5499;
                    uint _5503 = min((_5488 ? HEAP_VIEW_SLOT : _5486), NULL_SLOT);
                    uint _5507 = min(((_5500 < _5499) ? _5477 : _5500), 2147483584u) >> 2u;
                    float2 _5514 = asfloat(uint2(heap_bab(_5503).Load((_5507) << 2u), heap_bab(_5503).Load((_5507 + 1u) << 2u)));
                    uint _5516 = asuint(_5514.x);
                    float4 _5525 = asfloat(uint4(_88, _88, _88, heap_bab(_273).Load(((min((_272 + 2752u), 2147483584u) >> 2u) + 3u) << 2u)));
                    float _5526 = _5525.w;
                    uint _5541 = asuint(heap_buf4(min(_24.Load(min(((_56 >> 5u) << 2u), 2147483584u)), NULL_SLOT)).Load(_4391).x);
                    precise float _5542 = 1.0f / _5526;
                    precise float _5548 = 0.5f + float(8191u & _5516);
                    precise float _5549 = 0.5f + float((_5516 >> 13u) & 8191u);
                    float _5560 = float((63u & _5541) & 255u);
                    float _5562 = float(((_5541 >> 11u) & 31u) & 255u);
                    float _5565 = float(((_5541 >> 6u) & 31u) & 255u);
                    precise float _5566 = 0.01587301678955554962158203125f * _5560;
                    precise float _5572 = (-0.0f) - mad(_472, mad(_508, _5548, -1.0f), mad(mad(_501, _5549, 1.0f), _481, _490));
                    precise float _5574 = 0.0322580635547637939453125f * _5565;
                    float _5578 = clamp((_5565 == 0.0f) ? 0.0f : _5574, 0.0f, 1.0f);
                    precise float _5579 = 0.0322580635547637939453125f * _5562;
                    float _5582 = clamp((_5562 == 0.0f) ? 0.0f : _5579, 0.0f, 1.0f);
                    float _5583 = mad(_5526, clamp((_5560 == 0.0f) ? 0.0f : _5566, 0.0f, 1.0f), mad(_5572, _5514.y, _1172));
                    precise float _5584 = 31.0f * _5578;
                    precise float _5588 = 31.0f * _5582;
                    precise float _5591 = _5583 * _5542;
                    float _5596 = clamp(((_5583 == 0.0f) || (_5542 == 0.0f)) ? 0.0f : _5591, 0.0f, 1.0f);
                    precise float _5599 = 63.0f * _5596;
                    uint _5607 = ((uint((_5578 == 0.0f) ? 0.0f : _5584) << 6u) | uint((_5596 == 0.0f) ? 0.0f : _5599)) | (uint((_5582 == 0.0f) ? 0.0f : _5588) << 11u);
                    heap_rwtex2d(min(_24.Load(min((((_56 + 512u) >> 5u) << 2u), 2147483584u)), NULL_SLOT))[uint2(_2491 >> 1u, _2493 >> 1u)] = asfloat(_5607).xxxx;
                    _5967 = _5607;
                    _5968 = _5607;
                }
                else
                {
                    _5967 = _5475;
                    _5968 = _149;
                }
                _5626 = _5967;
                _5627 = _5968;
                _5628 = true;
            }
            else
            {
                _5626 = _172;
                _5627 = _149;
                _5628 = false;
            }
            if (!_5628)
            {
                if ((uint4(_88, _88, _88, heap_bab(_80).Load(((min((_79 + 32u), 2147483584u) >> 2u) + 3u) << 2u))).w == 0u)
                {
                    heap_rwtex2d(min(tbl_y_448, NULL_SLOT))[uint2(_5626, _5627)] = 0.0f.xxxx;
                }
                else
                {
                    heap_rwtex2d(min(tbl_y_480, NULL_SLOT))[uint2(_5626, _5627)] = 0.0f.xxxx;
                    return;
                }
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
