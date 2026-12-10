using System.IO;
using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.Json.Serialization;
using ZaloProfiles.Core;

namespace ZaloSwitcher;

public enum OAStartPage
{
    Chat,
    Manage,
    Setting,
}

public static class OAStartPageExtensions
{
    public static string ToUrl(this OAStartPage page) => page switch
    {
        OAStartPage.Chat => "https://oa.zalo.me/chat",
        OAStartPage.Manage => "https://oa.zalo.me/manage",
        OAStartPage.Setting => "https://oa.zalo.me/manage/setting",
        _ => "https://oa.zalo.me/chat",
    };

    public static string ToTitle(this OAStartPage page) => page switch
    {
        OAStartPage.Chat => "Chat OA",
        OAStartPage.Manage => "Quản lý OA",
        OAStartPage.Setting => "Thiết lập",
        _ => "Chat OA",
    };
}

public sealed class OABusinessInfo
{
    [JsonPropertyName("companyName")] public string CompanyName { get; set; } = "";
    [JsonPropertyName("taxCode")] public string TaxCode { get; set; } = "";
    [JsonPropertyName("address")] public string Address { get; set; } = "";
    [JsonPropertyName("bankAccount")] public string BankAccount { get; set; } = "";
    [JsonPropertyName("hotline")] public string Hotline { get; set; } = "";
    [JsonPropertyName("email")] public string Email { get; set; } = "";
    [JsonPropertyName("invoiceNote")] public string InvoiceNote { get; set; } = "";

    public OABusinessInfo Clone() => new()
    {
        CompanyName = CompanyName,
        TaxCode = TaxCode,
        Address = Address,
        BankAccount = BankAccount,
        Hotline = Hotline,
        Email = Email,
        InvoiceNote = InvoiceNote,
    };
}

public sealed class CSKHScenario
{
    [JsonPropertyName("id")] public string Id { get; set; } = "";
    [JsonPropertyName("shortcut")] public string Shortcut { get; set; } = "";
    [JsonPropertyName("title")] public string Title { get; set; } = "";
    [JsonPropertyName("text")] public string Text { get; set; } = "";
}

public sealed class OAQuickQuery
{
    [JsonPropertyName("syntax")] public string Syntax { get; set; } = "";
    [JsonPropertyName("summary")] public string Summary { get; set; } = "";
    [JsonPropertyName("text")] public string Text { get; set; } = "";
}

public sealed class OAPlaybookPayload
{
    [JsonPropertyName("scenarios")] public List<CSKHScenario>? Scenarios { get; set; }
    [JsonPropertyName("quick_queries")] public List<OAQuickQuery>? QuickQueries { get; set; }
}

public sealed class OAWorkspaceConfig
{
    [JsonPropertyName("oaName")] public string OaName { get; set; } = "";
    [JsonPropertyName("oaId")] public string OaId { get; set; } = "";
    [JsonPropertyName("websiteURL")] public string WebsiteURL { get; set; } = "";
    [JsonPropertyName("defaultTaxRate")] public int DefaultTaxRate { get; set; } = 8;
    [JsonPropertyName("showTaxBreakdown")] public bool ShowTaxBreakdown { get; set; } = true;
    [JsonPropertyName("bankTransferThresholdVND")] public long BankTransferThresholdVND { get; set; } = 5_000_000;
    [JsonPropertyName("productsPath")] public string ProductsPath { get; set; } = "";
    [JsonPropertyName("mediaDirectoryPath")] public string MediaDirectoryPath { get; set; } = "";
    [JsonPropertyName("playbookFilePath")] public string PlaybookFilePath { get; set; } = "";
    [JsonPropertyName("businessInfo")] public OABusinessInfo BusinessInfo { get; set; } = new();
    [JsonPropertyName("scenarios")] public List<CSKHScenario> Scenarios { get; set; } = OAWorkspaceConfigStore.CreateStarterScenarios();
    [JsonPropertyName("quickQueries")] public List<OAQuickQuery> QuickQueries { get; set; } = OAWorkspaceConfigStore.CreateStarterQuickQueries();

