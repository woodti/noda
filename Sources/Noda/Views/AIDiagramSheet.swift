import AppKit
import NodaCore
import SwiftUI
import UniformTypeIdentifiers

struct AIDiagramSheet: View {
    @Bindable var store: BoardStore
    @Environment(\.dismiss) private var dismiss

    private enum LeftTab: String, CaseIterable {
        case skills = "Skills"
        case prompt = "系统提示词"
        case model = "模型配置"
        var title: String { L10n.t(rawValue) }
    }

    private enum BottomTab: String, CaseIterable {
        case preview = "Mermaid 预览"
        case history = "生成历史"
        var title: String { L10n.t(rawValue) }
    }

    private enum OutputMode: String, CaseIterable {
        case diagram = "架构图"
        case mindMap = "思维导图"
        case table = "表格"
        case surgicalPatch = "精准改图"
        var title: String { L10n.t(rawValue) }
    }

    @State private var leftTab: LeftTab = .skills
    @State private var bottomTab: BottomTab = .preview
    @State private var outputMode: OutputMode = .diagram
    @State private var prompt: String = ""
    @State private var generatedMermaid: String = ""
    @State private var lastPatchLogs: [String] = []
    @State private var includeCurrentBoard: Bool = false
    @State private var replaceCanvas: Bool = false
    @State private var applySkillStyle: Bool = true
    @State private var isGenerating: Bool = false
    @State private var isTestingConnection: Bool = false
    @State private var connectionTestMessage: String?
    @State private var connectionTestOK: Bool = false
    @State private var errorMessage: String?
    @State private var providerBadge: String?
    @State private var editingSkill: DiagramSkill?
    @State private var inlineDeepSeekKeyDraft: String = ""
    @State private var showDeepSeekKey: Bool = false

