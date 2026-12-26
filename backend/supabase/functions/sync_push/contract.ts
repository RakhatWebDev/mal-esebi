import { isObject, isUuid, type Json, uuid } from "../_shared/request.ts";

// The rules of contracts/sync.schema.json for one operation. What only the
// database can tell, such as a stock that does not fit, it refuses itself.

export type Entity =
  | "farms"
  | "animals"
  | "weighings"
  | "photos"
  | "hay_config";

export interface Op {
  op_id: string;
  entity: Entity;
  entity_id: string;
  patch: Json;
  client_ts: string;
  device_id: string;
}

type Check = (value: unknown) => boolean;

const matches = (pattern: RegExp): Check => (value) =>
  typeof value === "string" && pattern.test(value);
const oneOf = (...values: string[]): Check => (value) =>
  values.includes(value as string);
const text = (min = 0, max = Infinity): Check => (value) =>
  typeof value === "string" && value.length >= min && value.length <= max;
const number = (check: (value: number) => boolean): Check => (value) =>
  Number.isFinite(value) && check(value as number);
const integer = (min: number, max = Infinity): Check =>
  number((n) => Number.isInteger(n) && n >= min && n <= max);
const boolean: Check = (value) => typeof value === "boolean";
const nullable = (check: Check): Check => (value) =>
  value === null || check(value);
const listOf = (check: Check): Check => (value) =>
  Array.isArray(value) && value.every(check);

/** At least one field, none that is unknown, all of `required`. */
const object =
  (fields: Record<string, Check>, required: string[] = []): Check => (value) =>
    isObject(value) &&
    Object.keys(value).length > 0 &&
    required.every((field) => Object.hasOwn(value, field)) &&
    Object.entries(value).every(([field, inner]) =>
      Object.hasOwn(fields, field) && fields[field](inner)
    );

/** At least one key, all of them of one kind, and so are their values. */
const mapOf = (key: Check, inner: Check): Check => (value) =>
  isObject(value) &&
  Object.keys(value).length > 0 &&
  Object.entries(value).every(([name, item]) => key(name) && inner(item));

const id = matches(uuid);
/** A day that exists. The database would not notice a wrong one in a key. */
const day: Check = (value) => {
  if (!matches(/^\d{4}-\d{2}-\d{2}$/)(value)) return false;
  const date = new Date(`${value}T00:00:00Z`);
  return !isNaN(date.getTime()) &&
    date.toISOString().startsWith(value as string);
};
const instant = matches(
  /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,6})?(Z|\+00:00)$/,
);
const tag = matches(/^\S(.{0,38}\S)?$/u);
const kg = number((n) => n > 0 && n < 1500);
const positive = number((n) => n > 0);
const share = number((n) => n >= 0 && n <= 1);
const months = integer(0, 600);

const farm = object({
  name: text(1),
  region: text(),
  settings: object({
    calf_until_months: months,
    steer_until_months: months,
    heifer_until_months: months,
  }),
});

const animal = object({
  tag,
  tag_temp: boolean,
  old_tags: listOf(tag),
  species: oneOf("cattle", "sheep"),
  sex: oneOf("f", "m"),
  breed: nullable(text()),
  birth_date: nullable(day),
  birth_approx: boolean,
  mother_tag: nullable(text()),
  sire_tag: nullable(text()),
  sire_no: nullable(text()),
  inzh: nullable(text()),
  registered_date: nullable(day),
  ibspr_no: nullable(text()),
  due_date: nullable(day),
  purchase_date: nullable(day),
  left_date: nullable(day),
  left_reason: nullable(oneOf("sold", "slaughtered", "died", "lost")),
  sale_price: nullable(integer(0, 2147483647)),
  breeding_status: nullable(text()),
  photo_id: nullable(id),
  avatar: nullable(text(0, 28000)),
  notes: nullable(text()),
  is_example: boolean,
  deleted_at: instant,
});

/** An animal leaves the herd on some day for some reason, or has neither. */
const leavesWithReason = (patch: Json): boolean =>
  ("left_date" in patch) === ("left_reason" in patch) &&
  (patch.left_date === null) === (patch.left_reason === null);

const deletion = object({ deleted_at: instant });

const measurements = object({
  body_length_cm: nullable(positive),
  withers_height_cm: nullable(positive),
  hip_height_cm: nullable(positive),
  chest_depth_cm: nullable(positive),
  body_width_cm: nullable(positive),
  heart_girth_cm: nullable(positive),
  side_area_m2: nullable(positive),
  distance_m: positive,
  angle_deg: number(() => true),
  depth_valid_ratio: share,
  frames_used: integer(1),
  quality: share,
}, ["distance_m", "angle_deg", "depth_valid_ratio", "frames_used", "quality"]);

const weighing = object({
  animal_id: id,
  date: day,
  kg,
  kg_low: nullable(kg),
  kg_high: nullable(kg),
  source: oneOf("scale", "photo", "manual_estimate"),
  photo_id: nullable(id),
  measurements: nullable(measurements),
  model_version: nullable(text()),
  created_at: instant,
}, ["animal_id", "date", "kg", "source", "created_at"]);

/** A weight from a photo always comes with its range. */
const hasRange = (patch: Json): boolean =>
  patch.source !== "photo" ||
  (kg(patch.kg_low) && kg(patch.kg_high) && text()(patch.model_version));

const photo = object({
  animal_id: id,
  taken_at: instant,
  kind: oneOf("side", "back", "depth"),
  width: integer(1),
  height: integer(1),
}, ["animal_id", "taken_at", "kind", "width", "height"]);

const uploaded = object({ storage_path: text(1) });

const group = oneOf("cow", "bull", "heifer", "steer", "calf", "sheep");

/** `cow`, or `cow@2026-12-26` for a norm that acts from that day. */
const norm: Check = (value) => {
  const [name, ...from] = (value as string).split("@");
  return group(name) && from.length <= 1 && from.every(day);
};

const hayConfig = object({
  days_on_hay: integer(0, 366),
  winters: mapOf(day, integer(0, 366)),
  stock_t: number((n) => n >= 0),
  stock_date: nullable(day),
  bale_kg: nullable(integer(1, 2000)),
  frost: mapOf(day, integer(0, 100)),
  norms: mapOf(norm, number((n) => n >= 0)),
});

const patches: Record<Entity, (patch: Json) => boolean> = {
  farms: farm,
  animals: (patch) => animal(patch) && leavesWithReason(patch),
  weighings: (patch) => deletion(patch) || (weighing(patch) && hasRange(patch)),
  photos: (patch) => deletion(patch) || uploaded(patch) || photo(patch),
  hay_config: hayConfig,
};

const envelope = object({
  op_id: id,
  entity: (value) => Object.hasOwn(patches, value as string),
  entity_id: id,
  patch: isObject,
  client_ts: instant,
  device_id: id,
}, ["op_id", "entity", "entity_id", "patch", "client_ts", "device_id"]);

export function isOp(value: unknown): value is Op {
  if (!envelope(value)) return false;
  const op = value as Op;
  return patches[op.entity](op.patch);
}

/** The answer names operations by id, so an operation without one is an error
 * of the whole request. */
export const isPushRequest = (
  body: Json | null,
): body is { farm_id: string; ops: { op_id: string }[] } =>
  body !== null && isUuid(body.farm_id) && Array.isArray(body.ops) &&
  body.ops.length >= 1 && body.ops.length <= 200 &&
  body.ops.every((op) => isObject(op) && isUuid(op.op_id));
