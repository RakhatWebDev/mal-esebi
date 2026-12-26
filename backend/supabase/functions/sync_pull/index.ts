import { withSupabase } from "@supabase/server";

import { actAs, transaction } from "../_shared/database.ts";
import { failure, isUuid, readBody } from "../_shared/request.ts";

/** Gives a phone the rows changed after `since`, see contracts/README.md. */
export default {
  fetch: withSupabase({ auth: "user" }, async (request, { jwtClaims }) => {
    const body = await readBody(request);
    if (!body || !isUuid(body.farm_id) || !isSeq(body.since)) {
      return failure(400, "invalid");
    }
    const page = await pull(jwtClaims!, body.farm_id, body.since);
    if (!page) return failure(403, "forbidden");
    return new Response(page, {
      headers: { "Content-Type": "application/json" },
    });
  }),
};

const isSeq = (value: unknown): value is number =>
  Number.isSafeInteger(value) && value as number >= 0;

// A page must fit into one request on a slow network in the steppe.
const maxRows = 200;
const maxDrawings = 100_000;

/** The answer as JSON text. Null when the user is not in the farm. */
const pull = (
  claims: { sub: string },
  farmId: string,
  since: number,
): Promise<string | null> =>
  transaction(async (db) => {
    await actAs(db, claims);
    // One query, so everything in the answer is from the same moment.
    const { rows } = await db.query<{ page: string }>(
      `with next as (
        -- One row more than a page has, to know whether there is another page.
        (select server_seq, coalesce(octet_length(avatar), 0) as size
           from public.animals where farm_id = $1 and server_seq > $2
          order by server_seq limit $3 + 1)
        union all
        (select server_seq, 0 from public.weighings
          where farm_id = $1 and server_seq > $2 order by server_seq limit $3 + 1)
        union all
        (select server_seq, 0 from public.photos
          where farm_id = $1 and server_seq > $2 order by server_seq limit $3 + 1)
        union all
        (select server_seq, 0 from public.hay_config
          where farm_id = $1 and server_seq > $2)
      ), measured as (
        select server_seq,
               row_number() over (order by server_seq) as position,
               sum(size) over (order by server_seq) as total
          from next
      ), page as (
        -- One row is always sent, however large.
        select coalesce(max(server_seq), $2) as last from measured
         where position = 1 or (position <= $3 and total <= $4)
      )
      select jsonb_build_object(
        'server_seq', page.last,
        'has_more', exists (select from next where server_seq > page.last),
        'farm', to_jsonb(farm),
        'members', (
          select jsonb_agg(to_jsonb(m) order by m.created_at, m.user_id)
            from public.farm_members m where m.farm_id = $1),
        'animals', (
          select coalesce(jsonb_agg(to_jsonb(a) - 'server_seq'
                                    order by a.server_seq), '[]')
            from public.animals a
           where a.farm_id = $1
             and a.server_seq > $2 and a.server_seq <= page.last),
        'weighings', (
          select coalesce(jsonb_agg(to_jsonb(w) - 'server_seq'
                                    order by w.server_seq), '[]')
            from public.weighings w
           where w.farm_id = $1
             and w.server_seq > $2 and w.server_seq <= page.last),
        'photos', (
          select coalesce(jsonb_agg(to_jsonb(p) - 'server_seq'
                                    order by p.server_seq), '[]')
            from public.photos p
           where p.farm_id = $1
             and p.server_seq > $2 and p.server_seq <= page.last),
        'hay_config', (
          select to_jsonb(h) - 'server_seq' from public.hay_config h
           where h.farm_id = $1
             and h.server_seq > $2 and h.server_seq <= page.last)
      )::text as page
        from page, public.farms farm
       where farm.id = $1`,
      [farmId, since, maxRows, maxDrawings],
    );
    return rows[0]?.page ?? null;
  });
