// Synthetic window used by CI. Not distributed.
using System;
using System.IO;
using System.Windows.Forms;
using System.Runtime.InteropServices;
static class WindowTestHost {
    [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr value);
    [STAThread] static void Main(string[] args) {
        SetProcessDpiAwarenessContext(new IntPtr(-4));
        var f=new Form {Text="GeForce NOW",FormBorderStyle=FormBorderStyle.None,StartPosition=FormStartPosition.Manual,Left=30,Top=40,Width=800,Height=600};
        if(args.Length>0)f.Shown+=(sender,e)=>File.WriteAllText(args[0],f.Handle.ToInt64().ToString());
        Application.Run(f);
    }
}