    public OAWorkspaceConfig Clone() => new()
    {
        OaName = OaName,
        OaId = OaId,
        WebsiteURL = WebsiteURL,
        DefaultTaxRate = DefaultTaxRate,
        ShowTaxBreakdown = ShowTaxBreakdown,
        BankTransferThresholdVND = BankTransferThresholdVND,
        ProductsPath = ProductsPath,
        MediaDirectoryPath = MediaDirectoryPath,
        PlaybookFilePath = PlaybookFilePath,
        BusinessInfo = BusinessInfo.Clone(),
        Scenarios = Scenarios.Select(s => new CSKHScenario { Id = s.Id, Shortcut = s.Shortcut, Title = s.Title, Text = s.Text }).ToList(),
        QuickQueries = QuickQueries.Select(q => new OAQuickQuery { Syntax = q.Syntax, Summary = q.Summary, Text = q.Text }).ToList(),
    };
}

public sealed class CatalogVariant
{
    [JsonPropertyName("sku")] public string Sku { get; set; } = "";
    [JsonPropertyName("label")] public string? Label { get; set; }
    [JsonPropertyName("label_vi")] public string? LabelVi { get; set; }
    [JsonPropertyName("price_vnd")] public long? PriceVnd { get; set; }
    [JsonPropertyName("price_vat_vnd")] public long? PriceVatVnd { get; set; }
    [JsonPropertyName("stock_status")] public string? StockStatus { get; set; }
    [JsonPropertyName("is_active")] public bool? IsActive { get; set; }

    [JsonIgnore] public string EffectiveLabel => !string.IsNullOrWhiteSpace(Label) ? Label! : (!string.IsNullOrWhiteSpace(LabelVi) ? LabelVi! : Sku);
    [JsonIgnore] public long? EffectivePriceVND => PriceVnd ?? PriceVatVnd;
}

public sealed class CatalogProduct
{
    [JsonPropertyName("sku")] public string Sku { get; set; } = "";
    [JsonPropertyName("slug")] public string? Slug { get; set; }
    [JsonPropertyName("name")] public string? Name { get; set; }
    [JsonPropertyName("name_vi")] public string? NameVi { get; set; }
    [JsonPropertyName("category_name")] public string? CategoryName { get; set; }
    [JsonPropertyName("category_slug")] public string? CategorySlug { get; set; }
    [JsonPropertyName("fulfillment_label")] public string? FulfillmentLabel { get; set; }
    [JsonPropertyName("fulfillment_type")] public string? FulfillmentType { get; set; }
    [JsonPropertyName("price_vnd")] public long? PriceVnd { get; set; }
    [JsonPropertyName("price_vat_vnd")] public long? PriceVatVnd { get; set; }
    [JsonPropertyName("vat_rate")] public int? VatRate { get; set; }
    [JsonPropertyName("vat_eligible")] public bool? VatEligible { get; set; }
    [JsonPropertyName("price_range_note")] public string? PriceRangeNote { get; set; }
    [JsonPropertyName("price_range_note_vi")] public string? PriceRangeNoteVi { get; set; }
    [JsonPropertyName("version_badge")] public string? VersionBadge { get; set; }
    [JsonPropertyName("version_badge_vi")] public string? VersionBadgeVi { get; set; }
    [JsonPropertyName("summary")] public string? Summary { get; set; }
    [JsonPropertyName("summary_50w_vi")] public string? Summary50wVi { get; set; }
    [JsonPropertyName("product_url")] public string? ProductUrl { get; set; }
    [JsonPropertyName("media_folder")] public string? MediaFolder { get; set; }
    [JsonPropertyName("images")] public List<string>? Images { get; set; }
    [JsonPropertyName("variants")] public List<CatalogVariant>? Variants { get; set; }
    [JsonPropertyName("is_active")] public bool? IsActive { get; set; }
    [JsonPropertyName("sort_order")] public int? SortOrder { get; set; }

