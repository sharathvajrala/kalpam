// Kalpam sanctum: "baked-look" lighting for low-end phones.
// Static light lives in vertex colours (computed once when the sanctum is
// generated: hemisphere, contact darkening, warm bounce from the temple's
// standing lamps). Up to 8 dynamic lamp lights (deepams, the aarti flame)
// are added per vertex from global arrays, so every flame lights the idol
// at the cost of a few ALU ops. Vertex alpha = gloss (0 stone, 1 gold).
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
                half gloss : TEXCOORD2;
            };

            v2f vert (appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                float3 wp = mul(unity_ObjectToWorld, v.vertex).xyz;
                half3 n = normalize(UnityObjectToWorldNormal(v.normal));
                half3 light = _KAmbient.rgb * (0.65 + 0.35 * n.y);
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
                o.gloss = saturate(v.color.a * _Gloss + _Wet * 0.8);
                o.pos = UnityObjectToClipPos(v.vertex);
                return o;
            }

            half4 frag (v2f i) : SV_Target
            {
                half3 n = normalize(i.n);
                float3 toCam = _WorldSpaceCameraPos.xyz - i.wpos;
                half3 vdir = normalize(toCam);
                half3 col = i.col.rgb;
                if (i.gloss > 0.01)
                {
                    // Brass/gold sheen: specular from the two key lamps + rim.
                    half3 r = reflect(-vdir, n);
                    half3 l0 = normalize(_KLampPos[0].xyz - i.wpos);
                    half3 l1 = normalize(_KLampPos[1].xyz - i.wpos);
                    half s0 = pow(saturate(dot(r, l0)), 18.0) * _KLampPos[0].w;
                    half s1 = pow(saturate(dot(r, l1)), 18.0) * _KLampPos[1].w;
                    half rim = pow(1.0 - saturate(dot(n, vdir)), 3.0);
                    col += (s0 * _KLampCol[0].rgb + s1 * _KLampCol[1].rgb) * 0.6 * i.gloss;
                    col += rim * i.gloss * half3(0.55, 0.38, 0.12) * (0.4 + _KAmbient.r);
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
