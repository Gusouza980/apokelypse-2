import { apply } from "./engine.js";
import { Denied } from "./shop.js";

const url = Deno.env.get("SUPABASE_URL")!;
const secret = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const anon = Deno.env.get("SUPABASE_ANON_KEY")!;
const reply = (body: unknown, status = 200) => Response.json(body, {status});

async function rpc(name: string, args: object) {
  const res = await fetch(url + "/rest/v1/rpc/" + name, {
    method: "POST",
    headers: { apikey: secret, Authorization: "Bearer " + secret, "Content-Type":"application/json" },
    body: JSON.stringify(args),
  });
  if (!res.ok) {
    await res.body?.cancel();
    if (res.status < 500) throw new Denied("database_rejected");
    throw new Error("database_unavailable");
  }
  return res.json();
}

Deno.serve(async req => {
  if (req.method !== "POST") return reply({},405);
  const auth = req.headers.get("Authorization") ?? "";
  if (!auth.startsWith("Bearer ")) return reply({},401);
  try {
    // Valide com o Auth antes de ler session_id ou usar as credenciais administrativas.
    const identity = await fetch(url + "/auth/v1/user", {headers:{Authorization:auth,apikey:anon}});
    if (!identity.ok) {
      await identity.body?.cancel();
      return reply({},identity.status >= 500 || identity.status === 429 ? 503 : 401);
    }
    const user = await identity.json();
    if (!user.id || !user.email_confirmed_at || user.is_anonymous) return reply({},403);
    const payload = auth.split(".")[1].replaceAll("-","+").replaceAll("_","/");
    const {session_id:session} = JSON.parse(atob(payload));
    if (!session) return reply({},401);
    const bytes = await req.arrayBuffer();
    if (bytes.byteLength > 4194304) return reply({},413);
    const fingerprint = Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256",bytes)),
        b => b.toString(16).padStart(2,"0")).join("");
    const input = JSON.parse(new TextDecoder().decode(bytes));
    if (typeof input?.operation !== "string" || !/^[a-f0-9]{32}$/.test(input.operation)
        || !Number.isSafeInteger(input.expected)) return reply({},400);
    const key = {player:user.id,op:input.operation,fingerprint};
    const snapshot = await rpc("economy_read",key);
    if (snapshot.replay) return reply(snapshot.replay);
    if (snapshot.revision !== input.expected) return reply({status:"conflict"});
    let update;
    try {
      update = apply(input,snapshot,session);
    } catch (e) {
      if (e instanceof Denied) throw e;
      return reply({error:"invalid_command"},400);
    }
    return reply(await rpc("economy_commit",{...key,expected:input.expected,...update}));
  } catch (e) {
    if (e instanceof Denied) return reply({error:e.message},422);
    if (e instanceof SyntaxError) return reply({},400);
    return reply({error:"try_again"},503);
  }
});
