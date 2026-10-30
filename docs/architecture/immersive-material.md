# 沉浸光感公共层

沉浸光感按材质策略、组件表面、业务布局分层。公共层集中处理材质参数、显式关闭和低版本外观；业务模块持有布局、焦点、手势和键盘升降。

## 当前入口

| 入口 | 职责 |
| --- | --- |
| `utils/ImmersiveMaterialUtils.ets` | ArkUI 材质工厂、键盘语义材质缓存、HDS 材质参数及启用策略 |
| `components/common/ImmersiveVisualModifiers.ets` | 工具栏按钮、胶囊行、搜索框与 Select 展开菜单的材质及传统外观 |
| `components/common/ImmersiveSegmentedControl.ets` | 受控选项栏、加权布局、滑动高亮、触感与无障碍语义 |
| `components/common/keyboard/KeyboardKeySurface.ets` | 键盘单键的传统与光感表面，详见[键盘双渲染](keyboard-dual-rendering.md) |

TopBar 与进制工具栏使用不同的 Modifier，分别保留原有传统毛玻璃按钮和系统背景胶囊外观。公共层不强行统一不同用途的回退颜色。

## 材质与关闭语义

`createSheetMaterial`、`createDialogMaterial`、`createMenuMaterial`、`createSearchMaterial`、`createTopBarMaterial` 接受可选参数 `globalEnabled`，默认 `true`。`createKeyboardMaterial(role, shiftActive, globalEnabled)` 的第三个参数含义相同，键盘偏好仍由布局入口决定。

| 条件 | ArkUI 工厂返回值 |
| --- | --- |
| API 26.0.0 及以上，允许开启 | 对应用途的 `ImmersiveMaterial` |
| API 26.0.0 及以上，显式关闭 | `uiMaterial.Material.empty` |
| API 23–25 | `undefined`，不访问 API 26 枚举、构造器或空材质 |

`undefined` 表示恢复组件默认材质，不能当作 API 26 的关闭值。键盘工厂在读取缓存前判断关闭状态，避免复用材质绕过开关。关闭不会删除缓存或改写键盘偏好。

`createDefaultMaterial(globalEnabled)` 用于 Toast、默认上下文菜单等原本由系统选择材质的入口：开启时返回 `undefined` 保持默认行为，API 26 关闭时返回 `Material.empty`。`DefaultMaterialModifier` 将同一策略应用于默认材质组件；`DefaultSelectMaterialModifier` 同时控制 Select 本体和下拉菜单。关闭含义与接口独立性见[官方说明](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-Guides/arkts-immersive-light-sense-enable)。

HDS 导航栏和底部栏通过 `createNavigationMaterial(globalEnabled)` 创建 `SystemMaterialParams`。HDS 的这组接口从 API 23 可用：开启时保持原来的 `ADAPTIVE`，由系统选择效果；关闭时返回 `MaterialType.NONE`。它与 API 26 的 ArkUI 材质不能混用同一类型或同一低版本判断。

## 调用与布局边界

普通表面通过对应 Modifier 调用：

```ts
.attributeModifier(new ImmersiveToolbarRowModifier(globalEnabled))
.attributeModifier(new ImmersiveToolbarButtonModifier(globalEnabled))
.attributeModifier(new ImmersiveSearchModifier(globalEnabled))
.attributeModifier(new ImmersiveSelectMenuModifier(globalEnabled))
```

以上是各自组件属性链的独立示例，不应全部应用于同一个组件。响应式状态变化时应传入新值构造 Modifier；不要在各页面共享一个可变 Modifier 实例。没有开关状态的固定用途可复用默认实例。

Modifier 在 API 26 关闭材质后恢复传统外观，重新开启前清除传统描边、阴影或模糊，防止两套效果残留叠加。`ImmersiveSelectMenuModifier` 开启时让 Select 本体沿用系统默认样式、菜单使用厚款材质，关闭时同时清除本体和菜单的材质。普通模糊、阴影以及胶囊滑动动画不属于光感开关的关闭范围。

`ImmersiveSegmentedControl` 接收以下参数：

