import { boundedJson, cors, HttpError, json, record, requestJson, uuid } from "../_shared/food-chat.ts";

function env(name: string): string {
  const value = Deno.env.get(name); if (!value) throw new HttpError(503, "backend_not_configured"); return value;
}
Deno.serve(async (request: Request): Promise<Response> => {
  if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });
  if (request.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  let invited = false;
  try {
    const authorization = request.headers.get("Authorization");
    if (!authorization || !/^Bearer \S+$/i.test(authorization)) throw new HttpError(401, "authentication_required");
    if (!request.headers.get("Content-Type")?.toLowerCase().startsWith("application/json")) throw new HttpError(415, "json_required");
    const base = env("SUPABASE_URL"), anon = env("SUPABASE_ANON_KEY"), service = env("SUPABASE_SERVICE_ROLE_KEY");
    const headers = { apikey: anon, Authorization: authorization };
    const user = record(await requestJson(`${base}/auth/v1/user`, { headers }));
    if (!uuid(user.id)) throw new HttpError(401, "authentication_required");
    const rows = await requestJson(`${base}/rest/v1/profiles?select=role,is_active&id=eq.${user.id}`, { headers });
    if (!Array.isArray(rows) || rows.length !== 1 || record(rows[0]).role !== "admin" || record(rows[0]).is_active !== true) throw new HttpError(403, "admin_required");
    const body = record(await boundedJson(new Response(request.body), 8192));
    if (Object.keys(body).some((key) => !["email", "full_name"].includes(key)) || typeof body.email !== "string" ||
      body.email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(body.email) ||
      typeof body.full_name !== "string" || !body.full_name.trim() || body.full_name.trim().length > 120) throw new HttpError(400, "invalid_input");
    const serviceHeaders = { apikey: service, Authorization: `Bearer ${service}`, "Content-Type": "application/json" };
    const invitation = record(await requestJson(`${base}/auth/v1/invite?redirect_to=${encodeURIComponent("com.prm393.holafood://auth-callback")}`, {
      method: "POST", headers: serviceHeaders, body: JSON.stringify({ email: body.email.trim(), data: { full_name: body.full_name.trim() } }),
    }));
    if (!uuid(invitation.id)) throw new HttpError(502, "invalid_invitation_response");
    invited = true;
    // Never overwrite existing admins or blocked users. No passwords are generated or returned.
    await requestJson(`${base}/rest/v1/rpc/provision_invited_owner`, {
      method: "POST", headers: serviceHeaders, body: JSON.stringify({ p_actor_id: user.id, p_user_id: invitation.id }),
    });
    return json({ user_id: invitation.id }, 201);
  } catch (error) {
    // Auth invitation and profile provisioning span services; retain invited account if provisioning fails.
    if (invited) return json({ error: "invitation_sent_role_provisioning_failed" }, 502);
    const failure = error instanceof HttpError ? error : new HttpError(500, "internal_error");
    return json({ error: failure.code }, failure.status);
  }
});