    [JsonIgnore] public string EffectiveSlug => !string.IsNullOrWhiteSpace(Slug) ? Slug! : Sku.ToLowerInvariant();
    [JsonIgnore] public string EffectiveName => !string.IsNullOrWhiteSpace(Name) ? Name! : (!string.IsNullOrWhiteSpace(NameVi) ? NameVi! : Sku);
    [JsonIgnore] public long? EffectivePriceVND => PriceVnd ?? PriceVatVnd;
    [JsonIgnore] public string EffectiveSummary => !string.IsNullOrWhiteSpace(Summary) ? Summary! : (Summary50wVi ?? "");
    [JsonIgnore] public string? EffectivePriceRangeNote => !string.IsNullOrWhiteSpace(PriceRangeNote) ? PriceRangeNote : PriceRangeNoteVi;
    [JsonIgnore] public string? EffectiveVersionBadge => !string.IsNullOrWhiteSpace(VersionBadge) ? VersionBadge : VersionBadgeVi;
    [JsonIgnore] public IReadOnlyList<CatalogVariant> ActiveVariants => (Variants ?? []).Where(v => v.IsActive != false).ToList();

    [JsonIgnore]
    public string EffectiveCategoryLabel
    {
        get
        {
            if (!string.IsNullOrWhiteSpace(CategoryName)) return CategoryName!;
            if (!string.IsNullOrWhiteSpace(CategorySlug)) return CategorySlug!.Replace('-', ' ');
            return "Sản phẩm";
        }
    }

    [JsonIgnore]
    public bool IsInStock
    {
        get
        {
            var ft = (FulfillmentType ?? "").ToLowerInvariant();
            if (ft is "in_stock" or "in_stock_local" || ft.StartsWith("in_stock")) return true;
            var fl = (FulfillmentLabel ?? "").ToLowerInvariant();
            return fl.Contains("sẵn") || fl.Contains("còn hàng");
        }
    }

    [JsonIgnore]
    public string EffectiveFulfillmentLabel
    {
        get
        {
            if (!string.IsNullOrWhiteSpace(FulfillmentLabel)) return FulfillmentLabel!;
            return (FulfillmentType ?? "").ToLowerInvariant() switch
            {
                "in_stock" or "in_stock_local" => "Sẵn hàng",
                "pre_order" or "npp_order" => "Đặt trước",
                "contact_quote" => "Liên hệ báo giá",
                _ => IsInStock ? "Sẵn hàng" : "Liên hệ",
            };
        }
    }

    public string? ResolvedURL(string websiteBase)
    {
        if (!string.IsNullOrWhiteSpace(ProductUrl)) return ProductUrl;
        var clean = websiteBase.Trim().TrimEnd('/');
        if (string.IsNullOrEmpty(clean) || string.IsNullOrEmpty(EffectiveSlug)) return null;
        return $"{clean}/san-pham/{EffectiveSlug}/";
    }
}

public sealed class CatalogProductListEnvelope
{
    [JsonPropertyName("products")] public List<CatalogProduct> Products { get; set; } = [];
}

public sealed record ProductMediaSlide(string Id, string Filename, string Title, string FilePath);

public sealed record BusinessFactRow(string Id, string Label, string Value, string CopyValue);

public static class OAWorkspaceConfigStore
{
    static readonly JsonSerializerOptions JsonOptions = new()
    {
        PropertyNameCaseInsensitive = true,
        WriteIndented = true,
        Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
    };

    public static string ProfilesFolderPath => Layout.System().ProfilesRoot;
    public static string ConfigFilePath => Path.Combine(ProfilesFolderPath, "oa-workspace.json");
    public static string WebView2UserDataFolder => Path.Combine(ProfilesFolderPath, "ZaloOAWebView2");
    public static string LastUsedFilePath => Path.Combine(ProfilesFolderPath, "oa-last-used.txt");

    public static OAWorkspaceConfig Load()
    {
        try
        {
            if (!File.Exists(ConfigFilePath)) return DefaultConfig();
            var json = File.ReadAllText(ConfigFilePath);
            return JsonSerializer.Deserialize<OAWorkspaceConfig>(json, JsonOptions) ?? DefaultConfig();
        }
        catch
        {
            return DefaultConfig();
        }
    }

