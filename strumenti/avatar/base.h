// Tiny cel-shading software renderer: flat triangles, ink lines, shadow map.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <stdint.h>
typedef struct {float x,y,z;} V;
static inline V v(float x,float y,float z){V r={x,y,z};return r;}
static inline V add(V a,V b){return v(a.x+b.x,a.y+b.y,a.z+b.z);}
static inline V sub(V a,V b){return v(a.x-b.x,a.y-b.y,a.z-b.z);}
static inline V mul(V a,float s){return v(a.x*s,a.y*s,a.z*s);}
static inline V had(V a,V b){return v(a.x*b.x,a.y*b.y,a.z*b.z);}
static inline float dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;}
static inline V cross(V a,V b){return v(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x);}
static inline float len(V a){return sqrtf(dot(a,a));}
static inline V nrm(V a){float l=len(a);return l>1e-9f?mul(a,1/l):v(0,1,0);}
static inline V mix(V a,V b,float t){return add(mul(a,1-t),mul(b,t));}
static inline float mixf(float a,float b,float t){return a+(b-a)*t;}
static inline float cl(float x,float a,float b){return x<a?a:x>b?b:x;}
static inline float ss(float a,float b,float x){x=cl((x-a)/(b-a),0,1);return x*x*(3-2*x);}
static inline uint32_t hs(uint32_t x){x^=x>>16;x*=0x7feb352d;x^=x>>15;x*=0x846ca68b;x^=x>>16;return x;}
static inline float h1(uint32_t i){return (hs(i*2654435761u+17)&0xffffff)/16777216.f;}
static inline float hr(uint32_t i,float a,float b){return a+(b-a)*h1(i);}
static V hex(uint32_t c){ // sRGB -> linear
  return v(powf(((c>>16)&255)/255.f,2.2f),powf(((c>>8)&255)/255.f,2.2f),powf((c&255)/255.f,2.2f));}

enum {MATTE=0,GLOSS=1,UNLIT=2,WATER=3,LEAF=4};
typedef struct {V p[3];V n;V col;float emi;uint8_t zone,cast,mat,ink;uint32_t obj;float uv[3][2];uint8_t part;int8_t lato;uint8_t lis;V vn[3];} Tri;
#define MAXT 900000
static Tri *T;static int NT,NST;
typedef struct {V o,x,y,z;} Xf;
static Xf X={{0,0,0},{1,0,0},{0,1,0},{0,0,1}};
static Xf stk[32];static int sp;
static uint32_t OBJ=1,JC=1;
static int Z=0,CAST=1,MAT=MATTE,INK=1;static float EMI=0,JIT=.05f;
static inline V xp(V p){return add(X.o,add(mul(X.x,p.x),add(mul(X.y,p.y),mul(X.z,p.z))));}
static void push(void){stk[sp++]=X;} static void pop(void){X=stk[--sp];}
static void tr(float x,float y,float z){X.o=xp(v(x,y,z));}
static void yaw(float a){V x=X.x,z=X.z;float c=cosf(a),s=sinf(a);X.z=add(mul(z,c),mul(x,s));X.x=sub(mul(x,c),mul(z,s));}
static void pit(float a){V y=X.y,z=X.z;float c=cosf(a),s=sinf(a);X.z=add(mul(z,c),mul(y,s));X.y=sub(mul(y,c),mul(z,s));}
static void rol(float a){V x=X.x,y=X.y;float c=cosf(a),s=sinf(a);X.x=add(mul(x,c),mul(y,s));X.y=sub(mul(y,c),mul(x,s));}
static void scl(float s){X.x=mul(X.x,s);X.y=mul(X.y,s);X.z=mul(X.z,s);}
static void obj(uint32_t seed){OBJ++;JC=seed*7919u+3;}
static void triw(V a,V b,V c,V col){
  if(NT>=MAXT)return; Tri*t=&T[NT++];t->p[0]=a;t->p[1]=b;t->p[2]=c;
  t->n=nrm(cross(sub(b,a),sub(c,a)));float j=1+JIT*(2*h1(JC++)-1);
  t->col=mul(col,j);t->emi=EMI;t->zone=Z;t->cast=CAST;t->mat=MAT;t->ink=INK;t->obj=OBJ;t->part=0;t->lis=0;}
