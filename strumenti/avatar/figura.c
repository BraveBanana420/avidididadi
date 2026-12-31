// Figura low poly di Avidididadi: scheletro + corpo a triangoli, disegnato via software.
// uso: ./figura esercizio.txt LARG ALT FPS [fotogramma] [stile] > fotogrammi.rgb
#include "base.h"
#define PI 3.14159265f
#define D2R .01745329f
// ---------- posa
enum{BACINO,BPITCH,BYAW,BROLL,SCHIENA,TORSIONE,LATERALE,TESTA,TESTAY,MONDO,TRONCO,ARCO,GOMITO,PIEDE,PIEDEP,PIEDEY,GINOCCHIO,PUGNO,CAM,CAMC,CAMA,PALMO,ANCA,SFERA,RESPIRO,SCAPOLE,CERCHIO,MOBILE,MOBILEG,PASSAGGIO,DITA,APRI,NP};
static const char*NM[NP]={"bacino","bacino_pitch","bacino_yaw","bacino_roll","schiena","torsione","laterale","testa","testa_yaw","mani_mondo","mani_tronco","mani_arco","gomiti","piedi","piedi_pitch","piedi_yaw","ginocchia","pugno","camera_yaw","camera_centro","camera_altezza","palmo","anca","mani_sfera","respiro","scapole","cerchio","mobile","mobile_giro","passaggio","dita","apri"};
static const int LAT[NP]={0,0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,1,1,0,0,0,1,1,1,0,1,1,0,0,0,1,1};
static const int MIR[NP]={0,0,0,0,0,0,0,0,0,1,1,1,1,1,0,1,1,0,0,0,0,1,0,1,0,0,0,0,0,0,1,0};
typedef struct{float t,e;float v[NP][2][3];}Key;static Key K[160];static int NK;static float DUR;static int HM=ARCO;static float ELAST;static float MORB;static char PROP[32]="";static int PRESA=0;static char MUS1[256],MUS2[256];static float GIRO[NP][2][3];static int FK[2]={0,0};static float CAMR=0,ZOOM=1,EQUI=0,VIVO=0;static int NCIC=1;
// attrezzi e macchine: ogni riga 'pezzo' e' una scatola, un tubo o un cavo, fermo oppure legato a una parte del corpo
enum{L_FERMO,L_MANI,L_MANO_DX,L_MANO_SX,L_STINCHI,L_PIEDI,L_BUSTO,L_MOBILE,L_GIN_DX,L_GIN_SX,L_CAV_DX,L_PRESA,L_TRAMANI,NL};static const char*LNOME[]={"fermo","mani","mano_dx","mano_sx","stinchi","piedi","busto","mobile","ginocchio_dx","ginocchio_sx","caviglia_dx","presa","tra_mani"};
typedef struct{int leg,tipo;float q[8];uint32_t col;}Pezzo;static Pezzo PZ[96];static int NPZ;
static int PGAMBA[2]={0,0}; // 1: il piede sta ad angolo retto con lo stinco, anche a gamba accavallata
static float GMAX=0; // gomiti_max: di quanti gradi al massimo il gomito va in fuori rispetto al davanti (0 = nessun limite)
static int ASSI=0; // 1: gomiti e mani appoggiate seguono il mondo e non il bacino che ruota
static void pezzo(char*s){char l[24],f[24],c[24]="ferro";int n=0;if(sscanf(s,"%23s %23s%n",l,f,&n)<2)return;Pezzo z;memset(&z,0,sizeof z);z.leg=-1;for(int i=0;i<NL;i++)if(!strcmp(l,LNOME[i]))z.leg=i;z.tipo=!strcmp(f,"scatola")?0:!strcmp(f,"tubo")?1:!strcmp(f,"cavo")?2:!strcmp(f,"palla")?3:!strcmp(f,"kettlebell")?4:!strcmp(f,"teso")?5:!strcmp(f,"fascia")?6:-1;
  char*w=s+n;for(int i=0;i<8;i++){char*e;float x=strtof(w,&e);if(e==w)break;z.q[i]=x;w=e;}sscanf(w,"%23s",c);z.col=!strcmp(c,"nero")?0x33333B:!strcmp(c,"rosso")?0xDC3540:!strcmp(c,"imbottito")?0x4A4A55:!strcmp(c,"legno")?0xB08A62:!strcmp(c,"blu")?0x4F7FB8:0x9AA0A8;
  if(z.leg<0||z.tipo<0||NPZ>=96){fprintf(stderr,"pezzo non valido: %s\n",s);return;}PZ[NPZ++]=z;}
static void load(const char*fn){FILE*f=fopen(fn,"r");if(!f){fprintf(stderr,"manca %s\n",fn);exit(1);}char ln[512];Key c;memset(&c,0,sizeof c);
  c.v[BACINO][0][1]=.97f;c.v[CAM][0][0]=35;c.v[CAMC][0][1]=.905f;c.v[CAMA][0][0]=6;for(int s=0;s<2;s++){float m=s?-1:1;c.v[GOMITO][s][0]=.5f*m;c.v[GOMITO][s][2]=-1;c.v[GINOCCHIO][s][0]=.15f*m;c.v[GINOCCHIO][s][2]=1;c.v[PIEDE][s][0]=.12f*m;c.v[PIEDE][s][1]=.09f;c.v[PIEDEY][s][0]=8*m;c.v[ARCO][s][0]=.30f*m;c.v[ARCO][s][1]=6;c.v[ARCO][s][2]=.56f;}
  while(fgets(ln,512,f)){char*p=strchr(ln,'#');if(p)*p=0;char n[64];int k;if(sscanf(ln,"%63s%n",n,&k)<1)continue;p=ln+k;
    if(!strcmp(n,"durata")){DUR=atof(p);continue;}if(!strcmp(n,"attrezzo")){sscanf(p,"%31s",PROP);continue;}if(!strcmp(n,"pezzo")){pezzo(p);continue;}if(!strcmp(n,"tre_d"))continue;if(!strncmp(n,"piede_gamba",11)){if(strcmp(n+11,"_sx"))PGAMBA[0]=1;if(strcmp(n+11,"_dx"))PGAMBA[1]=1;continue;}if(!strcmp(n,"gomiti_max")){GMAX=atof(p);continue;}if(!strcmp(n,"assi_mondo")){ASSI=atof(p);continue;}if(!strcmp(n,"camera_giro")){CAMR=atof(p);continue;}if(!strcmp(n,"giro")){char w[64];float g=360;int j=1;sscanf(p,"%63s %f",w,&g);int a=0,b=2,l=strlen(w);if(l>3&&!strcmp(w+l-3,"_dx")){b=1;w[l-3]=0;}else if(l>3&&!strcmp(w+l-3,"_sx")){a=1;w[l-3]=0;}for(int i=0;i<NP;i++)if(!strcmp(w,NM[i])){if(!LAT[i]){j=0;b=1;}for(int q=a;q<b;q++)GIRO[i][q][j]=g;}continue;}if(!strcmp(n,"muscoli")||!strcmp(n,"muscoli_secondari")){strncpy(n[7]?MUS2:MUS1,p,250);continue;}if(!strcmp(n,"presa")){char w[32]="";sscanf(p,"%31s",w);PRESA=!strcmp(w,"lati");continue;}if(!strcmp(n,"zoom")){ZOOM=atof(p);continue;}if(!strcmp(n,"equilibrio")){EQUI=atof(p);continue;}if(!strcmp(n,"vivo")){VIVO=atof(p);continue;}if(!strcmp(n,"elastico")){ELAST=atof(p);continue;}if(!strcmp(n,"morbido")){MORB=atof(p);continue;}
    if(!strcmp(n,"tempo")){if(NK)K[NK-1]=c;c.t=atof(p);c.e=0;char w[32];if(sscanf(p,"%*f %31s",w)==1&&!strcmp(w,"scatto"))c.e=1;NK++;continue;}
    int sd=-1,L=strlen(n);if(L>3&&!strcmp(n+L-3,"_dx")){sd=0;n[L-3]=0;}else if(L>3&&!strcmp(n+L-3,"_sx")){sd=1;n[L-3]=0;}
    int id=-1;for(int i=0;i<NP;i++)if(!strcmp(n,NM[i]))id=i;if(id<0){fprintf(stderr,"parametro sconosciuto: %s\n",n);exit(1);}
    float a[3]={0};sscanf(p,"%f %f %f",a,a+1,a+2);if(id==MONDO||id==TRONCO||id==ARCO||id==SFERA)HM=id;
    if(id==ANCA||id==CERCHIO)for(int s=0;s<2;s++)if(sd<0||s==sd)FK[s]=id==CERCHIO?2:1;for(int s=0;s<2;s++){if(sd>=0&&s!=sd)continue;for(int j=0;j<3;j++)c.v[id][s][j]=a[j];if(LAT[id]&&sd<0&&s&&MIR[id])c.v[id][s][0]*=-1;}}
  if(NK)K[NK-1]=c;fclose(f);}

// Movimento: curve morbide tra le pose, poi una molla per ogni parte (il busto segue il bacino, la testa segue il busto, le braccia arrivano per ultime)
static float slope(float d0,float d1,float h0,float h1_){if(d0*d1<=0)return 0;float w1=2*h1_+h0,w2=h1_+2*h0;return (w1+w2)/(w1/d0+w2/d1);}
static float curva(int p,int s,int j,float t){int i=0;while(i<NK-1&&K[i+1].t<=t)i++;
  #define KV(q) (K[((q)%NK+NK)%NK].v[p][s][j]+GIRO[p][s][j]*floorf((float)(q)/NK))
  #define KT(q) (K[((q)%NK+NK)%NK].t+DUR*floorf((float)(q)/NK))
  float h=KT(i+1)-KT(i),hp=KT(i)-KT(i-1),hn=KT(i+2)-KT(i+1);float d=(KV(i+1)-KV(i))/h,dp=(KV(i)-KV(i-1))/hp,dn=(KV(i+2)-KV(i+1))/hn;float m0=slope(dp,d,hp,h)*h,m1=slope(d,dn,h,hn)*h;
  float u=cl((t-KT(i))/h,0,1);if(K[i].e)u=1-powf(1-u,1.7f);float u2=u*u,u3=u2*u;return KV(i)*(2*u3-3*u2+1)+m0*(u3-2*u2+u)+KV(i+1)*(-2*u3+3*u2)+m1*(u3-u2);}
#define SUB 240
static Key*TAB;static int NTAB;static float ELAST=1;static float MORB=.10f;static void sfuma(float*a,int n,float sg){static float b[SUB*30];int r=lrintf(sg*SUB);if(r<1)return;for(int p=0;p<3;p++){double z=0;for(int i=-r;i<=r;i++)z+=a[((i%n)+n)%n];for(int i=0;i<n;i++){b[i]=z/(2*r+1);z+=a[(i+r+1)%n]-a[((i-r)%n+n)%n];}memcpy(a,b,n*4);}}
static void moto(void){NTAB=lrintf(DUR*SUB);TAB=calloc(NTAB,sizeof(Key));
  for(int p=0;p<NP;p++){float f=0,z=1;switch(p){case BACINO:case BPITCH:case BYAW:case BROLL:f=5.5f;z=.85f;break;case SCHIENA:case TORSIONE:case LATERALE:f=3.0f;z=.74f;break;case TESTA:case TESTAY:f=2.5f;z=.72f;break;case ARCO:case TRONCO:case ANCA:case SFERA:f=3.0f;z=.76f;break;case GOMITO:case GINOCCHIO:f=3;z=1;break;case RESPIRO:case SCAPOLE:f=2.5f;z=.9f;break;}
    for(int s=0;s<2;s++)for(int j=0;j<3;j++){static float cu_[SUB*30];for(int i=0;i<NTAB;i++)cu_[i]=curva(p,s,j,(float)i/SUB)-GIRO[p][s][j]*i/NTAB;sfuma(cu_,NTAB,MORB);if(f==0||ELAST<=0){for(int i=0;i<NTAB;i++)TAB[i].v[p][s][j]=cu_[i]+GIRO[p][s][j]*i/NTAB;continue;}
      float w=2*PI*f/ELAST,x=cu_[0],vel=0;for(int r=0;r<4;r++)for(int i=0;i<NTAB;i++){float g=cu_[i];for(int k=0;k<4;k++){float dt=1.f/SUB/4;vel+=dt*(w*w*(g-x)-2*z*w*vel);x+=vel*dt;}TAB[i].v[p][s][j]=x+GIRO[p][s][j]*i/NTAB;}}}
  for(int i=0;i<NTAB;i++){float q=2*PI*i/NTAB*roundf(DUR/2.8f<1?1:DUR/2.8f);TAB[i].v[SCHIENA][0][0]+=.9f*sinf(q);TAB[i].v[TESTA][0][0]-=.6f*sinf(q-.6f);if(VIVO>0){float w=2*PI*i/NTAB;TAB[i].v[BACINO][0][0]+=VIVO*.005f*sinf(w+.7f);TAB[i].v[BYAW][0][0]+=VIVO*.7f*sinf(w+2.1f);TAB[i].v[LATERALE][0][0]+=VIVO*.7f*sinf(w+.2f);TAB[i].v[TESTAY][0][0]+=VIVO*1.1f*sinf(w+3.4f);}}}
static Key pose(float t){float f=fmodf(t,DUR)*SUB;int i=(int)f%NTAB,n=(i+1)%NTAB;float u=f-floorf(f);Key r=TAB[i];for(int p=0;p<NP;p++)for(int s=0;s<2;s++)for(int j=0;j<3;j++)r.v[p][s][j]=mixf(TAB[i].v[p][s][j],TAB[n].v[p][s][j]+(n<i?GIRO[p][s][j]:0),u);return r;}
// ---------- colori
static V SK,SKD,NERO,NERO2,ROSSO,SUOLA,CAP,BARBA,FASCIA;
static void colori(void){SK=hex(0xDE9A72);SKD=hex(0xC9825C);NERO=hex(0x3A3A45);NERO2=hex(0x30303A);ROSSO=hex(0xDC3540);SUOLA=hex(0xC22A38);CAP=hex(0x5B3E30);BARBA=hex(0x8A5842);FASCIA=hex(0x393940);}
// ---------- superfici: ogni parte e' UNA maglia continua fatta di anelli
#define MR 160
#define MC 48
static int STILE=0; // 0 low poly, 1 pelle color carne, 2 mappa muscolare, 3 pelle grigia da manichino
#define SPA (STILE?.187f:.200f)
#define SPB (STILE?.018f:.034f)
#define VEST (STILE==1||STILE==3)
static V GP[MR][MC];static V GC[MR][MC];
static void maglia(int nr,int nc,int shift){OBJ++; // GP[anello][lato], GC colore per fascia
  for(int j=0;j<nr;j++)for(int i=0;i<nc;i++){int k=(i+1)%nc;V c=GC[j][i];if(shift?(j&1):((i+j)&1)){tri(GP[j][i],GP[j][k],GP[j+1][k],c);tri(GP[j][i],GP[j+1][i],GP[j+1][k],c);}else{tri(GP[j][i],GP[j][k],GP[j+1][i],c);tri(GP[j][k],GP[j+1][k],GP[j+1][i],c);}}}
