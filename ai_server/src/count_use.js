/** Adds one use if both the person and everybody together have some left. */
export function countUse(sql, { day, kind, person, forPerson, forAll }) {
  sql.exec('DELETE FROM uses WHERE day < ?', day);
  const used = (who) =>
    sql
      .exec(
        'SELECT count FROM uses WHERE day = ? AND kind = ? AND person = ?',
        day,
        kind,
        who,
      )
      .toArray()[0]?.count ?? 0;
  if (used(person) >= forPerson) return 'person';
  if (used('all') >= forAll) return 'all';
  for (const who of [person, 'all']) {
    sql.exec(
      `INSERT INTO uses VALUES (?, ?, ?, 1)
        ON CONFLICT DO UPDATE SET count = count + 1`,
      day,
      kind,
      who,
    );
  }
  return null;
}