    public static void Save(OAWorkspaceConfig config)
    {
        Directory.CreateDirectory(ProfilesFolderPath);
        var json = JsonSerializer.Serialize(config, JsonOptions);
        var temp = ConfigFilePath + ".tmp";
        File.WriteAllText(temp, json);
        File.Move(temp, ConfigFilePath, overwrite: true);
    }

    public static OAWorkspaceConfig DefaultConfig() => new();

    public static List<CSKHScenario> CreateStarterScenarios() =>
    [
        new()
        {
            Id = "sc_welcome",
            Shortcut = "/chao",
            Title = "Chào khách & hỏi nhu cầu",
            Text = "Chào anh/chị, cảm ơn anh/chị đã liên hệ {{ten_shop}}. Anh/chị đang quan tâm sản phẩm hoặc dịch vụ nào để bên em tư vấn cấu hình và báo giá chính xác ạ?",
        },
        new()
        {
            Id = "sc_consult",
            Shortcut = "/tu-van",
            Title = "Xin thông tin tư vấn nhanh",
            Text = "Dạ anh/chị cho em xin thêm nhu cầu sử dụng, số lượng dự kiến và khu vực nhận hàng để bên em kiểm tra tồn kho và đề xuất phương án phù hợp nhất ạ.",
        },
        new()
        {
            Id = "sc_quote",
            Shortcut = "/bao-gia",
            Title = "Hướng dẫn nhận báo giá",
            Text = "Để nhận báo giá chính thức từ {{ten_shop}}, anh/chị gửi giúp tên sản phẩm hoặc mã SKU + số lượng (kèm thông tin xuất hóa đơn nếu cần). Hotline hỗ trợ: {{hotline}}.",
        },
        new()
        {
            Id = "sc_shipping",
            Shortcut = "/giao-hang",
            Title = "Xác nhận giao nhận & kiểm tra hàng",
            Text = "Anh/chị vui lòng gửi Tên người nhận + Số điện thoại + Địa chỉ chi tiết để bên em lên đơn và gửi mã vận đơn theo dõi. Khi nhận hàng anh/chị quay giúp video mở hộp để được hỗ trợ bảo hành nhanh nhất ạ.",
        },
        new()
        {
            Id = "sc_thanks",
            Shortcut = "/cam-on",
            Title = "Cảm ơn & hỗ trợ sau bán",
            Text = "Cảm ơn anh/chị đã tin tưởng {{ten_shop}}. Trong quá trình sử dụng nếu cần hỗ trợ kỹ thuật hoặc bảo hành, anh/chị nhắn trực tiếp tại đây hoặc liên hệ {{hotline}}.",
        },
    ];

    public static List<OAQuickQuery> CreateStarterQuickQueries() =>
    [
        new()
        {
            Syntax = "#baogia",
            Summary = "Yêu cầu báo giá sản phẩm",
            Text = "Anh/chị nhắn giúp tên sản phẩm, số lượng và yêu cầu xuất hóa đơn (nếu có) để {{ten_shop}} gửi báo giá chi tiết. Xem thêm tại {{website}} hoặc liên hệ {{hotline}}.",
        },
        new()
        {
            Syntax = "#sanpham",
            Summary = "Thông tin danh mục sản phẩm",
            Text = "Anh/chị có thể xem danh mục sản phẩm mới nhất của {{ten_shop}} tại {{website}} hoặc nhắn trực tiếp nhu cầu tại đây để nhân viên gửi ảnh và thông số chi tiết.",
        },
        new()
        {
            Syntax = "#diachi",
            Summary = "Địa chỉ & giờ làm việc",
            Text = "Địa chỉ {{ten_shop}}: {{dia_chi}}. Liên hệ trước khi qua qua Hotline: {{hotline}}.",
        },
        new()
        {
            Syntax = "#lienhe",
            Summary = "Thông tin liên hệ & chuyển khoản",
            Text = "Hotline: {{hotline}} · Email: {{email}} · Thanh toán: {{ngan_hang}}.",
        },
    ];