    private var deepSeekKeySource: DeepSeekKeySource {
        AIDiagramService.deepSeekKeySource(settings: store.aiSettings)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top bar
            HStack(spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(L10n.t("AI & Skills 架构工作室"))
                            .font(.system(size: 15, weight: .semibold))
                        Text(L10n.t("组合 Skills 与自定义 System Prompt，一键生成可编辑原生节点"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                Button {
                    store.copySemanticJSONSnapshot()
                } label: {
                    Label(L10n.t("复制画布 AI JSON"), systemImage: "curlybraces")
                        .font(.system(size: 11))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(L10n.t("复制 Token 优化后的当前画布语义图谱 JSON"))

                // Live provider pill (click to jump directly to Model Config)
                Button {
                    withAnimation(.snappy) {
                        leftTab = .model
                    }
                } label: {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(providerReady ? Color.green : Color.orange)
                            .frame(width: 7, height: 7)
                        Text(providerStatusLabel)
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.primary.opacity(0.06), in: Capsule())
                }
                .buttonStyle(.plain)
                .help(L10n.t("点击打开模型与 API Key 配置"))

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .font(.title3)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)

            Divider()

            // Two-column main studio
            HSplitView {
                // LEFT: Skills + System Prompt + Model Settings
                VStack(spacing: 0) {
                    Picker("", selection: $leftTab) {
                        ForEach(LeftTab.allCases, id: \.self) { t in
                            Text(t.title).tag(t)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .padding(12)

                    Divider()

                    switch leftTab {
                    case .skills:
                        skillsManagerPane
                    case .prompt:
                        systemPromptPane
                    case .model:
                        modelConfigPane
                    }
                }
                .frame(minWidth: 290, idealWidth: 320, maxWidth: 360)

                // RIGHT: Prompt Composer + Presets + Mermaid Preview / History
                VStack(alignment: .leading, spacing: 12) {
                    // Explicit output mode selector (Architecture / MindMap / Table / Surgical Patch)
                    HStack(spacing: 10) {
                        Picker("", selection: $outputMode) {
                            ForEach(OutputMode.allCases, id: \.self) { m in
                                Text(m.title).tag(m)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(minWidth: 300)

                        Spacer(minLength: 8)
                        Toggle(L10n.t("应用 Skill 画风"), isOn: $applySkillStyle)
                            .font(.system(size: 11))
                            .fixedSize()
                    }

                    // Inline DeepSeek API Key quick entry when env / .env is missing
                    if store.aiSettings.provider == .deepseekFlash && deepSeekKeySource == .missing {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Image(systemName: "key.fill")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(.orange)
                                Text(L10n.t("未检测到环境变量 DEEPSEEK_API，可直接手动输入 DeepSeek API Key（仅存本机）"))
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(.primary)
                            }
                            HStack(spacing: 8) {
                                Group {
                                    if showDeepSeekKey {
                                        TextField("sk-...", text: $inlineDeepSeekKeyDraft)
                                    } else {
                                        SecureField("sk-...", text: $inlineDeepSeekKeyDraft)
                                    }
                                }
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 12, design: .monospaced))
                                .onSubmit {
                                    saveInlineDeepSeekKey()
                                }

                                Button {
                                    showDeepSeekKey.toggle()
                                } label: {
                                    Image(systemName: showDeepSeekKey ? "eye.slash" : "eye")
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                                .help(showDeepSeekKey ? L10n.t("隐藏密钥") : L10n.t("显示密钥"))

                                Button(L10n.t("保存并使用")) {
                                    saveInlineDeepSeekKey()
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                                .disabled(inlineDeepSeekKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            }
                        }
                        .padding(10)
                        .background(Color.orange.opacity(0.09), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Color.orange.opacity(0.28), lineWidth: 1)
                        )
                    }

                    // Active skills chips
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L10n.t("当前生效 Skills"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)

                        if store.activeSkills.isEmpty {
                            Text(L10n.t("未选择 Skill，将仅使用基础 System Prompt 生成。"))
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        } else {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(store.activeSkills) { sk in
                                        HStack(spacing: 5) {
                                            Image(systemName: sk.icon)
                                                .font(.system(size: 10.5))
                                            Text(sk.localizedName)
                                                .font(.system(size: 11, weight: .medium))
                                            Button {
                                                store.toggleSkill(sk.id)
                                            } label: {
                                                Image(systemName: "xmark")
                                                    .font(.system(size: 9, weight: .bold))
                                            }
                                            .buttonStyle(.plain)
                                        }
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .background(Color.indigo.opacity(0.14), in: Capsule())
                                        .foregroundStyle(Color.indigo)
                                    }
                                }
                            }
                        }
                    }

                    // Starter prompt chips from active skills + global presets
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(store.activeSkills.filter { !$0.promptTemplate.isEmpty }) { sk in
                                Button {
                                    prompt = sk.localizedPromptTemplate
                                } label: {
                                    Label(L10n.f("模板：%@", sk.localizedName), systemImage: "wand.and.stars")
                                        .font(.system(size: 11))
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                            ForEach(AIDiagramService.promptPresets, id: \.title) { preset in
                                Button(preset.title) {
                                    prompt = preset.prompt
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        }
                    }

                    // Main prompt input
                    ZStack(alignment: .topLeading) {
                        TextEditor(text: $prompt)
                            .font(.system(size: 13.5))
                            .padding(8)
                            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
                            )
                        if prompt.isEmpty {
                            Text(
                                outputMode == .surgicalPatch
                                    ? L10n.t("精准改图模式：直接描述局部修改，如「在网关和引擎之间加一个 Redis 缓存节点并连线，再给每个核心节点写上架构备注」…")
                                    : L10n.t("输入你的需求，例如：「设计一个支持离线同步、本地搜索和 AI 助手的 macOS 应用架构图」…")
                            )
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                                .padding(15)
                                .allowsHitTesting(false)
                        }
                    }
                    .frame(height: 112)

                    // Options & Action Row
                    HStack(spacing: 14) {
                        Toggle(L10n.t("基于当前画布修改"), isOn: $includeCurrentBoard)
                            .font(.system(size: 12))
                        Toggle(L10n.t("替换当前页"), isOn: $replaceCanvas)
                            .font(.system(size: 12))
                        Spacer()

                        Button {
                            dismiss()
                            store.aiExplainBoardToStickyNote()
                        } label: {
                            Label(L10n.t("总结当前图"), systemImage: "note.text")
                                .font(.system(size: 12))
                        }
                        .buttonStyle(.bordered)
                        .disabled(store.document.elements.isEmpty || isGenerating)

                        Button {
                            Task {
                                if outputMode == .surgicalPatch {
                                    await runSurgicalPatch()
                                } else if outputMode == .table {
                                    await runTableGeneration()
                                } else {
                                    await runGeneration(autoInsert: true)
                                }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                if isGenerating {
                                    ProgressView().controlSize(.small)
                                } else {
                                    Image(systemName: outputMode == .surgicalPatch ? "wand.and.stars" : (outputMode == .table ? "tablecells" : (outputMode == .mindMap ? "point.3.connected.trianglepath.dotted" : "sparkles")))
                                }
                                Text(isGenerating ? L10n.t("AI 执行中…") : (outputMode == .surgicalPatch ? L10n.t("执行精准改图") : L10n.f("生成%@并上画板", outputMode.title)))
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(isGenerating || prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }

                    if let errorMessage {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                            Text(errorMessage)
                        }
                        .font(.system(size: 12))
                        .foregroundStyle(.red)
                        .padding(9)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
                    }

                    // Bottom Tabbed Area: Mermaid Preview vs Generation History
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Picker("", selection: $bottomTab) {
                                ForEach(BottomTab.allCases, id: \.self) { t in
                                    Text(t.title).tag(t)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(minWidth: 220)
                            .fixedSize()

                            Spacer()

                            if bottomTab == .preview && !generatedMermaid.isEmpty {
                                let stats = MermaidEngine.parse(generatedMermaid)
                                Text(L10n.f("%d 节点 · %d 连线", stats.nodes.count, stats.edges.count))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Button(L10n.t("直接应用到画布")) {
                                    applyMermaidToCanvas(generatedMermaid)
                                    dismiss()
                                }
                                .controlSize(.small)
                            }
                        }

                        if bottomTab == .preview {
                            TextEditor(text: $generatedMermaid)
                                .font(.system(size: 12, design: .monospaced))
                                .padding(6)
                                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
                                .overlay(
                                    Group {
                                        if generatedMermaid.isEmpty {
                                            Text(L10n.t("生成后的 Mermaid 结构会显示在这里，支持手动微调后再上画板。"))
                                                .font(.system(size: 12))
                                                .foregroundStyle(.secondary)
                                                .allowsHitTesting(false)
                                        }
                                    }
                                )
                        } else {
                            if store.aiHistory.isEmpty {
                                ContentUnavailableView(L10n.t("暂无历史记录"), systemImage: "clock", description: Text(L10n.t("生成过的架构图与提示词会自动保存在这里")))
                            } else {
                                List(store.aiHistory) { rec in
                                    HStack {
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(rec.prompt)
                                                .font(.system(size: 12, weight: .medium))
                                                .lineLimit(1)
                                            HStack(spacing: 6) {
                                                Text(rec.provider)
                                                if !rec.skillNames.isEmpty {
                                                    Text("· \(rec.skillNames.joined(separator: ", "))")
                                                }
                                                Text("·")
                                                Text(rec.timestamp, style: .relative)
                                            }
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Button(L10n.t("载入")) {
                                            prompt = rec.prompt
                                            generatedMermaid = rec.mermaidCode
                                            bottomTab = .preview
                                        }
                                        .controlSize(.small)
                                    }
                                }
                                .listStyle(.plain)
                            }
                        }
                    }
                    .frame(maxHeight: .infinity)
                }
                .padding(16)
                .frame(minWidth: 500)
            }
        }
        .frame(width: 920, height: 660)
        .sheet(item: $editingSkill) { skill in
            SkillEditorSheet(skill: skill) { updated in
                store.saveCustomSkill(updated)
            }
        }
    }

    // MARK: - Left Pane 1: Skills Manager

    private var skillsManagerPane: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(store.skills) { skill in
                        let enabled = store.activeSkillIDs.contains(skill.id)
                        HStack(alignment: .top, spacing: 8) {
                            Button {
                                store.toggleSkill(skill.id)
                            } label: {
                                Image(systemName: enabled ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 15))
                                    .foregroundStyle(enabled ? Color.indigo : Color.secondary)
                                    .padding(.top, 2)
                            }
                            .buttonStyle(.plain)

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 5) {
                                    Image(systemName: skill.icon)
                                        .font(.system(size: 11))
                                        .foregroundStyle(enabled ? Color.indigo : Color.secondary)
                                    Text(skill.localizedName)
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .lineLimit(1)
                                    Spacer()
                                    Text(skill.category.chineseName)
                                        .font(.system(size: 9.5))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1.5)
                                        .background(Color.primary.opacity(0.07), in: Capsule())
                                }
                                Text(skill.localizedSummary)
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                        }
                        .padding(9)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(enabled ? Color.indigo.opacity(0.10) : Color.primary.opacity(0.035))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(enabled ? Color.indigo.opacity(0.35) : Color.clear, lineWidth: 1)
                        )
                        .onTapGesture { store.toggleSkill(skill.id) }
                        .contextMenu {
                            Button(L10n.t("编辑 / 复制为自定义 Skill")) {
                                var copy = skill
                                if copy.isBuiltIn {
                                    copy.id = "custom-\(UUID().uuidString.prefix(8))"
                                    copy.name = L10n.f("%@ (自定义)", skill.localizedName)
                                    copy.isBuiltIn = false
                                    copy.sourcePath = nil
                                }
                                editingSkill = copy
                            }
                            if !skill.isBuiltIn {
                                Button(L10n.t("删除自定义 Skill"), role: .destructive) {
                                    store.deleteCustomSkill(skill)
                                }
                            }
                        }
                    }
                }
                .padding(10)
            }

            Divider()

            HStack(spacing: 8) {
                Button {
                    editingSkill = DiagramSkill(
                        id: "custom-\(UUID().uuidString.prefix(8))",
                        name: L10n.t("新建架构 Skill"),
                        icon: "wand.and.stars",
                        category: .custom,
                        summary: L10n.t("描述该 Skill 擅长的图表类型"),
                        instructions: "Use `flowchart LR` with clear subgraphs and concise labels matching the user's language.",
                        promptTemplate: "",
                        preferredStyle: .architectural,
                        isBuiltIn: false
                    )
                } label: {
                    Label(L10n.t("新建 Skill"), systemImage: "plus")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    importSkillPanel()
                } label: {
                    Label(L10n.t("导入 .md"), systemImage: "square.and.arrow.down")
                        .font(.system(size: 11.5))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer()

                Button {
                    try? store.skillLibrary.ensureDirectory()
                    NSWorkspace.shared.open(store.skillLibrary.skillsDirectory)
                } label: {
                    Image(systemName: "folder")
                }
                .buttonStyle(.plain)
                .help(L10n.t("在 Finder 打开 ~/Documents/Noda/Skills"))
            }
            .padding(10)
        }
    }

    // MARK: - Left Pane 2: Custom System Prompt

    private var systemPromptPane: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L10n.t("全局 System Prompt"))
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Button(L10n.t("恢复默认")) {
                    store.aiSettings.customSystemPrompt = AISettings.defaultSystemPrompt
                    store.persistAISettings()
                }
                .controlSize(.small)
            }

            Text(L10n.t("你自定义的 System Prompt 会与左侧启用的 Skills 合并，一起发送给模型。"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

            TextEditor(text: $store.aiSettings.customSystemPrompt)
                .font(.system(size: 11.5, design: .monospaced))
                .padding(6)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 9))
                .onChange(of: store.aiSettings.customSystemPrompt) { _, _ in
                    store.persistAISettings()
                }

            HStack {
                Text(L10n.t("创造力 Temperature"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Slider(value: $store.aiSettings.temperature, in: 0.0...1.0, step: 0.05)
                    .onChange(of: store.aiSettings.temperature) { _, _ in
                        store.persistAISettings()
                    }
                Text(String(format: "%.2f", store.aiSettings.temperature))
                    .font(.caption.monospacedDigit())
                    .frame(width: 34, alignment: .trailing)
            }
        }
        .padding(12)
    }

    // MARK: - Left Pane 3: Model Engine Settings

    private var modelConfigPane: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.t("选择 AI 模型引擎"))
                    .font(.system(size: 12, weight: .semibold))

                Picker("", selection: $store.aiSettings.provider) {
                    ForEach(AIProviderKind.allCases) { p in
                        Text(p.displayName).tag(p)
                    }
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()
                .onChange(of: store.aiSettings.provider) { _, _ in
                    store.persistAISettings()
                }

                Divider()

                if store.aiSettings.provider == .deepseekFlash {
                    Label(
                        deepSeekStatusText,
                        systemImage: deepSeekKeySource == .missing ? "exclamationmark.triangle.fill" : "checkmark.seal.fill"
                    )
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(deepSeekKeySource == .missing ? Color.orange : Color.green)

                    labeledField("Model", text: $store.aiSettings.deepseekModel, placeholder: "deepseek-flash")
                    labeledField("Endpoint", text: $store.aiSettings.deepseekBaseURL, placeholder: "https://api.deepseek.com/chat/completions")
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text(L10n.t("DeepSeek API Key")).font(.caption).foregroundStyle(.secondary)
                            Spacer()
                            if !store.aiSettings.deepseekAPIKey.isEmpty {
                                Button(L10n.t("清除")) {
                                    store.aiSettings.deepseekAPIKey = ""
                                    store.persistAISettings()
                                }
                                .font(.caption)
                                .buttonStyle(.plain)
                                .foregroundStyle(.secondary)
                            }
                        }
                        HStack(spacing: 6) {
                            Group {
                                if showDeepSeekKey {
                                    TextField(L10n.t("输入 sk-...（留空自动读取环境变量 / .env）"), text: $store.aiSettings.deepseekAPIKey)
                                } else {
                                    SecureField(L10n.t("输入 sk-...（留空自动读取环境变量 / .env）"), text: $store.aiSettings.deepseekAPIKey)
                                }
                            }
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12, design: .monospaced))

                            Button {
                                showDeepSeekKey.toggle()
                            } label: {
                                Image(systemName: showDeepSeekKey ? "eye.slash" : "eye")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help(showDeepSeekKey ? L10n.t("隐藏密钥") : L10n.t("显示密钥"))
                        }
                        Text(L10n.t("优先使用手动输入的 Key，仅保存在本机；留空则自动读取 ~/.env 中的 DEEPSEEK_API。"))
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                } else if store.aiSettings.provider == .appleIntelligence {
                    Label(
                        AIDiagramService.isAppleIntelligenceAvailable ? L10n.t("Apple Intelligence 端侧模型已就绪（完全离线）") : L10n.t("当前系统未启用 Apple Intelligence，建议使用 DeepSeek Flash"),
                        systemImage: "apple.intelligence"
                    )
                    .font(.system(size: 11.5))
                    .foregroundStyle(AIDiagramService.isAppleIntelligenceAvailable ? Color.indigo : Color.orange)
                } else {
                    labeledField("Endpoint", text: $store.aiSettings.customBaseURL, placeholder: "https://api.openai.com/v1/chat/completions")
                    labeledField("Model", text: $store.aiSettings.customModel, placeholder: "gpt-4o-mini")
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.t("API Key（本地 Ollama 可留空）")).font(.caption).foregroundStyle(.secondary)
                        SecureField("sk-...", text: $store.aiSettings.customAPIKey)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12))
                    }
                }

                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    Button {
                        isTestingConnection = true
                        connectionTestMessage = nil
                        let snapshot = store.aiSettings
                        Task { @MainActor in
                            let res = await AIDiagramService.testConnection(settings: snapshot)
                            isTestingConnection = false
                            switch res {
                            case .success(let msg):
                                connectionTestOK = true
                                connectionTestMessage = msg
                            case .failure(let err):
                                connectionTestOK = false
                                connectionTestMessage = err.localizedDescription
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            if isTestingConnection {
                                ProgressView().controlSize(.small)
                            } else {
                                Image(systemName: "bolt.horizontal.circle")
                            }
                            Text(isTestingConnection ? L10n.t("测试中…") : L10n.t("测试模型连接"))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(isTestingConnection)

                    if let connectionTestMessage {
                        Label(
                            connectionTestMessage,
                            systemImage: connectionTestOK ? "checkmark.circle.fill" : "xmark.octagon.fill"
                        )
                        .font(.system(size: 11))
                        .foregroundStyle(connectionTestOK ? Color.green : Color.red)
                    }
                }
            }
            .padding(12)
            .onChange(of: store.aiSettings) { _, _ in
                store.persistAISettings()
            }
        }
    }

    private func labeledField(_ label: String, text: Binding<String>, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            TextField(placeholder, text: text)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 12, design: .monospaced))
        }
    }

    private var deepSeekStatusText: String {
        switch deepSeekKeySource {
        case .manual:
            return L10n.t("已使用手动输入的 DeepSeek API Key（仅存本机）")
        case .environment:
            return L10n.t("已自动读取环境变量 / ~/.env 中的 DEEPSEEK_API")
        case .missing:
            return L10n.t("未检测到环境变量 DEEPSEEK_API，可直接手动输入")
        }
    }

    private func saveInlineDeepSeekKey() {
        let trimmed = inlineDeepSeekKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.aiSettings.deepseekAPIKey = trimmed
        store.persistAISettings()
        inlineDeepSeekKeyDraft = ""
        errorMessage = nil
    }

    private var providerReady: Bool {
        switch store.aiSettings.provider {
        case .deepseekFlash:
            return deepSeekKeySource != .missing
        case .appleIntelligence:
            return AIDiagramService.isAppleIntelligenceAvailable
        case .customOpenAI:
            return !store.aiSettings.customAPIKey.isEmpty || AIDiagramService.isLocalEndpoint(store.aiSettings.customBaseURL)
        }
    }

    private var providerStatusLabel: String {
        switch store.aiSettings.provider {
        case .deepseekFlash: return "DeepSeek (\(store.aiSettings.deepseekModel))"
        case .appleIntelligence: return "Apple Intelligence"
        case .customOpenAI: return store.aiSettings.customModel
        }
    }

    private func importSkillPanel() {
        let panel = NSOpenPanel()
        panel.title = L10n.t("导入 SKILL.md 文件")
        panel.allowedContentTypes = [.plainText, UTType(filenameExtension: "md") ?? .plainText]
        panel.allowsMultipleSelection = true
        if panel.runModal() == .OK {
            for url in panel.urls {
                store.importSkillFile(from: url)
            }
        }
    }

    private func runSurgicalPatch() async {
        isGenerating = true
        errorMessage = nil
        lastPatchLogs = []
        defer { isGenerating = false }
        do {
            let (batch, refMap, provider) = try await AIDiagramService.generateSurgicalPatch(
                instruction: prompt,
                document: store.document,
                activeSkills: store.activeSkills,
                settings: store.aiSettings
            )
            let report = store.applyAIPatch(batch: batch, refMap: refMap)
            lastPatchLogs = report.logs
            providerBadge = provider
            let jsonSummary = (try? String(data: JSONEncoder().encode(batch), encoding: .utf8)) ?? ""
            store.recordAIHistory(prompt: "[Patch] \(prompt)", provider: provider, mermaid: jsonSummary)
            if report.appliedCount > 0 {
                dismiss()
            } else {
                errorMessage = report.warnings.first ?? L10n.t("未产生可应用的画布变更，请更具体地描述操作。")
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func runTableGeneration() async {
        isGenerating = true
        errorMessage = nil
        defer { isGenerating = false }
        do {
            let table = try await AIDiagramService.generateTable(prompt: prompt, settings: store.aiSettings)
            let target: Point2D
            if let bounds = store.document.contentBounds {
                target = Point2D(x: bounds.midX, y: bounds.maxY + 150)
            } else {
                target = store.viewportCenterWorld
            }
            _ = store.insertTable(at: target, data: table)
            store.statusMessage = L10n.f("AI 已生成 %d×%d 可编辑表格", table.rowCount, table.colCount)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func runGeneration(autoInsert: Bool) async {
        isGenerating = true
        errorMessage = nil
        defer { isGenerating = false }

        let existing = includeCurrentBoard ? MermaidEngine.export(document: store.document) : nil
        var skillsToUse = store.activeSkills
        if outputMode == .mindMap, !skillsToUse.contains(where: { $0.id == "builtin-mindmap" }),
           let mmSkill = store.skills.first(where: { $0.id == "builtin-mindmap" }) {
            skillsToUse.append(mmSkill)
        }
        do {
            let result = try await AIDiagramService.generateMermaid(
                prompt: prompt,
                existingMermaid: existing,
                activeSkills: skillsToUse,
                settings: store.aiSettings
            )
            generatedMermaid = result.mermaidCode
            providerBadge = result.providerUsed
            store.recordAIHistory(prompt: prompt, provider: result.providerUsed, mermaid: result.mermaidCode)
            if autoInsert {
                applyMermaidToCanvas(result.mermaidCode)
                dismiss()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func applyMermaidToCanvas(_ code: String) {
        if applySkillStyle, let preferred = store.activeSkills.compactMap(\.preferredStyle).first {
            store.setRenderStyle(preferred)
        }

        let origin: Point2D
        if replaceCanvas || store.document.elements.isEmpty {
            origin = Point2D(x: 80, y: 80)
        } else if let bounds = store.document.contentBounds {
            origin = Point2D(x: bounds.maxX + 120, y: bounds.minY)
        } else {
            origin = Point2D(x: 80, y: 80)
        }

        let elements = MermaidEngine.generateElements(
            from: code,
            origin: origin,
            baseZIndex: store.nextZIndex(),
            renderStyle: store.document.renderStyle
        )
        guard !elements.isEmpty else {
            errorMessage = L10n.t("未能从生成结果解析出有效节点，请尝试微调提示词。")
            return
        }
        store.addElements(elements, replaceExisting: replaceCanvas)
        store.statusMessage = L10n.f("AI 已生成 %d 个原生节点与连线", elements.count)
    }
}

struct SkillEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State var skill: DiagramSkill
    var onSave: (DiagramSkill) -> Void

    private let iconOptions = [
        "wand.and.stars", "sparkles", "server.rack", "brain.head.profile",
        "cylinder.split.1x2", "network", "cpu", "apple.logo", "stethoscope", "flowchart"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.t("编辑自定义 Diagram Skill (保存为 .md)"))
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                Button(L10n.t("取消")) { dismiss() }
                Button(L10n.t("保存 Skill")) {
                    onSave(skill)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(skill.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            HStack(spacing: 10) {
                TextField(L10n.t("Skill 名称"), text: $skill.name)
                    .textFieldStyle(.roundedBorder)
                Picker(L10n.t("分类"), selection: $skill.category) {
                    ForEach(SkillCategory.allCases) { cat in
                        Text(cat.chineseName).tag(cat)
                    }
                }
                .frame(minWidth: 150)
                Picker(L10n.t("推荐画风"), selection: Binding(
                    get: { skill.preferredStyle ?? .architectural },
                    set: { skill.preferredStyle = $0 }
                )) {
                    Text(L10n.t("精准架构")).tag(RenderStyle.architectural)
                    Text(L10n.t("手绘风格")).tag(RenderStyle.sketchy)
                }
                .frame(minWidth: 145)
            }

            HStack(spacing: 6) {
                Text(L10n.t("图标：")).font(.caption).foregroundStyle(.secondary)
                ForEach(iconOptions, id: \.self) { ic in
                    Button {
                        skill.icon = ic
                    } label: {
                        Image(systemName: ic)
                            .frame(width: 26, height: 24)
                            .background(skill.icon == ic ? Color.accentColor.opacity(0.2) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                }
            }

            TextField(L10n.t("一句话简介"), text: $skill.summary)
                .textFieldStyle(.roundedBorder)

            Text(L10n.t("Skill 指令规则（注入 System Prompt）"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            TextEditor(text: $skill.instructions)
                .font(.system(size: 12, design: .monospaced))
                .frame(height: 150)
                .padding(4)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))

            Text(L10n.t("默认提示词模板（可选，点击快捷填充）"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            TextEditor(text: $skill.promptTemplate)
                .font(.system(size: 12))
                .frame(height: 70)
                .padding(4)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
        }
        .padding(18)
        .frame(width: 620, height: 490)
    }
}
