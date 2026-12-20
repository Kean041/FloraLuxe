const test = require('node:test');
const assert = require('node:assert/strict');
const host = process.env.FIRESTORE_EMULATOR_HOST;

test('customer checkout commits valid orders and denies forged or partial sales', {
  skip: !/^(localhost|127\.0\.0\.1):\d+$/.test(host || ''),
}, async (t) => {
  const projectId = 'demo-floraluxe';
  const {initializeApp} = require('firebase-admin/app');
  const {getFirestore} = require('firebase-admin/firestore');
  const db = getFirestore(initializeApp({projectId}));
  t.after(() => db.terminate());
  const root = 'projects/' + projectId + '/databases/(default)/documents';
  const uid = 'buyer';
  const encode = v => Buffer.from(JSON.stringify(v)).toString('base64url');
  const now = Math.floor(Date.now()/1000);
  const token = encode({alg:'none'}) + '.' + encode({sub:uid,user_id:uid,aud:projectId,
    iat:now,exp:now+3600,firebase:{sign_in_provider:'custom'}}) + '.';
  function value(v) {
    if (typeof v === 'string') return {stringValue:v};
    if (typeof v === 'number') return Number.isInteger(v) ? {integerValue:String(v)} : {doubleValue:v};
    if (v instanceof Date) return {timestampValue:v.toISOString()};
    if (Array.isArray(v)) return {arrayValue:{values:v.map(value)}};
    return {mapValue:{fields:Object.fromEntries(Object.entries(v).map(([k,x])=>[k,value(x)]))}};
  }
  function write(path,data,time='updatedAt') {
    return {update:{name:root+'/'+path,fields:value(data).mapValue.fields},
      updateMask:{fieldPaths:Object.keys(data)}, updateTransforms:[{fieldPath:time,setToServerValue:'REQUEST_TIME'}]};
  }
  async function commit(writes,expected,label) {
    const res = await fetch('http://'+host+'/v1/'+root+':commit', {
      method:'POST', headers:{Authorization:'Bearer '+token,'Content-Type':'application/json'},
      body:JSON.stringify({writes}),
    });
    assert.equal(res.status,expected,label+' '+(await res.text()).slice(0,1500));
  }
  await db.doc('users/buyer').set({role:'customer',email:'buyer@example.com',name:'Buyer'});
  for(const [normal,custom] of [[1,0],[1,1],[4,0],[0,4],[2,2],[1,3],[3,1]]) {
    const id = db.collection('orders').doc().id;
    const lines=[], items={}, customizations={}, stock=[];
    for(let i=0;i<normal;i++) {
      const productId = 'test-'+i;
      const product = {price:45.55,name:'Tulip',category:'Tulips',description:'Pink'};
      await db.doc('products/'+productId).set({...product,stock:3.75});
      lines.push({...product,productId,quantity:2,stock:3.75});
      items[productId]=2;
      stock.push(write('products/'+productId,{stock:1.75,saleLine:i}));
    }
    for(let i=0;i<custom;i++){
      const productId='custom_'+i;
      const options={flowers:{Rose:1,Lily:0,Tulip:1},size:'Medium',wrapper:'Cellophane',ribbon:'Pink Ribbon',message:'Hi'};
      lines.push({productId,quantity:1,price:185,options,stock:1,name:'Custom Bouquet',category:'Custom',description:'Rose x 1, Tulip x 1, Cellophane wrapper, Pink Ribbon, Medium size, message: Hi'});
      items[productId]=1;
      customizations[productId]=options;
    }
    await db.doc('carts/buyer').set({items,customizations,favorites:['favorite']});
    const order={id:'FL-'+id.slice(0,8).toUpperCase(),customerId:uid,customer:'Buyer',address:'Davao City',status:'placed',
      paymentMethod:custom?'gcash':'cod',deliveryAt:new Date(Date.now()+86400000),
      lines,total:(8000+normal*9110+custom*18500)/100};
    const cart=write('carts/buyer',{items:{},customizations:{},customProducts:{},lastOrderId:id});
    const place = (data, updates=stock) => [...updates,cart,write('orders/'+id,data,'createdAt')];
    if(normal===1 && !custom) {
      await commit(place({...order,total:1}),403,'forged total');
      await commit(place({...order,customerId:'someone'}),403,'wrong owner');
      await commit(place({...order,status:'delivered'}),403,'invalid status');
      await commit(place(order,[]),403,'missing stock');
      await commit(place(order,[write('products/test-0',{stock:0,saleLine:0})]),403,'wrong stock');
      await commit(place({...order,lines:[{...lines[0],price:1}],total:82}),403,'wrong price');
      assert.equal((await db.doc('products/test-0').get()).data().stock,3.75);
    }
    if(custom===1) {
      await commit(place({...order,lines:[lines[0],{...lines[1],price:1}],total:172.10}),403,'wrong custom price');
    }
    await commit(place(order),200,'catalog '+normal+' custom '+custom);
    assert.equal((await db.doc('orders/'+id).get()).data().total,order.total);
    const saved=(await db.doc('carts/buyer').get()).data();
    assert.deepEqual(saved.items,{});
    assert.deepEqual(saved.favorites,['favorite']);
    if(normal) {
      assert.equal((await db.doc('products/test-0').get()).data().stock,1.75);
      await commit([write('products/test-0',{stock:0,saleLine:0})],403,'replay stock');
    }
  }
});
