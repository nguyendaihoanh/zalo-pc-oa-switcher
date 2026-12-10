using System.Windows;
using ZaloProfiles.Core;

namespace ZaloSwitcher;

public partial class App : Application
{
    public static new App Current => (App)Application.Current;

    AppModel? _model;
    OAWorkspaceModel? _oaModel;
    MainWindow? _window;
    OAWorkspaceWindow? _oaWindow;
    Tray? _tray;
    Mutex? _single;
    EventWaitHandle? _showSignal;
    bool _demoOpenAtLogin;
    bool _isDemo;

    public bool IsQuitting { get; private set; }
    public OAWorkspaceModel? OAModel => _oaModel;

    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);
        if (Array.IndexOf(e.Args, "--render-screenshots") is var at and >= 0 && at + 1 < e.Args.Length)
        {
            try { Screenshots.Render(e.Args[at + 1]); }
            catch (Exception error) { Console.Error.WriteLine(error); }
            Shutdown();
            return;
        }
        _isDemo = e.Args.Contains("--demo");
        var atLogin = e.Args.Contains("--login");

        // One app per Windows user (the demo runs beside it): a second start shows the first one's window.
        var name = _isDemo ? "ZaloSwitcher.Demo" : "ZaloSwitcher";
        _single = new Mutex(true, $"Local\\{name}", out var first);
        _showSignal = new EventWaitHandle(false, EventResetMode.AutoReset, $"Local\\{name}.Show");
        if (e.Args.Contains("--uninstall"))
        {
            Uninstall.Run(otherInstanceRunning: !first);
            Shutdown();
            return;
        }
        if (!first)
        {
            if (!atLogin) _showSignal.Set();
            Shutdown();
            return;
        }
        new Thread(() =>
        {
            while (_showSignal.WaitOne()) Dispatcher.InvokeAsync(ShowMainWindow);
        }) { IsBackground = true }.Start();

        ProfileManager manager;
        try
        {
            manager = _isDemo ? Demo.MakeManager() : ProfileManager.ForSystem();
        }
        catch (Exception error)
        {
            Dialogs.Error(error);
            Shutdown(1);
            return;
        }
        var settings = Settings.Load(_isDemo);
        _model = new AppModel(manager, settings, _isDemo);
        _oaModel = new OAWorkspaceModel(_isDemo);
        _window = new MainWindow(_model, _oaModel);
        MainWindow = _window;
        _tray = new Tray(_model, _oaModel, ShowMainWindow, ShowOAWorkspace, CloseOAWorkspace, () => Quit());
        UpdateTrayIcon();
        _model.Start();

        if (atLogin)
        {
            // Started by Windows at sign-in: stay in the notification area and open the accounts.
            if (settings.OpenAllAtLogin) _model.OpenAll(asking: false);
            if (!settings.ShowTrayIcon) ShowMainWindow();
        }
        else
        {
            ShowMainWindow();
        }
    }

    public void ShowMainWindow()
    {
        if (_window == null) return;
        _window.Show();
        if (_window.WindowState == WindowState.Minimized) _window.WindowState = WindowState.Normal;
        _window.Activate();
        _model?.Refresh();
    }

    public void ShowOAWorkspace()
    {
        if (_oaModel == null) return;
        if (_oaWindow == null)
        {
            _oaWindow = new OAWorkspaceWindow(_oaModel, ShowMainWindow);
            _oaWindow.Closed += (_, _) => _oaWindow = null;
        }
        _oaModel.MarkOpened();
        _oaWindow.Show();
        if (_oaWindow.WindowState == WindowState.Minimized) _oaWindow.WindowState = WindowState.Normal;
        _oaWindow.Activate();
    }

    public void CloseOAWorkspace()
    {
        if (_oaWindow != null)
        {
            var w = _oaWindow;
            _oaWindow = null;
            w.Close();
        }
        _oaModel?.MarkClosed();
    }

    public void UpdateTrayIcon()
    {
        if (_tray != null && _model != null) _tray.Visible = _model.Settings.ShowTrayIcon;
    }

    public bool OpenAtLogin => _isDemo ? _demoOpenAtLogin : Settings.OpenAtLogin;

    public void SetOpenAtLogin(bool on)
    {
        if (_isDemo) _demoOpenAtLogin = on;
        else Settings.SetOpenAtLogin(on, Environment.ProcessPath!);
    }

    /// <summary>Quits the app; Zalo windows keep running. Refuses while a backup or restore is copying.</summary>
    public bool Quit()
    {
        if (_model?.Copying != null)
        {
            Dialogs.Info("Đang sao chép", "Zalo Switcher đang sao lưu hoặc khôi phục. Hãy đợi xong, hoặc bấm “Hủy” rồi thoát.");
            ShowMainWindow();
            return false;
        }
        IsQuitting = true;
        _tray?.Dispose();
        _oaWindow?.Close();
        _window?.Close();
        Shutdown();
        return true;
    }

    protected override void OnExit(ExitEventArgs e)
    {
        _tray?.Dispose();
        _single?.Dispose();
        base.OnExit(e);
    }
}
