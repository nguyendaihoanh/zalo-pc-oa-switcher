using System.Collections.ObjectModel;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Text.Json;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using ZaloProfiles.Core;

namespace ZaloSwitcher;

public sealed class ProductRowItem : Observable
{
    public int Index { get; init; }
    public string IndexText => Index.ToString("00");
    public required CatalogProduct Product { get; init; }
    public required string PriceText { get; init; }
    public required string TaxNoteText { get; init; }
    public Visibility TaxNoteVisibility => string.IsNullOrEmpty(TaxNoteText) ? Visibility.Collapsed : Visibility.Visible;
    public Brush FulfillmentBrush => Product.IsInStock ? Palette.Green : Palette.Gray;

    bool _isSelected;
    public bool IsSelected { get => _isSelected; set { if (Set(ref _isSelected, value)) Raise(nameof(RowBorderBrush)); } }
    public Brush RowBorderBrush => IsSelected ? Palette.Blue : new SolidColorBrush(Color.FromRgb(0xE3, 0xE5, 0xE8));
}

public sealed class ScriptCardItem
{
    public required string Code { get; init; }
    public required string Title { get; init; }
    public required string Text { get; init; }
}

public sealed class MediaSlideItem
{
    public required ProductMediaSlide Slide { get; init; }
    public ImageSource? Thumbnail { get; init; }
}

public sealed class OAWorkspaceModel : Observable
{
    static readonly JsonSerializerOptions JsonOptions = new() { PropertyNameCaseInsensitive = true };

    public bool IsDemo { get; }
    readonly Dispatcher _ui = Application.Current.Dispatcher;
    DispatcherTimer? _metricsTimer;
    CancellationTokenSource? _toastCts;

    public OAWorkspaceConfig Config { get; private set; }
    public OAStartPage StartPage { get; private set; } = OAStartPage.Chat;
    public string CurrentUrl { get; set; } = OAStartPage.Chat.ToUrl();

    public bool IsWindowOpen { get; private set; }
    public bool IsClosed => !IsWindowOpen;
    public long? DiskUsageBytes { get; private set; }
    public long? RamUsageBytes { get; private set; }
    public DateTime? LastUsedAt { get; private set; }

    public ObservableCollection<ProductRowItem> ProductRows { get; } = [];
    public ObservableCollection<string> Categories { get; } = [];
    public ObservableCollection<ScriptCardItem> ScenarioCards { get; } = [];
    public ObservableCollection<ScriptCardItem> QueryCards { get; } = [];
    public ObservableCollection<MediaSlideItem> MediaSlides { get; } = [];
    public ObservableCollection<BusinessFactRow> BusinessFacts { get; } = [];

    public List<CatalogProduct> Products { get; private set; } = [];
    public List<CSKHScenario> Scenarios { get; private set; } = [];
    public List<OAQuickQuery> QuickQueries { get; private set; } = [];

    string _searchQuery = "";
    string _selectedCategory = "Tất cả";
    string? _selectedProductSku;
    string? _selectedVariantSku;
    int _quoteQuantity = 1;
    string _playbookSearch = "";
    string? _copiedToast;
    string? _dataLoadNote;

    public string SearchQuery { get => _searchQuery; set { if (Set(ref _searchQuery, value)) RebuildProductRows(); } }
    public string SelectedCategory { get => _selectedCategory; set { if (Set(ref _selectedCategory, value)) RebuildProductRows(); } }
    public string PlaybookSearch { get => _playbookSearch; set { if (Set(ref _playbookSearch, value)) RebuildScriptCards(); } }
    public string? CopiedToast { get => _copiedToast; private set { if (Set(ref _copiedToast, value)) Raise(nameof(HasToast)); } }
    public bool HasToast => !string.IsNullOrEmpty(CopiedToast);
    public string? DataLoadNote { get => _dataLoadNote; private set { if (Set(ref _dataLoadNote, value)) Raise(nameof(HasDataLoadNote)); } }
    public bool HasDataLoadNote => !string.IsNullOrEmpty(DataLoadNote);

