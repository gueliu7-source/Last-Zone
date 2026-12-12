using System.Collections.Generic;
using UnityEngine;

namespace UltimaZona
{
    // Constrói o mapa (chão, estradas, prédios) a partir do map.json exportado do projeto Godot.
    public class WorldBuilder
    {
        public const float GroundY = 0.5f;
        const string Codes = "0123456789abcdefghijklmnopqrstuvwxyz";
        const int ChunkCells = 24;

        static readonly Color[] TypeColors =
        {
            new Color(0.18f, 0.52f, 0.78f), new Color(0.36f, 0.62f, 0.25f), new Color(0.86f, 0.78f, 0.55f),
            new Color(0.46f, 0.34f, 0.22f), new Color(0.50f, 0.50f, 0.52f), new Color(0.72f, 0.72f, 0.70f),
            new Color(0.60f, 0.60f, 0.62f), new Color(0.20f, 0.20f, 0.22f)
        };

        MapData map;
        Transform root;

        public Transform Root { get { return root; } }

        public void Build(MapData data, Transform parent)
        {
            map = data;
            GameObject go = new GameObject("Mundo");
            go.transform.SetParent(parent, false);
            root = go.transform;
            BuildWater();
            BuildGround();
            BuildRoads();
            BuildBoxes();
        }

        int CellType(int ix, int iz)
        {
            GroundDef g = map.ground;
            if (ix < 0 || iz < 0 || ix >= g.w || iz >= g.h) return 0;
            int k = Codes.IndexOf(g.rows[iz][ix]);
            return k < 0 ? 0 : k;
        }

        void AddChunk(string name, MeshBuilder mb, bool collider)
        {
            if (mb.Count == 0) return;
            GameObject go = new GameObject(name);
            go.transform.SetParent(root, false);
            go.isStatic = true;
            go.AddComponent<MeshFilter>().sharedMesh = mb.ToMesh(name);
            MeshRenderer mr = go.AddComponent<MeshRenderer>();
            mr.sharedMaterial = Mats.VertexColor();
            mr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
            mr.receiveShadows = false;
            if (collider) go.AddComponent<MeshCollider>().sharedMesh = go.GetComponent<MeshFilter>().sharedMesh;
        }

        void BuildWater()
        {
            MeshBuilder mb = new MeshBuilder();
            float s = 1400f;
            mb.Quad(new Vector3(-s, 0f, -s), new Vector3(-s, 0f, s), new Vector3(s, 0f, s), new Vector3(s, 0f, -s), Vector3.up, TypeColors[0]);
            AddChunk("Agua", mb, false);
        }

        void BuildGround()
        {
            GroundDef g = map.ground;
            float cell = g.cell;
            float hw = g.w * cell * 0.5f, hh = g.h * cell * 0.5f;
            Color side = new Color(0.40f, 0.32f, 0.22f);
            System.Random rnd = new System.Random(7);
            for (int cj = 0; cj < g.h; cj += ChunkCells)
            {
                for (int ci = 0; ci < g.w; ci += ChunkCells)
                {
                    MeshBuilder mb = new MeshBuilder();
                    for (int j = cj; j < Mathf.Min(cj + ChunkCells, g.h); j++)
                    {
                        for (int i = ci; i < Mathf.Min(ci + ChunkCells, g.w); i++)
                        {
                            int t = CellType(i, j);
                            if (t == 0) continue;
                            float x0 = i * cell - hw, x1 = x0 + cell, z0 = j * cell - hh, z1 = z0 + cell;
                            float k = 0.96f + (float)rnd.NextDouble() * 0.08f;
                            Color col = TypeColors[Mathf.Min(t, TypeColors.Length - 1)] * k;
                            col.a = 1f;
                            mb.Quad(new Vector3(x0, GroundY, z0), new Vector3(x0, GroundY, z1), new Vector3(x1, GroundY, z1), new Vector3(x1, GroundY, z0), Vector3.up, col);
                            // paredes laterais onde há água
                            float yb = -0.6f;
                            if (CellType(i - 1, j) == 0) mb.Quad(new Vector3(x0, yb, z1), new Vector3(x0, GroundY, z1), new Vector3(x0, GroundY, z0), new Vector3(x0, yb, z0), Vector3.left, side);
                            if (CellType(i + 1, j) == 0) mb.Quad(new Vector3(x1, yb, z0), new Vector3(x1, GroundY, z0), new Vector3(x1, GroundY, z1), new Vector3(x1, yb, z1), Vector3.right, side);
                            if (CellType(i, j - 1) == 0) mb.Quad(new Vector3(x0, yb, z0), new Vector3(x0, GroundY, z0), new Vector3(x1, GroundY, z0), new Vector3(x1, yb, z0), Vector3.back, side);
                            if (CellType(i, j + 1) == 0) mb.Quad(new Vector3(x1, yb, z1), new Vector3(x1, GroundY, z1), new Vector3(x0, GroundY, z1), new Vector3(x0, yb, z1), Vector3.forward, side);
                        }
                    }
                    AddChunk("Chao_" + ci + "_" + cj, mb, true);
                }
            }
        }

