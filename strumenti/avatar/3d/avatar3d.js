/* Vista 3D di Avidididadi: la figura continua l'esercizio e si gira col dito. Nessuna libreria esterna, serve WebGL2.
   const v = await apriAvatar3D(canvas, {nome:'squat', stile:'manichino', base:'3d/'});
   v.stile('muscoli')  v.vista(yaw, altezza)  v.pausa(true)  v.chiudi()
   Con foto:true disegna i fotogrammi dei video (genera.py), senza fretta: v.fotogramma(secondi) restituisce i pixel.
   Le luci sono le stesse; dal vivo i campioni sono meno e, se il telefono rallenta, la qualita' scende da sola. */
(() => {
const shader=foto=>{ const n=(a,b)=>foto?a:b;
const V0=`#version 300 es
precision highp float;`, F0=`#version 300 es
precision highp float; precision highp int;`;
const UTIL=`
const float PI=3.14159265;
float ign(vec2 p){ return fract(52.9829189*fract(dot(p,vec2(.06711056,.00583715)))); }
vec2 vogel(int i,int n,float r){ float a=float(i)*2.39996323+r*6.2831853; return sqrt((float(i)+.5)/float(n))*vec2(cos(a),sin(a)); }
float h21(vec2 p){ p=fract(p*vec2(123.34,456.21)); p+=dot(p,p+45.32); return fract(p.x*p.y); }
float vn(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f); return mix(mix(h21(i),h21(i+vec2(1,0)),f.x),mix(h21(i+vec2(0,1)),h21(i+vec2(1,1)),f.x),f.y); }`;
// Lo sviluppo della foto: curva dei toni che non sposta il rosso dell'app e bordi appena piu' scuri
const SVILUPPO=`
vec3 tono(vec3 c){ float x=min(c.r,min(c.g,c.b)),f=x<.08?x-6.25*x*x:.04; c-=f; float p=max(c.r,max(c.g,c.b)); if(p<.76) return c; float d=.24,n=1.-d*d/(p+d-.76); c*=n/p; return mix(c,vec3(n),1.-1./(.15*(p-n)+1.)); }
vec3 svela(vec3 c){ return pow(tono(max(vec3(0.),c)),vec3(1./2.2)); }
vec3 finale(vec3 c,vec2 s){ c=mix(c,c*c*(3.-2.*c),.16); return c*(1.-.075*smoothstep(.6,1.5,length(s))); }`;
// Ombre con penombra vera: nette dove il corpo tocca, larghe lontano (PCSS).
const OMBRE=`
uniform highp sampler2D uO0,uO1; uniform highp sampler2DShadow uS0,uS1; uniform mat3 uL0,uL1; uniform vec3 uC;
float pcss(highp sampler2D m, highp sampler2DShadow ms, mat3 L, vec3 p, float bias, float luce, float rnd){
  vec3 d=L*(p-uC); vec2 q=d.xy/1.75*.5+.5; float z=.5-(d.z+bias)/6.;
  if(any(lessThan(q,vec2(.01)))||any(greaterThan(q,vec2(.99)))) return 1.;
  float zb=0.,nb=0.; for(int i=0;i<${n(20,9)};i++){ float s=textureLod(m,q+vogel(i,${n(20,9)},rnd)*luce*.16,0.).r; if(s<z){ zb+=s; nb+=1.; } }
  if(nb<.5) return 1.; float w=clamp((z-zb/nb)*6.*luce*.42,.0012,${n('.10','.06')});
  float r=0.; for(int i=0;i<${n(36,14)};i++) r+=textureLod(ms,vec3(q+vogel(i,${n(36,14)},rnd)*w,z-w*.10),0.); return r/${n('36.','14.')}; }`;
// Lo studio fotografico: pareti chiare e tre pannelli luminosi, sfocati secondo la ruvidità.
const STUDIO=`
uniform vec3 uKl,uRl,uTl;
float pannello(vec3 r,vec3 l,vec2 g,float s){ vec3 x=normalize(cross(vec3(0,1,.001),l)),y=cross(l,x); float w=dot(r,l); if(w<=.02) return 0.; vec2 q=abs(vec2(dot(r,x),dot(r,y))/w)-g; vec2 e=1.-smoothstep(-s,s,q); return e.x*e.y; }
vec3 studio(vec3 r,float ru){ float s=.08+ru*.72; vec3 c=mix(vec3(.34,.33,.33),vec3(.50,.52,.56),smoothstep(-.5,.9,r.y));
  c+=vec3(1.,.96,.91)*7.5*pannello(r,uKl,vec2(.30,.62),s); c+=vec3(.84,.92,1.)*6.8*pannello(r,uRl,vec2(.20,1.1),s); c+=vec3(1.)*3.0*pannello(r,uTl,vec2(.9,.6),s); return c; }`;
const VSC=`${V0}
in vec3 p; in vec3 n; in vec2 uv; in vec3 col; uniform vec3 uCP,uCX,uCY,uCZ; uniform vec2 uF; uniform float uMir; out vec3 vP,vN,vC; out vec2 vU; out float vW; invariant gl_Position;
void main(){ vec3 a=p; if(uMir>.5) a.y=-a.y; vec3 q=a-uCP; vP=p; vN=n; vC=col; vU=uv; float w=dot(q,uCZ); vW=w; gl_Position=vec4(dot(q,uCX)*uF.x,dot(q,uCY)*uF.y,(w-3.)/7.*2.*w-w,w); }`;
const PIENO=`${V0}
out vec2 s; void main(){ s=vec2(gl_VertexID==1?3.:-1.,gl_VertexID==2?3.:-1.); gl_Position=vec4(s,.9999,1.); }`;
const SH={
ombra:[`${V0}
in vec3 p; uniform mat3 uLb; uniform vec3 uC; void main(){ vec3 d=uLb*(p-uC); gl_Position=vec4(d.xy/1.75,-d.z/3.,1.); }`,`${F0}
void main(){}`],
// normale e distanza dalla camera, per l'occlusione
gbuf:[VSC,`${F0}
in vec3 vP,vN,vC; in vec2 vU; in float vW; out vec4 o; uniform vec3 uCP; void main(){ vec3 n=normalize(vN),v=normalize(uCP-vP); float k=dot(n,v); if(k<0.) n=step(.75,vU.x)*step(.5,vU.y)>.5?-n:normalize(n-1.02*k*v); o=vec4(n,vW); }`],
gfondo:[PIENO,`${F0}
in vec2 s; out vec4 o; uniform vec3 uCP,uCX,uCY,uCZ; uniform vec2 uF; void main(){ vec3 d=uCZ+uCX*s.x/uF.x+uCY*s.y/uF.y; float t=d.y<-.001?-uCP.y/d.y:50.; o=vec4(0,1,0,min(t,50.)); }`],
ao:[PIENO,`${F0}
in vec2 s; out vec4 o; uniform sampler2D uG; uniform vec3 uCX,uCY,uCZ; uniform vec2 uF; ${UTIL}
vec3 pos(vec2 u,float w){ vec2 q=u*2.-1.; return vec3(q/uF*w,w); }
void main(){ vec2 u=s*.5+.5; vec4 g=texture(uG,u); if(g.w>20.){ o=vec4(1); return; } vec3 P=pos(u,g.w),N=vec3(dot(g.xyz,uCX),dot(g.xyz,uCY),dot(g.xyz,uCZ)); float rnd=ign(gl_FragCoord.xy),a=0.;
  for(int k=0;k<2;k++){ float R=k==0?.05:.20,b=0.; for(int i=0;i<${n(18,9)};i++){ vec2 q=vogel(i,${n(18,9)},rnd+float(k)*.37)*R/g.w*uF*.5; float w=textureLod(uG,u+q,0.).w; vec3 d=pos(u+q,w)-P; float l=length(d)+1e-5; b+=max(0.,dot(d/l,N)-.10)*(1.-smoothstep(R*.6,R*1.5,l)); } a+=b/${n('18.','9.')}*(k==0?1.1:1.5); }
  o=vec4(clamp(1.-a,0.,1.)); }`],
sfoca:[PIENO,`${F0}
in vec2 s; out vec4 o; uniform sampler2D uG,uT; uniform vec2 uD; void main(){ vec2 u=s*.5+.5; float w0=texture(uG,u).w,a=0.,k=0.; for(int i=-4;i<=4;i++){ vec2 q=u+uD*float(i); float w=texture(uG,q).w,e=exp(-float(i*i)*.09)*max(0.,1.-abs(w-w0)*22.); a+=texture(uT,q).r*e; k+=e; } o=vec4(a/max(k,1e-4)); }`],
...Object.fromEntries(['corpo','specchio'].map(k=>[k,[VSC,`${F0}
in vec3 vP,vN,vC; in vec2 vU; in float vW; layout(location=0) out vec4 o; ${k==='specchio'?'layout(location=1) out vec4 o2;':''} uniform sampler2D uPelle,uAO; uniform vec3 uCP; uniform vec2 uRis; uniform float uMir; ${UTIL} ${OMBRE} ${STUDIO} ${SVILUPPO}
float lum(vec3 c){ return dot(c,vec3(.45,.35,.2)); }
float solco(vec2 u){ vec2 e=vec2(1./2048.,1./1024.); float a=0.; for(int i=0;i<4;i++) a+=lum(textureLod(uPelle,u+e*(vec2(i&1,i>>1)*2.-1.),1.).rgb); return min(0.,a*.25-lum(textureLod(uPelle,u,3.).rgb)*.96); }
void main(){ ${k==='specchio'?'if(vP.y<-.004) discard;':''}
  vec3 cam=uCP; if(uMir>.5) cam.y=-cam.y; vec3 n=normalize(vN),v=normalize(cam-vP); float k=dot(n,v), ferro=step(.75,vU.x)*step(.5,vU.y); if(k<0.) n=ferro>.5?-n:normalize(n-1.02*k*v); // una faccia piana vista da dietro si gira, una pelle morbida si piega appena
  // le linee tra i muscoli diventano solchi veri, più una grana finissima
  float s0=solco(vU), gr=${n('vn(vU*vec2(950.,900.))*.6+vn(vU*vec2(2100.,1900.))*.4','0.')};
  vec2 e=vec2(1.6/2048.,1.6/1024.),Ux=dFdx(vU),Uy=dFdy(vU); if(dot(Ux,Ux)+dot(Uy,Uy)>1e-3){ Ux=vec2(0.); Uy=vec2(0.); s0=0.; }
  vec2 gs=vec2(solco(vU+vec2(e.x,0.))-solco(vU-vec2(e.x,0.)),solco(vU+vec2(0.,e.y))-solco(vU-vec2(0.,e.y)))/(2.*e);
  float hx=dot(gs,Ux)*${n('.034','.020')}+dFdx(gr)*.00005, hy=dot(gs,Uy)*${n('.034','.020')}+dFdy(gr)*.00005; vec3 dx=dFdx(vP),dy=dFdy(vP),r1=cross(dy,n),r2=cross(n,dx); float det=dot(dx,r1);
  vec3 g=sign(det)*(hx*r1+hy*r2); vec3 nb=normalize(abs(det)*n-g*.85); if(dot(nb,v)<.02) nb=n; 
  vec3 t=texture(uPelle,vU).rgb*vC; t=mix(t,textureLod(uPelle,vU,3.).rgb*vC,.6); vec3 al=pow(t,vec3(2.2)); float rosso=smoothstep(.04,.20,al.r-al.b);
  float mac=vn(vU*38.)*.6+vn(vU*90.)*.4; al*=.93+.14*mac; al=mix(al*1.12,al*.86,rosso);
  float ru=mix(.41,.39,rosso)+.10*(mac-.5)-s0*.8; if(ferro>.5){ ru=.55; al*=.88; } float rnd=ign(gl_FragCoord.xy);
  float ao=uMir>.5?mix(.55,1.,smoothstep(0.,.25,vP.y)):texture(uAO,gl_FragCoord.xy/uRis).r; ao*=1.+s0*1.6;
  float o0=pcss(uO0,uS0,uL0,vP+n*.012,.014,.16,rnd), o1=pcss(uO1,uS1,uL1,vP+n*.014,.016,.40,fract(rnd+.5));
  float nl=dot(nb,uKl), nt=dot(nb,uTl), nr=dot(nb,uRl);
  // un filo di luce che passa nel bordo dell'ombra, più rosso sui muscoli
  vec3 passa=mix(vec3(.05),vec3(.20,.05,.04),rosso); vec3 dk=clamp((vec3(nl)+passa)/(1.+passa),0.,1.);
  vec3 L=vec3(1.,.965,.92)*2.35*dk*mix(o0,1.,.03)+vec3(1.)*.55*clamp(nt*.8+.2,0.,1.)*o1+vec3(.84,.92,1.)*.62*clamp(nr*.85+.15,0.,1.)*mix(.4,1.,ao);
  L+=mix(vec3(.22,.215,.215),vec3(.29,.305,.335),.5+.5*nb.y)*ao*mix(.72,1.,o1); vec3 mb=pow(vec3(ao),1.+.0*al); L*=mix(mb,vec3(1.),.35);
  float nv=clamp(dot(nb,v),.001,1.); vec4 c0=vec4(-1.,-.0275,-.572,.022),c1=vec4(1.,.0425,1.04,-.04),rr=ru*c0+c1; float a4=min(rr.x*rr.x,exp2(-9.28*nv))*rr.x+rr.y; vec2 AB=vec2(-1.04,1.04)*a4+rr.zw;
  float so=clamp(pow(nv+ao,2.)-1.+ao,0.,1.); vec3 r=reflect(-v,nb); vec3 sp=studio(r,ru)*(mix(.05,.036,rosso)*AB.x+AB.y*mix(1.,.7,rosso))*so*mix(.45,1.,mix(o1,o0,clamp(dot(r,uKl),0.,1.)));
  vec3 c=al*L*(1.-.045)+sp*(.92-.50*ferro); o=vec4(${k==='corpo'&&!foto?'finale(svela(c),gl_FragCoord.xy/uRis*2.-1.)':'c'},1.); ${k==='specchio'?'o2=vec4(vP.y,0.,0.,1.);':''} }`]])),
fondo:[PIENO,`${F0}
in vec2 s; layout(location=0) out vec4 o; uniform sampler2D uRifl,uRiflH,uAO; uniform vec3 uCP,uCX,uCY,uCZ; uniform vec2 uF,uRis; uniform float uForza; ${UTIL} ${OMBRE} ${SVILUPPO}
void main(){ vec2 u=s*.5+.5; vec3 d=uCZ+uCX*s.x/uF.x+uCY*s.y/uF.y; vec3 parete=mix(vec3(.715,.72,.745),vec3(.80,.805,.825),smoothstep(1.,-.6,s.y)); vec3 c=parete;
  if(d.y<-.001){ vec3 g=uCP-d*uCP.y/d.y; float dist=length(g.xz-uC.xz), vic=1.-smoothstep(1.0,3.2,dist), rnd=ign(gl_FragCoord.xy);
    float o0=pcss(uO0,uS0,uL0,g,.0,.16,rnd), o1=pcss(uO1,uS1,uL1,g,.0,.46,fract(rnd+.5)), ao=texture(uAO,u).r;
    vec3 luce=vec3(1.,.975,.945)*.34*o0+vec3(1.)*.34*o1+vec3(.30,.31,.335)*mix(.55,1.,ao); vec3 pav=vec3(.80,.803,.815)*luce/.985*(1.+.012*(vn(g.xz*140.)-.5)); pav*=1.+.05*(1.-smoothstep(0.,1.6,dist));
    c=mix(parete,pav*parete/.80,vic);
    // riflesso: sfoca e svanisce man mano che il corpo si alza dal pavimento
    float hm=0.,hk=0.; if(uForza>0.) for(int i=0;i<${n(16,8)};i++){ vec2 q=u+vogel(i,${n(16,8)},rnd)*vec2(uF.x/uF.y,1.)*.035; vec2 h=vec2(texture(uRiflH,q).r,texture(uRifl,q).a); hm+=h.x*h.y; hk+=h.y; }
    if(hk>.1){ hm=max(0.,hm/hk); vec3 rc=vec3(0.); float ra=0.; float R=.0025+.040*clamp(hm,0.,1.2); for(int i=0;i<${n(44,16)};i++){ vec2 q=u+vogel(i,${n(44,16)},rnd)*vec2(uF.x/uF.y,1.5)*R; vec4 t=texture(uRifl,q); float f=t.a*exp(-max(0.,texture(uRiflH,q).r)*1.7); rc+=t.rgb*f; ra+=f; } rc/=${n('44.','16.')}; ra/=${n('44.','16.')};
      float cs=clamp(-d.y/length(d),0.,1.), fr=.55+.45*pow(1.-cs,3.); c=c*(1.-ra*uForza*fr)+rc*uForza*fr; } }
  o=vec4(${foto?'c':'finale(svela(c),s)+(ign(gl_FragCoord.xy)-.5)/255.'},1.); }`],
// i quattro campioni di ogni punto si sviluppano prima della media: i bordi restano puliti
foto:[PIENO,`${F0}
in vec2 s; out vec4 o; uniform sampler2D uT,uB; uniform vec2 uRis; ${UTIL} ${SVILUPPO}
void main(){ vec2 u=s*.5+.5,e=.25/uRis; vec3 c=vec3(0.),b=vec3(0.); for(int i=0;i<9;i++) b+=texture(uB,u+vec2(i%3-1,i/3-1)/uRis).rgb/9.; for(int i=0;i<4;i++){ vec4 t=texture(uT,u+e*vec2(i&1,i>>1)*2.-e); c+=svela(mix(b,t.rgb,t.a)); } o=vec4(finale(c*.25,s)+(ign(gl_FragCoord.xy)-.5)/255.,1.); }`]};
return SH; };
const N = v => { const l = Math.hypot(...v) || 1; return v.map(x => x/l); }, X = (a, b) => [a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]];
const comb = (...t) => [0, 1, 2].map(i => t.reduce((s, [v, k]) => s + v[i]*k, 0));
const presi = {};
const carica = (chiave, url) => presi[chiave] ||= new Promise((ok, no) => { if (window.AVATAR3D?.[chiave]) return ok(AVATAR3D[chiave]);
  const s = document.createElement('script'); s.src = url; s.onload = () => { ok(AVATAR3D[chiave]); s.remove(); }; s.onerror = () => { delete presi[chiave]; s.remove(); no(Error('manca ' + url)); }; document.head.append(s); });

async function leggi(nome, base) {
  const b64 = await carica(nome, `${base}dati/${nome}.js`), bin = Uint8Array.from(atob(b64), c => c.charCodeAt(0));
  const b = await new Response(new Blob([bin]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer();
  const k = new DataView(b).getUint32(0, true), h = JSON.parse(new TextDecoder().decode(new Uint8Array(b, 4, k))); let o = 4 + k;
  const { istanti: T, modi: M, punti: P, vertici: V, triangoli: R } = h, W = new Float32Array(b, o, M*T); o += M*T*4;
  const q = M*3*P, lo = new Uint8Array(b, o, q), hi = new Uint8Array(b, o + q, q); o += 2*q;
  const pos = new Float32Array(T*P*3);
  for (let m = 0; m < M; m++) for (let c = 0; c < 3; c++) { let s = 0, i = (m*3 + c)*P; for (let p = 0; p < P; p++, i++) { s += (lo[i] | hi[i] << 8) << 16 >> 16; if (s) for (let t = 0; t < T; t++) pos[(t*P + p)*3 + c] += s*h.passo*W[m*T + t]; } }
  const u16 = n => { const a = new Uint16Array(b.slice(o, o + n*2)); o += n*2; return a; };
  const ip = u16(V), uv = u16(V*2), col = new Uint8Array(b.slice(o, o + V*3)); o += V*3; const tr = u16(R*3);
  return spigoli({ ...h, pos, ip, uv, col, tr });
}

// Il corpo e' tutto morbido; dischi, tubi e panche (l'ultimo riquadro della pelle) hanno gli spigoli: li' ogni faccia tiene la sua normale
function spigoli(D) {
  const { tr, ip, uv, pos } = D, attrezzo = v => uv[v*2] > 24575 && uv[v*2+1] > 16383, facce = new Map(), n = [];
  for (let f = 0; f < tr.length; f += 3) { if (!attrezzo(tr[f])) continue; const [a, b, c] = [0, 1, 2].map(k => [0, 1, 2].map(j => pos[ip[tr[f+k]]*3 + j])), m = X(b.map((x, i) => x-a[i]), c.map((x, i) => x-a[i])); n[f] = N(m);
    for (let k = 0; k < 3; k++) { const p = ip[tr[f+k]]; facce.has(p) || facce.set(p, []); facce.get(p).push(f+k); } }
  const V = D.vertici, U = [], C = [], I = [], G = [], T2 = Uint32Array.from(tr), nuovi = new Map(); let gruppi = D.punti;
  for (let v = 0; v < V; v++) { U.push(uv[v*2], uv[v*2+1]); C.push(D.col[v*3], D.col[v*3+1], D.col[v*3+2]); I.push(ip[v]); G.push(ip[v]); }
  for (const [p, angoli] of facce) { const resto = new Set(angoli); let primo = true;
    while (resto.size) { const [x] = resto, isola = [x]; resto.delete(x); for (const y of isola) for (const z of resto) { const a = n[y - y%3], b = n[z - z%3]; if (Math.abs(a[0]*b[0] + a[1]*b[1] + a[2]*b[2]) > .8) { isola.push(z); resto.delete(z); } }
      const g = primo ? p : gruppi++; primo = false; if (g === p) continue;
      for (const y of isola) { const v = tr[y], k = v + '_' + g; if (!nuovi.has(k)) { nuovi.set(k, I.length); U.push(uv[v*2], uv[v*2+1]); C.push(D.col[v*3], D.col[v*3+1], D.col[v*3+2]); I.push(p); G.push(g); } T2[y] = nuovi.get(k); } } }
  return { ...D, uv: Uint16Array.from(U), col: Uint8Array.from(C), ip: Uint32Array.from(I), ig: Uint32Array.from(G), gruppi, tr: T2, vertici: I.length };
}

// Il muro degli allungamenti: l'unico attrezzo che e' una lastra alta e larga. Girando finirebbe davanti al corpo, percio' i suoi triangoli
// vanno in fondo all'elenco: si disegnano a parte e si possono far sparire. Restituisce null se non c'e'
function trovaMuro(D) {
  const { tr, ip, uv, pos } = D, attrezzo = v => uv[v*2] > 24575 && uv[v*2+1] > 16383, padre = new Map(), capo = i => { while (padre.get(i) !== i) i = padre.get(i); return i; };
  for (let f = 0; f < tr.length; f += 3) { if (!attrezzo(tr[f])) continue; const q = [0, 1, 2].map(k => ip[tr[f+k]]); for (const p of q) padre.has(p) || padre.set(p, p); padre.set(capo(q[1]), capo(q[0])); padre.set(capo(q[2]), capo(q[0])); }
  const scatole = new Map(); for (const p of padre.keys()) { const c = capo(p), b = scatole.get(c) || { min: [9, 9, 9], max: [-9, -9, -9] }; scatole.set(c, b); for (let j = 0; j < 3; j++) { b.min[j] = Math.min(b.min[j], pos[p*3+j]); b.max[j] = Math.max(b.max[j], pos[p*3+j]); } }
  for (const [c, { min, max }] of scatole) { const l = max.map((x, j) => x - min[j]), a = l[0] < l[2] ? 0 : 2; if (l[1] < 1.5 || l[2-a] < .8 || l[a] > .2) continue;
    let pieni = 0; for (const p of padre.keys()) if (capo(p) === c) pieni++; if (pieni !== 8) continue; // un telaio ha molti piu' punti di una lastra
    const suo = f => attrezzo(tr[f]) && capo(ip[tr[f]]) === c, prima = [], dopo = []; for (let f = 0; f < tr.length; f += 3) (suo(f) ? dopo : prima).push(tr[f], tr[f+1], tr[f+2]);
    const corpo = new Set(); for (let v = 0; v < ip.length; v++) if (!attrezzo(v) && ip[v] % 40 === 0) corpo.add(ip[v]);
    D.tr = Uint32Array.from([...prima, ...dopo]); return { min, max, asse: a, inizio: prima.length, corpo: [...corpo] }; }
  return null;
}

// dal vivo: [punti per pixel, occlusione e riflesso]. Si parte dal meglio e si scende solo se il telefono non ce la fa
const LIVELLI = [[3, true], [2, true], [1.5, false]]; let livello = 0;

window.apriAvatar3D = async (canvas, { nome, stile = 'manichino', base = '3d/', yaw, altezza, foto = false, specchio = false } = {}) => {
  const gl = canvas.getContext('webgl2', { antialias: !foto, alpha: false, powerPreference: foto ? 'high-performance' : 'low-power' }); if (!gl) throw Error('WebGL2 non disponibile');
  const mezzi = gl.getExtension('EXT_color_buffer_float') || gl.getExtension('EXT_color_buffer_half_float'); if (foto && !mezzi) throw Error('servono le texture a virgola mobile');
  const D = await leggi(nome, base), muro = foto ? null : trovaMuro(D);
  const prog = ([a, b]) => { const p = gl.createProgram(); [[gl.VERTEX_SHADER, a], [gl.FRAGMENT_SHADER, b]].forEach(([t, s]) => { const h = gl.createShader(t); gl.shaderSource(h, s); gl.compileShader(h); if (!gl.getShaderParameter(h, gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(h)); gl.attachShader(p, h); });
    ['p', 'n', 'uv', 'col'].forEach((n, i) => gl.bindAttribLocation(p, i, n)); gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(p)); const u = {}; for (let i = gl.getProgramParameter(p, gl.ACTIVE_UNIFORMS) - 1; i >= 0; i--) { const n = gl.getActiveUniform(p, i).name; u[n] = gl.getUniformLocation(p, n); } return { p, u }; };
  const SH = shader(foto), PR = {}, V = D.vertici, P = D.punti; for (const k in SH) if (foto || k !== 'foto') PR[k] = prog(SH[k]);
  const vao = gl.createVertexArray(); gl.bindVertexArray(vao);
  const buf = (d, i, n, t, norm, uso) => { const b = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, b); gl.bufferData(gl.ARRAY_BUFFER, d, uso || gl.STATIC_DRAW); if (i.length) i.forEach((k, j) => { gl.enableVertexAttribArray(k); gl.vertexAttribPointer(k, 3, gl.FLOAT, false, 24, j*12); }); else { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i, n, t, norm, 0, 0); } return b; };
  const mosso = new Float32Array(V*6), bm = buf(mosso, [0, 1], 0, 0, false, gl.DYNAMIC_DRAW); const uv = new Float32Array(V*2); for (let i = 0; i < V*2; i++) uv[i] = D.uv[i]/32767; buf(uv, 2, 2, gl.FLOAT, false); buf(D.col, 3, 3, gl.UNSIGNED_BYTE, true);
  gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, D.tr, gl.STATIC_DRAW); gl.bindVertexArray(null); const vuoto = gl.createVertexArray();
  const LO = foto ? 2048 : 1024, ssaa = foto ? 2 : 1, RI = gl.LINEAR, NE = gl.NEAREST, F16 = gl.RGBA16F;
  const tex = (f, w, h, filtro) => { const t = gl.createTexture(); gl.activeTexture(gl.TEXTURE7); gl.bindTexture(gl.TEXTURE_2D, t); gl.texStorage2D(gl.TEXTURE_2D, 1, f, w, h); for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, filtro], [gl.TEXTURE_MAG_FILTER, filtro], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v); return t; };
  const tela = (col, prof) => { const f = gl.createFramebuffer(); gl.bindFramebuffer(gl.FRAMEBUFFER, f); col.forEach((t, i) => gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0+i, gl.TEXTURE_2D, t, 0)); if (prof) gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.TEXTURE_2D, prof, 0);
    if (col.length) gl.drawBuffers(col.map((_, i) => gl.COLOR_ATTACHMENT0+i)); else { gl.drawBuffers([gl.NONE]); gl.readBuffer(gl.NONE); } if (gl.checkFramebufferStatus(gl.FRAMEBUFFER) !== gl.FRAMEBUFFER_COMPLETE) throw Error('tela non valida'); return f; };
  const om = [0, 1].map(() => { const t = tex(gl.DEPTH_COMPONENT24, LO, LO, NE); return { t, f: tela([], t) }; });
  const confronta = gl.createSampler(); for (const [k, v] of [[gl.TEXTURE_COMPARE_MODE, gl.COMPARE_REF_TO_TEXTURE], [gl.TEXTURE_MIN_FILTER, RI], [gl.TEXTURE_MAG_FILTER, RI], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.samplerParameteri(confronta, k, v);
  const bianco = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, bianco); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array([255, 255, 255, 255])); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, NE);
  let B = null; const tele = (w, h, effetti) => { if (B && B.w === w && B.h === h && B.effetti === effetti) return; if (B) { B.tx.forEach(t => gl.deleteTexture(t)); B.fr.forEach(f => gl.deleteFramebuffer(f)); }
    const W = w*ssaa, H = h*ssaa, tx = [], fr = [], T = (...a) => { const t = tex(...a); tx.push(t); return t; }, F = (...a) => { const f = tela(...a); fr.push(f); return f; }, m = (x, k) => Math.max(1, Math.round(x/k)), gw = foto ? W : m(W, 2), gh = foto ? H : m(H, 2), aw = m(W, 2), ah = m(H, 2), rw = m(W, foto ? 2 : 3), rh = m(H, foto ? 2 : 3);
    B = { w, h, W, H, tx, fr, effetti, gw, gh, aw, ah, rw, rh }; if (!effetti) return;
    const z = T(gl.DEPTH_COMPONENT24, gw, gh, NE); B.g = T(foto ? gl.RGBA32F : F16, gw, gh, NE); B.a = T(gl.R8, aw, ah, RI); B.b = T(gl.R8, aw, ah, RI); B.r = T(F16, rw, rh, RI); B.rq = T(F16, rw, rh, RI);
    B.fg = F([B.g], z); B.fa = F([B.a]); B.fb = F([B.b]); B.fr_ = F([B.r, B.rq], T(gl.DEPTH_COMPONENT24, rw, rh, NE));
    if (foto) { B.c = T(F16, W, H, NE); B.fc = F([B.c], z); B.s = T(F16, w, h, NE); B.fs = F([B.s]); } };
  let tp = null; const vesti = async st => { const n = st === 'muscoli' ? nome + '_muscoli' : st, im = new Image(); im.src = await carica('pelle_' + n, `${base}pelle/${n}.js`); await im.decode(); const t = gl.createTexture(); gl.activeTexture(gl.TEXTURE7); gl.bindTexture(gl.TEXTURE_2D, t); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGB, gl.RGB, gl.UNSIGNED_BYTE, im);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAX_LEVEL, 3); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    gl.generateMipmap(gl.TEXTURE_2D); const a = gl.getExtension('EXT_texture_filter_anisotropic'); if (a) gl.texParameteri(gl.TEXTURE_2D, a.TEXTURE_MAX_ANISOTROPY_EXT, 4); if (tp) gl.deleteTexture(tp); tp = t; };
  await vesti(stile);

  const punti = new Float32Array(P*3), nor = new Float32Array(D.gruppi*3), T = D.istanti;
  const muovi = t => { // curva morbida tra gli istanti, poi normali dai triangoli
    const f = (t/D.durata % 1 + 1) % 1*T, i = Math.floor(f) % T, u = f - Math.floor(f), u2 = u*u, u3 = u2*u, w = [-.5*u3 + u2 - .5*u, 1.5*u3 - 2.5*u2 + 1, -1.5*u3 + 2*u2 + .5*u, .5*u3 - .5*u2], K = P*3, q = [-1, 0, 1, 2].map(d => (i + d + T) % T*K), a = D.pos;
    for (let j = 0; j < K; j++) punti[j] = a[q[0]+j]*w[0] + a[q[1]+j]*w[1] + a[q[2]+j]*w[2] + a[q[3]+j]*w[3];
    nor.fill(0); const r = D.tr, ip = D.ip, ig = D.ig;
    for (let j = 0; j < r.length; j += 3) { const A = ip[r[j]]*3, B = ip[r[j+1]]*3, C = ip[r[j+2]]*3, ax = punti[A], ay = punti[A+1], az = punti[A+2], bx = punti[B]-ax, by = punti[B+1]-ay, bz = punti[B+2]-az, cx = punti[C]-ax, cy = punti[C+1]-ay, cz = punti[C+2]-az, x = by*cz-bz*cy, y = bz*cx-bx*cz, z = bx*cy-by*cx;
      const Q = ig[r[j]]*3, R = ig[r[j+1]]*3, S = ig[r[j+2]]*3; nor[Q] += x; nor[Q+1] += y; nor[Q+2] += z; nor[R] += x; nor[R+1] += y; nor[R+2] += z; nor[S] += x; nor[S+1] += y; nor[S+2] += z; }
    for (let v = 0, o = 0; v < V; v++, o += 6) { const k = ip[v]*3, g = ig[v]*3, x = nor[g], y = nor[g+1], z = nor[g+2], l = 1/(Math.sqrt(x*x+y*y+z*z) || 1); mosso[o] = punti[k]; mosso[o+1] = punti[k+1]; mosso[o+2] = punti[k+2]; mosso[o+3] = x*l; mosso[o+4] = y*l; mosso[o+5] = z*l; }
    gl.bindBuffer(gl.ARRAY_BUFFER, bm); gl.bufferSubData(gl.ARRAY_BUFFER, 0, mosso); };

  let gy = yaw ?? D.yaw, ga = altezza ?? D.altezza, t0 = performance.now(), fermo = false, tf = 0, vivo = true, raf = 0;
  // quanta parte del corpo sta dietro il muro, vista da CP: sopra il 12% il muro sfuma via, sotto il 6% torna
  let velo = 1, coperto = false, oraMuro = 0; const guardaMuro = CP => { const { min, max, asse: a, corpo } = muro, m = (min[a] + max[a])/2, b = 2 - a; let n = 0;
    for (const p of corpo) { const d = punti[p*3+a] - CP[a], k = (m - CP[a])/d; if (!(k > 0 && k < 1)) continue; const x = CP[b] + (punti[p*3+b] - CP[b])*k, y = CP[1] + (punti[p*3+1] - CP[1])*k; if (x > min[b] && x < max[b] && y > min[1] && y < max[1]) n++; }
    const c = n/corpo.length, ora = performance.now(), dt = oraMuro ? Math.min(100, ora - oraMuro) : 1e3; oraMuro = ora; coperto = coperto ? c > .06 : c > .12; velo = Math.max(0, Math.min(1, velo + (coperto ? -dt : dt)/220)); };
  const disegna = () => {
    const dpr = foto ? 1 : Math.min(devicePixelRatio || 1, LIVELLI[livello][0]), w = Math.max(2, Math.round(canvas.clientWidth*dpr)), h = Math.max(2, Math.round(canvas.clientHeight*dpr)); if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h; }
    muovi(tf); const y = gy*Math.PI/180, e = ga*Math.PI/180, cd = [Math.sin(y)*Math.cos(e), Math.sin(e), Math.cos(y)*Math.cos(e)], CP = comb([D.centro, 1], [cd, 6.2]), CZ = cd.map(x => -x), CX = N(X(CZ, [0, 1, 0])), CY = X(CX, CZ);
    if (muro) guardaMuro(CP); const kl = N(comb([CX, -.55], [CY, .75], [CZ, -.62])), rl = N(comb([CX, .75], [CY, .35], [CZ, .55])), zz = D.zoom*Math.min(1, w/h/1.25), F = [zz*6.2/1.02*h/w, zz*6.2/1.02];
    const effetti = !!mezzi && (foto || LIVELLI[livello][1]); tele(w, h, effetti); const { W, H } = B;
    const TL = N(comb([CX, .10], [[0, 1, 0], 1], [CZ, .12])), KL = N([kl[0], Math.max(.62, kl[1]*1.35), kl[2]]), assi = l => { const x = N(X([0, 1, .01], l)), y = X(l, x); return [x[0], y[0], l[0], x[1], y[1], l[1], x[2], y[2], l[2]]; }, L0 = assi(KL), L1 = assi(TL);
    // k = programma, t = texture, x = numeri
    const uni = (k, t = {}, x = {}) => { const { p, u } = PR[k]; gl.useProgram(p); const v3 = { uCP: CP, uCX: CX, uCY: CY, uCZ: CZ, uC: D.centro, uKl: KL, uRl: rl, uTl: TL }; for (const n in v3) u[n] && gl.uniform3fv(u[n], v3[n]); u.uF && gl.uniform2fv(u.uF, F); u.uL0 && gl.uniformMatrix3fv(u.uL0, false, L0); u.uL1 && gl.uniformMatrix3fv(u.uL1, false, L1);
      let i = 0; for (const [n, q] of Object.entries({ ...t, uO0: om[0].t, uO1: om[1].t, uS0: om[0].t, uS1: om[1].t })) { if (!u[n]) continue; gl.activeTexture(gl.TEXTURE0+i); gl.bindTexture(gl.TEXTURE_2D, q); gl.bindSampler(i, n[1] === 'S' ? confronta : null); gl.uniform1i(u[n], i++); }
      for (const n in x) u[n] && (Array.isArray(x[n]) ? gl.uniform2fv(u[n], x[n]) : gl.uniform1f(u[n], x[n])); return u; };
    const tri = () => { gl.bindVertexArray(vao); gl.drawElements(gl.TRIANGLES, velo < 1 ? muro.inizio : D.tr.length, gl.UNSIGNED_INT, 0); }, pieno = () => { gl.bindVertexArray(vuoto); gl.drawArrays(gl.TRIANGLES, 0, 3); };
    const su = (f, a, b, pulisci) => { for (let i = 0; i < 8; i++) { gl.activeTexture(gl.TEXTURE0+i); gl.bindTexture(gl.TEXTURE_2D, null); gl.bindSampler(i, null); } gl.bindFramebuffer(gl.FRAMEBUFFER, f); gl.viewport(0, 0, a, b); if (pulisci) gl.clear(pulisci); }, TUTTO = gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT;
    gl.enable(gl.DEPTH_TEST); gl.depthFunc(gl.LEQUAL); gl.disable(gl.CULL_FACE); gl.clearColor(0, 0, 0, 0);
    [L0, L1].forEach((l, i) => { su(om[i].f, LO, LO, gl.DEPTH_BUFFER_BIT); const u = uni('ombra'); gl.uniformMatrix3fv(u.uLb, false, l); tri(); });
    if (effetti) {
      su(B.fg, B.gw, B.gh, TUTTO); uni('gbuf', {}, { uMir: 0 }); tri(); uni('gfondo'); pieno();
      gl.disable(gl.DEPTH_TEST); su(B.fa, B.aw, B.ah); uni('ao', { uG: B.g }); pieno(); su(B.fb, B.aw, B.ah); uni('sfoca', { uG: B.g, uT: B.a }, { uD: [1/B.aw, 0] }); pieno(); su(B.fa, B.aw, B.ah); uni('sfoca', { uG: B.g, uT: B.b }, { uD: [0, 1/B.ah] }); pieno(); gl.enable(gl.DEPTH_TEST);
      su(B.fr_, B.rw, B.rh, TUTTO); uni('specchio', { uPelle: tp, uAO: bianco }, { uMir: 1, uRis: [B.rw, B.rh] }); tri(); }
    const ao = effetti ? B.a : bianco, fondo = () => { uni('fondo', { uRifl: effetti ? B.r : bianco, uRiflH: effetti ? B.rq : bianco, uAO: ao }, { uForza: effetti ? .42 : 0 }); pieno(); }, corpo = () => { uni('corpo', { uPelle: tp, uAO: ao }, { uMir: 0, uRis: [W, H] }); tri(); };
    if (!foto) { su(null, w, h, TUTTO); corpo(); fondo();
      if (velo > 0 && velo < 1) { uni('corpo', { uPelle: tp, uAO: bianco }, { uMir: 0, uRis: [W, H] }); gl.enable(gl.BLEND); gl.blendColor(0, 0, 0, velo); gl.blendFunc(gl.CONSTANT_ALPHA, gl.ONE_MINUS_CONSTANT_ALPHA); gl.bindVertexArray(vao); gl.drawElements(gl.TRIANGLES, D.tr.length - muro.inizio, gl.UNSIGNED_INT, muro.inizio*4); gl.disable(gl.BLEND); }
      return; }
    su(B.fc, W, H, gl.COLOR_BUFFER_BIT); corpo(); gl.disable(gl.DEPTH_TEST); su(B.fs, w, h); fondo(); su(null, w, h); uni('foto', { uT: B.c, uB: B.s }, { uRis: [w, h] }); pieno(); };
  // se in media un fotogramma dura troppo si scende di un livello; i primi non contano, il telefono sta ancora preparando
  let prima = 0, conta = -20, somma = 0; const misura = ora => { const d = ora - prima; prima = ora; if (fermo || d > 400) return; if (++conta > 0) somma += d; if (conta < 45) return; if (somma/conta > 26 && livello < LIVELLI.length - 1) livello++; conta = -10; somma = 0; };
  const passo = ora => { if (!vivo) return; misura(ora); if (!fermo) tf = (ora - t0)/1000; disegna(); raf = requestAnimationFrame(passo); };

  if (foto) return { durata: D.durata, chiudi: () => gl.getExtension('WEBGL_lose_context')?.loseContext(),
    fotogramma: t => { tf = t; disegna(); const b = new Uint8Array(canvas.width*canvas.height*4); gl.readPixels(0, 0, canvas.width, canvas.height, gl.RGBA, gl.UNSIGNED_BYTE, b); return b; } };

  // specchio = l'altro lato di un esercizio per lato: si gira l'immagine, e il dito con lei
  const verso = specchio ? -1 : 1; canvas.style.transform = specchio ? 'scaleX(-1)' : '';
  // un dito: orizzontale gira, verticale alza o abbassa la camera. Resta dove la lasci
  const dita = new Map(); const giu = e => { dita.set(e.pointerId, [e.clientX, e.clientY]); try { canvas.setPointerCapture(e.pointerId); } catch {} };
  const via = e => dita.delete(e.pointerId);
  const vista = (a, b) => { gy = (a % 360 + 360) % 360; ga = Math.max(-4, Math.min(70, b)); canvas.dispatchEvent(new CustomEvent('vista', { detail: { yaw: gy, altezza: ga } })); };
  const muove = e => { const d = dita.get(e.pointerId); if (!d) return; const s = 300/Math.max(260, Math.min(canvas.clientWidth, 520)); if (dita.size === 1) vista(gy - (e.clientX - d[0])*s*verso, ga + (e.clientY - d[1])*s*.5); dita.set(e.pointerId, [e.clientX, e.clientY]); };
  const tasti = e => { const k = { ArrowLeft: [15, 0], ArrowRight: [-15, 0], ArrowUp: [0, 5], ArrowDown: [0, -5] }[e.key]; if (k) { e.preventDefault(); vista(gy + k[0]*verso, ga + k[1]); } };
  canvas.style.touchAction = 'none'; canvas.tabIndex = 0; const ev = { pointerdown: giu, pointermove: muove, pointerup: via, pointercancel: via, keydown: tasti }; for (const k in ev) canvas.addEventListener(k, ev[k]);
  t0 = performance.now(); raf = requestAnimationFrame(passo);
  return { stile: vesti, vista, dove: () => ({ yaw: gy, altezza: ga }), pausa: p => { if (p === fermo) return; fermo = p; if (!p) t0 = performance.now() - tf*1000; }, istante: t => { fermo = true; tf = t; },
    chiudi: () => { vivo = false; cancelAnimationFrame(raf); for (const k in ev) canvas.removeEventListener(k, ev[k]); gl.getExtension('WEBGL_lose_context')?.loseContext(); } };
};
})();
