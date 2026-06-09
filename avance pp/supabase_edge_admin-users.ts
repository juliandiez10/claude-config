// =============================================================
// PORTA PIAZZA — Edge Function "admin-users"
// Permite a un ADMINISTRADOR crear / eliminar / resetear usuarios.
// Pegar este código en Supabase → Edge Functions → función "admin-users".
// (SUPABASE_URL y SUPABASE_SERVICE_ROLE_KEY los provee Supabase solo.)
// =============================================================
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const MAIL_DOMAIN = "portapiazza.app";
function emailFromName(n: string): string {
  return n.trim().toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "")
    .replace(/[^a-z0-9\s]/g, "").replace(/\s+/g, ".") + "@" + MAIL_DOMAIN;
}
function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const url = Deno.env.get("SUPABASE_URL")!;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const admin = createClient(url, serviceKey, { auth: { persistSession: false } });

    // 1) Verificar que quien llama esté logueado y sea admin
    const authHeader = req.headers.get("Authorization") || "";
    const jwt = authHeader.replace("Bearer ", "");
    const { data: { user }, error: uerr } = await admin.auth.getUser(jwt);
    if (uerr || !user) return json({ error: "No autenticado" }, 401);

    const { data: prof } = await admin.from("profiles").select("rol").eq("id", user.id).maybeSingle();
    if (!prof || prof.rol !== "admin") {
      return json({ error: "Solo un administrador puede gestionar usuarios" }, 403);
    }

    // 2) Ejecutar la acción
    const { action, nombre, rol, id, pass } = await req.json();

    if (action === "create") {
      if (!nombre || !rol) return json({ error: "Faltan datos (nombre/categoría)" }, 400);
      const email = emailFromName(nombre);
      const { data, error } = await admin.auth.admin.createUser({
        email,
        password: pass || "portap2026",
        email_confirm: true,
        user_metadata: { nombre, rol },
      });
      if (error) return json({ error: error.message }, 400);
      return json({ ok: true, id: data.user.id, email });
    }

    if (action === "delete") {
      if (!id) return json({ error: "Falta id" }, 400);
      if (id === user.id) return json({ error: "No podés eliminarte a vos mismo" }, 400);
      const { data: tgt } = await admin.from("profiles").select("rol").eq("id", id).maybeSingle();
      if (tgt?.rol === "admin") {
        const { count } = await admin.from("profiles")
          .select("id", { count: "exact", head: true }).eq("rol", "admin");
        if ((count ?? 0) <= 1) return json({ error: "Debe quedar al menos un administrador" }, 400);
      }
      const { error } = await admin.auth.admin.deleteUser(id);
      if (error) return json({ error: error.message }, 400);
      return json({ ok: true });
    }

    if (action === "reset") {
      if (!id) return json({ error: "Falta id" }, 400);
      const { error } = await admin.auth.admin.updateUserById(id, { password: pass || "portap2026" });
      if (error) return json({ error: error.message }, 400);
      return json({ ok: true });
    }

    return json({ error: "Acción desconocida" }, 400);
  } catch (e) {
    return json({ error: String((e as Error)?.message || e) }, 500);
  }
});
