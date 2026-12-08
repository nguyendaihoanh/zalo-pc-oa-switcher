import AppKit
import SwiftUI

struct OAWorkspaceView: View {
    @ObservedObject var model: OAWorkspaceModel
    let showAccountsWindow: () -> Void
    var previewWebPlaceholder: Bool = false

    @State private var showingSidecar = true

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            if model.isLoadingWeb {
                ProgressView(value: max(0.05, model.loadingProgress))
                    .progressViewStyle(.linear)
                    .tint(Color.accentColor)
                    .frame(height: 2)
            } else {
                Divider()
            }

            HSplitView {
                leftWebPane
                    .frame(minWidth: 520, maxWidth: .infinity, maxHeight: .infinity)

                if showingSidecar {
                    CSKHSidecarView(model: model)
                        .frame(minWidth: 360, idealWidth: 400, maxWidth: 460, maxHeight: .infinity)
                }
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .frame(minWidth: 960, minHeight: 640)
        .sheet(isPresented: $model.showingSettings) {
            OASettingsSheet(model: model)
        }
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 4) {
                Button {
                    model.webViewBackRequested?()
                } label: {
                    Image(systemName: "chevron.left")
                }
                .disabled(!model.canGoBack)
                .help("Quay lại")

                Button {
                    model.webViewForwardRequested?()
                } label: {
                    Image(systemName: "chevron.right")
                }
                .disabled(!model.canGoForward)
                .help("Đi tiếp")

                Button {
                    model.webViewReloadRequested?()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .help("Tải lại trang Zalo OA")
            }

            Picker("Trang OA", selection: Binding(
                get: { model.startPage },
                set: { model.openPage($0) }
            )) {
                ForEach(OAStartPage.allCases) { page in
                    Text(page.title).tag(page)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: 280)

            Spacer(minLength: 8)

            Button {
                model.reloadAll()
                model.showToast("Đã đồng bộ \(model.products.count) sản phẩm & kịch bản")
            } label: {
                Label("Đồng bộ", systemImage: "arrow.triangle.2.circlepath")
            }
            .help("Đọc lại cấu hình, danh mục sản phẩm và kịch bản CSKH")

            Button {
                model.showingSettings = true
            } label: {
                Label("Cấu hình", systemImage: "slider.horizontal.3")
            }
            .help("Thiết lập Zalo OA, thông tin doanh nghiệp và đường dẫn dữ liệu")

            Button {
                if let url = URL(string: model.currentURLString) {
                    NSWorkspace.shared.open(url)
                }
            } label: {
                Label("Safari", systemImage: "safari")
            }
            .help("Mở URL hiện tại trong trình duyệt mặc định")

            Button {
                showingSidecar.toggle()
            } label: {
                Label(showingSidecar ? "Ẩn Sidecar" : "Hiện Sidecar", systemImage: "sidebar.right")
            }

            Button(action: showAccountsWindow) {
                Label("Tài khoản Zalo", systemImage: "person.2")
            }
        }
        .controlSize(.regular)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.65))
    }

    @ViewBuilder
    private var leftWebPane: some View {
        if previewWebPlaceholder {
            PreviewOAWebPlaceholder(model: model)
        } else {
            ZStack {
                OAWebView(model: model)

                if let error = model.webErrorMessage {
                    VStack(spacing: 10) {
                        Image(systemName: "wifi.exclamationmark")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        Text("Không tải được trang Zalo OA")
                            .font(.headline)
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 360)
                        Button("Thử tải lại") {
                            model.openPage(model.startPage)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(24)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }
}

private struct PreviewOAWebPlaceholder: View {
    @ObservedObject var model: OAWorkspaceModel

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "lock.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(model.config.oaId.isEmpty
                    ? "https://oa.zalo.me/chat"
                    : "https://oa.zalo.me/chat · OA ID: \(model.config.oaId)")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                Spacer()
                Text("Phiên WKWebView độc lập")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Color(nsColor: .textBackgroundColor))

            Divider()

            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Hội thoại Zalo OA")
                        .font(.headline)
                    ForEach(["Khách hàng A", "Công ty ABC — Phòng Mua hàng", "Chị Lan"], id: \.self) { thread in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(thread)
                                .font(.callout.weight(.medium))
                            Text("Cần tư vấn cấu hình và báo giá...")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                    }
                    Spacer()
                }
                .padding(12)
                .frame(width: 220)
                .background(Color(nsColor: .windowBackgroundColor))

                Divider()

                VStack(spacing: 14) {
                    Spacer()
                    Image(systemName: "bubble.left.and.bubble.right")
                        .font(.system(size: 32, weight: .light))
                        .foregroundStyle(.secondary)
                    Text(model.shopDisplayName)
                        .font(.title3.weight(.semibold))
                    Text("Trang chat chính thức oa.zalo.me/chat.\nChọn sản phẩm, kịch bản hoặc ảnh bên Sidecar phải, bấm Chép và ⌘V trực tiếp tại đây.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 360)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(nsColor: .textBackgroundColor))
            }
        }
    }
}
