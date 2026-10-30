// SDK 替身验证版本边界、关闭语义和缓存；不模拟系统材质的实际绘制。
import { registerHooks, stripTypeScriptTypes } from 'node:module';
import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';

let apiVersion = 26;
let allocations = 0;
const emptyMaterial = {};
globalThis.materialTestDevice = { apiAvailable: () => apiVersion >= 26 };
globalThis.materialTestSdk = new Proxy({
  Material: { empty: emptyMaterial },
  ImmersiveStyle: { REGULAR: 1, ULTRA_THICK: 2, THICK: 3, THIN: 4, ULTRA_THIN: 5 },
  ImmersiveMaterial: class {
    constructor(options) { this.options = options; allocations++; }
  }
}, {
  get(target, key) {
    assert.ok(apiVersion >= 26, `Low API must not read uiMaterial.${String(key)}`);
    return target[key];
  }
});
globalThis.$r = name => name;
registerHooks({
  resolve(specifier, context, next) {
    if (specifier === '@ohos.deviceInfo') return { shortCircuit: true,
      url: 'data:text/javascript,export default globalThis.materialTestDevice;' };
    if (specifier === '@kit.ArkUI') return { shortCircuit: true,
      url: 'data:text/javascript,export const uiMaterial=globalThis.materialTestSdk;' };
    if (specifier === '@kit.UIDesignKit') return { shortCircuit: true,
      url: 'data:text/javascript,export const SystemMaterialParams={};export const hdsMaterial={MaterialType:{NONE:0,ADAPTIVE:100},MaterialLevel:{ADAPTIVE:10}};' };
    if (context.parentURL?.endsWith('.ets') && specifier.startsWith('.')) specifier += '.ets';
    return next(specifier, context);
  },
  load(url, context, next) {
    if (url.endsWith('.ets')) return { format: 'module', shortCircuit: true,
      source: stripTypeScriptTypes(readFileSync(new URL(url), 'utf8'), { mode: 'transform' }) };
    return next(url, context);
  }
});

const material = await import('../entry/src/main/ets/utils/ImmersiveMaterialUtils.ets');
const { KeyboardKeyRole: role } = await import('../entry/src/main/ets/components/common/keyboard/KeyboardKeyTypes.ets');
const factories = [material.createSheetMaterial, material.createDialogMaterial, material.createMenuMaterial,
  material.createSearchMaterial, material.createTopBarMaterial];
const roles = [role.CORE, role.FUNCTION, role.OPERATOR, role.DANGER, role.EMPHASIS, role.SHIFT];

for (const version of [23, 24, 25, 26]) {
  apiVersion = version;
  for (const globalEnabled of [false, true]) {
    for (const keyboardEnabled of [false, true]) {
      assert.equal(material.isKeyboardMaterialEnabled(keyboardEnabled, globalEnabled),
        version >= 26 && globalEnabled && keyboardEnabled);
    }
    assert.equal(material.isImmersiveMaterialEnabled(globalEnabled), version >= 26 && globalEnabled);
    assert.equal(material.createDefaultMaterial(globalEnabled), version >= 26 && !globalEnabled ? emptyMaterial : undefined);
    assert.deepEqual(material.createNavigationMaterial(globalEnabled),
      { materialType: globalEnabled ? 100 : 0, materialLevel: 10 });
    for (const create of factories) {
      const result = create(globalEnabled);
      if (version < 26) assert.equal(result, undefined);
      else if (!globalEnabled) assert.equal(result, emptyMaterial);
      else assert.ok(result.options);
    }
    for (const keyRole of roles) {
      for (const shift of [false, true]) {
        const result = material.createKeyboardMaterial(keyRole, shift, globalEnabled);
        if (version < 26) assert.equal(result, undefined);
        else if (!globalEnabled) assert.equal(result, emptyMaterial);
        else assert.ok(result.options);
      }
    }
  }
  if (version < 26) assert.equal(allocations, 0);
}

