import AppKit
import Darwin
import Foundation

@MainActor
final class OAWorkspaceModel: ObservableObject {
    @Published var config: OAWorkspaceConfig
    @Published var selectedTab: CSKHTab = .products
    @Published var showingSettings: Bool = false

    @Published var isWindowOpen: Bool = false
    @Published var diskUsageBytes: Int64?
    @Published var ramUsageBytes: Int64?
    @Published var lastUsedAt: Date?

    @Published var startPage: OAStartPage = .chat
    @Published var currentURLString: String = OAStartPage.chat.url.absoluteString
    @Published var pageTitle: String = "Zalo Official Account"
    @Published var isLoadingWeb: Bool = false
    @Published var loadingProgress: Double = 0
    @Published var canGoBack: Bool = false
    @Published var canGoForward: Bool = false
    @Published var webErrorMessage: String?

    @Published var products: [CatalogProduct] = []
    @Published var searchQuery: String = ""
    @Published var selectedCategory: String = "Tất cả"
    @Published var selectedProductSKU: String?
    @Published var selectedVariantSKU: String?
    @Published var quoteQuantity: Int = 1

    @Published var scenarios: [CSKHScenario] = []
    @Published var quickQueries: [OAQuickQuery] = []
    @Published var playbookSearch: String = ""

    @Published var mediaSlides: [ProductMediaSlide] = []
    @Published var copiedToast: String?
    @Published var dataLoadNote: String?

    var webViewReloadRequested: (() -> Void)?
    var webViewBackRequested: (() -> Void)?
    var webViewForwardRequested: (() -> Void)?
    var webViewNavigateRequested: ((URL) -> Void)?

    let isDemo: Bool
    private var toastTask: Task<Void, Never>?
    private var metricsTimer: Timer?
    private let defaults: UserDefaults
    private static let lastUsedDefaultsKey = "oa.lastUsedAt"

    init(isDemo: Bool = false) {
        self.isDemo = isDemo
        self.defaults = isDemo ? (UserDefaults(suiteName: "local.zalo-switcher.demo") ?? .standard) : .standard
        self.config = isDemo ? OAWorkspaceConfigStore.demoConfig() : OAWorkspaceConfigStore.load()
        self.lastUsedAt = self.defaults.object(forKey: Self.lastUsedDefaultsKey) as? Date
        reloadAll()
        refreshResourceMetrics()
    }

    var cardTitle: String {
        let name = config.oaName.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "Zalo Official Account" : "Zalo OA — \(name)"
    }

    var windowTitle: String {
        let name = config.oaName.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "Zalo OA Workspace" : "Zalo OA — \(name)"
    }

    var shopDisplayName: String {
        let oa = config.oaName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !oa.isEmpty { return oa }
        let company = config.businessInfo.companyName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !company.isEmpty { return company }
        return "Shop"
    }

    var maskedOAID: String? {
        let trimmed = config.oaId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 4 else { return nil }
        return "ID OA …\(trimmed.suffix(4))"
    }

    var availableCategories: [String] {
        var seen = Set<String>()
        var result = ["Tất cả"]
        for product in products {
            let label = product.effectiveCategoryLabel
            if seen.insert(label).inserted {
                result.append(label)
            }
        }
        return result
    }

