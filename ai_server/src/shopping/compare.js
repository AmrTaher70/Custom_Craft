import { Refusal } from '../refusal.js';
import { pictureUrl, readLook } from './look.js';

/** Puts pictures and words in one space. Costs next to nothing. */
const LIKENESS_MODEL = '@cf/google/embeddinggemma-2';
/** Answers questions about pictures with a probability for every answer. */
const JUDGE_MODEL = '@cf/cloudflare/clef-2';

/** The free plan of Workers allows 50 requests to other servers. */
export const MOST_COMPARED = 42;
/** So many of the nearest ones are looked at closely. */
const MOST_JUDGED = 24;
/** The judge takes 64 questions, and there are 4 for each product. */
const AT_ONCE = 12;
/** The likeness model takes 32 pictures. */
const PICTURES_AT_ONCE = 22;

/**
 * Every mark goes from 0 to 3. The limits come from real designs and
 * real products that were judged by eye: see tool/similar_cases.
 */
const STRONG = { colors: 1.3, subject: 1.5, overall: 1.2, fit: 6 };
const LOOSE = { colors: 0.9, subject: 1, overall: 0.9, fit: 4.2 };
/** So alike are two copies of one photo. Different prints came up to 0.992. */
const SAME_PICTURE = 0.995;
/** From here on a part is alike enough to be given as a reason. */
const ALIKE = 1.75;
/** Enough when nothing is clearer. Below it, no reason is given at all. */
const FAIRLY_ALIKE = 1.5;

const rate = (instructions, ...criteria) => ({
  type: 'score',
  instructions,
  criteria,
});
const QUESTIONS = {
  colors: (name, { colors }) =>
    rate(
      `${name}: colors of its print${colors && `, against ${colors}`}`,
      'No print, or other colors',
      'Few in common',
      'Similar',
      'Same as the design',
    ),
  subject: (name) =>
    rate(
      `${name}: what its print shows`,
      'No print, or unrelated',
      'Loosely related',
      'Same kind',
      'Same, drawn alike',
    ),
  style: (name) =>
    rate(
      `${name}: artistic style of its print`,
      'No print, or other style',
      'Somewhat related',
      'Similar',
      'Same',
    ),
  overall: (name) =>
    rate(
      `${name}: would a shopper who loves the design say it looks like it?`,
      'No',
      'Only one thing in common',
      'Clearly similar',
      'Almost the same',
    ),
};

/**
 * Looks at the photos of products and says which of them resemble a design.
 *
 * `sent` is {look, whole, artwork, product, cloth, products}: the look from
 * look.js, the two pictures of the design as base64, and the products as
 * [{id, picture}]. Gives {matches, compared}: the matches, best first, as
 * {id, fit, isStrong, colors, reasons}, and how many photos were really looked at.
 * The app measures the colors of the photos itself, because the judge is too
 * kind there. `colors` is its mark for them.
 * Whatever is not in `matches` does not resemble the design.
 */
export async function compareProducts(sent, env, withAllowance, thumbOf) {
  const design = readDesign(sent);
  return withAllowance(async () => {
    const loaded = await Promise.all(
      design.products.map(async ({ id, picture }) => {
        const photo = await loadPhoto(thumbOf(picture));
        return photo && { id, photo };
      }),
    );
    const photos = loaded.filter(Boolean);
    if (design.products.length && !photos.length) {
      throw new Error('No photo of a product could be loaded');
    }
    if (!photos.length) return { matches: [], compared: 0 };
    const nearest = await sortByLikeness(design, photos, env);
    const judged = await judge(design, nearest.slice(0, MOST_JUDGED), env);
    return {
      matches: judged
        .filter(({ marks }) => passes(marks, LOOSE))
        .map(({ id, marks }) => ({
          id,
          fit: Math.round(fitOf(marks) * 100) / 100,
          isStrong: passes(marks, STRONG),
          colors: Math.round(marks.colors * 100) / 100,
          reasons: reasonsFor(marks, design),
        }))
        .sort((a, b) => b.fit - a.fit),
      compared: photos.length,
    };
  });
}

const fitOf = ({ colors, subject, style, overall }) =>
  colors + subject + style + overall;

const passes = (marks, limit) =>
  marks.colors >= limit.colors &&
  marks.subject >= limit.subject &&
  marks.overall >= limit.overall &&
  fitOf(marks) >= limit.fit;

/**
 * The nearest first, by the print alone and by the whole product. Shops offer
 * the same picture several times. Only the first of those stays.
 */
async function sortByLikeness(design, photos, env) {
  const own = [design.artwork ?? design.whole, design.whole];
  const pictures = [...own.map(pictureUrl), ...photos.map(({ photo }) => photo)];
  const answers = await Promise.all(
    inGroups(pictures, PICTURES_AT_ONCE).map((group) =>
      env.AI.run(LIKENESS_MODEL, {
        messages: group.map((url) => [
          { role: 'user', content: [{ type: 'image_url', image_url: { url } }] },
        ]),
        dimensions: 256,
      }),
    ),
  );
  const [print, whole, ...others] = answers.flatMap(({ data }) =>
    data.map(({ embedding }) => embedding),
  );
  const sorted = photos
    .map((photo, i) => ({
      ...photo,
      place: others[i],
      likeness: cosine(print, others[i]) + cosine(whole, others[i]) / 2,
    }))
    .sort((a, b) => b.likeness - a.likeness);
  const different = [];
  for (const photo of sorted) {
    const isSame = ({ place }) => cosine(place, photo.place) > SAME_PICTURE;
    if (!different.some(isSame)) different.push(photo);
  }
  return different;
}

