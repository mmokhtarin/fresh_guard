const GEMINI_MODEL = "gemini-3.5-flash-lite"; 

export default {
  async fetch(request, env) {
    if (request.method === "OPTIONS") {
      return new Response(null, {
        headers: {
          "Access-Control-Allow-Origin": "*",
          "Access-Control-Allow-Methods": "POST, OPTIONS",
          "Access-Control-Allow-Headers": "Content-Type",
        },
      });
    }

    if (request.method !== "POST") {
      return new Response(JSON.stringify({ error: "Method not allowed" }), {
        status: 405,
        headers: { "Content-Type": "application/json" },
      });
    }

    try {
      const payload = await request.json();

      // Strictly extract only the 6 anonymised numeric/context fields (PDPA 2010 / NFR-AI-04)
      const safePayload = {
        temperature_celsius: payload.temperature_celsius,
        humidity_rh: payload.humidity_rh,
        ethylene_ppm: payload.ethylene_ppm,
        ammonia_ppm: payload.ammonia_ppm,
        target_storage_type: payload.target_storage_type,
        duration_of_breach_minutes: payload.duration_of_breach_minutes,
      };

      const systemPrompt =
        "You are FreshGuard Cold Storage Diagnostics AI. Analyse the 6-field cold room breach telemetry and return strictly valid JSON with keys: " +
        "rootCause (string), spoilageRiskLevel ('Low', 'Moderate' or 'Critical'), " +
        "correctiveSteps (array of exactly 3 short actionable strings) and fefoRecommendation (string).";

      const geminiUrl =
        `https://generativelanguage.googleapis.com/v1beta/models/${GEMINI_MODEL}:generateContent?key=${env.GEMINI_API_KEY}`;

      const geminiResponse = await fetch(geminiUrl, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          contents: [
            {
              role: "user",
              parts: [
                { text: `${systemPrompt}\n\nTelemetry:\n${JSON.stringify(safePayload)}` },
              ],
            },
          ],
          generationConfig: {
            responseMimeType: "application/json",
            temperature: 0.2,
          },
        }),
      });

      if (!geminiResponse.ok) {
        const errText = await geminiResponse.text();
        return new Response(
          JSON.stringify({ error: "Gemini API error", details: errText }),
          { status: geminiResponse.status, headers: { "Content-Type": "application/json" } }
        );
      }

      const data = await geminiResponse.json();
      const rawText = data?.candidates?.[0]?.content?.parts?.[0]?.text ?? "{}";

      return new Response(rawText, {
        status: 200,
        headers: {
          "Content-Type": "application/json",
          "Access-Control-Allow-Origin": "*",
        },
      });
    } catch (err) {
      return new Response(
        JSON.stringify({ error: "Proxy failure", details: String(err) }),
        { status: 500, headers: { "Content-Type": "application/json" } }
      );
    }
  },
};