static float GU[MR];
enum{P_NO,P_BRACCIO,P_GAMBA,P_BUSTO,P_TESTA,P_MANO,P_PIEDE,P_COLLO};
static V GN[MR][MC];static void normali(int nr,int nc){V c0=v(0,0,0);for(int j=0;j<=nr;j++){V m=v(0,0,0);for(int i=0;i<nc;i++)m=add(m,mul(GP[j][i],1.f/nc));for(int i=0;i<nc;i++){V a=sub(GP[j][(i+1)%nc],GP[j][(i+nc-1)%nc]),b=sub(GP[j<nr?j+1:j][i],GP[j?j-1:0][i]);V n=nrm(cross(a,b));if(dot(n,sub(GP[j][i],m))<0)n=mul(n,-1);GN[j][i]=n;}}(void)c0;}
static void liscia(int nr,int nc,int part,int lato){OBJ++;normali(nr,nc);float j0=JIT;JIT=0;int l0=LISCIO;LISCIO=1;for(int j=0;j<nr;j++)for(int i=0;i<nc;i++){int k=(i+1)%nc;float a0=360.f*(i+.5f)/nc,a1=a0+360.f/nc;V c=part?v(1,1,1):GC[j][i];
    tri(GP[j][i],GP[j][k],GP[j+1][i],c);norm3(GN[j][i],GN[j][k],GN[j+1][i]);Tri*t=&T[NT-1];t->uv[0][0]=GU[j];t->uv[0][1]=a0;t->uv[1][0]=GU[j];t->uv[1][1]=a1;t->uv[2][0]=GU[j+1];t->uv[2][1]=a0;t->part=part;t->lato=lato;
    tri(GP[j][k],GP[j+1][k],GP[j+1][i],c);norm3(GN[j][k],GN[j+1][k],GN[j+1][i]);t=&T[NT-1];t->uv[0][0]=GU[j];t->uv[0][1]=a1;t->uv[1][0]=GU[j+1];t->uv[1][1]=a1;t->uv[2][0]=GU[j+1];t->uv[2][1]=a0;t->part=part;t->lato=lato;}JIT=j0;LISCIO=l0;}
static void marca(int da,int part,int lato){for(int i=da;i<NT;i++){T[i].part=part;T[i].lato=lato;if(LISCIO&&!T[i].lis){V n=nrm(cross(sub(T[i].p[1],T[i].p[0]),sub(T[i].p[2],T[i].p[0])));T[i].lis=1;T[i].vn[0]=T[i].vn[1]=T[i].vn[2]=n;}for(int j=0;j<3;j++)T[i].uv[j][0]=T[i].uv[j][1]=0;}}
static float cat(float a,float b,float c,float d,float u){return b+.5f*u*(c-a+u*(2*a-5*b+4*c-d+u*(3*(b-c)+d-a)));}
static float ang(float a,float b){return fabsf(fmodf(a-b+540,360)-180);}
static float gau(float x,float s){x/=s;return expf(-x*x);}
// arto = due ossa e una sola pelle. s: 0 articolazione alta, 1 gomito/ginocchio, 2 polso/caviglia
typedef struct{float s,rs,rf,of;int c;}An;
// muscoli: posizione lungo l'arto, angolo (0 davanti, 90 fuori, 180 dietro, negativo = interno), lunghezza, larghezza, rilievo, quanto cresce quando l'articolazione si piega
typedef struct{float s,a,ls,la,h,fl;}Mu;
static float rilievo(const Mu*m,int n,float s,float a,float flex){float r=1;for(int i=0;i<n;i++){float d=s-m[i].s;float l=d>0?m[i].ls:m[i].ls*1.25f;r+=m[i].h*(1+m[i].fl*flex)*gau(d,l)*gau(ang(a,m[i].a),m[i].la);}return r;}
static const An ABS_[]={{-.215f,.002f,.002f,0,0},{-.195f,.032f,.032f,0,0},{-.14f,.051f,.053f,0,0},{-.05f,.062f,.067f,0,0},{.08f,.066f,.072f,0,0},{.28f,.061f,.068f,0,0},{.50f,.050f,.059f,0,0},{.70f,.047f,.054f,0,0},{.88f,.043f,.043f,0,0},{1.02f,.044f,.040f,0,0},{1.20f,.047f,.040f,0,0},{1.45f,.040f,.034f,0,0},{1.70f,.031f,.027f,0,0},{1.88f,.027f,.024f,0,0},{2.04f,.027f,.022f,0,0}};
static const An AGS[]={{-.20f,.002f,.002f,0,0},{-.17f,.043f,.045f,0,0},{-.10f,.074f,.078f,0,0},{.02f,.091f,.098f,0,0},{.18f,.100f,.107f,.002f,0},{.36f,.098f,.105f,.003f,0},{.54f,.085f,.093f,.004f,0},{.70f,.067f,.076f,.004f,0},{.85f,.056f,.063f,.003f,0},{1.0f,.051f,.057f,0,0},{1.12f,.052f,.054f,-.002f,0},{1.28f,.060f,.060f,-.006f,0},{1.46f,.054f,.055f,-.006f,0},{1.66f,.039f,.043f,-.003f,0},{1.84f,.031f,.036f,-.002f,0},{2.04f,.032f,.037f,0,0}};
static int LEGGERO=0;static An FINE[MR];static int raffina(const An*r,int n,int k){int m=0;for(int j=0;j<n-1;j++)for(int q=0;q<k;q++){const An*a=&r[j?j-1:0],*b=&r[j],*c=&r[j+1],*d=&r[j+2<n?j+2:n-1];float u=(float)q/k;An o;o.s=mixf(b->s,c->s,u);o.rs=fmaxf(.001f,cat(a->rs,b->rs,c->rs,d->rs,u));o.rf=fmaxf(.001f,cat(a->rf,b->rf,c->rf,d->rf,u));o.of=cat(a->of,b->of,c->of,d->of,u);o.c=0;FINE[m++]=o;}FINE[m++]=r[n-1];return m;}
static void arto(V A,V B,V C,V F0,float side,const An*r,int n,int nc,V*pal,V fine,float w,const Mu*mu,int nm,int banda){ if(STILE){int k_=LEGGERO?3:6;n=banda?raffina(AGS,16,k_):raffina(ABS_,15,k_);r=FINE;nc=LEGGERO?24:36;} // F0 = davanti dell'arto; fine = lato finale (per la torsione del polso)
  V d1=nrm(sub(B,A)),d2=nrm(sub(C,B));V N=nrm(cross(F0,d1));float l1=len(sub(B,A)),l2=len(sub(C,B));float flex=cl((1-dot(d1,d2))*.75f,0,1);
  float tw=0;if(len(fine)>.1f){V f2=nrm(cross(d2,N)),n2=nrm(sub(N,mul(d2,dot(N,d2))));V g=nrm(sub(fine,mul(d2,dot(fine,d2))));tw=atan2f(dot(g,f2),dot(g,n2));while(tw>PI/2)tw-=PI;while(tw<-PI/2)tw+=PI;}
  for(int j=0;j<n;j++){float s=r[j].s;V p,T_;if(fabsf(s-1)<w){float u=(s-1+w)/(2*w);V a=sub(B,mul(d1,w*l1)),c=add(B,mul(d2,w*l2));p=add(add(mul(a,(1-u)*(1-u)),mul(B,2*u*(1-u))),mul(c,u*u));T_=nrm(add(mul(sub(B,a),1-u),mul(sub(c,B),u)));}
    else if(s<1){p=add(A,mul(d1,s*l1));T_=d1;}else{p=add(B,mul(d2,(s-1)*l2));T_=d2;}
    V n_=nrm(sub(N,mul(T_,dot(N,T_)))),f=nrm(cross(T_,n_));if(dot(f,F0)<0&&s<1)f=mul(f,-1);float q=tw*ss(1.35f,1.92f,s);V n2=add(mul(n_,cosf(q)),mul(f,sinf(q))),f2=sub(mul(f,cosf(q)),mul(n_,sinf(q)));
    for(int i=0;i<nc;i++){float dg=360.f*(i+.5f)/nc,t=dg*D2R;float k=rilievo(mu,nm,STILE&&!banda&&s<.45f?s-.09f:s,dg*side,flex);GP[j][i]=add(p,add(mul(n2,r[j].rs*k*sinf(t)),mul(f2,r[j].rf*k*cosf(t)+r[j].of)));GU[j]=s;if(j&&!STILE){GC[j-1][i]=pal[r[j].c];if(banda&&j>=2&&r[j].s<.52f&&ang(360.f*(i+1)/nc,90*side)<19)GC[j-1][i]=ROSSO;}}}
  if(STILE)liscia(n-1,nc,banda?P_GAMBA:P_BRACCIO,side>0?1:-1);else maglia(n-1,nc,0);}
