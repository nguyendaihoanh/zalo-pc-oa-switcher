import Foundation
import ZaloProfilesCore

enum OAStartPage: String, CaseIterable, Identifiable {
    case chat
    case manage
    case setting

    var id: String { rawValue }

    var title: String {
        switch self {
        case .chat: return "Chat OA"
        case .manage: return "Quản lý OA"
        case .setting: return "Thiết lập"
        }
    }

    var systemImage: String {
        switch self {
        case .chat: return "bubble.left.and.bubble.right"
        case .manage: return "square.grid.2x2"
        case .setting: return "slider.horizontal.3"
        }
    }

    var url: URL {
        switch self {
        case .chat: return URL(string: "https://oa.zalo.me/chat")!
        case .manage: return URL(string: "https://oa.zalo.me/manage")!
        case .setting: return URL(string: "https://oa.zalo.me/manage/setting")!
        }
    }
}

enum CSKHTab: String, CaseIterable, Identifiable {
    case products
    case playbooks
    case media
    case info

    var id: String { rawValue }

    var title: String {
        switch self {
        case .products: return "Sản phẩm"
        case .playbooks: return "Kịch bản"
        case .media: return "Ảnh SP"
        case .info: return "Thông tin"
        }
    }
}

struct OABusinessInfo: Codable, Equatable {
    var companyName: String
    var taxCode: String
    var address: String
    var bankAccount: String
    var hotline: String
    var email: String
    var invoiceNote: String

    init(
        companyName: String = "",
        taxCode: String = "",
        address: String = "",
        bankAccount: String = "",
        hotline: String = "",
        email: String = "",
        invoiceNote: String = ""
    ) {
        self.companyName = companyName
        self.taxCode = taxCode
        self.address = address
        self.bankAccount = bankAccount
        self.hotline = hotline
        self.email = email
        self.invoiceNote = invoiceNote
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        companyName = (try? c.decode(String.self, forKey: .companyName)) ?? ""
        taxCode = (try? c.decode(String.self, forKey: .taxCode)) ?? ""
        address = (try? c.decode(String.self, forKey: .address)) ?? ""
        bankAccount = (try? c.decode(String.self, forKey: .bankAccount)) ?? ""
        hotline = (try? c.decode(String.self, forKey: .hotline)) ?? ""
        email = (try? c.decode(String.self, forKey: .email)) ?? ""
        invoiceNote = (try? c.decode(String.self, forKey: .invoiceNote)) ?? ""
    }
}

struct CSKHScenario: Codable, Hashable, Identifiable {
    var id: String
    var shortcut: String
    var title: String
    var text: String
}

struct OAQuickQuery: Codable, Hashable, Identifiable {
    var syntax: String
    var summary: String
    var text: String

    var id: String { syntax }
}

struct OAPlaybookPayload: Codable {
    var scenarios: [CSKHScenario]?
    var quick_queries: [OAQuickQuery]?
}

struct OAWorkspaceConfig: Codable, Equatable {
    var oaName: String
    var oaId: String
    var websiteURL: String
    var defaultTaxRate: Int
    var showTaxBreakdown: Bool
    var bankTransferThresholdVND: Int
    var productsPath: String
    var mediaDirectoryPath: String
    var playbookFilePath: String
    var businessInfo: OABusinessInfo
    var scenarios: [CSKHScenario]
    var quickQueries: [OAQuickQuery]

