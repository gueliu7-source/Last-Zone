using UnityEngine;

namespace UltimaZona
{
    // Jogador em 3ª pessoa: mesmos valores do projeto Godot (velocidade 7, corrida 11, pulo 7, gravidade 22).
    [RequireComponent(typeof(CharacterController))]
    public class PlayerController : MonoBehaviour
    {
        public const float Speed = 7f;
        public const float SprintSpeed = 11f;
        public const float JumpVelocity = 7f;
        public const float Gravity = 22f;
        public float mouseSens = 1.45f;      // graus por unidade do eixo "Mouse X" (≈ 0,0025 rad/pixel do Godot)

        public Camera cam;
        public SimpleHumanoid body;
        CharacterController cc;
        float yaw, pitch = 0.2f;
        Vector3 vel;
        bool locked;
        int playerLayerMask;

        void Awake()
        {
            cc = GetComponent<CharacterController>();
            cc.height = 1.8f;
            cc.radius = 0.35f;
            cc.center = new Vector3(0f, 0.9f, 0f);
            cc.stepOffset = 0.4f;
            cc.skinWidth = 0.04f;
            gameObject.layer = 2;                       // Ignore Raycast: a câmera não colide com o jogador
            playerLayerMask = ~(1 << 2);
        }

        void SetLock(bool on)
        {
            locked = on;
            Cursor.lockState = on ? CursorLockMode.Locked : CursorLockMode.None;
            Cursor.visible = !on;
        }

        void Start() { SetLock(true); }

        void Update()
        {
            if (Input.GetKeyDown(KeyCode.Escape)) SetLock(false);
            if (!locked && Input.GetMouseButtonDown(0)) SetLock(true);

            if (locked)
            {
                yaw += Input.GetAxis("Mouse X") * mouseSens;
                pitch = Mathf.Clamp(pitch - Input.GetAxis("Mouse Y") * mouseSens, -60f, 70f);
            }
            transform.rotation = Quaternion.Euler(0f, yaw, 0f);

            Vector3 input = Vector3.zero;
            if (locked)
            {
                if (Input.GetKey(KeyCode.W)) input.z += 1f;
                if (Input.GetKey(KeyCode.S)) input.z -= 1f;
                if (Input.GetKey(KeyCode.D)) input.x += 1f;
                if (Input.GetKey(KeyCode.A)) input.x -= 1f;
            }
            if (input.sqrMagnitude > 1f) input.Normalize();
            bool sprint = Input.GetKey(KeyCode.LeftShift) && input.z > 0f;
            float sp = sprint ? SprintSpeed : Speed;
            Vector3 wish = transform.TransformDirection(input) * sp;

            bool grounded = cc.isGrounded;
            // aceleração suave no chão, controle reduzido no ar
            float acc = grounded ? 14f : 3f;
            vel.x = Mathf.MoveTowards(vel.x, wish.x, acc * sp * Time.deltaTime);
            vel.z = Mathf.MoveTowards(vel.z, wish.z, acc * sp * Time.deltaTime);
            if (grounded && vel.y < 0f) vel.y = -2f;
            if (grounded && locked && Input.GetKeyDown(KeyCode.Space)) vel.y = JumpVelocity;
            vel.y -= Gravity * Time.deltaTime;
            cc.Move(vel * Time.deltaTime);

            if (body != null)
            {
                body.speed = new Vector2(vel.x, vel.z).magnitude;
                body.grounded = grounded;
            }
            if (transform.position.y < -30f) Respawn();
        }

        public void cc_Teleport(Vector3 pos)
        {
            CharacterController c = GetComponent<CharacterController>();
            c.enabled = false;
            transform.position = pos;
            c.enabled = true;
            vel = Vector3.zero;
        }

        void Respawn()
        {
            cc.enabled = false;
            transform.position = new Vector3(0f, 6f, 0f);
            cc.enabled = true;
            vel = Vector3.zero;
        }

        void LateUpdate()
        {
            if (cam == null) return;
            Quaternion rot = Quaternion.Euler(pitch, yaw, 0f);
            Vector3 pivot = transform.position + Vector3.up * 1.85f + transform.right * 0.55f;
            Vector3 dir = rot * Vector3.back;
            float dist = 4.2f;
            RaycastHit hit;
            if (Physics.SphereCast(pivot, 0.2f, dir, out hit, dist, playerLayerMask, QueryTriggerInteraction.Ignore))
                dist = Mathf.Max(0.3f, hit.distance - 0.05f);
            cam.transform.position = pivot + dir * dist;
            cam.transform.rotation = rot;
        }
    }
}