static const An ABR[]={{-.225f,.004f,.004f,0,0},{-.165f,.052f,.052f,0,0},{-.05f,.074f,.076f,0,0},{.10f,.074f,.078f,0,0},{.24f,.066f,.073f,0,0},{.36f,.056f,.066f,0,0},{.47f,.051f,.063f,0,0},{.58f,.050f,.061f,0,0},{.70f,.048f,.056f,0,0},{.82f,.046f,.049f,0,0},{.93f,.045f,.043f,0,0},{1.05f,.047f,.042f,0,0},{1.17f,.049f,.042f,0,0},{1.30f,.047f,.040f,0,0},{1.48f,.041f,.035f,0,0},{1.70f,.034f,.029f,0,0},{1.705f,.040f,.034f,0,1},{1.97f,.038f,.031f,0,1},{2.0f,.028f,.022f,0,1}};
static V BRC[12];static int PT[128][2],NPT;
#define PARTE(id) {if(NPT<128){PT[NPT][0]=id;PT[NPT++][1]=NT;}}
static const Mu MBR[]={{.10f,90,.17f,62,.16f,0},{.12f,0,.15f,40,.05f,0},{.60f,0,.15f,44,.24f,.75f},{.40f,152,.17f,34,.24f,-.2f},{.44f,-150,.19f,36,.20f,-.2f},{.80f,180,.09f,40,-.08f,0},{.56f,88,.16f,20,-.10f,0},{.56f,-88,.16f,20,-.10f,0},{1.15f,52,.17f,36,.24f,.2f},{1.20f,-62,.17f,38,.17f,0},{1.22f,150,.18f,34,.10f,0},{.98f,180,.05f,26,.10f,.6f}};
static const An AGA[]={{-.19f,.005f,.005f,0,0},{-.15f,.063f,.063f,0,0},{-.05f,.096f,.098f,0,0},{.12f,.107f,.109f,0,0},{.34f,.104f,.108f,.002f,0},{.50f,.102f,.107f,.003f,0},{.565f,.103f,.108f,.003f,1},{.57f,.080f,.086f,.004f,1},{.68f,.073f,.080f,.004f,2},{.79f,.066f,.073f,.003f,2},{.90f,.059f,.064f,.002f,2},{1.0f,.056f,.060f,0,2},{1.10f,.052f,.054f,0,2},{1.20f,.052f,.053f,-.004f,2},{1.31f,.051f,.052f,-.005f,2},{1.44f,.048f,.048f,-.005f,2},{1.60f,.041f,.043f,-.004f,2},{1.80f,.035f,.039f,-.002f,2},{2.0f,.036f,.040f,0,2}};
static const Mu MGA[]={{.62f,60,.20f,34,.13f,.3f},{.55f,0,.22f,26,.07f,.4f},{.83f,-42,.09f,28,.24f,.3f},{.77f,46,.10f,26,.12f,.3f},{.62f,150,.20f,32,.12f,0},{.62f,-150,.20f,32,.12f,0},{1.0f,0,.055f,26,.13f,.3f},{.92f,0,.04f,30,-.05f,0},{1.27f,-142,.14f,34,.42f,.1f},{1.23f,142,.13f,34,.34f,.1f},{1.24f,180,.10f,12,-.08f,0},{1.30f,34,.16f,24,.10f,0},{1.30f,-20,.18f,18,-.07f,0},{1.55f,115,.14f,34,.08f,0}};
// ---------- busto, collo e testa
// gluteo: una maglia sua che copre l'attacco dell'anca. Un volume tondo a meta' strada tra bacino e coscia, che si accorcia quando l'anca si piega;
// da ogni direzione guarda dove finiscono bacino e coscia (da = primo triangolo utile) e si raccorda con loro, poi ai bordi rientra sotto la pelle
static float glcoscia(float w){return .335f-.35f*ss(42,104,w)-.02f*gau(w,12);}
static float glbacino(float w){return .262f+.062f*sinf(cl(w/84,0,1)*PI)-.035f*gau(w,10);}
static float PIEGA=0;static float esce(V o,V d,int da,int a,float*margine){float m=0;for(int i=da;i<a;i++){Tri*t=&T[i];V e1=sub(t->p[1],t->p[0]),e2=sub(t->p[2],t->p[0]),h=cross(d,e2);float k=dot(e1,h);if(fabsf(k)<1e-12f)continue;k=1/k;V s=sub(o,t->p[0]);float u=k*dot(s,h);if(u<0||u>1)continue;V g=cross(s,e1);float w=k*dot(d,g);if(w<0||u+w>1)continue;float z=k*dot(e2,g);if(z>m&&z<.24f){m=z;float S=t->uv[0][0]+u*(t->uv[1][0]-t->uv[0][0])+w*(t->uv[2][0]-t->uv[0][0]),A=t->uv[0][1]+u*(t->uv[1][1]-t->uv[0][1])+w*(t->uv[2][1]-t->uv[0][1]),W=180-fabsf(fmodf(A+540,360)-180);*margine=t->part==P_BUSTO?fminf(glbacino(W)-S,(82-W)/260):fmaxf(.125f+.10f*PIEGA-.25f*ss(116,150,W)-S,fminf(glcoscia(W)-S,(94-W)/260));}}return m;}
#define GLR 32
#define GLC 48
static void gluteo(V H,V Kn,V P,V ps,V pf,float s,int b0,int b1,int c0,int c1){V d=nrm(sub(Kn,H)),bt=nrm(cross(ps,d));float fl=1-cl(-dot(bt,pf),0,1);
  V b=nrm(add(mul(pf,-1.15f),bt)),l0=nrm(cross(b,ps)),l=nrm(add(l0,mul(ps,(.22f-.12f*fl)*s))),x=nrm(cross(l,b));if(dot(x,ps)<0)x=mul(x,-1);
  V o=add(H,add(mul(b,0.0480f-.011f*fl),add(mul(ps,-0.0100f*s),mul(l0,-0.0120f*(1-fl)))));float rx=0.0860f-.004f*fl,rl=0.1180f*(1-0.140f*fl),rb=0.0760f*(1+.05f*fl);const float k=0.0750f;
  // a gamba piegata non e' una palla: il muscolo si stira in una fascia che gira l'angolo, dal bacino fin sotto la coscia
  float pg=ss(.12f,.75f,fl);V pu=nrm(cross(pf,ps)),dn=mul(ps,-.010f*s);V c0_=add(add(H,dn),add(mul(pf,-.036f),mul(pu,.060f))),c1_=add(add(H,dn),mul(b,.050f)),c2_=add(add(H,dn),add(mul(d,.150f),mul(bt,.012f)));
  PIEGA=pg;V FS[13];float FR[13];for(int q=0;q<13;q++){float t=q/12.f,m=1-t;FS[q]=add(add(mul(c0_,m*m),mul(c1_,2*m*t)),mul(c2_,t*t));FR[q]=.078f+.010f*sinf(PI*t)+.006f*t;}
  static float R[GLR+1][GLC],Q[GLR+1][GLC],Y[GLR+1][GLC],N[GLR+1][GLC],Z[GLR+1][GLC];V D[GLR+1][GLC];
  for(int j=0;j<=GLR;j++)for(int i=0;i<GLC;i++){float te=D2R*(114.f*j/GLR),f=2*PI*(i+.5f)/GLC;V u=add(mul(b,cosf(te)),mul(add(mul(x,cosf(f)),mul(l,sinf(f))),sinf(te)));D[j][i]=u;
    float a=dot(u,x)/rx,bb=dot(u,l)/rl,c=dot(u,b)/rb,e=1/sqrtf(a*a+bb*bb+c*c);if(pg>0){float E=0;for(int q=0;q<13;q++){V w_=sub(o,FS[q]);float B=dot(w_,u),C=dot(w_,w_)-FR[q]*FR[q],D_=B*B-C;if(D_>0)E=fmaxf(E,-B+sqrtf(D_));}e=mixf(e,E,pg);}float m0=-1,m1=-1,y0=esce(o,u,b0,b1,&m0),y1=esce(o,u,c0,c1,&m1),y=fmaxf(y0,y1);float mm=y0>y1?m0:m1;if(y<=0){y=e-.03f;mm=-1;}N[j][i]=mm;float M=ss(.004f,.085f,mm)*mixf(1,1-ss(52,106,te/D2R),pg);Y[j][i]=y;float h=fmaxf(k-fabsf(e-y),0)/k;Q[j][i]=(fmaxf(e,y)+h*h*k*.25f-y)*M;R[j][i]=y+Q[j][i];}
  // riempie la piega tra bacino e coscia: la pelle ci passa sopra tesa
  if(pg>0){static float W_[GLR+1][GLC];memcpy(W_,Y,sizeof W_);for(int z=0;z<26;z++){for(int j=0;j<=GLR;j++)for(int i=0;i<GLC;i++){float t=0;if(!j)for(int c=0;c<GLC;c++)t+=W_[1][c]/GLC;else t=(2*W_[j][i]+W_[j-1][i]+W_[j<GLR?j+1:j][i]+W_[j][(i+1)%GLC]+W_[j][(i+GLC-1)%GLC])/6;Z[j][i]=t;}memcpy(W_,Z,sizeof Z);}
    for(int j=0;j<=GLR;j++)for(int i=0;i<GLC;i++){float f=fmaxf(0,W_[j][i]+.004f-Y[j][i])*pg*ss(0,.06f,N[j][i])*(1-ss(80,108,114.f*j/GLR));if(f>Q[j][i]){Q[j][i]=f;R[j][i]=Y[j][i]+f;}}}
  for(int z=0;z<10;z++)for(int m=0;m<(z<5?4:2);m++){float(*A)[GLC]=m==0?R:m==1?Q:m==2?Y:N;for(int j=0;j<=GLR;j++)for(int i=0;i<GLC;i++){float t=0;if(!j)for(int c=0;c<GLC;c++)t+=A[1][c]/GLC;else t=(2*A[j][i]+A[j-1][i]+A[j<GLR?j+1:j][i]+A[j][(i+1)%GLC]+A[j][(i+GLC-1)%GLC])/6;Z[j][i]=t;}memcpy(A,Z,sizeof Z);}
  for(int m=0;m<2;m++){float(*A)[GLC]=m?Y:R;for(int j=0;j<5;j++){float t=0;for(int c=0;c<GLC;c++)t+=A[j][c]/GLC;for(int i=0;i<GLC;i++)A[j][i]=mixf(t,A[j][i],j/5.f);}}
  for(int j=0;j<=GLR;j++)for(int i=0;i<GLC;i++){float f_=Q[j][i],g=mixf(Y[j][i],R[j][i],ss(.001f,.016f,f_))-.0040f*(1-ss(0,.0060f,f_))-.05f*ss(.0f,.12f,-N[j][i])-.03f*ss(GLR-4,GLR,j);V p=add(o,mul(D[j][i],g));float m=dot(sub(p,P),ps)*s,w=.018f;if(m<w){float n=m<-w?0:(m+w)*(m+w)/(4*w);p=add(p,mul(ps,s*(n-m)));}{float y=p.y,q=.010f;if(y<q)p.y=y<-q?0:(y+q)*(y+q)/(4*q);} /* da sdraiati si schiaccia sul pavimento */GP[j][i]=p;GU[j]=.05f;}
  int t0=NT;liscia(GLR,GLC,P_GAMBA,s>0?1:-1);for(int i=t0;i<NT;i++)for(int j=0;j<3;j++){T[i].uv[j][0]=.05f;T[i].uv[j][1]=180;if(dot(T[i].vn[j],xd(sub(GP[(i-t0)/2/GLC][(i-t0)/2%GLC],o)))<0)T[i].vn[j]=mul(T[i].vn[j],-1);}}
static const float TOR[][3]={{0,.060f,.054f},{.05f,.130f,.100f},{.14f,.167f,.122f},{.25f,.165f,.113f},{.38f,.160f,.107f},{.52f,.168f,.112f},{.66f,.183f,.126f},{.77f,.189f,.122f},{.85f,.186f,.110f},{.905f,.158f,.094f},{.945f,.096f,.074f},{1,.062f,.058f}};
static const float TOS[][3]={{0,.055f,.050f},{.05f,.118f,.098f},{.14f,.152f,.120f},{.25f,.143f,.106f},{.38f,.133f,.098f},{.52f,.144f,.104f},{.66f,.164f,.119f},{.77f,.178f,.119f},{.86f,.184f,.108f},{.922f,.174f,.090f},{.958f,.130f,.080f},{1,.074f,.066f}};
// pettorale: una piastra larga e piena dalla clavicola alla piega bassa, non un rigonfiamento tondo. t altezza nel busto, x gradi dal centro
static float petto(float t,float x){float lo=.640f+.040f*ss(40,80,x),hi=.965f-.03f*ss(30,75,x);
  float b=ss(lo,lo+.125f,t)*(1-ss(.80f,hi,t)),a=(.30f+.70f*ss(1,17,x))*(1-ss(44,84,x));return 0.145f*b*a+0.055f*gau(t-.835f,.055f)*gau(x-32,26)-0.008f*gau(t-lo-.004f,.020f)*gau(x-34,30);}
static float ARIA=0;static void busto(V P,V pu,V ps,V pf,V Cc,V cu,V cs,V cf){int n=STILE?56:12,nc=STILE?(LEGGERO?32:44):14;V p0=sub(P,mul(pu,.075f)),p3=add(Cc,mul(cu,.105f));float L=len(sub(p3,p0));V p1=add(p0,mul(pu,L*.36f)),p2=sub(p3,mul(cu,L*.36f));
  for(int j=0;j<n;j++){float TX,TW,TZ;if(STILE){float x=j/5.f;int q=smin(10,x);float u=x-q;const float*a_=TOS[q?q-1:0],*b_=TOS[q],*c_=TOS[q+1],*d_=TOS[q+2<12?q+2:11];TX=mixf(b_[0],c_[0],u);TW=cat(a_[1],b_[1],c_[1],d_[1],u);TZ=cat(a_[2],b_[2],c_[2],d_[2],u);}else{TX=TOR[j][0];TW=TOR[j][1];TZ=TOR[j][2];}{float g=ARIA*gau(TX-.70f,.15f);TW*=1+.030f*g;TZ*=1+.075f*g;}GU[j]=TX;float t=TX,m=1-t;V p=add(add(mul(p0,m*m*m),mul(p1,3*m*m*t)),add(mul(p2,3*m*t*t),mul(p3,t*t*t)));float w=ss(.10f,.80f,t);V s=nrm(mix(ps,cs,w)),f=nrm(mix(pf,cf,w));
    for(int i=0;i<nc;i++){float a=360.f*(i+.5f)/nc,c=cosf(a*D2R),sn=sinf(a*D2R);float k=powf(powf(fabsf(c),2.5f)+powf(fabsf(sn),2.5f),-1/2.5f);float r=1+(STILE?petto(t,ang(a,0)):.20f*gau(t-.72f,.075f)*gau(ang(a,0)-32,22))-(STILE?.022f:.05f)*gau(t-.58f,.05f)*gau(ang(a,0),50)+.07f*gau(t-.62f,.14f)*gau(ang(a,180)-55,24)+.16f*gau(t-.10f,.09f)*gau(ang(a,180)-32,24);if(STILE){float x=ang(a,0),y=ang(a,180);r+=.045f*gau(x-15,9)*(gau(t-.615f,.032f)+gau(t-.508f,.034f)+gau(t-.402f,.034f))+.03f*gau(x-12,14)*gau(t-.24f,.08f)-.035f*gau(x,5)*ss(.33f,.42f,t)*ss(.90f,.80f,t)-.03f*gau(x-36,7)*gau(t-.47f,.16f)-.05f*gau(y,8)*gau(t-.52f,.25f)+.035f*gau(y-15,9)*gau(t-.36f,.12f)+.03f*gau(y-34,16)*gau(t-.76f,.07f);}
      GP[j][i]=add(p,add(mul(s,sn*k*TW*r),mul(f,c*k*TZ*r-.006f*t)));
      if(j<n-1&&!STILE){float am=360.f*(i+1)/nc,sd=smin(ang(am,90),ang(am,-90));float fr=ang(am,0);GC[j][i]=j<2?NERO:j==2?NERO2:j>9?SK:j>=8?NERO:(sd<20&&j<7?ROSSO:NERO);}}}
  if(STILE){liscia(n-1,nc,P_BUSTO,1);return;}maglia(n-1,nc,0);for(int i=0;i<nc;i++)tri(p0,GP[0][i],GP[0][(i+1)%nc],NERO);}
static void testa(void){ // manichino di legno: un uovo a facce larghe, capelli a blocco
  if(STILE){int n=30,nc=32;for(int j=0;j<=n;j++){float t=PI*cl((float)j/n,.004f,.996f),y=-cosf(t),r=powf(sinf(t),.66f);GU[j]=y;float jaw=ss(.15f,-1,y);for(int i=0;i<nc;i++){float a=360.f*(i+.5f)/nc,c=cosf(a*D2R),q=sinf(a*D2R);float w=.084f*(1-.22f*jaw),d=(c>0?.097f*(1-.12f*jaw):.103f*(1-.22f*jaw));float k=powf(powf(fabsf(c),2.3f)+powf(fabsf(q),2.3f),-1/2.3f);GP[j][i]=v(q*k*w*r,.119f*y+.012f,c*k*d*r+.018f*jaw);}}liscia(n,nc,P_TESTA,1);{int t0=NT;for(int i=0;i<nc;i++){tri(GP[n][0],GP[n][i],GP[n][(i+1)%nc],SK);tri(GP[0][0],GP[0][i],GP[0][(i+1)%nc],SK);}marca(t0,P_TESTA,1);for(int i=t0;i<NT;i++)for(int j=0;j<3;j++)T[i].uv[j][0]=(i-t0)%2?-1:1;}return;}
  static const float R[][4]={{-.108f,.036f,.038f,.022f},{-.082f,.060f,.064f,.012f},{-.036f,.077f,.086f,.004f},{.020f,.083f,.097f,0},{.070f,.080f,.093f,-.002f},{.104f,.057f,.066f,-.004f},{.121f,.022f,.028f,-.004f}};int n=7,nc=10;
  for(int j=0;j<n;j++)for(int i=0;i<nc;i++){float a=360.f*(i+.5f)/nc,c=cosf(a*D2R),s=sinf(a*D2R),az=ang(a,0);int cap=(j>=5)||(j==4)||(j>=2&&az>100);float h=cap?(j>=5?.020f:j==4?(az<60?.010f:.013f):.011f):0;
      float y=R[j][0]+(j>=5?.018f+.016f*(c>0?c:.0f):0);GP[j][i]=v(s*(R[j][1]+h),y,c*(R[j][2]+h)+R[j][3]+(j>=5?.006f:0));
      float am=ang(360.f*(i+1)/nc,0);if(j<n-1)GC[j][i]=(j>=4||(j>=2&&am>105))?CAP:SK;}
  maglia(n-1,nc,0);for(int i=0;i<nc;i++){tri(v(0,-.114f,.022f),GP[0][i],GP[0][(i+1)%nc],SK);tri(v(0,.147f,.0f),GP[n-1][i],GP[n-1][(i+1)%nc],CAP);}}
