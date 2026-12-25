/* Vista 3D di Avidididadi: la figura continua l'esercizio e si gira col dito. Nessuna libreria esterna, serve WebGL2.
   const v = await apriAvatar3D(canvas, {nome:'squat', stile:'manichino', base:'3d/'});
   v.stile('muscoli')  v.vista(yaw, altezza)  v.pausa(true)  v.chiudi() */
(() => {
const VS_COMUNE = `#version 300 es
precision highp float;`;
const LUCE = `
uniform highp sampler2DShadow uOmbra; uniform mat3 uLb; uniform vec3 uC;
float ombra1(vec3 p, float bias){ vec3 d=uLb*(p-uC); vec3 q=vec3(d.xy/1.45*.5+.5, .5-(d.z+bias)/6.); if(any(lessThan(q.xy,vec2(0.)))||any(greaterThan(q.xy,vec2(1.))))return 1.;
  float r=0.; for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++) r+=texture(uOmbra, vec3(q.xy+vec2(i,j)*(1.6/1024.), q.z)); return r/9.; }`;
const S = {
corpo: [`${VS_COMUNE}
in vec3 p; in vec3 n; in vec2 uv; in vec3 col; uniform vec3 uCP,uCX,uCY,uCZ; uniform vec2 uF; uniform float uBordo; out vec3 vP,vN,vC; out vec2 vU;
void main(){ vec3 q=p-uCP; float w=dot(q,uCZ); q+=n*uBordo*w; vP=p; vN=n; vC=col; vU=uv; w=dot(q,uCZ); gl_Position=vec4(dot(q,uCX)*uF.x, dot(q,uCY)*uF.y, (w-3.)/7.*2.*w-w, w); }`,
`#version 300 es
precision highp float; in vec3 vP,vN,vC; in vec2 vU; out vec4 o; uniform sampler2D uPelle; uniform vec3 uCP,uKl,uRl; uniform float uBordo; ${LUCE}
void main(){ if(uBordo>0.){ o=vec4(.17,.17,.20,1.); return; }
  vec3 n=normalize(vN), vw=normalize(uCP-vP); float nv=dot(n,vw); if(nv<0.) n=normalize(n-1.02*nv*vw);
  float sh=ombra1(vP+n*.020,.022), d=max(0.,dot(n,uKl)*.86+.14)*(.42+.58*sh), up=.5+.5*n.y;
  float rim=pow(1.-max(0.,dot(n,vw)),3.)*max(0.,.35+.65*dot(n,uRl)), sp=pow(max(0.,dot(n,normalize(uKl+vw))),22.);
  vec3 c=pow(texture(uPelle,vU).rgb*vC,vec3(2.2));
  vec3 L=vec3(1.,.975,.95)*.78*d+mix(vec3(.40,.37,.42),vec3(.53,.55,.60),up);
  c=c*L+vec3(1.,.98,.96)*.050*sp*(.3+.7*sh)+vec3(.75,.82,1.)*.055*rim; o=vec4(pow(clamp(c,0.,1.),vec3(1./2.2)),1.); }`],
ombra: [`${VS_COMUNE}
in vec3 p; uniform mat3 uLb; uniform vec3 uC; void main(){ vec3 d=uLb*(p-uC); gl_Position=vec4(d.xy/1.45, -d.z/3., 1.); }`,
`#version 300 es
precision mediump float; void main(){}`],
fondo: [`${VS_COMUNE}
out vec2 s; void main(){ s=vec2(gl_VertexID==1?3.:-1., gl_VertexID==2?3.:-1.); gl_Position=vec4(s,.9999,1.); }`,
`#version 300 es
precision highp float; in vec2 s; out vec4 o; uniform vec3 uCP,uCX,uCY,uCZ; uniform vec2 uF; ${LUCE}
void main(){ vec3 c=pow(mix(vec3(226.,226.,230.),vec3(236.,236.,239.),.5-.5*s.y)/255.,vec3(2.2)); vec3 d=uCZ+uCX*s.x/uF.x+uCY*s.y/uF.y;
  if(d.y<-.001){ vec3 g=uCP-d*uCP.y/d.y; if(length(g-uC)<2.2){ float a=0.; for(int i=0;i<6;i++){ float t=float(i)*1.047; a+=ombra1(g+vec3(.03*cos(t),0.,.03*sin(t)),0.); } c*=1.-.24*(1.-a/6.); } }
  o=vec4(pow(c,vec3(1./2.2)),1.); }`]};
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
  return { ...h, pos, ip, uv, col, tr };
}

window.apriAvatar3D = async (canvas, { nome, stile = 'manichino', base = '3d/', yaw, altezza } = {}) => {
  const gl = canvas.getContext('webgl2', { antialias: true, alpha: false, powerPreference: 'low-power' }); if (!gl) throw Error('WebGL2 non disponibile');
  const D = await leggi(nome, base);
  const prog = ([a, b]) => { const p = gl.createProgram(); [[gl.VERTEX_SHADER, a], [gl.FRAGMENT_SHADER, b]].forEach(([t, s]) => { const h = gl.createShader(t); gl.shaderSource(h, s); gl.compileShader(h); if (!gl.getShaderParameter(h, gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(h)); gl.attachShader(p, h); });
    ['p', 'n', 'uv', 'col'].forEach((n, i) => gl.bindAttribLocation(p, i, n)); gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(p)); const u = {}; for (let i = gl.getProgramParameter(p, gl.ACTIVE_UNIFORMS) - 1; i >= 0; i--) { const n = gl.getActiveUniform(p, i).name; u[n] = gl.getUniformLocation(p, n); } return { p, u }; };
  const pc = prog(S.corpo), po = prog(S.ombra), pf = prog(S.fondo), V = D.vertici, P = D.punti;
  const vao = gl.createVertexArray(); gl.bindVertexArray(vao);
  const buf = (d, i, n, t, norm, uso) => { const b = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, b); gl.bufferData(gl.ARRAY_BUFFER, d, uso || gl.STATIC_DRAW); if (i.length) i.forEach((k, j) => { gl.enableVertexAttribArray(k); gl.vertexAttribPointer(k, 3, gl.FLOAT, false, 24, j*12); }); else { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i, n, t, norm, 0, 0); } return b; };
  const mosso = new Float32Array(V*6), bm = buf(mosso, [0, 1], 0, 0, false, gl.DYNAMIC_DRAW); const uv = new Float32Array(V*2); for (let i = 0; i < V*2; i++) uv[i] = D.uv[i]/32767; buf(uv, 2, 2, gl.FLOAT, false); buf(D.col, 3, 3, gl.UNSIGNED_BYTE, true);
  gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, D.tr, gl.STATIC_DRAW); gl.bindVertexArray(null); const vuoto = gl.createVertexArray();
  const LO = 1024, to = gl.createTexture(); gl.activeTexture(gl.TEXTURE1); gl.bindTexture(gl.TEXTURE_2D, to); gl.texStorage2D(gl.TEXTURE_2D, 1, gl.DEPTH_COMPONENT24, LO, LO);
  for (const [k, v] of [[gl.TEXTURE_COMPARE_MODE, gl.COMPARE_REF_TO_TEXTURE], [gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
  const fb = gl.createFramebuffer(); gl.bindFramebuffer(gl.FRAMEBUFFER, fb); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.TEXTURE_2D, to, 0); gl.drawBuffers([gl.NONE]); gl.readBuffer(gl.NONE); gl.bindFramebuffer(gl.FRAMEBUFFER, null);
  let tp = null; const vesti = async st => { const n = st === 'muscoli' ? nome + '_muscoli' : st, im = new Image(); im.src = await carica('pelle_' + n, `${base}pelle/${n}.js`); await im.decode(); const t = gl.createTexture(); gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, t); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGB, gl.RGB, gl.UNSIGNED_BYTE, im);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAX_LEVEL, 3); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    gl.generateMipmap(gl.TEXTURE_2D); const a = gl.getExtension('EXT_texture_filter_anisotropic'); if (a) gl.texParameteri(gl.TEXTURE_2D, a.TEXTURE_MAX_ANISOTROPY_EXT, 4); if (tp) gl.deleteTexture(tp); tp = t; };
  await vesti(stile);

  const punti = new Float32Array(P*3), nor = new Float32Array(P*3), T = D.istanti;
  const muovi = t => { // curva morbida tra gli istanti, poi normali dai triangoli
    const f = (t/D.durata % 1 + 1) % 1*T, i = Math.floor(f) % T, u = f - Math.floor(f), u2 = u*u, u3 = u2*u, w = [-.5*u3 + u2 - .5*u, 1.5*u3 - 2.5*u2 + 1, -1.5*u3 + 2*u2 + .5*u, .5*u3 - .5*u2], K = P*3, q = [-1, 0, 1, 2].map(d => (i + d + T) % T*K), a = D.pos;
    for (let j = 0; j < K; j++) punti[j] = a[q[0]+j]*w[0] + a[q[1]+j]*w[1] + a[q[2]+j]*w[2] + a[q[3]+j]*w[3];
    nor.fill(0); const r = D.tr, ip = D.ip;
    for (let j = 0; j < r.length; j += 3) { const A = ip[r[j]]*3, B = ip[r[j+1]]*3, C = ip[r[j+2]]*3, ax = punti[A], ay = punti[A+1], az = punti[A+2], bx = punti[B]-ax, by = punti[B+1]-ay, bz = punti[B+2]-az, cx = punti[C]-ax, cy = punti[C+1]-ay, cz = punti[C+2]-az, x = by*cz-bz*cy, y = bz*cx-bx*cz, z = bx*cy-by*cx;
      nor[A] += x; nor[A+1] += y; nor[A+2] += z; nor[B] += x; nor[B+1] += y; nor[B+2] += z; nor[C] += x; nor[C+1] += y; nor[C+2] += z; }
    for (let v = 0, o = 0; v < V; v++, o += 6) { const k = ip[v]*3, x = nor[k], y = nor[k+1], z = nor[k+2], l = 1/(Math.sqrt(x*x+y*y+z*z) || 1); mosso[o] = punti[k]; mosso[o+1] = punti[k+1]; mosso[o+2] = punti[k+2]; mosso[o+3] = x*l; mosso[o+4] = y*l; mosso[o+5] = z*l; }
    gl.bindBuffer(gl.ARRAY_BUFFER, bm); gl.bufferSubData(gl.ARRAY_BUFFER, 0, mosso); };

  let gy = yaw ?? D.yaw, ga = altezza ?? D.altezza, t0 = performance.now(), fermo = false, tf = 0, vivo = true, raf = 0;
  const disegna = () => {
    const dpr = Math.min(devicePixelRatio || 1, 2), w = Math.max(2, Math.round(canvas.clientWidth*dpr)), h = Math.max(2, Math.round(canvas.clientHeight*dpr)); if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h; }
    muovi(tf); const y = gy*Math.PI/180, e = ga*Math.PI/180, cd = [Math.sin(y)*Math.cos(e), Math.sin(e), Math.cos(y)*Math.cos(e)], CP = comb([D.centro, 1], [cd, 6.2]), CZ = cd.map(x => -x), CX = N(X(CZ, [0, 1, 0])), CY = X(CX, CZ);
    const kl = N(comb([CX, -.55], [CY, .75], [CZ, -.62])), rl = N(comb([CX, .75], [CY, .35], [CZ, .55])), LD = N([kl[0], Math.max(.62, kl[1]*1.5), kl[2]]), SX = N(X([0, 1, .01], LD)), SY = X(LD, SX), Lb = [SX[0], SY[0], LD[0], SX[1], SY[1], LD[1], SX[2], SY[2], LD[2]], zz = D.zoom*Math.min(1, w/h/1.25), F = [zz*6.2/1.02*h/w, zz*6.2/1.02];
    const uni = ({ p, u }) => { gl.useProgram(p); const s = (n, v) => u[n] && gl.uniform3fv(u[n], v); s('uCP', CP); s('uCX', CX); s('uCY', CY); s('uCZ', CZ); s('uKl', kl); s('uRl', rl); s('uC', D.centro); u.uF && gl.uniform2fv(u.uF, F); u.uLb && gl.uniformMatrix3fv(u.uLb, false, Lb); u.uPelle && gl.uniform1i(u.uPelle, 0); u.uOmbra && gl.uniform1i(u.uOmbra, 1); };
    const tri = () => gl.drawElements(gl.TRIANGLES, D.tr.length, gl.UNSIGNED_SHORT, 0);
    gl.enable(gl.DEPTH_TEST); gl.depthFunc(gl.LEQUAL); gl.activeTexture(gl.TEXTURE1); gl.bindTexture(gl.TEXTURE_2D, null);
    gl.bindFramebuffer(gl.FRAMEBUFFER, fb); gl.viewport(0, 0, LO, LO); gl.clear(gl.DEPTH_BUFFER_BIT); gl.disable(gl.CULL_FACE); uni(po); gl.bindVertexArray(vao); tri();
    gl.bindFramebuffer(gl.FRAMEBUFFER, null); gl.viewport(0, 0, w, h); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT); gl.bindTexture(gl.TEXTURE_2D, to); gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, tp);
    uni(pc); gl.uniform1f(pc.u.uBordo, 0); tri(); gl.enable(gl.CULL_FACE); gl.cullFace(gl.FRONT); gl.uniform1f(pc.u.uBordo, 1.1*dpr/(h*F[1])); tri(); gl.disable(gl.CULL_FACE);
    uni(pf); gl.bindVertexArray(vuoto); gl.drawArrays(gl.TRIANGLES, 0, 3); };
  const passo = ora => { if (!vivo) return; if (!fermo) tf = (ora - t0)/1000; disegna(); raf = requestAnimationFrame(passo); };

  // un dito: orizzontale gira, verticale alza o abbassa la camera. Resta dove la lasci
  const dita = new Map(); const giu = e => { dita.set(e.pointerId, [e.clientX, e.clientY]); try { canvas.setPointerCapture(e.pointerId); } catch {} };
  const via = e => dita.delete(e.pointerId);
  const vista = (a, b) => { gy = (a % 360 + 360) % 360; ga = Math.max(-4, Math.min(70, b)); canvas.dispatchEvent(new CustomEvent('vista', { detail: { yaw: gy, altezza: ga } })); };
  const muove = e => { const d = dita.get(e.pointerId); if (!d) return; const s = 300/Math.max(260, Math.min(canvas.clientWidth, 520)); if (dita.size === 1) vista(gy - (e.clientX - d[0])*s, ga + (e.clientY - d[1])*s*.5); dita.set(e.pointerId, [e.clientX, e.clientY]); };
  const tasti = e => { const k = { ArrowLeft: [15, 0], ArrowRight: [-15, 0], ArrowUp: [0, 5], ArrowDown: [0, -5] }[e.key]; if (k) { e.preventDefault(); vista(gy + k[0], ga + k[1]); } };
  canvas.style.touchAction = 'none'; canvas.tabIndex = 0; const ev = { pointerdown: giu, pointermove: muove, pointerup: via, pointercancel: via, keydown: tasti }; for (const k in ev) canvas.addEventListener(k, ev[k]);
  t0 = performance.now(); raf = requestAnimationFrame(passo);
  return { stile: vesti, vista, dove: () => ({ yaw: gy, altezza: ga }), pausa: p => { if (p === fermo) return; fermo = p; if (!p) t0 = performance.now() - tf*1000; }, istante: t => { fermo = true; tf = t; },
    chiudi: () => { vivo = false; cancelAnimationFrame(raf); for (const k in ev) canvas.removeEventListener(k, ev[k]); gl.getExtension('WEBGL_lose_context')?.loseContext(); } };
};
})();