    public static OAWorkspaceConfig DemoConfig() => new()
    {
        OaName = "Cửa hàng Công nghệ Mẫu",
        OaId = "1234567890123456789",
        WebsiteURL = "https://example.com",
        DefaultTaxRate = 8,
        ShowTaxBreakdown = true,
        BankTransferThresholdVND = 5_000_000,
        BusinessInfo = new OABusinessInfo
        {
            CompanyName = "CÔNG TY TNHH CÔNG NGHỆ MẪU",
            TaxCode = "0101234567",
            Address = "123 Đường Mẫu, Quận 1, TP. Hồ Chí Minh",
            BankAccount = "Ngân hàng Mẫu — STK: 0000123456 — Chủ TK: CÔNG TY TNHH CÔNG NGHỆ MẪU",
            Hotline = "0900.000.000",
            Email = "lienhe@example.com",
            InvoiceNote = "Xuất hóa đơn GTGT điện tử theo yêu cầu. Đơn từ 5.000.000đ vui lòng chuyển khoản vào tài khoản công ty.",
        },
        Scenarios = CreateStarterScenarios(),
        QuickQueries = CreateStarterQuickQueries(),
    };

    public static List<CatalogProduct> DemoProducts() =>
    [
        new()
        {
            Sku = "SP-001",
            Slug = "thiet-bi-van-phong-pro-s1",
            Name = "Thiết bị Văn phòng Pro S1",
            CategoryName = "Thiết bị",
            FulfillmentLabel = "Sẵn hàng",
            FulfillmentType = "in_stock",
            PriceVnd = 8_990_000,
            VatRate = 8,
            VatEligible = true,
            Summary = "Phiên bản tiêu chuẩn phù hợp doanh nghiệp vừa và nhỏ, hỗ trợ kết nối không dây và bảo hành 12 tháng chính hãng.",
            Variants =
            [
                new() { Sku = "SP-001-STD", Label = "Bản Tiêu chuẩn", PriceVnd = 8_990_000, StockStatus = "in_stock" },
                new() { Sku = "SP-001-PRO", Label = "Bản Kèm phụ kiện", PriceVnd = 11_490_000, StockStatus = "in_stock" },
            ],
            SortOrder = 1,
        },
        new()
        {
            Sku = "SP-002",
            Slug = "bo-kit-tich-hop-smart-k2",
            Name = "Bộ Kit Tích hợp Smart K2",
            CategoryName = "Giải pháp",
            FulfillmentLabel = "Đặt trước",
            FulfillmentType = "pre_order",
            PriceVnd = 14_500_000,
            VatRate = 8,
            VatEligible = true,
            Summary = "Giải pháp đồng bộ dữ liệu cho cửa hàng bán lẻ, cài đặt nhanh trong 15 phút và có hóa đơn VAT đầy đủ.",
            SortOrder = 2,
        },
        new()
        {
            Sku = "SP-003",
            Slug = "goi-bao-tri-va-vat-tu-dinh-ky",
            Name = "Gói Bảo trì & Vật tư Định kỳ",
            CategoryName = "Phụ kiện & Dịch vụ",
            FulfillmentLabel = "Liên hệ báo giá",
            FulfillmentType = "contact_quote",
            PriceVnd = null,
            VatRate = 8,
            VatEligible = true,
            PriceRangeNote = "Báo giá theo số lượng thiết bị",
            Summary = "Cung cấp vật tư thay thế chính hãng và kiểm tra định kỳ theo hợp đồng doanh nghiệp.",
            SortOrder = 3,
        },
    ];

    public static void ExportSampleKit(string folder)
    {
        Directory.CreateDirectory(folder);
        var productsJson = JsonSerializer.Serialize(DemoProducts(), JsonOptions);
        File.WriteAllText(Path.Combine(folder, "products.example.json"), productsJson);

        var playbook = new OAPlaybookPayload
        {
            Scenarios = CreateStarterScenarios(),
            QuickQueries = CreateStarterQuickQueries(),
        };
        var playbooksJson = JsonSerializer.Serialize(playbook, JsonOptions);
        File.WriteAllText(Path.Combine(folder, "playbooks.example.json"), playbooksJson);
    }
}
