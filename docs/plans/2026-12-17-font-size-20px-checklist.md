# 最小字号 20px 改造清单（文件级）

> 证据明细见同目录 `2026-12-17-font-size-inventory.tsv`（逐行：area/file/line/kind/property/value/note/suggest）。本清单由该 TSV 生成，行号均对应 2026-12-17 主检出源码。

## 总览

- 逐行命中：1359 行；涉及文件：249 个；其中判定需抬到 ≥20px 的行：1265 行（243 个文件）。
- 标记 `复核` 的相对/动态/隐藏值（em、0、inherit、PDF 缩放、canvas 艺术字等）共 46 行，需在实现时逐个判定：可见文字必须 ≥20px，仅隐藏辅助文字（如 `font-size:0`）可豁免。

| 区域 | 文件数 | 命中行 | 需改行(<20px) | 说明 |
| --- | ---: | ---: | ---: | --- |
| dsh-client | 183 | 777 | 743（178 文件） | DSH web 核心客户端包（packages/client，源文件） |
| dsh-desktop | 4 | 20 | 15（4 文件） | 桌面 Electron/壳 renderer CSS |
| dsh-experimental | 54 | 354 | 314（53 文件） | 实验/插件式客户端包（packages/experimental，源文件） |
| ops-page | 2 | 17 | 17（2 文件） | ~/.dsh/bin 自建页面（dsh-view.py、auto-router.mjs） |
| plugin:dsh-auto-evolution | 1 | 52 | 50（1 文件） | 自动进化插件（仅 lib；t-obs-ui 已改版，基于 bafbc90+ 再改） |
| plugin:dsh-evolution-status | 1 | 19 | 18（1 文件） | 进化状态插件（仅 lib） |
| plugin:dsh-key-pool | 1 | 38 | 37（1 文件） | API 池插件（仅 lib） |
| plugin:dsh-sidebar-taskbar | 1 | 4 | 4（1 文件） | 侧栏任务条插件（src；需重建 lib/client.js） |
| plugin:dsh-task-manager | 1 | 50 | 50（1 文件） | 任务台插件（src 源文件；需重建 lib/client.js） |
| skill-template | 1 | 28 | 17（1 文件） | darwin-skill 结果卡片模板（技能生成页面，P2 可选） |

## 逐个文件清单

> 需改行号只列 `<20px` 与需复核的行；未列出的行（≥20px）保持。`Lx` 表示需改，`Lx*` 表示 em/相对值需复核。

### dsh-client

