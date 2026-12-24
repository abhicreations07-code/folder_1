// The progress of the installer: a thick bar with the percent in its middle and the time that is left under it.
// NSIS cannot do this by itself, because it stands still while it unpacks. A window without a frame lies over the page of the installer, belongs to it and goes with it. pcbar.exe <page window> <x> <y> <w> <h> <scale%> <KB in all> <unpack folder> <install folder>
using System;using System.Drawing;using System.Drawing.Drawing2D;using System.IO;using System.Runtime.InteropServices;using System.Windows.Forms;
static class Pc{
  [DllImport("user32.dll")]static extern IntPtr GetAncestor(IntPtr h,uint f);[DllImport("user32.dll")]static extern bool ClientToScreen(IntPtr h,ref Point q);[DllImport("user32.dll")]static extern bool IsIconic(IntPtr h);[DllImport("user32.dll")]static extern bool IsWindowVisible(IntPtr h);[DllImport("user32.dll")]static extern bool IsWindow(IntPtr h);
  class Own:IWin32Window{IntPtr h;public Own(IntPtr h){this.h=h;}public IntPtr Handle{get{return h;}}}static void Log(string x){try{File.AppendAllText(Path.Combine(Path.GetTempPath(),"pcbar.log"),DateTime.Now.ToString("HH:mm:ss.f ")+x+"\r\n");}catch{}}[DllImport("user32.dll")]static extern bool SetWindowPos(IntPtr h,IntPtr a,int x,int y,int w,int t,uint f);[DllImport("user32.dll")]static extern bool SetProcessDPIAware();
  class Bar:Form{
    IntPtr p,top0;int X,Y;bool seen=false;float k;double all;string a,b;DateTime t0=DateTime.Now;double shown=0,real=0;string left="Getting ready";Timer t=new Timer();int n=0;double lastReal=0;DateTime lastT=DateTime.Now;double rate=0,c0=-1,top=0;
    public Bar(IntPtr p,int x,int y,int w,int h,float k,double kb,string a,string b){this.p=p;X=x;Y=y;top0=GetAncestor(p,2);this.k=k;all=kb*1024;this.a=a;this.b=b;FormBorderStyle=FormBorderStyle.None;ShowInTaskbar=false;StartPosition=FormStartPosition.Manual;Size=new Size(w,h);BackColor=Color.FromArgb(14,15,17);DoubleBuffered=true;t.Interval=40;t.Tick+=Tick;}
    protected override bool ShowWithoutActivation{get{return true;}}
    protected override CreateParams CreateParams{get{var c=base.CreateParams;c.ExStyle|=0x08000000|0x00000080;return c;}}
    public void Follow(){var q=new Point(X,Y);ClientToScreen(p,ref q);if(q!=Location)Location=q;}
    public void Go(){t.Start();}
    static double SizeOf(string d){double s=0;try{foreach(var f in new DirectoryInfo(d).EnumerateFiles("*",SearchOption.AllDirectories))try{s+=f.Length;}catch{}}catch{}return s;}
    void Tick(object o,EventArgs e){if(!IsWindow(p)){Log("page gone at "+(int)(shown*100)+"%");Application.Exit();return;}if(IsWindowVisible(p))seen=true;else if(!IsIconic(top0)&&(seen||(DateTime.Now-t0).TotalSeconds>20)){Log("page hidden at "+(int)(shown*100)+"%");Application.Exit();return;}Follow();
      if(n++%10==0){double u=Math.Min(1,SizeOf(a)/all),c=Math.Min(1,SizeOf(b)/all);if(c0<0)c0=c;top=Math.Max(top,u);bool own=top>.9||c0<.3&&top<.02;double r=Math.Max(top*.82,own?(top>.9?.82+c*.17:c*.99):0);real=Math.Max(real,Math.Min(.99,r));
        double s=(DateTime.Now-t0).TotalSeconds;if(real>.04&&s>1.5){double q=s/real*(1-real);rate=rate==0?q:rate*.75+q*.25;int m=(int)Math.Ceiling(rate);left=real>=.985?"Finishing":m<=5?"A few seconds left":m<60?"About "+(m+4)/5*5+" seconds left":"About "+Math.Round(m/60.0)+(m<90?" minute left":" minutes left");}}
      // it never jumps: it follows the true value softly, and creeps on a little while nothing is reported
      double want=Math.Max(real,Math.Min(real+.03,shown+.0004));shown+=(want-shown)*.10;Invalidate();}
    static GraphicsPath Round(RectangleF r,float q){var g=new GraphicsPath();float d=Math.Min(q*2,Math.Min(r.Width,r.Height));g.AddArc(r.X,r.Y,d,d,180,90);g.AddArc(r.Right-d,r.Y,d,d,270,90);g.AddArc(r.Right-d,r.Bottom-d,d,d,0,90);g.AddArc(r.X,r.Bottom-d,d,d,90,90);g.CloseFigure();return g;}
    protected override void OnPaint(PaintEventArgs e){var g=e.Graphics;g.SmoothingMode=SmoothingMode.AntiAlias;g.TextRenderingHint=System.Drawing.Text.TextRenderingHint.ClearTypeGridFit;float h=30*k;var r=new RectangleF(.5f,.5f,Width-1.5f,h);
      using(var q=Round(r,h/2)){using(var br=new SolidBrush(Color.FromArgb(38,38,41)))g.FillPath(br,q);g.SetClip(q);float w=(float)(r.Width*shown);var fr=new RectangleF(r.X,r.Y,Math.Max(1,w),r.Height);
        using(var br=new LinearGradientBrush(new RectangleF(0,0,10,h+2),Color.FromArgb(246,246,248),Color.FromArgb(196,196,202),90f))g.FillRectangle(br,fr);g.ResetClip();
        using(var f=new Font("Segoe UI",15*k,FontStyle.Bold,GraphicsUnit.Pixel))using(var c=new StringFormat{Alignment=StringAlignment.Center,LineAlignment=StringAlignment.Center}){string s=(int)Math.Floor(shown*100+.0001)+"%";var tr=new RectangleF(r.X,r.Y,r.Width,r.Height+1);
          // white letters on the empty part, black ones on the full part
          g.DrawString(s,f,Brushes.White,tr,c);var st=g.Save();g.SetClip(fr);using(var bk=new SolidBrush(Color.FromArgb(20,20,22)))g.DrawString(s,f,bk,tr,c);g.Restore(st);}
        using(var pn=new Pen(Color.FromArgb(70,70,75)))g.DrawPath(pn,q);}
      using(var f=new Font("Segoe UI",14*k,FontStyle.Regular,GraphicsUnit.Pixel))using(var br=new SolidBrush(Color.FromArgb(165,166,172)))using(var c=new StringFormat{Alignment=StringAlignment.Center}){g.DrawString(left,f,br,new RectangleF(0,h+8*k,Width,24*k),new StringFormat());string z=Math.Round(all*shown/1048576)+" of "+Math.Round(all/1048576)+" MB";c.Alignment=StringAlignment.Far;g.DrawString(z,f,br,new RectangleF(0,h+8*k,Width-1,24*k),c);}}
  }
  [STAThread]static void Main(string[] v){try{SetProcessDPIAware();var p=new IntPtr(long.Parse(v[0]));int x=int.Parse(v[1]),y=int.Parse(v[2]),w=int.Parse(v[3]),h=int.Parse(v[4]);float k=int.Parse(v[5])/100f;
    Log("start "+string.Join(" ",v));var f=new Bar(p,x,y,w,h,k,double.Parse(v[6]),v[7],v[8]);f.Follow();f.Load+=(o,e)=>f.Follow();f.Shown+=(o,e)=>{f.Follow();f.Go();Log("shown at "+f.Location+" "+f.Size);};f.Show(new Own(GetAncestor(p,2)));Application.Run();Log("end");}catch(Exception e){Log(e.ToString());}}
}