    init(
        oaName: String = "",
        oaId: String = "",
        websiteURL: String = "",
        defaultTaxRate: Int = 8,
        showTaxBreakdown: Bool = true,
        bankTransferThresholdVND: Int = 5_000_000,
        productsPath: String = "",
        mediaDirectoryPath: String = "",
        playbookFilePath: String = "",
        businessInfo: OABusinessInfo = OABusinessInfo(),
        scenarios: [CSKHScenario] = OAWorkspaceConfigStore.starterScenarios,
        quickQueries: [OAQuickQuery] = OAWorkspaceConfigStore.starterQuickQueries
    ) {
        self.oaName = oaName
        self.oaId = oaId
        self.websiteURL = websiteURL
        self.defaultTaxRate = defaultTaxRate
        self.showTaxBreakdown = showTaxBreakdown
        self.bankTransferThresholdVND = bankTransferThresholdVND
        self.productsPath = productsPath
        self.mediaDirectoryPath = mediaDirectoryPath
        self.playbookFilePath = playbookFilePath
        self.businessInfo = businessInfo
        self.scenarios = scenarios
        self.quickQueries = quickQueries
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        oaName = (try? c.decode(String.self, forKey: .oaName)) ?? ""
        oaId = (try? c.decode(String.self, forKey: .oaId)) ?? ""
        websiteURL = (try? c.decode(String.self, forKey: .websiteURL)) ?? ""
        defaultTaxRate = (try? c.decode(Int.self, forKey: .defaultTaxRate)) ?? 8
        showTaxBreakdown = (try? c.decode(Bool.self, forKey: .showTaxBreakdown)) ?? true
        bankTransferThresholdVND = (try? c.decode(Int.self, forKey: .bankTransferThresholdVND)) ?? 5_000_000
        productsPath = (try? c.decode(String.self, forKey: .productsPath)) ?? ""
        mediaDirectoryPath = (try? c.decode(String.self, forKey: .mediaDirectoryPath)) ?? ""
        playbookFilePath = (try? c.decode(String.self, forKey: .playbookFilePath)) ?? ""
        businessInfo = (try? c.decode(OABusinessInfo.self, forKey: .businessInfo)) ?? OABusinessInfo()
        scenarios = (try? c.decode([CSKHScenario].self, forKey: .scenarios)) ?? OAWorkspaceConfigStore.starterScenarios
        quickQueries = (try? c.decode([OAQuickQuery].self, forKey: .quickQueries)) ?? OAWorkspaceConfigStore.starterQuickQueries
    }
}

struct CatalogVariant: Codable, Hashable, Identifiable {
    let sku: String
    let label: String
    let priceVND: Int?
    let stockStatus: String?
    let isActive: Bool?

    var id: String { sku }

    private enum CodingKeys: String, CodingKey {
        case sku
        case label
        case label_vi
        case price_vnd
        case price_vat_vnd
        case stock_status
        case is_active
    }

    init(sku: String, label: String, priceVND: Int?, stockStatus: String? = nil, isActive: Bool? = true) {
        self.sku = sku
        self.label = label
        self.priceVND = priceVND
        self.stockStatus = stockStatus
        self.isActive = isActive
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sku = try c.decode(String.self, forKey: .sku)
        label = (try? c.decode(String.self, forKey: .label))
            ?? (try? c.decode(String.self, forKey: .label_vi))
            ?? sku
        priceVND = (try? c.decodeIfPresent(Int.self, forKey: .price_vnd))
            ?? (try? c.decodeIfPresent(Int.self, forKey: .price_vat_vnd))
        stockStatus = try? c.decodeIfPresent(String.self, forKey: .stock_status)
        isActive = try? c.decodeIfPresent(Bool.self, forKey: .is_active)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(sku, forKey: .sku)
        try c.encode(label, forKey: .label)
        try c.encodeIfPresent(priceVND, forKey: .price_vnd)
        try c.encodeIfPresent(stockStatus, forKey: .stock_status)
        try c.encodeIfPresent(isActive, forKey: .is_active)
    }
}

struct CatalogProduct: Codable, Hashable, Identifiable {
    let sku: String
    let slug: String
    let name: String
    let categoryName: String?
    let categorySlug: String?
    let fulfillmentLabel: String?
    let fulfillmentType: String?
    let priceVND: Int?
    let vatRate: Int?
    let vatEligible: Bool?
    let priceRangeNote: String?
    let versionBadge: String?
    let summary: String
    let productURL: String?
    let mediaFolder: String?
    let images: [String]?
    let variants: [CatalogVariant]?
    let isActive: Bool?
    let sortOrder: Int?

