// Independent native window embedding. Preserve original top-level state on detach.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows.Forms;

internal static class NativeDock {
    internal const int GWL_STYLE=-16, GWL_EXSTYLE=-20;
    internal const uint WS_CHILD=0x40000000, WS_POPUP=0x80000000, WS_FRAME=0x00CF0000, WS_APPWINDOW=0x00040000;
    [StructLayout(LayoutKind.Sequential)] internal struct RECT { public int Left,Top,Right,Bottom; public int Width {get{return Right-Left;}} public int Height {get{return Bottom-Top;}} }
    internal delegate bool EnumFn(IntPtr h,IntPtr p);
    [DllImport("user32.dll")] internal static extern bool SetProcessDpiAwarenessContext(IntPtr value);
    [DllImport("user32.dll")] internal static extern IntPtr SetThreadDpiAwarenessContext(IntPtr value);
    [DllImport("user32.dll")] internal static extern IntPtr GetWindowDpiAwarenessContext(IntPtr h);
    [DllImport("user32.dll")] internal static extern bool AreDpiAwarenessContextsEqual(IntPtr a,IntPtr b);
    [DllImport("user32.dll",SetLastError=true)] internal static extern IntPtr SetParent(IntPtr child,IntPtr parent);
    [DllImport("user32.dll")] internal static extern IntPtr GetParent(IntPtr h);
    [DllImport("user32.dll")] internal static extern IntPtr GetAncestor(IntPtr h,uint flags);
    [DllImport("user32.dll")] internal static extern bool IsWindow(IntPtr h);
    [DllImport("user32.dll")] internal static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] internal static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] internal static extern bool IsZoomed(IntPtr h);
    [DllImport("user32.dll")] internal static extern bool ShowWindow(IntPtr h,int cmd);
    [DllImport("user32.dll")] internal static extern bool ShowWindowAsync(IntPtr h,int cmd);
    [DllImport("user32.dll")] internal static extern bool EnumWindows(EnumFn callback,IntPtr p);
    [DllImport("user32.dll")] internal static extern bool GetWindowRect(IntPtr h,out RECT r);
    [DllImport("user32.dll")] internal static extern bool GetClientRect(IntPtr h,out RECT r);
    [DllImport("user32.dll")] internal static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] internal static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] internal static extern short GetAsyncKeyState(int vk);
    [DllImport("user32.dll")] internal static extern uint GetWindowThreadProcessId(IntPtr h,out uint pid);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] internal static extern int GetWindowText(IntPtr h,StringBuilder text,int n);
    [DllImport("user32.dll",EntryPoint="GetWindowLongW",SetLastError=true)] internal static extern int GetWindowLong(IntPtr h,int index);
    [DllImport("user32.dll",EntryPoint="SetWindowLongW",SetLastError=true)] internal static extern int SetWindowLong(IntPtr h,int index,int value);
    [DllImport("user32.dll",SetLastError=true)] internal static extern bool SetWindowPos(IntPtr h,IntPtr after,int x,int y,int w,int height,uint flags);
    [DllImport("user32.dll")] internal static extern IntPtr GetWindow(IntPtr h,uint cmd);
    [DllImport("user32.dll")] internal static extern bool PostMessage(IntPtr h,uint message,IntPtr w,IntPtr l);
    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h,int attribute,out int value,int size);

    internal sealed class Candidate {
        public IntPtr Handle; public uint Pid; public string Name,Title; public RECT Rect; public bool Foreground,Full,Streamer;
        public int Score {get {return (Streamer?100:0)+(Full?50:0)+(Foreground?20:0)+(int)Math.Min(10,(long)Rect.Width*Rect.Height/1000000);}}
    }
    internal static bool MatchesProcess(IntPtr h,string prefix,uint expected=0) {
        uint pid;if(!IsWindow(h)||GetWindowThreadProcessId(h,out pid)==0||(expected!=0&&expected!=pid))return false;
        try{using(var p=Process.GetProcessById((int)pid))return p.ProcessName.StartsWith(prefix,StringComparison.OrdinalIgnoreCase);}catch{return false;}
    }
    internal static List<Candidate> Find(string prefix) {
        var list=new List<Candidate>();IntPtr fg=GetForegroundWindow();
        EnumWindows(delegate(IntPtr h,IntPtr p){
            if(!IsWindowVisible(h)||IsIconic(h)||!MatchesProcess(h,prefix))return true;
            if(GetWindow(h,4)!=IntPtr.Zero||(GetWindowLong(h,GWL_EXSTYLE)&0x80)!=0)return true; // owned dialogs/tool windows
            int cloaked;if(DwmGetWindowAttribute(h,14,out cloaked,4)==0&&cloaked!=0)return true;
            RECT r;if(!GetWindowRect(h,out r)||r.Width<300||r.Height<200)return true;
            uint pid;GetWindowThreadProcessId(h,out pid);
            string name;try{using(var proc=Process.GetProcessById((int)pid))name=proc.ProcessName;}catch{return true;}
            var title=new StringBuilder(256);GetWindowText(h,title,title.Capacity);
            Rectangle screen=Screen.FromHandle(h).Bounds;
            list.Add(new Candidate{Handle=h,Pid=pid,Name=name,Title=title.ToString(),Rect=r,Foreground=h==fg,Full=r.Width>=screen.Width-16&&r.Height>=screen.Height-16,Streamer=name.IndexOf("Streamer",StringComparison.OrdinalIgnoreCase)>=0});
            return true;
        },IntPtr.Zero);
        list.Sort((a,b)=>b.Score.CompareTo(a.Score));return list;
    }
    internal sealed class Attachment {
        public readonly Candidate Target;public readonly IntPtr Pane;public bool Embedded,FallbackHidden;
        readonly int style,exStyle;readonly RECT bounds;
        readonly bool compatibility;bool framePending;Rectangle lastRequested;DateTime nextRetry;
        public Attachment(Candidate c,IntPtr pane,bool compatibilityMode=false){Target=c;Pane=pane;compatibility=compatibilityMode;style=GetWindowLong(c.Handle,GWL_STYLE);exStyle=GetWindowLong(c.Handle,GWL_EXSTYLE);GetWindowRect(c.Handle,out bounds);}
        public bool Alive {get{return MatchesProcess(Target.Handle,Target.Name,Target.Pid);}}
        public bool Attach(Action<string> log) {
            if(!Alive||!IsWindow(Pane))return false;
            IntPtr h=Target.Handle;
            if(IsZoomed(h)||IsIconic(h)){if(compatibility)ShowWindowAsync(h,9);else ShowWindow(h,9);}
            framePending=true;nextRetry=DateTime.MinValue;
            if(compatibility){
                // No SetParent, ownership changes, input hooks, or input queue attachment.
                SetWindowLong(h,GWL_STYLE,unchecked((int)((uint)style&~WS_FRAME)));
                log("Compatibility overlay: independent "+Target.Name+" hwnd "+h);
                return true;
            }
            if(!AreDpiAwarenessContextsEqual(GetWindowDpiAwarenessContext(h),GetWindowDpiAwarenessContext(Pane)))log("DPI contexts differ; attempting native embedding.");
            SetWindowLong(h,GWL_STYLE,unchecked((int)(((uint)style&~(WS_POPUP|WS_FRAME))|WS_CHILD)));
            SetWindowLong(h,GWL_EXSTYLE,unchecked((int)((uint)exStyle&~WS_APPWINDOW)));
            SetParent(h,Pane);
            Embedded=GetParent(h)==Pane;
            if(!Embedded){int error=Marshal.GetLastWin32Error();RestoreStyles();SetWindowLong(h,GWL_STYLE,unchecked((int)((uint)style&~WS_FRAME)));log("SetParent failed ("+error+"); using compatibility placement.");}
            else log("Embedded "+Target.Name+" hwnd "+h+" into pane "+Pane);
            return true;
        }
        void RestoreStyles() {
            if(!Alive)return;
            SetWindowLong(Target.Handle,GWL_STYLE,style);SetWindowLong(Target.Handle,GWL_EXSTYLE,exStyle);
        }
        public void Fit(Rectangle screenBounds,bool visible,Action<string> log) {
            if(!Alive)return;
            IntPtr h=Target.Handle;
            if(Embedded&&GetParent(h)!=Pane){log("Client detached itself; attempting to reattach.");Attach(log);}
            if(Embedded) {
                RECT r;if(!GetClientRect(Pane,out r)||r.Width<1||r.Height<1)return;
                RECT actual;GetWindowRect(h,out actual);
                if(framePending||actual.Width!=r.Width||actual.Height!=r.Height||actual.Left!=screenBounds.Left||actual.Top!=screenBounds.Top){
                    if(!ShouldFit(screenBounds))return;
                    // Only request frame recalculation when the style initially changes.
                    SetWindowPos(h,IntPtr.Zero,0,0,r.Width,r.Height,0x4014u|(framePending?0x20u:0u));
                    framePending=false;
                }
                return;
            }
            if(!visible){if(!FallbackHidden){ShowWindowAsync(h,0);FallbackHidden=true;}return;}
            if(FallbackHidden){ShowWindowAsync(h,4);FallbackHidden=false;framePending=true;}
            RECT curr;GetWindowRect(h,out curr);
            if(framePending||curr.Left!=screenBounds.Left||curr.Top!=screenBounds.Top||curr.Width!=screenBounds.Width||curr.Height!=screenBounds.Height){
                if(!ShouldFit(screenBounds))return;
                bool ok=SetWindowPos(h,IntPtr.Zero,screenBounds.X,screenBounds.Y,screenBounds.Width,screenBounds.Height,0x4214u|(framePending?0x20u:0u));
                framePending=false;
                if(!ok)log("Compatibility placement failed: "+Marshal.GetLastWin32Error());
            }
        }
        bool ShouldFit(Rectangle requested){
            if(!framePending&&requested==lastRequested&&DateTime.UtcNow<nextRetry)return false;
            lastRequested=requested;nextRetry=DateTime.UtcNow.AddMilliseconds(1000);return true;
        }
        public void Raise(){
            // Raise only on a group foreground transition, never continuously or topmost.
            if(!Embedded&&!FallbackHidden&&Alive)SetWindowPos(Target.Handle,IntPtr.Zero,0,0,0,0,0x4213);
        }
        public void Detach(bool restoreBounds) {
            if(!Alive)return;
            IntPtr h=Target.Handle;
            if(GetParent(h)==Pane)SetParent(h,IntPtr.Zero);
            RestoreStyles();
            if(FallbackHidden)ShowWindowAsync(h,4);
            if(restoreBounds)SetWindowPos(h,IntPtr.Zero,bounds.Left,bounds.Top,bounds.Width,bounds.Height,compatibility?0x4234u:0x34u);
            else SetWindowPos(h,IntPtr.Zero,0,0,0,0,compatibility?0x4237u:0x37u);
            Embedded=false;
        }
        public void Close(){if(Alive){Detach(false);PostMessage(Target.Handle,0x10,IntPtr.Zero,IntPtr.Zero);}}
    }
}