static void tri(V a,V b,V c,V col){triw(xp(a),xp(b),xp(c),col);}
static void quad(V a,V b,V c,V d,V col){tri(a,b,c,col);tri(a,c,d,col);}
static void box(V c,V h,V col){OBJ++;
  V p[8];for(int i=0;i<8;i++)p[i]=v(c.x+(i&1?h.x:-h.x),c.y+(i&2?h.y:-h.y),c.z+(i&4?h.z:-h.z));
  static const int f[6][4]={{0,1,3,2},{4,5,7,6},{0,1,5,4},{2,3,7,6},{0,2,6,4},{1,3,7,5}};
  for(int i=0;i<6;i++)quad(p[f[i][0]],p[f[i][1]],p[f[i][2]],p[f[i][3]],col);}
static void gridq(V o,V du,V dv,int nu,int nv,V col){OBJ++;
  for(int j=0;j<nv;j++)for(int i=0;i<nu;i++){
    V a=add(o,add(mul(du,(float)i/nu),mul(dv,(float)j/nv)));V b=add(a,mul(du,1.f/nu)),d=add(a,mul(dv,1.f/nv)),c=add(b,mul(dv,1.f/nv));
    if((i+j)&1)quad(a,b,c,d,col);else quad(b,c,d,a,col);}}
static void basis(V d,V*u,V*w){V r=fabsf(d.y)<.9f?v(0,1,0):v(1,0,0);*u=nrm(cross(r,d));*w=cross(d,*u);}
static int LISCIO=0; // 1 = sfumature morbide (normali per vertice)
static inline V xd(V d){return nrm(add(mul(X.x,d.x),add(mul(X.y,d.y),mul(X.z,d.z))));}
static void norm3(V a,V b_,V c){if(LISCIO&&NT){Tri*t=&T[NT-1];t->lis=1;t->vn[0]=xd(a);t->vn[1]=xd(b_);t->vn[2]=xd(c);}}
static void limb(V a,V b,float ra,float rb,int n,V col){OBJ++;
  V d=nrm(sub(b,a)),u,w;basis(d,&u,&w);V A[16],B[16],p[16],q[16];
  for(int i=0;i<n;i++){float t=6.28318f*i/n,t2=t+3.14159f/n;p[i]=add(mul(u,cosf(t)),mul(w,sinf(t)));q[i]=add(mul(u,cosf(t2)),mul(w,sinf(t2)));A[i]=add(a,mul(p[i],ra));B[i]=add(b,mul(q[i],rb));}
  V m=mul(d,-1);for(int i=0;i<n;i++){int k=(i+1)%n;tri(A[i],A[k],B[i],col);norm3(p[i],p[k],q[i]);tri(A[k],B[k],B[i],col);norm3(p[k],q[k],q[i]);tri(a,A[i],A[k],col);norm3(m,p[i],p[k]);tri(b,B[i],B[k],col);norm3(d,q[i],q[k]);}}
static void cone(V a,float r,float h,int n,V col){OBJ++;
  for(int i=0;i<n;i++){float t=6.28318f*i/n,t2=6.28318f*(i+1)/n;
    V p=add(a,v(r*cosf(t),0,r*sinf(t))),q=add(a,v(r*cosf(t2),0,r*sinf(t2)));tri(p,q,add(a,v(0,h,0)),col);tri(p,q,a,mul(col,.6f));}}
static const float G=1.618034f;
static void ico(V c,V r,V col){OBJ++;
  static const int f[20][3]={{0,11,5},{0,5,1},{0,1,7},{0,7,10},{0,10,11},{1,5,9},{5,11,4},{11,10,2},{10,7,6},{7,1,8},{3,9,4},{3,4,2},{3,2,6},{3,6,8},{3,8,9},{4,9,5},{2,4,11},{6,2,10},{8,6,7},{9,8,1}};
  float q[12][3]={{-1,G,0},{1,G,0},{-1,-G,0},{1,-G,0},{0,-1,G},{0,1,G},{0,-1,-G},{0,1,-G},{G,0,-1},{G,0,1},{-G,0,-1},{-G,0,1}};
  V p[12];float k=1/sqrtf(1+G*G);for(int i=0;i<12;i++)p[i]=add(c,v(q[i][0]*k*r.x,q[i][1]*k*r.y,q[i][2]*k*r.z));
  for(int i=0;i<20;i++)tri(p[f[i][0]],p[f[i][1]],p[f[i][2]],col);}
