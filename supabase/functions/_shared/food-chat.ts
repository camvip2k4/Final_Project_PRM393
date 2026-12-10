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
  if (typeof value !== "number" || !Number.isFinite(value) || value < 0) throw new HttpError(502, "invalid_catalog");
  return value;
}
export function parseCatalog(value: unknown): CatalogItem[] {
  if (!Array.isArray(value) || value.length > 30) throw new HttpError(502, "invalid_catalog");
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
  if (typeof body.reply !== "string" || !body.reply.trim() || body.reply.length > 4500 || !Array.isArray(body.restaurant_ids) || body.restaurant_ids.length > 5) throw new HttpError(502, "invalid_ai_response");
  const permitted = new Set(catalog.map((item) => item.id));
  const ids: string[] = [];
  for (const id of body.restaurant_ids) {
    if (!uuid(id) || !permitted.has(id) || ids.includes(id)) throw new HttpError(502, "invalid_recommendation");
    ids.push(id);
  }
  // Reject any UUID in prose that is not in the validated recommendation list.
  for (const id of body.reply.match(/[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}/gi) ?? []) {
    if (!ids.includes(id)) throw new HttpError(502, "invalid_recommendation");
  }
  return { reply: body.reply.trim(), restaurant_ids: ids };
}
export const cors = {
  "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS", "Cache-Control": "no-store",
};
export function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json; charset=utf-8", ...(status === 429 ? { "Retry-After": "60" } : {}) } });
}
export async function boundedJson(response: Response, maxBytes = 131072): Promise<unknown> {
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
      const error = record(body);
      if (error.message === "CHAT_RATE_LIMIT" || response.status === 429) throw new HttpError(429, "rate_limited");
      if (error.message === "CHAT_BUSY") throw new HttpError(409, "chat_busy");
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
