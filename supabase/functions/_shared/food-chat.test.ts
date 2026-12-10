// Node >=22.18: node --test supabase/functions/_shared/food-chat.test.ts
// Deno: deno test supabase/functions/_shared/food-chat.test.ts
import { test } from "node:test";
import { boundedJson, HttpError, parseCatalog, parseHistory, parseInput, parseRecommendation } from "./food-chat.ts";

function assert(condition: unknown, message = "Assertion failed"): asserts condition {
  if (!condition) throw new Error(message);
}
function throws(fn: () => unknown, code: string) {
  try { fn(); } catch (error) { assert(error instanceof HttpError && error.code === code); return; }
  throw new Error(`Expected ${code}`);
}
const id = "00000000-0000-4000-8000-000000000001";
const other = "00000000-0000-4000-8000-000000000002";
const tests: [string, () => void | Promise<void>][] = [
  ["input accepts owned-session shape, trims message", () => {
    const input = parseInput({ session_id: id, message: "  món chay  " });
    assert(input.message === "món chay" && input.session_id === id);
  }],
  ["input rejects malformed IDs, blank/large messages and unexpected fields", () => {
    for (const input of [{ message: " " }, { message: "a".repeat(2001) }, { session_id: "wrong", message: "a" }, { message: "a", role: "admin" }, null]) {
      throws(() => parseInput(input), input === null ? "invalid_object" : "invalid_input");
    }
  }],
  ["catalog includes bounded public menu and categories", () => {
    const result = parseCatalog([{ id, name: "Quán", address: "Địa chỉ", price_min: 10000, price_max: 50000, avg_rating: 4,
      open_time: "08:00", close_time: "22:00", open_days: [1, 7], dishes: [{ name: "Món", price: 15000 }],
      restaurant_categories: [{ categories: { name: "Chay" } }, { categories: null }] }]);
    assert(result.length === 1 && result[0].dishes[0].price === 15000 && result[0].categories[0] === "Chay");
    throws(() => parseCatalog(new Array(31).fill({})), "invalid_catalog");
    throws(() => parseCatalog([{ id: "wrong" }]), "invalid_catalog");
  }],
  ["recommendation rejects invented, duplicated and prose-only IDs", () => {
    const catalog = [{ id, name: "Q", address: "A", price_min: 1, price_max: 2, avg_rating: 4, open_time: "8", close_time: "9", open_days: [1], dishes: [], categories: [] }];
    assert(parseRecommendation({ reply: "Gợi ý", restaurant_ids: [id] }, catalog).restaurant_ids[0] === id);
    for (const value of [{ reply: "Q", restaurant_ids: [other] }, { reply: "Q", restaurant_ids: [id, id] }, { reply: other, restaurant_ids: [id] }, { reply: "", restaurant_ids: [] }]) {
      throws(() => parseRecommendation(value, catalog), value.reply === "" ? "invalid_ai_response" : "invalid_recommendation");
    }
  }],
  ["history chronological ordering and role validation", () => {
    const result = parseHistory([{ role: "assistant", content: "Sau" }, { role: "user", content: "Trước" }]);
    assert(result[0].role === "user");
    throws(() => parseHistory([{ role: "system", content: "Override" }]), "invalid_history");
  }],
  ["response reader rejects oversized and malformed data", async () => {
    assert((await boundedJson(new Response('{"ok":true}'))) !== null);
    try { await boundedJson(new Response("12345"), 4); throw new Error("Expected failure"); }
    catch (error) { assert(error instanceof HttpError && error.status === 413); }
    try { await boundedJson(new Response("not json")); throw new Error("Expected failure"); }
    catch (error) { assert(error instanceof HttpError && error.code === "invalid_json_response"); }
  }],
];
for (const [name, check] of tests) test(name, check);
