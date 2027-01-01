// Makes assets/places/places.json: every country with its currency and its
// larger cities. Run it in a folder with the three packages:
//
//   npm install cities.json all-the-cities countries-list
//   node <project>/tool/places/places.mjs <project>/assets/places/places.json
//
// The cities are from GeoNames (CC BY 4.0), the countries from countries-list
// (MIT). The app names GeoNames where a city is chosen.
import { writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { join } from 'node:path';

const load = createRequire(join(process.cwd(), 'places.js'));
const { countries } = load('countries-list');
const names = load('cities.json');
const withPeople = load('all-the-cities');

// Where more cities are worth their size.
const NEAR = ['EG', 'SA', 'AE', 'KW', 'QA', 'BH', 'OM', 'JO', 'LB', 'SD', 'LY', 'PS', 'IQ', 'MA', 'TN', 'DZ'];

// How people write them, where GeoNames only has the scientific spelling.
const USUAL = {
  EG: {
    Tanda: 'Tanta',
    'Al Minya': 'Minya',
    'Mersa Matruh': 'Marsa Matrouh',
    "Madinat Sittah Uktubar": '6th of October City',
    'Ash Shaykh Zayid': 'Sheikh Zayed City',
    'Al `Ubur': 'Obour City',
    'Madinat an Nasr': 'Nasr City',
    'Al `Ashir min Ramadan': '10th of Ramadan City',
    'Ash-Shaykh Zayid': 'Sheikh Zayed City',
    "Al-'Ubur": 'Obour City',
    'Al Mansurah': 'Mansoura',
    'Al Mahallah al Kubra': 'El Mahalla El Kubra',
    'Shubra al Khaymah': 'Shubra El Kheima',
    'Kafr ash Shaykh': 'Kafr El Sheikh',
    'Kafr ad Dawwar': 'Kafr El Dawwar',
    'Kafr az Zayyat': 'Kafr El Zayat',
    'Shibin al Kawm': 'Shibin El Kom',
    'Bani Suwayf': 'Beni Suef',
    'Al Fayyum': 'Fayoum',
    'Madinat as Sadat': 'Sadat City',
    'Burj al `Arab al Jadidah': 'New Borg El Arab',
    'Burj al `Arab': 'Borg El Arab',
    'Dumyat al Jadidah': 'New Damietta',
    'Al `Alamayn': 'El Alamein',
    'Al `Ayn as Sukhnah': '',
    'Al Qahirah al Jadidah': '',
    Hulwan: 'Helwan',
    Halwan: 'Helwan',
    Qina: 'Qena',
    Assiut: 'Asyut',
    Banha: 'Benha',
    Arish: 'El Arish',
    'Al-Minya al-Jadidah': 'New Minya',
    'Bani Suwayf al Jadidah': 'New Beni Suef',
  },
};

const plain = (name) =>
  name
    .normalize('NFD')
    .replace(/\p{M}/gu, '')
    .replace(/[‘ʻ]/g, '`')
    .replace(/[’ʼ]/g, "'")
    .normalize('NFC')
    .trim();
const near = (a, b) => Math.abs(a[0] - b[0]) < 0.03 && Math.abs(a[1] - b[1]) < 0.03;

const byCountry = (list) => Object.groupBy(list, (city) => city.country);
const named = byCountry(names);
const counted = byCountry(withPeople);

const places = {};
const sorted = Object.entries(countries).sort(([, a], [, b]) => a.name.localeCompare(b.name));
for (const [code, { name, currency }] of sorted) {
  const all = (counted[code] ?? [])
    .map((c) => ({
      name: plain(c.name),
      at: [c.loc.coordinates[1], c.loc.coordinates[0]],
      people: c.population,
    }))
    .sort((a, b) => b.people - a.people);
  const least = NEAR.includes(code) ? 15000 : 50000;
  const cities = all.filter((c, i) => c.people >= least || i < 12);
  // Egypt also gets its small and its new cities, which have no numbers.
  for (const c of code === 'EG' ? named[code] : []) {
    const city = { name: plain(c.name), at: [Number(c.lat), Number(c.lng)] };
    if (!cities.some((other) => near(other.at, city.at))) cities.push(city);
  }
  const seen = new Set();
  places[code] = {
    name,
    currency: currency[0] ?? 'USD',
    cities: cities.flatMap((c) => {
      const usual = USUAL[code]?.[c.name] ?? c.name;
      if (!usual || seen.has(usual)) return [];
      seen.add(usual);
      return [`${usual}|${c.at[0].toFixed(3)}|${c.at[1].toFixed(3)}`];
    }),
  };
}
writeFileSync(process.argv[2], JSON.stringify(places));
