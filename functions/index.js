const { initializeApp } = require('firebase-admin/app');
const {
  FieldValue,
  Timestamp,
  getFirestore,
} = require('firebase-admin/firestore');
const { HttpsError, onCall } = require('firebase-functions/v2/https');
const { matchesCheckout, calculateCustomBouquet, isRecord, toPriceCents } = require('./order_logic');

initializeApp();

const db = getFirestore();
const DELIVERY_FEE_CENTS = 8000;
const MAX_CART_ITEMS = 50;
const MAX_PRODUCT_QUANTITY = 99;
const MAX_DELIVERY_DAYS = 365;

function requireArgument(condition, message) {
  if (!condition) throw new HttpsError('invalid-argument', message);
}

function productError(message) {
  throw new HttpsError('failed-precondition', message);
}

exports.placeOrder = onCall({ region: 'us-central1', maxInstances: 10 }, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Sign in before placing an order.');

  const input = request.data;
  requireArgument(isRecord(input), 'Order details are invalid.');
  requireArgument(
    typeof input.orderId === 'string' && /^[A-Za-z0-9_-]{20,64}$/.test(input.orderId),
    'Order request identifier is invalid.',
  );
  requireArgument(
    typeof input.address === 'string' &&
      input.address.trim().length >= 5 &&
      input.address.trim().length <= 300,
    'Enter a delivery address between 5 and 300 characters.',
  );
  requireArgument(
    Number.isSafeInteger(input.deliveryAtMillis),
    'Choose a valid delivery time.',
  );
  const deliveryAt = new Date(input.deliveryAtMillis);
  const latestDelivery = Date.now() + MAX_DELIVERY_DAYS * 24 * 60 * 60 * 1000;
  requireArgument(
    deliveryAt.getTime() > Date.now() && deliveryAt.getTime() <= latestDelivery,
    'Choose a delivery time within the next year.',
  );

  const userRef = db.collection('users').doc(uid);
  const cartRef = db.collection('carts').doc(uid);
  const paymentMethod = input.paymentMethod ?? 'cod';
  requireArgument(['cod', 'gcash'].includes(paymentMethod), 'Unsupported payment method.');
  const orderRef = db.collection('orders').doc(input.orderId);

  return db.runTransaction(async (transaction) => {
    const [existingOrder, userSnapshot, cartSnapshot] = await Promise.all([
      transaction.get(orderRef),
      transaction.get(userRef),
      transaction.get(cartRef),
    ]);
    if (existingOrder.exists) {
      if (existingOrder.data()?.customerId !== uid) {
        throw new HttpsError('already-exists', 'Order request identifier is already in use.');
      }
      return {
        orderId: existingOrder.data().id,
        total: existingOrder.data().total,
      };
    }

    const user = userSnapshot.data();
    if (!userSnapshot.exists || user?.role !== 'customer' || typeof user.name !== 'string') {
      throw new HttpsError('permission-denied', 'Only customer accounts can place orders.');
    }
    if (!cartSnapshot.exists || !isRecord(cartSnapshot.data())) {
      throw new HttpsError('failed-precondition', 'Your cart is empty.');
    }

    const cart = cartSnapshot.data();
    const items = cart.items;
    const customProducts = cart.customProducts ?? {};
    const customizations = cart.customizations ?? {};
    if (!isRecord(items) || !isRecord(customProducts) || !isRecord(customizations)) {
      productError('Your saved cart is invalid. Review the cart and try again.');
    }
    const itemEntries = Object.entries(items);
    if (itemEntries.length < 1 || itemEntries.length > MAX_CART_ITEMS) {
      productError('Your cart is empty or contains too many items.');
    }
    for (const id of [...Object.keys(customProducts), ...Object.keys(customizations)]) {
      if (!Object.prototype.hasOwnProperty.call(items, id)) {
        productError('Your saved cart contains an item that is no longer in the cart.');
      }
    }

    const itemRefs = [];
    for (const [productId, quantity] of itemEntries) {
      if (
        typeof productId !== 'string' ||
        !productId || productId.includes('/') ||
        !Number.isSafeInteger(quantity) ||
        quantity < 1 ||
        quantity > MAX_PRODUCT_QUANTITY
      ) {
        productError('Your saved cart contains an invalid quantity.');
      }
      itemRefs.push({
        productId,
        quantity,
        reference: db.collection('products').doc(productId),
      });
    }

    const itemSnapshots = await Promise.all(
      itemRefs.map(({ reference }) => transaction.get(reference)),
    );
    const productLines = [];
    const customLines = [];
    for (let index = 0; index < itemRefs.length; index += 1) {
      const { productId, quantity, reference } = itemRefs[index];
      const snapshot = itemSnapshots[index];
      const hasCustomProduct = Object.prototype.hasOwnProperty.call(
        customProducts,
        productId,
      );
      const hasCustomization = Object.prototype.hasOwnProperty.call(
        customizations,
        productId,
      );

      if (!snapshot.exists) {
        if (
          !productId.startsWith('custom_') ||
          !hasCustomProduct ||
          !hasCustomization ||
          quantity !== 1
        ) {
          productError(`Product ${productId} is no longer available.`);
        }
        let bouquet;
        try {
          bouquet = calculateCustomBouquet(customizations[productId]);
        } catch (error) {
          if (error instanceof TypeError) productError(error.message);
          throw error;
        }
        customLines.push({
          productId,
          name: 'Custom Bouquet',
          category: 'Custom',
          description: bouquet.description,
          priceCents: bouquet.priceCents,
          stock: 1,
          quantity: 1,
        });
        continue;
      }

      if (hasCustomProduct || hasCustomization) {
        productError('Your saved cart contains invalid custom bouquet details.');
      }
      const product = snapshot.data();
      if (
        !snapshot.exists ||
        !product ||
        typeof product.name !== 'string' ||
        typeof product.category !== 'string' ||
        typeof product.description !== 'string' ||
        !Number.isFinite(product.stock) ||
        Math.round(product.stock * 100) / 100 !== product.stock ||
        product.stock < 0
      ) {
        productError(`Product ${productId} is no longer available.`);
      }
      if (product.stock < quantity) {
        productError(`There is not enough stock for ${product.name}.`);
      }
      let priceCents;
      try {
        priceCents = toPriceCents(product.price);
      } catch (error) {
        if (error instanceof TypeError) productError(`${product.name} has an invalid price.`);
        throw error;
      }
      productLines.push({
        productId,
        name: product.name,
        category: product.category,
        description: product.description,
        priceCents,
        stock: product.stock,
        quantity,
        reference,
      });
    }

    const lines = [...productLines, ...customLines];
    if (!matchesCheckout(lines, input.expectedItems)) {
      productError('Your cart or a product changed. Review your cart before placing the order.');
    }
    const totalCents =
      DELIVERY_FEE_CENTS +
      lines.reduce((total, line) => total + line.priceCents * line.quantity, 0);
    if (!Number.isSafeInteger(totalCents)) {
      productError('The order total is invalid. Review your cart and try again.');
    }
    const orderNumber = `FL-${input.orderId.substring(0, 8).toUpperCase()}`;

    for (const line of productLines) {
      transaction.update(line.reference, {
        stock: (Math.round(line.stock * 100) - 100 * line.quantity) / 100,
        updatedAt: FieldValue.serverTimestamp(),
      });
    }
    transaction.set(orderRef, {
      id: orderNumber,
      paymentMethod,
      customerId: uid,
      customer: user.name,
      address: input.address.trim(),
      lines: lines.map((line) => ({
        productId: line.productId,
        name: line.name,
        category: line.category,
        description: line.description,
        price: line.priceCents / 100,
        stock: line.stock,
        quantity: line.quantity,
      })),
      total: totalCents / 100,
      deliveryAt: Timestamp.fromDate(deliveryAt),
      status: 'placed',
      createdAt: FieldValue.serverTimestamp(),
    });

    const favorites = cart.favorites ?? [];
    if (!Array.isArray(favorites) || favorites.some((favorite) => typeof favorite !== 'string')) {
      productError('Your saved favorites are invalid. Review your cart and try again.');
    }
    transaction.set(cartRef, {
      items: {},
      customProducts: {},
      customizations: {},
      favorites,
      updatedAt: FieldValue.serverTimestamp(),
    });

    return { orderId: orderNumber, total: totalCents / 100 };
  });
});
