import AppKit
import SwiftUI

struct OASettingsSheet: View {
    @ObservedObject var model: OAWorkspaceModel
    @Environment(\.dismiss) private var dismiss

    @State private var draft: OAWorkspaceConfig
    @State private var thresholdText: String
    @State private var errorMessage: String?

    init(model: OAWorkspaceModel) {
        self.model = model
        let current = model.config
        _draft = State(initialValue: current)
        _thresholdText = State(initialValue: String(current.bankTransferThresholdVND))
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("Zalo Official Account") {
                    TextField("Tên hiển thị OA", text: $draft.oaName, prompt: Text("Ví dụ: Cửa hàng ABC"))
                    TextField("Zalo OA ID (tùy chọn)", text: $draft.oaId, prompt: Text("Chỉ dùng để tạo link zalo.me/<id>"))
                    TextField("Website (tùy chọn)", text: $draft.websiteURL, prompt: Text("https://example.com"))
                }

                Section("Thông tin cửa hàng / Doanh nghiệp (tùy chọn)") {
                    TextField("Tên đơn vị / Shop", text: $draft.businessInfo.companyName)
                    TextField("Mã số thuế", text: $draft.businessInfo.taxCode)
                    TextField("Địa chỉ", text: $draft.businessInfo.address)
                    TextField("Tài khoản ngân hàng", text: $draft.businessInfo.bankAccount, prompt: Text("Ngân hàng — STK — Chủ TK"))
                    TextField("Hotline / Zalo", text: $draft.businessInfo.hotline)
                    TextField("Email", text: $draft.businessInfo.email)
                    TextField("Ghi chú hóa đơn / thanh toán", text: $draft.businessInfo.invoiceNote)
                }

                Section("Báo giá & Thuế") {
                    Toggle("Hiển thị tách giá trước VAT", isOn: $draft.showTaxBreakdown)
                    Stepper(value: $draft.defaultTaxRate, in: 0...20) {
                        Text("Thuế suất VAT mặc định: \(draft.defaultTaxRate)%")
                    }
                    HStack {
                        Text("Ngưỡng nhắc chuyển khoản (VNĐ)")
                        Spacer()
                        TextField("5000000", text: $thresholdText)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 140)
                    }
                }

                Section("Nguồn dữ liệu cục bộ (tùy chọn)") {
                    pathPickerRow(
                        title: "Danh mục sản phẩm (File JSON hoặc Thư mục)",
                        path: $draft.productsPath,
                        canChooseFiles: true,
                        canChooseDirectories: true,
                        allowedExtensions: ["json"]
                    )
                    pathPickerRow(
                        title: "Thư mục ảnh sản phẩm",
                        path: $draft.mediaDirectoryPath,
                        canChooseFiles: false,
                        canChooseDirectories: true,
                        allowedExtensions: nil
                    )
                    pathPickerRow(
                        title: "File kịch bản CSKH (.json)",
                        path: $draft.playbookFilePath,
                        canChooseFiles: true,
                        canChooseDirectories: false,
                        allowedExtensions: ["json"]
                    )

                    HStack(spacing: 10) {
                        Button("Tạo bộ file mẫu…") {
                            exportSampleKit()
                        }
                        Button("Mở thư mục cấu hình") {
                            try? FileManager.default.createDirectory(at: OAWorkspaceConfigStore.profilesFolderURL, withIntermediateDirectories: true)
                            NSWorkspace.shared.open(OAWorkspaceConfigStore.profilesFolderURL)
                        }
                    }
                    Text("Nếu không liên kết nguồn riêng, ứng dụng vẫn chạy đầy đủ cửa sổ chat Zalo OA và bộ kịch bản mẫu.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Spacer()
                Button("Hủy") {
                    model.showingSettings = false
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("Lưu & Đồng bộ") {
                    save()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding(14)
        }
        .frame(width: 560, height: 620)
    }

    private func pathPickerRow(
        title: String,
        path: Binding<String>,
        canChooseFiles: Bool,
        canChooseDirectories: Bool,
        allowedExtensions: [String]?
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.callout)
            HStack(spacing: 8) {
                Text(path.wrappedValue.isEmpty ? "Chưa chọn" : path.wrappedValue)
                    .font(.caption)
                    .foregroundStyle(path.wrappedValue.isEmpty ? .tertiary : .secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button("Chọn…") {
                    let panel = NSOpenPanel()
                    panel.canChooseFiles = canChooseFiles
                    panel.canChooseDirectories = canChooseDirectories
                    panel.allowsMultipleSelection = false
                    panel.title = title
                    if let allowedExtensions, canChooseFiles && !canChooseDirectories {
                        panel.allowedContentTypes = allowedExtensions.compactMap { .init(filenameExtension: $0) }
                    }
                    if panel.runModal() == .OK, let url = panel.url {
                        path.wrappedValue = url.path
                    }
                }
                .controlSize(.small)

                if !path.wrappedValue.isEmpty {
                    Button("Xóa") {
                        path.wrappedValue = ""
                    }
                    .controlSize(.small)
                }
            }
        }
    }

    private func exportSampleKit() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "Xuất file mẫu"
        panel.title = "Chọn thư mục lưu products.example.json và playbooks.example.json"
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        do {
            try OAWorkspaceConfigStore.exportSampleKit(to: folder)
            if draft.productsPath.isEmpty {
                draft.productsPath = folder.appendingPathComponent("products.example.json").path
            }
            if draft.playbookFilePath.isEmpty {
                draft.playbookFilePath = folder.appendingPathComponent("playbooks.example.json").path
            }
            errorMessage = nil
            NSWorkspace.shared.activateFileViewerSelecting([folder.appendingPathComponent("products.example.json")])
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func save() {
        let digits = thresholdText.filter(\.isNumber)
        draft.bankTransferThresholdVND = Int(digits) ?? 0
        do {
            try model.saveConfig(draft)
            model.showingSettings = false
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
