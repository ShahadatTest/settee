// Settee's original, standalone Win32 window placement worker (MIT).
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

internal static class WindowMover {
    [StructLayout(LayoutKind.Sequential)] internal struct Rect {
        public int Left, Top, Right, Bottom;
        public int Width { get { return Right-Left; } }
        public int Height { get { return Bottom-Top; } }
        public override string ToString() { return Left+","+Top+" "+Width+"x"+Height; }
    }
    internal delegate bool EnumCallback(IntPtr hwnd, IntPtr p);
    [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr value);
    [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr value);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumCallback callback,IntPtr p);
    [DllImport("user32.dll")] static extern bool IsWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsZoomed(IntPtr h);
    [DllImport("user32.dll")] static extern bool ShowWindowAsync(IntPtr h,int command);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h,out uint pid);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr h,StringBuilder s,int capacity);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h,out Rect rect);
    [DllImport("user32.dll")] static extern int GetSystemMetrics(int index);
    [DllImport("user32.dll",SetLastError=true)] static extern bool SetWindowPos(IntPtr h,IntPtr after,int x,int y,int w,int ht,uint flags);
    [DllImport("user32.dll",SetLastError=true)] static extern bool MoveWindow(IntPtr h,int x,int y,int w,int ht,bool repaint);
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int key);
    [DllImport("user32.dll", EntryPoint="GetWindowLongW")] static extern int GetWindowLong(IntPtr h,int index);
    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h,int attribute,out int value,int size);

    sealed class Options {
        public string Process, Log, Status, Control, Generation;
        public int X,Y,W,H,Timeout;
        public bool Auto,Once;
        public IntPtr Explicit;
        public static Options Parse(string[] args) {
            var d=new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
            if(args.Length%2!=0) throw new ArgumentException("Expected option/value pairs.");
            for(int i=0;i<args.Length;i+=2) d.Add(args[i],args[i+1]);
            var o=new Options {Process=d["--process"],Log=d["--log"],Status=d["--status"],Control=d["--control"],Generation=d["--generation"],
                X=Int(d,"--x"),Y=Int(d,"--y"),W=Int(d,"--width"),H=Int(d,"--height"),Timeout=Int(d,"--timeout"),Auto=bool.Parse(d["--auto"])};
            if(o.Process.Length==0||o.W<100||o.H<100||o.W>32768||o.H>32768||o.Timeout<1||o.Timeout>3600) throw new ArgumentException("Invalid target dimensions or timeout.");
            if(d.ContainsKey("--once")) o.Once=bool.Parse(d["--once"]);
            if(d.ContainsKey("--hwnd")) o.Explicit=new IntPtr(long.Parse(d["--hwnd"],CultureInfo.InvariantCulture));
            return o;
        }
        static int Int(Dictionary<string,string> d,string key) {return int.Parse(d[key],CultureInfo.InvariantCulture);}
    }
    sealed class Candidate {
        public IntPtr Handle; public uint Pid; public string Process,Title; public Rect Bounds; public bool Foreground,Full,Zoomed,Streamer,Generic;
    }
    static Options opt;
    static bool statusWritten;
    static void Log(string message) {
        try { File.AppendAllText(opt.Log,DateTime.Now.ToString("s",CultureInfo.InvariantCulture)+" [native mover] "+message+Environment.NewLine,Encoding.UTF8); } catch {}
    }
    static void Status(string message) {
        if(statusWritten)return;
        try { File.WriteAllText(opt.Status,message,new UTF8Encoding(false)); statusWritten=true; } catch(Exception e){Log("Status write failed: "+e.Message);}
    }
    static bool Current() {
        try {return File.ReadAllText(opt.Control).Trim()==opt.Generation;}catch{return false;}
    }
    static bool Held(int vk){return (GetAsyncKeyState(vk)&0x8000)!=0;}
    static bool Hotkey(int vk){return Held(0x11)&&Held(0x12)&&Held(vk);}
    static bool Belongs(IntPtr h,uint expectedPid=0) {
        uint pid;
        if(!IsWindow(h)||GetWindowThreadProcessId(h,out pid)==0||(expectedPid!=0&&pid!=expectedPid))return false;
        try { using(var p=Process.GetProcessById((int)pid))return p.ProcessName.StartsWith(opt.Process,StringComparison.OrdinalIgnoreCase); } catch{return false;}
    }
    static Candidate Inspect(IntPtr h,IntPtr foreground,int sw,int sh) {
        if(!IsWindowVisible(h)||IsIconic(h)||!Belongs(h))return null;
        int cloaked; if(DwmGetWindowAttribute(h,14,out cloaked,4)==0&&cloaked!=0)return null;
        Rect r;if(!GetWindowRect(h,out r)||r.Width<300||r.Height<200)return null;
        uint pid;GetWindowThreadProcessId(h,out pid);
        string name;try{using(var p=Process.GetProcessById((int)pid))name=p.ProcessName;}catch{return null;}
        var t=new StringBuilder(512);GetWindowText(h,t,t.Capacity);
        string title=t.ToString();
        bool generic=String.IsNullOrWhiteSpace(title)||String.Equals(title.Trim(),"GeForce NOW",StringComparison.OrdinalIgnoreCase)||String.Equals(title.Trim(),"NVIDIA GeForce NOW",StringComparison.OrdinalIgnoreCase)||String.Equals(title.Trim(),"GeForceNOW",StringComparison.OrdinalIgnoreCase);
        bool full=r.Left>=-16&&r.Left<=8&&r.Top>=-16&&r.Top<=8&&r.Right>=sw-8&&r.Bottom>=sh-8;
        return new Candidate {Handle=h,Pid=pid,Process=name,Title=title,Bounds=r,Foreground=h==foreground,Full=full,Zoomed=IsZoomed(h),Streamer=name.IndexOf("Streamer",StringComparison.OrdinalIgnoreCase)>=0,Generic=generic};
    }
    static DateTime nextScanReport=DateTime.MinValue;
    static Candidate Pick(bool manual,ref bool seenHome) {
        IntPtr fg=GetForegroundWindow();int sw=GetSystemMetrics(0),sh=GetSystemMetrics(1);
        if(opt.Explicit!=IntPtr.Zero)return Inspect(opt.Explicit,fg,sw,sh);
        var list=new List<Candidate>();EnumWindows(delegate(IntPtr h,IntPtr p){var c=Inspect(h,fg,sw,sh);if(c!=null)list.Add(c);return true;},IntPtr.Zero);
        if(DateTime.UtcNow>=nextScanReport) {
            Log("Detection scan: "+list.Count+" visible matching windows");
            foreach(var c in list)Log("Candidate "+c.Process+" hwnd "+c.Handle+" rect "+c.Bounds+" foreground="+c.Foreground+" full="+c.Full+" zoomed="+c.Zoomed+" streamer="+c.Streamer+" generic="+c.Generic);
            nextScanReport=DateTime.UtcNow.AddSeconds(10);
        }
        foreach(var c in list)if(c.Generic&&(!c.Full||c.Zoomed)&&!c.Streamer)seenHome=true;
        Candidate best=null;int score=-1;
        foreach(var c in list) {
            // Explicit hotkey selects only the focused target, even if already resized.
            if(manual) {if(c.Foreground)return c;continue;}
            if(!opt.Auto)continue;
            // Never choose a maximized catalogue. Display a game window as soon as
            // the streaming process is visible/full-screen, even without focus.
            bool popup=(GetWindowLong(c.Handle,-16)&unchecked((int)0x80000000))!=0;
            bool ready=!c.Zoomed && ((c.Streamer && (c.Full||c.Foreground)) || (c.Foreground&&c.Full&&(!c.Generic||seenHome||popup)));
            if(!ready)continue;
            int rank=(c.Streamer?100:0)+(c.Foreground?20:0)+(c.Full?10:0)+(!c.Generic?1:0);
            if(rank>score){score=rank;best=c;}
        }
        return best;
    }
    static bool Matches(Rect r) {
        return Math.Abs((long)r.Left-opt.X)<=3&&Math.Abs((long)r.Top-opt.Y)<=3&&Math.Abs((long)r.Right-(opt.X+opt.W))<=3&&Math.Abs((long)r.Bottom-(opt.Y+opt.H))<=3;
    }
    static int Run() {
        // Set the native thread to physical pixels regardless of parent PowerShell DPI state.
        SetProcessDpiAwarenessContext(new IntPtr(-4));
        if(SetThreadDpiAwarenessContext(new IntPtr(-4))==IntPtr.Zero)throw new InvalidOperationException("Cannot establish per-monitor DPI awareness.");
        Log("Started; display "+GetSystemMetrics(0)+"x"+GetSystemMetrics(1)+", target "+opt.X+","+opt.Y+" "+opt.W+"x"+opt.H+", auto="+opt.Auto+". Ctrl+Alt+F10 select; Ctrl+Alt+F11 stop.");
        bool seenHome=false,wasLocked=false;
        var deadline=DateTime.UtcNow.AddSeconds(opt.Timeout);
        var nextReport=DateTime.MinValue;
        IntPtr candidate=IntPtr.Zero;int stable=0,settled=0,attempts=0;Candidate target=null;
        while(Current()) {
            if(Hotkey(0x7A)) {Log("Lock stopped by hotkey.");Status("cancelled");return 0;}
            bool manual=Hotkey(0x79);
            if(target!=null&&(!Belongs(target.Handle,target.Pid)||!IsWindowVisible(target.Handle))) {
                Log("Game window closed or recreated; searching for replacement for 20 seconds.");
                target=null;candidate=IntPtr.Zero;stable=0;settled=0;attempts=0;
                if(wasLocked)deadline=DateTime.UtcNow.AddSeconds(20);
            }
            if(target==null) {
                if(DateTime.UtcNow>=deadline) {Log("No eligible game window before timeout.");Status("error:no eligible game window");return wasLocked?0:2;}
                var c=Pick(manual,ref seenHome);
                if(c==null){candidate=IntPtr.Zero;stable=0;}
                else {
                    if(c.Handle==candidate)stable++;else{candidate=c.Handle;stable=1;}
                    if(manual||opt.Explicit!=IntPtr.Zero||stable>=12){
                        target=c;settled=0;attempts=0;nextReport=DateTime.MinValue;
                        Log("Selected "+c.Process+" pid "+c.Pid+" hwnd "+c.Handle+" rect "+c.Bounds+".");
                        if(c.Zoomed)ShowWindowAsync(c.Handle,9);
                    }
                }
                Thread.Sleep(100);continue;
            }
            if(manual&&GetForegroundWindow()!=target.Handle) {
                var selection=Pick(true,ref seenHome);
                if(selection!=null){target=selection;settled=0;attempts=0;Log("Manually selected "+target.Process+" "+target.Bounds);}
            }
            // Never fight with minimization; resume when it is restored.
            if(IsIconic(target.Handle)){if(!wasLocked&&DateTime.UtcNow>=deadline){Log("Game window remained minimized.");Status("error:game window minimized");return 3;}Thread.Sleep(200);continue;}
            Rect r;
            if(GetWindowRect(target.Handle,out r)&&Matches(r)) {
                settled++;
                if(settled==15){Log("Pane locked: "+r);Status("positioned");wasLocked=true;if(opt.Once)return 0;}
            } else {
                settled=0;attempts++;
                if(IsZoomed(target.Handle))ShowWindowAsync(target.Handle,9);
                bool ok=SetWindowPos(target.Handle,IntPtr.Zero,opt.X,opt.Y,opt.W,opt.H,0x14);
                int error=ok?0:Marshal.GetLastWin32Error();
                // Different Win32 window managers can honor MoveWindow differently.
                if(attempts%10==0&&Belongs(target.Handle,target.Pid))MoveWindow(target.Handle,opt.X,opt.Y,opt.W,opt.H,true);
                if(DateTime.UtcNow>=nextReport){Rect actual;string description=GetWindowRect(target.Handle,out actual)?actual.ToString():"unavailable";Log("Requested "+opt.X+","+opt.Y+" "+opt.W+"x"+opt.H+"; actual "+description+"; SetWindowPos="+ok+" error="+error);nextReport=DateTime.UtcNow.AddSeconds(5);}
            }
            if(!wasLocked&&DateTime.UtcNow>=deadline) {Log("The game window did not retain the requested geometry.");Status("error:game window rejected requested geometry");return 3;}
            Thread.Sleep(100);
        }
        Log("Superseded by a newer launch.");Status("cancelled");return 0;
    }
    static int Main(string[] args) {
        try {opt=Options.Parse(args);return Run();}
        catch(Exception e) {if(opt!=null){Log(e.ToString());Status("error:"+e.Message);}return 1;}
    }
}