// ---------- mani e piedi
static void mano(V w,V d,V n,float side,float grip){int nt0=NT;V s=nrm(cross(d,n));n=nrm(cross(s,d));float g=grip*1.25f;
  static const float R[][3]={{-.012f,.026f,.021f},{.030f,.041f,.022f},{.078f,.042f,.019f}};V p=w,dd=d,nn=n;int nc=STILE?16:6;
  for(int j=0;j<6;j++){float rs,rf;if(j<3){p=add(w,mul(d,R[j][0]));rs=R[j][1];rf=R[j][2];}else{float q=g*(j-2)*.95f;dd=add(mul(d,cosf(q)),mul(n,-sinf(q)));nn=add(mul(n,cosf(q)),mul(d,sinf(q)));p=add(p,mul(dd,j==5?.026f:.036f));rs=j==3?.040f:j==4?.036f:.026f;rf=j==3?.016f:j==4?.014f:.009f;}
    for(int i=0;i<nc;i++){float t=2*PI*(i+.5f)/nc;GP[j][i]=add(p,add(mul(s,rs*sinf(t)),mul(nn,rf*cosf(t))));GC[j][i]=SK;}}
  maglia(5,nc,0);for(int i=0;i<nc;i++)tri(p,GP[5][i],GP[5][(i+1)%nc],SK);
  if(STILE){static V C6[6][16];memcpy(C6,(V[6][16]){0},sizeof C6);for(int j=0;j<6;j++)for(int i=0;i<16;i++)C6[j][i]=GP[j][i];NT=nt0;for(int j=0;j<=20;j++){float x=j/4.f;int q=smin(4,x);float u=x-q;for(int i=0;i<16;i++){V*a_=&C6[q?q-1:0][i],*b_=&C6[q][i],*c_=&C6[q+1][i],*d_=&C6[q+2<6?q+2:5][i];GP[j][i]=v(cat(a_->x,b_->x,c_->x,d_->x,u),cat(a_->y,b_->y,c_->y,d_->y,u),cat(a_->z,b_->z,c_->z,d_->z,u));}GU[j]=0;}liscia(20,16,P_MANO,1);for(int i=0;i<16;i++){tri(p,GP[20][i],GP[20][(i+1)%16],SK);norm3(dd,GN[20][i],GN[20][(i+1)%16]);}}
  V a=add(w,add(mul(d,.030f),mul(s,.034f*side))),b=add(a,add(mul(s,.026f*side*(1-grip)),add(mul(d,.036f),mul(n,-.020f*grip)))),e=add(b,add(mul(d,.026f),add(mul(n,-.018f*grip),mul(s,-.020f*side*grip))));limb(a,b,.015f,.013f,STILE?12:5,SK);limb(b,e,.013f,.008f,STILE?12:5,SK);if(STILE)marca(nt0,P_MANO,1);}
static void piede(V an,V d,V u,V gamba){V s=nrm(cross(u,d));u=nrm(cross(d,s));
  if(STILE){static const float Q[8][4]={{-.078f,.004f,.006f,.030f},{-.070f,.026f,.050f,0},{-.040f,.036f,.092f,0},{.000f,.037f,.104f,0},{.045f,.040f,.076f,0},{.100f,.046f,.050f,0},{.150f,.040f,.034f,0},{.180f,.006f,.010f,.006f}};int n=35,nc=24;
    for(int j=0;j<=n;j++){float x=j/5.f;int q=smin(6,x);float w=x-q;const float*a=Q[q?q-1:0],*b=Q[q],*c=Q[q+1],*e=Q[q+2<8?q+2:7];float z=mixf(b[0],c[0],w),rx=cat(a[1],b[1],c[1],e[1],w),h=cat(a[2],b[2],c[2],e[2],w),y0=mixf(b[3],c[3],w);GU[j]=z;
      for(int i=0;i<nc;i++){float t=2*PI*(i+.5f)/nc,co=cosf(t),si=sinf(t);float k=powf(powf(fabsf(co),2.6f)+powf(fabsf(si),2.6f),-1/2.6f);float yy=co*k;yy=yy>0?mixf(.45f,1,yy):mixf(.45f,0,-yy);GP[j][i]=add(an,add(mul(s,si*k*rx),add(mul(u,y0+yy*h-.09f),mul(d,z))));}}
    liscia(n,nc,P_PIEDE,1);int t0=NT;for(int i=0;i<nc;i++){tri(GP[0][0],GP[0][i],GP[0][(i+1)%nc],NERO2);tri(GP[n][0],GP[n][i],GP[n][(i+1)%nc],NERO2);}V g1=nrm(gamba);limb(add(an,mul(u,-.02f)),add(an,mul(g1,.05f)),.036f,.036f,16,NERO2);marca(t0,P_PIEDE,1);for(int i=t0;i<NT;i++)for(int j=0;j<3;j++)T[i].uv[j][1]=0;return;}static const float O[8][3]={{.026f,-.072f,.082f},{.036f,-.020f,.086f},{.044f,.075f,.046f},{.028f,.172f,.028f},{-.028f,.172f,.028f},{-.044f,.075f,.046f},{-.036f,-.020f,.086f},{-.026f,-.072f,.082f}};
  #define PF(x,y,z) add(an,add(mul(s,x),add(mul(u,(y)-.09f),mul(d,z))))
  for(int i=0;i<8;i++){float k=i>=2&&i<=5?.80f:.90f;GP[0][i]=PF(O[i][0]*1.04f,0,O[i][1]);GP[1][i]=PF(O[i][0]*1.08f,.024f,O[i][1]*1.02f);GP[2][i]=PF(O[i][0]*k,O[i][2],O[i][1]*(i==3||i==4?.90f:.95f));
    static const float Q[8][2]={{.6f,-.8f},{1,-.1f},{.8f,.6f},{.35f,1},{-.35f,1},{-.8f,.6f},{-1,-.1f},{-.6f,-.8f}};V g1=nrm(gamba);GP[3][i]=add(add(an,mul(g1,.045f)),add(mul(s,.043f*Q[i][0]),mul(nrm(sub(d,mul(g1,dot(d,g1)))),.045f*Q[i][1])));GC[0][i]=ROSSO;GC[1][i]=NERO2;GC[2][i]=NERO2;}
  maglia(3,8,0);V m=PF(0,0,.05f);for(int i=0;i<8;i++)tri(m,GP[0][i],GP[0][(i+1)%8],SUOLA);m=add(an,mul(nrm(gamba),.045f));for(int i=0;i<8;i++)tri(m,GP[3][i],GP[3][(i+1)%8],NERO2);}
#define KBR .092f
#define KBD .160f
static void kettlebell(V p,V d,V lato){float jt=JIT;if(STILE)JIT=0;d=nrm(d);V u=nrm(sub(lato,mul(d,dot(lato,d)))),w=cross(d,u);V k=hex(0x3C3C46),r=hex(0xDC3540);
  #define KP(a,b,c_) add(p,add(mul(u,a),add(mul(d,b),mul(w,c_))))
  V a[6]={KP(.050f,.090f,0),KP(.062f,.030f,0),KP(.034f,.0f,0),KP(-.034f,.0f,0),KP(-.062f,.030f,0),KP(-.050f,.090f,0)};for(int i=0;i<5;i++)limb(a[i],a[i+1],.015f,.015f,STILE?12:6,k);
  int nc=STILE?32:12,n=STILE?24:8;for(int j=0;j<=n;j++)for(int i=0;i<nc;i++){float t=PI*cl((float)j/n,.02f,.98f),q=2*PI*(i+.5f)/nc;GP[j][i]=KP(KBR*sinf(t)*cosf(q),KBD-KBR*cosf(t),KBR*sinf(t)*sinf(q));GC[j][i]=(j>=n*3/8&&j<n*5/8)?r:k;}if(STILE)liscia(n,nc,P_NO,1);else maglia(n,nc,0);JIT=jt;}
static void sfera(V o,float r,V c){float jt=JIT;JIT=0;int nc=32,n=24;for(int j=0;j<=n;j++)for(int i=0;i<nc;i++){float t=PI*cl((float)j/n,.02f,.98f),q=2*PI*(i+.5f)/nc;GP[j][i]=add(o,v(r*sinf(t)*cosf(q),-r*cosf(t),r*sinf(t)*sinf(q)));GC[j][i]=c;}if(STILE)liscia(n,nc,P_NO,1);else maglia(n,nc,0);JIT=jt;}
// ---------- collisioni: capsule per gambe e busto
typedef struct{V a,b;float r;const char*n;}Cap;static Cap CAPS[14];static int NCAP;static float PEN[6];static char PENN[6][24];
static float dcap(V p,Cap*c,V*n){V ab=sub(c->b,c->a);float t=cl(dot(sub(p,c->a),ab)/dot(ab,ab),0,1);V q=sub(p,add(c->a,mul(ab,t)));float l=len(q);*n=l>1e-5f?mul(q,1/l):v(0,1,0);return l-c->r;}
static void segna(int k,float p,const char*n){if(p>PEN[k]){PEN[k]=p;snprintf(PENN[k],24,"%s",n);}}
// pezzi che si muovono (manubri, sbarre, cavi) contro gambe, busto e testa
static void tocca(V a,V b,float r,int k){for(int i=0;i<=16;i++)for(int c=0;c<NCAP;c++){V n;float g=dcap(mix(a,b,i/16.f),&CAPS[c],&n)-r;if(g<0){char s[24];snprintf(s,24,"pezzo %d, %s",k+1,CAPS[c].n);segna(5,-g,s);}}}
static V rotX(V a,float t){float c=cosf(t),s=sinf(t);return v(a.x,a.y*c-a.z*s,a.y*s+a.z*c);}
static V rotY(V a,float t){float c=cosf(t),s=sinf(t);return v(a.x*c+a.z*s,a.y,-a.x*s+a.z*c);}
static V rotZ(V a,float t){float c=cosf(t),s=sinf(t);return v(a.x*c-a.y*s,a.x*s+a.y*c,a.z);}
static V vv(float*a){return v(a[0],a[1],a[2]);}
#define BR1 .300f
#define BR2 .262f
#define GA .440f
static V TRK[2],BAR;static float SPINTA,QUOTA;static V PIV,KD={0,-1,0};static V*KDT;static float ADESSO;static int REG=0;
#define KLP .165f