        void BuildRoads()
        {
            MeshBuilder mb = new MeshBuilder();
            Color asphalt = new Color(0.20f, 0.20f, 0.22f);
            float y = GroundY + 0.04f;
            foreach (RoadSegDef r in map.roadSegs)
            {
                Vector3 a = new Vector3(r.x0, y, r.z0), b = new Vector3(r.x1, y, r.z1);
                Vector3 d = b - a;
                if (d.sqrMagnitude < 0.0001f) continue;
                Vector3 side = Vector3.Cross(Vector3.up, d.normalized) * (r.hw + 0.5f);
                mb.Quad(a - side, b - side, b + side, a + side, Vector3.up, asphalt);
            }
            AddChunk("Estradas", mb, false);
        }

        static Color BuildingColor(int i, BoxDef b)
        {
            float h = b.sy;
            if (h < 2.5f) return new Color(0.50f, 0.38f, 0.26f);      // caixotes, cercas
            Color[] pal =
            {
                new Color(0.80f, 0.74f, 0.62f), new Color(0.66f, 0.68f, 0.72f), new Color(0.70f, 0.42f, 0.34f),
                new Color(0.58f, 0.64f, 0.58f), new Color(0.78f, 0.78f, 0.80f), new Color(0.62f, 0.55f, 0.48f)
            };
            return pal[Mathf.Abs(i * 7 + (int)b.x + (int)b.z) % pal.Length];
        }

        void BuildBoxes()
        {
            int n = map.boxes.Count;
            Dictionary<int, MeshBuilder> chunks = new Dictionary<int, MeshBuilder>();
            GameObject colRoot = new GameObject("Colisores");
            colRoot.transform.SetParent(root, false);
            colRoot.isStatic = true;
            float hw = map.half;
            for (int i = 0; i < n; i++)
            {
                BoxDef b = map.boxes[i];
                int cx = Mathf.Clamp(Mathf.FloorToInt((b.x + hw) / 48f), 0, 6);
                int cz = Mathf.Clamp(Mathf.FloorToInt((b.z + hw) / 48f), 0, 6);
                int key = cz * 7 + cx;
                MeshBuilder mb;
                if (!chunks.TryGetValue(key, out mb)) { mb = new MeshBuilder(); chunks[key] = mb; }
                mb.Box(new Vector3(b.x, b.y, b.z), new Vector3(b.sx, b.sy, b.sz), b.ry, BuildingColor(i, b));
                GameObject c = new GameObject("c");
                c.transform.SetParent(colRoot.transform, false);
                c.transform.position = new Vector3(b.x, b.y, b.z);
                c.transform.rotation = Quaternion.Euler(0f, b.ry * Mathf.Rad2Deg, 0f);
                c.isStatic = true;
                c.AddComponent<BoxCollider>().size = new Vector3(b.sx, b.sy, b.sz);
            }
            foreach (KeyValuePair<int, MeshBuilder> kv in chunks) AddChunk("Predios_" + kv.Key, kv.Value, false);
        }
    }
}