    func markOpened() {
        isWindowOpen = true
        let now = Date()
        lastUsedAt = now
        defaults.set(now, forKey: Self.lastUsedDefaultsKey)
        refreshResourceMetrics()
        metricsTimer?.invalidate()
        metricsTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshResourceMetrics()
            }
        }
    }

    func markClosed() {
        isWindowOpen = false
        let now = Date()
        lastUsedAt = now
        defaults.set(now, forKey: Self.lastUsedDefaultsKey)
        metricsTimer?.invalidate()
        metricsTimer = nil
        ramUsageBytes = nil
        refreshResourceMetrics()
    }

    func refreshResourceMetrics() {
        ramUsageBytes = isWindowOpen ? Self.currentProcessFootprintBytes() : nil
        let dirs = Self.cacheDirectories()
        DispatchQueue.global(qos: .utility).async { [weak self] in
            var total: Int64 = 0
            for dir in dirs where FileManager.default.fileExists(atPath: dir.path) {
                total += Self.directoryAllocatedSize(dir)
            }
            Task { @MainActor [weak self] in
                self?.diskUsageBytes = total > 0 ? total : nil
            }
        }
    }

    private nonisolated static func cacheDirectories() -> [URL] {
        let library = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library", isDirectory: true)
        let bundleID = Bundle.main.bundleIdentifier ?? "local.zalo-switcher"
        return [
            library.appendingPathComponent("WebKit/\(bundleID)", isDirectory: true),
            library.appendingPathComponent("Caches/\(bundleID)", isDirectory: true),
            library.appendingPathComponent("HTTPStorages/\(bundleID)", isDirectory: true),
        ]
    }

    private nonisolated static func directoryAllocatedSize(_ url: URL) -> Int64 {
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .totalFileAllocatedSizeKey, .fileAllocatedSizeKey]
        guard let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: Array(keys)) else {
            return 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(forKeys: keys), values.isRegularFile == true else { continue }
            total += Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? 0)
        }
        return total
    }

    private nonisolated static func currentProcessFootprintBytes() -> Int64? {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.stride / MemoryLayout<natural_t>.stride)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        return Int64(info.phys_footprint)
    }

    var filteredProducts: [CatalogProduct] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return products.filter { product in
            if selectedCategory != "Tất cả" && product.effectiveCategoryLabel != selectedCategory {
                return false
            }
            if q.isEmpty { return true }
            return product.name.lowercased().contains(q)
                || product.sku.lowercased().contains(q)
                || (product.versionBadge?.lowercased().contains(q) ?? false)
        }
    }

    var selectedProduct: CatalogProduct? {
        if let sku = selectedProductSKU, let found = products.first(where: { $0.sku == sku }) {
            return found
        }
        return filteredProducts.first ?? products.first
    }

    var activeVariant: CatalogVariant? {
        guard let product = selectedProduct else { return nil }
        let variants = product.activeVariants
        if let sku = selectedVariantSKU, let match = variants.first(where: { $0.sku == sku }) {
            return match
        }
        return variants.first
    }

    var activeUnitPriceVND: Int? {
        activeVariant?.priceVND ?? selectedProduct?.priceVND
    }

    var activeDisplaySKU: String {
        activeVariant?.sku ?? selectedProduct?.sku ?? ""
    }

    var activeFulfillmentLabel: String {
        if let status = activeVariant?.stockStatus?.lowercased() {
            switch status {
            case "in_stock", "in_stock_local": return "Sẵn hàng"
            case "pre_order", "npp_order": return "Đặt trước"
            case "contact_quote": return "Liên hệ báo giá"
            default: break
            }
        }
        return selectedProduct?.effectiveFulfillmentLabel ?? "Liên hệ"
    }

    var effectiveTaxRate: Int {
        selectedProduct?.vatRate ?? config.defaultTaxRate
    }

    var subtotalVND: Int? {
        guard let unit = activeUnitPriceVND else { return nil }
        return unit * max(1, quoteQuantity)
    }

    var subtotalPreTaxVND: Int? {
        guard config.showTaxBreakdown, let total = subtotalVND, effectiveTaxRate > 0 else { return nil }
        let divisor = 1.0 + Double(effectiveTaxRate) / 100.0
        return Int((Double(total) / divisor).rounded())
    }

    var filteredScenarios: [CSKHScenario] {
        let q = playbookSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return scenarios }
        return scenarios.filter {
            $0.shortcut.lowercased().contains(q)
                || $0.title.lowercased().contains(q)
                || resolvePlaceholders($0.text).lowercased().contains(q)
        }
    }

    var filteredQueries: [OAQuickQuery] {
        let q = playbookSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return quickQueries }
        return quickQueries.filter {
            $0.syntax.lowercased().contains(q)
                || $0.summary.lowercased().contains(q)
                || resolvePlaceholders($0.text).lowercased().contains(q)
        }
    }

    var businessFactRows: [BusinessFactRow] {
        var rows: [BusinessFactRow] = []
        let info = config.businessInfo
        func appendIfPresent(id: String, label: String, value: String, copyValue: String? = nil) {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            rows.append(BusinessFactRow(id: id, label: label, value: trimmed, copyValue: copyValue ?? trimmed))
        }
        appendIfPresent(id: "company", label: "Đơn vị / Cửa hàng", value: info.companyName)
        appendIfPresent(id: "taxCode", label: "Mã số thuế", value: info.taxCode)
        appendIfPresent(id: "address", label: "Địa chỉ", value: info.address)
        appendIfPresent(id: "bank", label: "Tài khoản ngân hàng", value: info.bankAccount)
        appendIfPresent(id: "hotline", label: "Hotline / Zalo", value: info.hotline)
        appendIfPresent(id: "email", label: "Email", value: info.email)
        let trimmedOAId = config.oaId.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedOAId.isEmpty {
            let link = "https://zalo.me/\(trimmedOAId)"
            rows.append(BusinessFactRow(id: "oa_link", label: "Zalo OA ID / Link", value: link, copyValue: link))
        }
        appendIfPresent(id: "website", label: "Website", value: config.websiteURL)
        return rows
    }

    func selectProduct(_ product: CatalogProduct) {
        selectedProductSKU = product.sku
        selectedVariantSKU = product.activeVariants.first?.sku
        quoteQuantity = 1
        refreshMediaSlides(for: product)
    }

    func saveConfig(_ updated: OAWorkspaceConfig) throws {
        if !isDemo {
            try OAWorkspaceConfigStore.save(updated)
        }
        config = updated
        reloadAll()
        showToast("Đã lưu cấu hình Zalo OA")
    }

    func reloadAll() {
        if isDemo {
            products = OAWorkspaceConfigStore.demoProducts()
            scenarios = config.scenarios
            quickQueries = config.quickQueries
            dataLoadNote = nil
        } else {
            config = OAWorkspaceConfigStore.load()
            loadProductsFromConfiguredPath()
            loadPlaybooks()
        }

        if !availableCategories.contains(selectedCategory) {
            selectedCategory = "Tất cả"
        }

        if let current = selectedProduct {
            refreshMediaSlides(for: current)
            if selectedVariantSKU == nil || !current.activeVariants.contains(where: { $0.sku == selectedVariantSKU }) {
                selectedVariantSKU = current.activeVariants.first?.sku
            }
        } else if let first = products.first {
            selectProduct(first)
        } else {
            mediaSlides = []
        }
    }

    private func loadProductsFromConfiguredPath() {
        let rawPath = config.productsPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rawPath.isEmpty else {
            products = []
            dataLoadNote = "Chưa liên kết file hoặc thư mục JSON sản phẩm."
            return
        }

        let url = URL(fileURLWithPath: (rawPath as NSString).expandingTildeInPath)
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else {
            products = []
            dataLoadNote = "Không tìm thấy đường dẫn sản phẩm đã cấu hình: \(url.lastPathComponent)"
            return
        }

        let decoder = JSONDecoder()
        var loaded: [CatalogProduct] = []

        if isDir.boolValue {
            let files = (try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? []
            for file in files where file.pathExtension.lowercased() == "json" {
                guard let data = try? Data(contentsOf: file) else { continue }
                loaded.append(contentsOf: decodeProducts(from: data, using: decoder))
            }
        } else if let data = try? Data(contentsOf: url) {
            loaded.append(contentsOf: decodeProducts(from: data, using: decoder))
        }

        loaded = loaded.filter { $0.isActive != false && $0.vatEligible != false }
        loaded.sort { lhs, rhs in
            let lo = lhs.sortOrder ?? Int.max
            let ro = rhs.sortOrder ?? Int.max
            if lo != ro { return lo < ro }
            return lhs.slug < rhs.slug
        }

        products = loaded
        dataLoadNote = loaded.isEmpty ? "Không đọc được sản phẩm hợp lệ từ \(url.lastPathComponent)." : nil
    }

    private func decodeProducts(from data: Data, using decoder: JSONDecoder) -> [CatalogProduct] {
        if let list = try? decoder.decode([CatalogProduct].self, from: data) {
            return list
        }
        if let envelope = try? decoder.decode(CatalogProductListEnvelope.self, from: data) {
            return envelope.products
        }
        if let single = try? decoder.decode(CatalogProduct.self, from: data) {
            return [single]
        }
        return []
    }

    private func loadPlaybooks() {
        var loadedScenarios = config.scenarios
        var loadedQueries = config.quickQueries

        let rawPath = config.playbookFilePath.trimmingCharacters(in: .whitespacesAndNewlines)
        if !rawPath.isEmpty {
            let url = URL(fileURLWithPath: (rawPath as NSString).expandingTildeInPath)
            if let data = try? Data(contentsOf: url),
               let payload = try? JSONDecoder().decode(OAPlaybookPayload.self, from: data) {
                if let s = payload.scenarios, !s.isEmpty { loadedScenarios = s }
                if let q = payload.quick_queries, !q.isEmpty { loadedQueries = q }
            }
        }

        scenarios = loadedScenarios
        quickQueries = loadedQueries
    }

    func refreshMediaSlides(for product: CatalogProduct) {
        let rawMediaPath = config.mediaDirectoryPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rawMediaPath.isEmpty else {
            mediaSlides = []
            return
        }

        let fm = FileManager.default
        let root = URL(fileURLWithPath: (rawMediaPath as NSString).expandingTildeInPath, isDirectory: true)
        var dirsToTry: [URL] = []
        if let folder = product.mediaFolder, !folder.isEmpty {
            dirsToTry.append(root.appendingPathComponent(folder).appendingPathComponent("out/shopee_1x1", isDirectory: true))
            dirsToTry.append(root.appendingPathComponent(folder, isDirectory: true))
        }
        dirsToTry.append(root.appendingPathComponent(product.slug, isDirectory: true))
        dirsToTry.append(root.appendingPathComponent(product.sku, isDirectory: true))

        var slides: [ProductMediaSlide] = []
        for dir in dirsToTry where fm.fileExists(atPath: dir.path) {
            let files = (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
            let imgs = files
                .filter { ["jpg", "jpeg", "png", "webp"].contains($0.pathExtension.lowercased()) }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
            if !imgs.isEmpty {
                slides = imgs.map { url in
                    ProductMediaSlide(
                        id: url.path,
                        filename: url.lastPathComponent,
                        title: Self.humanTitle(for: url.lastPathComponent),
                        url: url
                    )
                }
                break
            }
        }
        mediaSlides = slides
    }

    func currentMediaFolderURL() -> URL? {
        if let folder = mediaSlides.first?.url.deletingLastPathComponent() {
            return folder
        }
        let rawMediaPath = config.mediaDirectoryPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rawMediaPath.isEmpty else { return nil }
        return URL(fileURLWithPath: (rawMediaPath as NSString).expandingTildeInPath, isDirectory: true)
    }

    func openPage(_ page: OAStartPage) {
        startPage = page
        webErrorMessage = nil
        webViewNavigateRequested?(page.url)
    }

    func resolvePlaceholders(_ template: String) -> String {
        let info = config.businessInfo
        let replacements: [(String, String, String)] = [
            ("{{ten_shop}}", shopDisplayName, "Shop"),
            ("{{hotline}}", info.hotline, "(chưa cấu hình hotline)"),
            ("{{email}}", info.email, "(chưa cấu hình email)"),
            ("{{website}}", config.websiteURL, "(chưa cấu hình website)"),
            ("{{dia_chi}}", info.address, "(chưa cấu hình địa chỉ)"),
            ("{{ngan_hang}}", info.bankAccount, "(chưa cấu hình tài khoản ngân hàng)"),
            ("{{mst}}", info.taxCode, "(chưa cấu hình MST)"),
        ]
        var output = template
        for (token, rawValue, fallback) in replacements {
            let clean = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
            output = output.replacingOccurrences(of: token, with: clean.isEmpty ? fallback : clean)
        }
        return output
    }

    func buildShortQuoteText() -> String {
        guard let product = selectedProduct else { return "" }
        let qty = max(1, quoteQuantity)
        let variantLine = activeVariant.map { " (\($0.label))" } ?? ""
        var lines: [String] = [
            "Dạ \(shopDisplayName) gửi anh/chị thông tin \(product.name)\(variantLine):",
            "• Mã SKU: \(activeDisplaySKU) · Trạng thái: \(activeFulfillmentLabel)",
        ]

        let taxSuffix = config.showTaxBreakdown && effectiveTaxRate > 0 ? " (đã gồm VAT \(effectiveTaxRate)%)" : ""
        if let unit = activeUnitPriceVND, let total = subtotalVND {
            let unitFormatted = Self.formatVND(unit)
            if qty > 1 {
                lines.append("• Đơn giá: \(unitFormatted) × \(qty) = \(Self.formatVND(total))\(taxSuffix)")
            } else {
                lines.append("• Giá bán: \(unitFormatted)\(taxSuffix)")
            }
            let bank = config.businessInfo.bankAccount.trimmingCharacters(in: .whitespacesAndNewlines)
            if !bank.isEmpty && config.bankTransferThresholdVND > 0 && total >= config.bankTransferThresholdVND {
                lines.append("• Thanh toán chuyển khoản: \(bank)")
            }
        } else {
            let note = (product.priceRangeNote?.isEmpty == false) ? product.priceRangeNote! : "Liên hệ báo giá"
            lines.append("• Báo giá: \(note) (số lượng: \(qty))")
        }

        if let url = product.resolvedURL(websiteBase: config.websiteURL) {
            lines.append("• Chi tiết & thông số: \(url)")
        }
        return lines.joined(separator: "\n")
    }

    func buildSpecsText() -> String {
        guard let product = selectedProduct else { return "" }
        var lines = [
            "\(product.name) [\(activeDisplaySKU)]",
            product.summary,
        ].filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        if let url = product.resolvedURL(websiteBase: config.websiteURL) {
            lines.append("Xem cấu hình & chi tiết: \(url)")
        }
        return lines.joined(separator: "\n")
    }

    func buildInvoiceTemplateText() -> String? {
        let info = config.businessInfo
        var lines: [String] = []
        let company = info.companyName.trimmingCharacters(in: .whitespacesAndNewlines)
        let mst = info.taxCode.trimmingCharacters(in: .whitespacesAndNewlines)
        if !company.isEmpty {
            lines.append(mst.isEmpty ? "• Đơn vị: \(company)" : "• Đơn vị: \(company) (MST: \(mst))")
        } else if !mst.isEmpty {
            lines.append("• Mã số thuế: \(mst)")
        }
        if !info.address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lines.append("• Địa chỉ: \(info.address.trimmingCharacters(in: .whitespacesAndNewlines))")
        }
        if !info.bankAccount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lines.append("• Thanh toán: \(info.bankAccount.trimmingCharacters(in: .whitespacesAndNewlines))")
        }
        if !info.invoiceNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lines.append("• Ghi chú: \(info.invoiceNote.trimmingCharacters(in: .whitespacesAndNewlines))")
        }
        guard !lines.isEmpty else { return nil }
        return (["Thông tin thanh toán / xuất hóa đơn — \(shopDisplayName):"] + lines).joined(separator: "\n")
    }

    func copyText(_ text: String, label: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        showToast("Đã chép \(label)")
    }

    func copyImage(_ url: URL, label: String) {
        guard let image = NSImage(contentsOf: url),
              let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            showToast("Không đọc được ảnh \(label)")
            return
        }
        let rep = NSBitmapImageRep(cgImage: cg)
        guard let pngData = rep.representation(using: .png, properties: [:]) else {
            showToast("Lỗi chuyển ảnh PNG")
            return
        }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.declareTypes([.png, .tiff], owner: nil)
        pb.setData(pngData, forType: .png)
        if let tiff = image.tiffRepresentation {
            pb.setData(tiff, forType: .tiff)
        }
        showToast("Đã chép ảnh \(label) — bấm ⌘V trong Zalo chat")
    }

    func showToast(_ message: String) {
        copiedToast = message
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled else { return }
            self?.copiedToast = nil
        }
    }

    static func formatVND(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = "."
        formatter.locale = Locale(identifier: "vi_VN")
        let formatted = formatter.string(from: NSNumber(value: value)) ?? "\(value)"
        return "\(formatted) đ"
    }

    private static func humanTitle(for filename: String) -> String {
        let stem = (filename as NSString).deletingPathExtension
        let parts = stem.split(separator: "_", maxSplits: 1)
        if parts.count == 2 {
            return "\(parts[0]) · \(parts[1].replacingOccurrences(of: "_", with: " "))"
        }
        return stem.replacingOccurrences(of: "_", with: " ")
    }
}