- `options`：标签、稳定且唯一的 `semanticId`、正数 `weight`。
- `selectedIndex`、`onSelect`：调用方持有选中状态及业务动作；重复选择是否产生业务操作仍由调用方决定。
- `controlHeight`：默认 38 vp；内部四周留白为 4 vp。
- `slideDuration`：默认 220 ms；仅作用于高亮胶囊，文字和业务回调不延迟。
- `globalEnabled`：默认 `true`；关闭材质不关闭选中动画或触感。

进制页面继续通过 `BASE_TOOLBAR_HEIGHT` 与 `BASE_SELECTION_SLIDE_DURATION` 传入尺寸和动画时长。模式项权重仍是 1 : 1 : 1.35，符号项权重仍是 1 : 1。

**表面封装不会自动创造材质生效区域。** 普通 Row、Button 与 Search 仍须位于系统支持的标题栏或横向底部 TabBar。进制工具栏、符号控制行和唤起按钮继续由 `BaseConverter` 持有局部 Tabs、阴影留白与层级；复杂键盘的完整容器继续留在业务模块。不通过跨组件 `@BuilderParam` 转交完整页面或键盘布局。

新 API 的构造与属性调用必须置于直接的正向 `deviceInfo.apiAvailable('26.0.0')` 分支。`isImmersiveMaterialEnabled` 与 `isKeyboardMaterialEnabled` 只用于布局/状态选择，不能代替新 API 调用处的静态兼容保护。

## 全局设置与响应式接入

API 26.0.0 及以上的设置页显示“沉浸光感”。只有全局开启时，才显示“键盘沉浸光感”子选项。API 23–25 不展示这两项设置，ArkUI 光感路径仍完整回退；HDS 保留 API 23 起支持的材质策略。

| 偏好 | 键 | 默认值 |
| --- | --- | --- |
| 全局沉浸光感 | `PreferenceConfigs.KEY_IMMERSIVE_MATERIAL` / `immersiveMaterial` | `true` |
| 键盘沉浸光感 | `PreferenceConfigs.KEY_KEY_IMMERSIVE_MATERIAL` / `keyImmersiveMaterial` | `false` |

全局缺失键默认开启以保持升级后的既有外观，不迁移或覆盖原键盘偏好。`PreferenceDefaults` 统一定义默认值与类型校验，`PreferenceManager.loadAllToAppStorage()` 在启动时注入；设置页通过 `@StorageLink` 更新响应式值并写入 Preferences。读取失败或异常值按现有设置机制回退，不把默认值自动覆盖写回磁盘。

装配层的调用约束：

1. 各页面/模块通过 `@StorageProp(KEY_IMMERSIVE_MATERIAL)` 订阅全局值，显式传入材质工厂、Modifier、胶囊控件和 HDS 配置。不缓存模块级固定 Modifier，也不由工厂读写 AppStorage。
2. 全部 8 个键盘布局入口使用 `isKeyboardMaterialEnabled(keyboardEnabled, globalEnabled)`，系统支持、全局开启和键盘偏好三者同时满足才启用。保留直接 API 保护及模块自己的完整容器，业务状态和键盘升降规则不变。
3. 关闭全局后隐藏键盘子项，但不改写键盘偏好；重新开启恢复原选择。开启全局、关闭键盘时，其他界面的光感继续生效。
4. 原生提示、菜单和警告弹窗按调用时的最新状态创建；绑定式 Sheet/菜单将响应式值传入选项。
5. 进制帮助和历史帮助的 `CustomDialogController` 每次打开时创建，避免构造时固定旧偏好。全局状态变化或所属组件销毁时关闭现有帮助窗，下一次打开使用新材质，不自动重开或修改会话内容。

新接入点必须传入响应式全局值，不能遗漏参数而依赖默认 `true`。系统材质的真实更新、原生文字菜单和索引气泡效果仍需设备验收；宿主测试只能证明策略和属性调用。

## 验证

```powershell
node tools/test-immersive-material.mjs
pwsh -NoProfile -File tools/check-keyboard-architecture.ps1
pwsh -NoProfile -File tools/test-programmer-cli.ps1
```

宿主测试使用 SDK 替身覆盖 API 23–26、全局/键盘组合、显式关闭、缓存和 Modifier 样式往返。它不证明真实材质渲染、ArkTS 编译或响应式组件生命周期正确。设备验收仍需覆盖深浅色、低版本、阴影边界、选项切换、触摸与键盘布局。

[返回架构文档](../architecture.md)
