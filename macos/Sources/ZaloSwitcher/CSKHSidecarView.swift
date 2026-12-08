import AppKit
import SwiftUI

private let oaAccent = Color.accentColor
private let oaSuccess = Color(red: 0.016, green: 0.471, blue: 0.341)

struct CSKHSidecarView: View {
    @ObservedObject var model: OAWorkspaceModel

    var body: some View {
        VStack(spacing: 0) {
            sidecarHeader
            Divider()

            Group {
                switch model.selectedTab {
                case .products:
                    ProductsTabView(model: model)
                case .playbooks:
                    PlaybooksTabView(model: model)
                case .media:
                    MediaTabView(model: model)
                case .info:
                    BusinessInfoTabView(model: model)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if let toast = model.copiedToast {
                Divider()
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(oaSuccess)
                    Text(toast)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color(nsColor: .controlBackgroundColor))
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var sidecarHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Trợ lý CSKH")
                        .font(.headline)
                    Text(model.config.oaName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? "Chép nhanh báo giá, kịch bản và ảnh sang OA"
                        : model.config.oaName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                if !model.products.isEmpty {
                    Text("\(model.products.count) SP")
                        .font(.caption2.monospacedDigit().weight(.semibold))
                        .foregroundStyle(oaAccent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(oaAccent.opacity(0.12), in: Capsule())
                }
                Button {
                    model.showingSettings = true
                } label: {
                    Image(systemName: "slider.horizontal.3")
                }
                .buttonStyle(.borderless)
                .help("Cấu hình Zalo OA & nguồn dữ liệu")
            }

            Picker("Mục CSKH", selection: $model.selectedTab) {
                ForEach(CSKHTab.allCases) { tab in
                    Text(tab.title).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.6))
    }
}

private struct ProductsTabView: View {
    @ObservedObject var model: OAWorkspaceModel

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField("Tìm tên sản phẩm, mã SKU...", text: $model.searchQuery)
                        .textFieldStyle(.plain)
                        .font(.callout)
                    if !model.searchQuery.isEmpty {
                        Button {
                            model.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
                )

                if model.availableCategories.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(model.availableCategories, id: \.self) { category in
                                let active = model.selectedCategory == category
                                Button {
                                    model.selectedCategory = category
                                } label: {
                                    Text(category)
                                        .font(.caption.weight(active ? .semibold : .regular))
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .background(
                                            active ? oaAccent.opacity(0.14) : Color(nsColor: .controlBackgroundColor),
                                            in: Capsule()
                                        )
                                        .overlay(
                                            Capsule().strokeBorder(
                                                active ? oaAccent.opacity(0.45) : Color(nsColor: .separatorColor),
                                                lineWidth: 1
                                            )
                                        )
                                        .foregroundStyle(active ? oaAccent : .primary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .padding(10)

            Divider()

            if model.products.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "shippingbox")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    Text(model.dataLoadNote ?? "Chưa liên kết danh mục sản phẩm.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Cấu hình nguồn sản phẩm…") {
                        model.showingSettings = true
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(16)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(Array(model.filteredProducts.enumerated()), id: \.element.id) { idx, product in
                            ProductRowCard(
                                index: idx + 1,
                                product: product,
                                showTaxNote: model.config.showTaxBreakdown,
                                defaultTaxRate: model.config.defaultTaxRate,
                                isSelected: model.selectedProduct?.sku == product.sku
                            ) {
                                model.selectProduct(product)
                            }
                        }
                    }
                    .padding(10)
                }
            }

            if let selected = model.selectedProduct {
                Divider()
                QuoteCalculatorPanel(model: model, product: selected)
            }
        }
    }
}

private struct ProductRowCard: View {
    let index: Int
    let product: CatalogProduct
    let showTaxNote: Bool
    let defaultTaxRate: Int
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(alignment: .top, spacing: 8) {
                Text(String(format: "%02d", index))
                    .font(.caption2.monospacedDigit().weight(.semibold))
                    .foregroundStyle(isSelected ? .white : .secondary)
                    .frame(width: 22, height: 22)
                    .background(isSelected ? oaAccent : Color(nsColor: .quaternaryLabelColor).opacity(0.25), in: RoundedRectangle(cornerRadius: 5))

                VStack(alignment: .leading, spacing: 3) {
                    Text(product.name)
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 6) {
                        Text(product.sku)
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                        Text("·")
                            .foregroundStyle(.tertiary)
                        Text(product.effectiveFulfillmentLabel)
                            .font(.caption2)
                            .foregroundStyle(product.isInStock ? oaSuccess : .secondary)
                    }
                }

                Spacer(minLength: 6)

                VStack(alignment: .trailing, spacing: 2) {
                    if let price = product.priceVND {
                        Text(OAWorkspaceModel.formatVND(price))
                            .font(.callout.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.primary)
                        let rate = product.vatRate ?? defaultTaxRate
                        if showTaxNote && rate > 0 {
                            Text("Đã VAT \(rate)%")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Text("Báo giá")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(oaAccent)
                        Text("Theo yêu cầu")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                isSelected ? oaAccent.opacity(0.09) : Color(nsColor: .controlBackgroundColor),
                in: RoundedRectangle(cornerRadius: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(isSelected ? oaAccent.opacity(0.55) : Color(nsColor: .separatorColor), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct QuoteCalculatorPanel: View {
    @ObservedObject var model: OAWorkspaceModel
    let product: CatalogProduct

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Báo giá nhanh · \(model.activeDisplaySKU)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Text(product.effectiveCategoryLabel)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(oaAccent)
            }

            if product.activeVariants.count > 1 {
                Picker("Phiên bản", selection: Binding(
                    get: { model.selectedVariantSKU ?? product.activeVariants.first?.sku ?? "" },
                    set: { model.selectedVariantSKU = $0 }
                )) {
                    ForEach(product.activeVariants) { variant in
                        Text(variant.label).tag(variant.sku)
                    }
                }
                .labelsHidden()
                .controlSize(.small)
            }

            HStack(spacing: 10) {
                Stepper(value: $model.quoteQuantity, in: 1...99) {
                    Text("SL: \(model.quoteQuantity)")
                        .font(.callout.monospacedDigit().weight(.medium))
                }
                .controlSize(.small)
                .fixedSize()

                Spacer()

                VStack(alignment: .trailing, spacing: 1) {
                    if let total = model.subtotalVND {
                        Text(OAWorkspaceModel.formatVND(total))
                            .font(.callout.monospacedDigit().weight(.bold))
                            .foregroundStyle(.primary)
                        if let preTax = model.subtotalPreTaxVND {
                            Text("Trước VAT: \(OAWorkspaceModel.formatVND(preTax))")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Text("Liên hệ báo giá")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(oaAccent)
                    }
                }
            }

            let bank = model.config.businessInfo.bankAccount.trimmingCharacters(in: .whitespacesAndNewlines)
            if !bank.isEmpty,
               let total = model.subtotalVND,
               model.config.bankTransferThresholdVND > 0,
               total >= model.config.bankTransferThresholdVND {
                Text("Gợi ý CK: \(bank)")
                    .font(.caption2)
                    .foregroundStyle(oaSuccess)
                    .lineLimit(1)
            }

            HStack(spacing: 6) {
                Button {
                    model.copyText(model.buildShortQuoteText(), label: "báo giá \(model.activeDisplaySKU)")
                } label: {
                    Label("Chép báo giá", systemImage: "doc.on.doc")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button {
                    model.copyText(model.buildSpecsText(), label: "thông số")
                } label: {
                    Text("Thông số")
                }
                .controlSize(.small)

                Button {
                    model.selectedTab = .media
                } label: {
                    Label("Ảnh", systemImage: "photo")
                }
                .controlSize(.small)
            }
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor))
    }
}

private struct PlaybooksTabView: View {
    @ObservedObject var model: OAWorkspaceModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("Tìm kịch bản /chao, #baogia...", text: $model.playbookSearch)
                    .textFieldStyle(.plain)
                    .font(.callout)
                if !model.playbookSearch.isEmpty {
                    Button {
                        model.playbookSearch = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
            )
            .padding(10)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    sectionHeader("Kịch bản trả lời nhanh", badge: "\(model.filteredScenarios.count)")
                    ForEach(model.filteredScenarios) { scenario in
                        let resolved = model.resolvePlaceholders(scenario.text)
                        ScriptCopyCard(
                            code: scenario.shortcut,
                            title: scenario.title,
                            bodyText: resolved
                        ) {
                            model.copyText(resolved, label: scenario.shortcut)
                        }
                    }

                    sectionHeader("Mẫu truy vấn nhanh OA", badge: "\(model.filteredQueries.count)")
                        .padding(.top, 4)
                    ForEach(model.filteredQueries) { query in
                        let resolved = model.resolvePlaceholders(query.text)
                        ScriptCopyCard(
                            code: query.syntax,
                            title: query.summary,
                            bodyText: resolved
                        ) {
                            model.copyText(resolved, label: query.syntax)
                        }
                    }
                }
                .padding(10)
            }
        }
    }

    private func sectionHeader(_ title: String, badge: String) -> some View {
        HStack {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Text(badge)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}

private struct ScriptCopyCard: View {
    let code: String
    let title: String
    let bodyText: String
    let onCopy: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(code)
                    .font(.caption2.monospaced().weight(.semibold))
                    .foregroundStyle(oaAccent)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(oaAccent.opacity(0.12), in: RoundedRectangle(cornerRadius: 4))

                Text(title)
                    .font(.callout.weight(.medium))
                    .lineLimit(1)

                Spacer()

                Button("Chép", action: onCopy)
                    .controlSize(.small)
            }

            Text(bodyText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
        )
    }
}

private struct MediaTabView: View {
    @ObservedObject var model: OAWorkspaceModel

    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
    ]

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                if !model.products.isEmpty {
                    HStack(spacing: 8) {
                        Picker("Sản phẩm", selection: Binding(
                            get: { model.selectedProductSKU ?? model.products.first?.sku ?? "" },
                            set: { sku in
                                if let found = model.products.first(where: { $0.sku == sku }) {
                                    model.selectProduct(found)
                                }
                            }
                        )) {
                            ForEach(model.products) { product in
                                Text(product.name).tag(product.sku)
                            }
                        }
                        .labelsHidden()
                        .controlSize(.small)

                        Button {
                            if let dir = model.currentMediaFolderURL() {
                                NSWorkspace.shared.activateFileViewerSelecting([dir])
                            }
                        } label: {
                            Image(systemName: "folder")
                        }
                        .help("Mở thư mục ảnh trong Finder")
                        .controlSize(.small)
                        .disabled(model.mediaSlides.isEmpty)
                    }
                }

                Text("Chọn \"Chép ảnh\" rồi bấm ⌘V vào khung chat OA, hoặc dùng đính kèm tệp.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(10)

            Divider()

            if model.mediaSlides.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "photo.stack")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    Text(model.config.mediaDirectoryPath.isEmpty
                        ? "Chưa cấu hình thư mục ảnh sản phẩm."
                        : "Không tìm thấy ảnh cho sản phẩm đang chọn.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Chọn thư mục ảnh…") {
                        model.showingSettings = true
                    }
                    .controlSize(.small)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(16)
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(model.mediaSlides) { slide in
                            MediaSlideCard(slide: slide) {
                                model.copyImage(slide.url, label: slide.title)
                            } onReveal: {
                                NSWorkspace.shared.activateFileViewerSelecting([slide.url])
                            }
                        }
                    }
                    .padding(10)
                }
            }
        }
    }
}

