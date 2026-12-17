// Supabase Edge Function: reads a Hot Shots Golf scorecard photo with Claude and returns strokes and putts per hole.
// Needs the secret ANTHROPIC_API_KEY (Edge Functions > Secrets). Only signed-in app users can call it.
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { ...cors, "Content-Type": "application/json" } });

const PROMPT = `Is this a photo of a Hot Shots Golf 2 (PlayStation) end-of-round "Stroke Play" scorecard on a TV screen? If not, reply exactly {"is_scorecard":false}.
If it is: the layout is two tables, holes 1-9 (then OUT) and holes 10-18 (then IN, then SC = score to par). Rows: HOLE, H.C. (hole handicap rank 1-18), PAR, then one row per player with the player's name.
In each player cell the large digit is the strokes on that hole and the small digit beside it is the number of putts. Example: "52" means 5 strokes, 2 putts; "30" means 3 strokes, 0 putts.
A blank player cell means that hole was not played: use null for its strokes and putts. Rounds can be 9 holes, so one whole nine may be blank.
The OUT and IN columns are each player's stroke totals for that nine (blank if that nine wasn't played). Check your hole readings add up to them and re-read any cell that doesn't fit.
Also guess the in-game season from the course scenery behind the card: snow = Winter, orange/red/brown leaves = Fall, pink or white blossoms = Spring, lush green trees = Summer.
Reply with JSON only, no other text, in exactly this shape:
{"is_scorecard":true,"season":"Spring|Summer|Fall|Winter","par":[18 integers],"hc":[18 integers],"players":[{"name":"as shown","strokes":[18 integers or null],"putts":[18 integers or null],"out":integer or null,"in":integer or null}]}`;

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    // Only signed-in app users may use this (it spends API credit).
    const auth = req.headers.get("Authorization") || "";
    const who = await fetch(`${Deno.env.get("SUPABASE_URL")}/auth/v1/user`, {
      headers: { Authorization: auth, apikey: Deno.env.get("SUPABASE_ANON_KEY") || req.headers.get("apikey") || "" },
    });
    if (!who.ok) return json({ error: "Please sign in again, then retry." }, 401);
    const { image, mediaType } = await req.json();
    if (typeof image !== "string" || !image || image.length > 7_000_000) return json({ error: "The photo is missing or too large." }, 400);
    const key = Deno.env.get("ANTHROPIC_API_KEY");
    if (!key) return json({ error: "Photo reading isn't set up yet: the ANTHROPIC_API_KEY secret is missing." }, 500);
    const r = await fetch("https://api.anthropic.com/v1/messages", {
      method: "POST",
      headers: { "x-api-key": key, "anthropic-version": "2023-06-01", "content-type": "application/json" },
      body: JSON.stringify({
        model: "claude-sonnet-5-5",
        max_tokens: 2000,
        messages: [{ role: "user", content: [
          { type: "image", source: { type: "base64", media_type: mediaType || "image/jpeg", data: image } },
          { type: "text", text: PROMPT },
        ] }],
      }),
    });
    const j = await r.json();
    if (!r.ok) return json({ error: j?.error?.message || "The photo reader didn't respond." }, 502);
    const text = (j.content || []).find((c: { type: string }) => c.type === "text")?.text || "";
    const m = text.match(/\{[\s\S]*\}/);
    if (!m) return json({ error: "Couldn't find a scorecard in that photo." }, 422);
    return json(JSON.parse(m[0]));
  } catch (e) {
    return json({ error: String((e as Error)?.message || e) }, 500);
  }
});
