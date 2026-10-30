/**
 * Copyright (c) 2026 StartYi. All rights reserved.
 * * @file Settings.ets
 * @description 全局设置页面，管理计算精度、颜色模式、震动反馈等偏好配置
* * @author StartYi
 * @date 2026
 */

import { preferences } from '@kit.ArkData';
import { PreferenceConfigs, CombinationOptions, PermutationOptions, RoutePath, MathStyleOption } from '../../utils/CalculatorConfigs';
import router from '@ohos.router';
import {
  HdsNavigation,
  HdsNavigationTitleMode,
  HdsNavigationMenuContentOptions,
  ScrollEffectType,
} from '@kit.UIDesignKit';
import { ConfigurationConstant, common } from '@kit.AbilityKit';
import { PreferenceManager } from '../../utils/PreferenceManager';
import { PreferenceDefaults } from '../../utils/PreferenceDefaults';
import { SaveScheduler } from '../../utils/SaveScheduler';
import Logger from '../../utils/Logger'

// 引入全局菜单组件库
import { GroupHeader, ItemDivider, MenuButton, MenuGroup } from '../../components/common/MenuComponents';
import { SemanticIds } from '../../utils/SemanticIds';
import { createNavigationMaterial, createSheetMaterial } from '../../utils/ImmersiveMaterialUtils';
import { DefaultMaterialModifier, ImmersiveSelectMenuModifier } from '../../components/common/ImmersiveVisualModifiers';
import deviceInfo from '@ohos.deviceInfo';

// ==================== 底部半模态面板内容：数学公式样式选择 ====================
@Component
struct MathStyleSheet {
  @Prop styleType: string = 'comb'; // 'comb' 或 'perm'
  onClose?: () => void; // 用于接收关闭面板的回到函数

  @StorageProp(PreferenceConfigs.KEY_COMBINATION_SELECT) currentComb: number = 0;
  @StorageProp(PreferenceConfigs.KEY_PERMUTATION_SELECT) currentPerm: number = 0;

  build() {
    Column() {
      // 面板的独立标题
      Text(this.styleType === 'comb' ? '组合显示样式' : '排列显示样式')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('sys.color.font_primary'))
        .width('100%')
        .padding({ left: 24, top: 24, bottom: 4 })

      // 小字说明
      Text('选择你习惯的公式显示规范，设置后键盘与屏幕的显示将保持一致。')
        .fontSize(13)
        .fontColor($r('sys.color.font_tertiary'))
        .width('100%')
        .padding({ left: 24, right: 24, bottom: 16 })

      // 渲染选项列表
      Column() {
        ForEach(this.styleType === 'comb' ? CombinationOptions : PermutationOptions, (item: MathStyleOption, index: number) => {
          Row() {
            Column() {
              Text(item.name)
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .fontColor(
                  (this.styleType === 'comb' && this.currentComb === item.id) ||
                    (this.styleType === 'perm' && this.currentPerm === item.id)
                    ? $r('sys.color.font_emphasize')
                    : $r('sys.color.font_primary')
                )
              Text(item.description) // 小字说明
                .fontSize(12)
                .fontColor(
                  (this.styleType === 'comb' && this.currentComb === item.id) ||
                    (this.styleType === 'perm' && this.currentPerm === item.id)
                    ? $r('sys.color.font_emphasize')
                    : $r('sys.color.font_tertiary')
                )
                .margin({ top: 4 })
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Image(item.icon)
              .width(100)
              .height(48)
              .objectFit(ImageFit.Contain)
              .fillColor(
                (this.styleType === 'comb' && this.currentComb === item.id) ||
                  (this.styleType === 'perm' && this.currentPerm === item.id)
                  ? $r('sys.color.font_emphasize')
                  : $r('sys.color.font_primary')
              )
              .margin({ right: 16 })

            if ((this.styleType === 'comb' && this.currentComb === item.id) ||
              (this.styleType === 'perm' && this.currentPerm === item.id)) {
              SymbolGlyph($r('sys.symbol.checkmark'))
                .fontSize(20)
                .fontColor([$r('sys.color.font_emphasize')])
            } else {
              Blank().width(20)
            }
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 16, bottom: 16 })
          .onClick(() => {
            // 1. 保存落盘
            let key = this.styleType === 'comb' ? PreferenceConfigs.KEY_COMBINATION_SELECT : PreferenceConfigs.KEY_PERMUTATION_SELECT;
            PreferenceManager.set(key, item.id);

            // 2. 更新内存
            if (this.styleType === 'comb') {
              AppStorage.setOrCreate(PreferenceConfigs.KEY_COMBINATION_SELECT, item.id);
            } else {
              AppStorage.setOrCreate(PreferenceConfigs.KEY_PERMUTATION_SELECT, item.id);
            }

            // 3. 触发回调，收起底部面板！
            if (this.onClose) {
              this.onClose();
            }
          })

          if (index < 4) {
            Divider().color($r('sys.color.comp_divider')).margin({ left: 16, right: 16 })
          }
        })
      }
      .backgroundColor($r('sys.color.comp_background_primary'))
      .borderRadius(24)
      .margin({ left: 16, right: 16, bottom: 24 })
    }
    .width('100%')
    .backgroundColor($r('sys.color.background_secondary'))
  }
}

