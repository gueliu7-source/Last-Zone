using System;
using System.Collections.Generic;
using UnityEngine;

namespace UltimaZona
{
    [Serializable] public class RegionDef { public string name; public float x, z, r; }
    [Serializable] public class BoxDef { public float x, y, z, sx, sy, sz, ry; }
    [Serializable] public class PointDef { public float x, y, z; }
    [Serializable] public class CarDef { public float x, y, z, ry; }
    [Serializable] public class RoadSegDef { public float x0, z0, x1, z1, hw; }
    [Serializable] public class PieceDef { public string id; public float x, y, z, ry; }
    [Serializable] public class GroundDef { public int w, h; public float cell; public List<string> rows; }

    [Serializable]
    public class MapData
    {
        public float half;
        public List<RegionDef> regions;
        public List<BoxDef> boxes;
        public List<PointDef> loot;
        public List<PointDef> spawns;
        public List<CarDef> cars;
        public List<RoadSegDef> roadSegs;
        public List<PieceDef> pieces;
        public GroundDef ground;

        public static MapData Load()
        {
            TextAsset ta = Resources.Load<TextAsset>("map");
            if (ta == null)
            {
                Debug.LogError("map.json não encontrado em Assets/Resources");
                return null;
            }
            return JsonUtility.FromJson<MapData>(ta.text);
        }

        public string RegionAt(float x, float z)
        {
            string best = "Mar";
            float bd = float.MaxValue;
            foreach (RegionDef r in regions)
            {
                float d = Mathf.Sqrt((r.x - x) * (r.x - x) + (r.z - z) * (r.z - z));
                if (d < r.r && d < bd) { bd = d; best = r.name; }
            }
            return best;
        }
    }
}