static void corpo(Key*k){
  #define A1(p) (k->v[p][0][0]*D2R)
  #define RP(q) rotY(rotX(rotZ(q,A1(BROLL)),A1(BPITCH)),A1(BYAW))
  V P=vv(k->v[BACINO][0]),pu=RP(v(0,1,0)),ps=RP(v(1,0,0)),pf=RP(v(0,0,1));
  #define RC(q) RP(rotX(rotZ(rotY(q,A1(TORSIONE)),A1(LATERALE)),A1(SCHIENA)))
  V cu=RC(v(0,1,0)),cs=RC(v(1,0,0)),cf=RC(v(0,0,1));V mid=RP(rotX(v(0,1,0),A1(SCHIENA)*.35f));V C0=add(P,add(mul(pu,.14f),add(mul(mid,.14f),mul(cu,.215f))));
  ARIA=k->v[RESPIRO][0][0];V by=rotY(v(0,0,1),A1(BYAW)),bx=rotY(v(1,0,0),A1(BYAW));if(ASSI){by=v(0,0,1);bx=v(1,0,0);}
  // gambe prima: servono alle collisioni
  V H[2],Kn[2],An_[2],gp[2],pd[2],pq[2];for(int i=0;i<2;i++){float s=i?-1:1;H[i]=add(P,mul(ps,.094f*s));An_[i]=vv(k->v[PIEDE][i]);gp[i]=vv(k->v[GINOCCHIO][i]);
    if(FK[i]){float F=k->v[ANCA][i][0]*D2R,A=k->v[ANCA][i][1]*D2R,G=k->v[ANCA][i][2]*D2R;V d=add(mul(add(mul(pu,-cosf(F)),mul(pf,sinf(F))),cosf(A)),mul(ps,sinf(A)*s)),b=mul(add(mul(pu,sinf(F)),mul(pf,cosf(F))),-1),st;if(FK[i]==2){ // cerchio dell'anca: la coscia gira su un cono con l'asse verso fuori e in basso
        float f=k->v[CERCHIO][i][1]*D2R,ax=k->v[CERCHIO][i][0]*D2R,am=k->v[CERCHIO][i][2]*D2R;V gi=v(0,-1,0),fu=mul(bx,s);V asse=add(mul(gi,cosf(ax)),mul(fu,sinf(ax))),sotto=add(mul(gi,sinf(ax)),mul(fu,-cosf(ax)));
        d=add(mul(asse,cosf(am)),mul(add(mul(sotto,cosf(f)),mul(by,-sinf(f))),sinf(am))); // 0 = sotto l'anca, 90 = dietro, 180 = in alto di lato, 270 = davanti
        float e=(22+4.5f*cosf(f)+13*sinf(f)-8*cosf(2*f))*D2R; // la tibia resta rivolta indietro e un po' in alto: il piede non scende mai sotto il ginocchio
        V w=sub(mul(by,-cosf(e)),mul(gi,sinf(e)));b=nrm(sub(w,mul(d,dot(w,d))));G=acosf(cl(dot(w,d),-.80f,1));}
      st=add(mul(d,cosf(G)),mul(b,sinf(G)));
      {float a=-k->v[APRI][i][0]*D2R*s;if(a!=0){V u=nrm(add(d,st));float c=cosf(a),e=sinf(a);b=add(add(mul(b,c),mul(cross(u,b),e)),mul(u,dot(u,b)*(1-c)));d=add(add(mul(d,c),mul(cross(u,d),e)),mul(u,dot(u,d)*(1-c)));st=add(mul(d,cosf(G)),mul(b,sinf(G)));}} // apri: il ginocchio ruota in fuori e la caviglia resta dov'e'
      Kn[i]=add(H[i],mul(d,GA));An_[i]=add(Kn[i],mul(st,GA));gp[i]=mul(b,-1);
      V fr=add(mul(b,-cosf(G)),mul(d,sinf(G)));float q=k->v[PIEDEP][i][0]*D2R;pd[i]=add(mul(fr,cosf(q)),mul(st,sinf(q)));pq[i]=add(mul(st,-cosf(q)),mul(fr,sinf(q)));continue;}
    {float fp=k->v[PIEDEP][i][0]*D2R,fy=k->v[PIEDEY][i][0]*D2R;pd[i]=rotY(rotX(v(0,0,1),fp),fy);pq[i]=rotY(rotX(v(0,1,0),fp),fy);}
    { // una gamba quasi distesa si distende davvero: sotto i 40 gradi di flessione il ginocchio si raddrizza, accorciando appena le ossa (3% al massimo)
      float L=len(sub(An_[i],H[i])),gl=GA;if(L<2*GA){float fl=2*acosf(cl(L/(2*GA),-1,1))/D2R;if(fl<40){float s=cl((fl-15)/25,0,1);s=s*s*(3-2*s);gl=L*.5f/cosf(fl*(.42f+.58f*s)*.5f*D2R);}}
      Kn[i]=ik(H[i],&An_[i],gl,gl,gp[i]);}
    if(len(sub(An_[i],vv(k->v[PIEDE][i])))>.004f)segna(3,len(sub(An_[i],vv(k->v[PIEDE][i]))),"piede staccato");
    if(PGAMBA[i]){V st=nrm(sub(An_[i],Kn[i])),co=nrm(sub(Kn[i],H[i])),fr=nrm(sub(co,mul(st,dot(co,st))));float q=k->v[PIEDEP][i][0]*D2R;pd[i]=add(mul(fr,cosf(q)),mul(st,sinf(q)));pq[i]=add(mul(st,-cosf(q)),mul(fr,sinf(q)));}}
  NCAP=0;for(int i=0;i<2;i++){CAPS[NCAP++]=(Cap){H[i],Kn[i],.082f,"coscia"};CAPS[NCAP++]=(Cap){Kn[i],An_[i],.058f,"stinco"};CAPS[NCAP++]=(Cap){An_[i],add(An_[i],add(mul(pd[i],.12f),mul(pq[i],-.03f))),.05f,"piede"};}
  CAPS[NCAP++]=(Cap){add(P,mul(pu,.02f)),add(P,mul(pu,.10f)),.125f,"bacino"};CAPS[NCAP++]=(Cap){add(P,mul(pu,.22f)),sub(C0,mul(cu,.12f)),.108f,"busto"};
  // mani: posizione voluta
  V sf[2];V h[2];for(int i=0;i<2;i++){float s=i?-1:1;float*q=k->v[HM][i];V S=add(C0,sub(mul(cs,SPA*s),mul(cu,SPB)));if(HM==MONDO)h[i]=vv(q);else if(HM==SFERA){float a=q[0]*D2R,e=q[1]*D2R;V o=add(mul(by,cosf(a)),mul(bx,sinf(a)));h[i]=add(S,mul(add(mul(o,sinf(e)),v(0,-cosf(e),0)),q[2]));sf[i]=mul(add(mul(o,cosf(e)),v(0,sinf(e),0)),-1);}else if(HM==TRONCO)h[i]=add(C0,add(mul(cs,q[0]),add(mul(cu,q[1]),mul(cf,q[2]))));else{float a=q[1]*D2R;h[i]=add(S,add(mul(by,sinf(a)*q[2]),v(0,-cosf(a)*q[2],0)));h[i]=add(h[i],mul(bx,q[0]-dot(sub(h[i],C0),bx)));}}
  V h0[2]={h[0],h[1]};int kb=!strcmp(PROP,"kettlebell");V kd=v(0,-1,0),hm=v(0,0,0);
  for(int it=0;it<14;it++){ // attrezzo e mani vengono spinti fuori dal corpo
    V fd=v(0,0,0);hm=v(0,0,0);for(int i=0;i<2;i++){V S=add(C0,sub(mul(cs,(i?-SPA:SPA)),mul(cu,SPB)));fd=add(fd,nrm(sub(h[i],S)));hm=add(hm,mul(h[i],.5f));}
    kd=KD;V kc=add(hm,add(mul(nrm(fd),.070f),mul(kd,KBD)));if(REG)break;if(!kb&&HM==MONDO)break;
    V push_=v(0,0,0);float mx=0;for(int c=0;c<NCAP;c++){V n;if(kb){float g=dcap(kc,&CAPS[c],&n)-KBR-.006f;if(g<0){push_=add(push_,mul(n,-g));mx=fmaxf(mx,-g);}}}
    if(mx>0)for(int i=0;i<2;i++)h[i]=add(h[i],mul(push_,.75f));
    if(kb&&it==13)for(int c=0;c<NCAP;c++){V n;float g=dcap(kc,&CAPS[c],&n)-KBR;if(g<0)segna(0,-g,CAPS[c].n);}
    for(int i=0;i<2;i++)for(int c=0;c<NCAP;c++){V n;float g=dcap(h[i],&CAPS[c],&n)-.026f;if(g<0&&it<13)h[i]=add(h[i],mul(n,-g*.8f));if(g<0&&it==13)segna(1,-g,CAPS[c].n);}}
  SPINTA=0;for(int i=0;i<2&&kb;i++)SPINTA=fmaxf(SPINTA,len(sub(h[i],h0[i])));QUOTA=hm.y+kd.y*KBD;
  // braccia
  V S[2],E[2],pol[2];for(int i=0;i<2;i++){float s=i?-1:1;V S0=add(C0,sub(mul(cs,SPA*s),mul(cu,SPB)));V d=sub(h[i],S0);float l=len(d);d=mul(d,1/l);float ext=ss(.38f,.56f,l); // la spalla accompagna il braccio
    float up=dot(d,cu),fr=dot(d,cf);S[i]=add(S0,add(mul(cu,.045f*fmaxf(0,up+.15f)),mul(cf,.032f*fr*ext)));S[i]=add(S[i],add(mul(cu,k->v[SCAPOLE][i][0]+.010f*ARIA),mul(cf,k->v[SCAPOLE][i][1])));if(HM==ARCO||HM==SFERA)h[i]=add(h[i],sub(S[i],S0));V po=add(mul(bx,k->v[GOMITO][i][0]),add(v(0,k->v[GOMITO][i][1],0),mul(by,k->v[GOMITO][i][2])));if(HM==SFERA){float q=cosf(k->v[SFERA][i][1]*D2R*.5f);po=add(sf[i],mul(by,-.9f*q*q));}
    if(GMAX>0){V u=nrm(sub(h[i],S[i])),L=mul(cs,s),lp=sub(L,mul(u,dot(L,u))),pp=nrm(sub(po,mul(u,dot(po,u))));float ll=len(lp),sm=sinf(GMAX*D2R);if(ll>1e-3f&&dot(pp,L)>sm){ // troppo in fuori: il gomito gira attorno alla linea spalla-mano, verso il basso
        V lh=mul(lp,1/ll),w=cross(u,lh);float a=sm/ll,f=dot(pp,w),g=dot(add(mul(cu,-1),mul(cf,-.3f)),w);if((fabsf(f)>.3f?f:g)<0)w=mul(w,-1);po=add(mul(lh,a),mul(w,sqrtf(1-a*a)));}}
    for(int it=0;it<10;it++){E[i]=ik(S[i],&h[i],BR1,BR2,po);int ok=1;for(int c=6;c<NCAP;c++)for(int q=0;q<3;q++){V nn;float g=dcap(q==0?E[i]:mix(E[i],h[i],q*.33f),&CAPS[c],&nn)-.046f;if(g<0){po=add(nrm(po),mul(add(nn,mul(cs,.5f*s)),fminf(.5f,-g*9)));ok=0;}}if(ok)break;}
    V dd=nrm(sub(h[i],S[i]));pol[i]=nrm(sub(po,mul(dd,dot(po,dd))));V n;for(int c=6;c<NCAP;c++){V m=mix(E[i],h[i],.5f);float g=dcap(m,&CAPS[c],&n)-.036f;if(g<0)segna(2,-g,CAPS[c].n);g=dcap(E[i],&CAPS[c],&n)-.040f;if(g<0)segna(2,-g,CAPS[c].n);}}
  V pl[2]={{0}};if(kb&&PRESA)for(int it=0;it<5;it++){V u=nrm(sub(cs,mul(kd,dot(cs,kd)))),g_[2],m=v(0,0,0);for(int i=0;i<2;i++){float s=i?-1:1;V fd=nrm(sub(h[i],E[i]));pl[i]=nrm(sub(mul(u,-s),mul(fd,dot(mul(u,-s),fd))));g_[i]=add(h[i],add(mul(fd,.086f),mul(pl[i],.032f)));m=add(m,mul(g_[i],.5f));}
    for(int i=0;i<2;i++){float s=i?-1:1;h[i]=add(h[i],sub(add(m,mul(u,.060f*s)),g_[i]));V dd=nrm(sub(h[i],S[i]));V po=pol[i];E[i]=ik(S[i],&h[i],BR1,BR2,po);pol[i]=nrm(sub(po,mul(dd,dot(po,dd))));}}
  if(getenv("GINOCCHIO")&&!REG)fprintf(stderr,"%.3f %.3f %.3f\n",Kn[0].x,Kn[0].y,Kn[0].z);
  TRK[0]=h[0];TRK[1]=E[0];for(int i=0;i<2;i++){BRC[i*3]=S[i];BRC[i*3+1]=E[i];BRC[i*3+2]=h[i];BRC[6+i*3]=H[i];BRC[7+i*3]=Kn[i];BRC[8+i*3]=An_[i];}{V c=v(0,0,0);float m=0;
  #define MS(q,w) {c=add(c,mul(q,w));m+=w;}
  MS(add(P,mul(pu,.02f)),.14f)MS(mix(P,C0,.62f),.36f)MS(add(C0,mul(cu,.25f)),.08f)for(int i=0;i<2;i++){MS(mix(H[i],Kn[i],.43f),.10f)MS(mix(Kn[i],An_[i],.43f),.0465f)MS(An_[i],.0145f)MS(mix(S[i],E[i],.44f),.028f)MS(mix(E[i],h[i],.6f),.022f)}
  if(kb)MS(add(hm,mul(kd,KBD)),.20f)BAR=mul(c,1/m);}
  if(getenv("TRACCIA")&&!REG){V hd=add(C0,mul(cu,.25f));fprintf(stderr,"T %.3f",ADESSO);V q[]={P,C0,hd,S[0],E[0],h[0],Kn[0],An_[0],BAR,Kn[1]};for(int i=0;i<10;i++)fprintf(stderr," %.4f %.4f %.4f",q[i].x,q[i].y,q[i].z);fprintf(stderr,"\n");}if(getenv("MISURE")&&!REG){fprintf(stderr,"spalla y%.3f x%.3f gomito %.3f polso %.3f | omero %.3f avambr %.3f | anca %.3f ginocchio %.3f caviglia %.3f\n",S[0].y,S[0].x,E[0].y,h[0].y,len(sub(S[0],E[0])),len(sub(E[0],h[0])),H[0].y,Kn[0].y,An_[0].y);}
  // disegno
  JIT=.045f;JC=100;PARTE(0)int bu0=NT;busto(P,pu,ps,pf,C0,cu,cs,cf);int bu1=NT;
  #define RH(q) RC(rotZ(rotX(rotY(q,A1(TESTAY)),A1(TESTA)),k->v[TESTA][0][1]*D2R))
  V hu=RH(v(0,1,0)),hf=RH(v(0,0,1)),hs_=RH(v(1,0,0));V nk=add(C0,sub(mul(cu,.065f),mul(cf,.006f)));V hb=add(nk,add(mul(nrm(add(cu,mul(hu,.6f))),.084f),mul(hf,.010f)));V hc=add(hb,add(mul(hu,.098f),mul(hf,.012f)));
  JC=200;{int t0=NT;if(STILE){V q0=sub(nk,mul(cu,.01f)),q3=add(hb,add(mul(hu,.055f),mul(hf,.004f)));V q1=add(q0,mul(cu,.05f)),q2=sub(q3,mul(hu,.05f));int n=12,nc=24;for(int j=0;j<=n;j++){float t=(float)j/n,m=1-t;V p=add(add(mul(q0,m*m*m),mul(q1,3*m*m*t)),add(mul(q2,3*m*t*t),mul(q3,t*t*t)));V sx=nrm(mix(cs,hs_,t)),fx=nrm(mix(cf,hf,t));float r=mixf(.076f,.058f,ss(0,.60f,t))-.012f*ss(.7f,1,t);GU[j]=0;for(int i=0;i<nc;i++){float a=2*PI*(i+.5f)/nc;GP[j][i]=add(p,add(mul(sx,(r+.034f*gau(t,.24f))*sinf(a)),mul(fx,r*1.04f*cosf(a))));}}liscia(n,nc,P_COLLO,1);}else limb(nk,add(hb,mul(hu,.02f)),.068f,.058f,9,SK);}CAPS[NCAP++]=(Cap){add(hb,mul(hu,.03f)),add(hc,mul(hu,.05f)),.088f,"testa"};push();X.o=hc;X.x=hs_;X.y=hu;X.z=hf;JC=220;testa();pop();
  Xf PR[2];PIV=v(0,0,0);V pb[2]={SK,FASCIA},pg[3]={NERO,ROSSO,NERO2};
  for(int i=0;i<2;i++){float s=i?-1:1;V fd=nrm(sub(h[i],E[i]));V pn=vv(k->v[PALMO][i]);if(len(pn)<.1f)pn=mul(cs,-s);if(HM==SFERA){float q=cosf(k->v[SFERA][i][1]*D2R*.5f);pn=add(sf[i],mul(cs,-1.4f*s*q*q*q*q));}V dv=fd;if(HM==MONDO&&k->v[PALMO][i][1]<-.5f){float w=ss(.5f,.7f,-k->v[PALMO][i][1]);dv=nrm(mix(fd,nrm(add(by,mul(bx,-.12f*s))),w));pn=mix(nrm(pn),v(0,-1,0),w);} /* la mano appoggiata si stacca da terra senza scatti */else if(HM==MONDO&&k->v[PALMO][i][2]>.7f)dv=nrm(add(v(0,1,0),mul(bx,-.12f*s)));{V di=vv(k->v[DITA][i]);float w=len(di);if(w>.01f)dv=nrm(add(mul(dv,1-smin(1,w)),di));} /* dita: il polso piega e la mano non segue piu' l'avambraccio */pn=nrm(sub(pn,mul(dv,dot(pn,dv))));
    if(kb&&PRESA)pn=pl[i];else if(kb){V a=nrm(sub(bx,mul(fd,dot(bx,fd))));if(HM==TRONCO)a=nrm(sub(cs,mul(fd,dot(cs,fd))));pn=nrm(cross(a,fd));if(dot(pn,v(0,-1,0))<0)pn=mul(pn,-1);}
    PIV=add(PIV,mul(add(h[i],add(mul(dv,PRESA?.086f:.078f),mul(pn,PRESA?.032f:.026f))),.5f));
    V lato=nrm(cross(dv,pn));JC=300+i*50;PARTE(10+i)arto(S[i],E[i],h[i],mul(pol[i],-1),s,ABR,19,12,pb,(HM==MONDO&&k->v[PALMO][i][1]<-.7f)?bx:lato,.17f,MBR,12,0);JC=340+i;PARTE(20+i)V sg=cross(dv,mul(pn,-1));mano(h[i],dv,mul(pn,-1),s,k->v[PUGNO][i][0]);PARTE(30+i)
    PR[i]=(Xf){add(h[i],add(mul(dv,.078f),mul(pn,.026f))),nrm(cross(dv,pn)),mul(pn,-1),dv};
    V po=gp[i],dl=nrm(sub(An_[i],H[i]));V F=nrm(sub(po,mul(dl,dot(po,dl))));JC=400+i*50;
    PARTE(30+i)int t0=NT;arto(H[i],Kn[i],An_[i],F,s,AGA,19,14,pg,v(0,0,0),.15f,MGA,14,1);PARTE(0)if(STILE)gluteo(H[i],Kn[i],P,ps,pf,s,bu0,bu0+(bu1-bu0)/2,t0,t0+(NT-t0)*2/5);
    JC=500+i;PARTE(40+i)piede(An_[i],pd[i],pq[i],sub(Kn[i],An_[i]));}
  if(NPZ){Xf F[NL]={{{0,0,0},{1,0,0},{0,1,0},{0,0,1}},{mul(add(PR[0].o,PR[1].o),.5f),bx,v(0,1,0),by},PR[0],PR[1]};
    {V y=nrm(sub(add(Kn[0],Kn[1]),add(An_[0],An_[1])));V x=nrm(sub(ps,mul(y,dot(ps,y))));F[4]=(Xf){mul(add(An_[0],An_[1]),.5f),x,y,cross(x,y)};V z=nrm(add(pd[0],pd[1]));y=nrm(add(pq[0],pq[1]));F[5]=(Xf){mul(add(An_[0],An_[1]),.5f),cross(y,z),y,z};}
    for(int i=0;i<2;i++){V y=nrm(sub(H[i],Kn[i])),z=nrm(sub(gp[i],mul(y,dot(gp[i],y))));F[L_GIN_DX+i]=(Xf){Kn[i],cross(y,z),y,z};}F[L_CAV_DX]=(Xf){An_[0],v(1,0,0),v(0,1,0),v(0,0,1)};
    F[L_BUSTO]=(Xf){C0,cs,cu,cf};{float*m=k->v[MOBILEG][0],g=m[0]*D2R;
    #define RM(q) rotY(rotZ(rotX(q,g),m[2]*D2R),m[1]*D2R) // avanti-indietro, poi di lato, poi attorno alla verticale
    F[L_MOBILE]=(Xf){vv(k->v[MOBILE][0]),RM(v(1,0,0)),RM(v(0,1,0)),RM(v(0,0,1))};}
    { // presa: l'attrezzo sta nella mano che lo tiene e durante il passaggio va dall'una all'altra (0 destra, 1 sinistra)
      float*q=k->v[PASSAGGIO][0],w=cl(q[0],0,1);V su=nrm(v(q[1],-1,q[2])),l1=PR[1].x;if(dot(PR[0].x,l1)<0)l1=mul(l1,-1);V l=mix(PR[0].x,l1,w);l=nrm(sub(l,mul(su,dot(l,su))));F[L_PRESA]=(Xf){mix(PR[0].o,PR[1].o,w),l,su,cross(l,su)};}
    { // tra_mani: tenuto ai due lati, segue la linea tra le mani
      V l=nrm(sub(PR[0].o,PR[1].o)),z=nrm(sub(cf,mul(l,dot(cf,l))));F[L_TRAMANI]=(Xf){mul(add(PR[0].o,PR[1].o),.5f),l,cross(z,l),z};}
    float jt=JIT;JIT=0;for(int i=0;i<NPZ;i++){Pezzo*z=&PZ[i];float*q=z->q;V c=hex(z->col);PARTE(100+i)push();X=F[z->leg];
      if(z->leg==L_MANI||z->leg==L_MANO_DX||z->leg==L_MANO_SX||z->leg==L_MOBILE||z->leg>=L_PRESA){V a=xp(v(q[0],q[1],q[2]));if(z->tipo==1)tocca(a,xp(v(q[3],q[4],q[5])),fminf(q[6],.06f),i);else if(z->tipo==2)tocca(a,v(q[3],q[4],q[5]),q[6],i);else if(z->tipo==3)tocca(a,a,q[3],i);else if(z->tipo==4){V e=add(a,mul(z->leg==L_PRESA?X.y:z->leg==L_MOBILE||X.z.y<-.3f?v(0,-1,0):X.y,KBD));tocca(e,e,KBR,i);}}
      if(z->tipo==0){tr(q[0],q[1],q[2]);pit(q[6]*D2R);box(v(0,0,0),v(q[3],q[4],q[5]),c);} // centro, mezze misure, inclinazione
      else if(z->tipo==1)limb(v(q[0],q[1],q[2]),v(q[3],q[4],q[5]),q[6],q[6],q[6]>.05f?48:16,c); // da, a, raggio
      else if(z->tipo==3){V o=xp(v(q[0],q[1],q[2]));X=F[0];sfera(o,q[3],c);} // centro, raggio
      else if(z->tipo==6){ // elastico ad anello attorno alle due gambe: quota dal ginocchio (+ verso l'anca, - verso la caviglia), margine dalla pelle, altezza
        // si appoggia sulla forma vera della gamba: in ogni direzione sta appena fuori dal punto che sporge di piu'
        V d[2],o[2],e2[2],n2[2];for(int g=0;g<2;g++){d[g]=nrm(q[0]>=0?sub(H[g],Kn[g]):sub(Kn[g],An_[g]));o[g]=add(Kn[g],mul(d[g],q[0]));}X=F[0];OBJ++;
        V e=nrm(sub(o[1],o[0]));V a[64],b[64],r[64];int N=0;
        for(int g=0;g<2;g++){e2[g]=nrm(sub(e,mul(d[g],dot(e,d[g]))));n2[g]=cross(e2[g],d[g]);
          int i0=0,i1=0;for(int k_=0;k_<NPT;k_++)if(PT[k_][0]==30+g){i0=PT[k_][1];i1=k_+1<NPT?PT[k_+1][1]:NT;}
          for(int j=0;j<=20;j++,N++){float f=(j/20.f-.5f)*PI,ma=.03f,mb=.03f;V u=add(mul(e2[g],(g?1:-1)*cosf(f)),mul(n2[g],(g?-1:1)*sinf(f)));r[N]=u;
            for(int t=i0;t<i1;t++)for(int c_=0;c_<3;c_++){V w=sub(T[t].p[c_],o[g]);float l=dot(w,d[g]);if(fabsf(l)>q[2]*.5f+.012f||len(sub(w,mul(d[g],l)))>.12f)continue; /* lo stinco piegato non conta */float s_=dot(w,u);if(l>-.012f)ma=fmaxf(ma,s_);if(l<.012f)mb=fmaxf(mb,s_);}
            a[N]=add(add(o[g],mul(u,ma+q[1])),mul(d[g],q[2]*.5f));b[N]=sub(add(o[g],mul(u,mb+q[1])),mul(d[g],q[2]*.5f));}}
        for(int j=0;j<N;j++){int l=(j+1)%N;V m=mul(r[j],-1),ml=mul(r[l],-1);tri(a[j],b[j],a[l],c);norm3(r[j],r[j],r[l]);tri(a[l],b[j],b[l],c);norm3(r[l],r[j],r[l]);
          #define DE(x,k) sub(x,mul(r[k],.004f))
          tri(DE(a[j],j),DE(a[l],l),DE(b[j],j),c);norm3(m,ml,m);tri(DE(a[l],l),DE(b[l],l),DE(b[j],j),c);norm3(ml,ml,m);
          tri(a[j],a[l],DE(a[j],j),c);tri(b[j],DE(b[j],j),b[l],c);}}
      else if(z->tipo==5){V o=xp(v(q[0],q[1],q[2]));X=F[0];limb(o,PR[z->leg==L_MANO_DX].o,q[3],q[3],8,c);} // teso da una mano all'altra, raggio
      else if(z->tipo==4){V d=X.z,o=X.o,l=X.x,su=add(v(0,-1,0),mul(X.y,1.3f*fmaxf(0,d.y+.25f)));if(z->leg==L_MOBILE)su=v(0,-1,0);if(z->leg==L_PRESA)su=X.y;X=F[0];kettlebell(sub(o,mul(nrm(su),.02f)),su,l);} // pende dalla mano; con l'avambraccio in su si appoggia dietro
      else{V a=xp(v(q[0],q[1],q[2]));X=F[0];limb(a,v(q[3],q[4],q[5]),q[6],q[6],8,c);} // dal corpo a un punto fermo
      pop();}JIT=jt;}
  PARTE(99)if(kb)kettlebell(PRESA?sub(PIV,mul(kd,.040f)):PIV,kd,HM==TRONCO?cs:bx);
}
// l'attrezzo e' un peso appeso alle mani: gravita', inerzia e un po' di attrito della presa
static void bilancia(void){if(EQUI<=0)return;static float d[3][SUB*30];REG=1; // il bacino si sposta per tenere il baricentro sopra i piedi, come fa una persona
  for(int r=0;r<3;r++){double mx=0,mz=0;for(int i=0;i<NTAB;i++){Key k=TAB[i];NT=0;X=(Xf){{0,0,0},{1,0,0},{0,1,0},{0,0,1}};corpo(&k);d[0][i]=BAR.x;d[1][i]=BAR.z;mx+=BAR.x/NTAB;mz+=BAR.z/NTAB;}
    for(int i=0;i<NTAB;i++){d[0][i]-=mx;d[1][i]-=mz;}for(int q=0;q<2;q++){sfuma(d[q],NTAB,.08f);for(int i=0;i<NTAB;i++)TAB[i].v[BACINO][0][q*2]-=EQUI*.7f*d[q][i];}}REG=0;}