| 文件 | 需改/复核行 | 最低值/备注 |
| --- | ---: | --- |
| `deepseek-harness/packages/client/ui-plugin-manager/src/client/PluginManagerPage.module.css` | L200,L249,L259,L305,L323,L360,L371,L402,L504,L541,L565,L679,L766,L819,L827,L837,L848,L880,L911,L925,L972,L979,L1013,L1117,L1123,L1145,L1158,L1218,L1273,L1280,L1299,L1308,L1317,L1343,L1391,L1407,L1430,L1437,L1444,L1465,L1482,L1529,L1581,L1589,L1625,L1631,L1653,L1661,L1673,L1733,L1746,L1789,L1801,L1948,L2056,L2062,L2073,L2122,L2136,L2147,L2164,L2185,L2242,L2253,L2272,L2294,L2367 (67) | 10px; 11.5px; 11px; 12.5px …（共11种） |
| `deepseek-harness/packages/client/ui-theme/src/styles/gradient-shadow-text.css` | L58,L72,L76,L79,L83,L86,L90,L97,L100,L104,L107,L111,L114,L118,L125,L128,L132,L135,L139,L142,L146,L149,L153,L156,L160,L167,L174,L182,L199,L203,L206,L210,L213,L217,L220,L224,L227,L231,L234,L238,L241,L245,L248,L252,L255,L259,L262,L266,L269,L273 (50) | 11px; 11px/14px var(--dsw-font-family); 12px; 12px/18px var(--dsw-font-family) …（共33种） |
| `deepseek-harness/packages/client/ui-settings-models/src/client/ModelsSection.module.css` | L16,L24,L31,L38,L88,L103,L132,L142,L170,L216,L233,L298,L305,L320,L336,L363,L378,L557,L582,L615,L658,L773,L783,L998,L1037,L1053,L1073,L1127,L1183,L1198,L1296,L1305,L1318 (33) | 11px; 12px; 13px; 14px …（共5种） |
| `deepseek-harness/packages/client/ui-trajectory/src/client/TrajectoryTable.module.css` | L265,L421,L491,L648,L760,L803,L810,L818,L930,L937,L955,L1351,L1410,L1436,L1477,L1482,L1487,L1492,L1542-L1543,L1569,L1644,L1662,L1678,L1721,L1748,L1803,L1812,L1848,L1984,L2064,L2114 (33) | 0px; 10px; 11px; 11px/16px var(--ds-font-family-code) …（共23种） |
| `deepseek-harness/packages/client/ui-schedule/src/client/TaskManagerPage.module.css` | L10,L101,L126,L138,L142,L175,L359,L366,L426,L462,L477,L599,L688,L752,L848,L879,L947,L973,L1129,L1163,L1226,L1241,L1266,L1309,L1317,L1329,L1339,L1381,L1454,L1470,L1571,L1581 (32) | 12px; 13px; 14px; 16px |
| `deepseek-harness/packages/client/ui-plugin-market/src/client/DiscoverSection.module.css` | L50,L56,L62,L73,L92,L168,L197,L233,L258,L292,L315,L336,L344,L356,L395,L411 (16) | 12.5px; 12px; 13px; 14px |
| `deepseek-harness/packages/client/ui-agent-preset/src/client/AgentPresetSection.module.css` | L11,L18,L38,L94,L118,L224,L239,L260,L288,L340,L373,L383,L401 (13) | 11px; 12.5px; 12px; 13px …（共7种） |
| `deepseek-harness/packages/client/ui-shortcuts/src/client/Reference.module.css` | L23,L29,L46,L76,L128,L150,L174,L186,L192,L211,L215-L216,L220 (13) | 12px; 13px; 14px; 16px |
| `deepseek-harness/packages/client/ui-user-questions/src/client/QuestionComposer.module.css` | L72,L97,L103,L191,L302,L363,L373,L390,L465,L521,L597,L616 (12) | 11px; 12px; 13px; 14px …（共6种） |
| `deepseek-harness/packages/client/ui-chat/src/client/chat/MessageItem.module.css` | L24,L72,L165,L184,L213,L233,L239,L250,L264,L338,L348 (11) | 12px; 14px; var(--dsh-content-font-size, 14px); var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/ui-workspace/src/client/rows/WorkspaceBrowser.module.css` | L250,L404,L526,L544,L555,L569,L584,L596,L606,L615,L627 (11) | 12px; 13px; 14px; 16px |
| `deepseek-harness/packages/client/ui-settings-account/src/client/DesktopOnboarding.module.css` | L44,L61,L137,L226,L244,L250,L253,L258,L292,L314 (10) | 14px; 15px; 16px; 复核: inherit |
| `deepseek-harness/packages/client/ui-workspace/src/client/rows/Rows.module.css` | L73,L90,L186,L192,L214,L221,L411,L418,L425,L434 (10) | 10px; 12px; 14px |
| `deepseek-harness/packages/client/remote-connection/src/login-page.ts` | L22-L23,L28,L31,L33,L38,L43,L46,L49 (9) | 12px; 13px; 14px; 16px |
| `deepseek-harness/packages/client/ui-creation-recommendations/src/client/Card.module.css` | L1,L4,L11,L13,L16,L20-L21,L24,L26 (9) | 12px; 13px |
| `deepseek-harness/packages/client/ui-directory-picker-browse/src/client/DirectoryBrowser.module.css` | L40,L122,L197,L299,L317,L371,L418,L426,L440 (9) | 12px; 13px; 14px; 16px |
| `deepseek-harness/packages/client/ui-workflow-run/src/client/WorkflowRunPanel.module.css` | L42,L54,L67,L107,L118,L131,L244,L255,L264 (9) | 11px; var(--dsh-content-font-size, 14px); var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/ui-approval/src/client/ApprovalPanel.module.css` | L27,L43,L101,L150,L158,L176,L211,L222 (8) | 13px; 15px; 16px |
| `deepseek-harness/packages/client/ui-input-trigger/src/client/MenuView.module.css` | L62,L79,L120,L134,L154,L166,L198,L256 (8) | 10px; 11px; 12px; 13px |
| `deepseek-harness/packages/client/ui-settings-subagent/src/client/SubagentModelSelectionFields.module.css` | L12,L32,L51,L77,L94,L125,L131,L136 (8) | 11px; 12px; 13px |
| `deepseek-harness/packages/client/ui-sidebar-documentpreview/src/client/TextPreview.module.css` | L106,L126,L211,L239,L266,L289,L310,L373 (8) | 12px; var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/ui-commands/src/client/PopupSelectView.module.css` | L47,L75,L84,L105,L115,L125,L140 (7) | 11px; 12px; 8px |
| `deepseek-harness/packages/client/ui-model-selection/src/client/ModelSelect.module.css` | L28,L140,L155,L231,L237,L305,L357 (7) | 11px; 12px; 13px; 16px |
| `deepseek-harness/packages/client/ui-plugin-recommendations/src/client/Card.module.css` | L1-L2,L7-L8,L11,L13,L15 (7) | 12px; 13px; 16px |
| `deepseek-harness/packages/client/ui-settings-account/src/client/AccountSection.module.css` | L6,L55,L101,L188,L194,L207,L217 (7) | 12px; 13px; 14px; 18px |
| `deepseek-harness/packages/client/ui-sidebar/src/client/SidebarRoot.module.css` | L21,L324,L331,L356,L436,L470,L729 (7) | 12px; 14px; 17px; 18px …（共5种） |
| `deepseek-harness/packages/client/ui-agent-preset/src/client/PresetGuideDialog.module.css` | L38,L66,L78,L89,L110,L143 (6) | 14px; 16px |
| `deepseek-harness/packages/client/remote-connection/src/client/RemoteConnectionSection.module.css` | L37,L44,L52,L67,L172,L228 (6) | 13px; 14px; 16px |
| `deepseek-harness/packages/client/ui-conversation/src/client/skeleton/InputBar.module.css` | L50,L77,L90,L193,L373,L454 (6) | 12px; 13px; max(16px, var(--dsh-content-font-size, 14px)); var(--dsh-content-font-size, 14px); 复核: inherit |
| `deepseek-harness/packages/client/ui-deliverables/src/client/ChangedFiles.module.css` | L15-L16,L33,L41,L43,L54 (6) | 10px; 11px; 12px; 13px |
| `deepseek-harness/packages/client/ui-primitives/src/client/Menu.module.css` | L199,L220,L263,L278,L325,L374 (6) | 10px; 11px; 13px |
| `deepseek-harness/packages/client/ui-primitives/src/client/markdown/MarkdownText.module.css` | L183,L292,L360,L420,L459,L585 (6) | 11px; 12px; var(--dsh-content-font-size-secondary, 13px); 复核: 0.875em !important, 1em, 1em !important |
| `deepseek-harness/packages/client/ui-primitives/src/client/settings-form/fields.module.css` | L23,L75,L99,L122,L143,L150 (6) | 12px; 13px |
| `deepseek-harness/packages/client/ui-subagent/src/client/SubagentCatalog.module.css` | L23,L32,L144,L244,L258,L371 (6) | 10px; 11px; 12px; 13px …（共5种） |
| `deepseek-harness/packages/client/ui-tool/src/client/tool/components/ToolDetails.module.css` | L38,L63,L82,L159,L179,L232 (6) | 12px; 13px; 16px |
| `deepseek-harness/packages/client/ui-plan/src/client/PlanPreview.module.css` | L29-L31,L38-L39 (5) | 10px; 12px; 13px; 14px |
| `deepseek-harness/packages/client/ui-settings-web-search/src/client/WebSearchCard.module.css` | L22,L47,L118,L126,L136 (5) | 12px; 13px; 14px |
| `deepseek-harness/packages/client/ui-sidebar-files/src/client/FilesBody.module.css` | L10,L42,L209,L238,L545 (5) | 12px; 16px; var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/ui-tool/src/client/tool/components/ToolRow.module.css` | L41,L54,L67,L108,L122 (5) | calc(var(--dsh-content-font-size-secondary, 13px) - 2px); var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/ui-conversation/src/client/skeleton/HeroShell.module.css` | L72,L163,L214,L234 (4) | 12px; 13px; 14px |
| `deepseek-harness/packages/client/ui-action-cards/src/client/Card.module.css` | L3-L6 (4) | 12px; 13px; 16px |
| `deepseek-harness/packages/client/ui-chat/src/client/chat/ChatView.module.css` | L254,L266,L363,L380 (4) | 12px; calc(var(--dsh-content-font-size, 14px) - 2px); var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/ui-deliverables/src/client/Deliverables.module.css` | L6,L18-L19,L27 (4) | 10px; 12px; 13px |
| `deepseek-harness/packages/client/ui-dockkit/src/client/components/dockkit.module.css` | L413,L614,L647,L749 (4) | calc(var(--dsh-content-font-size-secondary, 13px) - 1px); var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/ui-schedule/src/client/ScheduleCreateCard.module.css` | L86,L96,L107,L127 (4) | 10px; 11px; 12px; 13px |
| `deepseek-harness/packages/client/ui-theme/src/client/FontSizeRow.module.css` | L40,L47,L74,L81 (4) | 12px; 14px |
| `deepseek-harness/packages/client/ui-user-questions/src/client/PlanReviewPanel.module.css` | L37,L53,L74,L86 (4) | 11px; 14px; 15px |
| `deepseek-harness/packages/client/web/src/boot-page.module.css` | L32,L40,L81,L100 (4) | 12px; 14px; 16px |
| `deepseek-harness/packages/client/remote-connection/src/anonymous/styles.ts` | L13,L29,L122 (3) | 13px; 14px |
| `deepseek-harness/packages/client/ui-agent-team/src/client/TeamModeToggle.module.css` | L14,L60,L75 (3) | 12px; 13px |
| `deepseek-harness/packages/client/ui-chat/src/client/chat/ContextInjectionRow.module.css` | L32,L44,L63 (3) | 400 11px/16px var(--ds-font-family-code); var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/ui-chat/src/client/settings/PreferenceRow.module.css` | L29,L36,L52 (3) | 12px; 14px |
| `deepseek-harness/packages/client/ui-connector-account/src/client/ConnectorAccount.module.css` | L9,L26,L49 (3) | 13px; 14px |
| `deepseek-harness/packages/client/ui-conversation/src/client/settings/EnterBehaviorRow.module.css` | L29,L36,L52 (3) | 12px; 14px |
| `deepseek-harness/packages/client/ui-conversation/src/client/skeleton/ConversationRoot.module.css` | L139,L151,L258 (3) | 13px; 14px |
| `deepseek-harness/packages/client/ui-conversation/src/client/skeleton/TodoPanel.module.css` | L65,L75,L106 (3) | 13px |
| `deepseek-harness/packages/client/ui-deliverables/src/client/ReviewTab.module.css` | L4-L5,L14 (3) | 12px |
| `deepseek-harness/packages/client/ui-goal/src/client/GoalBar.module.css` | L58,L68,L80 (3) | 12px; 13px |
| `deepseek-harness/packages/client/ui-message-feedback/src/client/FeedbackDialog.module.css` | L23,L75,L96 (3) | 13px; 14px |
| `deepseek-harness/packages/client/ui-permission-presets/src/client/PermissionRow.module.css` | L29,L36,L52 (3) | 12px; 14px |
| `deepseek-harness/packages/client/ui-primitives/src/client/QuotePreview.module.css` | L11,L19,L43 (3) | 14px; var(--dsh-content-font-size, 14px) |
| `deepseek-harness/packages/client/ui-primitives/src/client/WebBlock.module.css` | L56,L87,L119 (3) | 13px; 14px |
| `deepseek-harness/packages/client/ui-primitives/src/client/settings-form/SettingsForm.module.css` | L11,L27,L38 (3) | 12px; 13px |
| `deepseek-harness/packages/client/ui-schedule/src/client/DatePicker.module.css` | L19,L69,L80 (3) | 11px; 13px |
| `deepseek-harness/packages/client/ui-schedule/src/client/SessionScheduleMark.module.css` | L43,L50,L63 (3) | 12px |
| `deepseek-harness/packages/client/ui-session-panel/src/client/ActivitySection.module.css` | L93,L102,L168 (3) | 11px; 12px; 13px |
| `deepseek-harness/packages/client/ui-session-panel/src/client/PanelDetails.module.css` | L14,L24,L47 (3) | 12px; 14px |
| `deepseek-harness/packages/client/ui-settings-account/src/client/PlatformOverlay.module.css` | L60,L85,L97 (3) | 13px; 14px |
| `deepseek-harness/packages/client/ui-settings-account/src/client/SignInDialog.module.css` | L4,L10,L13 (3) | 14px; 16px |
| `deepseek-harness/packages/client/ui-settings-general/src/client/DesktopChannelRow.module.css` | L29,L36,L52 (3) | 12px; 14px |
| `deepseek-harness/packages/client/ui-settings-general/src/client/SettingsRoot.module.css` | L50,L156,L185 (3) | 14px; 16px |
| `deepseek-harness/packages/client/ui-sidebar-documentpreview/src/client/office/FontNotice.module.css` | L41,L66,L77 (3) | 12px; 13px; 14px |
| `deepseek-harness/packages/client/ui-sidebar-documentpreview/src/client/pdf/PdfBody.module.css` | L75,L105,L141 (3) | 13px; 复核: calc(1 / var(--min-font-size)), calc(var(--text-scale-factor) * var(--font-height)) |
| `deepseek-harness/packages/client/ui-sidebar-documentpreview/src/client/source/SourceBody.module.css` | L19,L169,L187 (3) | 11px/18px var(--dsw-font-family); 16px; 18px |
| `deepseek-harness/packages/client/ui-tool/src/client/tool/components/AskQuestionCard.module.css` | L26,L49,L65 (3) | var(--dsh-content-font-size, 14px) |
| `deepseek-harness/packages/client/ui-tool/src/client/tool/components/ProgramCallRow.module.css` | L14,L24,L33 (3) | var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/locale/src/client/LanguageRow.module.css` | L30,L47 (2) | 14px |
| `deepseek-harness/packages/client/remote-connection/src/client/DeviceSection.module.css` | L28,L30 (2) | 12px; 14px |
| `deepseek-harness/packages/client/remote-connection/src/client/PairingRequests.module.css` | L2,L48 (2) | 13px; 16px |
| `deepseek-harness/packages/client/ui-action-cards/src/client/SettingsRow.module.css` | L11,L21 (2) | 12px; 14px |
| `deepseek-harness/packages/client/ui-agent-preset/src/client/ComposerPresetNotice.module.css` | L60,L69 (2) | 12px; 14px |
| `deepseek-harness/packages/client/ui-agent-preset/src/client/PresetPicker.module.css` | L11,L17 (2) | 12px; 13px |
| `deepseek-harness/packages/client/ui-attachment/src/FileCard.module.css` | L66,L76 (2) | 12px; 14px |
| `deepseek-harness/packages/client/ui-chat/src/client/chat/AssistantMarkdown.module.css` | L12,L72 (2) | 11px; var(--dsh-content-font-size, 14px) |
| `deepseek-harness/packages/client/ui-chat/src/client/chat/MessageIconActions.module.css` | L15,L24 (2) | calc(var(--dsh-content-font-size-secondary, 13px) - 1px); var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/ui-chat/src/client/chat/TurnProcessNodeView.module.css` | L14,L46 (2) | var(--dsh-content-font-size, 14px); 复核: inherit |
| `deepseek-harness/packages/client/ui-chat/src/client/chat/TurnTriggerNodeView.module.css` | L36,L40 (2) | var(--dsh-content-font-size, 14px); var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/ui-conversation/src/client/queue/QueueDock.module.css` | L99,L184 (2) | 10px; 13px |
| `deepseek-harness/packages/client/ui-conversation/src/client/skeleton/ContextMeter.module.css` | L20,L65 (2) | 12px; calc(var(--dsh-content-font-size-secondary, 13px) - 1px) |
| `deepseek-harness/packages/client/ui-deliverables/src/client/PresentRow.module.css` | L2,L5 (2) | 12px |
| `deepseek-harness/packages/client/ui-open-in-app/src/client/OpenTargetButton.module.css` | L28,L85 (2) | 11px; 14px |
| `deepseek-harness/packages/client/ui-permission-presets/src/client/PermissionSelect.module.css` | L15,L72 (2) | 13px; 8px |
| `deepseek-harness/packages/client/ui-plan/src/client/PlanModeControl.module.css` | L20,L80 (2) | 12px; 13px |
| `deepseek-harness/packages/client/ui-primitives/src/client/Button.module.css` | L11,L30 (2) | 12px; 14px |
| `deepseek-harness/packages/client/ui-primitives/src/client/ConfigField.module.css` | L4,L12 (2) | 12px; 13px |
| `deepseek-harness/packages/client/ui-primitives/src/client/Input.module.css` | L31,L42 (2) | 14px; 16px |
| `deepseek-harness/packages/client/ui-primitives/src/client/Modal.module.css` | L80,L127 (2) | 14px; 16px |
| `deepseek-harness/packages/client/ui-primitives/src/client/RiskConfirmation.module.css` | L22,L33 (2) | 14px |
| `deepseek-harness/packages/client/ui-primitives/src/client/SearchField.module.css` | L63,L73 (2) | 13px; 16px |
| `deepseek-harness/packages/client/ui-primitives/src/client/ShortcutKeys.module.css` | L7,L20 (2) | 11px; 12px |
| `deepseek-harness/packages/client/ui-primitives/src/client/markdown/CodeBlock.module.css` | L9,L48 (2) | 11px; 11px/18px var(--dsw-font-family) |
| `deepseek-harness/packages/client/ui-primitives/src/client/markdown/JsonBlock.module.css` | L6,L31 (2) | 11px; 12px |
| `deepseek-harness/packages/client/ui-schedule/src/client/ScheduleCatalogAction.module.css` | L118,L162 (2) | 10px; 13px |
| `deepseek-harness/packages/client/ui-schedule/src/client/TaskMenu.module.css` | L107,L190 (2) | 11px; 13px |
| `deepseek-harness/packages/client/ui-session-panel/src/client/SessionPanel.module.css` | L308,L574 (2) | 11px; 12px |
| `deepseek-harness/packages/client/ui-session-panel/src/client/SessionPanelToggle.module.css` | L93,L145 (2) | 12px; 13px |
| `deepseek-harness/packages/client/ui-settings-account/src/client/AccountMenu.module.css` | L4,L28 (2) | 14px |
| `deepseek-harness/packages/client/ui-settings-general/src/client/DeveloperToolsRow.module.css` | L11,L18 (2) | 12px; 14px |
| `deepseek-harness/packages/client/ui-settings-general/src/client/GeneralSection.module.css` | L14,L36 (2) | 13px; 18px |
| `deepseek-harness/packages/client/ui-settings-models/src/client/WelcomeNotice.module.css` | L2,L17 (2) | 14px |
| `deepseek-harness/packages/client/ui-settings-session-log/src/client/UploadRow.module.css` | L11,L18 (2) | 12px; 14px |
| `deepseek-harness/packages/client/ui-sidebar-documentpreview/src/client/source/SettingsRow.module.css` | L11,L18 (2) | 12px; 14px |
| `deepseek-harness/packages/client/ui-sidebar-right/src/client/tabs/guide/GuideBody.module.css` | L101,L111 (2) | 11px; 14px |
| `deepseek-harness/packages/client/ui-sidebar-terminal/src/client/TerminalGuide.module.css` | L7-L8 (2) | 11px; 14px |
| `deepseek-harness/packages/client/ui-skill/src/client/SkillRow.module.css` | L23,L56 (2) | 11px; var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/ui-theme/src/client/AppearanceRow.module.css` | L14,L45 (2) | 14px |
| `deepseek-harness/packages/client/ui-user-questions/src/client/QuestionReplyView.module.css` | L34,L52 (2) | 13px; var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/ui-account-notifications/src/client/AccountNotifications.module.css` | L4 (1) | 14px |
| `deepseek-harness/packages/client/ui-agent-preset/src/client/AgentPresetComposerSeat.module.css` | L16 (1) | 13px |
| `deepseek-harness/packages/client/ui-agent-preset/src/client/AgentPresetLabel.module.css` | L12 (1) | 12px |
| `deepseek-harness/packages/client/ui-agent-preset/src/client/AgentPresetSeat.module.css` | L30 (1) | 13px |
| `deepseek-harness/packages/client/ui-agent-preset/src/client/CreatePluginMenuItem.module.css` | L15 (1) | 12px |
| `deepseek-harness/packages/client/ui-agent-team/src/client/TeamBoard.module.css` | L4 (1) | 12px |
| `deepseek-harness/packages/client/ui-agent-team/src/client/TeamCommandRow.module.css` | L21 (1) | var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/ui-agent-team/src/client/TeamDisableConfirmation.module.css` | L16 (1) | 14px |
| `deepseek-harness/packages/client/ui-attachment/src/MessageImage.module.css` | L49 (1) | 12px |
| `deepseek-harness/packages/client/ui-brand-official/src/client/home-whale/artwork.ts` | L20 (1) | ; 复核: 7 |
| `deepseek-harness/packages/client/ui-chat/src/client/chat/ChatGroupSeat.module.css` | L15 (1) | var(--dsh-content-font-size, 14px) |
| `deepseek-harness/packages/client/ui-chat/src/client/chat/CommandStatusRow.module.css` | L27 (1) | var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/ui-chat/src/client/chat/ReasoningRow.module.css` | L48 (1) | var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/ui-chat/src/client/chat/StatsPills.module.css` | L9 (1) | calc(var(--dsh-content-font-size-secondary, 13px) - 1px) |
| `deepseek-harness/packages/client/ui-chat/src/client/chat/TurnUsagePanel.module.css` | L28 (1) | calc(var(--dsh-content-font-size-secondary, 13px) - 1px) |
| `deepseek-harness/packages/client/ui-chat/src/client/chat/stat-dialog.module.css` | L20 (1) | 12px |
| `deepseek-harness/packages/client/ui-deliverables/src/client/FileDiff.module.css` | L4 (1) | 13px |
| `deepseek-harness/packages/client/ui-goal/src/client/GoalCommandInputView.module.css` | L30 (1) | var(--dsh-content-font-size, 14px) |
| `deepseek-harness/packages/client/ui-jobs/src/client/JobActivityViews.module.css` | L27 (1) | 11px |
| `deepseek-harness/packages/client/ui-message-feedback/src/client/MessageFeedbackActions.module.css` | L46 (1) | 13px |
| `deepseek-harness/packages/client/ui-primitives/src/client/Checkbox.module.css` | L5 (1) | 14px |
| `deepseek-harness/packages/client/ui-primitives/src/client/CodeCard.module.css` | L20 (1) | 11px/18px var(--dsw-font-family) |
| `deepseek-harness/packages/client/ui-primitives/src/client/ConnectionIndicator.module.css` | L13 (1) | 12px |
| `deepseek-harness/packages/client/ui-primitives/src/client/DetailDocument.module.css` | L37 (1) | 13px |
| `deepseek-harness/packages/client/ui-primitives/src/client/DisclosureRow.module.css` | L105 (1) | var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/ui-primitives/src/client/DropZone.module.css` | L57 (1) | var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/ui-primitives/src/client/HoverCard.module.css` | L111 (1) | 14px |
| `deepseek-harness/packages/client/ui-primitives/src/client/ImagePreview.module.css` | L22 (1) | 12px |
| `deepseek-harness/packages/client/ui-primitives/src/client/InspectButton.module.css` | L18 (1) | 11px |
| `deepseek-harness/packages/client/ui-primitives/src/client/JsonTree.module.css` | L15 (1) | 12px/16px var(--ds-font-family-code) |
| `deepseek-harness/packages/client/ui-primitives/src/client/MenuGroup.module.css` | L26 (1) | 11px |
| `deepseek-harness/packages/client/ui-primitives/src/client/PathLabel.module.css` | L9 (1) | 12px |
| `deepseek-harness/packages/client/ui-primitives/src/client/Pill.module.css` | L10 (1) | 12px |
| `deepseek-harness/packages/client/ui-primitives/src/client/SegmentedControl.module.css` | L48 (1) | 13px |
| `deepseek-harness/packages/client/ui-primitives/src/client/SegmentedTabs.module.css` | L28 (1) | 14px |
| `deepseek-harness/packages/client/ui-primitives/src/client/Tag.module.css` | L10 (1) | 11px |
| `deepseek-harness/packages/client/ui-primitives/src/client/Toast.module.css` | L31 (1) | 14px |
| `deepseek-harness/packages/client/ui-primitives/src/client/Tooltip.module.css` | L19 (1) | 13px |
| `deepseek-harness/packages/client/ui-primitives/src/client/UserMessageBubble.module.css` | L6 (1) | var(--dsh-content-font-size, 14px) |
| `deepseek-harness/packages/client/ui-primitives/src/client/ZoomControls.module.css` | L22 (1) | 12px |
| `deepseek-harness/packages/client/ui-primitives/src/client/user-text.module.css` | L7 (1) | ; 复核: inherit |
| `deepseek-harness/packages/client/ui-schedule/src/client/ClockPicker.module.css` | L29 (1) | 13px |
| `deepseek-harness/packages/client/ui-secret-mask/src/client/SecretText.module.css` | L12 (1) | ; 复核: 0.875em |
| `deepseek-harness/packages/client/ui-settings-general/src/client/CurrentVersionRow.module.css` | L4 (1) | 14px |
| `deepseek-harness/packages/client/ui-settings-general/src/client/DesktopUpdateIndicator.module.css` | L15 (1) | 12px |
| `deepseek-harness/packages/client/ui-settings-general/src/client/HostReleasePrompt.module.css` | L11 (1) | 13px |
| `deepseek-harness/packages/client/ui-settings-general/src/client/SettingsDocumentAction.module.css` | L12 (1) | 12px |
| `deepseek-harness/packages/client/ui-settings-models/src/client/DeepSeekOnboardingDialog.module.css` | L3 (1) | 14px |
| `deepseek-harness/packages/client/ui-settings-subagent/src/client/SubagentCard.module.css` | L8 (1) | 13px |
| `deepseek-harness/packages/client/ui-settings-subagent/src/client/SubagentDefaultModelField.module.css` | L18 (1) | 13px |
| `deepseek-harness/packages/client/ui-sidebar-documentpreview/src/client/LoadingIndicator.module.css` | L14 (1) | var(--dsh-content-font-size, 14px) |
| `deepseek-harness/packages/client/ui-sidebar-documentpreview/src/client/excel/ExcelBody.module.css` | L80 (1) | var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/ui-sidebar-documentpreview/src/client/image/ImageBody.module.css` | L51 (1) | 13px |
| `deepseek-harness/packages/client/ui-sidebar-files/src/client/FileTree.module.css` | L113 (1) | 12px |
| `deepseek-harness/packages/client/ui-sidebar-right/src/client/shell/SidebarRight.module.css` | L202 (1) | var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/ui-sidebar-terminal/src/client/TerminalCleanup.module.css` | L2 (1) | 13px |
| `deepseek-harness/packages/client/ui-sidebar-terminal/src/client/terminal.module.css` | L1 (1) | 13px |
| `deepseek-harness/packages/client/ui-sidebar-terminal/src/client/terminal.tsx` | L116 (1) | ; 复核: current.current.fontSize |
| `deepseek-harness/packages/client/ui-subagent/src/client/SubagentReadOnlyComposer.module.css` | L13 (1) | 13px |
| `deepseek-harness/packages/client/ui-theme/src/client/FontFamilyRow.module.css` | L16 (1) | 16px |
| `deepseek-harness/packages/client/ui-tool/src/client/tool/components/QuestionToolRow.module.css` | L15 (1) | calc(var(--dsh-content-font-size-secondary, 13px) - 1px) |
| `deepseek-harness/packages/client/ui-tool/src/client/tool/toolviews/bash-sample.module.css` | L100 (1) | var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/client/ui-trajectory/src/client/TrajectoryTimeline.module.css` | L27 (1) | 10px |
| `deepseek-harness/packages/client/ui-trajectory/src/client/TrajectoryToolbar.module.css` | L178 (1) | 14px/14px var(--ds-font-family-code) |
| `deepseek-harness/packages/client/ui-workspace/src/client/WorkspacePicker.module.css` | L10 (1) | 12px |

### dsh-desktop

| 文件 | 需改/复核行 | 最低值/备注 |
| --- | ---: | --- |
| `deepseek-harness/apps/desktop/renderer/welcome.css` | L130,L154,L208,L259,L283,L303,L334 (7) | 14px; 16px; 复核: inherit |
| `deepseek-harness/apps/desktop/renderer/update-dialog.css` | L14-L15,L17,L25,L27 (5) | 12px/18px monospace; 13px; 14px; 16px |
| `deepseek-harness/apps/desktop/renderer/mandatory-update.css` | L4,L8-L9 (3) | 12px; 12px/20px monospace |
| `deepseek-harness/apps/desktop/renderer/policy-login-loading.html` | L22 (1) | 14px/22px system-ui, -apple-system, |

### dsh-experimental

| 文件 | 需改/复核行 | 最低值/备注 |
| --- | ---: | --- |
| `deepseek-harness/packages/experimental/timeline/src/client/timeline.css` | L2,L10,L18-L19,L32-L34,L36,L38-L39,L42,L44,L67-L68,L71,L78,L83,L88,L91,L107,L109,L115,L124,L131,L133-L135,L140,L162-L163,L166-L167,L191,L195,L202,L204,L222,L224-L225,L228,L230,L247,L251,L253-L254,L257,L262-L263,L267,L279,L284-L285,L292,L301,L303,L315,L321,L323 (61) | 10px; 11px; 12px; 13px …（共8种）; 复核: .75em, .78em, .82em |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/review-page/ReviewPage.module.css` | L14,L28,L58,L137,L173,L203,L268,L319,L390,L400,L406,L439,L461,L678,L729,L781,L824,L843,L889,L906,L1198,L1210,L1239,L1267,L1278,L1316,L1336,L1344,L1361,L1399,L1470,L1475,L1516,L1528 (34) | 10px; 11px; 12px; 13px …（共6种） |
| `deepseek-harness/packages/experimental/client-ui-im-connector/src/client/Dialog.module.css` | L15,L20,L40,L53-L55,L67,L106,L136-L137,L142,L159,L161,L163,L166,L169-L170,L174-L178,L182,L190 (24) | 10px; 12px; 13px; 14px …（共5种） |
| `deepseek-harness/packages/experimental/client-ui-slot-inspector/src/client/slot-inspector.module.css` | L10,L40,L141,L176,L190,L278,L292,L316,L324,L345,L355,L362,L396,L407,L419,L522,L532,L544,L573,L585,L688 (21) | 10px; 11px; 12px |
| `deepseek-harness/packages/experimental/liveshare/src/client/ShareDialog.module.css` | L28,L39,L56,L90,L94-L95,L105,L123,L149,L200,L205,L210,L215,L220,L242,L261,L373,L393 (18) | 11px; 12px; 13px; 15px |
| `deepseek-harness/packages/experimental/client-ui-im-connector/src/client/BotsPage.module.css` | L15,L74,L84,L99,L184,L213,L223,L249,L318,L329,L336,L365,L371,L386 (14) | 10px; 12px; 13px; 14px |
| `deepseek-harness/packages/experimental/client-ui-connectors/src/client/CustomServers.module.css` | L15,L26,L38,L46,L91,L99,L117,L126,L149,L226,L263,L272 (12) | 12px; 13px; 14px; 16px |
| `deepseek-harness/packages/experimental/client-ui-voice-input/src/client/VoiceInput.module.css` | L9,L12,L16,L20-L22,L32-L33,L40,L46,L52 (11) | 11px; 12px; 13px |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/ChangeRequestOverview.module.css` | L27,L41,L61,L72,L87,L98,L113,L141,L170 (9) | 10px; 11px; 12px |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/ChangesTab.module.css` | L14,L53,L432,L699,L901,L976,L988,L1040,L1073 (9) | 11px; 12px; 13px; var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/HostSettings.module.css` | L20,L88,L99,L125,L133,L154,L181,L187 (8) | 12.5px; 12px; 13px |
| `deepseek-harness/packages/experimental/client-ui-sidechat/src/client/views.module.css` | L20,L74,L83,L147,L159,L165,L177,L188 (8) | 11px; 12px; 13px; 14px …（共6种） |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/Forge.module.css` | L8,L43,L171,L265,L301,L333,L398 (7) | 12px; 13px; var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/experimental/client-ui-stats/src/client/stats.module.css` | L535,L550,L575,L774,L906,L1026,L1047 (7) | 10px; 12px; 12px/18px var(--ds-font-family-code) |
| `deepseek-harness/packages/experimental/client-ui-connectors/src/client/ConnectorsTab.module.css` | L18,L39,L99,L135,L185 (5) | 13px; 14px |
| `deepseek-harness/packages/experimental/webworker-runtime/src/client/source-chooser.ts` | L31,L67,L106,L113,L138 (5) | 13px; 14px |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/CommitMenu.module.css` | L64,L97,L113,L128,L137 (5) | 11px; 12px |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/WorktreeProgress.module.css` | L33,L83,L142,L180,L219 (5) | 12px; 13px |
| `deepseek-harness/packages/experimental/client-ui-connectors/src/client/ImportServers.module.css` | L22,L68,L196,L203 (4) | 13px; 14px |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/BaseMenu.module.css` | L84,L96,L121,L143 (4) | 11px; 12px |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/ThreadList.module.css` | L58,L100,L136,L164 (4) | 11px; 12px |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/WorktreeNameDialog.module.css` | L12,L23,L36,L51 (4) | 12px; 13px; 16px |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/WorktreeToggle.module.css` | L24,L138,L154,L197 (4) | 11px; 12px; 13px |
| `deepseek-harness/packages/experimental/client-ui-claude-code-mods/src/client/Band.module.css` | L10,L105,L110 (3) | 11px; 12px |
| `deepseek-harness/packages/experimental/client-ui-cot-translation/src/client/Translation.module.css` | L10,L12,L14 (3) | 13px; var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/experimental/client-ui-exec-host/src/client/ExecHostOption.module.css` | L24,L100,L110 (3) | 13px |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/ChangedFiles.module.css` | L2,L9,L27 (3) | 11px; 12px; 16px |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/ReviewThreads.module.css` | L72,L113,L182 (3) | 12px |
| `deepseek-harness/packages/experimental/client-ui-office-frame-forwarding/src/client/Editor.module.css` | L17,L25,L37 (3) | 11px; 12px; var(--dsh-content-font-size, 14px) |
| `deepseek-harness/packages/experimental/client-ui-read-aloud/src/client/ReadAloud.module.css` | L118,L160,L167 (3) | 12px; 13px |
| `deepseek-harness/packages/experimental/cua/src/client/PermissionPanel.module.css` | L1,L54-L55 (3) | 13px; 14px |
| `deepseek-harness/packages/experimental/inspector/src/client/settings/settings.module.css` | L8,L38,L46 (3) | 12px; 13px |
| `deepseek-harness/packages/experimental/liveshare/src/client/viewer-brand.module.css` | L33,L43,L57 (3) | 10px; 12px; 9px |
| `deepseek-harness/packages/experimental/session-auto-resume/src/client/RecoveryCard.module.css` | L20,L57,L92 (3) | 13px; 14px |
| `deepseek-harness/packages/experimental/session-inspector/src/client/views/inspector.module.css` | L11,L56,L104 (3) | 11px; 复核: inherit |
| `deepseek-harness/packages/experimental/app-cast/src/client/FloatLayer.module.css` | L81,L120 (2) | 12px; 13px |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/LensFilter.module.css` | L48,L86 (2) | 12px |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/SessionList.module.css` | L52,L65 (2) | 12px |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/WorktreeSettings.module.css` | L18,L26 (2) | 12px; 13px |
| `deepseek-harness/packages/experimental/cua/src/client/actions/ActionRow.module.css` | L26,L116 (2) | 11px; var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/experimental/inspector/src/client/bottom/page.module.css` | L27,L153 (2) | 13px |
| `deepseek-harness/packages/experimental/liveshare/src/client/viewer-seat.module.css` | L10,L26 (2) | 11px; 12px |
| `deepseek-harness/packages/experimental/liveshare/src/client/viewer-status-banner.ts` | L109,L135 (2) | '12px'; 13px/1.5 system-ui, sans-serif |
| `deepseek-harness/packages/experimental/webworker-runtime/src/client/text-viewer.ts` | L29,L51 (2) | 13px/20px ui-monospace, SFMono-Regular, Menlo, monospace; 14px |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/ChangesLoading.module.css` | L11 (1) | var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/FileLabel.module.css` | L41 (1) | 11px |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/ReviewComposer.module.css` | L22 (1) | 16px |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/ReviewControls.module.css` | L106 (1) | 11px |
| `deepseek-harness/packages/experimental/client-ui-forge/src/client/ReviewThreads.tsx` | L133 (1) | ; 复核: Math.round(size * 0.45) |
| `deepseek-harness/packages/experimental/inspector/assets/devtools/timeline.js` | L19 (1) | 13px/1.4 system-ui,sans-serif |
| `deepseek-harness/packages/experimental/inspector/src/client/launcher/launcher.module.css` | L42 (1) | 11px |
| `deepseek-harness/packages/experimental/liveshare/src/client/ShareAction.module.css` | L13 (1) | 12px |
| `deepseek-harness/packages/experimental/liveshare/src/client/user-origin.module.css` | L9 (1) | var(--dsh-content-font-size-secondary, 13px) |
| `deepseek-harness/packages/experimental/liveshare/src/client/viewer-plugin-warning.ts` | L80 (1) | 12px |