// ==================== 主设置页面 ====================
@Entry
@Component
export struct Settings {
  @StorageLink(PreferenceConfigs.KEY_IMMERSIVE_MATERIAL) immersiveMaterial: boolean = true;
  @StorageProp('navBarHeight') navBarHeight: number = 0;
  @StorageLink('isRad') isRad: boolean = PreferenceDefaults.IS_RAD;
  @StorageLink('hapticFeedback') hapticFeedback: boolean = true;
  @StorageLink('vibrationCurve') vibrationCurve: number = 0;
  @StorageLink('decimalPrecision') decimalPrecision: number = PreferenceDefaults.DECIMAL_PRECISION;
  @StorageLink('colorModeIndex') colorModeIndex: number = 2;
  @StorageLink('answerOutputMode') answerOutputMode: number = 0;
  @StorageLink(PreferenceConfigs.KEY_KEY_IMMERSIVE_MATERIAL) keyImmersiveMaterial: boolean = false;

  // 读取启动偏好的状态 (默认值为0: 记忆上次)
  @State startupPageMode: number = 0;
  private precisionSave: SaveScheduler = new SaveScheduler((): void => { void PreferenceManager.commit(); }, 300);
  private onSavePending = (): void => this.precisionSave.flush();

  aboutToDisappear(): void {
    this.precisionSave.flush();
    PreferenceManager.unregisterSave(this.onSavePending);
  }

  aboutToAppear() {
    PreferenceManager.registerSave(this.onSavePending);
    // 使用启动时校验过的镜像，避免损坏枚举进入选择控件。
    this.startupPageMode = AppStorage.get<number>(PreferenceConfigs.KEY_STARTUP_PAGE) ?? 0;
  }

  @StorageProp(PreferenceConfigs.KEY_COMBINATION_SELECT) combSelect: number = 1;
  @StorageProp(PreferenceConfigs.KEY_PERMUTATION_SELECT) permSelect: number = 1;

  private scrollerForScroll: Scroller = new Scroller();
  private menus: HdsNavigationMenuContentOptions = { value: [] };

  @State isShowMathSheet: boolean = false;
  @State currentSheetType: string = 'comb';
  // @Provide('pageInfos') pageInfos: NavPathStack = new NavPathStack();

  @Builder MathSheetBuilder() {
    MathStyleSheet({
      styleType: this.currentSheetType,
      onClose: () => {
        // 当子组件触发 onClose 时，将 isShowMathSheet 设为 false，面板就会丝滑降下
        this.isShowMathSheet = false;
      }
    })
  }

  // 🌟 核心修复：路由地图必须放在主页面里！
  // @Builder pageMap(name: string, param: Object) {
  //   if (name === 'MathStylePage') {
  //     // param 传入 'comb' 表示组合，传入 'perm' 表示排列
  //     MathStylePage({ styleType: param as string })
  //   }
  // }


