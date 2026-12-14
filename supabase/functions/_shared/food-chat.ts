export class HttpError extends Error {
  status: number;
  code: string;
  constructor(status: number, code: string) { super(code); this.status = status; this.code = code; }
}
export function record(value: unknown): Record<string, unknown> {
  if (!value || typeof value !== "object" || Array.isArray(value)) throw new HttpError(400, "invalid_object");
  return value as Record<string, unknown>; // Guard above establishes an object with unknown values.
}
export function uuid(value: unknown): value is string {
  return typeof value === "string" && /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(value);
}
export function parseInput(value: unknown): { message: string; session_id?: string } {
  const body = record(value);
  if (Object.keys(body).some((key) => !["message", "session_id"].includes(key)) ||
    typeof body.message !== "string" || !body.message.trim() || body.message.trim().length > 2000 ||
    (body.session_id !== undefined && !uuid(body.session_id))) throw new HttpError(400, "invalid_input");
  return { message: body.message.trim(), ...(body.session_id ? { session_id: String(body.session_id) } : {}) };
}
export interface CatalogItem {
  id: string; name: string; address: string; price_min: number; price_max: number;
  avg_rating: number; open_time: string; close_time: string; open_days: number[];
  dishes: { name: string; price: number }[]; categories: string[];
}
function text(value: unknown, max: number): string {
  if (typeof value !== "string") throw new HttpError(502, "invalid_catalog");
  return value.slice(0, max);
}
function number(value: unknown): number {
  const num = typeof value === "string" && value.trim() !== "" ? Number(value) : value;
  if (typeof num !== "number" || !Number.isFinite(num) || num < 0) throw new HttpError(502, "invalid_catalog");
  return num;
}
export function parseCatalog(value: unknown): CatalogItem[] {
  if (!Array.isArray(value) || value.length > 50) throw new HttpError(502, "invalid_catalog");
  return value.map((raw) => {
    const item = record(raw);
    if (!uuid(item.id) || !Array.isArray(item.dishes) || !Array.isArray(item.restaurant_categories) || !Array.isArray(item.open_days) ||
      item.open_days.some((day) => !Number.isInteger(day) || day < 1 || day > 7)) throw new HttpError(502, "invalid_catalog");
    return {
      id: item.id, name: text(item.name, 160), address: text(item.address, 500),
      price_min: number(item.price_min), price_max: number(item.price_max), avg_rating: number(item.avg_rating),
      open_time: text(item.open_time, 16), close_time: text(item.close_time, 16), open_days: item.open_days,
      dishes: item.dishes.slice(0, 8).map((rawDish) => {
        const dish = record(rawDish); return { name: text(dish.name, 160), price: number(dish.price) };
      }),
      categories: item.restaurant_categories.slice(0, 20).flatMap((rawCategory) => {
        const category = record(rawCategory).categories;
        return category === null ? [] : [text(record(category).name, 100)];
      }),
    };
  });
}
export function parseHistory(value: unknown): { role: "user" | "assistant"; content: string }[] {
  if (!Array.isArray(value) || value.length > 12) throw new HttpError(502, "invalid_history");
  return value.map<{ role: "user" | "assistant"; content: string }>((raw) => {
    const item = record(raw);
    if ((item.role !== "user" && item.role !== "assistant") || typeof item.content !== "string") throw new HttpError(502, "invalid_history");
    return { role: item.role, content: item.content.slice(0, 2000) };
  }).reverse();
}
export function parseRecommendation(value: unknown, catalog: CatalogItem[]): { reply: string; restaurant_ids: string[] } {
  const body = record(value);
  if (typeof body.reply !== "string" || !body.reply.trim() || !Array.isArray(body.restaurant_ids)) {
    throw new HttpError(502, "invalid_ai_response");
  }
  const permitted = new Set(catalog.map((item) => item.id));
  const ids: string[] = [];
  for (const id of body.restaurant_ids) {
    if (uuid(id) && permitted.has(id) && !ids.includes(id)) {
      ids.push(id);
    }
    if (ids.length >= 5) break;
  }
  return { reply: body.reply.trim().slice(0, 4500), restaurant_ids: ids };
}