### ops-page

| 文件 | 需改/复核行 | 最低值/备注 |
| --- | ---: | --- |
| `/home/sx/.dsh/bin/dsh-view.py` | L196,L199-L200,L203,L208,L215,L217,L223-L224,L229,L235-L236,L243 (13) | 11px; 12px; 13px; 13px/1.5 -apple-system, …（共5种）；~/.dsh git repo |
| `/home/sx/.dsh/bin/auto-router.mjs` | L1319,L1321,L1324,L1326 (4) | 13px; 14px/1.5 system-ui,-apple-system,; 16px；~/.dsh git repo |

### plugin:dsh-auto-evolution

| 文件 | 需改/复核行 | 最低值/备注 |
| --- | ---: | --- |
| `dsh-extensions/plugins/dsh-auto-evolution/lib/client.js` | L26,L33-L34,L37,L40,L43,L49,L59,L61,L63-L65,L67-L68,L71,L73-L74,L77-L78,L82-L84,L88,L91,L93,L97-L99,L105,L110-L111,L114-L115,L117,L119,L124-L125,L129,L131,L133,L135,L137-L138,L143-L144,L146,L148,L153-L154,L156 (50) | 10px; 11.5px; 11px; 12.5px …（共8种）；no src; edit lib directly |

### plugin:dsh-evolution-status

