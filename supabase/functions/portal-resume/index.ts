import {createClient} from 'npm:@supabase/supabase-js@2.89.0';
import sanitizeHtml from 'npm:sanitize-html@2.17.0';
import {parseDocument} from 'npm:htmlparser2@10.0.0';
const cors={'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'authorization,apikey,content-type,x-client-info','Access-Control-Allow-Methods':'POST, OPTIONS','Content-Type':'application/json'};
const reply=(value:unknown,status=200)=>new Response(JSON.stringify(value),{status,headers:cors});
const graphemes=new Intl.Segmenter('id',{granularity:'grapheme'}),length=(s:string)=>[...graphemes.segment(s)].length;
const tags=['p','div','br','strong','b','em','i','u','ul','ol','li','span','blockquote','img'];
const color=/^(?:#[0-9a-f]{3,8}|rgb\([\d\s,.%]+\)|[a-z]{1,20})$/i;
// Same deterministic visible-text convention is used in the live editor.
export function plainText(html:string){
 const doc=parseDocument(html);let out='';
 const walk=(node:any)=>{if(node.type==='text'){out+=node.data;return;}if(node.name==='img')return;if(node.name==='br'){out+='\n';return;}
  if(['p','div','blockquote','li'].includes(node.name)&&out&&!out.endsWith('\n'))out+='\n';
  for(const child of node.children||[])walk(child);
  if(['p','div','blockquote','li'].includes(node.name)&&out&&!out.endsWith('\n'))out+='\n';};
 walk(doc);return out.replace(/\r\n?/g,'\n').replace(/\n$/,'');
}
export function cleanSections(input:any,ids:Set<string>){
 if(!input||typeof input!=='object'||Array.isArray(input)||Object.keys(input).length>125)throw Error('Format subbab tidak sesuai.');
 const sections:Record<string,unknown>={},used=new Set<string>();
 for(const[id,row]of Object.entries(input) as [string,any][]){
  if(!ids.has(id)||typeof row?.html!=='string'||row.html.length>20000)throw Error('Subbab tidak sesuai: '+id);
  const html=sanitizeHtml(row.html,{allowedTags:tags,allowedAttributes:{'*':['style'],img:['data-image-id','data-width','data-align','alt']},
   allowedStyles:{'*':{'font-size':[/^(?:1[1258]|20|22)px$/],'font-family':[/^(?:Arial|Georgia|Verdana|sans-serif|serif)(?:,\s*(?:sans-serif|serif))?$/i],'font-weight':[/^(?:normal|bold|[1-9]00)$/],'font-style':[/^(?:normal|italic)$/],'text-decoration':[/^(?:none|underline|line-through)$/],'text-align':[/^(?:left|center|right|justify)$/],'margin-left':[/^(?:[0-9]{1,2}|100)px$/],'padding-left':[/^(?:[0-9]{1,2}|100)px$/],'line-height':[/^(?:1(?:\.\d)?|2)$/],color:[color]}},
   transformTags:{img:(_tag:string,attrs:any)=>{const id=attrs['data-image-id'];if(!/^[a-zA-Z0-9-]{1,80}$/.test(id||''))throw Error('ID gambar tidak valid.');used.add(id);return {tagName:'img',attribs:{'data-image-id':id,'data-width':['25','50','75','100'].includes(attrs['data-width'])?attrs['data-width']:'75','data-align':['left','center','right'].includes(attrs['data-align'])?attrs['data-align']:'center',alt:String(attrs.alt||'Gambar ringkasan').slice(0,120)}};}}});
  const text=plainText(html);if(length(text)>1000)throw Error(`Subbab ${id} melebihi 1.000 karakter.`);
  sections[id]={html,text,updatedAt:new Date().toISOString()};
 }
 return {sections,used:[...used]};
}
export function cleanImages(input:any){
 if(!input||typeof input!=='object'||Array.isArray(input)||Object.keys(input).length>500)throw Error('Format gambar tidak sesuai.');
 let total=0;const images:Record<string,unknown>={};
 for(const[id,r]of Object.entries(input) as [string,any][]){
  const match=/^data:(image\/(?:png|jpeg|webp));base64,([A-Za-z0-9+/]+={0,2})$/.exec(r?.dataUrl||'');
  if(!/^[a-zA-Z0-9-]{1,80}$/.test(id)||!match||match[2].length>1333340)throw Error('Format atau ukuran gambar tidak valid.');
  const bytes=Uint8Array.from(atob(match[2]),c=>c.charCodeAt(0));total+=bytes.length;
  if(!bytes.length||bytes.length>1000000||total>3000000)throw Error('Gambar maksimal 1 MB/file dan 3 MB total.');
  const header=match[1]==='image/png'?Array.from(bytes.slice(0,8)).join(',')==='137,80,78,71,13,10,26,10':match[1]==='image/jpeg'?bytes[0]===255&&bytes[1]===216&&bytes[2]===255:String.fromCharCode(...bytes.slice(0,4))==='RIFF'&&String.fromCharCode(...bytes.slice(8,12))==='WEBP';
  if(!header)throw Error('Isi file gambar tidak valid.');images[id]={mime:match[1],bytes:bytes.length,dataUrl:r.dataUrl};
 }
 return images;
}
if(import.meta.main)Deno.serve(async req=>{
 if(req.method==='OPTIONS')return new Response('ok',{headers:cors});if(req.method!=='POST')return reply({error:'Method not allowed'},405);
 try{
  const jwt=req.headers.get('Authorization')||'';if(!jwt.startsWith('Bearer '))return reply({error:'Silakan login.'},401);
  const userClient=createClient(Deno.env.get('SUPABASE_URL')!,Deno.env.get('SUPABASE_ANON_KEY')!,{global:{headers:{Authorization:jwt}},auth:{persistSession:false}});
  const {data:auth,error:authError}=await userClient.auth.getUser();if(authError||!auth.user)return reply({error:'Sesi berakhir. Login kembali.'},401);
  // Stream with a hard cap; Content-Length is not trusted.
  const reader=req.body?.getReader();if(!reader)throw Error('Body kosong.');let size=0;const chunks:Uint8Array[]=[];
  while(true){const{value,done}=await reader.read();if(done)break;size+=value.length;if(size>6500000){await reader.cancel();return reply({error:'Dokumen terlalu besar.'},413);}chunks.push(value);}
  const buffer=new Uint8Array(size);let at=0;for(const c of chunks){buffer.set(c,at);at+=c.length;}const body=JSON.parse(new TextDecoder().decode(buffer));
  if(!/^[0-9a-f-]{36}$/.test(body.assignment_id||'')||!Number.isInteger(body.revision)||body.revision<0||!/^[0-9a-f-]{36}$/.test(body.mutation_id||''))throw Error('Metadata tidak valid.');
  const context=await userClient.rpc('portal_resume_load',{p_assignment_id:body.assignment_id,p_include_images:false});if(context.error)throw context.error;
  if(context.data.mutation_id===body.mutation_id)return reply({revision:context.data.revision,saved_at:context.data.saved_at,image_ids:context.data.image_ids});
  if(context.data.read_only)return reply({error:'DEADLINE: Resume telah dikunci.'},403);
  const {sections,used}=cleanSections(body.sections,new Set(context.data.assignment.resume_outline));
  const images=cleanImages(body.images||{});
  const service=createClient(Deno.env.get('SUPABASE_URL')!,Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,{auth:{persistSession:false}});
  const saved=await service.rpc('portal_resume_save_internal',{p_assignment_id:body.assignment_id,p_student_id:auth.user.id,p_revision:body.revision,p_mutation:body.mutation_id,p_sections:sections,p_images:images,p_used_images:used});
  if(saved.error)throw saved.error;return reply(saved.data);
 }catch(error:any){const message=error?.message||'Penyimpanan gagal.';return reply({error:message},message.includes('CONFLICT:')?409:message.includes('DEADLINE:')?403:400);}
});
