// Runs the functions of the prototype and writes their results to
// examples.json, which prototype_test.dart compares with the Dart code.
//
//   node app/test/domain/prototype/generate.mjs
import { readFileSync, writeFileSync } from 'node:fs';
import vm from 'node:vm';

process.env.TZ = 'UTC';
const html = readFileSync(
  new URL('../../../../prototype/web/mal-esebi.html', import.meta.url),
  'utf8',
).split('\n');

const line = (start) => {
  const found = html.findIndex((l) => l.startsWith(start));
  if (found < 0) throw new Error(`Not in the prototype: ${start}`);
  return found;
};
const code = [
  ...html.slice(line('const GROUPS='), line('const $=')),
  ...html.slice(line('const pad='), line('const hash=')),
  ...html.slice(line('const herd='), line('function avatar(')),
].join('\n');

/** The prototype as it works on the day [now]. */
function prototype(now, lang = 'ru') {
  class FixedDate extends Date {
    constructor(...args) {
      super(...(args.length ? args : [`${now}T12:00:00Z`]));
    }
  }
  const context = vm.createContext({ Date: FixedDate });
  const stubs = "var S={animals:{},hay:{}};var localStorage={getItem:()=>null,setItem(){}};";
  vm.runInContext(
    `${stubs}\n${code}\nlang='${lang}';\n` +
      'globalThis.p={S,months,monthsAgo,group,ageStr,needW,tagSort,hayCalc};',
    context,
  );
  return context.p;
}

const ages = [
  // [born, today]
  ['2026-12-25', '2026-12-25'],
  ['2026-12-26', '2026-12-25'],
  ['2026-11-26', '2026-12-25'],
  ['2026-11-25', '2026-12-25'],
  ['2026-01-31', '2026-02-28'],
  ['2026-01-31', '2026-03-01'],
  ['2026-01-31', '2026-03-31'],
  ['2026-08-31', '2026-09-30'],
  ['2025-12-31', '2026-01-01'],
  ['2024-02-29', '2025-02-28'],
  ['2024-02-29', '2025-03-01'],
  ['2024-02-29', '2028-02-28'],
  ['2024-02-29', '2028-02-29'],
  ['2023-02-28', '2024-02-29'],
  ...[11, 12, 13, 23, 24, 25, 29, 30, 31, 36, 60, 65, 132, 144, 252, 264, 300].map((m) => [
    prototype('2026-12-25').monthsAgo(m),
    '2026-12-25',
  ]),
  // The day before the animal moves to the next group.
  ['2025-12-26', '2026-12-25'],
  ['2024-12-26', '2026-12-25'],
  ['2024-06-26', '2026-12-25'],
  [null, '2026-12-25'],
];

const handAges = [
  ['2026-12-25', 0.4],
  ['2026-12-25', 1],
  ['2026-12-25', 12],
  ['2026-12-25', 65],
  ['2026-01-15', 1],
  ['2026-03-31', 1],
  ['2024-03-31', 1],
  ['2024-02-29', 12],
  ['2024-02-29', 48],
  ['2026-10-31', 4],
  ['2026-10-31', 120],
];

const now = '2026-12-25';
const herd = (heads) => {
  const months = { cow: 60, bull: 60, heifer: 20, steer: 20, calf: 5, sheep: 20 };
  const animals = {};
  for (const [g, n] of Object.entries(heads))
    for (let i = 0; i < n; i++)
      animals[g + i] = {
        tag: g + i,
        sp: g === 'sheep' ? 's' : 'c',
        sex: g === 'bull' || g === 'steer' ? 'm' : 'f',
        b: prototype(now).monthsAgo(months[g]),
      };
  return animals;
};

const result = {
  ages: ages.map(([birth, today]) => {
    const ru = prototype(today);
    const kk = prototype(today, 'kk');
    const animal = { sp: 'c', sex: 'f', b: birth };
    return {
      birth,
      today,
      months: birth && ru.months(birth, today),
      ru: ru.ageStr(animal),
      ruApprox: ru.ageStr({ ...animal, ap: true }),
      kk: kk.ageStr(animal),
      kkApprox: kk.ageStr({ ...animal, ap: true }),
      female: ru.group(animal),
      male: ru.group({ ...animal, sex: 'm' }),
      sheep: ru.group({ ...animal, sp: 's' }),
    };
  }),
  handAges: handAges.map(([today, months]) => ({
    today,
    months,
    birth: prototype(today).monthsAgo(Math.round(months)),
  })),
  needsWeighing: [null, '2026-12-25', '2026-11-25', '2026-11-24', '2026-12-26'].map((d) => ({
    today: now,
    last: d,
    needed: prototype(now).needW({ w: d ? { a: { d, kg: 400 } } : {} }),
  })),
  tags: ['1200', '0412', '9', '10', '0400', 'A-10', 'A-9', '77', '0099'].sort((a, b) =>
    prototype(now).tagSort({ tag: a }, { tag: b }),
  ),
  hay: [
    { heads: { cow: 20, bull: 1, heifer: 6, steer: 5, calf: 12, sheep: 30 }, hay: { stock: 60 } },
    { heads: { cow: 10, calf: 4 }, hay: { stock: 40, days: 200 } },
    { heads: { cow: 3, sheep: 7 }, hay: { stock: 5, days: 90, n: { cow: 12, sheep: 2 } } },
    { heads: { cow: 4 }, hay: {} },
    { heads: {}, hay: { stock: 10 } },
  ].map(({ heads, hay }) => {
    const p = prototype(now);
    p.S.animals = herd(heads);
    p.S.hay = hay;
    const { cnt, c, daily, need, lasts, short } = p.hayCalc();
    return { heads: cnt, days: c.days, stock: c.stock, norms: c.n, daily, need, lasts, short };
  }),
};

writeFileSync(
  new URL('examples.json', import.meta.url),
  JSON.stringify(result, null, 2) + '\n',
);
