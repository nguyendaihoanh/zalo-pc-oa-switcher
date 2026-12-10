using System.Diagnostics;
using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using Microsoft.Web.WebView2.Core;

namespace ZaloSwitcher;

public partial class OAWorkspaceWindow : Window
{
    readonly OAWorkspaceModel _model;
    readonly Action _showAccountsWindow;
    bool _showingSidecar = true;
    bool _webReady;

    public OAWorkspaceWindow(OAWorkspaceModel model, Action showAccountsWindow)
    {
        InitializeComponent();
        _model = model;
        _showAccountsWindow = showAccountsWindow;
        DataContext = model;
        Loaded += OnLoaded;
    }

    async void OnLoaded(object sender, RoutedEventArgs e)
    {
        if (MediaProductCombo != null && _model.SelectedProduct != null)
            MediaProductCombo.SelectedValue = _model.SelectedProduct.Sku;
        await InitWebViewAsync();
    }

    async Task InitWebViewAsync()
    {
        try
        {
            Directory.CreateDirectory(OAWorkspaceConfigStore.WebView2UserDataFolder);
            var env = await CoreWebView2Environment.CreateAsync(
                browserExecutableFolder: null,
                userDataFolder: OAWorkspaceConfigStore.WebView2UserDataFolder
            );
            await WebView.EnsureCoreWebView2Async(env);
            var core = WebView.CoreWebView2;
            core.Settings.AreDefaultContextMenusEnabled = true;
            core.NavigationStarting += (_, args) =>
            {
                if (!Uri.TryCreate(args.Uri, UriKind.Absolute, out var uri)) return;
                if (!IsAllowedInApp(uri) && uri.Scheme is "http" or "https")
                {
                    args.Cancel = true;
                    OpenExternalUrl(args.Uri);
                }
            };
            core.NewWindowRequested += (_, args) =>
            {
                args.Handled = true;
                if (Uri.TryCreate(args.Uri, UriKind.Absolute, out var uri) && IsAllowedInApp(uri))
                {
                    core.Navigate(args.Uri);
                }
                else
                {
                    OpenExternalUrl(args.Uri);
                }
            };
            core.SourceChanged += (_, _) =>
            {
                _model.CurrentUrl = core.Source;
                BackBtn.IsEnabled = WebView.CanGoBack;
                ForwardBtn.IsEnabled = WebView.CanGoForward;
            };
            core.NavigationCompleted += (_, _) =>
            {
                BackBtn.IsEnabled = WebView.CanGoBack;
                ForwardBtn.IsEnabled = WebView.CanGoForward;
            };
            _webReady = true;
            core.Navigate(_model.StartPage.ToUrl());
        }
        catch (WebView2RuntimeNotFoundException)
        {
            ShowFallback("Máy chưa cài Microsoft Edge WebView2 Runtime. Vui lòng cài WebView2 Runtime hoặc mở oa.zalo.me bằng trình duyệt.");
        }
        catch (Exception ex)
        {
            ShowFallback($"Lỗi WebView2: {ex.Message}");
        }
    }

    void ShowFallback(string message)
    {
        WebView.Visibility = Visibility.Collapsed;
        WebFallbackText.Text = message;
        WebFallbackOverlay.Visibility = Visibility.Visible;
    }

    static bool IsAllowedInApp(Uri uri)
    {
        var host = uri.Host.ToLowerInvariant();
        return host.EndsWith("zalo.me")
            || host.EndsWith("zaloapp.com")
            || host.EndsWith("zing.vn")
            || host == "accounts.google.com"
            || uri.Scheme == "about";
    }

    static void OpenExternalUrl(string url)
    {
        try
        {
            Process.Start(new ProcessStartInfo(url) { UseShellExecute = true });
        }
        catch { }
    }

    void NavigatePage(OAStartPage page)
    {
        _model.SetStartPage(page);
        if (_webReady && WebView.CoreWebView2 != null)
        {
            WebView.CoreWebView2.Navigate(page.ToUrl());
        }
        else
        {
            OpenExternalUrl(page.ToUrl());
        }
    }

    protected override void OnClosed(EventArgs e)
    {
        base.OnClosed(e);
        try { WebView.Dispose(); } catch { }
        _model.MarkClosed();
    }

    void BackClicked(object sender, RoutedEventArgs e) { if (_webReady && WebView.CanGoBack) WebView.GoBack(); }
    void ForwardClicked(object sender, RoutedEventArgs e) { if (_webReady && WebView.CanGoForward) WebView.GoForward(); }
    void ReloadClicked(object sender, RoutedEventArgs e) { if (_webReady) WebView.Reload(); }