export function parseGeminiReply(value: unknown): unknown {
  const body = record(value);
  if (!Array.isArray(body.candidates) || !body.candidates.length) {
    throw new HttpError(502, "invalid_ai_response");
  }
  const candidate = record(body.candidates[0]);
  const content = record(candidate.content);
  if (!Array.isArray(content.parts) || !content.parts.length) {
    throw new HttpError(502, "invalid_ai_response");
  }
  let textPart: string | undefined;
  let fallbackPart: string | undefined;
  for (const rawPart of content.parts) {
    const part = record(rawPart);
    if (typeof part.text === "string" && part.text.trim()) {
      fallbackPart = part.text.trim();
      if (part.thought !== true) {
        textPart = fallbackPart;
        break;
      }
    }
  }
  const raw = textPart ?? fallbackPart;
  if (!raw) throw new HttpError(502, "invalid_ai_response");
  const cleaned = raw.replace(/^```(?:json)?\s*/i, "").replace(/\s*```$/, "").trim();
  try {
    return JSON.parse(cleaned);
  } catch {
    return { reply: cleaned.slice(0, 4500), restaurant_ids: [] };
  }
}
export const cors = {
  "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS", "Cache-Control": "no-store",
};
export function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json; charset=utf-8", ...(status === 429 ? { "Retry-After": "60" } : {}) } });
}
export async function boundedJson(response: Response, maxBytes = 524288): Promise<unknown> {
  if (!response.body) throw new HttpError(502, "empty_response");
  const reader = response.body.getReader();
  const chunks: Uint8Array[] = []; let size = 0;
  try {
    while (true) {
      const result = await reader.read(); if (result.done) break;
      size += result.value.byteLength;
      if (size > maxBytes) { await reader.cancel(); throw new HttpError(413, "payload_too_large"); }
      chunks.push(result.value);
    }
  } finally { reader.releaseLock(); }
  const bytes = new Uint8Array(size); let offset = 0;
  for (const chunk of chunks) { bytes.set(chunk, offset); offset += chunk.byteLength; }
  try { return JSON.parse(new TextDecoder().decode(bytes)); }
  catch { throw new HttpError(502, "invalid_json_response"); }
}
export async function requestJson(url: string, init: RequestInit, timeout = 8000): Promise<unknown> {
  const controller = new AbortController(); const timer = setTimeout(() => controller.abort(), timeout);
  try {
    const response = await fetch(url, { ...init, signal: controller.signal });
    if (response.status === 204) return null;
    const body = await boundedJson(response);
    if (!response.ok) {
      console.error("Upstream error:", url, response.status, JSON.stringify(body));
      const error = record(body);
      const nested = error.error && typeof error.error === "object" && !Array.isArray(error.error)
        ? (error.error as Record<string, unknown>)
        : undefined;
      const msg = `${error.message ?? nested?.message ?? ""}`;
      const statusText = `${nested?.status ?? ""}`;
      if (msg === "CHAT_RATE_LIMIT" || response.status === 429 || statusText === "RESOURCE_EXHAUSTED") {
        throw new HttpError(429, "rate_limited");
      }
      if (msg === "CHAT_BUSY") throw new HttpError(409, "chat_busy");
      if (statusText === "INVALID_ARGUMENT" && msg.includes("API key not valid")) {
        throw new HttpError(502, "gemini_api_key_invalid");
      }
      if (msg.includes("API_KEY_INVALID")) throw new HttpError(502, "gemini_api_key_invalid");
      if (url.includes("generativelanguage.googleapis.com") && (response.status === 404 || statusText === "NOT_FOUND")) {
        throw new HttpError(502, "gemini_model_not_found");
      }
      if (url.includes("generativelanguage.googleapis.com") && (response.status === 503 || statusText === "UNAVAILABLE")) {
        throw new HttpError(503, "gemini_overloaded");
      }
      if (response.status === 401 || response.status === 403) throw new HttpError(response.status, "access_denied");
      throw new HttpError(502, "upstream_unavailable");
    }
    return body;
  } catch (error) {
    if (error instanceof HttpError) throw error;
    if (controller.signal.aborted) throw new HttpError(504, "upstream_timeout");
    throw new HttpError(502, "upstream_unavailable");
  } finally { clearTimeout(timer); }
}
