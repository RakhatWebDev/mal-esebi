import type { Json } from "../_shared/request.ts";
import { type Entity, isOp, type Op } from "./contract.ts";

// Decides what the operations change. The rules are in contracts/README.md.
// Nothing here talks to the database, see push.ts.

export type Refusal = "invalid" | "forbidden" | "not_found";

export interface Result {
  op_id: string;
  outcome: "applied" | "duplicate" | "rejected";
  error: Refusal | null;
}

export const rejected = (op: { op_id: string }, error: Refusal): Result => ({
  op_id: op.op_id,
  outcome: "rejected",
  error,
});

/** Who sends the operations and when. */
export interface Sender {
  farmId: string;
  userId: string;
  isOwner: boolean;
  /** The time of the server. */
  now: string;
}

/** A row of a table. `values` has only the columns that matter here. */
export interface Row {
  values: Json;
  changed: Set<string>;
  isNew: boolean;
}

export const savedRow = (values: Json): Row => ({
  values,
  changed: new Set(),
  isNew: false,
});

const newRow = (values: Json): Row => ({
  values,
  changed: new Set(),
  isNew: true,
});

function set(row: Row, column: string, value: unknown): void {
  row.values[column] = value;
  row.changed.add(column);
}

export type Tables = Record<Entity, Map<string, Row>>;

/** An operation that was applied before, as `op_log` has it. */
export type Applied = Pick<
  Op,
  "entity_id" | "patch" | "client_ts" | "device_id"
>;

/** All instants are in UTC. With six digits after the second they can be
 * compared as text. */
function comparable(instant: string): string {
  const [, seconds, fraction] = instant.match(/^(.{19})\.?(\d*)/)!;
  return `${seconds}.${fraction.padEnd(6, "0")}`;
}

const isLater = (a: string, b: string): boolean =>
  comparable(a) > comparable(b);

/** The time of an operation. A phone whose clock is more than five minutes
 * ahead would always win, so it gets the time of the server. */
export function timeOf(op: Op, now: string): string {
  const limit = new Date(Date.parse(now) + 5 * 60 * 1000).toISOString();
  return isLater(op.client_ts, limit) ? now : op.client_ts;
}

/** Objects whose keys are merged one by one. */
const nested = ["settings", "norms", "winters", "frost"];

/** The fields of a patch under the names they have in `field_ts`. */
function fieldsOf(patch: Json): [string, unknown][] {
  return Object.entries(patch).flatMap(([field, value]) =>
    nested.includes(field)
      ? Object.entries(value as Json).map(
        ([key, inner]): [string, unknown] => [`${field}.${key}`, inner],
      )
      : [[field, value] as [string, unknown]]
  );
}

export class Merge {
  /** Tags that may have become unique or stopped being so. */
  readonly tags = new Set<string>();

  /** Operations to add to `op_log`. */
  readonly log: Op[] = [];

  constructor(
    private readonly sender: Sender,
    readonly tables: Tables,
    /** Ids of the operations that were applied before. */
    private readonly done: Set<string>,
    /** Earlier operations on the same rows with the same time as a new one. */
    private readonly sameTime: Applied[],
  ) {}

  add(op: { op_id: string }): Result {
    if (this.done.has(op.op_id)) {
      return { op_id: op.op_id, outcome: "duplicate", error: null };
    }
    if (!isOp(op)) return rejected(op, "invalid");
    const refusal = this.apply(op);
    if (refusal) return rejected(op, refusal);
    this.done.add(op.op_id);
    this.log.push(op);
    return { op_id: op.op_id, outcome: "applied", error: null };
  }

  private apply(op: Op): Refusal | null {
    switch (op.entity) {
      case "farms":
      case "hay_config": {
        const row = this.tables[op.entity].get(op.entity_id);
        if (!row) return "invalid"; // Another farm.
        this.mergeFields(row, op);
        return null;
      }
      case "animals":
        return this.applyToAnimal(op);
      case "weighings":
      case "photos":
        return this.applyToRecord(op);
    }
  }

  private applyToAnimal(op: Op): Refusal | null {
    const { patch } = op;
    if ("deleted_at" in patch && !this.sender.isOwner) return "forbidden";
    let row = this.tables.animals.get(op.entity_id);
    if (!row) {
      if (!patch.tag || !patch.species || !patch.sex) return "not_found";
      row = newRow({
        id: op.entity_id,
        farm_id: this.sender.farmId,
        tag_temp: false,
        old_tags: [],
        birth_approx: false,
        is_example: false,
        tag_conflict: false,
        field_ts: {},
      });
      this.tables.animals.set(op.entity_id, row);
    }
    const oldTag = row.values.tag as string | undefined;
    // The row is written even if every field has lost. It gets a new
    // server_seq, and the phone that has lost receives the winning values.
    this.mergeFields(row, op);
    set(row, "updated_at", this.sender.now);
    set(row, "updated_by", this.sender.userId);
    if ("tag" in patch || "left_date" in patch || "deleted_at" in patch) {
      if (oldTag) this.tags.add(oldTag);
      this.tags.add(row.values.tag as string);
    }
    return null;
  }

  /** Weighings and photos: added, completed or deleted, but never edited. */
  private applyToRecord(op: Op): Refusal | null {
    const { patch } = op;
    const rows = this.tables[op.entity];
    const row = rows.get(op.entity_id);
    if ("deleted_at" in patch) {
      if (!row) return "not_found";
      // The earliest deletion stays, in whatever order they come.
      const before = row.values.deleted_at as string | null | undefined;
      const now = patch.deleted_at as string;
      set(row, "deleted_at", before && !isLater(before, now) ? before : now);
      return null;
    }
    if ("storage_path" in patch) {
      if (!row) return "not_found";
      set(row, "storage_path", row.values.storage_path ?? patch.storage_path);
      return null;
    }
    if (row) return "invalid";
    if (!this.tables.animals.has(patch.animal_id as string)) return "not_found";
    rows.set(
      op.entity_id,
      newRow({
        ...patch,
        id: op.entity_id,
        farm_id: this.sender.farmId,
        ...(op.entity === "weighings" && { created_by: this.sender.userId }),
      }),
    );
    return null;
  }

  private mergeFields(row: Row, op: Op): void {
    const times = { ...row.values.field_ts as Record<string, string> };
    for (const [field, value] of fieldsOf(op.patch)) {
      if (field in times && !this.wins(op, field, times[field])) continue;
      times[field] = op.client_ts;
      const [column, key] = field.split(".");
      set(
        row,
        column,
        key ? { ...row.values[column] as Json, [key]: value } : value,
      );
    }
    set(row, "field_ts", times);
  }

  /** Whether `op` is newer than the value set at `time`. */
  private wins(op: Op, field: string, time: string): boolean {
    if (isLater(op.client_ts, time)) return true;
    if (isLater(time, op.client_ts)) return false;
    // At the same time the larger device wins.
    return [...this.sameTime, ...this.log].every((other) =>
      other.entity_id !== op.entity_id ||
      comparable(other.client_ts) !== comparable(time) ||
      !fieldsOf(other.patch).some(([name]) => name === field) ||
      other.device_id <= op.device_id
    );
  }
}
