const assert = require('node:assert/strict');
const test = require('node:test');
const { matchesCheckout, calculateCustomBouquet, toPriceCents } = require('../order_logic');

test('calculates custom bouquet totals from server-owned prices', () => {
  const bouquet = calculateCustomBouquet({
    flowers: { Rose: 2, Tulip: 1, Lily: 0 },
    wrapper: 'Cellophane',
    ribbon: 'Pink Ribbon',
    size: 'Medium',
    message: '  Happy birthday  ',
  });

  assert.equal(bouquet.priceCents, 24500);
  assert.equal(
    bouquet.description,
    'Rose x 2, Tulip x 1, Cellophane wrapper, Pink Ribbon, Medium size, message: Happy birthday',
  );
});

test('rejects empty, excessive, negative, and unknown flower quantities', () => {
  const base = {
    wrapper: 'Kraft',
    ribbon: 'Pink Ribbon',
    size: 'Small',
    message: '',
  };
  assert.throws(() => calculateCustomBouquet({ ...base, flowers: {} }), /between 1 and 30/);
  assert.throws(
    () => calculateCustomBouquet({ ...base, flowers: { Rose: -1 } }),
    /quantities are invalid/,
  );
  assert.throws(
    () => calculateCustomBouquet({ ...base, flowers: { Rose: 31 } }),
    /quantities are invalid|between 1 and 30/,
  );
  assert.throws(
    () => calculateCustomBouquet({ ...base, flowers: { Orchid: 1 } }),
    /unsupported flower/,
  );
});

test('rejects unsupported options and oversized messages', () => {
  const options = {
    flowers: { Lily: 1 },
    wrapper: 'Gift Box',
    ribbon: 'Pink Ribbon',
    size: 'Small',
    message: '',
  };
  assert.throws(() => calculateCustomBouquet(options), /options are invalid/);
  assert.throws(
    () =>
      calculateCustomBouquet({
        ...options,
        wrapper: 'Kraft',
        message: 'x'.repeat(161),
      }),
    /160 characters or fewer/,
  );
});

test('converts valid catalog prices to integer cents', () => {
  assert.equal(toPriceCents(19.99), 1999);
  assert.throws(() => toPriceCents(-1), /invalid/);
  assert.throws(() => toPriceCents(Number.NaN), /invalid/);
});

test('checkout must match the reviewed products, quantities, prices and custom details', () => {
  const item = {quantity: 2, priceCents: 2450, description: 'Roses'};
  const lines = [{productId: 'abc', ...item}];
  assert.ok(matchesCheckout(lines, {abc: item}));
  for (const change of [{quantity: 1}, {priceCents: 2500}, {description: 'Lilies'}]) {
    assert.equal(matchesCheckout(lines, {abc: {...item, ...change}}), false);
  }
  assert.equal(matchesCheckout(lines, {abc: item, extra: item}), false);
  assert.equal(matchesCheckout(lines, {}), false);
  assert.equal(matchesCheckout(lines, undefined), false);
});
