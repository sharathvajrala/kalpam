// Kalpam sanctum: "baked-look" lighting for low-end phones.
// Static light lives in vertex colours (computed once when the sanctum is
// generated: hemisphere, contact darkening, warm bounce from the temple's
// standing lamps). Up to 8 dynamic lamp lights (deepams, the aarti flame)
// are added per vertex from global arrays, so every flame lights the idol
// at the cost of a few ALU ops, plus one warm key light (the sreekovil's
// golden light on the deity). Vertex alpha = surface kind (MeshKit):
// 0 matte, 0.2 stone grain, 0.4 woven cloth, 0.5..1 metal/polished stone.
// Grain, weave and the gold's reflection are procedural (no textures), so
// the look holds on a ₹10k phone.
Shader "Kalpam/Baked"
{
    Properties
    {
        _Color ("Tint", Color) = (1,1,1,1)
        _Emission ("Emission", Color) = (0,0,0,0)
        _Gloss ("Gloss scale", Range(0,2)) = 1
        _Wet ("Wet (abhishekam)", Range(0,1)) = 0
        [Enum(UnityEngine.Rendering.CullMode)] _Cull ("Cull", Float) = 2
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" "RenderPipeline"="UniversalPipeline" }
        Pass
        {
            Name "KalpamForward"
            Tags { "LightMode"="UniversalForward" }
            Cull [_Cull]
            ZWrite On

            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 3.0
            #pragma multi_compile_instancing
            #include "UnityCG.cginc"

            fixed4 _Color;
            half4 _Emission;
            half _Gloss;
            half _Wet;

            float4 _KLampPos[8];   // xyz = position, w = intensity
            half4 _KLampCol[8];
            half4 _KAmbient;
            half4 _KFogColor;
            float4 _KFog;          // x = fog start, y = fog end (metres from camera)
            half4 _KKeyDir;        // xyz = direction towards the key light
            half4 _KKeyCol;        // rgb = key colour * intensity

            struct appdata
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL;
                float4 color : COLOR;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct v2f
            {
                float4 pos : SV_POSITION;
                half4 col : COLOR0;
                float3 wpos : TEXCOORD0;
                half3 n : TEXCOORD1;
                half kind : TEXCOORD2;
            };

            float hash3(float3 p)
            {
                p = frac(p * 0.3183099 + 0.1);
                p *= 17.0;
                return frac(p.x * p.y * p.z * (p.x + p.y + p.z));
            }

            float vnoise(float3 x)
            {
                float3 i = floor(x);
                float3 f = frac(x);
                f = f * f * (3.0 - 2.0 * f);
                return lerp(lerp(lerp(hash3(i), hash3(i + float3(1,0,0)), f.x),
                                 lerp(hash3(i + float3(0,1,0)), hash3(i + float3(1,1,0)), f.x), f.y),
                            lerp(lerp(hash3(i + float3(0,0,1)), hash3(i + float3(1,0,1)), f.x),
                                 lerp(hash3(i + float3(0,1,1)), hash3(i + float3(1,1,1)), f.x), f.y), f.z);
            }

            v2f vert (appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                float3 wp = mul(unity_ObjectToWorld, v.vertex).xyz;
                half3 n = normalize(UnityObjectToWorldNormal(v.normal));
                half3 light = _KAmbient.rgb * (0.65 + 0.35 * n.y);
                light += _KKeyCol.rgb * saturate(dot(n, _KKeyDir.xyz) * 0.8 + 0.2);
                for (int i = 0; i < 8; i++)
                {
                    float3 d = _KLampPos[i].xyz - wp;
                    float dist2 = dot(d, d);
                    half3 l = d * rsqrt(dist2 + 1e-4);
                    half ndl = saturate(dot(n, l) * 0.7 + 0.3);
                    light += _KLampCol[i].rgb * (_KLampPos[i].w * ndl / (1.0 + dist2 * 5.0));
                }
                o.col = half4(v.color.rgb * _Color.rgb * light, 1);
                o.wpos = wp;
                o.n = n;
                o.kind = v.color.a;
                o.pos = UnityObjectToClipPos(v.vertex);
                return o;
            }

            half4 frag (v2f i) : SV_Target
            {
                half3 n = normalize(i.n);
                float3 toCam = _WorldSpaceCameraPos.xyz - i.wpos;
                half3 vdir = normalize(toCam);
                half3 col = i.col.rgb;
                half kind = i.kind;
                half gloss = 0;
                if (kind > 0.5)
                {
                    gloss = (kind - 0.5) * 2.0;
                }
                else if (kind > 0.1 && kind < 0.3)
                {
                    // Stone: soft mottling, fine grit, faint veins.
                    float3 p = i.wpos;
                    float m = vnoise(p * 6.0) * 0.6 + vnoise(p * 23.0) * 0.4;
                    float grit = vnoise(p * 90.0);
                    float vein = 1.0 - smoothstep(0.0, 0.06, abs(vnoise(p * 3.0 + float3(0, 0, 7)) - 0.5));
                    col *= 0.8 + 0.32 * m + 0.1 * (grit - 0.5) - 0.12 * vein;
                }
                else if (kind > 0.3 && kind < 0.5)
                {
                    // Cloth: vertical folds catching the light, plus weave.
                    float u = i.wpos.x * 9.0 + i.wpos.z * 9.0 + vnoise(i.wpos * 2.0) * 3.0;
                    float fold = 0.5 + 0.5 * sin(u * 3.14159);
                    float weave = vnoise(i.wpos * 140.0);
                    col *= 0.68 + 0.42 * fold + 0.08 * (weave - 0.5);
                    col += pow(fold, 6.0) * 0.06 * _KKeyCol.rgb;
                }
                if (_Wet > 0) gloss = max(gloss, _Wet * 0.8);
                gloss = saturate(gloss * _Gloss);
                if (gloss > 0.01)
                {
                    // Metal / polished stone: lamp and key highlights, a warm
                    // sanctum reflected above (ivory walls, gold light) and
                    // dark below, hammered-metal variation, rim.
                    half3 r = reflect(-vdir, n);
                    half3 l0 = normalize(_KLampPos[0].xyz - i.wpos);
                    half3 l1 = normalize(_KLampPos[1].xyz - i.wpos);
                    half3 l2 = normalize(_KLampPos[2].xyz - i.wpos);
                    half3 l3 = normalize(_KLampPos[3].xyz - i.wpos);
                    half3 s = pow(saturate(dot(r, l0)), 24.0) * _KLampPos[0].w * _KLampCol[0].rgb
                           + pow(saturate(dot(r, l1)), 24.0) * _KLampPos[1].w * _KLampCol[1].rgb
                           + pow(saturate(dot(r, l2)), 16.0) * _KLampPos[2].w * _KLampCol[2].rgb
                           + pow(saturate(dot(r, l3)), 16.0) * _KLampPos[3].w * _KLampCol[3].rgb;
                    half3 spec = s + pow(saturate(dot(r, _KKeyDir.xyz)), 30.0) * _KKeyCol.rgb * 1.4;
                    half up = saturate(r.y * 0.5 + 0.5);
                    half3 env = lerp(half3(0.10, 0.05, 0.03), half3(0.95, 0.78, 0.5), up * up) * (0.35 + 0.65 * _KAmbient.r);
                    half ham = 0.85 + 0.3 * vnoise(i.wpos * 55.0);
                    half rim = pow(1.0 - saturate(dot(n, vdir)), 3.0);
                    half3 tint = i.col.rgb / max(0.05, max(i.col.r, max(i.col.g, i.col.b)));
                    col = col * (1.0 - 0.3 * gloss) + (env * lerp(half3(1,1,1), tint, 0.6) * 0.42 * ham + spec * 0.8) * gloss;
                    col += rim * gloss * half3(0.6, 0.42, 0.14) * (0.4 + _KAmbient.r);
                }
                col += _Emission.rgb;
                half fog = saturate((length(toCam) - _KFog.x) / max(0.01, _KFog.y - _KFog.x));
                col = lerp(col, _KFogColor.rgb, fog * _KFogColor.a);
                return half4(col, 1);
            }
            ENDCG
        }
    }
    Fallback Off
}
