// The real server with an invented AI: `npm run stand-in`.
import cutout from '../assets/images/hodi.webp';
import picture from '../assets/images/products/hoodie.webp';
import server from './src/index.js';

export { Allowance } from './src/index.js';

const wait = () => new Promise((done) => setTimeout(done, 1500));

const AI = {
  run: async (model, { messages }) => {
    if (model.includes('guard')) {
      return { response: { safe: !messages[0].content.includes('bad') } };
    }
    if (model.includes('gemma')) {
      return { response: { graphic: 'red heart', style: 'minimalist' } };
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