    public string CardTitle
    {
        get
        {
            var name = Config.OaName.Trim();
            return string.IsNullOrEmpty(name) ? "Zalo Official Account" : $"Zalo OA — {name}";
        }
    }

    public string WindowTitle
    {
        get
        {
            var name = Config.OaName.Trim();
            return string.IsNullOrEmpty(name) ? "Zalo OA Workspace" : $"Zalo OA — {name}";
        }
    }

    public string ShopDisplayName
    {
        get
        {
            if (!string.IsNullOrWhiteSpace(Config.OaName)) return Config.OaName.Trim();
            if (!string.IsNullOrWhiteSpace(Config.BusinessInfo.CompanyName)) return Config.BusinessInfo.CompanyName.Trim();
            return "Shop";
        }
    }

    public string? MaskedOAID
    {
        get
        {
            var id = Config.OaId.Trim();
            return id.Length >= 4 ? $"ID OA …{id[^4..]}" : null;
        }
    }

    public string StateText => IsWindowOpen ? "Đang mở" : "Đã đóng";
    public Brush StateBrush => IsWindowOpen ? Palette.Green : Palette.Gray;

    public string Details
    {
        get
        {
            var parts = new List<string>();
            if (DiskUsageBytes is { } disk and > 0) parts.Add(Disk.Format(disk));
            if (IsWindowOpen && RamUsageBytes is { } ram and > 0) parts.Add($"RAM {Disk.Format(ram)}");
            if (MaskedOAID is { } masked) parts.Add(masked);
            if (!IsWindowOpen && LastUsedAt is { } used) parts.Add($"Mở gần nhất {Relative(used)}");
            if (parts.Count == 0) parts.Add("oa.zalo.me · Trợ lý CSKH tùy biến");
            return string.Join(" · ", parts);
        }
    }

    public string ProductCountBadge => Products.Count > 0 ? $"{Products.Count} SP" : "";
    public bool HasProducts => Products.Count > 0;
    public bool HasNoProducts => Products.Count == 0;
    public bool HasMediaSlides => MediaSlides.Count > 0;
    public bool HasNoMediaSlides => MediaSlides.Count == 0;
    public bool HasBusinessFacts => BusinessFacts.Count > 0;
    public bool HasNoBusinessFacts => BusinessFacts.Count == 0;

    public CatalogProduct? SelectedProduct =>
        Products.FirstOrDefault(p => p.Sku == _selectedProductSku) ?? Products.FirstOrDefault();

    public IReadOnlyList<CatalogVariant> SelectedVariants => SelectedProduct?.ActiveVariants ?? [];
    public bool HasMultipleVariants => SelectedVariants.Count > 1;

    public CatalogVariant? ActiveVariant
    {
        get
        {
            var variants = SelectedVariants;
            return variants.FirstOrDefault(v => v.Sku == _selectedVariantSku) ?? variants.FirstOrDefault();
        }
    }

    public string? SelectedVariantSku
    {
        get => ActiveVariant?.Sku;
        set
        {
            if (Set(ref _selectedVariantSku, value)) RaiseQuoteBindings();
        }
    }

    public int QuoteQuantity
    {
        get => _quoteQuantity;
        set
        {
            var clamped = Math.Clamp(value, 1, 99);
            if (Set(ref _quoteQuantity, clamped)) RaiseQuoteBindings();
        }
    }

    public long? ActiveUnitPriceVND => ActiveVariant?.EffectivePriceVND ?? SelectedProduct?.EffectivePriceVND;
    public string ActiveDisplaySku => ActiveVariant?.Sku ?? SelectedProduct?.Sku ?? "";

    public string ActiveFulfillmentLabel
    {
        get
        {
            var status = ActiveVariant?.StockStatus?.ToLowerInvariant();
            return status switch
            {
                "in_stock" or "in_stock_local" => "Sẵn hàng",
                "pre_order" or "npp_order" => "Đặt trước",
                "contact_quote" => "Liên hệ báo giá",
                _ => SelectedProduct?.EffectiveFulfillmentLabel ?? "Liên hệ",
            };
        }
    }