    var id: String { sku }

    private enum CodingKeys: String, CodingKey {
        case sku
        case slug
        case name
        case name_vi
        case category_name
        case category_slug
        case fulfillment_label
        case fulfillment_type
        case price_vnd
        case price_vat_vnd
        case vat_rate
        case vat_eligible
        case price_range_note
        case price_range_note_vi
        case version_badge
        case version_badge_vi
        case summary
        case summary_50w_vi
        case product_url
        case media_folder
        case images
        case variants
        case is_active
        case sort_order
    }

    init(
        sku: String,
        slug: String = "",
        name: String,
        categoryName: String? = nil,
        categorySlug: String? = nil,
        fulfillmentLabel: String? = nil,
        fulfillmentType: String? = nil,
        priceVND: Int? = nil,
        vatRate: Int? = nil,
        vatEligible: Bool? = true,
        priceRangeNote: String? = nil,
        versionBadge: String? = nil,
        summary: String = "",
        productURL: String? = nil,
        mediaFolder: String? = nil,
        images: [String]? = nil,
        variants: [CatalogVariant]? = nil,
        isActive: Bool? = true,
        sortOrder: Int? = nil
    ) {
        self.sku = sku
        self.slug = slug.isEmpty ? sku.lowercased() : slug
        self.name = name
        self.categoryName = categoryName
        self.categorySlug = categorySlug
        self.fulfillmentLabel = fulfillmentLabel
        self.fulfillmentType = fulfillmentType
        self.priceVND = priceVND
        self.vatRate = vatRate
        self.vatEligible = vatEligible
        self.priceRangeNote = priceRangeNote
        self.versionBadge = versionBadge
        self.summary = summary
        self.productURL = productURL
        self.mediaFolder = mediaFolder
        self.images = images
        self.variants = variants
        self.isActive = isActive
        self.sortOrder = sortOrder
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sku = try c.decode(String.self, forKey: .sku)
        let decodedSlug = (try? c.decodeIfPresent(String.self, forKey: .slug)) ?? ""
        slug = decodedSlug.isEmpty ? sku.lowercased() : decodedSlug
        name = (try? c.decode(String.self, forKey: .name))
            ?? (try? c.decode(String.self, forKey: .name_vi))
            ?? sku
        categoryName = try? c.decodeIfPresent(String.self, forKey: .category_name)
        categorySlug = try? c.decodeIfPresent(String.self, forKey: .category_slug)
        fulfillmentLabel = try? c.decodeIfPresent(String.self, forKey: .fulfillment_label)
        fulfillmentType = try? c.decodeIfPresent(String.self, forKey: .fulfillment_type)
        priceVND = (try? c.decodeIfPresent(Int.self, forKey: .price_vnd))
            ?? (try? c.decodeIfPresent(Int.self, forKey: .price_vat_vnd))
        vatRate = try? c.decodeIfPresent(Int.self, forKey: .vat_rate)
        vatEligible = try? c.decodeIfPresent(Bool.self, forKey: .vat_eligible)
        priceRangeNote = (try? c.decodeIfPresent(String.self, forKey: .price_range_note))
            ?? (try? c.decodeIfPresent(String.self, forKey: .price_range_note_vi))
        versionBadge = (try? c.decodeIfPresent(String.self, forKey: .version_badge))
            ?? (try? c.decodeIfPresent(String.self, forKey: .version_badge_vi))
        summary = (try? c.decode(String.self, forKey: .summary))
            ?? (try? c.decode(String.self, forKey: .summary_50w_vi))
            ?? ""
        productURL = try? c.decodeIfPresent(String.self, forKey: .product_url)
        mediaFolder = try? c.decodeIfPresent(String.self, forKey: .media_folder)
        images = try? c.decodeIfPresent([String].self, forKey: .images)
        variants = try? c.decodeIfPresent([CatalogVariant].self, forKey: .variants)
        isActive = try? c.decodeIfPresent(Bool.self, forKey: .is_active)
        sortOrder = try? c.decodeIfPresent(Int.self, forKey: .sort_order)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(sku, forKey: .sku)
        try c.encode(slug, forKey: .slug)
        try c.encode(name, forKey: .name)
        try c.encodeIfPresent(categoryName, forKey: .category_name)
        try c.encodeIfPresent(categorySlug, forKey: .category_slug)
        try c.encodeIfPresent(fulfillmentLabel, forKey: .fulfillment_label)
        try c.encodeIfPresent(fulfillmentType, forKey: .fulfillment_type)
        try c.encodeIfPresent(priceVND, forKey: .price_vnd)
        try c.encodeIfPresent(vatRate, forKey: .vat_rate)
        try c.encodeIfPresent(vatEligible, forKey: .vat_eligible)
        try c.encodeIfPresent(priceRangeNote, forKey: .price_range_note)
        try c.encodeIfPresent(versionBadge, forKey: .version_badge)
        try c.encode(summary, forKey: .summary)
        try c.encodeIfPresent(productURL, forKey: .product_url)
        try c.encodeIfPresent(mediaFolder, forKey: .media_folder)
        try c.encodeIfPresent(images, forKey: .images)
        try c.encodeIfPresent(variants, forKey: .variants)
        try c.encodeIfPresent(isActive, forKey: .is_active)
        try c.encodeIfPresent(sortOrder, forKey: .sort_order)
    }