static void octa(V c,float r,V col){V p[6]={{c.x+r,c.y,c.z},{c.x-r,c.y,c.z},{c.x,c.y+r,c.z},{c.x,c.y-r,c.z},{c.x,c.y,c.z+r},{c.x,c.y,c.z-r}};
  for(int i=0;i<8;i++)tri(p[i&1],p[2+((i>>1)&1)],p[4+((i>>2)&1)],col);}
// elliptic loft: centers c[], side s[], front f[] (already scaled)
static void loft(int m,V*c,V*s,V*f,int n,V*col){OBJ++;
  V R[12][16];for(int j=0;j<m;j++)for(int i=0;i<n;i++){float t=6.28318f*(i+.5f*(j&1))/n;R[j][i]=add(c[j],add(mul(s[j],cosf(t)),mul(f[j],sinf(t))));}
  for(int j=0;j<m-1;j++)for(int i=0;i<n;i++){int k=(i+1)%n;
    if(j&1){tri(R[j][i],R[j][k],R[j+1][k],col[j]);tri(R[j][i],R[j+1][i],R[j+1][k],col[j]);}
    else{tri(R[j][i],R[j][k],R[j+1][i],col[j]);tri(R[j][k],R[j+1][k],R[j+1][i],col[j]);}}
  for(int i=0;i<n;i++){int k=(i+1)%n;tri(c[0],R[0][i],R[0][k],col[0]);tri(c[m-1],R[m-1][i],R[m-1][k],col[m-2]);}}
static V ik(V a,V*c,float l1,float l2,V pole){V d=sub(*c,a);float L=len(d),mx=(l1+l2)*.998f;if(L>mx){*c=add(a,mul(d,mx/L));L=mx;}if(L<.05f)L=.05f;
  d=nrm(d);float x=(l1*l1-l2*l2+L*L)/(2*L);float h=sqrtf(fmaxf(0,l1*l1-x*x));V p=nrm(sub(pole,mul(d,dot(pole,d))));return add(a,add(mul(d,x),mul(p,h)));}
static void hashmark(float s){ // '#' of the app icon, in XY, width ~1*s, thick
  V w=hex(0xffffff);float k=.165f*s;
  for(int i=0;i<2;i++){float x=(i?.185f:-.185f)*s;OBJ++;V a=v(x-k*.62f,-.55f*s,0),b=v(x+k*.62f,.55f*s,0);float t=.05f*s,d=.045f*s;
    V p[8]={{a.x-t,a.y,-d},{a.x+t,a.y,-d},{b.x+t,b.y,-d},{b.x-t,b.y,-d},{a.x-t,a.y,d},{a.x+t,a.y,d},{b.x+t,b.y,d},{b.x-t,b.y,d}};
    quad(p[0],p[1],p[2],p[3],w);quad(p[4],p[5],p[6],p[7],w);quad(p[0],p[1],p[5],p[4],w);quad(p[2],p[3],p[7],p[6],w);quad(p[1],p[2],p[6],p[5],w);quad(p[0],p[3],p[7],p[4],w);}
  uint32_t o=OBJ;box(v(.03f*s,.185f*s,0),v(.47f*s,.052f*s,.047f*s),w);box(v(-.03f*s,-.185f*s,0),v(.47f*s,.052f*s,.047f*s),w);(void)o;}
static float vnoise(float x,float y){int ix=floorf(x),iy=floorf(y);float fx=x-ix,fy=y-iy;fx=fx*fx*(3-2*fx);fy=fy*fy*(3-2*fy);
  #define N(a,b) h1((uint32_t)(ix+a)*73856093u^(uint32_t)(iy+b)*19349663u)
  return mixf(mixf(N(0,0),N(1,0),fx),mixf(N(0,1),N(1,1),fx),fy);}
static inline float smin(float a,float b){return a<b?a:b;}
