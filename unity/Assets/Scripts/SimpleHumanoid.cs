using UnityEngine;

namespace UltimaZona
{
    // Boneco provisório feito de primitivas, com balanço de braços/pernas.
    // (O personagem completo com esqueleto e guarda-roupa do projeto Godot será portado numa fase seguinte.)
    public class SimpleHumanoid : MonoBehaviour
    {
        Transform armL, armR, legL, legR;
        float phase;
        public float speed;          // m/s atual (definido pelo controlador)
        public bool grounded = true;

        public static SimpleHumanoid Create(Transform parent, Color suit, Color skin, Color pants)
        {
            GameObject root = new GameObject("Boneco");
            root.transform.SetParent(parent, false);
            SimpleHumanoid h = root.AddComponent<SimpleHumanoid>();
            h.Build(suit, skin, pants);
            return h;
        }

        Transform Part(Transform parent, PrimitiveType type, Vector3 pos, Vector3 scale, Color col)
        {
            GameObject g = GameObject.CreatePrimitive(type);
            Collider c = g.GetComponent<Collider>();
            if (c != null) Destroy(c);
            g.transform.SetParent(parent, false);
            g.transform.localPosition = pos;
            g.transform.localScale = scale;
            MeshRenderer mr = g.GetComponent<MeshRenderer>();
            mr.sharedMaterial = Mats.Solid(col);
            mr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
            mr.receiveShadows = false;
            return g.transform;
        }

        Transform Limb(Vector3 pivot, float length, float width, Color col)
        {
            GameObject p = new GameObject("Membro");
            p.transform.SetParent(transform, false);
            p.transform.localPosition = pivot;
            Part(p.transform, PrimitiveType.Capsule, new Vector3(0f, -length * 0.5f, 0f), new Vector3(width, length * 0.5f, width), col);
            return p.transform;
        }

        void Build(Color suit, Color skin, Color pants)
        {
            Part(transform, PrimitiveType.Capsule, new Vector3(0f, 1.12f, 0f), new Vector3(0.46f, 0.30f, 0.30f), suit);
            Part(transform, PrimitiveType.Sphere, new Vector3(0f, 1.62f, 0f), new Vector3(0.28f, 0.30f, 0.28f), skin);
            Part(transform, PrimitiveType.Sphere, new Vector3(0f, 1.68f, -0.02f), new Vector3(0.30f, 0.26f, 0.30f), pants * 0.5f);
            armL = Limb(new Vector3(0.27f, 1.38f, 0f), 0.62f, 0.14f, suit);
            armR = Limb(new Vector3(-0.27f, 1.38f, 0f), 0.62f, 0.14f, suit);
            legL = Limb(new Vector3(0.11f, 0.84f, 0f), 0.84f, 0.18f, pants);
            legR = Limb(new Vector3(-0.11f, 0.84f, 0f), 0.84f, 0.18f, pants);
        }

        void Update()
        {
            float k = Mathf.Clamp01(speed / 7f);
            phase += Time.deltaTime * (speed * 1.25f);
            float s = Mathf.Sin(phase) * 48f * k;
            if (!grounded) s = 25f;
            legL.localRotation = Quaternion.Euler(s, 0f, 0f);
            legR.localRotation = Quaternion.Euler(-s, 0f, 0f);
            armL.localRotation = Quaternion.Euler(-s * 0.8f, 0f, 5f);
            armR.localRotation = Quaternion.Euler(s * 0.8f, 0f, -5f);
        }
    }
}