private struct MediaSlideCard: View {
    let slide: ProductMediaSlide
    let onCopyImage: () -> Void
    let onReveal: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                Color(nsColor: .textBackgroundColor)
                if let nsImage = NSImage(contentsOf: slide.url) {
                    Image(nsImage: nsImage)
                        .resizable()
                        .aspectRatio(1, contentMode: .fit)
                } else {
                    Image(systemName: "photo")
                        .foregroundStyle(.secondary)
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
            )

            Text(slide.title)
                .font(.caption2.weight(.medium))
                .lineLimit(1)

            HStack(spacing: 4) {
                Button("Chép ảnh (⌘V)", action: onCopyImage)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.mini)
                    .frame(maxWidth: .infinity)

                Button(action: onReveal) {
                    Image(systemName: "arrow.up.forward.square")
                }
                .controlSize(.mini)
                .help("Hiện tệp trong Finder")
            }
        }
        .padding(8)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
        )
    }
}

private struct BusinessInfoTabView: View {
    @ObservedObject var model: OAWorkspaceModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if model.businessFactRows.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "building.2")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        Text("Chưa nhập thông tin cửa hàng hoặc doanh nghiệp.\nThêm MST, địa chỉ, tài khoản ngân hàng để chép nhanh cho khách khi cần.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Button("Cấu hình thông tin…") {
                            model.showingSettings = true
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 36)
                    .padding(.horizontal, 12)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(model.businessFactRows.enumerated()), id: \.element.id) { idx, row in
                            if idx > 0 { Divider() }
                            HStack(alignment: .top, spacing: 8) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(row.label)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                    Text(row.value)
                                        .font(.callout.weight(.medium))
                                        .textSelection(.enabled)
                                }
                                Spacer()
                                Button("Chép") {
                                    model.copyText(row.copyValue, label: row.label)
                                }
                                .controlSize(.small)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                        }
                    }
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
                    )
                }

                VStack(spacing: 6) {
                    if let invoiceTemplate = model.buildInvoiceTemplateText() {
                        Button {
                            model.copyText(invoiceTemplate, label: "thông tin thanh toán / hóa đơn")
                        } label: {
                            Label("Chép mẫu thanh toán / xuất hóa đơn", systemImage: "doc.plaintext")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                    }

                    HStack(spacing: 8) {
                        Button {
                            NSWorkspace.shared.open(URL(string: "https://oa.zalo.me/manage")!)
                        } label: {
                            Label("Mở oa.zalo.me", systemImage: "safari")
                                .frame(maxWidth: .infinity)
                        }

                        if let url = URL(string: model.config.websiteURL.trimmingCharacters(in: .whitespacesAndNewlines)),
                           let scheme = url.scheme?.lowercased(),
                           scheme == "https" || scheme == "http" {
                            Button {
                                NSWorkspace.shared.open(url)
                            } label: {
                                Label("Mở Website", systemImage: "globe")
                                    .frame(maxWidth: .infinity)
                            }
                        } else {
                            Button {
                                model.showingSettings = true
                            } label: {
                                Label("Cấu hình OA", systemImage: "slider.horizontal.3")
                                    .frame(maxWidth: .infinity)
                            }
                        }
                    }
                }
            }
            .padding(10)
        }
    }
}
