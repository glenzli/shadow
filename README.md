# Shadow

[中文](#中文) · [English](#english)

---

<a id="中文"></a>

## 中文

> **开发预览。** Shadow 仍在快速迭代，功能、交互和持久化格式都可能调整。建议使用独立测试图库体验，并为重要工作保留备份。

Shadow 是一款处于开发阶段的照片管理与 RAW 编辑应用。调色、蒙版与局部处理以节点组织，使各项调整具有明确的顺序和作用范围，并可独立修改或组合。

Shadow 的 AI 会话可以在授权的照片范围内协助选片、提出标记和结果相册，也可以生成供确认的调色草稿。根据用户历史学习选片、调色和局部处理偏好，是独立的长期方向。

![Shadow 图库工作区](docs/media/shadow-gallery.png)

*Shadow 图库工作区：网格浏览、智能分类与照片信息。*

![Shadow 精修工作区](docs/media/shadow-precision.png)

*Shadow 精修工作区：节点 Recipe、照片预览与调色控制。*

### 设计方向

- **节点化编辑**：调色、几何、蒙版和局部处理共同构成节点 Recipe；各节点具有明确的顺序、作用范围和可调参数。
- **AI 参与编辑流程**：主体和人物细节选择会自动创建并绑定新的调色节点，后续调整沿用同一节点结构。
- **偏好学习**：这是产品的长期方向。目标是根据用户的比较、选择和调整逐渐理解其摄影偏好，并据此协助管理和处理照片。
- **用户控制**：识别结果和未来的偏好建议保持可见、可调整、可撤销；原片保持只读。

### 下载 macOS 预览版

Shadow 0.2.0 适用于 Apple 芯片和 macOS 27.0 或更新版本。发布页提供安装包和校验值。可选 AI 模型和厂商专有解码器需单独配置。[Shadow 0.2.0 发布页](https://github.com/glenzli/shadow/releases/tag/v0.2.0)

### 当前可体验

- **图库与整理**：导入本地文件夹，连接可选的局域网 Library；按照片身份合并多来源与 RAW/JPEG 等表现形式，并通过网格、胶片带、地图、筛选、评分、颜色标记、关键词、相册和检查器组织照片。筛选后连续打标或评分时，只有当前结果可能受影响才重新查询，五星和智能相册计数照常更新。
- **选片**：多选后按 `C` 进入组内选片。每页同屏看六张，也能切到联动缩放的双图。用 `P`、`X`、`U` 打标，`0`–`5` 评分，`L` 切换喜欢，再把入选照片加入相册。在设置的「快捷键」中可查看、改键或恢复默认。最后两到六张可以开启可续选的逐张决选，两侧预览都显示后才可判定。
- **非破坏性精修**：节点化 Recipe 覆盖基础 RAW 开发、白平衡、色调与颜色、裁剪、旋转、透视/几何、局部蒙版、修复和液化；AI 主体与人物细节选择会自动创建并绑定新的调色节点。
- **参考调色与风格库**：在精修底栏打开「参考调色和风格库」，选择一张已显影的 JPEG、PNG、TIFF 或 WebP。Shadow 用可信的中性色估计阴影和高光的相对色偏，可按住对比、调整强度，再应用为可编辑节点。可保存本次风格或所选节点的曲线、色轮、反差与饱和度，也可使用随附风格。
- **本地智能辅助**：人物分组、语义发现、AI RAW 降噪、焦点细节检查以及基于 SAM 2.1 和人脸解析的选择性蒙版，通过本地 Infer Runtime 执行并保留来源与执行信息。
- **位置与交付**：地图浏览、逆地理信息、手动位置补全、无 GPS 照片的拍摄事件聚类，以及导出预设、格式/尺寸/质量控制和水印管理。
- **人机共同编辑**：外部 AI 可通过 [进程工具](docs/development/agent-edit-stdio.md)查看当前已保存画面，并提出曝光、反差与饱和度的组合方案，先生成预览再确认应用；人工可接手、继续调整和撤销。工具使用同一个编辑会话，不运行模型或代替用户接受外部素材。
- **素材编辑阶段**：[外部素材入口](docs/development/external-edit-stage.md)可接收受支持的 PNG，在独立窗口编辑后返回新图片与版本回执，供其他应用继续处理。原素材保持只读。

- **无界面项目流程（首阶段）**：原项目的 [`shadow-cli project`](apps/shadow-cli/README.md) 复用桌面共享服务，提供导入、基础节点/几何编辑、持久化历史、重开及精确 PNG8/16 导出；完整桌面覆盖和 Linux 独立验收仍有明确缺口。

### 从选片到交付

1. 在选片页点击「添加照片文件夹…」。已有照片时，可以从「更多」打开同一入口。导入时图库优先加载当前屏幕的缩略图。多选照片后按 `C`，按方向键换图、`P` 标为入选、`X` 标为拒选、`U` 清除标记，再用「将入选照片加入相册」整理结果。
2. 需要协助选片时，打开标题栏的「AI 会话」图标，从当前选择、筛选结果、文件夹或相册准备照片集，再授权会话查看小预览。会话使用已登录的 Codex CLI。选片、星级和结果相册先进入草稿，确认后才保存。撤回授权会结束本次访问。
3. 在精修中用「上一张」「下一张」连续看图，加载期间也能继续选择。打开参考片后选择「复制风格或参考片…」，勾选「按此参考片匹配曝光和白平衡」。回到图库选中目标照片并应用。Shadow 根据每张照片的亮度和可用 RAW 中性色估计调整，应用结果会显示实际处理情况。
4. 在导出面板启用「同时导出多个预设」并勾选要交付的规格。点击预设名称可查看和调整设置，实际文件数由勾选项决定。符合条件时，Shadow 在编码当前照片的同时预先渲染下一张。目标文件夹暂时不可用时，受影响的文件会在渲染前标记为失败。恢复目标目录后，使用「重试失败的输出」续跑失败项，保留已经交付的文件。

### 当前边界

- Shadow 当前处于开发预览阶段，Catalog、Recipe 与交互格式仍可能调整。
- RAW、镜头校正与 AI 功能的支持范围仍在扩展；不可用的能力会明确报告。
- 受许可、版权及公开实现等限制，部分厂商 RAW 解码目前不在 Shadow 的支持范围内。
- Shadow 提供通用 provider 接口，用于支持可能的兼容实现；接口本身不代表相应格式已经受支持。
- 公共仓库不分发模型文件。

### 运行开发版

已有准备好的本地开发环境时，可启动当前 canonical debug：

```sh
./scripts/run_debug.sh
```

环境准备、构建验证、私有本地资产和 Debug 提升流程见[开发指南](docs/development/README.md)。

### 项目导航

- [开发文档](docs/README.md)
- [架构与仓库地图](docs/architecture/README.md)
- [桌面应用导航](apps/desktop/README.md)
- [Library Server 运维说明](docs/operations/library-server.md)
- [第三方来源与许可](THIRD_PARTY.md)

---

<a id="english"></a>

## English

> **Development preview.** Shadow is evolving quickly, and features, interactions, and persistent formats may change. Use a separate test Library and keep backups of important work.

Shadow is a photo-management and RAW-editing application in development. Tone, masks, and local adjustments are organized as nodes, giving each operation an explicit order and scope while keeping it independently adjustable and composable.

Shadow's AI conversation can help cull authorized photos, propose flags and result albums, and draft a grade for review. Learning a photographer's culling, color, and local-editing preferences from their history is a separate long-term goal.

![Shadow Gallery workspace](docs/media/shadow-gallery.png)

*Shadow Gallery workspace with grid browsing, intelligent categories, and photo information.*

![Shadow Precision workspace](docs/media/shadow-precision.png)

*Shadow Precision workspace with a node Recipe, photo preview, and color controls.*

### Design direction

- **Node-based editing**: tone, geometry, masks, and local processing form one node Recipe. Each node has explicit ordering, scope, and adjustable parameters.
- **AI in the editing workflow**: subject and people-detail selections automatically create and bind a new grading node; subsequent adjustments use the same node structure.
- **Preference learning**: this is a long-term product direction. The goal is to develop an understanding of the user's photographic preferences from comparisons, selections, and adjustments, then use it to assist with management and processing.
- **User control**: recognition results and future preference-driven suggestions remain visible, adjustable, and reversible; originals remain read-only.

### Download the macOS preview

Shadow 0.2.0 is available for Apple silicon on macOS 27.0 or later. See the release for the download and checksums. Optional AI models and proprietary camera decoders have separate setup. [Shadow 0.2.0 release](https://github.com/glenzli/shadow/releases/tag/v0.2.0)

### Available in the current build

- **Library and organization**: import local folders and connect an optional LAN Library; merge multiple sources and representations such as RAW/JPEG by photo identity, then organize them through grid, filmstrip, map, filters, ratings, color labels, keywords, albums, and inspectors. Flagging and rating refresh filtered results only when the change can affect them. Five-star and intelligent album counts stay up to date.
- **Culling**. Press `C` with multiple photos selected to review six at a time. Compare two with linked zoom, flag the active photo with `P`, `X`, or `U`, rate it with `0`–`5`, and toggle Like with `L`. Add your picks to an album. Open Keyboard Shortcuts in Settings to review, remap, or restore the defaults. A resumable duel is available for the final two to six candidates and accepts a judgment once both previews are visible.
- **Non-destructive refinement**: a node-based Recipe covers foundational RAW development, white balance, tone and color, crop, rotation, perspective/geometry, local masks, retouch, and Liquify. AI subject and people-detail selections automatically create and bind a new grading node.
- **Reference looks and styles**. Open **Reference look and style library** from the Precision footer and choose a developed JPEG, PNG, TIFF, or WebP. Shadow estimates relative shadow and highlight color from reliable neutral tones. Compare the rendered preview, adjust strength, and apply it as an editable node. Save a suggestion, capture the selected node’s curve, wheels, contrast, and saturation, or use one of the included looks.
- **Local intelligent assistance**: people grouping, semantic discovery, AI RAW denoise, focus-detail inspection, and selective masks based on SAM 2.1 and face parsing run through the local Infer Runtime and retain source and execution information.
- **Location and delivery**: map browsing, reverse-geographic information, manual location completion, capture-event grouping for photos without GPS, plus export presets, format/size/quality control, and watermark management.
- **Shared human and AI editing**: external AI clients can use the [process tools](docs/development/agent-edit-stdio.md) to inspect the current saved image and propose exposure, contrast, and saturation together, review a preview, then apply. People can take over, continue editing, and undo in the same session. The tools do not execute models or accept external materials on the user’s behalf.
- **Material editing stage**: the [external material entry](docs/development/external-edit-stage.md) receives a supported PNG, opens an independent editor, and returns a new image with its version receipt for another application to consume. Source material stays read-only.

- **Headless projects (phase 1)**: the original [`shadow-cli project`](apps/shadow-cli/README.md) shares desktop services for import, basic node/geometry edits, persistent history, reopening and exact PNG8/16 export. Full desktop coverage and independent Linux acceptance remain open.

### From culling to delivery

1. In Review, click **Add Photo Folder…**. If the Library already contains photos, open the same action from **More**. During import, the Library prioritizes thumbnails in view. Select several photos and press `C`. Move through the group with the arrow keys, press `P` to pick, `X` to reject, or `U` to clear a flag, then use **Add picks to album**.
2. For help culling, open the **AI conversation** icon in the title bar. Prepare a photo set from the selection, filtered Library, a folder, or an album, then authorize access to small previews. The conversation uses a signed-in Codex CLI. Flags, star ratings, and result albums are saved after you review and apply the draft. Withdrawing access ends the grant.
3. Use **Previous photo** and **Next photo** in Precision to keep moving while photos load. Open the reference, choose **Copy style or reference…**, and enable **Match exposure and white balance to this photo**. Select targets in the Library and apply. Shadow estimates corrections from each target's brightness and available RAW neutral evidence and reports the outcome for each photo.
4. Enable **Multiple presets** in Export and check the formats or sizes to deliver. Open any preset row to inspect or adjust its settings. The checked presets determine the exported files. For eligible outputs, the queue renders the next photo while encoding the current one. Shadow marks affected files as failed before rendering if their destination folder is unavailable. When it becomes available again, use **Retry failed outputs** to finish the failed items and retain the files already delivered.

### Current boundaries

- Shadow is currently a development preview. Catalog, Recipe, and interaction formats may continue to change.
- Support coverage for RAW, lens correction, and AI capabilities is still expanding; unavailable capabilities are reported explicitly.
- Licensing, copyright, and the availability of public implementations limit current support for some vendor RAW formats.
- Shadow provides a general provider interface for possible compatible implementations; the interface itself does not imply support for those formats.
- The public repository does not distribute model files.

### Run the development build

With an existing local development setup, launch the current canonical debug build:

```sh
./scripts/run_debug.sh
```

See the [Development guide](docs/development/README.md) for environment setup, build validation, private local assets, and Debug promotion.

### Project navigation

- [Developer documentation](docs/README.md)
- [Architecture and repository map](docs/architecture/README.md)
- [Desktop application guide](apps/desktop/README.md)
- [Library Server operations](docs/operations/library-server.md)
- [Third-party provenance](THIRD_PARTY.md)

## License

Shadow is free software under the GNU General Public License, version 3 or later (`GPL-3.0-or-later`). See [LICENSE](LICENSE).
