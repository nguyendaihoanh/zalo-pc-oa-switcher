using System.Diagnostics;
using System.IO;
using System.Windows;
using Microsoft.Win32;

namespace ZaloSwitcher;

public partial class OASettingsWindow : Window
{
    readonly OAWorkspaceModel _model;
    readonly OAWorkspaceConfig _draft;

    public OASettingsWindow(OAWorkspaceModel model)
    {
        InitializeComponent();
        _model = model;
        _draft = model.Config.Clone();

        OaNameBox.Text = _draft.OaName;
        OaIdBox.Text = _draft.OaId;
        WebsiteBox.Text = _draft.WebsiteURL;

        CompanyNameBox.Text = _draft.BusinessInfo.CompanyName;
        TaxCodeBox.Text = _draft.BusinessInfo.TaxCode;
        AddressBox.Text = _draft.BusinessInfo.Address;
        BankBox.Text = _draft.BusinessInfo.BankAccount;
        HotlineBox.Text = _draft.BusinessInfo.Hotline;
        EmailBox.Text = _draft.BusinessInfo.Email;
        InvoiceNoteBox.Text = _draft.BusinessInfo.InvoiceNote;

        ShowTaxBox.IsChecked = _draft.ShowTaxBreakdown;
        TaxRateBox.Text = _draft.DefaultTaxRate.ToString();
        ThresholdBox.Text = _draft.BankTransferThresholdVND.ToString();

        ProductsPathBox.Text = _draft.ProductsPath;
        MediaPathBox.Text = _draft.MediaDirectoryPath;
        PlaybookPathBox.Text = _draft.PlaybookFilePath;
    }

    void PickProductsFile(object sender, RoutedEventArgs e)
    {
        var dialog = new OpenFileDialog { Title = "Chọn file JSON sản phẩm", Filter = "JSON (*.json)|*.json|Tất cả|*.*" };
        if (dialog.ShowDialog(this) == true) ProductsPathBox.Text = dialog.FileName;
    }

    void PickProductsFolder(object sender, RoutedEventArgs e)
    {
        if (Dialogs.ChooseFolder("Chọn thư mục chứa các file JSON sản phẩm", ProductsPathBox.Text) is { } folder)
            ProductsPathBox.Text = folder;
    }

    void ClearProductsPath(object sender, RoutedEventArgs e) => ProductsPathBox.Text = "";

    void PickMediaFolder(object sender, RoutedEventArgs e)
    {
        if (Dialogs.ChooseFolder("Chọn thư mục gốc chứa ảnh sản phẩm", MediaPathBox.Text) is { } folder)
            MediaPathBox.Text = folder;
    }

    void ClearMediaPath(object sender, RoutedEventArgs e) => MediaPathBox.Text = "";

    void PickPlaybookFile(object sender, RoutedEventArgs e)
    {
        var dialog = new OpenFileDialog { Title = "Chọn file JSON kịch bản CSKH", Filter = "JSON (*.json)|*.json|Tất cả|*.*" };
        if (dialog.ShowDialog(this) == true) PlaybookPathBox.Text = dialog.FileName;
    }

    void ClearPlaybookPath(object sender, RoutedEventArgs e) => PlaybookPathBox.Text = "";

    void ExportSamples(object sender, RoutedEventArgs e)
    {
        if (Dialogs.ChooseFolder("Chọn thư mục lưu products.example.json và playbooks.example.json", null) is not { } folder) return;
        try
        {
            OAWorkspaceConfigStore.ExportSampleKit(folder);
            if (string.IsNullOrWhiteSpace(ProductsPathBox.Text))
                ProductsPathBox.Text = Path.Combine(folder, "products.example.json");
            if (string.IsNullOrWhiteSpace(PlaybookPathBox.Text))
                PlaybookPathBox.Text = Path.Combine(folder, "playbooks.example.json");
            Process.Start("explorer.exe", $"/select,\"{Path.Combine(folder, "products.example.json")}\"");
        }
        catch (Exception ex)
        {
            Dialogs.Error(ex);
        }
    }

    void OpenConfigFolder(object sender, RoutedEventArgs e)
    {
        Directory.CreateDirectory(OAWorkspaceConfigStore.ProfilesFolderPath);
        Process.Start("explorer.exe", $"\"{OAWorkspaceConfigStore.ProfilesFolderPath}\"");
    }

    void Cancel(object sender, RoutedEventArgs e) => Close();

    void Save(object sender, RoutedEventArgs e)
    {
        _draft.OaName = OaNameBox.Text.Trim();
        _draft.OaId = OaIdBox.Text.Trim();
        _draft.WebsiteURL = WebsiteBox.Text.Trim();

        _draft.BusinessInfo.CompanyName = CompanyNameBox.Text.Trim();
        _draft.BusinessInfo.TaxCode = TaxCodeBox.Text.Trim();
        _draft.BusinessInfo.Address = AddressBox.Text.Trim();
        _draft.BusinessInfo.BankAccount = BankBox.Text.Trim();
        _draft.BusinessInfo.Hotline = HotlineBox.Text.Trim();
        _draft.BusinessInfo.Email = EmailBox.Text.Trim();
        _draft.BusinessInfo.InvoiceNote = InvoiceNoteBox.Text.Trim();

        _draft.ShowTaxBreakdown = ShowTaxBox.IsChecked == true;
        if (int.TryParse(TaxRateBox.Text.Trim(), out var rate))
            _draft.DefaultTaxRate = Math.Clamp(rate, 0, 20);
        var digits = new string(ThresholdBox.Text.Where(char.IsDigit).ToArray());
        _draft.BankTransferThresholdVND = long.TryParse(digits, out var threshold) ? threshold : 0;

        _draft.ProductsPath = ProductsPathBox.Text.Trim();
        _draft.MediaDirectoryPath = MediaPathBox.Text.Trim();
        _draft.PlaybookFilePath = PlaybookPathBox.Text.Trim();

        try
        {
            _model.SaveConfig(_draft);
            DialogResult = true;
            Close();
        }
        catch (Exception ex)
        {
            Dialogs.Error(ex);
        }
    }
}