static void peso(void){bilancia();if(strcmp(PROP,"kettlebell"))return;V*pv=malloc(NTAB*sizeof(V));REG=1;for(int i=0;i<NTAB;i++){Key k=TAB[i];NT=0;X=(Xf){{0,0,0},{1,0,0},{0,1,0},{0,0,1}};corpo(&k);pv[i]=PIV;}REG=0;
  KDT=calloc(NTAB,sizeof(V));V x=add(pv[0],v(0,-KLP,0)),vel=v(0,0,0);float dt=1.f/SUB;for(int r=0;r<8;r++)for(int i=0;i<NTAB;i++){V a=pv[i],b=pv[(i+1)%NTAB];V va=mul(sub(b,a),1/dt);V rel=sub(vel,va);vel=add(va,mul(rel,1-3.2f*dt));vel=add(vel,v(0,-9.81f*dt,0));V n=add(x,mul(vel,dt));V d=nrm(sub(n,b));V m=add(b,mul(d,KLP));vel=mul(sub(m,x),1/dt);x=m;KDT[(i+1)%NTAB]=d;}free(pv);}
static void orologio(float t){ADESSO=t;if(KDT){float f=fmodf(t,DUR)*SUB;int i=(int)f%NTAB;KD=nrm(mix(KDT[i],KDT[(i+1)%NTAB],f-floorf(f)));}}

