// Telugu for Anu fonts: these fonts know no Unicode, every letter is put together from signs lying at other places.
import M from'./anudata.js';
const con=c=>c>='\u0C15'&&c<='\u0C39'||c>='\u0C58'&&c<='\u0C5A',vow=c=>c>='\u0C3E'&&c<='\u0C4C'||c==='\u0C55'||c==='\u0C56'||c==='\u0C62'||c==='\u0C63',V='\u0C4D',SSA='\u0C37';
/** Latin letters and most other signs of the keyboard lie where the font has Telugu pieces: they are sent to a small Latin font at U+E000. */
const latin=c=>{const n=c.charCodeAt(0);return n>32&&n<127&&!(n>=48&&n<=57)&&c!=='.'?String.fromCharCode(0xE000+n):c;};
/** Unicode Telugu -> signs of an Anu 7 font (as Windows-1252 letters). right: this font draws the ra under the letter to its right side. */
export function toAnu(s,right,cut=[],fit=null){s=s.normalize('NFC').replace(/\u0C46\u0C56/g,'\u0C48').replace(/[\u200D\uFEFF]/g,'');let o='',i=0;
  while(i<s.length){const c=s[i];cut.push(o.length);
    if(!con(c)){i++;if(c==='\u200C')continue;o+=c.charCodeAt(0)>=0xC00&&c.charCodeAt(0)<=0xC7F||'‘’“”।॥'.includes(c)?M[c]??'':latin(c);continue;}
    const L=[c];i++;while(s[i]===V&&s[i+1]&&con(s[i+1])){L.push(s[i+1]);i+=2;}
    let v='';if(s[i]===V){v=V;i++;}else while(s[i]&&vow(s[i]))v+=s[i++];
    // ready-made letters, the special ksha, then letter and vowel sign together
    let b,rest=L.slice(1);const all=L.join(V)+v;if(all==='శ్రీ'||all==='ష్ట్ర'||all==='స్త్ర'){o+=M[all];continue;}
    let u='';
    if(c==='\u0C15'&&rest[0]===SSA&&rest[1]==='\u0C2E'){b=M[c+v]??(M[c]+(M[v]??''));u='\u00EB';rest=rest.slice(2);} // ksh-ma has one sign of its own, so that nothing lies on top of another
    else if(c==='\u0C15'&&rest[0]===SSA){const k=c+V+SSA;b=M[k+v]??(M[k]+(M[v]??''));rest.shift();}else b=M[c+v]??((M[c]??'')+(M[v]??''));
    // these fonts have no small jha: the letters stand side by side
    if(rest.includes('\u0C1D')){o+=(M[c+V]??'')+(M['\u0C1D'+v]??'');continue;}
    let ra=false;const low=u?[u]:[];for(const x of rest){if(x==='\u0C30'&&!ra)ra=true;else low.push(M[V+x]??(x==='\u0C22'?M[V+'\u0C21']:'')??'');}
    const r=ra?M[V+'\u0C30']:'';if(right&&r)low.push(r);const pre=right?'':r;o+=pre+b+(fit&&(low.length>1||low.length&&(pre||c==='\u0C15'&&L[1]===SSA))?fit(pre,b,low):low.join(''));}
  return o;}