| 文件 | 需改/复核行 | 最低值/备注 |
| --- | ---: | --- |
| `dsh-extensions/plugins/dsh-evolution-status/lib/client.js` | L35,L41,L43,L46,L48,L55-L57,L64-L65,L69,L71-L73,L75,L77,L80-L81 (18) | 11.5px; 11px; 12.5px; 12px …（共7种）；no src; edit lib directly |

### plugin:dsh-key-pool

| 文件 | 需改/复核行 | 最低值/备注 |
| --- | ---: | --- |
| `dsh-extensions/plugins/dsh-key-pool/lib/client.js` | L44,L51-L52,L56,L62-L64,L66-L67,L73-L74,L76,L82,L95-L96,L99-L104,L108,L110,L112,L115-L116,L119-L120,L123-L124,L126,L129,L136,L139-L140,L144,L150 (37) | 10.5px; 11.5px; 11px; 12.5px …（共9种）；no src; edit lib directly |

### plugin:dsh-sidebar-taskbar

| 文件 | 需改/复核行 | 最低值/备注 |
| --- | ---: | --- |
| `dsh-extensions/plugins/dsh-sidebar-taskbar/src/client/TaskBar.tsx` | L103,L115,L123,L144 (4) | 11px; 13px |

### plugin:dsh-task-manager