// ---------- mappa dei muscoli: per ogni punto della pelle dice a quale muscolo appartiene
enum{M_BASE,DELT,BICI,TRIC,AVAM,PETT,ADDO,OBLI,DORS,TRAP,LOMB,GLUT,QUAD,FEMO,ADDU,POLP,TIBI,M_COLLO,M_TESTA,CAPE,M_MANO,M_PIEDE,M_SUOLA,M_FASC,ORLO,NM_};
static const char*MNOME[]={"","spalle","bicipiti","tricipiti","avambracci","petto","addominali","obliqui","dorsali","trapezi","lombari","glutei","quadricipiti","femorali","adduttori","polpacci","tibiali","collo"};
static int ATT[NM_];static void attiva(char*s,int k){for(char*w=strtok(s," \t\r\n");w;w=strtok(0," \t\r\n")){int ok=0;for(int i=1;i<18;i++)if(!strcmp(w,MNOME[i])){ATT[i]=k;ok=1;}if(!ok)fprintf(stderr,"muscolo sconosciuto: %s\n",w);}}
#define ID_(g,q) ((g)*16+(q))
static int regione(int part,int lato,float s,float a){a=fmodf(a+540,360)-180;float x=fabsf(a);int L=a*lato>0?1:2;
  switch(part){
  case P_BRACCIO:{a*=lato;x=fabsf(a);float o=ang(a,90);
    if(VEST&&s>1.70f&&s<1.97f)return ID_(M_FASC,0);if(s>1.68f)return ID_(M_MANO,0);
    if(s<.46f-.17f*ss(15,95,o)-.10f*ss(95,180,o))return ID_(DELT,1);
    {float u=(s-.58f)/.40f,w=(a-4)/74;if(s<.98f&&(powf(fabsf(u),2.4f)+powf(fabsf(w),2.4f)<1||(s<.58f&&fabsf(w)<1)))return ID_(BICI,1);}
    {float d=ang(a,180);if(s<.90f-.05f*cosf(d*D2R*4)&&d<88-26*ss(.62f,.95f,s))return ID_(TRIC,1);}
    if(STILE==2&&ATT[AVAM]&&s>1.07f+.05f*cosf(a*D2R*2)&&s<1.58f+.03f*cosf(a*D2R*2))return ID_(AVAM,1); // si colora solo se lavora, altrimenti resta come il guanto
    return ID_(M_MANO,1);}
  case P_GAMBA:{a*=lato;x=fabsf(a);
    float w=180-x; // dietro
    if(STILE==2&&s<.045f-.25f*ss(88,112,w))return ID_(GLUT,1);
    if(x>88){float gl=.27f+.05f*sinf(cl(w/92,0,1)*PI)-.07f*ss(60,92,w)-.05f*gau(w,10);if(STILE==2)gl=glcoscia(w); // nella mappa il gluteo finisce alla sua piega
      if(s<gl)return ID_(GLUT,lato>0?1:2);}
    float lf=.86f+.055f*sinf((-a-10)*D2R*1.25f)+.02f*cosf(a*D2R*3),lb=.84f-.075f*cosf(w*D2R*2.1f);float t=ss(80,106,x);float lo=mixf(lf,lb,t); // bordo basso della coscia
    if(VEST&&s>lo&&s<lo+.028f)return ID_(ORLO,0);
    if(s<lo){float fw=24*powf(cl(1-s/.70f,0,1),.6f);if(ang(a,82)<fw)return ID_(ORLO,1);
      if(STILE==2){float u=cl(s/.70f,0,1),da=mixf(-42,-112,powf(u,.85f)),di=mixf(-142,-112,u*u),fe=98+36*powf(cl(1-s/.26f,0,1),.8f); // adduttori: larghi all'inguine, a punta verso l'interno del ginocchio
        if(a>fe||a<fminf(di,-112))return ID_(FEMO,1);if(s<.70f&&a<da)return ID_(ADDU,8);return ID_(QUAD,8);}
      if(a>98||a<-128)return ID_(FEMO,1);return ID_(QUAD,8);}
    if(STILE==2&&ATT[TIBI]){float u=(s-1.33f)/.31f,m=a-24+10*u;if(fabsf(u)<1&&fabsf(m)<40*powf(1-u*u,.45f)*(1-.25f*u))return ID_(TIBI,1);} // davanti alla tibia, un po' in fuori: solo se lavora
    {float q=w/96,up=1.04f+.11f*q*q,e=1.66f-.12f*ss(-70,70,a>0?w:-w)-.36f*q*q*q;if(w<96&&s>up&&s<e)return ID_(POLP,1);}
    return ID_(M_BASE,0);}
  case P_BUSTO:{
    if(s>.955f)return ID_(M_COLLO,0);
    if(x<100){ // davanti
      float pl=.672f+.020f*cosf((x-34)*D2R*4)*-1+.030f*ss(50,88,x),pu_=.905f+.010f*cosf((x-38)*D2R*4)-.022f*gau(x,8);
      if(s>pl&&s<pu_&&x<90)return ID_(PETT,L);
      if(s>=pu_||(x>=90&&s>.80f)){return ID_(TRAP,8);}
      float ve=.045f+.215f*powf(cl(x/64,0,1),1.35f);if(x>64)ve=mixf(ve,.235f,ss(64,100,x));
      if(s<ve)return ID_(QUAD,9);
      float aw=s>.35f?34-2.5f*sinf((s-.35f)*18):34*powf(cl((s-.05f)/.30f,0,1),.60f);
      if(x<aw){float c=.014f*cosf(x*D2R*3);if(s<.350f+c*.4f)return ID_(ADDO,7);int r=s<.455f+c?1:s<.560f+c?2:3;return ID_(ADDO,r*2+(a>0?0:1)-1);}
      return ID_(OBLI,L);}
    float w=180-x; // dietro, distanza dalla colonna
    float ge=glbacino(w);if(s<ge)return ID_(GLUT,L);
    float dl=.455f+.17f*powf(cl((22-w)/22,0,1),.8f)+.0021f*fmaxf(0,w-30)+.05f*ss(62,84,w); // lobi bassi della schiena
    if(s>dl){float tw=s>.80f?mixf(56,95,ss(.80f,.90f,s)):56*powf(cl((s-.60f)/.20f,0,1),.9f);return s>.60f&&w<tw?ID_(TRAP,8):ID_(DORS,L);}
    if(w<27*ss(.21f,.46f,s)+1)return ID_(LOMB,1);return ID_(OBLI,L);}
  case P_TESTA:if(STILE==1){float h=x<62?.50f+.10f*cosf(a*D2R*3):x<100?mixf(.44f,-.05f,ss(62,88,x)):mixf(-.05f,-.42f,ss(100,130,x));if(s>h)return ID_(CAPE,0);}return ID_(M_TESTA,0);
  case P_COLLO:return ID_(M_COLLO,0);case P_MANO:return ID_(M_MANO,1);
  case P_PIEDE:if(VEST&&x>122&&s!=0&&s>-.062f)return ID_(M_SUOLA,0);return ID_(M_BASE,0);}
  return 0;}
static V tinta(int id,int part,float s){int g=id/16,q=id%16;
  if(STILE==2){V b=hex(0x3C4249),m=hex(0x5D656E);if(g==ORLO)g=QUAD;if(g==M_BASE||(g==M_COLLO&&!ATT[g])||g==M_MANO)return b;if(g==M_TESTA)return hex(0x474E56);
    if(ATT[g]==2)return mul(hex(0xDC3540),g==ADDO||g==GLUT?1.05f:g==LOMB||g==POLP?.90f:1);if(ATT[g]==1)return mul(hex(0x9C2A35),g==LOMB?.92f:1);return mul(m,g==BICI||g==TRIC?.86f:g==OBLI||g==LOMB?.93f:1);}
  V n0=hex(0x2A2A32),n1=hex(0x40404C),n2=hex(0x363641),ro=hex(0xDC3540);int G=STILE==3;
  switch(g){case DELT:return hex(G?0x7B848D:0xE2A17A);case BICI:return hex(G?0x69727B:0xD8956E);case TRIC:return hex(G?0x646D76:0xD08B64);case M_MANO:return hex(G?0x565E67:0xDE9A72);case M_TESTA:return hex(G?0x69727B:0xDE9A72);case M_COLLO:return hex(G?0x565E67:0xC9825C);
    case CAPE:return hex(0x5B3E30);case PETT:return n1;case ADDO:return mul(n1,q==7?.95f:1);case OBLI:return ro;case DORS:return n1;case TRAP:return n2;case LOMB:return n2;case GLUT:return n1;case QUAD:return n2;case FEMO:return n2;case ADDU:return n2;case POLP:return n1;case ORLO:case M_SUOLA:return ro;case M_FASC:return n0;}
  return n0;}
// ---------- vista 3D dal vivo: geometria e colori per il visore (3d/avatar3d.js)
// ogni parte del corpo ha un riquadro dell'atlante: angolo in orizzontale (-12..372 gradi), posizione lungo la parte in verticale
static const struct{int part;float s0,s1,l,r;}RIQ[8]={{P_BRACCIO,-.24f,2.06f,.28f,.050f},{P_GAMBA,-.22f,2.06f,.44f,.075f},{P_BUSTO,-.02f,1.02f,.675f,.14f},{P_TESTA,-1.02f,1.02f,.119f,.085f},{P_PIEDE,-.09f,.19f,1,.045f},{P_MANO,-1,1,1,.04f},{P_COLLO,-1,1,1,.06f},{P_NO,-1,1,1,1}};
static void atlante(int L){ // L = lato del riquadro, 4x2 riquadri
  unsigned char*b=malloc(L*4*3);for(int r=0;r<2;r++)for(int y=0;y<L;y++){for(int q=0;q<4;q++)for(int x=0;x<L;x++){int c=r*4+q;V p=v(1,1,1);if(RIQ[c].part){float a=(x+.5f)/L*384-12,s=mixf(RIQ[c].s0,RIQ[c].s1,(y+.5f)/L);
      int g=regione(RIQ[c].part,1,s,a);p=tinta(g,RIQ[c].part,s);float da=.0021f/RIQ[c].r/D2R,ds=.0021f/RIQ[c].l;int m=0;for(int w=0;w<8;w++){float t=w*PI/4;int h=regione(RIQ[c].part,1,s+ds*sinf(t),a+da*cosf(t));if(h!=g&&!(h/16==g/16&&(h%16>7||g%16>7)))m=1;}
      if(m)p=mix(p,v(.012f,.012f,.02f),.62f);}
      unsigned char*o=b+(q*L+x)*3;o[0]=255*powf(cl(p.x,0,1),1/2.2f);o[1]=255*powf(cl(p.y,0,1),1/2.2f);o[2]=255*powf(cl(p.z,0,1),1/2.2f);}fwrite(b,1,L*4*3,stdout);}}
static void parti(void){Key k=pose(0);orologio(0);NT=0;NPT=0;OBJ=1;X=(Xf){{0,0,0},{1,0,0},{0,1,0},{0,0,1}};corpo(&k);for(int i=0;i<NPT;i++)printf("%d %d\n",PT[i][0],PT[i][1]);printf("-1 %d\n",NT);} // da quale triangolo comincia ogni parte (contatti.py)
static void braccia(int n){for(int f=0;f<n;f++){float t=DUR*f/n;orologio(t);Key k=pose(t);NT=0;OBJ=1;X=(Xf){{0,0,0},{1,0,0},{0,1,0},{0,0,1}};corpo(&k);for(int i=0;i<12;i++)printf("%.4f %.4f %.4f ",BRC[i].x,BRC[i].y,BRC[i].z);printf("\n");}} // spalla, gomito, polso, poi anca, ginocchio, caviglia: destro e sinistro
static void geometria(int n){ // n istanti: int32 istanti, triangoli; poi per triangolo 3x(u,v) float + colore 3 float; poi posizioni float per istante
  char*gira=0;for(int f=0;f<n;f++){float t=DUR*f/n;orologio(t);Key k=pose(t);NT=0;OBJ=1;X=(Xf){{0,0,0},{1,0,0},{0,1,0},{0,0,1}};corpo(&k);
    if(!f){fwrite(&n,4,1,stdout);fwrite(&NT,4,1,stdout);gira=calloc(NT,1);for(int i=0;i<NT;i++){Tri*q=&T[i];V m=add(q->vn[0],add(q->vn[1],q->vn[2]));gira[i]=q->lis&&dot(cross(sub(q->p[1],q->p[0]),sub(q->p[2],q->p[0])),m)<0;
        int c=7;for(int j=0;j<7;j++)if(RIQ[j].part==q->part)c=j;for(int w=0;w<3;w++){int j=gira[i]&&w?3-w:w;float a=q->uv[j][1];if(q->lato<0&&q->part)a=360-a;float u=(a+12)/384,z=cl((q->uv[j][0]-RIQ[c].s0)/(RIQ[c].s1-RIQ[c].s0),.004f,.996f);float o[2]={(c%4+cl(u,.002f,.998f))/4,(c/4+z)/2};fwrite(o,4,2,stdout);}
        V p=q->part?v(1,1,1):q->col;fwrite(&p,4,3,stdout);}}
    for(int i=0;i<NT;i++)for(int w=0;w<3;w++)fwrite(&T[i].p[gira[i]&&w?3-w:w],4,3,stdout);}}
