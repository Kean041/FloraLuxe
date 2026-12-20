const FLOWER_PRICES_CENTS = Object.freeze({
  Rose: 6000,
  Tulip: 4500,
  Lily: 7000,
});

const SIZE_FEES_CENTS = Object.freeze({
  Small: 0,
  Medium: 5000,
  Large: 10000,
});

const WRAPPER_FEES_CENTS = Object.freeze({
  Kraft: 0,
  Cellophane: 3000,
});

const RIBBONS = new Set(['Pink Ribbon', 'White Ribbon', 'No Ribbon']);
const MAX_FLOWERS_PER_TYPE = 20;
const MAX_FLOWERS_PER_BOUQUET = 30;
const MAX_MESSAGE_LENGTH = 160;

function isRecord(value) {
  return value !== null && typeof value === 'object' && !Array.isArray(value);
}

function calculateCustomBouquet(options) {
  if (!isRecord(options) || !isRecord(options.flowers)) {
    throw new TypeError('Custom bouquet options are invalid.');
  }

  const allowedFlowers = Object.keys(FLOWER_PRICES_CENTS);
  if (Object.keys(options.flowers).some((name) => !allowedFlowers.includes(name))) {
    throw new TypeError('Custom bouquet contains an unsupported flower.');
  }

  let flowerCount = 0;
  let priceCents = 0;
  const selectedFlowers = [];
  for (const name of allowedFlowers) {
    const quantity = options.flowers[name] ?? 0;
    if (!Number.isSafeInteger(quantity) || quantity < 0 || quantity > MAX_FLOWERS_PER_TYPE) {
      throw new TypeError('Custom bouquet flower quantities are invalid.');
    }
    flowerCount += quantity;
    priceCents += FLOWER_PRICES_CENTS[name] * quantity;
    if (quantity > 0) selectedFlowers.push(`${name} x ${quantity}`);
  }
  if (flowerCount < 1 || flowerCount > MAX_FLOWERS_PER_BOUQUET) {
    throw new TypeError('Choose between 1 and 30 flowers for a custom bouquet.');
  }

  const sizeFee = SIZE_FEES_CENTS[options.size];
  const wrapperFee = WRAPPER_FEES_CENTS[options.wrapper];
  if (!Object.hasOwn(SIZE_FEES_CENTS, options.size) || !Object.hasOwn(WRAPPER_FEES_CENTS, options.wrapper) || typeof options.size !== 'string' || typeof options.wrapper !== 'string' || !RIBBONS.has(options.ribbon)) {
    throw new TypeError('Custom bouquet options are invalid.');
  }

  if (typeof options.message !== 'string' || options.message.length > MAX_MESSAGE_LENGTH) {
    throw new TypeError('Custom bouquet message must be 160 characters or fewer.');
  }
  const message = options.message.trim();
  priceCents += sizeFee + wrapperFee;

  return {
    description: `${selectedFlowers.join(', ')}, ${options.wrapper} wrapper, ${options.ribbon}, ${options.size} size${message ? `, message: ${message}` : ''}`,
    priceCents,
  };
}

function toPriceCents(value) {
  if (typeof value !== 'number' || !Number.isFinite(value) || value < 0) {
    throw new TypeError('Product price is invalid.');
  }
  const cents = Math.round(value * 100);
  if (!Number.isSafeInteger(cents)) throw new TypeError('Product price is invalid.');
  return cents;
}

function matchesCheckout(lines, expected) {
  return isRecord(expected) && Object.keys(expected).length === lines.length &&
    lines.every(({productId, quantity, priceCents, description}) => {
      const item = expected[productId];
      return isRecord(item) && item.quantity === quantity &&
        item.priceCents === priceCents && item.description === description;
    });
}

module.exports = { matchesCheckout, calculateCustomBouquet, isRecord, toPriceCents };
