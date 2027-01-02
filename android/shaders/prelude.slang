// The part of the Metal standard library these shaders use.
#define HUGE_VALF 3.40282347e38f
struct m22 { float2 c[2];
  __init(float2 a,float2 b){c[0]=a;c[1]=b;} __init(float a,float b,float d,float e){c[0]=float2(a,b);c[1]=float2(d,e);}
  __subscript(int i)->float2 { get{return c[i];} set{c[i]=newValue;} } }
struct m33 { float3 c[3];
  __init(float3 a,float3 b,float3 d){c[0]=a;c[1]=b;c[2]=d;}
  __init(float a,float b,float d,float e,float f,float g,float h,float i,float j){c[0]=float3(a,b,d);c[1]=float3(e,f,g);c[2]=float3(h,i,j);}
  __subscript(int i)->float3 { get{return c[i];} set{c[i]=newValue;} } }
struct m44 { float4 c[4];
  __init(float4 a,float4 b,float4 d,float4 e){c[0]=a;c[1]=b;c[2]=d;c[3]=e;}
  __subscript(int i)->float4 { get{return c[i];} set{c[i]=newValue;} } }
float2 operator*(m22 m,float2 v){return m.c[0]*v.x+m.c[1]*v.y;}
float2 operator*(float2 v,m22 m){return float2(dot(v,m.c[0]),dot(v,m.c[1]));}
float3 operator*(m33 m,float3 v){return m.c[0]*v.x+m.c[1]*v.y+m.c[2]*v.z;}
float3 operator*(float3 v,m33 m){return float3(dot(v,m.c[0]),dot(v,m.c[1]),dot(v,m.c[2]));}
float4 operator*(m44 m,float4 v){return m.c[0]*v.x+m.c[1]*v.y+m.c[2]*v.z+m.c[3]*v.w;}
m22 operator*(m22 a,m22 b){return m22(a*b.c[0],a*b.c[1]);}
m33 operator*(m33 a,m33 b){return m33(a*b.c[0],a*b.c[1],a*b.c[2]);}
m44 operator*(m44 a,m44 b){return m44(a*b.c[0],a*b.c[1],a*b.c[2],a*b.c[3]);}
m22 operator*(m22 a,float b){return m22(a.c[0]*b,a.c[1]*b);}
m33 operator*(m33 a,float b){return m33(a.c[0]*b,a.c[1]*b,a.c[2]*b);}
m44 operator*(m44 a,float b){return m44(a.c[0]*b,a.c[1]*b,a.c[2]*b,a.c[3]*b);}
m44 operator*(float b,m44 a){return a*b;}
m33 operator*(float b,m33 a){return a*b;}
m22 operator*(float b,m22 a){return a*b;}
m44 operator+(m44 a,m44 b){return m44(a.c[0]+b.c[0],a.c[1]+b.c[1],a.c[2]+b.c[2],a.c[3]+b.c[3]);}
m22 transpose(m22 m){return m22(m.c[0].x,m.c[1].x,m.c[0].y,m.c[1].y);}
m33 transpose(m33 m){return m33(m.c[0].x,m.c[1].x,m.c[2].x,m.c[0].y,m.c[1].y,m.c[2].y,m.c[0].z,m.c[1].z,m.c[2].z);}

#define MIX(T,S) T mix_(T a,T b,T t){return a+(b-a)*t;}
#define MIXS(T,S) T mix_(T a,T b,S t){return a+(b-a)*t;}
MIX(float,float) MIX(float2,float) MIX(float3,float) MIX(float4,float) MIX(half,half) MIX(half2,half) MIX(half3,half) MIX(half4,half)
MIXS(float2,float) MIXS(float3,float) MIXS(float4,float) MIXS(half2,half) MIXS(half3,half) MIXS(half4,half)
#define EACH(F) F(float) F(float2) F(float3) F(float4) F(half) F(half2) F(half3) F(half4)
#define FR(T) T fract_(T x){return frac(x);}
#define RS(T) T rsqrt_(T x){return rsqrt(x);}
#define M3(T) T max3(T a,T b,T c){return max(a,max(b,c));} T min3(T a,T b,T c){return min(a,min(b,c));} T median3(T a,T b,T c){return max(min(a,b),min(max(a,b),c));}
EACH(FR) EACH(RS) EACH(M3)
float msl_select(float a,float b,bool c){return c?b:a;}
#define SEL(T,N) vector<T,N> msl_select(vector<T,N> a,vector<T,N> b,vector<bool,N> c){return select(c,b,a);} vector<T,N> msl_select(vector<T,N> a,vector<T,N> b,bool c){return select(vector<bool,N>(c),b,a);}
SEL(float,2) SEL(float,3) SEL(float,4) SEL(half,2) SEL(half,3) SEL(half,4) SEL(uint,2) SEL(uint,3) SEL(uint,4)
uint as_uint(float x){return asuint(x);} uint as_uint(int x){return uint(x);} float as_float(uint x){return asfloat(x);} float as_float(int x){return asfloat(x);} int as_int(float x){return asint(x);}
uint2 as_uint2(float2 x){return asuint(x);} uint4 as_uint4(float4 x){return asuint(x);} uint3 as_uint3(float3 x){return asuint(x);}
float length_squared(float2 v){return dot(v,v);} float length_squared(float3 v){return dot(v,v);}
float distance_squared(float2 a,float2 b){return dot(a-b,a-b);} float distance_squared(float3 a,float3 b){return dot(a-b,a-b);}
float copysign(float a,float b){return abs(a)*(asuint(b)>>31!=0?-1.f:1.f);}
float sincos(float x,out float c){c=cos(x);return sin(x);}