    var activeVariants: [CatalogVariant] {
        (variants ?? []).filter { $0.isActive != false }
    }

    var effectiveCategoryLabel: String {
        if let categoryName, !categoryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return categoryName
        }
        if let categorySlug, !categorySlug.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return categorySlug
                .replacingOccurrences(of: "-", with: " ")
                .capitalized
        }
        return "Sản phẩm"
    }

    var isInStock: Bool {
        let ft = (fulfillmentType ?? "").lowercased()
        if ft == "in_stock" || ft == "in_stock_local" || ft.hasPrefix("in_stock") {
            return true
        }
        let fl = (fulfillmentLabel ?? "").lowercased()
        return fl.contains("sẵn") || fl.contains("còn hàng")
    }

    var effectiveFulfillmentLabel: String {
        if let fulfillmentLabel, !fulfillmentLabel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return fulfillmentLabel
        }
        switch (fulfillmentType ?? "").lowercased() {
        case "in_stock", "in_stock_local":
            return "Sẵn hàng"
        case "pre_order", "npp_order":
            return "Đặt trước"
        case "contact_quote":
            return "Liên hệ báo giá"
        default:
            return isInStock ? "Sẵn hàng" : "Liên hệ"
        }
    }

    func resolvedURL(websiteBase: String) -> String? {
        if let productURL, !productURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return productURL
        }
        let base = websiteBase.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard !base.isEmpty, !slug.isEmpty else { return nil }
        return "\(base)/san-pham/\(slug)/"
    }
}

struct CatalogProductListEnvelope: Codable {
    var products: [CatalogProduct]
}

struct ProductMediaSlide: Hashable, Identifiable {
    let id: String
    let filename: String
    let title: String
    let url: URL
}

struct BusinessFactRow: Hashable, Identifiable {
    let id: String
    let label: String
    let value: String
    let copyValue: String
}

enum OAWorkspaceConfigStore {
    static var configFileURL: URL {
        Layout.system().profilesRoot.appendingPathComponent("oa-workspace.json")
    }

    static var profilesFolderURL: URL {
        Layout.system().profilesRoot
    }

    static func load() -> OAWorkspaceConfig {
        guard let data = try? Data(contentsOf: configFileURL),
              let decoded = try? JSONDecoder().decode(OAWorkspaceConfig.self, from: data) else {
            return defaultConfig()
        }
        return decoded
    }