    void GoChatClicked(object sender, RoutedEventArgs e) => NavigatePage(OAStartPage.Chat);
    void GoManageClicked(object sender, RoutedEventArgs e) => NavigatePage(OAStartPage.Manage);
    void GoSettingClicked(object sender, RoutedEventArgs e) => NavigatePage(OAStartPage.Setting);

    void SyncClicked(object sender, RoutedEventArgs e)
    {
        _model.ReloadAll();
        _model.ShowToast($"Đã đồng bộ {_model.Products.Count} sản phẩm & kịch bản");
    }

    void OpenSettingsClicked(object sender, RoutedEventArgs e)
    {
        new OASettingsWindow(_model) { Owner = this }.ShowDialog();
    }

    void OpenBrowserClicked(object sender, RoutedEventArgs e) => OpenExternalUrl(_model.CurrentUrl);
    void OpenManageInBrowserClicked(object sender, RoutedEventArgs e) => OpenExternalUrl("https://oa.zalo.me/manage");
    void DownloadWebView2Clicked(object sender, RoutedEventArgs e) => OpenExternalUrl("https://developer.microsoft.com/en-us/microsoft-edge/webview2/");

    void ToggleSidecarClicked(object sender, RoutedEventArgs e)
    {
        _showingSidecar = !_showingSidecar;
        SidecarCol.Width = _showingSidecar ? new GridLength(400) : new GridLength(0);
        SidecarCol.MinWidth = _showingSidecar ? 320 : 0;
        SplitterCol.Width = _showingSidecar ? new GridLength(4) : new GridLength(0);
        SidecarPanel.Visibility = _showingSidecar ? Visibility.Visible : Visibility.Collapsed;
        SidecarToggleBtn.Content = _showingSidecar ? "Ẩn Sidecar" : "Hiện Sidecar";
    }

    void ShowAccountsClicked(object sender, RoutedEventArgs e) => _showAccountsWindow();

    void CategoryChipClicked(object sender, RoutedEventArgs e)
    {
        if (sender is Button { Content: string cat }) _model.SelectedCategory = cat;
    }

    void ProductRowClicked(object sender, MouseButtonEventArgs e)
    {
        if (sender is FrameworkElement { DataContext: ProductRowItem row })
        {
            _model.SelectProduct(row.Product);
            if (MediaProductCombo != null) MediaProductCombo.SelectedValue = row.Product.Sku;
        }
    }

    void DecreaseQtyClicked(object sender, RoutedEventArgs e) => _model.QuoteQuantity -= 1;
    void IncreaseQtyClicked(object sender, RoutedEventArgs e) => _model.QuoteQuantity += 1;

    void CopyQuoteClicked(object sender, RoutedEventArgs e) =>
        _model.CopyText(_model.BuildShortQuoteText(), $"báo giá {_model.ActiveDisplaySku}");

    void CopySpecsClicked(object sender, RoutedEventArgs e) =>
        _model.CopyText(_model.BuildSpecsText(), "thông số");

    void GoMediaTabClicked(object sender, RoutedEventArgs e) => SidecarTabs.SelectedIndex = 2;

    void CopyScriptClicked(object sender, RoutedEventArgs e)
    {
        if (sender is Button { Tag: ScriptCardItem card }) _model.CopyText(card.Text, card.Code);
    }

    void MediaProductChanged(object sender, SelectionChangedEventArgs e)
    {
        if (MediaProductCombo.SelectedValue is string sku
            && _model.Products.FirstOrDefault(p => p.Sku == sku) is { } found)
        {
            _model.SelectProduct(found);
        }
    }

    void OpenMediaFolderClicked(object sender, RoutedEventArgs e)
    {
        if (_model.CurrentMediaFolder() is { } dir && Directory.Exists(dir))
            Process.Start("explorer.exe", $"\"{dir}\"");
    }

    void CopyImageClicked(object sender, RoutedEventArgs e)
    {
        if (sender is Button { Tag: MediaSlideItem item })
            _model.CopyImage(item.Slide.FilePath, item.Slide.Title);
    }

    void RevealImageClicked(object sender, RoutedEventArgs e)
    {
        if (sender is Button { Tag: MediaSlideItem item } && File.Exists(item.Slide.FilePath))
            Process.Start("explorer.exe", $"/select,\"{item.Slide.FilePath}\"");
    }

    void CopyBusinessFactClicked(object sender, RoutedEventArgs e)
    {
        if (sender is Button { Tag: BusinessFactRow row }) _model.CopyText(row.CopyValue, row.Label);
    }

    void CopyInvoiceTemplateClicked(object sender, RoutedEventArgs e)
    {
        if (_model.InvoiceTemplateText is { } text) _model.CopyText(text, "mẫu thanh toán / hóa đơn");
    }
}