// ---------- disegno
#define SMN 1536
static float SM[SMN*SMN];static V LD,SX,SY;static float SR=1.45f;static V SC0;
static float shadow(V p){V d=sub(p,SC0);float x=(dot(d,SX)/SR*.5f+.5f)*SMN,y=(dot(d,SY)/SR*.5f+.5f)*SMN,z=dot(d,LD)+.022f;float r=0;int n=0;for(int j=-2;j<=2;j++)for(int i=-2;i<=2;i++){int a=x+i*2,b=y+j*2;if(a<0||b<0||a>=SMN||b>=SMN)continue;n++;r+=SM[b*SMN+a]<z;}return n?r/n:1;}
int main(int c,char**a){if(c<2){fprintf(stderr,"uso: figura esercizio.txt LARG ALT FPS [fotogramma, -1 = tutti] [lowpoly|anatomico|manichino|muscoli]   oppure   figura esercizio.txt verifica\n");return 1;}if(c>6&&strcmp(a[6],"lowpoly"))LISCIO=1;load(a[1]);moto();T=malloc(sizeof(Tri)*(size_t)MAXT);colori();peso();
  if(c>2&&!strcmp(a[2],"verifica")){static const char*D[6]={"attrezzo dentro il corpo","mano dentro il corpo","braccio dentro il busto","piede fuori posto","sotto il pavimento","pezzo dentro il corpo"};V p1[2]={{0}},p2[2]={{0}},p3[2]={{0}};float jk=0;float acc=0,ta=0,sp_=0,tsp=0,qq[4000];int nq=0;int bad=0;float worst[6]={0};float at[6]={0};char nn[6][24]={{0}};
    for(int f=0;f<DUR*30;f++){orologio(f/30.f);Key k=pose(f/30.f);NT=0;X=(Xf){{0,0,0},{1,0,0},{0,1,0},{0,0,1}};memset(PEN,0,sizeof PEN);corpo(&k);{float mn=0;for(int q=0;q<NT;q++)for(int j=0;j<3;j++)mn=fminf(mn,T[q].p[j].y);segna(4,-mn-.006f,"pavimento");}if(SPINTA>sp_){sp_=SPINTA;tsp=f/30.f;}if(nq<4000)qq[nq++]=QUOTA;if(f>1)for(int q=0;q<2;q++){float g=len(add(sub(TRK[q],mul(p1[q],2)),p2[q]));if(g>acc){acc=g;ta=f/30.f;}}if(f>2)for(int q=0;q<2;q++)jk=fmaxf(jk,len(sub(sub(TRK[q],p3[q]),mul(sub(p1[q],p2[q]),3))));for(int q=0;q<2;q++){p3[q]=p2[q];p2[q]=p1[q];p1[q]=TRK[q];}for(int i=0;i<6;i++)if(PEN[i]>worst[i]){worst[i]=PEN[i];at[i]=f/30.f;strcpy(nn[i],PENN[i]);}}
    for(int i=0;i<6;i++)if(worst[i]>.008f){bad=1;printf("  ATTENZIONE %s: %.1f cm (%s) a %.2f s\n",D[i],worst[i]*100,nn[i],at[i]);}printf("  scatto massimo di mani e gomiti: %.1f cm a %.2f s, strappo %.2f cm%s\n",acc*100,ta,jk*100,acc>.035f?"  ATTENZIONE":"");if(PROP[0]){int cime=0;for(int i=0;i<nq;i++){float a=qq[(i+nq-1)%nq],b=qq[i],c_=qq[(i+1)%nq];if(b>a&&b>=c_)cime++;}printf("  attrezzo: %d cime per ciclo, spinta delle collisioni %.1f cm%s\n",cime,sp_*100,sp_>.01f?"  ATTENZIONE: cambia la traiettoria":"");}if(!bad)printf("  nessuna compenetrazione\n");return bad;}int W0=atoi(a[2]),H0=atoi(a[3]);float fps=atof(a[4]);int one=c>5?atoi(a[5]):-1;if(c>6){STILE=!strcmp(a[6],"anatomico")?1:!strcmp(a[6],"muscoli")?2:!strcmp(a[6],"manichino")?3:0;}attiva(MUS2,1);attiva(MUS1,2);
  const int S=3;int W=W0*S,H=H0*S;colori();if(STILE==3)SK=hex(0x565E67);if(STILE==2)SK=hex(0x3C4249);{char*q=getenv("ESPORTA");if(q&&!strcmp(q,"atlante")){atlante(H0);return 0;}if(q&&!strcmp(q,"braccia")){LEGGERO=1;braccia(atoi(getenv("ISTANTI")));return 0;}if(q&&!strcmp(q,"parti")){LEGGERO=1;parti();return 0;}if(q&&!strcmp(q,"geometria")){LEGGERO=1;geometria(atoi(getenv("ISTANTI")));return 0;}if(q){Key k=TAB[0];printf("%g %g %g %g %g %g %g\n",DUR,ZOOM,k.v[CAM][0][0],k.v[CAMA][0][0],k.v[CAMC][0][0],k.v[CAMC][0][1],k.v[CAMC][0][2]);return 0;}}float*ZB=malloc(W*H*4);int*ID=malloc(W*H*4);float*O=malloc(W0*H0*12);int16_t*RG=malloc(W*H*2);V*O3=c>6?malloc(sizeof(V)*W*H):0;int*SHT=calloc(W0*H0,4);float*SHZ=calloc(W0*H0,4),*SHV=calloc(W0*H0,4);V*C=malloc(sizeof(V)*MAXT);unsigned char*rgb=malloc(W0*H0*3);
  if(c>7&&atoi(a[7])>0){NCIC=atoi(a[7]);CAMR=360;}int NF=lrintf(DUR*fps)*NCIC;LD=nrm(v(-.5f,.95f,.62f));
  V bgT=hex(0xE2E2E6),bgB=hex(0xECECEF);
  for(int f=0;f<NF;f++){if(one>=0&&f!=one)continue;float t=f/fps;orologio(t);Key k=pose(t);NT=0;OBJ=1;X=(Xf){{0,0,0},{1,0,0},{0,1,0},{0,0,1}};corpo(&k);if(getenv("MISURE")){float m=0,w[2]={0};static const float hq[]={.0f};for(int i=0;i<NT;i++)for(int j=0;j<3;j++){V p=T[i].p[j];m=fmaxf(m,p.y);if(T[i].part==P_BRACCIO)w[0]=fmaxf(w[0],p.y);if(T[i].part==P_BUSTO)w[1]=fmaxf(w[1],p.y);}(void)hq;fprintf(stderr,"altezza %.3f deltoide %.3f busto %.3f\n",m,w[0],w[1]);}
    // scarta triangoli con vertici non validi
    float yw=(k.v[CAM][0][0]+CAMR*t/(DUR*NCIC))*D2R,el=k.v[CAMA][0][0]*D2R;V cc=vv(k.v[CAMC][0]);V cd=v(sinf(yw)*cosf(el),sinf(el),cosf(yw)*cosf(el));float dist=6.2f/1;V CP=add(cc,mul(cd,dist)),CZ=mul(cd,-1),CX=nrm(cross(CZ,v(0,1,0))),CY=cross(CX,CZ);CX=mul(CX,1);
    V kl=nrm(add(add(mul(CX,-.55f),mul(CY,.75f)),mul(CZ,-.62f)));V rl=nrm(add(add(mul(CX,.75f),mul(CY,.35f)),mul(CZ,.55f)));LD=nrm(v(kl.x,fmaxf(.62f,kl.y*1.5f),kl.z));
    SC0=cc;SX=nrm(cross(v(0,1,.01f),LD));SY=cross(LD,SX);for(int i=0;i<SMN*SMN;i++)SM[i]=-1e9f;
    for(int i=0;i<NT;i++){Tri*q=&T[i];float x[3],y[3],z[3];for(int j=0;j<3;j++){V p=sub(q->p[j],SC0);x[j]=(dot(p,SX)/SR*.5f+.5f)*SMN;y[j]=(dot(p,SY)/SR*.5f+.5f)*SMN;z[j]=dot(p,LD);}float A=(x[1]-x[0])*(y[2]-y[0])-(x[2]-x[0])*(y[1]-y[0]);if(fabsf(A)<1e-6f)continue;
      for(int Y=fmaxf(0,fminf(y[0],fminf(y[1],y[2])));Y<=fminf(SMN-1,fmaxf(y[0],fmaxf(y[1],y[2])));Y++)for(int Xx=fmaxf(0,fminf(x[0],fminf(x[1],x[2])));Xx<=fminf(SMN-1,fmaxf(x[0],fmaxf(x[1],x[2])));Xx++){float px=Xx+.5f,py=Y+.5f,b=((px-x[0])*(y[2]-y[0])-(x[2]-x[0])*(py-y[0]))/A,d=((x[1]-x[0])*(py-y[0])-(px-x[0])*(y[1]-y[0]))/A;if(b<0||d<0||b+d>1)continue;float w=z[0]+b*(z[1]-z[0])+d*(z[2]-z[0]);float*s=&SM[Y*SMN+Xx];if(w>*s)*s=w;}}
    float F=ZOOM*H*.5f/(1.02f/dist);for(int i=0;i<W*H;i++){ZB[i]=0;ID[i]=-1;}
    for(int i=0;i<NT;i++){Tri*q=&T[i];V m=mul(add(q->p[0],add(q->p[1],q->p[2])),1/3.f);V n=q->n;if(dot(n,sub(CP,m))<0)n=mul(n,-1);if(!STILE)n=nrm(add(n,v(.06f*(h1(i*3+1)-.5f),.06f*(h1(i*3+2)-.5f),.06f*(h1(i*3+3)-.5f))));
      float sh=shadow(add(m,mul(n,.012f)));float d=fmaxf(0,dot(n,kl))*(.30f+.70f*sh),up=.5f+.5f*n.y,ri=powf(fmaxf(0,dot(n,rl)),1.5f);float hs_=powf(fmaxf(0,dot(n,nrm(add(kl,mul(CZ,-1))))),14);
      V L=add(mul(v(1.0f,.96f,.92f),.98f*d),add(mul(mix(v(.30f,.25f,.30f),v(.46f,.50f,.60f),up),.82f),mul(v(.75f,.85f,1.1f),(.30f)*ri)));C[i]=add(had(q->col,L),mul(v(1,.97f,.95f),.045f*hs_*(.4f+.6f*sh)));
      float x[3],y[3],w[3];for(int j=0;j<3;j++){V p=sub(q->p[j],CP);w[j]=1/dot(p,CZ);x[j]=W*.5f+F*dot(p,CX)*w[j];y[j]=H*.5f-F*dot(p,CY)*w[j];}float A=(x[1]-x[0])*(y[2]-y[0])-(x[2]-x[0])*(y[1]-y[0]);if(fabsf(A)<1e-6f)continue;
      for(int Y=fmaxf(0,floorf(fminf(y[0],fminf(y[1],y[2]))));Y<=fminf(H-1,fmaxf(y[0],fmaxf(y[1],y[2])));Y++)for(int Xx=fmaxf(0,floorf(fminf(x[0],fminf(x[1],x[2]))));Xx<=fminf(W-1,fmaxf(x[0],fmaxf(x[1],x[2])));Xx++){float px=Xx+.5f,py=Y+.5f,b=((px-x[0])*(y[2]-y[0])-(x[2]-x[0])*(py-y[0]))/A,e=((x[1]-x[0])*(py-y[0])-(px-x[0])*(y[1]-y[0]))/A;if(b<0||e<0||b+e>1)continue;float z=w[0]+b*(w[1]-w[0])+e*(w[2]-w[0]);int o=Y*W+Xx;if(z>ZB[o]){ZB[o]=z;ID[o]=i;}}}
    if(STILE)for(int y=0;y<H;y++)for(int x=0;x<W;x++){int o=y*W+x,id=ID[o];RG[o]=-1;if(id<0)continue;Tri*q=&T[id];if(!q->lis){O3[o]=C[id];RG[o]=-2;continue;}V p=add(CP,mul(add(CZ,add(mul(CX,(x+.5f-W*.5f)/F),mul(CY,(H*.5f-y-.5f)/F))),1/ZB[o]));
        V e0=sub(q->p[1],q->p[0]),e1=sub(q->p[2],q->p[0]),e2=sub(p,q->p[0]);float d00=dot(e0,e0),d01=dot(e0,e1),d11=dot(e1,e1),d20=dot(e2,e0),d21=dot(e2,e1),dn=d00*d11-d01*d01;float b=dn>1e-16f?(d11*d20-d01*d21)/dn:0,g=dn>1e-16f?(d00*d21-d01*d20)/dn:0;b=cl(b,0,1);g=cl(g,0,1-b);
        float s=q->uv[0][0]+b*(q->uv[1][0]-q->uv[0][0])+g*(q->uv[2][0]-q->uv[0][0]),an=q->uv[0][1]+b*(q->uv[1][1]-q->uv[0][1])+g*(q->uv[2][1]-q->uv[0][1]);int rg=q->part?regione(q->part,q->lato,s,an):-2;RG[o]=rg;
        V n=nrm(add(mul(q->vn[0],1-b-g),add(mul(q->vn[1],b),mul(q->vn[2],g))));V vw=nrm(sub(CP,p));if(dot(n,vw)<0)n=nrm(add(n,mul(vw,-1.02f*dot(n,vw))));
        int os=(y/S)*W0+x/S;if(SHT[os]!=f+1||fabsf(SHZ[os]-ZB[o])>.004f){SHT[os]=f+1;SHZ[os]=ZB[o];SHV[os]=shadow(add(p,mul(n,.020f)));}float sh=SHV[os];
        float dl=dot(n,kl);float d=fmaxf(0,dl*.86f+.14f)*(.42f+.58f*sh),up=.5f+.5f*n.y,rim=powf(1-fmaxf(0,dot(n,vw)),3)*fmaxf(0,.35f+.65f*dot(n,rl)),sp=powf(fmaxf(0,dot(n,nrm(add(kl,vw)))),22);
        V col=rg>=0?tinta(rg,q->part,s):q->col;V L_=add(mul(v(1.0f,.975f,.95f),.78f*d),mul(mix(v(.40f,.37f,.42f),v(.53f,.55f,.60f),up),1));O3[o]=add(had(col,L_),add(mul(v(1,.98f,.96f),.050f*sp*(.3f+.7f*sh)),mul(v(.75f,.82f,1),.055f*rim)));}
    int r=fmaxf(1,lrintf(H0/480.f*S*.62f));V ink=hex(0x15131A);
    for(int Y=0;Y<H0;Y++)for(int Xx=0;Xx<W0;Xx++){V s=v(0,0,0);float gs=-1;for(int j=0;j<S;j++)for(int i=0;i<S;i++){int x=Xx*S+i,y=Y*S+j,o=y*W+x;V p;float z=ZB[o];
        if(ID[o]>=0)p=STILE?O3[o]:C[ID[o]];else{V d=add(CZ,add(mul(CX,(x+.5f-W*.5f)/F),mul(CY,(H*.5f-y-.5f)/F)));p=mix(bgT,bgB,(float)y/H);if(d.y<-.001f){float q=-CP.y/d.y;V g=add(CP,mul(d,q));V e=sub(g,SC0);if(fabsf(e.x)<1.6f&&fabsf(e.z)<1.6f){if(gs<0){gs=0;for(int w=0;w<6;w++)gs+=shadow(add(g,v(.03f*cosf(w*1.047f),0,.03f*sinf(w*1.047f))))/6;}float sh=gs;p=mul(p,1-(.24f)*(1-sh));}}}
        float e=0;static const int DX[8]={1,-1,0,0,1,1,-1,-1},DY[8]={0,0,1,-1,1,-1,1,-1};for(int w=0;w<8;w++){int x2=x+DX[w]*r,y2=y+DY[w]*r;if(x2<0||y2<0||x2>=W||y2>=H)continue;float z2=ZB[y2*W+x2];if((z>0)!=(z2>0))e=1;else if(z>0&&fabsf(1/z-1/z2)>.050f)e=fmaxf(e,.8f);}
        if(STILE){float m=0;if(z>0&&RG[o]>=0){int rr=r<2?1:r;for(int w=0;w<4;w++){int x2=x+DX[w]*rr,y2=y+DY[w]*rr;if(x2<0||y2<0||x2>=W||y2>=H)continue;int g2=RG[y2*W+x2],g1=RG[o];if(g2<0||g1==g2)continue;if(g1/16==g2/16&&(g1%16>7||g2%16>7))continue;m=1;}}e=e>.9f?.55f:e>0?.85f:m*.62f;if(e>0)p=mix(p,v(.012f,.012f,.02f),e);e=0;}
        if(e>0)p=mix(p,ink,e*(.9f));s=add(s,p);}
      s=mul(s,1.f/(S*S));unsigned char*q=rgb+3*(Y*W0+Xx);q[0]=255*powf(cl(s.x,0,1),1/2.2f);q[1]=255*powf(cl(s.y,0,1),1/2.2f);q[2]=255*powf(cl(s.z,0,1),1/2.2f);}
    fwrite(rgb,1,W0*H0*3,stdout);}
  fprintf(stderr,"%d fotogrammi, %d triangoli\n",one>=0?1:NF,NT);return 0;}
