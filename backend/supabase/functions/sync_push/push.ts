import { actAs, type Database, transaction } from "../_shared/database.ts";
import type { Json } from "../_shared/request.ts";
import { type Entity, isOp, type Op } from "./contract.ts";
import {
  type Applied,
  Merge,
  type Refusal,
  rejected,
  type Result,
  type Row,
  savedRow,
  type Sender,
  type Tables,
  timeOf,
} from "./merge.ts";

type SentOp = { op_id: string };

/** Applies the operations in their order. The answer has a result for each. */
export async function push(
  claims: { sub: string },
  farmId: string,
  ops: SentOp[],
): Promise<Result[]> {
  try {
    return await transaction((db) => pushTogether(db, claims, farmId, ops));
  } catch (error) {
    const refusal = refusalOf(error);
    if (!refusal) throw error;
    if (ops.length === 1) {
      console.warn(`Operation ${ops[0].op_id}: ${(error as Error).message}`);
      return [rejected(ops[0], refusal)];
    }
    // One operation is to blame, and the others must not suffer.
    const middle = Math.ceil(ops.length / 2);
    return [
      ...await push(claims, farmId, ops.slice(0, middle)),
      ...await push(claims, farmId, ops.slice(middle)),
    ];
  }
}

/** Why the database refused the changes. Null when it was not about them. */
function refusalOf(error: unknown): Refusal | null {
  const code = String((error as { code?: unknown }).code);
  if (code === "42501") return "forbidden";
  if (code === "23503") return "not_found";
  return /^2[23]...$/.test(code) ? "invalid" : null;
}

async function pushTogether(
  db: Database,
  claims: { sub: string },
  farmId: string,
  sent: SentOp[],
): Promise<Result[]> {
  const sender = await lockFarm(db, farmId, claims.sub);
  if (!sender) return sent.map((op) => rejected(op, "forbidden"));
  const ops = sent.map((op) =>
    isOp(op) ? { ...op, client_ts: timeOf(op, sender.now) } : op
  );
  await actAs(db, claims);
  const merge = await load(db, sender, ops.filter(isOp));
  const results = ops.map((op) => merge.add(op));
  await save(db, sender, merge);
  return results;
}

/**
 * Makes other pushes to the farm wait until this one ends. Null when the user
 * is not a member. The lock is closed to phones, so this goes before [actAs].
 */
async function lockFarm(
  db: Database,
  farmId: string,
  userId: string,
): Promise<Sender | null> {
  const { rows } = await db.query(
    `select m.role, to_char(clock_timestamp() at time zone 'utc',
                            'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"') as now
       from public.farm_seq s
       join public.farm_members m using (farm_id)
      where s.farm_id = $1 and m.user_id = $2
        for update of s`,
    [farmId, userId],
  );
  if (rows.length === 0) return null;
  const [{ role, now }] = rows;
  return { farmId, userId, isOwner: role === "owner", now };
}

/** Reads what the operations refer to. */
async function load(db: Database, sender: Sender, ops: Op[]): Promise<Merge> {
  if (ops.some((op) => op.entity === "hay_config")) {
    await db.query(
      `insert into public.hay_config (farm_id) values ($1)
       on conflict do nothing`,
      [sender.farmId],
    );
  }
  const ids = new Set(ops.flatMap((op) => [op.entity_id, op.patch.animal_id]));
  ids.delete(undefined);
  const { rows: [found] } = await db.query<
    { [table in Entity]: Json[] | null } & {
      done: string[] | null;
      same_time: Applied[] | null;
    }
  >(
    `select
      (select jsonb_agg(op_id) from public.op_log
        where farm_id = $1 and op_id = any($2::uuid[])) as done,
      (select jsonb_agg(to_jsonb(o)) from public.op_log o
        where farm_id = $1 and entity_id = any($3::uuid[])
          and client_ts = any($4::timestamptz[])) as same_time,
      (select jsonb_agg(to_jsonb(r)) from (
        select id, settings, field_ts from public.farms
         where id = $1) r) as farms,
      (select jsonb_agg(to_jsonb(r)) from (
        select farm_id, norms, winters, frost, field_ts from public.hay_config
         where farm_id = $1) r) as hay_config,
      (select jsonb_agg(to_jsonb(r)) from (
        select id, tag, field_ts from public.animals
         where farm_id = $1 and id = any($3::uuid[])) r) as animals,
      (select jsonb_agg(to_jsonb(r)) from (
        select id, deleted_at from public.weighings
         where farm_id = $1 and id = any($3::uuid[])) r) as weighings,
      (select jsonb_agg(to_jsonb(r)) from (
        select id, deleted_at, storage_path from public.photos
         where farm_id = $1 and id = any($3::uuid[])) r) as photos`,
    [
      sender.farmId,
      ops.map((op) => op.op_id),
      [...ids],
      ops.map((op) => op.client_ts),
    ],
  );
  const rowsOf = (table: Entity): Map<string, Row> =>
    new Map(
      found[table]?.map((
        values,
      ) => [values[keyOf(table)] as string, savedRow(values)]),
    );
  const tables: Tables = {
    farms: rowsOf("farms"),
    animals: rowsOf("animals"),
    weighings: rowsOf("weighings"),
    photos: rowsOf("photos"),
    hay_config: rowsOf("hay_config"),
  };
  return new Merge(
    sender,
    tables,
    new Set(found.done),
    found.same_time ?? [],
  );
}

