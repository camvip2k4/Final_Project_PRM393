// Read static sample literals only; never execute code from the reference web.
// node scripts/generate-web-catalog-seed.mjs [--check]
import { readFileSync, writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import assert from 'node:assert/strict';

const source = new URL('../../Project/HolaFood/data.md', import.meta.url);
const target = new URL('../supabase/seed.sql', import.meta.url);
const text = readFileSync(source, 'utf8');
const categorySection = text.split('export const categories: Category[] = [')[1]?.split('\n];')[0];
const restaurantSection = text.split('export const restaurants: Restaurant[] = [')[1]?.split('\n];')[0];
assert(categorySection && restaurantSection, 'Source catalog sections not found');

function stringField(object, name, optional = false) {
  const match = object.match(new RegExp(`\\b${name}:\\s*'((?:[^'\\\\]|\\\\.)*)'`));
  if (!match) { assert(optional, `Missing ${name}`); return null; }
  // These source literals need only JS escaped quotes/backslashes; reject unknown escapes.
  assert(!/\\(?!['\\])/.test(match[1]), `Unsupported escape in ${name}`);
  return match[1].replace(/\\(['\\])/g, '$1');
}
function numericField(object, name) {
  const match = object.match(new RegExp(`\\b${name}:\\s*(-?\\d+(?:\\.\\d+)?)`));
  assert(match, `Missing numeric field ${name}`);
  return Number(match[1]);
}
function arrayField(object, name) {
  const match = object.match(new RegExp(`\\b${name}:\\s*\\[([^\\]]*)\\]`));
  assert(match, `Missing array ${name}`);
  return match[1].trim() ? match[1].split(',').map(v => v.trim()) : [];
}
const categories = [...categorySection.matchAll(/\{([^{}]+)\}/g)].map(([, object]) => ({
  id: numericField(object, 'id'), name: stringField(object, 'name'),
  slug: stringField(object, 'slug'), icon: stringField(object, 'icon'), sort: numericField(object, 'sort_order'),
}));
const restaurants = restaurantSection.split(/\n  \{\s*\n/).slice(1).map(object => {
  const menu = object.match(/dishes:\s*makeDishes\('([^']+)',\s*\[([\s\S]*?)\]\)/);
  assert(menu, 'Missing menu');
  const id = stringField(object, 'id');
  assert.equal(menu[1], id);
  const links = [...object.matchAll(/categories\[(\d+)\]/g)].map(([, index]) => {
    assert(categories[Number(index)], 'Unknown category reference');
    return categories[Number(index)].slug;
  });
  assert(links.length);
  const dishes = [...menu[2].matchAll(/\{([^{}]+)\}/g)].map(([, item], index) => ({
    name: stringField(item, 'name'), description: stringField(item, 'desc'),
    price: numericField(item, 'price'), signature: /\bsig:\s*true\b/.test(item), order: index,
  }));
  return { id, name: stringField(object, 'name'), slug: stringField(object, 'slug'),
    description: stringField(object, 'description'), address: stringField(object, 'address'),
    latitude: numericField(object, 'latitude'), longitude: numericField(object, 'longitude'),
    phone: stringField(object, 'phone'), start: stringField(object, 'open_time'), end: stringField(object, 'close_time'),
    days: arrayField(object, 'open_days').map(Number),
    meals: arrayField(object, 'meal_periods').map(v => { assert(/^'[a-z_]+'$/.test(v)); return v.slice(1,-1); }),
    min: numericField(object, 'price_min'), max: numericField(object, 'price_max'),
    maps: stringField(object, 'google_maps_url'), created: stringField(object, 'created_at'), links, dishes,
  };
});
assert.equal(categories.length, 10);
assert.equal(restaurants.length, 10);
assert.equal(restaurants.reduce((n,r) => n+r.dishes.length,0), 35);
assert.equal(new Set(categories.map(c=>c.slug)).size, categories.length);
assert.equal(new Set(restaurants.map(r=>r.slug)).size, restaurants.length);
for (const r of restaurants) {
  assert(r.min >= 0 && r.max >= r.min && r.latitude >= -90 && r.latitude <= 90 && r.longitude >= -180 && r.longitude <= 180);
  assert(r.dishes.length && r.dishes.every(d=>d.price >= 0));
  assert.equal(new Set(r.dishes.map(d=>d.name)).size,r.dishes.length);
}
function uuid(key) {
  const hash = createHash('sha256').update(`holafood-web-sample:${key}`).digest('hex').slice(0,32).split('');
  hash[12] = '5'; hash[16] = '8';
  const h=hash.join('');
  return `${h.slice(0,8)}-${h.slice(8,12)}-${h.slice(12,16)}-${h.slice(16,20)}-${h.slice(20)}`;
}
const sql = v => v === null ? 'NULL' : typeof v === 'boolean' ? String(v) : typeof v === 'number' ? String(v) : `'${String(v).replaceAll("'", "''")}'`;
const array = (items,type) => `ARRAY[${items.map(sql).join(', ')}]::${type}[]`;
const lines = [
  '-- HolaFood MOBILE: optional SAMPLE catalog, NOT verified real businesses.',
  '-- Source: Project/HolaFood/data.md categories + restaurants + makeDishes (35 menu items).',
  '-- Duplicate subset: Project/HolaFood/FoodiHoLa.md section 11.4; richer data.md wins.',
  '-- Apply all six supabase/migrations first. Run as postgres in Supabase SQL Editor.',
  '-- BACK UP the target database before executing. Review these sample phones/addresses/prices.',
  '-- No auth users/profiles/reviews imported. owner_id/avatars/thumbnails remain NULL for new rows.',
  '-- Mock/random ratings and counts are omitted (defaults 0); verification defaults false.',
  '-- color/is_fast_food do not exist in mobile schema. Relative placeholder media are omitted.',
  '-- Inserts only: existing slugs/menus are preserved; missing sample relationships are added.',
  '-- Rerunnable, transactional; does NOT disable RLS or triggers and does NOT delete/update rows.',
  '', 'BEGIN;', "SET LOCAL lock_timeout = '10s';",
  "SELECT pg_advisory_xact_lock(hashtextextended('holafood-web-sample-catalog', 0));", '',
  '-- Categories: identity IDs are allocated by the target DB, never hard-coded to 1..10.',
  'INSERT INTO public.categories (name, slug, icon, sort_order, is_active) VALUES',
  categories.map(c=>`  (${[c.name,c.slug,c.icon,c.sort,true].map(sql).join(', ')})`).join(',\n'),
  'ON CONFLICT (slug) DO NOTHING;', '',
];
for (const r of restaurants) {
  lines.push(`-- Source ${r.id}: ${r.name}`, 'INSERT INTO public.restaurants',
    '  (id, name, slug, description, address, latitude, longitude, phone, open_time, close_time,',
    '   open_days, meal_periods, price_min, price_max, google_maps_url, is_active, created_at)',
    'VALUES',
    `  (${[uuid(`restaurant:${r.slug}`),r.name,r.slug,r.description,r.address,r.latitude,r.longitude,r.phone,r.start,r.end].map(sql).join(', ')},`,
    `   ${array(r.days,'integer')}, ${array(r.meals,'text')}, ${[r.min,r.max,r.maps,true,r.created].map(sql).join(', ')})`,
    'ON CONFLICT (slug) DO NOTHING;', '',
    'INSERT INTO public.restaurant_categories (restaurant_id, category_id)',
    `SELECT r.id, c.id FROM public.restaurants r CROSS JOIN public.categories c`,
    `WHERE r.slug = ${sql(r.slug)} AND c.slug IN (${r.links.map(sql).join(', ')})`,
    'ON CONFLICT (restaurant_id, category_id) DO NOTHING;', '',
    'INSERT INTO public.dishes (id, restaurant_id, name, description, price, is_signature, is_available, sort_order)',
    'SELECT seed.id, r.id, seed.name, seed.description, seed.price, seed.is_signature, true, seed.sort_order',
    'FROM (VALUES',
    r.dishes.map(d=>`  (${sql(uuid(`dish:${r.slug}:${d.name}`))}::uuid, ${[d.name,d.description,d.price,d.signature,d.order].map(sql).join(', ')})`).join(',\n'),
    ') AS seed(id, name, description, price, is_signature, sort_order)',
    `JOIN public.restaurants r ON r.slug = ${sql(r.slug)}`,
    'WHERE NOT EXISTS (SELECT 1 FROM public.dishes d WHERE d.restaurant_id = r.id AND d.name = seed.name)',
    'ON CONFLICT (id) DO NOTHING;', '',
  );
}
lines.push('COMMIT;', '', '-- Expected for an empty catalog: 10 categories, 10 restaurants, 11 category links, 35 dishes.',
  '-- Counts below cover only the source restaurant slugs, not unrelated existing catalog rows.',
  'SELECT r.slug, r.name, count(d.id) AS menu_items',
  'FROM public.restaurants r LEFT JOIN public.dishes d ON d.restaurant_id = r.id',
  `WHERE r.slug IN (${restaurants.map(r=>sql(r.slug)).join(', ')})`,
  'GROUP BY r.id, r.slug, r.name ORDER BY r.slug;', '');
const output=lines.join('\n');
if (process.argv.includes('--check')) assert.equal(readFileSync(target,'utf8'),output,'Seed differs from reference source; regenerate and review');
else writeFileSync(target,output,'utf8');
console.log(`${process.argv.includes('--check')?'CHECK':'GENERATED'}: ${categories.length} categories, ${restaurants.length} restaurants, ${restaurants.reduce((n,r)=>n+r.links.length,0)} links, 35 dishes`);
