const test = require('node:test');
const assert = require('node:assert/strict');

const host = process.env.FIRESTORE_EMULATOR_HOST;
const project = 'demo-floraluxe';

// Only exercise the loopback emulator. No production credentials or project.
test('checkout, assigned delivery and verified purchase rules', {
  skip: !/^(localhost|127\.0\.0\.1):\d+$/.test(host || ''),
}, async (t) => {
  process.env.GCLOUD_PROJECT = project;
  const {placeOrder} = require('../index');
  const {getFirestore} = require('firebase-admin/firestore');
  const db = getFirestore();
  t.after(() => db.terminate());

  const root = 'projects/' + project + '/databases/(default)/documents';
  const endpoint = 'http://' + host + '/v1/' + root;
  function headers(user) {
    const encode = data => Buffer.from(JSON.stringify(data)).toString('base64url');
    const token = encode({alg: 'none'}) + '.' + encode({
      sub: user, user_id: user, email: user+'@example.com', aud: project, iat: Math.floor(Date.now()/1000),
      exp: Math.floor(Date.now()/1000) + 3600, firebase: {sign_in_provider: 'custom'},
    }) + '.';
    return {Authorization: 'Bearer ' + token, 'Content-Type': 'application/json'};
  }

  async function request(user, path, fields) {
    const query = fields ? '?' + Object.keys(fields).map(k => 'updateMask.fieldPaths=' + k).join('&') : '';
    const res = await fetch(endpoint + '/' + path + query, {
      method: fields ? 'PATCH' : 'GET',
      headers: headers(user),
      body: fields ? JSON.stringify({fields: Object.fromEntries(Object.entries(fields)
        .map(([k,v]) => [k, Buffer.isBuffer(v) ? {bytesValue:v.toString('base64')} :
          typeof v === 'boolean' ? {booleanValue:v} : typeof v === 'string' ? {stringValue:v} :
          Number.isInteger(v) ? {integerValue:v} : {doubleValue:v}]))}) : undefined,
    });
    if (![200,403].includes(res.status)) throw Error(await res.text());
    return res.status;
  }

  const photo = require('node:fs').readFileSync(
    require('node:path').join(__dirname, '../../assets/images/mini.jpg'));
  async function deliver(user, path, expected, {image = photo, timestamp = true, proofFor = path} = {}) {
    const fields = {status:{stringValue:'delivered'}, hasDeliveryProof:{booleanValue:true}};
    const order = {
      update: {name: root + '/' + path, fields},
      updateMask: {fieldPaths: Object.keys(fields)},
      updateTransforms: timestamp ? [{fieldPath:'updatedAt',setToServerValue:'REQUEST_TIME'}] : [],
    };
    const writes = [order];
    if (image !== null) {
      writes.unshift({update: {
        name: root + '/' + proofFor + '/proof/delivery',
        fields: {photo:{bytesValue:image.toString('base64')}},
      }});
    }
    const res = await fetch(endpoint + ':commit', {
      method:'POST', headers:headers(user), body:JSON.stringify({writes}),
    });
    assert.equal(res.status, expected, (await res.text()).slice(0, 1250));
  }

  for (const role of ['customer','admin','rider','other']) {
    await db.doc('users/' + role).set({name:role,email:role+'@example.com',role:role === 'other' ? 'rider' : role});
  }
  const applicant = db.collection('users').doc().id;
  const profile = 'users/' + applicant;
  const registration = {name:'Lina',email:applicant+'@example.com',role:'customer',riderRequested:true};
  assert.equal(await request(applicant,profile,{...registration,role:'rider'}),403);
  assert.equal(await request(applicant,profile,{...registration,riderRequested:'approved'}),403);
  assert.equal(await request(applicant,profile,registration),200);
  assert.equal(await request(applicant,profile,{role:'rider'}),403);
  assert.equal(await request('rider',profile),403);
  assert.equal(await request('admin',profile),200);
  assert.equal(await request('admin',profile,{role:'rider',riderRequested:false}),200);
  assert.equal((await db.doc(profile).get()).data().role,'rider');
  assert.equal(await request('rider','users/rider',{photo:Buffer.from('avatar')}),200);
  assert.equal(await request('other','users/rider',{photo:Buffer.from('avatar')}),403);
  assert.equal(await request('customer','users/customer',{phone:'09171234567'}),200);
  assert.equal(await request('customer','users/customer',{role:'rider'}),403);
  assert.equal(await request('rider','users/customer',{role:'rider'}),403);
  assert.equal(await request('customer','users'),403);
  assert.equal(await request('admin','users'),200);
  assert.equal(await request('admin','users/customer',{role:'rider'}),200);
  assert.equal((await db.doc('users/customer').get()).data().phone,'09171234567');
  assert.equal(await request('admin','users/customer',{role:'customer'}),200);
  assert.equal(await request('admin','products/rose',{
    name:'Red rose', price:24.50, stock:3.75, category:'Roses', description:'Red',
  }),200);
  assert.equal(await request('customer','products'),200);
  assert.equal(await request('customer','products/rose'),200);
  assert.equal(await request('customer','products/rose',{stock:99}),403);
  await db.doc('carts/customer').set({items:{rose:2},favorites:['rose']});
  const orderId = db.collection('orders').doc().id;
  const path = 'orders/' + orderId;
  const input = {auth:{uid:'customer'},data:{
    orderId, deliveryAtMillis:Date.now()+86400000, address:'Sample street',
    expectedItems:{rose:{quantity:2,priceCents:2400,description:'Red'}},
  }};
  await assert.rejects(placeOrder.run(input), /changed/);
  assert.equal((await db.doc('products/rose').get()).data().stock,3.75);
  input.data.expectedItems.rose.priceCents = 2450;
  input.data.paymentMethod = 'invalid';
  await assert.rejects(placeOrder.run(input), /Unsupported payment method/);
  input.data.paymentMethod = 'gcash';
  const result = await placeOrder.run(input);
  assert.equal((await db.doc(path).get()).data().paymentMethod,'gcash');
  assert.equal(result.total,129);
  assert.deepEqual(await placeOrder.run(input),result);
  assert.equal((await db.doc('products/rose').get()).data().stock,1.75);
  assert.deepEqual((await db.doc('carts/customer').get()).data().items,{});
  assert.equal(await request('customer',path),200);
  assert.equal(await request('rider',path),403);
  assert.equal(await request('admin',path,{status:'ready'}),403);
  assert.equal(await request('admin',path,{status:'preparing'}),200);
  assert.equal(await request('admin',path,{status:'ready',riderId:'rider',riderName:'rider'}),200);
  assert.equal(await request('other',path),403);
  assert.equal(await request('rider',path),200);
  assert.equal(await request('rider',path,{status:'delivered'}),403);
  const review = {orderId,line:0,productId:'rose',rating:5,comment:'Great'};
  const reviewPath = 'reviews/' + orderId + '_0';
  assert.equal(await request('customer',reviewPath,review),403);
  await deliver('rider', path, 403);
  for (const status of ['accepted','pickedUp']) {
    assert.equal(await request('rider',path,{status}),200);
  }
  const proofPath = path + '/proof/delivery';
  assert.equal(await request('rider', path, {status:'delivered'}), 403);
  assert.equal(await request('rider', proofPath, {photo}), 403);
  for (const user of ['admin','customer','other']) await deliver(user, path, 403);
  await deliver('rider', path, 403, {image:null});
  await deliver('rider', path, 403, {image:Buffer.alloc(0)});
  await deliver('rider', path, 403, {image:Buffer.alloc(1024)});
  await deliver('rider', path, 403, {image:Buffer.concat([photo, Buffer.alloc(307200)])});
  await deliver('rider', path, 403, {timestamp:false});
  await deliver('rider', path, 403, {proofFor:'orders/unrelated'});
  assert.equal((await db.doc(path).get()).data().status, 'pickedUp');
  assert.equal((await db.doc(proofPath).get()).exists, false);
  await deliver('rider', path, 200);
  const delivered = (await db.doc(path).get()).data();
  assert.equal(delivered.hasDeliveryProof, true);
  assert.equal(delivered.status, 'delivered');
  assert.deepEqual((await db.doc(proofPath).get()).data().photo, photo);
  for (const user of ['customer','admin','rider']) {
    assert.equal(await request(user, proofPath), 200);
    assert.equal(await request(user, proofPath, {photo:Buffer.from('replace')}), 403);
  }
  await db.doc('users/stranger').set({role:'customer'});
  assert.equal(await request('stranger', proofPath), 403);
  assert.equal(await request('other', proofPath), 403);
  assert.equal((await fetch(endpoint + '/' + proofPath)).status, 403);
  await deliver('rider', path, 403);
  assert.equal(await request('admin', 'users/rider', {role:'customer'}), 200);
  assert.equal(await request('rider', proofPath), 403);
  assert.equal(await request('admin', 'users/rider', {role:'rider'}), 200);
  assert.equal(await request('customer',reviewPath,review),200);
  assert.equal(await request('customer',reviewPath,{...review,productId:'lily'}),403);

  const legacy = 'orders/legacy-' + orderId;
  await db.doc(legacy).set({customerId:'customer', status:'pickedUp'});
  assert.equal(await request('admin',legacy,{riderId:'rider',riderName:'rider'}),200);
  await deliver('rider', legacy, 200);
});