struct level { float v; __init(float x){v=x;} }
struct bias { float v; __init(float x){v=x;} }
struct gradient2d { float2 x,y; __init(float2 a,float2 b){x=a;y=b;} }
// Implicit detail only exists in the fragment stage. Elsewhere Metal reads the first level.
float4 tap(Texture2D<float4> t,SamplerState s,float2 p){ __stage_switch { case fragment: return t.Sample(s,p); default: return t.SampleLevel(s,p,0); } }
float4 tap(Texture2DArray<float4> t,SamplerState s,float3 p){ __stage_switch { case fragment: return t.Sample(s,p); default: return t.SampleLevel(s,p,0); } }
float4 tap(Texture3D<float4> t,SamplerState s,float3 p){ __stage_switch { case fragment: return t.Sample(s,p); default: return t.SampleLevel(s,p,0); } }
#define TEX2(E) struct tex2_##E { Texture2D<float4> t; \
  E##4 sample(SamplerState s,float2 p){return E##4(tap(t,s,p));} \
  E##4 sample(SamplerState s,float2 p,level l){return E##4(t.SampleLevel(s,p,l.v));} \
  E##4 sample(SamplerState s,float2 p,bias l){ __stage_switch { case fragment: return E##4(t.SampleBias(s,p,l.v)); default: return E##4(t.SampleLevel(s,p,0)); } } \
  E##4 sample(SamplerState s,float2 p,gradient2d g){return E##4(t.SampleGrad(s,p,g.x,g.y));} \
  E##4 gather(SamplerState s,float2 p){return E##4(t.Gather(s,p));} \
  E##4 read(uint2 p){return E##4(t.Load(int3(int2(p),0)));} E##4 read(uint2 p,uint l){return E##4(t.Load(int3(int2(p),int(l))));} \
  uint get_width(uint l=0){uint w,h,n;t.GetDimensions(l,w,h,n);return w;} uint get_height(uint l=0){uint w,h,n;t.GetDimensions(l,w,h,n);return h;} \
  uint get_num_mip_levels(){uint w,h,n;t.GetDimensions(0,w,h,n);return n;} };
#define TEX2A(E) struct tex2a_##E { Texture2DArray<float4> t; \
  E##4 sample(SamplerState s,float2 p,uint a){return E##4(tap(t,s,float3(p,a)));} \
  E##4 sample(SamplerState s,float2 p,uint a,level l){return E##4(t.SampleLevel(s,float3(p,a),l.v));} \
  E##4 sample(SamplerState s,float2 p,uint a,bias l){ __stage_switch { case fragment: return E##4(t.SampleBias(s,float3(p,a),l.v)); default: return E##4(t.SampleLevel(s,float3(p,a),0)); } } \
  E##4 sample(SamplerState s,float2 p,uint a,gradient2d g){return E##4(t.SampleGrad(s,float3(p,a),g.x,g.y));} \
  E##4 read(uint2 p,uint a){return E##4(t.Load(int4(int2(p),int(a),0)));} \
  uint get_width(uint l=0){uint w,h,e,n;t.GetDimensions(l,w,h,e,n);return w;} uint get_height(uint l=0){uint w,h,e,n;t.GetDimensions(l,w,h,e,n);return h;} };
#define TEX3(E) struct tex3_##E { Texture3D<float4> t; \
  E##4 sample(SamplerState s,float3 p){return E##4(tap(t,s,p));} \
  E##4 sample(SamplerState s,float3 p,level l){return E##4(t.SampleLevel(s,p,l.v));} \
  E##4 read(uint3 p){return E##4(t.Load(int4(int3(p),0)));} \
  uint get_width(){uint w,h,d;t.GetDimensions(w,h,d);return w;} uint get_height(){uint w,h,d;t.GetDimensions(w,h,d);return h;} uint get_depth(){uint w,h,d;t.GetDimensions(w,h,d);return d;} };
TEX2(float) TEX2(half) TEX2A(float) TEX2A(half) TEX3(float) TEX3(half)
// A filtered shadow test, less or equal. Qualcomm's drivers get the built-in one wrong in places, and Chrome replaces it
// for them in the same way: fetch the four texels around the point, compare them here and blend the answers.
#ifdef PLAIN
#define COMPARE(S,P,Z) t.SampleCmpLevelZero(S,P,Z)
#else
#define COMPARE(S,P,Z) shadowTest(t,P,Z)
#endif
float shadowTest(Texture2D<float> t,float2 p,float z){ uint w,h;t.GetDimensions(w,h); float2 size=float2(w,h),at=p*size-.5f,c=floor(at),f=at-c;
  float4 g=t.Gather(NEAREST,(c+1.f)/size); z=saturate(z); float4 r=float4(g.x>=z?1.f:0.f,g.y>=z?1.f:0.f,g.z>=z?1.f:0.f,g.w>=z?1.f:0.f);
  return lerp(lerp(r.w,r.z,f.x),lerp(r.x,r.y,f.x),f.y); }