const inGroups = (list, size) =>
  Array.from({ length: Math.ceil(list.length / size) }, (_, i) =>
    list.slice(i * size, (i + 1) * size),
  );

function cosine(a, b) {
  let [both, one, other] = [0, 0, 0];
  for (let i = 0; i < a.length; i++) {
    both += a[i] * b[i];
    one += a[i] * a[i];
    other += b[i] * b[i];
  }
  return both / Math.sqrt(one * other);
}

async function judge(design, photos, env) {
  const { look, cloth, product } = design;
  const own = [design.artwork, design.whole].filter(Boolean).map(pictureUrl);
  const print = [look.style, look.subject, look.pattern, look.colors]
    .filter(Boolean)
    .join(', ');
  const state = [
    design.artwork
      ? `Picture 1 is the print of a customer's design, alone: ${print}.`
      : `Picture 1 is a customer's ${cloth} ${product}. Its print: ${print}.`,
    look.letters && `Its words: "${look.letters}".`,
    design.artwork && `Picture 2 is the whole design, a ${cloth} ${product}.`,
    'The other pictures are photos of shop products. Compare each with the',
    'design. Judge prints apart from the cloth.',
  ];
  const answers = await Promise.all(
    inGroups(photos, AT_ONCE).map(async (group) => {
      const questions = {};
      group.forEach((_, i) => {
        for (const [part, ask] of Object.entries(QUESTIONS)) {
          questions[`${part}.${i}`] = ask(
            `Picture ${own.length + i + 1}`,
            look,
          );
        }
      });
      const result = await env.AI.run(JUDGE_MODEL, {
        model: 'clef-2',
        images: [...own, ...group.map(({ photo }) => photo)],
        state: state.filter(Boolean).join(' '),
        questions,
      });
      return group.map(({ id }, i) => ({
        id,
        marks: Object.fromEntries(
          Object.keys(QUESTIONS).map((part) => [
            part,
            result.answers[`${part}.${i}`].score,
          ]),
        ),
      }));
    }),
  );
  return answers.flat();
}

/** The clearest first, and only what the photo bears out. */
function reasonsFor(marks, { look }) {
  const isText = Boolean(look.letters) && /quote|text|word|letter|slogan/i.test(look.subject);
  const isRepeating =
    /stripe|check|plaid|dot|repeat|geometric|grid|pattern|tile|floral|camo|wave/i.test(
      look.pattern,
    );
  const parts = [
    isText
      ? ['style', look.lettering ? `Similar ${look.lettering} lettering` : 'Similar lettering']
      : look.style && ['style', `Related ${look.style} style`],
    isRepeating
      ? ['subject', `Similar ${look.pattern} pattern`]
      : look.subject && !isText && ['subject', `Similar motif: ${look.subject}`],
  ].filter(Boolean);
  const alike = parts
    .filter(([part]) => marks[part] >= ALIKE)
    .sort(([a], [b]) => marks[b] - marks[a]);
  if (!alike.length) {
    alike.push(...parts.filter(([part]) => marks[part] >= FAIRLY_ALIKE).slice(0, 1));
  }
  return alike.map(([, text]) => text);
}

/** As a data URL, or null for anything that is not a usable photo. */
async function loadPhoto(address) {
  if (!address) return null;
  try {
    const response = await fetch(address, { signal: AbortSignal.timeout(8000) });
    if (!response.ok) return null;
    const bytes = new Uint8Array(await response.arrayBuffer());
    if (bytes.length > 400 * 1024) return null;
    const base64 = toBase64(bytes);
    const isPhoto = /^(\/9j\/|iVBOR|UklGR)/.test(base64);
    return isPhoto ? pictureUrl(base64) : null;
  } catch {
    return null;
  }
}

function toBase64(bytes) {
  if (bytes.toBase64) return bytes.toBase64();
  let binary = '';
  for (let i = 0; i < bytes.length; i += 8192) {
    binary += String.fromCharCode(...bytes.subarray(i, i + 8192));
  }
  return btoa(binary);
}

function readDesign(sent) {
  const look = readLook(sent?.look);
  const isPicture = (value) =>
    typeof value === 'string' && /^(\/9j\/|iVBOR)[A-Za-z0-9+/]+=*$/.test(value);
  const isShort = (value) => typeof value === 'string' && value.length <= 40;
  const { whole, artwork, product, cloth, products } = sent ?? {};
  if (
    !look ||
    !isPicture(whole) ||
    (artwork != null && !isPicture(artwork)) ||
    !isShort(product) ||
    !isShort(cloth) ||
    !Array.isArray(products) ||
    !products.every(
      (one) => isText(one?.id, 200) && isText(one.picture, 1000),
    )
  ) {
    throw new Refusal(400, 'no_search');
  }
  return {
    look,
    whole,
    artwork: artwork ?? undefined,
    product,
    cloth: cloth.toLowerCase(),
    products: products.slice(0, MOST_COMPARED),
  };
}

const isText = (value, longest) =>
  typeof value === 'string' && value.length <= longest;