// 已缓存的按键仍须响应关闭；重新开启复用原材质且不混淆 Shift 的两种语义。
const cached = material.createKeyboardMaterial(role.SHIFT, true);
const before = allocations;
assert.equal(material.createKeyboardMaterial(role.SHIFT, true, false), emptyMaterial);
assert.equal(material.createKeyboardMaterial(role.SHIFT, true), cached);
assert.notEqual(material.createKeyboardMaterial(role.SHIFT, false), cached);
assert.equal(material.createKeyboardMaterial(role.OPERATOR), material.createKeyboardMaterial(role.FUNCTION));
assert.equal(allocations, before);
assert.equal(material.isKeyboardMaterialEnabled(false), false);
assert.equal(material.isKeyboardMaterialEnabled(true), true);
assert.equal(material.createTopBarMaterial().options.lightEffect !== undefined, true);
// 低版本即使已有缓存也不能接触新 API 或返回缓存的沉浸材质。
apiVersion = 23;
assert.equal(material.createKeyboardMaterial(role.SHIFT, true), undefined);
// 在同一个属性对象上往返应用样式，检查材质与传统属性不会残留到另一条路径。
globalThis.Color = { Transparent: 'transparent' };
globalThis.ShadowStyle = { OUTER_DEFAULT_SM: 'small-shadow' };
globalThis.BlurStyle = { NONE: 'none', COMPONENT_THICK: 'thick', Thin: 'thin' };
globalThis.ButtonStyleMode = { TEXTUAL: 'textual', EMPHASIZED: 'emphasized' };
const modifiers = await import('../entry/src/main/ets/components/common/ImmersiveVisualModifiers.ets');
function attributeRecorder() {
  const values = {};
  return { values, instance: new Proxy({}, { get: (_, name) => value => { values[name] = value; } }) };
}
for (const Modifier of [modifiers.ImmersiveToolbarRowModifier, modifiers.ImmersiveToolbarButtonModifier,
  modifiers.ImmersiveSearchModifier]) {
  const { values, instance } = attributeRecorder();
  apiVersion = 23;
  new Modifier().applyNormalAttribute(instance);
  assert.equal(values.systemMaterial, undefined);
  const legacyBackground = values.backgroundColor;
  apiVersion = 26;
  for (let repeat = 0; repeat < 2; repeat++) {
    new Modifier(true).applyNormalAttribute(instance);
    assert.ok(values.systemMaterial.options);
    assert.equal(values.borderWidth, 0);
    if (values.backgroundBlurStyle !== undefined) assert.equal(values.backgroundBlurStyle, 'none');
    new Modifier(false).applyNormalAttribute(instance);
    assert.equal(values.systemMaterial, emptyMaterial);
    assert.equal(values.backgroundColor, legacyBackground);
  }
}
const menu = attributeRecorder();
const defaultSurface = attributeRecorder();
apiVersion = 23;
new modifiers.DefaultMaterialModifier(false).applyNormalAttribute(defaultSurface.instance);
assert.deepEqual(defaultSurface.values, {});
new modifiers.ImmersiveSelectMenuModifier().applyNormalAttribute(menu.instance);
assert.deepEqual(menu.values, {});
apiVersion = 26;
new modifiers.DefaultMaterialModifier(false).applyNormalAttribute(defaultSurface.instance);
assert.equal(defaultSurface.values.systemMaterial, emptyMaterial);
new modifiers.DefaultMaterialModifier(true).applyNormalAttribute(defaultSurface.instance);
assert.equal(defaultSurface.values.systemMaterial, undefined);
new modifiers.ImmersiveSelectMenuModifier(false).applyNormalAttribute(menu.instance);
assert.equal(menu.values.menuSystemMaterial, emptyMaterial);
assert.equal(menu.values.systemMaterial, emptyMaterial);
new modifiers.DefaultSelectMaterialModifier(false).applyNormalAttribute(menu.instance);
assert.equal(menu.values.menuSystemMaterial, emptyMaterial);
assert.equal(menu.values.systemMaterial, emptyMaterial);
new modifiers.DefaultSelectMaterialModifier(true).applyNormalAttribute(menu.instance);
assert.equal(menu.values.menuSystemMaterial, undefined);
assert.equal(menu.values.systemMaterial, undefined);
console.log('Immersive policy, API 23–26 fallback, explicit disable, cache and visual transition checks passed.');
