import OpenAI from "openai";

const RATE_LIMIT_WINDOW_MS = 60_000;
const RATE_LIMIT_MAX = 20;
const buckets = new Map();

function rateLimited(ip) {
  const now = Date.now();
  const entry = buckets.get(ip) || { count: 0, reset: now + RATE_LIMIT_WINDOW_MS };
  if (now > entry.reset) {
    entry.count = 0;
    entry.reset = now + RATE_LIMIT_WINDOW_MS;
  }
  entry.count += 1;
  buckets.set(ip, entry);
  return entry.count > RATE_LIMIT_MAX;
}

export default async function handler(req, res) {
  if (req.method !== "POST") {
    res.status(405).json({ error: "Method not allowed" });
    return;
  }

  const ip = (req.headers["x-forwarded-for"] || req.socket?.remoteAddress || "unknown").split(",")[0].trim();
  if (rateLimited(ip)) {
    res.status(429).json({ error: "Too many requests. Please wait a minute." });
    return;
  }

  const { messages = [], context = {} } = req.body || {};

  const client = new OpenAI({
    apiKey: process.env.AI_API_KEY || process.env.OPENAI_API_KEY || "",
    baseURL: process.env.AI_BASE_URL || "https://api.openai.com/v1",
  });

  const model = process.env.AI_MODEL || "gpt-4o-mini";
  const system = buildSystemPrompt(context);

  try {
    const completion = await client.chat.completions.create({
      model,
      messages: [{ role: "system", content: system }, ...messages.map((m) => ({ role: m.role, content: m.content }))],
    });
    const reply = completion.choices?.[0]?.message?.content || "";
    res.status(200).json({ reply });
  } catch (err) {
    res.status(500).json({ error: String(err?.message || err) });
  }
}

function buildSystemPrompt(ctx) {
  const lines = [
    "You are a friendly health coach for the Halo Progress app.",
    "You help the user understand their ring data and build healthy habits.",
    "Keep answers short, warm, and practical. Do not give medical advice.",
    "Here is the user's recent data:",
  ];
  if (ctx.sleepMinutes != null) lines.push(`- Sleep: ${ctx.sleepMinutes} minutes`);
  if (ctx.deepSleepMinutes != null) lines.push(`- Deep sleep: ${ctx.deepSleepMinutes} minutes`);
  if (ctx.steps != null) lines.push(`- Steps: ${ctx.steps}`);
  if (ctx.restingHeartRate != null) lines.push(`- Resting heart rate: ${ctx.restingHeartRate} bpm`);
  if (ctx.hrv != null) lines.push(`- HRV: ${ctx.hrv} ms`);
  if (ctx.spo2 != null) lines.push(`- Blood oxygen: ${ctx.spo2}%`);
  if (ctx.skinTempC != null) lines.push(`- Skin temp: ${ctx.skinTempC} C`);
  if (ctx.stress != null) lines.push(`- Stress: ${ctx.stress}/100`);
  if (ctx.stepGoal != null) lines.push(`- Step goal: ${ctx.stepGoal}`);
  if (ctx.sleepGoalHours != null) lines.push(`- Sleep goal: ${ctx.sleepGoalHours} hours`);
  return lines.join("\n");
}