| 文件 | 需改/复核行 | 最低值/备注 |
| --- | ---: | --- |
| `dsh-extensions/plugins/dsh-task-manager/src/client/styles.ts` | L14,L17-L18,L22,L32,L59,L69,L77,L83,L86,L95,L97,L104,L110,L113,L117-L118,L123,L126-L127,L131,L135,L147,L149,L152,L161,L224,L226,L233-L235,L251,L262,L273-L274,L279,L283,L286,L289,L294,L297,L300,L325,L342-L343,L359,L370,L378-L380 (50) | 10.5px; 11.5px; 11px; 12.5px …（共9种） |

### skill-template

| 文件 | 需改/复核行 | 最低值/备注 |
| --- | ---: | --- |
| `dsh-extensions/plugins/dsh-darwin/skills/darwin-skill/templates/result-card.html` | L50,L113,L137,L162,L193,L238,L249,L266,L296,L318,L329,L354,L366,L406,L417,L423,L493 (17) | 11px; 13px; 14px; 15px …（共6种）；skill-generated page (P2) |

## 不计入清单/明确豁免

- 测试文件（`*.spec.ts` / `*.test.*` / `tests/`）未入 TSV；改令牌后需同步更新断言期望（见方案文档「测试与验证」）。
- 已存在的 ≥20px 行（`保持`）不改；若与新排版冲突按需调整。
- `font-size: 0`（timeline.css L224）若为隐藏辅助文字可豁免；`inherit`/`1em` 继承值随父级，父级达标即可。
- 图标 SVG 的 `fontSize` 艺术字（`artwork.ts` L20 的 7px）属于首页装饰 canvas，不是界面正文，P2 再评估。
