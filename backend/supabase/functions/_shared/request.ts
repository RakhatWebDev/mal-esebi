export type Json = Record<string, unknown>;

export const uuid = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/;

export const isUuid = (value: unknown): value is string =>
  typeof value === "string" && uuid.test(value);

export const isObject = (value: unknown): value is Json =>
  typeof value === "object" && value !== null && !Array.isArray(value);

/** The body of a request, or null when it is not a JSON object. */
export async function readBody(request: Request): Promise<Json | null> {
  try {
    const body = await request.json();
    return isObject(body) ? body : null;
  } catch {
    return null;
  }
}

export const failure = (status: number, error: string): Response =>
  Response.json({ error }, { status });
