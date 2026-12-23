// Settee workspace shell. Native clients stay top-level to preserve rendering and input.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Web.Script.Serialization;
using System.Windows.Forms;

internal sealed class WorkspaceHost : Form {
    public sealed class Pane {
        public int index,x,y,width,height;
        public string name,process,role;
    }
    public sealed class Layout {
        public string name,profileId,script,session,log,moverControl;
        public int width,height;
        public Pane[] panes;
    }
    [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr value);
    [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr value);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h,IntPtr after,int x,int y,int w,int ht,uint flags);
    [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr h,int id,uint modifiers,uint key);
    [DllImport("user32.dll")] static extern bool UnregisterHotKey(IntPtr h,int id);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumFn callback,IntPtr p);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h,out uint pid);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h,uint msg,IntPtr w,IntPtr l);
    delegate bool EnumFn(IntPtr h,IntPtr p);
    readonly Layout layout;
    readonly Timer timer=new Timer();
    readonly Dictionary<int,Label> labels=new Dictionary<int,Label>();
    readonly List<Control> menuControls=new List<Control>();
    bool menu,closing;
    const int Hotkey=1;
    string FileFor(Pane p,string suffix){return Path.Combine(layout.session,"pane-"+p.index+"."+suffix);}
    static string Read(string path){try{return File.ReadAllText(path).Trim();}catch{return "";}}
    static void Write(string path,string value){File.WriteAllText(path,value);}
    void Log(string s){try{File.AppendAllText(layout.log,DateTime.Now.ToString("s")+" [workspace] "+s+Environment.NewLine);}catch{}}
    WorkspaceHost(Layout l) {
        layout=l;
        Text="Settee — "+l.name;
        StartPosition=FormStartPosition.Manual; FormBorderStyle=FormBorderStyle.None;
        AutoScaleMode=AutoScaleMode.None;
        Bounds=new Rectangle(0,0,l.width,l.height); BackColor=Color.FromArgb(13,17,23);
        ForeColor=Color.White; ShowInTaskbar=true; KeyPreview=true;
        foreach(Pane p in l.panes) {
            var panel=new Panel {Bounds=new Rectangle(p.x,p.y,p.width,p.height),BackColor=Color.FromArgb(21,28,37)};
            panel.Padding=new Padding(2);
            var table=new TableLayoutPanel{Dock=DockStyle.Fill,ColumnCount=1,RowCount=3,BackColor=Color.FromArgb(16,20,26)};
            table.RowStyles.Add(new RowStyle(SizeType.Percent,50));
            table.RowStyles.Add(new RowStyle(SizeType.AutoSize));
            table.RowStyles.Add(new RowStyle(SizeType.Percent,50));
            var content=new FlowLayoutPanel{Dock=DockStyle.Fill,AutoSize=true,FlowDirection=FlowDirection.TopDown,WrapContents=false,Padding=new Padding(24)};
            var title=new Label{Text=String.IsNullOrEmpty(p.name)?"Unused pane":p.name,AutoSize=true,Font=new Font("Segoe UI",24,FontStyle.Bold),ForeColor=Color.FromArgb(240,244,250)};
            var state=new Label{Text=String.IsNullOrEmpty(p.process)?"": "Waiting to start…",AutoSize=true,Font=new Font("Segoe UI",14),ForeColor=Color.FromArgb(174,185,199)};
            labels[p.index]=state;content.Controls.Add(title);content.Controls.Add(state);
            if(!String.IsNullOrEmpty(p.process)) {
                var open=Button("Open / reconnect",delegate{StartPane(p);});
                var close=Button("Close source",delegate{StopPane(p,true);});
                content.Controls.Add(open);content.Controls.Add(close);menuControls.Add(open);menuControls.Add(close);
            }
            table.Controls.Add(content,0,1);panel.Controls.Add(table);Controls.Add(panel);
        }
        var bar=new FlowLayoutPanel{Dock=DockStyle.Top,Height=58,BackColor=Color.FromArgb(32,40,52),Padding=new Padding(8),FlowDirection=FlowDirection.LeftToRight};
        bar.Controls.Add(new Label{Text="Settee  ·  "+l.name,AutoSize=true,Font=new Font("Segoe UI",15,FontStyle.Bold),Margin=new Padding(8,10,24,0)});
        bar.Controls.Add(Button("Return to gaming",delegate{HideMenu();}));
        bar.Controls.Add(Button("End session",delegate{Close();}));
        bar.Controls.Add(new Label{Text="Ctrl + Alt + F12  ·  Workspace menu",AutoSize=true,Margin=new Padding(12,13,0,0),ForeColor=Color.Silver});
        Controls.Add(bar);bar.BringToFront();menuControls.Add(bar);
        foreach(Control c in menuControls)c.Visible=false;
        timer.Interval=500;timer.Tick+=delegate{UpdateState();};timer.Start();
    }
    static Button Button(string title,Action action) {
        var b=new Button{Text=title,AutoSize=true,FlatStyle=FlatStyle.Flat,BackColor=Color.FromArgb(44,55,68),ForeColor=Color.White,Padding=new Padding(8,4,8,4),Margin=new Padding(4,4,4,4)};
        b.Click+=delegate{action();};return b;
    }
    protected override void OnShown(EventArgs e) {
        base.OnShown(e);
        if(!RegisterHotKey(Handle,Hotkey,0x4003,0x7B))Log("Could not register Ctrl+Alt+F12; click an exposed pane or use taskbar to access workspace.");
        Write(Path.Combine(layout.session,"ready"),Handle.ToInt64().ToString());
        Log("Workspace ready: "+layout.width+"x"+layout.height);
        // Start visible behind clients; do not keep an overlay over gameplay.
        HideMenu();
    }
    void UpdateState() {
        if(Read(Path.Combine(layout.session,"stop"))=="stop"){closing=true;Close();return;}
        foreach(Pane p in layout.panes) {
            if(String.IsNullOrEmpty(p.process))continue;
            var status=Read(FileFor(p,"status"));
            if(status.Length>0)labels[p.index].Text=status;
            if(status=="Client window ready."||status=="Game window ready.") {
                if(Windows(p).Count==0)labels[p.index].Text="Source closed. Open from the workspace menu.";
            }
        }
    }
    List<IntPtr> Windows(Pane p) {
        var result=new List<IntPtr>();
        if(String.IsNullOrEmpty(p.process))return result;
        EnumWindows(delegate(IntPtr h,IntPtr arg){
            if(!IsWindowVisible(h))return true;
            uint pid;GetWindowThreadProcessId(h,out pid);
            try{using(var proc=Process.GetProcessById((int)pid)) {
                if(proc.ProcessName.StartsWith(p.process,StringComparison.OrdinalIgnoreCase))result.Add(h);
            }}catch{}
            return true;
        },IntPtr.Zero);
        return result;
    }
    void StartPane(Pane p) {
        if(Read(FileFor(p,"busy"))=="busy"){labels[p.index].Text="Source is starting. Close it first to cancel.";return;}
        try {
            if(File.Exists(FileFor(p,"cancel")))File.Delete(FileFor(p,"cancel"));
            Write(FileFor(p,"status"),"Starting…");Write(FileFor(p,"busy"),"busy");
            var info=new ProcessStartInfo("powershell.exe","-NoLogo -NoProfile -STA -WindowStyle Hidden -ExecutionPolicy RemoteSigned -File \""+layout.script+"\" -ProfileId "+layout.profileId+" -PaneIndex "+p.index+" -WorkspaceSession \""+layout.session+"\"");
            info.UseShellExecute=false;info.CreateNoWindow=true;
            Process.Start(info);HideMenu();
        }catch(Exception ex){try{File.Delete(FileFor(p,"busy"));}catch{}labels[p.index].Text=ex.Message;Log(ex.Message);}
    }
    void StopPane(Pane p,bool explicitClose) {
        if(String.IsNullOrEmpty(p.process))return;
        Write(FileFor(p,"cancel"),"cancel");
        // Only stop the exact mover generation started by this workspace.
        string generation=Read(FileFor(p,"mover"));
        if(generation.Length>0&&Read(layout.moverControl)==generation)Write(layout.moverControl,"stop");
        if(explicitClose||Read(FileFor(p,"owned"))=="yes") {
            foreach(IntPtr h in Windows(p))PostMessage(h,0x0010,IntPtr.Zero,IntPtr.Zero);
            Log("Requested graceful close for "+p.name);
        }
        Write(FileFor(p,"status"),"Source closed.");
    }
    void ShowMenu() {
        menu=true;foreach(Control c in menuControls)c.Visible=true;
        TopMost=true;Activate();BringToFront();UpdateState();
    }
    void HideMenu() {
        menu=false;foreach(Control c in menuControls)c.Visible=false;
        TopMost=false;
        var managed=new HashSet<IntPtr>();
        foreach(Pane p in layout.panes)foreach(IntPtr h in Windows(p))managed.Add(h);
        IntPtr anchor=IntPtr.Zero;
        EnumWindows(delegate(IntPtr h,IntPtr arg){if(managed.Contains(h))anchor=h;return true;},IntPtr.Zero);
        SetWindowPos(Handle,anchor,0,0,0,0,0x13);
    }
    protected override void OnActivated(EventArgs e){base.OnActivated(e);if(IsHandleCreated&&!menu)ShowMenu();}
    protected override void WndProc(ref Message m) {
        if(m.Msg==0x0312&&m.WParam.ToInt32()==Hotkey){if(menu)HideMenu();else ShowMenu();return;}
        base.WndProc(ref m);
    }
    protected override void OnFormClosing(FormClosingEventArgs e) {
        if(!closing) {
            closing=true;Write(Path.Combine(layout.session,"stop"),"stop");
            foreach(Pane p in layout.panes)StopPane(p,false);
        }
        timer.Stop();UnregisterHotKey(Handle,Hotkey);Log("Workspace ended.");base.OnFormClosing(e);
    }
    [STAThread] static int Main(string[] args) {
        try {
            if(args.Length!=1)return 1;
            SetProcessDpiAwarenessContext(new IntPtr(-4));SetThreadDpiAwarenessContext(new IntPtr(-4));
            var l=new JavaScriptSerializer().Deserialize<Layout>(File.ReadAllText(args[0]));
            Application.EnableVisualStyles();Application.SetCompatibleTextRenderingDefault(false);
            bool created;
            using(var mutex=new System.Threading.Mutex(true,@"Local\Settee.WorkspaceHost",out created)) {
                if(!created){File.WriteAllText(Path.Combine(l.session,"host-error.log"),"Another Settee workspace is open. End it first (Ctrl+Alt+F12).");return 3;}
                Application.Run(new WorkspaceHost(l));return 0;
            }
        }catch(Exception e){try{File.AppendAllText(Path.Combine(Path.GetDirectoryName(args[0]),"host-error.log"),e.ToString());}catch{}return 2;}
    }
}
