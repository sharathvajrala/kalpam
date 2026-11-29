// Flames, glows, sparks, smoke and liquid droplets. Procedural shapes from
// UVs (no textures to license or download): _Shape 0 = soft disc,
// 1 = flame teardrop. Vertex colour tints (ParticleSystem friendly).
// uv1.x is a reveal order for the 18-step lamp cascade (_Reveal 0..1).
Shader "Kalpam/Glow"
{
    Properties
    {
        _Color ("Tint", Color) = (1,1,1,1)
        _Shape ("Shape (0 disc, 1 flame)", Range(0,1)) = 0
        _Reveal ("Reveal", Range(0,1.01)) = 1.01
        [Enum(UnityEngine.Rendering.BlendMode)] _SrcBlend ("Src Blend", Float) = 1
        [Enum(UnityEngine.Rendering.BlendMode)] _DstBlend ("Dst Blend", Float) = 1
    }
    SubShader
    {
        Tags { "RenderType"="Transparent" "Queue"="Transparent" "IgnoreProjector"="True" "RenderPipeline"="UniversalPipeline" }
        Pass
        {
            Name "KalpamGlow"
            Tags { "LightMode"="UniversalForward" }
            Blend [_SrcBlend] [_DstBlend]
            ZWrite Off
            Cull Off

            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 3.0
            #include "UnityCG.cginc"

            fixed4 _Color;
            half _Shape;
            half _Reveal;

            struct appdata
            {
                float4 vertex : POSITION;
                fixed4 color : COLOR;
                float2 uv : TEXCOORD0;
                float2 uv1 : TEXCOORD1;
            };

            struct v2f
            {
                float4 pos : SV_POSITION;
                half4 col : COLOR0;
                float2 uv : TEXCOORD0;
                half show : TEXCOORD1;
            };

            v2f vert (appdata v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.col = v.color * _Color;
                o.uv = v.uv;
                o.show = v.uv1.x <= _Reveal ? 1.0 : 0.0;
                return o;
            }

            half4 frag (v2f i) : SV_Target
            {
                float2 p = i.uv * 2.0 - 1.0;
                half disc = saturate(1.0 - length(p));
                disc *= disc;
                // Teardrop: narrow at the top (uv.y = 1), round at the base.
                float w = lerp(0.95, 0.12, saturate(i.uv.y));
                float2 q = float2(p.x / w, (p.y + 0.35) * 0.85);
                half flame = saturate(1.0 - length(q));
                flame = flame * flame * (1.6 - 0.6 * i.uv.y);
                half a = lerp(disc, flame, _Shape) * i.show;
                // Premultiplied for additive, plain alpha for alpha-blend.
                return half4(i.col.rgb * a * i.col.a, a * i.col.a);
            }
            ENDCG
        }
    }
    Fallback Off
}