// The same with a soft edge two texels wide each way.
float shadowTent(Texture2D<float> t,float2 p,float z){ uint w,h;t.GetDimensions(w,h); float2 size=float2(w,h),at=p*size-.5f,c=floor(at),f=at-c; z=saturate(z);
  float4 wx=float4(1.f-f.x,2.f-f.x,1.f+f.x,f.x),wy=float4(1.f-f.y,2.f-f.y,1.f+f.y,f.y); float2 a=c/size,b=(c+2.f)/size; float s=0;
  #define PART(P,X,Y) { float4 g=t.Gather(NEAREST,P); s+=Y.y*((g.x>=z?X.x:0.f)+(g.y>=z?X.y:0.f))+Y.x*((g.z>=z?X.y:0.f)+(g.w>=z?X.x:0.f)); }
  PART(a,wx.xy,wy.xy) PART(float2(b.x,a.y),wx.zw,wy.xy) PART(float2(a.x,b.y),wx.xy,wy.zw) PART(b,wx.zw,wy.zw)
  return s*(1.f/16.f); }
struct dep2_float { Texture2D<float> t; float tent(float2 p,float z){return shadowTent(t,p,z);} float quick_compare(SamplerComparisonState s,float2 p,float z){return t.SampleCmpLevelZero(s,p,z);} float4 gather(SamplerState s,float2 p){return t.Gather(s,p);}
  float sample(SamplerState s,float2 p){return t.SampleLevel(s,p,0);} float sample(SamplerState s,float2 p,level l){return t.SampleLevel(s,p,l.v);}
  float sample_compare(SamplerComparisonState s,float2 p,float z){return COMPARE(s,p,z);}
  float sample_compare(SamplerComparisonState s,float2 p,float z,level l){return COMPARE(s,p,z);}
  float read(uint2 p){return t.Load(int3(int2(p),0));}
  uint get_width(uint l=0){uint w,h;t.GetDimensions(w,h);return w;} uint get_height(uint l=0){uint w,h;t.GetDimensions(w,h);return h;} }
struct rwtex2_float { RWTexture2D<float4> t; void write(float4 v,uint2 p){t[p]=v;} uint get_width(){uint w,h;t.GetDimensions(w,h);return w;} uint get_height(){uint w,h;t.GetDimensions(w,h);return h;} }
struct rwtex2_half { RWTexture2D<float4> t; void write(half4 v,uint2 p){t[p]=float4(v);} uint get_width(){uint w,h;t.GetDimensions(w,h);return w;} uint get_height(){uint w,h;t.GetDimensions(w,h);return h;} }
struct rwtex2a_float { RWTexture2DArray<float4> t; void write(float4 v,uint2 p,uint a){t[uint3(p,a)]=v;} uint get_width(){uint w,h,d;t.GetDimensions(w,h,d);return w;} }
struct rwtex3_float { RWTexture3D<float4> t; void write(float4 v,uint3 p){t[p]=v;} uint get_width(){uint w,h,d;t.GetDimensions(w,h,d);return w;} }
struct rwtex3_half { RWTexture3D<float4> t; void write(half4 v,uint3 p){t[p]=float4(v);} uint get_width(){uint w,h,d;t.GetDimensions(w,h,d);return w;} uint get_height(){uint w,h,d;t.GetDimensions(w,h,d);return h;} uint get_depth(){uint w,h,d;t.GetDimensions(w,h,d);return d;} }
struct rotex2a_float { Texture2DArray<float4> t; float4 read(uint2 p,uint a){return t.Load(int4(int2(p),int(a),0));} uint get_width(){uint w,h,d;t.GetDimensions(w,h,d);return w;} }
struct rotex2_float { Texture2D<float4> t; float4 read(uint2 p){return t.Load(int3(int2(p),0));} uint get_width(){uint w,h;t.GetDimensions(w,h);return w;} uint get_height(){uint w,h;t.GetDimensions(w,h);return h;} }
struct rodep2_float { Texture2D<float> t; float read(uint2 p){return t.Load(int3(int2(p),0));} uint get_width(){uint w,h;t.GetDimensions(w,h);return w;} }
struct tex2_short { Texture2D<int4> t; int16_t4 read(uint2 p){return int16_t4(t.Load(int3(int2(p),0)));} uint get_width(){uint w,h;t.GetDimensions(w,h);return w;} uint get_height(){uint w,h;t.GetDimensions(w,h);return h;} }
static const int memory_order_relaxed = 0;
void atomic_fetch_or_explicit(uint *p,uint v,int o){InterlockedOr(*p,v);}
typealias dep2ms_float = Texture2DMS<float>;
