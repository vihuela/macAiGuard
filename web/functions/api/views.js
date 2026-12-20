export async function onRequest(context) {
  const { request, env } = context;
  const headers = {
    "content-type": "application/json; charset=utf-8",
    "cache-control": "no-store, no-cache, must-revalidate",
    "access-control-allow-origin": "*",
  };

  if (request.method === "OPTIONS") {
    return new Response(null, { status: 204, headers });
  }

  const kv = env.STATS_KV;
  if (!kv) {
    return new Response(JSON.stringify({ views: null }), { status: 200, headers });
  }

  const key = "page_views_total";
  let current = parseInt((await kv.get(key)) || "0", 10);
  if (!Number.isFinite(current) || current < 0) current = 0;

  if (request.method === "POST") {
    const ua = request.headers.get("user-agent") || "";
    const isBot = /bot|crawler|spider|headless|curl|wget|python|uptime/i.test(ua);
    if (!isBot) {
      current += 1;
      await kv.put(key, String(current));
    }
  }

  return new Response(JSON.stringify({ views: current }), { status: 200, headers });
}
