// Cross-process native embedding regression; synthetic window has generic title and starts windowed.
using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Threading;
using System.Windows.Forms;
internal static class DockTest {
    static void Assert(bool value,string message){if(!value)throw new Exception(message);}
    static void Wait(Func<bool> predicate,string error){
        var until=DateTime.UtcNow.AddSeconds(10);
        while(DateTime.UtcNow<until){Application.DoEvents();if(predicate())return;Thread.Sleep(50);}
        throw new Exception(error);
    }
    [STAThread] static int Main(string[] args){
        Process child=null;NativeDock.Attachment dock=null;
        string file=Path.Combine(Path.GetTempPath(),Guid.NewGuid().ToString("N"));
        try{
            NativeDock.SetProcessDpiAwarenessContext(new IntPtr(-4));
            NativeDock.SetThreadDpiAwarenessContext(new IntPtr(-4));
            using(var f=new Form{Width=900,Height=700,StartPosition=FormStartPosition.Manual,Left=20,Top=20}){
                var panel=new Panel{Dock=DockStyle.Fill};f.Controls.Add(panel);f.Show();
                child=Process.Start(args[0],"\""+file+"\"");
                Wait(()=>File.Exists(file),"Test client did not launch.");
                IntPtr hwnd=new IntPtr(long.Parse(File.ReadAllText(file)));
                f.Activate();
                NativeDock.Candidate candidate=null;
                Wait(()=>{candidate=NativeDock.Find("Settee.WindowTestHost").Find(c=>c.Handle==hwnd);return candidate!=null;},"Windowed, generic client was not detected.");
                Assert(candidate.Title=="GeForce NOW"&&!candidate.Full,"Unexpected synthetic client state.");
                dock=new NativeDock.Attachment(candidate,panel.Handle);
                Assert(dock.Attach(Console.WriteLine)&&dock.Embedded,"SetParent failed.");
                Assert(NativeDock.GetParent(hwnd)==panel.Handle,"Actual client is not a child of the host pane.");
                foreach(var size in new[]{new Size(860,640),new Size(610,440)}){
                    f.ClientSize=size;Application.DoEvents();
                    Wait(()=>{dock.Fit(panel.RectangleToScreen(panel.ClientRectangle),true,Console.WriteLine);
                        NativeDock.RECT r;NativeDock.GetWindowRect(hwnd,out r);return r.Width==panel.ClientSize.Width&&r.Height==panel.ClientSize.Height;
                    },"Child did not follow host resize.");
                }
                panel.Hide();Application.DoEvents();
                Assert(!NativeDock.IsWindowVisible(hwnd),"Child visible while pane is hidden.");
                panel.Show();Application.DoEvents();
                dock.Detach(true);
                Assert(NativeDock.GetParent(hwnd)!=panel.Handle,"Child was not detached.");
                dock=null;NativeDock.PostMessage(hwnd,0x10,IntPtr.Zero,IntPtr.Zero);
                Assert(child.WaitForExit(5000),"Child did not close gracefully.");
            }
            Console.WriteLine("Detected generic non-fullscreen client; real cross-process embedding, resize, hide, detach and graceful close passed.");
            return 0;
        }catch(Exception e){Console.Error.WriteLine(e);return 1;}
        finally{if(dock!=null)dock.Detach(true);if(child!=null&&!child.HasExited)child.Kill();if(File.Exists(file))File.Delete(file);}
    }
}
