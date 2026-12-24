// Heavy sound work away from the screen: noise removal, speed without changing the voice, pitch.
onmessage=e=>{const{id,L,R,rate,speed,pitch,nr,curve,ms}=e.data;let c=[L,R];
  try{if(nr>.01)c=c.map(x=>clean(x,rate,nr));if(speed!==1||pitch!==1||curve)c=stretch(c[0],c[1],rate,speed,pitch,curve,ms);}catch(x){postMessage({id,error:String(x)});return;}
  postMessage({id,L:c[0],R:c[1]},[c[0].buffer,c[1].buffer]);};

const N=2048,HOP=N/4,H=N/2+1,cosT=new Float32Array(N/2),sinT=new Float32Array(N/2);for(let i=0;i<N/2;i++){cosT[i]=Math.cos(2*Math.PI*i/N);sinT[i]=Math.sin(2*Math.PI*i/N);}
function fft(re,im,back){let j=0;for(let i=1;i<N;i++){let b=N>>1;while(j&b){j^=b;b>>=1;}j^=b;if(i<j){let a=re[i];re[i]=re[j];re[j]=a;a=im[i];im[i]=im[j];im[j]=a;}}
  for(let len=2;len<=N;len<<=1){const h=len/2,st=N/len;for(let i=0;i<N;i+=len)for(let k=0;k<h;k++){const c=cosT[k*st],s=back?sinT[k*st]:-sinT[k*st],a=i+k,b=a+h,xr=re[b]*c-im[b]*s,xi=re[b]*s+im[b]*c;re[b]=re[a]-xr;im[b]=im[a]-xi;re[a]+=xr;im[a]+=xi;}}
  if(back)for(let i=0;i<N;i++){re[i]/=N;im[i]/=N;}}
/** Steady noise: for every pitch the quietest level of the last seconds is taken as noise and held back. */
function clean(x,rate,amount){const out=new Float32Array(x.length+N*2),win=new Float32Array(N),re=new Float32Array(N),im=new Float32Array(N),sm=new Float32Array(H),cur=new Float32Array(H),g=new Float32Array(H).fill(1),past=[0,1,2].map(()=>new Float32Array(H).fill(1e30));
  for(let i=0;i<N;i++)win[i]=Math.sqrt(.5-.5*Math.cos(2*Math.PI*i/N));const span=Math.max(8,Math.floor(rate*.7/HOP)),low=.32-.27*amount,over=1.5+2.2*amount;
  // a first look at the start, so that the noise is already known at the first word
  const run=(at,write)=>{for(let i=0;i<N;i++){const p=at+i;re[i]=(p>=0&&p<x.length?x[p]:0)*win[i];im[i]=0;}fft(re,im,false);fr++;
    for(let k=0;k<H;k++){const p=re[k]*re[k]+im[k]*im[k];sm[k]=fr===1?p:sm[k]*.82+p*.18;cur[k]=fr%span===1?sm[k]:Math.min(cur[k],sm[k]);}
    if(fr%span===0){const t=past[2];past[2]=past[1];past[1]=past[0];t.set(cur);past[0]=t;}
    for(let k=0;k<H;k++){const fl=Math.min(cur[k],past[0][k],past[1][k],past[2][k]),p=re[k]*re[k]+im[k]*im[k],q=Math.sqrt(Math.max(0,1-over*1.9*fl/Math.max(1e-12,p*.5+sm[k]*.5)));g[k]=q>g[k]?g[k]*.35+q*.65:g[k]*.78+q*.22;}
    if(!write)return;for(let k=0;k<H;k++){const v=Math.max(low,(g[Math.max(0,k-1)]+g[k]*2+g[Math.min(H-1,k+1)])/4);re[k]*=v;im[k]*=v;if(k>0&&k<N/2){re[N-k]=re[k];im[N-k]=-im[k];}}
    fft(re,im,true);for(let i=0;i<N;i++)if(at+i>=0)out[at+i]+=re[i]*win[i]*.5;};
  let fr=0;for(let at=0;at<Math.min(x.length,rate*3);at+=HOP)run(at,false);fr=span*4;for(let at=-N+HOP;at<x.length;at+=HOP)run(at,true);return out.slice(0,x.length);}

/** Pieces are laid over one another where their waves agree; then the pitch step. */
function stretch(L,R,rate,speed,pitch,curve,ms){const hop=Math.floor(rate*.022),ov=Math.floor(rate*.010),look=Math.floor(rate*.009),go=hop*speed/pitch,len=L.length,full=curve?ms/1000*rate:len/speed,mid=Math.ceil(full*pitch)+hop*2,A=new Float32Array(mid+hop),B=new Float32Array(mid+hop);
  const at=(X,i)=>i>=0&&i<len?X[i]:0;let pos=0,next=-1,o=0;
  while(o<mid){let a=Math.floor(pos);if(next>=0){let best=a,top=-1e9;for(let d=-look;d<=look;d+=3){const s=a+d;if(s<0)continue;let x=0,e=1e-6;for(let i=0;i<ov;i+=3){const u=at(L,s+i)+at(R,s+i);x+=u*(at(L,next+i)+at(R,next+i));e+=u*u;}const m=x/Math.sqrt(e);if(m>top){top=m;best=s;}}a=best;}
    for(let i=0;i<hop&&o+i<A.length;i++){let l=at(L,a+i),r=at(R,a+i);if(next>=0&&i<ov){const w=i/ov;l=at(L,next+i)*(1-w)+l*w;r=at(R,next+i)*(1-w)+r*w;}A[o+i]=l;B[o+i]=r;}
    o+=hop;next=a+hop;pos+=curve?hop/pitch*curve[Math.max(0,Math.min(curve.length-1,Math.round(pos/rate*100)))]:go;}
  const n=Math.floor(full);if(pitch===1)return[A.slice(0,n),B.slice(0,n)];
  const out=[new Float32Array(n),new Float32Array(n)];[A,B].forEach((X,c)=>{for(let i=0;i<n;i++){const x=i*pitch,q=Math.floor(x),w=x-q,a=X[Math.max(0,q-1)]||0,b=X[q]||0,d=X[q+1]||0,e=X[q+2]||0;out[c][i]=b+.5*w*(d-a+w*(2*a-5*b+4*d-e+w*(3*(b-d)+e-a)));}});return out;}
