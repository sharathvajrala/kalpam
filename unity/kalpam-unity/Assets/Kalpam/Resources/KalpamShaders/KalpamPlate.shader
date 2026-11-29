// Kalpam painted sanctum: one depth layer of a plate (walls, curtains,
// idol on its peetham, steps and floor), drawn as a card in front of the
// darshan camera. The painting already carries its light; this adds what
// makes it alive: the sanctum's mood (ambient, which dims at the closing
// and brightens when the devotee's deepam is lit) and the warm glow of
// the real 3D flames in front of it (the deepam, the circling aarti) on
// the painted stone and gold. _Wet gives the idol a sheen during
// abhishekam. Alpha-blended with depth written, so 3D items behind a
// layer are hidden by it and items in front draw over it.
Shader "Kalpam/Plate"
{
    Properties
    {
        _MainTex ("Plate layer", 2D) = "white" {}
        _Exposure ("Exposure", Range(0.5, 2)) = 0.97
        _LampGain ("Lamp glow gain", Range(0, 2)) = 0.22
        _Wet ("Wet (abhishekam)", Range(0,1)) = 0
        _Cutoff ("Depth cutoff", Range(0,1)) = 0.35
    }
    SubShader
    {
        Tags { "RenderType"="Transparent" "Queue"="Transparent-100" "IgnoreProjector"="True" "RenderPipeline"="UniversalPipeline" }
        Pass
        {
            Name "KalpamPlate"
            Tags { "LightMode"="UniversalForward" }
            Blend SrcAlpha OneMinusSrcAlpha
            ZWrite On
            Cull Off

            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 3.0
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            half _Exposure;
            half _LampGain;
            half _Wet;
            half _Cutoff;

            float4 _KLampPos[8];
            half4 _KLampCol[8];
            half4 _KAmbient;

            struct appdata
            {
                float4 vertex : POSITION;
                float2 uv : TEXCOORD0;
            };

            struct v2f
            {
                float4 pos : SV_POSITION;
                float2 uv : TEXCOORD0;
                float3 wpos : TEXCOORD1;
            };

            v2f vert (appdata v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = v.uv;
                o.wpos = mul(unity_ObjectToWorld, v.vertex).xyz;
                return o;
            }

            half4 frag (v2f i) : SV_Target
            {
                half4 t = tex2D(_MainTex, i.uv);
                // Mood: ambient relative to the sanctum's resting light
                // (0.68, 0.54, 0.44), kept within a painterly range.
                half amb = dot(_KAmbient.rgb, half3(0.333, 0.333, 0.333)) / 0.553;
                half mood = clamp(lerp(1.0, amb, 0.5), 0.7, 1.06);
                half3 col = t.rgb * mood * _Exposure;

                // Warm light from the real flames in front of the plate.
                half3 glow = 0;
                [unroll]
                for (int k = 0; k < 8; k++)
                {
                    float3 d = _KLampPos[k].xyz - i.wpos;
                    half fall = 1.0 / (1.0 + dot(d, d) * 7.0);
                    glow += _KLampCol[k].rgb * (_KLampPos[k].w * fall);
                }
                half lum = dot(t.rgb, half3(0.3, 0.59, 0.11));
                // brighter on light stone and gold, a warm rim on dark stone
                col += t.rgb * glow * _LampGain + glow * 0.035 * (1.0 - lum);

                // Abhishekam: a wet sheen running down the dark stone.
                half streak = 0.5 + 0.5 * sin(i.uv.x * 180.0 + i.uv.y * 9.0 - _Time.y * 2.0);
                col += _Wet * (1.0 - lum) * (0.05 + 0.1 * streak * streak) * half3(1.0, 0.95, 0.85);

                clip(t.a - 0.02);
                return half4(col, t.a);
            }
            ENDCG
        }
    }
    Fallback Off
}
