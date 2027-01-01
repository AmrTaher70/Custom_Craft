import { Refusal } from './refusal.js';

/** Runs `make` if this person has some of `kind` left today. */
export async function withAllowance(request, env, kind, make) {
  const day = new Date().toISOString().slice(0, 10);
  const use = {
    day,
    kind,
    person: await personOf(request, day),
    forPerson: Number(env[`${kind}_PER_PERSON`]),
    forAll: Number(env[`${kind}_FOR_ALL`]),
  };
  const allowance = env.ALLOWANCE.get(env.ALLOWANCE.idFromName('all'));
  const usedUpBy = await allowance.take(use);
  if (usedUpBy) {
    throw new Refusal(429, usedUpBy === 'person' ? 'your_limit' : 'our_limit');
  }
  try {
    return await make();
  } catch (error) {
    // A refused prompt counts, or people could try all day.
    if (!(error instanceof Refusal)) await allowance.giveBack(use);
    throw error;
  }
}

/** Tells people apart for one day, without keeping their address. */
async function personOf(request, day) {
  const address = request.headers.get('CF-Connecting-IP') ?? '';
  const hash = await crypto.subtle.digest(
    'SHA-256',
    new TextEncoder().encode(`${day} ${address}`),
  );
  return [...new Uint8Array(hash).slice(0, 12)]
    .map((byte) => byte.toString(16).padStart(2, '0'))
    .join('');
}