    public int EffectiveTaxRate => SelectedProduct?.VatRate ?? Config.DefaultTaxRate;
    public long? SubtotalVND => ActiveUnitPriceVND is { } unit ? unit * Math.Max(1, QuoteQuantity) : null;

    public long? SubtotalPreTaxVND
    {
        get
        {
            if (!Config.ShowTaxBreakdown || SubtotalVND is not { } total || EffectiveTaxRate <= 0) return null;
            var divisor = 1.0 + EffectiveTaxRate / 100.0;
            return (long)Math.Round(total / divisor);
        }
    }

    public string QuoteHeaderText => SelectedProduct == null ? "" : $"Báo giá nhanh · {ActiveDisplaySku}";
    public string QuoteCategoryText => SelectedProduct?.EffectiveCategoryLabel ?? "";
    public string SubtotalDisplayText => SubtotalVND is { } total ? FormatVND(total) : "Liên hệ báo giá";
    public string PreTaxDisplayText => SubtotalPreTaxVND is { } pre ? $"Trước VAT: {FormatVND(pre)}" : "";
    public Visibility PreTaxVisibility => string.IsNullOrEmpty(PreTaxDisplayText) ? Visibility.Collapsed : Visibility.Visible;

    public string BankTransferHint
    {
        get
        {
            var bank = Config.BusinessInfo.BankAccount.Trim();
            if (string.IsNullOrEmpty(bank) || SubtotalVND is not { } total || Config.BankTransferThresholdVND <= 0) return "";
            return total >= Config.BankTransferThresholdVND ? $"Gợi ý CK: {bank}" : "";
        }
    }

    public Visibility BankTransferHintVisibility => string.IsNullOrEmpty(BankTransferHint) ? Visibility.Collapsed : Visibility.Visible;
    public string? InvoiceTemplateText => BuildInvoiceTemplateText();
    public Visibility InvoiceTemplateVisibility => InvoiceTemplateText == null ? Visibility.Collapsed : Visibility.Visible;

    public OAWorkspaceModel(bool isDemo)
    {
        IsDemo = isDemo;
        Config = isDemo ? OAWorkspaceConfigStore.DemoConfig() : OAWorkspaceConfigStore.Load();
        if (!isDemo) LoadLastUsed();
        ReloadAll();
        RefreshResourceMetrics();
    }

    public event Action? StateChanged;

    public void MarkOpened()
    {
        IsWindowOpen = true;
        LastUsedAt = DateTime.UtcNow;
        if (!IsDemo) SaveLastUsed(LastUsedAt.Value);
        RefreshResourceMetrics();

        _metricsTimer?.Stop();
        _metricsTimer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(5) };
        _metricsTimer.Tick += (_, _) => RefreshResourceMetrics();
        _metricsTimer.Start();