  build() {
    HdsNavigation() {
      Scroll(this.scrollerForScroll) {
        Column() {
          Row().width('100%').height(96)

          // ====================== 计算设置 ==========================
          Column() {
            GroupHeader({ title: '计算设置' })

            MenuGroup() {
              // 1. 角度单位
              Row() {
                SymbolGlyph($r('sys.symbol.triangleshape'))
                  .fontSize(20)
                  .fontColor([$r('sys.color.icon_secondary')])
                  .margin({ right: 12 })
                Text('角度单位')
                  .fontSize(16)
                  .fontColor($r('sys.color.font_primary'))
                Blank()
                Select([
                  { value: '角度制 (Deg)' },
                  { value: '弧度制 (Rad)' }
                ])
                  .id('settings.angle')
                  .accessibilityText(this.isRad ? 'radian' : 'degree')
                  .selected(this.isRad ? 1 : 0)
                  .value(this.isRad ? '弧度制 (Rad)' : '角度制 (Deg)')
                  .font({ size: 14 })
                  .fontColor($r('sys.color.font_primary'))
                  .attributeModifier(new ImmersiveSelectMenuModifier(this.immersiveMaterial))
                  .onSelect((index: number) => {
                    // 改变 UI 状态
                    this.isRad = (index === 1);
                    // 保存
                    PreferenceManager.set(PreferenceConfigs.KEY_IS_RAD, this.isRad);
                  })
              }
              .width('100%')
              .padding({ left: 16, right: 12, top: 8, bottom: 8 })

              ItemDivider()

              // 2. 答案输出模式
              Row() {
                SymbolGlyph($r('sys.symbol.doc_plaintext'))
                  .fontSize(20)
                  .fontColor([$r('sys.color.icon_secondary')])
                  .margin({ right: 12 })
                Text('答案输出')
                  .fontSize(16)
                  .fontColor($r('sys.color.font_primary'))
                Blank()
                Select([
                  { value: '自动模式' },
                  { value: '小数模式' }
                ])
                  .id('settings.answer-output')
                  .accessibilityText(this.answerOutputMode === 0 ? 'auto' : 'decimal')
                  .selected(this.answerOutputMode)
                  .value(this.answerOutputMode === 0 ? '自动模式' : '小数模式')
                  .font({ size: 14 })
                  .fontColor($r('sys.color.font_primary'))
                  .attributeModifier(new ImmersiveSelectMenuModifier(this.immersiveMaterial))
                  .onSelect((index: number) => {
                    // 改变 UI 状态
                    this.answerOutputMode = index;
                    // 保存
                    PreferenceManager.set(PreferenceConfigs.KEY_ANSWER_OUTPUT_MODE, index);
                  })
              }
              .width('100%')
              .padding({ left: 16, right: 12, top: 8, bottom: 8 })

              // 3. 小数精度 (仅在“小数模式”下渲染显示)
              if (this.answerOutputMode === 1) {
                ItemDivider()

                Column({ space: 4 }) {
                  Row() {
                    SymbolGlyph($r('sys.symbol.ruler'))
                      .fontSize(20)
                      .fontColor([$r('sys.color.icon_secondary')])
                      .margin({ right: 12 })
                    Text('小数精度')
                      .fontSize(16)
                      .fontColor($r('sys.color.font_primary'))
                    Blank()
                    Text(this.decimalPrecision === 16 ? '自动' : `${this.decimalPrecision} 位`)
                      .fontSize(14)
                      .fontColor($r('sys.color.font_secondary'))
                  }
                  .width('100%')

                  // 小字说明
                  Text('为保证精度，建议计算大数时调整至 12 位以下。')
                    .fontSize(12)
                    .fontColor($r('sys.color.font_tertiary')) // 三级字体颜色
                    .lineHeight(10)
                    .width('100%')
                    .padding({ left: 32, right: 8, top: 2, bottom: 0 })

                  Slider({
                    value: this.decimalPrecision,
                    min: 0,
                    max: 16,
                    step: 1,
                    style: SliderStyle.InSet
                  })
                    .attributeModifier(new DefaultMaterialModifier(this.immersiveMaterial))
                    .id('settings.decimal-precision')
                    .accessibilityText(`${this.decimalPrecision}`)
                    .width('100%')
                    .onChange((value: number) => {
                      // 改变 UI 状态
                      this.decimalPrecision = value;

                      // 保存
                      PreferenceManager.stage(PreferenceConfigs.KEY_DECIMAL_PRECISION, value);
                      this.precisionSave.schedule();
                    })
                }
                .width('100%')
                .padding({ left: 16, right: 16, top: 10, bottom: 6 })
              }
            }
          }
          .padding({ left: 16, right: 16, bottom: 12 })


          // ====================== 按键样式 ==========================
          Column() {
            GroupHeader({ title: '按键样式' })

            MenuGroup() {
              // 3. 组合计数样式
              Row() {
                SymbolGlyph($r('sys.symbol.square_grid_2x2'))
                  .fontSize(20)
                  .fontColor([$r('sys.color.icon_secondary')])
                  .margin({ right: 12 })

                Text('组合显示样式')
                  .fontSize(16)
                  .fontColor($r('sys.color.font_primary'))

                Blank() // 撑开中间，让右侧文字和箭头靠右

                // 动态显示当前选中的样式名称
                Text(this.combSelect === 0 ? '国际学术' : this.combSelect === 1 ? '角标式 Cₙʳ' : this.combSelect === 2 ? '现代计算器 ⁿCᵣ' : this.combSelect === 3 ? '早期计算器 ₙCᵣ' : '平铺风格 C(n, r)')
                  .fontSize(14)
                  .fontColor($r('sys.color.font_secondary'))
                  .margin({ right: 4 })

                SymbolGlyph($r('sys.symbol.chevron_right'))
                  .fontSize(16)
                  .fontColor([$r('sys.color.icon_tertiary')])
              }
              .width('100%')
              .id('settings.combination-style')
              .accessibilityText(`${this.combSelect}`)
              .height(46) // 完美对齐 MenuButton 的高度
              .padding({ left: 12, right: 12 }) // 完美对齐内边距
              .borderRadius(16) // 独立胶囊圆角
              .stateStyles({
                pressed: {
                  .backgroundColor($r('sys.color.comp_background_secondary'))
                },
                normal: {
                  .backgroundColor(Color.Transparent)
                }
              })
              .onClick(() => {
                // 拉起面板
                this.currentSheetType = 'comb';
                this.isShowMathSheet = true;
              })

              ItemDivider()

              // 4. 排列计数样式
              Row() {
                SymbolGlyph($r('sys.symbol.list_bullet'))
                  .fontSize(20)
                  .fontColor([$r('sys.color.icon_secondary')])
                  .margin({ right: 12 })

                Text('排列显示样式')
                  .fontSize(16)
                  .fontColor($r('sys.color.font_primary'))

                Blank()

                // 动态显示当前选中的样式名称
                Text(this.permSelect === 0 ? '角标式 Aₙʳ' : this.permSelect === 1 ? '角标式 Pₙʳ' : this.permSelect === 2 ? '现代计算器 ⁿPᵣ' : this.permSelect === 3 ? '早期计算器 ₙPᵣ' : '平铺风格 P(n, r)')
                  .fontSize(14)
                  .fontColor($r('sys.color.font_secondary'))
                  .margin({ right: 4 })

                SymbolGlyph($r('sys.symbol.chevron_right'))
                  .fontSize(16)
                  .fontColor([$r('sys.color.icon_tertiary')])
              }
              .width('100%')
              .id('settings.permutation-style')
              .accessibilityText(`${this.permSelect}`)
              .height(46)
              .padding({ left: 12, right: 12 })
              .borderRadius(16)
              .stateStyles({
                pressed: {
                  .backgroundColor($r('sys.color.comp_background_secondary'))
                },
                normal: {
                  .backgroundColor(Color.Transparent)
                }
              })
              .onClick(() => {
                // 拉起面板
                this.currentSheetType = 'perm';
                this.isShowMathSheet = true;
              })
            }
          }
          .padding({ left: 16, right: 16, bottom: 12 })

          // ============================= 外观与体验 =====================================
          Column() {
            GroupHeader({ title: '外观与体验' })
            MenuGroup() {
              // 启动时打开
              Row() {
                SymbolGlyph($r('sys.symbol.house'))
                  .fontSize(20)
                  .fontColor([$r('sys.color.icon_secondary')])
                  .margin({ right: 12 })
                Text('启动时打开')
                  .fontSize(16)
                  .fontColor($r('sys.color.font_primary'))
                Blank()

                Select([
                  { value: '记忆上次' },
                  { value: '基础计算' },
                  { value: '科学计算' },
                  { value: '矩阵与向量' },
                  { value: '函数图像' },
                  { value: '方程求解' },
                  { value: '统计分析' },
                  { value: '单位转换' },
                  { value: '进制转换' },
                  { value: '汇率' }
                ])
                  .id('settings.startup-page')
                  .accessibilityText(`${this.startupPageMode}`)
                  .selected(this.startupPageMode)
                  .value(['记忆上次', '基础计算', '科学计算', '矩阵与向量', '函数图像', '方程求解', '统计分析', '单位转换', '进制转换', '汇率'][this.startupPageMode] || '记忆上次')
                  .font({ size: 14 })
                  .fontColor($r('sys.color.font_primary'))
                  .attributeModifier(new ImmersiveSelectMenuModifier(this.immersiveMaterial))
                  .onSelect((index: number) => {
                    this.startupPageMode = index;
                    PreferenceManager.set(PreferenceConfigs.KEY_STARTUP_PAGE, index);
                    AppStorage.setOrCreate(PreferenceConfigs.KEY_STARTUP_PAGE, index);
                  })
              }
              .width('100%')
              .padding({ left: 16, right: 12, top: 8, bottom: 8 })

              ItemDivider()

              // 颜色模式
              Row() {
                SymbolGlyph($r('sys.symbol.paintbrush'))
                  .fontSize(20)
                  .fontColor([$r('sys.color.icon_secondary')])
                  .margin({ right: 12 })
                Text('颜色模式')
                  .fontSize(16)
                  .fontColor($r('sys.color.font_primary'))
                Blank()
                Select([
                  { value: '浅色' },
                  { value: '深色' },
                  { value: '系统' }
                ])
                  .id('settings.color-mode')
                  .accessibilityText(`${this.colorModeIndex}`)
                  .selected(this.colorModeIndex)
                  .value(this.colorModeIndex === 0 ? '浅色' : this.colorModeIndex === 1 ? '深色' : '系统')
                  .font({ size: 14 })
                  .fontColor($r('sys.color.font_primary'))
                  .attributeModifier(new ImmersiveSelectMenuModifier(this.immersiveMaterial))
                  .onSelect((index: number) => {

                    // 改变 UI 状态
                    this.colorModeIndex = index;
                    PreferenceManager.set('colorModeIndex', index);

                    let context = getContext(this) as common.UIAbilityContext;

                    // 切换当前颜色
                    let targetColorMode = ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
                    if (index === 0) {
                      targetColorMode = ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
                    } else if (index === 1) {
                      targetColorMode = ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
                    }
                    context.getApplicationContext().setColorMode(targetColorMode);
                  })
              }
              .width('100%')
              .padding({ left: 16, right: 12, top: 8, bottom: 8 })

              if (deviceInfo.apiAvailable('26.0.0')) {
                ItemDivider()

                Row() {
                  SymbolGlyph($r('sys.symbol.checkmark_lightbulb_max'))
                    .fontSize(20)
                    .fontColor([$r('sys.color.icon_secondary')])
                    .margin({ right: 12 })
                  Text($r('app.string.settings_immersive_material'))
                    .fontSize(16)
                    .fontColor($r('sys.color.font_primary'))
                  Blank()
                  Toggle({ type: ToggleType.Switch, isOn: this.immersiveMaterial })
                    .attributeModifier(new DefaultMaterialModifier(this.immersiveMaterial))
                    .id(SemanticIds.SETTINGS_IMMERSIVE_MATERIAL)
                    .accessibilityText(this.immersiveMaterial ? '已开启' : '已关闭')
                    .onChange((isOn: boolean) => {
                      // 总开关只改变生效状态，隐藏子选项时保留原来的键盘偏好。
                      this.immersiveMaterial = isOn;
                      PreferenceManager.set(PreferenceConfigs.KEY_IMMERSIVE_MATERIAL, isOn);
                    })
                }
                .width('100%')
                .padding({ left: 16, right: 16, top: 10, bottom: 5 })

                Text($r('app.string.settings_immersive_material_description'))
                  .fontSize(12)
                  .fontColor($r('sys.color.font_tertiary'))
                  .width('100%')
                  .padding({ left: 48, right: 8, top: 0, bottom: 14 })

                if (this.immersiveMaterial) {
                  ItemDivider()

                  Row() {
                    SymbolGlyph($r('sys.symbol.checkmark_lightbulb_max'))
                      .fontSize(20)
                      .fontColor([$r('sys.color.icon_secondary')])
                      .margin({ right: 12 })
                    Text('键盘沉浸光感')
                      .fontSize(16)
                      .fontColor($r('sys.color.font_primary'))
                    Blank()
                    Toggle({ type: ToggleType.Switch, isOn: this.keyImmersiveMaterial })
                      .attributeModifier(new DefaultMaterialModifier(this.immersiveMaterial))
                      .id(SemanticIds.SETTINGS_KEY_IMMERSIVE_MATERIAL)
                      .accessibilityText(this.keyImmersiveMaterial ? '已开启' : '已关闭')
                      .onChange((isOn: boolean) => {
                        this.keyImmersiveMaterial = isOn;
                        PreferenceManager.set(PreferenceConfigs.KEY_KEY_IMMERSIVE_MATERIAL, isOn);
                      })
                  }
                  .width('100%')
                  .padding({ left: 16, right: 16, top: 10, bottom: 5 })

                  Text('为所有计算键盘启用系统材质与触点光效。关闭后使用经典键盘。')
                    .fontSize(12)
                    .fontColor($r('sys.color.font_tertiary'))
                    .width('100%')
                    .padding({ left: 48, right: 8, top: 0, bottom: 14 })
                }
              }

              ItemDivider()

              // 触感反馈
              Row() {
                SymbolGlyph($r('sys.symbol.waveform_left_speaker_waveform_right'))
                  .fontSize(20)
                  .fontColor([$r('sys.color.icon_secondary')])
                  .margin({ right: 12 })
                Text('触感反馈')
                  .fontSize(16)
                  .fontColor($r('sys.color.font_primary'))
                Blank()
                Toggle({ type: ToggleType.Switch, isOn: this.hapticFeedback })
                  .attributeModifier(new DefaultMaterialModifier(this.immersiveMaterial))
                  .id('settings.haptic-feedback')
                  .accessibilityText(this.hapticFeedback ? 'true' : 'false')
                  .onChange((isOn: boolean) => {
                    // 改变 UI 状态
                    this.hapticFeedback = isOn;

                    // 保存
                    PreferenceManager.set(PreferenceConfigs.KEY_HAPTIC_FEEDBACK, isOn);
                  })
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 10, bottom: 5 })

              // 小字说明
              Text('确保在系统设置中开启“系统触感反馈”。')
                .fontSize(12)
                .fontColor($r('sys.color.font_tertiary')) // 三级字体颜色
                .lineHeight(5)
                .width('100%')
                .padding({ left: 48, right: 8, top: 0, bottom: 14 })


              if (this.hapticFeedback) {
                ItemDivider()

                // 振动风格
                Row() {
                  SymbolGlyph($r('sys.symbol.rectangle_portrait_wave_2'))
                    .fontSize(20)
                    .fontColor([$r('sys.color.icon_secondary')])
                    .margin({ right: 12 })
                  Text('振动风格')
                    .fontSize(16)
                    .fontColor($r('sys.color.font_primary'))
                  Blank()
                  Select([
                    { value: '自动 (差异化)' },
                    { value: '原生清脆 (Sharp)' },
                    { value: '原生轻柔 (Soft)' },
                    { value: '原生厚重 (Hard)' }
                  ])
                    .id('settings.vibration-curve')
                    .accessibilityText(`${this.vibrationCurve}`)
                    .selected(this.vibrationCurve)
                    .value(this.vibrationCurve === 0 ? '自动' :
                      this.vibrationCurve === 1 ? '清脆' :
                        this.vibrationCurve === 2 ? '轻柔' : '厚重')
                    .font({ size: 14 })
                    .fontColor($r('sys.color.font_primary'))
                    .attributeModifier(new ImmersiveSelectMenuModifier(this.immersiveMaterial))
                    .onSelect((index: number) => {
                      // 改变 UI 状态
                      this.vibrationCurve = index;
                      // 保存
                      PreferenceManager.set(PreferenceConfigs.KEY_VIBRATION_CURVE, index);
                    })
                }
                .width('100%')
                .padding({ left: 16, right: 12, top: 8, bottom: 8 })
              }
            }
          }
          .padding({ left: 16, right: 16, bottom: 12 })

          // ============================ 关于 ====================================
          Column() {
            GroupHeader({ title: '关于' })

            MenuGroup() {
              // 使用帮助
              MenuButton({
                icon: $r('sys.symbol.checkmark_lightbulb_max'),
                title: '使用帮助',
                onClickAction: () => {
                  Logger.info('点击：使用帮助');
                  router.pushUrl({
                    url: RoutePath.HELP,
                  });
                }
              })

              ItemDivider()

              // 反馈与建议
              MenuButton({
                icon: $r('sys.symbol.envelope'),
                title: '反馈与建议',
                onClickAction: () => {
                  Logger.info('点击：反馈与建议');
                  router.pushUrl({
                    url: RoutePath.DOC_VIEWER,
                    params: {
                      title: '反馈与建议',
                      url: 'https://calcx.startyi.com/feedback',
                      enableDomStorage: 'true'
                    }
                  });
                }
              })

              ItemDivider()

              // 隐私政策
              MenuButton({
                icon: $r('sys.symbol.private_browsing_mode'),
                title: '隐私政策',
                onClickAction: () => {
                  Logger.info('点击：隐私政策');
                  router.pushUrl({
                    url: RoutePath.DOC_VIEWER,
                    params: {
                      title: '隐私政策',
                      url: 'https://calcx.startyi.com/privacy'
                    }
                  });
                }
              })

              ItemDivider()

              // 用户协议
              MenuButton({
                icon: $r('sys.symbol.doc_plaintext'),
                title: '用户协议',
                onClickAction: () => {
                  Logger.info('点击：用户协议');
                  router.pushUrl({
                    url: RoutePath.DOC_VIEWER,
                    params: {
                      title: '用户协议',
                      url: 'https://calcx.startyi.com/agreement'
                    }
                  });
                }
              })

              ItemDivider()

              // 关于此应用
              MenuButton({
                icon: $r('sys.symbol.info_circle'),
                title: '关于此应用',
                onClickAction: () => {
                  Logger.info('点击：关于此应用');
                  router.pushUrl({ url: RoutePath.ABOUT });
                }
              })
            }
          }
          .padding({ left: 16, right: 16, bottom: 32 + this.navBarHeight })
        }
        .width('100%')
      }
      .width('100%')
      .height('100%')
      .scrollable(ScrollDirection.Vertical)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .mode(NavigationMode.Stack)
    // .navDestination(this.pageMap)
    .titleBar({
      content: {
        title: {
          mainTitle: '设置',
        },
        menu: this.menus,
      },
      style: {
        scrollEffectOpts: {
          enableScrollEffect: true,
          scrollEffectType: ScrollEffectType.GRADIENT_BLUR,
        },
        systemMaterialEffect: createNavigationMaterial(this.immersiveMaterial),
      },
      avoidLayoutSafeArea: true,
      enableComponentSafeArea: false
    })
    .bindSheet($$this.isShowMathSheet, this.MathSheetBuilder(), {
      height: SheetSize.FIT_CONTENT, // 优雅所在：面板高度自适应内容，不占用全屏
      dragBar: true,                 // 顶部显示可拖拽的灰色小横条
      backgroundColor: $r('sys.color.background_secondary'), // 统一底色
      systemMaterial: createSheetMaterial(this.immersiveMaterial),
      showClose: false               // 隐藏右上角默认关闭按钮，保持 UI 极简
    })
    .bindToScrollable([this.scrollerForScroll])
    .hideBackButton(false)
    .titleMode(HdsNavigationTitleMode.MINI)
    .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    .backgroundColor($r('sys.color.background_secondary'))
    .id(SemanticIds.PAGE_SETTINGS)
    .accessibilityText('CalculatorX 设置')
  }
}