const keyOf = (table: Entity): string =>
  table === "hay_config" ? "farm_id" : "id";

async function save(db: Database, sender: Sender, merge: Merge): Promise<void> {
  // Animals go before the rows that refer to them.
  for (
    const table of [
      "farms",
      "hay_config",
      "animals",
      "weighings",
      "photos",
    ] as const
  ) {
    const rows = [...merge.tables[table].values()];
    await insert(
      db,
      table,
      rows.filter((row) => row.isNew).map((row) => row.values),
    );
    await update(
      db,
      table,
      rows.filter((row) => !row.isNew && row.changed.size > 0),
    );
  }
  await insert(
    db,
    "op_log",
    merge.log.map((op) => ({
      ...op,
      farm_id: sender.farmId,
      user_id: sender.userId,
    })),
  );
  await markConflicts(db, sender, [...merge.tags]);
}

// Names of columns come from the fields that contract.ts knows, never from
// what the phone has sent.

const list = (columns: Iterable<string>, prefix = ""): string =>
  [...columns].map((column) => `${prefix}"${column}"`).join(", ");

async function insert(
  db: Database,
  table: Entity | "op_log",
  rows: object[],
): Promise<void> {
  if (rows.length === 0) return;
  const columns = list(new Set(rows.flatMap(Object.keys)));
  await db.query(
    `insert into public.${table} (${columns})
     select ${columns} from jsonb_populate_recordset(null::public.${table}, $1)`,
    [JSON.stringify(rows)],
  );
}

async function update(
  db: Database,
  table: Entity,
  rows: Row[],
): Promise<void> {
  if (rows.length === 0) return;
  const key = keyOf(table);
  const columns = new Set(rows.flatMap((row) => [...row.changed]));
  // A column that a row does not mention keeps its value.
  await db.query(
    `update public.${table} t
        set (${list(columns)}) = (
              select ${list(columns, "r.")}
                from jsonb_populate_record(t, change) r)
       from jsonb_array_elements($1::jsonb) change
      where t.${key} = (change ->> '${key}')::uuid`,
    [
      JSON.stringify(rows.map(({ values, changed }) =>
        Object.fromEntries(
          [key, ...changed].map((column) => [column, values[column]]),
        )
      )),
    ],
  );
}

/** The mark belongs to the server and says nothing about who changed the
 * animal, so it is not written on behalf of the user. */
async function markConflicts(
  db: Database,
  sender: Sender,
  tags: string[],
): Promise<void> {
  if (tags.length === 0) return;
  await db.query("select set_config('role', 'none', true)");
  await db.query(
    `update public.animals a set tag_conflict = c.conflict
       from (
         select id, in_herd and count(*) filter (where in_herd)
                  over (partition by tag) > 1 as conflict
           from (
             select id, tag,
                    deleted_at is null and left_date is null as in_herd
               from public.animals
              where farm_id = $1 and tag = any($2::text[])
           ) same_tag
       ) c
      where a.id = c.id and a.tag_conflict <> c.conflict`,
    [sender.farmId, tags],
  );
}