        RaiseHeaderState();
    }

    public void MarkClosed()
    {
        IsWindowOpen = false;
        LastUsedAt = DateTime.UtcNow;
        if (!IsDemo) SaveLastUsed(LastUsedAt.Value);
        _metricsTimer?.Stop();
        _metricsTimer = null;
        RamUsageBytes = null;
        RefreshResourceMetrics();
        RaiseHeaderState();
    }

    public void RefreshResourceMetrics()
    {
        RamUsageBytes = IsWindowOpen ? Process.GetCurrentProcess().WorkingSet64 : null;
        var cacheDir = OAWorkspaceConfigStore.WebView2UserDataFolder;
        Task.Run(() =>
        {
            long total = 0;
            try
            {
                if (Directory.Exists(cacheDir))
                {
                    foreach (var file in Directory.EnumerateFiles(cacheDir, "*", SearchOption.AllDirectories))
                    {
                        try { total += new FileInfo(file).Length; } catch { }
                    }
                }
            }
            catch { }

            _ui.InvokeAsync(() =>
            {
                DiskUsageBytes = total > 0 ? total : null;
                RaiseHeaderState();
            });
        });
    }

    public void SaveConfig(OAWorkspaceConfig updated)
    {
        if (!IsDemo) OAWorkspaceConfigStore.Save(updated);
        Config = updated;
        ReloadAll();
        ShowToast("Đã lưu cấu hình Zalo OA");
    }

    public void ReloadAll()
    {
        if (IsDemo)
        {
            Products = OAWorkspaceConfigStore.DemoProducts();
            Scenarios = Config.Scenarios;
            QuickQueries = Config.QuickQueries;
            DataLoadNote = null;
        }
        else
        {
            Config = OAWorkspaceConfigStore.Load();
            LoadProductsFromConfiguredPath();
            LoadPlaybooks();
        }

        RebuildCategories();
        RebuildProductRows();
        RebuildScriptCards();
        RebuildBusinessFacts();

        if (SelectedProduct is { } current)
        {
            SelectProduct(current);
        }
        else
        {
            MediaSlides.Clear();
            Raise(nameof(HasMediaSlides));
            Raise(nameof(HasNoMediaSlides));
        }

        RaiseHeaderState();
        Raise(nameof(HasProducts));
        Raise(nameof(HasNoProducts));
        Raise(nameof(ProductCountBadge));
        Raise(nameof(InvoiceTemplateText));
        Raise(nameof(InvoiceTemplateVisibility));
    }

    public void SelectProduct(CatalogProduct product)
    {
        _selectedProductSku = product.Sku;
        _selectedVariantSku = product.ActiveVariants.FirstOrDefault()?.Sku;
        _quoteQuantity = 1;

        foreach (var row in ProductRows)
        {
            row.IsSelected = row.Product.Sku == product.Sku;
        }

        RefreshMediaSlides(product);
        RaiseQuoteBindings();
    }

    public void SetStartPage(OAStartPage page)
    {
        StartPage = page;
        CurrentUrl = page.ToUrl();
        Raise(nameof(StartPage));
        Raise(nameof(CurrentUrl));
    }

    public string ResolvePlaceholders(string template)
    {
        var info = Config.BusinessInfo;
        var pairs = new (string Token, string Raw, string Fallback)[]
        {
            ("{{ten_shop}}", ShopDisplayName, "Shop"),
            ("{{hotline}}", info.Hotline, "(chưa cấu hình hotline)"),
            ("{{email}}", info.Email, "(chưa cấu hình email)"),
            ("{{website}}", Config.WebsiteURL, "(chưa cấu hình website)"),
            ("{{dia_chi}}", info.Address, "(chưa cấu hình địa chỉ)"),
            ("{{ngan_hang}}", info.BankAccount, "(chưa cấu hình tài khoản ngân hàng)"),
            ("{{mst}}", info.TaxCode, "(chưa cấu hình MST)"),
        };
        var result = template;
        foreach (var (token, raw, fallback) in pairs)
        {
            var clean = raw.Trim();
            result = result.Replace(token, string.IsNullOrEmpty(clean) ? fallback : clean);
        }
        return result;
    }

    public string BuildShortQuoteText()
    {
        if (SelectedProduct is not { } product) return "";
        var qty = Math.Max(1, QuoteQuantity);
        var variantLine = ActiveVariant is { } v ? $" ({v.EffectiveLabel})" : "";
        var lines = new List<string>
        {
            $"Dạ {ShopDisplayName} gửi anh/chị thông tin {product.EffectiveName}{variantLine}:",
            $"• Mã SKU: {ActiveDisplaySku} · Trạng thái: {ActiveFulfillmentLabel}",
        };

        var taxSuffix = Config.ShowTaxBreakdown && EffectiveTaxRate > 0 ? $" (đã gồm VAT {EffectiveTaxRate}%)" : "";
        if (ActiveUnitPriceVND is { } unit && SubtotalVND is { } total)
        {
            var unitStr = FormatVND(unit);
            lines.Add(qty > 1
                ? $"• Đơn giá: {unitStr} × {qty} = {FormatVND(total)}{taxSuffix}"
                : $"• Giá bán: {unitStr}{taxSuffix}");

            var bank = Config.BusinessInfo.BankAccount.Trim();
            if (!string.IsNullOrEmpty(bank) && Config.BankTransferThresholdVND > 0 && total >= Config.BankTransferThresholdVND)
            {
                lines.Add($"• Thanh toán chuyển khoản: {bank}");
            }
        }
        else
        {
            var note = !string.IsNullOrWhiteSpace(product.EffectivePriceRangeNote) ? product.EffectivePriceRangeNote! : "Liên hệ báo giá";
            lines.Add($"• Báo giá: {note} (số lượng: {qty})");
        }

        if (product.ResolvedURL(Config.WebsiteURL) is { } url)
        {
            lines.Add($"• Chi tiết & thông số: {url}");
        }
        return string.Join("\n", lines);
    }

    public string BuildSpecsText()
    {
        if (SelectedProduct is not { } product) return "";
        var lines = new List<string> { $"{product.EffectiveName} [{ActiveDisplaySku}]" };
        if (!string.IsNullOrWhiteSpace(product.EffectiveSummary)) lines.Add(product.EffectiveSummary);
        if (product.ResolvedURL(Config.WebsiteURL) is { } url) lines.Add($"Xem cấu hình & chi tiết: {url}");
        return string.Join("\n", lines);
    }

    public string? BuildInvoiceTemplateText()
    {
        var info = Config.BusinessInfo;
        var lines = new List<string>();
        var company = info.CompanyName.Trim();
        var mst = info.TaxCode.Trim();
        if (!string.IsNullOrEmpty(company))
            lines.Add(string.IsNullOrEmpty(mst) ? $"• Đơn vị: {company}" : $"• Đơn vị: {company} (MST: {mst})");
        else if (!string.IsNullOrEmpty(mst))
            lines.Add($"• Mã số thuế: {mst}");

        if (!string.IsNullOrWhiteSpace(info.Address)) lines.Add($"• Địa chỉ: {info.Address.Trim()}");
        if (!string.IsNullOrWhiteSpace(info.BankAccount)) lines.Add($"• Thanh toán: {info.BankAccount.Trim()}");
        if (!string.IsNullOrWhiteSpace(info.InvoiceNote)) lines.Add($"• Ghi chú: {info.InvoiceNote.Trim()}");

        if (lines.Count == 0) return null;
        return $"Thông tin thanh toán / xuất hóa đơn — {ShopDisplayName}:\n" + string.Join("\n", lines);
    }

    public string? CurrentMediaFolder()
    {
        if (MediaSlides.FirstOrDefault() is { } first) return Path.GetDirectoryName(first.Slide.FilePath);
        return string.IsNullOrWhiteSpace(Config.MediaDirectoryPath) ? null : Config.MediaDirectoryPath.Trim();
    }

    public void CopyText(string text, string label)
    {
        try
        {
            Clipboard.SetText(text);
            ShowToast($"Đã chép {label}");
        }
        catch (Exception ex)
        {
            ShowToast($"Lỗi chép clipboard: {ex.Message}");
        }
    }

    public void CopyImage(string filePath, string label)
    {
        try
        {
            var bmp = new BitmapImage();
            bmp.BeginInit();
            bmp.CacheOption = BitmapCacheOption.OnLoad;
            bmp.UriSource = new Uri(filePath, UriKind.Absolute);
            bmp.EndInit();
            bmp.Freeze();
            Clipboard.SetImage(bmp);
            ShowToast($"Đã chép ảnh {label} — bấm Ctrl+V trong Zalo chat");
        }
        catch
        {
            ShowToast($"Không đọc được ảnh {label}");
        }
    }

    public void ShowToast(string message)
    {
        CopiedToast = message;
        _toastCts?.Cancel();
        var cts = new CancellationTokenSource();
        _toastCts = cts;
        _ = Task.Run(async () =>
        {
            try
            {
                await Task.Delay(2600, cts.Token);
                await _ui.InvokeAsync(() =>
                {
                    if (!cts.IsCancellationRequested) CopiedToast = null;
                });
            }
            catch (TaskCanceledException) { }
        });
    }

    public static string FormatVND(long value)
    {
        var vi = CultureInfo.GetCultureInfo("vi-VN");
        return string.Format(vi, "{0:N0} đ", value);
    }

    void LoadProductsFromConfiguredPath()
    {
        var raw = Config.ProductsPath.Trim();
        if (string.IsNullOrEmpty(raw))
        {
            Products = [];
            DataLoadNote = "Chưa liên kết file hoặc thư mục JSON sản phẩm.";
            return;
        }

        var loaded = new List<CatalogProduct>();
        try
        {
            if (Directory.Exists(raw))
            {
                foreach (var file in Directory.EnumerateFiles(raw, "*.json"))
                {
                    loaded.AddRange(DecodeProducts(File.ReadAllText(file)));
                }
            }
            else if (File.Exists(raw))
            {
                loaded.AddRange(DecodeProducts(File.ReadAllText(raw)));
            }
            else
            {
                Products = [];
                DataLoadNote = $"Không tìm thấy đường dẫn đã cấu hình: {Path.GetFileName(raw)}";
                return;
            }
        }
        catch (Exception ex)
        {
            Products = [];
            DataLoadNote = $"Lỗi đọc JSON sản phẩm: {ex.Message}";
            return;
        }

        Products = loaded
            .Where(p => p.IsActive != false && p.VatEligible != false)
            .OrderBy(p => p.SortOrder ?? int.MaxValue)
            .ThenBy(p => p.EffectiveSlug, StringComparer.OrdinalIgnoreCase)
            .ToList();

        DataLoadNote = Products.Count == 0 ? $"Không đọc được sản phẩm hợp lệ từ {Path.GetFileName(raw)}." : null;
    }

    static List<CatalogProduct> DecodeProducts(string json)
    {
        try
        {
            if (JsonSerializer.Deserialize<List<CatalogProduct>>(json, JsonOptions) is { Count: > 0 } list) return list;
        }
        catch { }
        try
        {
            if (JsonSerializer.Deserialize<CatalogProductListEnvelope>(json, JsonOptions) is { Products.Count: > 0 } env) return env.Products;
        }
        catch { }
        try
        {
            if (JsonSerializer.Deserialize<CatalogProduct>(json, JsonOptions) is { } single && !string.IsNullOrWhiteSpace(single.Sku)) return [single];
        }
        catch { }
        return [];
    }

    void LoadPlaybooks()
    {
        var loadedScenarios = Config.Scenarios;
        var loadedQueries = Config.QuickQueries;
        var raw = Config.PlaybookFilePath.Trim();
        if (!string.IsNullOrEmpty(raw) && File.Exists(raw))
        {
            try
            {
                var payload = JsonSerializer.Deserialize<OAPlaybookPayload>(File.ReadAllText(raw), JsonOptions);
                if (payload?.Scenarios is { Count: > 0 }) loadedScenarios = payload.Scenarios;
                if (payload?.QuickQueries is { Count: > 0 }) loadedQueries = payload.QuickQueries;
            }
            catch { }
        }
        Scenarios = loadedScenarios;
        QuickQueries = loadedQueries;
    }

    void RefreshMediaSlides(CatalogProduct product)
    {
        MediaSlides.Clear();
        var root = Config.MediaDirectoryPath.Trim();
        if (!string.IsNullOrEmpty(root) && Directory.Exists(root))
        {
            var candidates = new List<string>();
            if (!string.IsNullOrWhiteSpace(product.MediaFolder))
            {
                candidates.Add(Path.Combine(root, product.MediaFolder!, "out", "shopee_1x1"));
                candidates.Add(Path.Combine(root, product.MediaFolder!));
            }
            candidates.Add(Path.Combine(root, product.EffectiveSlug));
            candidates.Add(Path.Combine(root, product.Sku));

            var exts = new HashSet<string>(StringComparer.OrdinalIgnoreCase) { ".jpg", ".jpeg", ".png", ".webp" };
            foreach (var dir in candidates)
            {
                if (!Directory.Exists(dir)) continue;
                var files = Directory.EnumerateFiles(dir)
                    .Where(f => exts.Contains(Path.GetExtension(f)))
                    .OrderBy(f => Path.GetFileName(f), StringComparer.OrdinalIgnoreCase)
                    .ToList();
                if (files.Count == 0) continue;

                foreach (var file in files)
                {
                    var name = Path.GetFileName(file);
                    var slide = new ProductMediaSlide(file, name, HumanTitle(name), file);
                    MediaSlides.Add(new MediaSlideItem { Slide = slide, Thumbnail = LoadThumbnail(file) });
                }
                break;
            }
        }
        Raise(nameof(HasMediaSlides));
        Raise(nameof(HasNoMediaSlides));
    }

    static ImageSource? LoadThumbnail(string filePath)
    {
        try
        {
            var bmp = new BitmapImage();
            bmp.BeginInit();
            bmp.CacheOption = BitmapCacheOption.OnLoad;
            bmp.DecodePixelWidth = 320;
            bmp.UriSource = new Uri(filePath, UriKind.Absolute);
            bmp.EndInit();
            bmp.Freeze();
            return bmp;
        }
        catch
        {
            return null;
        }
    }

    void RebuildCategories()
    {
        var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        Categories.Clear();
        Categories.Add("Tất cả");
        foreach (var p in Products)
        {
            var cat = p.EffectiveCategoryLabel;
            if (seen.Add(cat)) Categories.Add(cat);
        }
        if (!Categories.Contains(SelectedCategory))
        {
            _selectedCategory = "Tất cả";
            Raise(nameof(SelectedCategory));
        }
    }

    void RebuildProductRows()
    {
        var q = SearchQuery.Trim();
        var filtered = Products.Where(p =>
        {
            if (SelectedCategory != "Tất cả" && !string.Equals(p.EffectiveCategoryLabel, SelectedCategory, StringComparison.OrdinalIgnoreCase))
                return false;
            if (string.IsNullOrEmpty(q)) return true;
            return p.EffectiveName.Contains(q, StringComparison.OrdinalIgnoreCase)
                || p.Sku.Contains(q, StringComparison.OrdinalIgnoreCase)
                || (p.EffectiveVersionBadge?.Contains(q, StringComparison.OrdinalIgnoreCase) ?? false);
        }).ToList();

        ProductRows.Clear();
        var activeSku = SelectedProduct?.Sku;
        for (var i = 0; i < filtered.Count; i++)
        {
            var p = filtered[i];
            var rate = p.VatRate ?? Config.DefaultTaxRate;
            var priceText = p.EffectivePriceVND is { } price ? FormatVND(price) : "Báo giá";
            var taxNote = p.EffectivePriceVND is null
                ? "Theo yêu cầu"
                : (Config.ShowTaxBreakdown && rate > 0 ? $"Đã VAT {rate}%" : "");

            ProductRows.Add(new ProductRowItem
            {
                Index = i + 1,
                Product = p,
                PriceText = priceText,
                TaxNoteText = taxNote,
                IsSelected = p.Sku == activeSku,
            });
        }
    }

    void RebuildScriptCards()
    {
        var q = PlaybookSearch.Trim();
        ScenarioCards.Clear();
        foreach (var s in Scenarios)
        {
            var resolved = ResolvePlaceholders(s.Text);
            if (!string.IsNullOrEmpty(q)
                && !s.Shortcut.Contains(q, StringComparison.OrdinalIgnoreCase)
                && !s.Title.Contains(q, StringComparison.OrdinalIgnoreCase)
                && !resolved.Contains(q, StringComparison.OrdinalIgnoreCase))
            {
                continue;
            }
            ScenarioCards.Add(new ScriptCardItem { Code = s.Shortcut, Title = s.Title, Text = resolved });
        }

        QueryCards.Clear();
        foreach (var item in QuickQueries)
        {
            var resolved = ResolvePlaceholders(item.Text);
            if (!string.IsNullOrEmpty(q)
                && !item.Syntax.Contains(q, StringComparison.OrdinalIgnoreCase)
                && !item.Summary.Contains(q, StringComparison.OrdinalIgnoreCase)
                && !resolved.Contains(q, StringComparison.OrdinalIgnoreCase))
            {
                continue;
            }
            QueryCards.Add(new ScriptCardItem { Code = item.Syntax, Title = item.Summary, Text = resolved });
        }
    }

    void RebuildBusinessFacts()
    {
        BusinessFacts.Clear();
        var info = Config.BusinessInfo;
        void AddIfSet(string id, string label, string value)
        {
            var clean = value.Trim();
            if (!string.IsNullOrEmpty(clean)) BusinessFacts.Add(new BusinessFactRow(id, label, clean, clean));
        }
        AddIfSet("company", "Đơn vị / Cửa hàng", info.CompanyName);
        AddIfSet("taxCode", "Mã số thuế", info.TaxCode);
        AddIfSet("address", "Địa chỉ", info.Address);
        AddIfSet("bank", "Tài khoản ngân hàng", info.BankAccount);
        AddIfSet("hotline", "Hotline / Zalo", info.Hotline);
        AddIfSet("email", "Email", info.Email);
        var oaId = Config.OaId.Trim();
        if (!string.IsNullOrEmpty(oaId))
        {
            var link = $"https://zalo.me/{oaId}";
            BusinessFacts.Add(new BusinessFactRow("oa_link", "Zalo OA ID / Link", link, link));
        }
        AddIfSet("website", "Website", Config.WebsiteURL);

        Raise(nameof(HasBusinessFacts));
        Raise(nameof(HasNoBusinessFacts));
    }

    void RaiseHeaderState()
    {
        Raise(nameof(IsWindowOpen));
        Raise(nameof(IsClosed));
        Raise(nameof(CardTitle));
        Raise(nameof(WindowTitle));
        Raise(nameof(ShopDisplayName));
        Raise(nameof(StateText));
        Raise(nameof(StateBrush));
        Raise(nameof(Details));
        StateChanged?.Invoke();
    }

    void RaiseQuoteBindings()
    {
        Raise(nameof(SelectedProduct));
        Raise(nameof(SelectedVariants));
        Raise(nameof(HasMultipleVariants));
        Raise(nameof(SelectedVariantSku));
        Raise(nameof(QuoteQuantity));
        Raise(nameof(QuoteHeaderText));
        Raise(nameof(QuoteCategoryText));
        Raise(nameof(SubtotalDisplayText));
        Raise(nameof(PreTaxDisplayText));
        Raise(nameof(PreTaxVisibility));
        Raise(nameof(BankTransferHint));
        Raise(nameof(BankTransferHintVisibility));
    }

    void LoadLastUsed()
    {
        try
        {
            if (File.Exists(OAWorkspaceConfigStore.LastUsedFilePath)
                && DateTime.TryParse(File.ReadAllText(OAWorkspaceConfigStore.LastUsedFilePath).Trim(), null, DateTimeStyles.RoundtripKind, out var dt))
            {
                LastUsedAt = dt;
            }
        }
        catch { }
    }

    static void SaveLastUsed(DateTime utc)
    {
        try
        {
            Directory.CreateDirectory(OAWorkspaceConfigStore.ProfilesFolderPath);
            File.WriteAllText(OAWorkspaceConfigStore.LastUsedFilePath, utc.ToString("O"));
        }
        catch { }
    }

    static string HumanTitle(string filename)
    {
        var stem = Path.GetFileNameWithoutExtension(filename);
        var parts = stem.Split('_', 2);
        return parts.Length == 2 ? $"{parts[0]} · {parts[1].Replace('_', ' ')}" : stem.Replace('_', ' ');
    }

    static string Relative(DateTime utc)
    {
        var span = DateTime.UtcNow - utc;
        if (span.TotalMinutes < 1) return "vừa xong";
        if (span.TotalHours < 1) return $"{(int)span.TotalMinutes} phút trước";
        if (span.TotalDays < 1) return $"{(int)span.TotalHours} giờ trước";
        if (span.TotalDays < 7) return $"{(int)span.TotalDays} ngày trước";
        if (span.TotalDays < 30) return $"{(int)(span.TotalDays / 7)} tuần trước";
        if (span.TotalDays < 365) return $"{(int)(span.TotalDays / 30)} tháng trước";
        return $"{(int)(span.TotalDays / 365)} năm trước";
    }
}
