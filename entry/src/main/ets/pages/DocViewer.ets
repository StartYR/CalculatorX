/**
 * Copyright (c) 2026 StartYi. All rights reserved.
 * * @file DocViewer.ets
 * @description 内置文档查看器页面，基于 Webview 加载在线帮助文档与使用指南
* * @author StartYi
 * @date 2026
 */
import { PreferenceConfigs } from '../utils/CalculatorConfigs';
import router from '@ohos.router';
import webview from '@ohos.web.webview';
import {
  HdsNavigation,
  HdsNavigationTitleMode,
  ScrollEffectType,
} from '@kit.UIDesignKit';

import { createNavigationMaterial } from '../utils/ImmersiveMaterialUtils';

@Entry
@Component
struct DocViewer {
  @StorageProp(PreferenceConfigs.KEY_IMMERSIVE_MATERIAL) immersiveMaterial: boolean = true;
  @StorageProp('navBarHeight') navBarHeight: number = 0;
  @State pageTitle: string = '加载中...';
  @State pageUrl: string = 'https://calcx.startyi.com';
  @State enableDomStorage: boolean = false;

  private scrollerForContent: Scroller = new Scroller(); // 创建滚动控制器

  controller: webview.WebviewController = new webview.WebviewController();

  aboutToAppear() {
    const params = router.getParams() as Record<string, string>;
    if (params) {
      // if (params.title) this.pageTitle = params.title;
      if (params.title) this.pageTitle = '';
      if (params.url) this.pageUrl = params.url;
      this.enableDomStorage = params.enableDomStorage === 'true';
    }
  }

  build() {
    HdsNavigation() {
      // 使用Scroll包裹Web内容，让标题栏感知滚动
      Scroll(this.scrollerForContent) {
        Web({ src: this.pageUrl, controller: this.controller })
          .width('100%')
          .height('100%')
          .padding({ bottom: this.navBarHeight })
          .darkMode(WebDarkMode.Auto)
          .javaScriptAccess(true)
          .domStorageAccess(this.enableDomStorage)
      }
      .scrollable(ScrollDirection.Vertical)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .width('100%')
      .height('100%')
    }
    .mode(NavigationMode.Stack)
    .titleBar({
      content: {
        title: { mainTitle: this.pageTitle },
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
    .hideBackButton(false)
    .titleMode(HdsNavigationTitleMode.MINI)
    .bindToScrollable([this.scrollerForContent]) // 绑定滚动组件
    .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    .backgroundColor($r('sys.color.background_primary'))
  }
}
