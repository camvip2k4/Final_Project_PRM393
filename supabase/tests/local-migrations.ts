// Ephemeral PostgreSQL WASM validation. Run with:
// deno run --allow-read --allow-write --allow-env --allow-net --allow-sys supabase/tests/local-migrations.ts
// Dependencies are cached by Deno; no live database connection or persistent database.
import { PGlite } from "npm:@electric-sql/pglite@0.3.14";

const database = new PGlite();
try {
  await database.exec(`
    create role anon; create role authenticated; create role service_role bypassrls;
    create schema auth; create schema storage;
    create table auth.users(id uuid primary key,email text,raw_user_meta_data jsonb);
    create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
    grant usage on schema auth,storage,public to anon,authenticated,service_role;
    grant execute on function auth.uid() to anon,authenticated,service_role;
    create table storage.buckets(id text primary key,name text,public boolean,file_size_limit bigint,allowed_mime_types text[]);
    create table storage.objects(id uuid primary key default gen_random_uuid(),bucket_id text references storage.buckets(id),name text not null);
    alter table storage.objects enable row level security;
    grant select,insert,update,delete on storage.objects to anon,authenticated,service_role;
  `);
  const directory = new URL("../migrations/", import.meta.url);
  const files: string[] = [];
  for await (const entry of Deno.readDir(directory)) if (entry.name.endsWith(".sql")) files.push(entry.name);
  for (const name of files.sort()) {
    await database.exec(await Deno.readTextFile(new URL(name, directory)));
    console.log(`PASS migration ${name}`);
  }
  await database.exec(await Deno.readTextFile(new URL("policies.sql", import.meta.url)));
  console.log("PASS PostgreSQL policy and RPC transaction checks");
  const seed = await Deno.readTextFile(new URL('../seed.sql', import.meta.url));
  // Existing rows deliberately use IDs unlike the mock source; joins must resolve by slug.
  await database.exec(`
    alter sequence public.categories_id_seq restart with 1001;
    insert into public.categories(name,slug,icon,sort_order) values('Existing rice category','com-binh-dan','',1);
    insert into public.restaurants(id,name,slug,address,latitude,longitude)
      values('00000000-0000-4000-8000-000000000099','Existing rice restaurant','com-ba-lan','Existing address',21,105);
  `);
  await database.exec(seed);
  await database.exec(seed);
  const assertCatalog = async () => {
    const result = await database.query<{ categories: number; restaurants: number; links: number; dishes: number; unowned: number; unrated: number }>(`
      select (select count(*)::int from public.categories) as categories,
        (select count(*)::int from public.restaurants) as restaurants,
        (select count(*)::int from public.restaurant_categories) as links,
        (select count(*)::int from public.dishes) as dishes,
        (select count(*)::int from public.restaurants where owner_id is null and avatar_url is null and not is_verified) as unowned,
        (select count(*)::int from public.restaurants where avg_rating=0 and total_reviews=0) as unrated`);
    const row = result.rows[0];
    if (row.categories!==10 || row.restaurants!==10 || row.links!==11 || row.dishes!==35 || row.unowned!==10 || row.unrated!==10) {
      throw new Error(`Seed counts/defaults mismatch: ${JSON.stringify(row)}`);
    }
    const duplicates = await database.query(`select restaurant_id,name from public.dishes group by restaurant_id,name having count(*)>1`);
    if (duplicates.rows.length) throw new Error('Seed created duplicate dishes');
  };
  await assertCatalog();
  // A pre-existing catalog may use different IDs and edited names/prices. Never overwrite it.
  const existing = await database.query<{id: string}>("select id from public.restaurants where slug='com-ba-lan'");
  if (existing.rows[0].id !== '00000000-0000-4000-8000-000000000099') throw new Error('Seed replaced existing restaurant ID');
  const linked = await database.query<{id: number}>(`select c.id from public.restaurant_categories rc join public.categories c on c.id=rc.category_id join public.restaurants r on r.id=rc.restaurant_id where r.slug='com-ba-lan' and c.slug='com-binh-dan'`);
  if (Number(linked.rows[0]?.id) !== 1001) throw new Error('Seed assumed source category IDs');
  await database.exec("update public.restaurants set name='Existing catalog name' where slug='com-ba-lan'; update public.dishes set price=12345 where name='Cơm rang dưa bò';");
  await database.exec(seed);
  const preserved = await database.query<{id: string; name: string; price: string}>(`select r.id,r.name,d.price::text as price from public.restaurants r join public.dishes d on d.restaurant_id=r.id where r.slug='com-ba-lan' and d.name='Cơm rang dưa bò'`);
  if (preserved.rows[0].id!==existing.rows[0].id || preserved.rows[0].name!=='Existing catalog name' || preserved.rows[0].price!=='12345.00') throw new Error('Seed overwrote existing catalog');
  await assertCatalog();
  console.log('PASS catalog seed: 10 categories, 10 restaurants, 11 links, 35 dishes; rerun and existing edits preserved');
} finally { await database.close(); }
