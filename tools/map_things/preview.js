// The drawing board's quick preview (preview.py): instanced boxes, one shadowed light, in headless Chromium.
const fs = require('fs'), path = require('path');
const { chromium } = require('/opt/node22/lib/node_modules/playwright');
const [tmp, out] = process.argv.slice(2);
const W = 960, H = 640;
function page_code() {
  window.setup = (W, H) => {
    const c = document.createElement('canvas'); c.width = W; c.height = H; document.body.style.margin = 0; document.body.appendChild(c);
    const g = window.g = c.getContext('webgl2', { antialias: true, preserveDrawingBuffer: true });
    const sh = (v, f) => { const p = g.createProgram(); for (const [t, s] of [[g.VERTEX_SHADER, v], [g.FRAGMENT_SHADER, f]]) { const o = g.createShader(t); g.shaderSource(o, '#version 300 es\nprecision highp float;\n' + s); g.compileShader(o); if (!g.getShaderParameter(o, g.COMPILE_STATUS)) throw g.getShaderInfoLog(o); g.attachShader(p, o); } g.linkProgram(p); if (!g.getProgramParameter(p, g.LINK_STATUS)) throw g.getProgramInfoLog(p); return p; };
    const vs = `layout(location=0) in vec3 p; layout(location=1) in vec3 n; layout(location=2) in vec4 a; layout(location=3) in vec4 b; layout(location=4) in vec4 c; layout(location=5) in vec4 col; layout(location=6) in vec4 cu;
      uniform mat4 vp, lvp; uniform bool tri; out vec3 N, P; out vec4 C, L, Q;
      void main(){ vec4 q=vec4(p,1.); vec3 w; if(tri){ w=p; N=n; C=vec4(col.rgb,1.); Q=vec4(0.);} else { w=vec3(dot(a,q),dot(b,q),dot(c,q)); mat3 M=mat3(vec3(a.x,b.x,c.x),vec3(a.y,b.y,c.y),vec3(a.z,b.z,c.z)); N=vec3(0.); for(int i=0;i<3;i++) N+=M[i]/max(dot(M[i],M[i]),1e-9)*n[i]; C=col; Q=cu; }
      P=w; L=lvp*vec4(w,1.); gl_Position=vp*vec4(w,1.); }`;
    window.prog = sh(vs, `in vec3 N,P; in vec4 C,L,Q; uniform sampler2D sm; uniform vec3 sun, eye; uniform bool tri; uniform vec4 lp[4]; uniform vec3 lc[4]; out vec4 o;
      void main(){ vec3 n=tri?normalize(cross(dFdx(P),dFdy(P))):normalize(N); vec3 l=L.xyz/L.w*.5+.5; float s=0.; for(int i=-1;i<2;i++) for(int j=-1;j<2;j++) s+=texture(sm,l.xy+vec2(i,j)/2048.).r<l.z-.0025?0.:1.; s/=9.;
      vec3 k=vec3(.30,.33,.42)*(.7+.3*n.y)+max(dot(n,sun),0.)*s*vec3(1.05,1.,.95); for(int i=0;i<4;i++){ vec3 d=lp[i].xyz-P; float r=length(d); k+=lc[i]*max(dot(n,d/r),0.)*pow(max(0.,1.-r/lp[i].w),1.5); }
      vec3 v=C.rgb*k+C.rgb*Q.x; v=v/(1.+v*.35); float al=C.a+(C.a<1.?pow(1.-abs(dot(n,normalize(eye-P))),2.)*Q.w:0.); o=vec4(pow(v,vec3(1./2.2)),clamp(al,0.,1.)); }`);
    window.dep = sh(vs, `void main(){}`);
    const v = []; for (let ax = 0; ax < 3; ax++) for (const s of [-1, 1]) { const n = [0, 0, 0]; n[ax] = s; const u = (ax + 1) % 3, w = (ax + 2) % 3; for (const [i, j] of [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]) { const p = [0, 0, 0]; p[ax] = s / 2; p[u] = i / 2 * s; p[w] = j / 2; v.push(...p, ...n); } }
    window.cube = g.createBuffer(); g.bindBuffer(g.ARRAY_BUFFER, cube); g.bufferData(g.ARRAY_BUFFER, new Float32Array(v), g.STATIC_DRAW);
    window.stex = g.createTexture(); g.bindTexture(g.TEXTURE_2D, stex); g.texStorage2D(g.TEXTURE_2D, 1, g.DEPTH_COMPONENT32F, 2048, 2048); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_MIN_FILTER, g.NEAREST); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_MAG_FILTER, g.NEAREST);
    window.fb = g.createFramebuffer(); g.bindFramebuffer(g.FRAMEBUFFER, fb); g.framebufferTexture2D(g.FRAMEBUFFER, g.DEPTH_ATTACHMENT, g.TEXTURE_2D, stex, 0); g.drawBuffers([g.NONE]);
  };
  const mul = (a, b) => { const o = new Float32Array(16); for (let i = 0; i < 4; i++) for (let j = 0; j < 4; j++) for (let k = 0; k < 4; k++) o[j * 4 + i] += a[k * 4 + i] * b[j * 4 + k]; return o; };
  const sub = (a, b) => a.map((x, i) => x - b[i]), nor = a => { const n = Math.hypot(...a); return a.map(x => x / n); }, cro = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]], dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  const look = (e, t) => { const z = nor(sub(e, t)), x = nor(cro([0, 1, 1e-4], z)), y = cro(z, x); return new Float32Array([x[0], y[0], z[0], 0, x[1], y[1], z[1], 0, x[2], y[2], z[2], 0, -dot(x, e), -dot(y, e), -dot(z, e), 1]); };
  window.shoot = (job, S, C, R, W, H) => {
    const g = window.g, f32 = s => { const b = atob(s), a = new Uint8Array(b.length); for (let i = 0; i < b.length; i++) a[i] = b.charCodeAt(i); return new Float32Array(a.buffer); };
    const cam = job.cam, f = 1 / Math.tan(cam.fov * Math.PI / 360), n = .05, fa = 120;
    const vp = mul(new Float32Array([f * H / W, 0, 0, 0, 0, f, 0, 0, 0, 0, (fa + n) / (n - fa), -1, 0, 0, 2 * fa * n / (n - fa), 0]), look(cam.at, cam.to));
    const sun = nor([-.35, 1.1, .55]), r = 6.5, le = sun.map((x, i) => x * 20 + (i == 1 ? 1 : 0));
    const lvp = mul(new Float32Array([1 / r, 0, 0, 0, 0, 1 / r, 0, 0, 0, 0, -2 / 40, 0, 0, 0, -1, 1]), look(le, [0, 1, 0]));
    const bufs = {}; for (const [k, s] of [['S', S], ['C', C], ['R', R]]) { const b = f32(s); bufs[k] = [g.createBuffer(), b.length]; g.bindBuffer(g.ARRAY_BUFFER, bufs[k][0]); g.bufferData(g.ARRAY_BUFFER, b, g.STATIC_DRAW); }
    const boxes = (b) => { const N = b[1] / 20; if (!N) return; for (let i = 0; i < 7; i++) g.enableVertexAttribArray(i); g.bindBuffer(g.ARRAY_BUFFER, cube); g.vertexAttribPointer(0, 3, g.FLOAT, false, 24, 0); g.vertexAttribPointer(1, 3, g.FLOAT, false, 24, 12); g.vertexAttribDivisor(0, 0); g.vertexAttribDivisor(1, 0); g.bindBuffer(g.ARRAY_BUFFER, b[0]); for (let i = 0; i < 5; i++) { g.vertexAttribPointer(2 + i, 4, g.FLOAT, false, 80, i * 16); g.vertexAttribDivisor(2 + i, 1); } g.drawArraysInstanced(g.TRIANGLES, 0, 36, N); };
    const tris = (b) => { if (!b[1]) return; for (let i = 0; i < 7; i++) g.disableVertexAttribArray(i); g.enableVertexAttribArray(0); g.enableVertexAttribArray(5); g.bindBuffer(g.ARRAY_BUFFER, b[0]); g.vertexAttribPointer(0, 3, g.FLOAT, false, 24, 0); g.vertexAttribPointer(5, 3, g.FLOAT, false, 24, 12); g.vertexAttribDivisor(0, 0); g.vertexAttribDivisor(5, 0); g.drawArrays(g.TRIANGLES, 0, b[1] / 6); };
    g.enable(g.DEPTH_TEST);
    for (const pass of [0, 1]) {
      const p = pass ? prog : dep, U = k => g.getUniformLocation(p, k); g.useProgram(p); g.bindFramebuffer(g.FRAMEBUFFER, pass ? null : fb); g.viewport(0, 0, pass ? W : 2048, pass ? H : 2048); g.clearColor(.13, .15, .24, 1); g.clear(g.DEPTH_BUFFER_BIT | (pass ? g.COLOR_BUFFER_BIT : 0));
      g.uniformMatrix4fv(U('vp'), false, pass ? vp : lvp); if (pass) { g.uniformMatrix4fv(U('lvp'), false, lvp); g.uniform3fv(U('sun'), sun); g.uniform3fv(U('eye'), cam.at); g.bindTexture(g.TEXTURE_2D, stex); const lp = new Float32Array(16), lc = new Float32Array(12); job.lights.slice(0, 4).forEach((l, i) => { lp.set([...l.at, l.range], i * 4); const h = parseInt(l.color, 16); lc.set([h >> 16 & 255, h >> 8 & 255, h & 255].map(x => Math.pow(x / 255, 2.2) * l.energy), i * 3); }); g.uniform4fv(U('lp'), lp); g.uniform3fv(U('lc'), lc); } else g.bindTexture(g.TEXTURE_2D, null);
      g.uniform1i(U('tri'), 0); boxes(bufs.S); g.uniform1i(U('tri'), 1); tris(bufs.R);
      if (pass) { g.uniform1i(U('tri'), 0); g.enable(g.BLEND); g.blendFunc(g.SRC_ALPHA, g.ONE_MINUS_SRC_ALPHA); g.enable(g.CULL_FACE); boxes(bufs.C); g.disable(g.CULL_FACE); g.disable(g.BLEND); }
    }
    for (const k in bufs) g.deleteBuffer(bufs[k][0]); g.finish();
    return g.getError();
  };
}
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: W, height: H } }); p.on('pageerror', e => console.log(String(e)));
  await p.evaluate('(' + page_code + ')()'); await p.evaluate(([W, H]) => setup(W, H), [W, H]);
  for (const job of JSON.parse(fs.readFileSync(path.join(tmp, 'jobs.json')))) {
    const d = k => fs.readFileSync(path.join(tmp, job.name + '.' + k)).toString('base64');
    const e = await p.evaluate(([j, s, c, r, W, H]) => shoot(j, s, c, r, W, H), [job, d('solid'), d('clear'), d('tri'), W, H]); if (e) console.log(job.name, 'gl', e);
    await p.screenshot({ path: path.join(out, job.name + '.png') });
  }
  await b.close();
})();
