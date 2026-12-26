// @ts-types="@types/pg"
import pg from "pg";

const pool = new pg.Pool({
  connectionString: Deno.env.get("SUPABASE_DB_URL"),
  max: 3,
});
// Without a listener a connection that breaks while idle stops the worker.
pool.on("error", (error) => console.error("Idle connection:", error.message));

export type Database = pg.PoolClient;

/** Runs `body` in one transaction. Nothing is saved if it throws. */
export async function transaction<T>(
  body: (db: Database) => Promise<T>,
): Promise<T> {
  const db = await pool.connect();
  let broken = false;
  try {
    await db.query("begin");
    const result = await body(db);
    await db.query("commit");
    return result;
  } catch (error) {
    await db.query("rollback").catch(() => broken = true);
    throw error;
  } finally {
    db.release(broken);
  }
}

/**
 * Until the end of the transaction the database treats the queries as coming
 * from this person, so the access rules of 0002_access.sql hold.
 */
export async function actAs(
  db: Database,
  claims: { sub: string },
): Promise<void> {
  await db.query(
    `select set_config('request.jwt.claims', $1, true),
            set_config('role', 'authenticated', true)`,
    [JSON.stringify(claims)],
  );
}
