import { DurableObject } from 'cloudflare:workers';

import { answer } from './answer.js';
import { appFile } from './app_file.js';
import { countUse } from './count_use.js';

/** Counts what was used today. There is one of these for everybody. */
export class Allowance extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    ctx.storage.sql.exec(
      `CREATE TABLE IF NOT EXISTS uses (
        day TEXT, kind TEXT, person TEXT, count INTEGER,
        PRIMARY KEY (day, kind, person)
      )`,
    );
  }

  /** Null if there was enough left, or else who has used it up. */
  take(use) {
    return countUse(this.ctx.storage.sql, use);
  }

  /** For something that failed. */
  giveBack({ day, kind, person }) {
    this.ctx.storage.sql.exec(
      `UPDATE uses SET count = count - 1
        WHERE day = ? AND kind = ? AND person IN (?, 'all') AND count > 0`,
      day,
      kind,
      person,
    );
  }
}

export default {
  fetch: (request, env, ctx) =>
    new URL(request.url).pathname.startsWith('/app/')
      ? appFile(request, ctx)
      : answer(request, env),
};
