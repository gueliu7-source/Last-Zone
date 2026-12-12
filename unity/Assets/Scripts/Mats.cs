using UnityEngine;

namespace UltimaZona
{
    public static class Mats
    {
        static Shader sh;
        static Material vcol;

        public static Shader Toon()
        {
            if (sh == null) sh = Shader.Find("UZ/VertexToon");
            if (sh == null) sh = Shader.Find("Unlit/Color");
            return sh;
        }

        // material que usa a cor de cada vértice
        public static Material VertexColor()
        {
            if (vcol == null) vcol = new Material(Toon());
            return vcol;
        }

        // material de cor sólida para primitivas (cubos, esferas…)
        public static Material Solid(Color col)
        {
            Material m = new Material(Toon());
            m.SetColor("_Color", col);
            return m;
        }
    }
}