    static func save(_ config: OAWorkspaceConfig) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: profilesFolderURL, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(config)
        try data.write(to: configFileURL, options: .atomic)
    }

    static func defaultConfig() -> OAWorkspaceConfig {
        OAWorkspaceConfig()
    }

    static let starterScenarios: [CSKHScenario] = [
        CSKHScenario(
            id: "sc_welcome",
            shortcut: "/chao",
            title: "Chào khách & hỏi nhu cầu",
            text: "Chào anh/chị, cảm ơn anh/chị đã liên hệ {{ten_shop}}. Anh/chị đang quan tâm sản phẩm hoặc dịch vụ nào để bên em tư vấn cấu hình và báo giá chính xác ạ?"
        ),
        CSKHScenario(
            id: "sc_consult",
            shortcut: "/tu-van",
            title: "Xin thông tin tư vấn nhanh",
            text: "Dạ anh/chị cho em xin thêm nhu cầu sử dụng, số lượng dự kiến và khu vực nhận hàng để bên em kiểm tra tồn kho và đề xuất phương án phù hợp nhất ạ."
        ),
        CSKHScenario(
            id: "sc_quote",
            shortcut: "/bao-gia",
            title: "Hướng dẫn nhận báo giá",
            text: "Để nhận báo giá chính thức từ {{ten_shop}}, anh/chị gửi giúp tên sản phẩm hoặc mã SKU + số lượng (kèm thông tin xuất hóa đơn nếu cần). Hotline hỗ trợ: {{hotline}}."
        ),
        CSKHScenario(
            id: "sc_shipping",
            shortcut: "/giao-hang",
            title: "Xác nhận giao nhận & kiểm tra hàng",
            text: "Anh/chị vui lòng gửi Tên người nhận + Số điện thoại + Địa chỉ chi tiết để bên em lên đơn và gửi mã vận đơn theo dõi. Khi nhận hàng anh/chị quay giúp video mở hộp để được hỗ trợ bảo hành nhanh nhất ạ."
        ),
        CSKHScenario(
            id: "sc_thanks",
            shortcut: "/cam-on",
            title: "Cảm ơn & hỗ trợ sau bán",
            text: "Cảm ơn anh/chị đã tin tưởng {{ten_shop}}. Trong quá trình sử dụng nếu cần hỗ trợ kỹ thuật hoặc bảo hành, anh/chị nhắn trực tiếp tại đây hoặc liên hệ {{hotline}}."
        ),
    ]

    static let starterQuickQueries: [OAQuickQuery] = [
        OAQuickQuery(
            syntax: "#baogia",
            summary: "Yêu cầu báo giá sản phẩm",
            text: "Anh/chị nhắn giúp tên sản phẩm, số lượng và yêu cầu xuất hóa đơn (nếu có) để {{ten_shop}} gửi báo giá chi tiết. Xem thêm tại {{website}} hoặc liên hệ {{hotline}}."
        ),
        OAQuickQuery(
            syntax: "#sanpham",
            summary: "Thông tin danh mục sản phẩm",
            text: "Anh/chị có thể xem danh mục sản phẩm mới nhất của {{ten_shop}} tại {{website}} hoặc nhắn trực tiếp nhu cầu tại đây để nhân viên gửi ảnh và thông số chi tiết."
        ),
        OAQuickQuery(
            syntax: "#diachi",
            summary: "Địa chỉ & giờ làm việc",
            text: "Địa chỉ {{ten_shop}}: {{dia_chi}}. Liên hệ trước khi qua qua Hotline: {{hotline}}."
        ),
        OAQuickQuery(
            syntax: "#lienhe",
            summary: "Thông tin liên hệ & chuyển khoản",
            text: "Hotline: {{hotline}} · Email: {{email}} · Thanh toán: {{ngan_hang}}."
        ),
    ]

    static func demoConfig() -> OAWorkspaceConfig {
        OAWorkspaceConfig(
            oaName: "Cửa hàng Công nghệ Mẫu",
            oaId: "1234567890123456789",
            websiteURL: "https://example.com",
            defaultTaxRate: 8,
            showTaxBreakdown: true,
            bankTransferThresholdVND: 5_000_000,
            productsPath: "",
            mediaDirectoryPath: "",
            playbookFilePath: "",
            businessInfo: OABusinessInfo(
                companyName: "CÔNG TY TNHH CÔNG NGHỆ MẪU",
                taxCode: "0101234567",
                address: "123 Đường Mẫu, Quận 1, TP. Hồ Chí Minh",
                bankAccount: "Ngân hàng Mẫu — STK: 0000123456 — Chủ TK: CÔNG TY TNHH CÔNG NGHỆ MẪU",
                hotline: "0900.000.000",
                email: "lienhe@example.com",
                invoiceNote: "Xuất hóa đơn GTGT điện tử theo yêu cầu. Đơn từ 5.000.000đ vui lòng chuyển khoản vào tài khoản công ty."
            ),
            scenarios: starterScenarios,
            quickQueries: starterQuickQueries
        )
    }

    static func demoProducts() -> [CatalogProduct] {
        [
            CatalogProduct(
                sku: "SP-001",
                slug: "thiet-bi-van-phong-pro-s1",
                name: "Thiết bị Văn phòng Pro S1",
                categoryName: "Thiết bị",
                fulfillmentLabel: "Sẵn hàng",
                fulfillmentType: "in_stock",
                priceVND: 8_990_000,
                vatRate: 8,
                vatEligible: true,
                summary: "Phiên bản tiêu chuẩn phù hợp doanh nghiệp vừa và nhỏ, hỗ trợ kết nối không dây và bảo hành 12 tháng chính hãng.",
                variants: [
                    CatalogVariant(sku: "SP-001-STD", label: "Bản Tiêu chuẩn", priceVND: 8_990_000, stockStatus: "in_stock"),
                    CatalogVariant(sku: "SP-001-PRO", label: "Bản Kèm phụ kiện", priceVND: 11_490_000, stockStatus: "in_stock"),
                ],
                sortOrder: 1
            ),
            CatalogProduct(
                sku: "SP-002",
                slug: "bo-kit-tich-hop-smart-k2",
                name: "Bộ Kit Tích hợp Smart K2",
                categoryName: "Giải pháp",
                fulfillmentLabel: "Đặt trước",
                fulfillmentType: "pre_order",
                priceVND: 14_500_000,
                vatRate: 8,
                vatEligible: true,
                summary: "Giải pháp đồng bộ dữ liệu cho cửa hàng bán lẻ, cài đặt nhanh trong 15 phút và có hóa đơn VAT đầy đủ.",
                sortOrder: 2
            ),
            CatalogProduct(
                sku: "SP-003",
                slug: "goi-bao-tri-va-vat-tu-dinh-ky",
                name: "Gói Bảo trì & Vật tư Định kỳ",
                categoryName: "Phụ kiện & Dịch vụ",
                fulfillmentLabel: "Liên hệ báo giá",
                fulfillmentType: "contact_quote",
                priceVND: nil,
                vatRate: 8,
                vatEligible: true,
                priceRangeNote: "Báo giá theo số lượng thiết bị",
                summary: "Cung cấp vật tư thay thế chính hãng và kiểm tra định kỳ theo hợp đồng doanh nghiệp.",
                sortOrder: 3
            ),
        ]
    }

    static func exportSampleKit(to folder: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        let productsData = try encoder.encode(demoProducts())
        try productsData.write(to: folder.appendingPathComponent("products.example.json"), options: .atomic)

        let playbook = OAPlaybookPayload(scenarios: starterScenarios, quick_queries: starterQuickQueries)
        let playbookData = try encoder.encode(playbook)
        try playbookData.write(to: folder.appendingPathComponent("playbooks.example.json"), options: .atomic)
    }
}
