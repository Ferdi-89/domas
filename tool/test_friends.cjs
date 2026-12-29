// Run with @electric-sql/pglite on NODE_PATH. No external database is used.
const {PGlite}=require('@electric-sql/pglite');
const fs=require('node:fs'), assert=require('node:assert/strict');
const uuid=()=>crypto.randomUUID();
async function test(){
 const db=new PGlite();
 await db.exec(`create role anon;create role authenticated;create schema auth;
 create table auth.users(id uuid primary key,email text);
 create function auth.uid() returns uuid language sql as $$select current_setting('test.uid')::uuid$$;`);
 for(const file of ['supabase.sql','supabase_friends_migration.sql'])await db.exec(fs.readFileSync(file,'utf8'));
 const [a,b,c,bill]=[uuid(),uuid(),uuid(),uuid()];
 for(const [i,id] of [a,b,c].entries()){
 await db.exec(`insert into auth.users values('${id}','a${i}@test.com');insert into public.users(id,email,name) values('${id}','a${i}@test.com','a${i}');`);
 }
 await db.exec(`insert into split_bills(id,user_id,title,total_amount)values('${bill}','${a}','Makan',500);
 insert into split_bill_members(split_bill_id,name,amount_owed) values('${bill}','Budi',500),('${bill}','Tamu',0);
 set role authenticated;`);
 async function rpc(id,action,args={}){
 await db.exec("set test.uid='"+id+"'");
 return (await db.query("select domas_social($1,$2) as data",[action,JSON.stringify(args)])).rows[0].data;
 }
 await rpc(a,'claim',{query:'Ferdi'});
 await assert.rejects(rpc(b,'claim',{query:'ferdi'}),/duplicate/);
 await rpc(b,'claim',{query:'budi'});await rpc(c,'claim',{query:'citra'});
 assert.equal((await rpc(a,'search',{query:'a1@test.com'})).peer,b);
 assert.equal((await rpc(b,'search',await rpc(a,'invite'))).peer,a);
 const old=await rpc(a,'invite');
 await rpc(a,'invite');
 assert.deepEqual(await rpc(c,'search',old),{});
 await assert.rejects(rpc(a,'request',{peer:a}));
 await rpc(a,'request',{peer:c});
 await rpc(c,'reject',{peer:a});
 assert.deepEqual((await rpc(a,'list')).people,[]);
 await rpc(a,'request',{peer:b});
 await assert.rejects(rpc(b,'request',{peer:a}));
 await rpc(a,'accept',{peer:b});
 assert.equal((await rpc(a,'list')).people[0].state,'Terkirim');
 await assert.rejects(rpc(a,'link',{bill,member:1,peer:b}));
 await rpc(b,'accept',{peer:a});
 assert.equal((await rpc(a,'list')).people[0].state,'Teman');
 await rpc(a,'link',{bill,member:1,peer:b});
 const msg={request:uuid(),bill,targets:[b,c]};
 await assert.rejects(rpc(c,'send',msg));
 assert.equal((await rpc(a,'send',msg)).count,1);
 assert.equal((await rpc(a,'send',msg)).count,1);
 assert.equal((await db.query('select count(*)::int n from domas_inbox')).rows[0].n,0);
 assert.equal((await rpc(b,'details',{bill})).members.length,2);
 assert.equal((await db.query("select count(*)::int n from domas_inbox")).rows[0].n,1);
 const row=(await db.query('select * from domas_inbox')).rows[0];
 await rpc(b,'read',{id:row.id});
 assert.equal((await db.query('select seen from domas_inbox')).rows[0].seen,true);
 await assert.rejects(rpc(c,'details',{bill}));
 assert.equal((await db.query('select * from domas_inbox')).rows.length,0);
 await db.exec("reset role;update split_bill_members set is_paid=true;set role authenticated");
 assert.equal((await rpc(a,'send',{...msg,request:uuid()})).count,0);
 await db.exec("reset role;update split_bill_members set is_paid=false;set role authenticated");
 await rpc(b,'block',{peer:a});
 assert.equal((await rpc(a,'send',{...msg,request:uuid()})).count,0);
 await assert.rejects(rpc(b,'details',{bill}));
 await assert.rejects(rpc(a,'request',{peer:b}));
 await rpc(b,'unblock',{peer:a});
 assert.equal((await rpc(a,'send',{...msg,request:uuid()})).count,0);
 await db.exec('reset role');
 await db.exec(fs.readFileSync('supabase_feedback_migration.sql','utf8'));
 await db.exec('set role authenticated');
 await rpc(a,'profile');
 const submit=id=>db.query("insert into domas_feedback(user_id,category,page,message) values($1,'Masalah','profil','Tes')",[id]);
 await submit(a);
 await assert.rejects(submit(b));
 await assert.rejects(db.query('select * from domas_feedback'));
 await db.exec('reset role;set role anon');
 await assert.rejects(submit(a));
 await db.close();console.log('Friends and feedback SQL OK');
}
test().catch(e=>{console.error(e.message,e.detail,e.where,e.position);process.exitCode=1});
