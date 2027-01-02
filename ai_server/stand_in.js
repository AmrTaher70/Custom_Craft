// The real server with an invented AI: `npm run stand-in`.
import cutout from '../assets/images/hodi.webp';
import picture from '../assets/images/products/hoodie.webp';
import server from './src/index.js';

export { Allowance } from './src/index.js';

const wait = () => new Promise((done) => setTimeout(done, 1500));

const AI = {
  run: async (model, { messages, questions }) => {
    if (model.includes('embedding')) {
      return { data: messages.map((_, i) => ({ embedding: [1, i, 0] })) };
    }
    if (model.includes('clef')) {
      const score = (name) => (Number(name.split('.')[1]) % 3 ? 2.1 : 0.4);
      return {
        answers: Object.fromEntries(
          Object.keys(questions).map((name) => [name, { score: score(name) }]),
        ),
      };
    }
    if (model.includes('guard')) {
      return { response: { safe: !messages[0].content.includes('bad') } };
    }
    if (model.includes('gemma')) {
      return {
        response: {
          graphic: 'red heart',
          subject: 'heart',
          style: 'minimalist',
          colors: 'red',
          searches: ['red heart', 'minimalist heart'],
        },
      };
    }
    if (model.includes('mistral')) {
      return { response: `[${messages.at(-1).content}]` };
    }
    await wait();
    const bytes = new Uint8Array(picture);
    return { image: btoa(bytes.reduce((s, b) => s + String.fromCharCode(b), '')) };
  },
};

const IMAGES = {
  input: () => ({
    transform: () => ({
      output: async () => {
        await wait();
        return { response: () => new Response(cutout) };
      },
    }),
  }),
};

export default {
  fetch: (request, env) => server.fetch(request, { ...env, AI, IMAGES }),
};
