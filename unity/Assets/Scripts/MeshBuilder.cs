using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

namespace UltimaZona
{
    // Monta malhas com cor por vértice (1 material, poucas chamadas de desenho).
    public class MeshBuilder
    {
        public List<Vector3> v = new List<Vector3>();
        public List<Vector3> n = new List<Vector3>();
        public List<Color> c = new List<Color>();
        public List<int> t = new List<int>();

        public int Count { get { return v.Count; } }

        // quad com vértices a,b,c,d em sentido horário visto pela frente (normal = nrm)
        public void Quad(Vector3 a, Vector3 b, Vector3 cc, Vector3 d, Vector3 nrm, Color col)
        {
            int i = v.Count;
            v.Add(a); v.Add(b); v.Add(cc); v.Add(d);
            for (int k = 0; k < 4; k++) { n.Add(nrm); c.Add(col); }
            t.Add(i); t.Add(i + 1); t.Add(i + 2);
            t.Add(i); t.Add(i + 2); t.Add(i + 3);
        }

        // caixa com giro em Y; centro, tamanho (x,y,z)
        public void Box(Vector3 center, Vector3 size, float ryRad, Color col, bool bottom = false)
        {
            Quaternion q = Quaternion.Euler(0f, ryRad * Mathf.Rad2Deg, 0f);
            Vector3 h = size * 0.5f;
            Vector3[] p = new Vector3[8];
            for (int i = 0; i < 8; i++)
            {
                Vector3 s = new Vector3((i & 1) == 0 ? -h.x : h.x, (i & 2) == 0 ? -h.y : h.y, (i & 4) == 0 ? -h.z : h.z);
                p[i] = center + q * s;
            }
            // índices: bit0 = x, bit1 = y, bit2 = z
            Vector3 right = q * Vector3.right, up = Vector3.up, fwd = q * Vector3.forward;
            Quad(p[0], p[2], p[3], p[1], -fwd, col);                     // -z
            Quad(p[5], p[7], p[6], p[4], fwd, col);                      // +z
            Quad(p[4], p[6], p[2], p[0], -right, col);                   // -x
            Quad(p[1], p[3], p[7], p[5], right, col);                    // +x
            Quad(p[2], p[6], p[7], p[3], up, col * 1.08f);               // topo
            if (bottom) Quad(p[0], p[1], p[5], p[4], -up, col * 0.7f);
        }

        public Mesh ToMesh(string name)
        {
            Mesh m = new Mesh();
            m.name = name;
            m.indexFormat = v.Count > 60000 ? IndexFormat.UInt32 : IndexFormat.UInt16;
            m.SetVertices(v);
            m.SetNormals(n);
            m.SetColors(c);
            m.SetTriangles(t, 0);
            m.RecalculateBounds();
            return m;
        }
    }
}
