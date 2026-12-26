import { withSupabase } from "@supabase/server";

import { failure, readBody } from "../_shared/request.ts";
import { isPushRequest } from "./contract.ts";
import { push } from "./push.ts";

/** Saves the changes of a phone, see contracts/README.md. */
export default {
  fetch: withSupabase({ auth: "user" }, async (request, { jwtClaims }) => {
    const body = await readBody(request);
    if (!isPushRequest(body)) return failure(400, "invalid");
    const results = await push(jwtClaims!, body.farm_id, body.ops);
    return Response.json({ results });
  }),
};
