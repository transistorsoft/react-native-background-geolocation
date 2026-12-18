import * as ConfigPlugins from "@expo/config-plugins";
import { ConfigPlugin } from "@expo/config-plugins";

import path from 'path';
import fs from 'fs';

type Props = {}

// CocoaPods trunk takes no new versions since 2026-12-02: TSLocationManager releases after 4.9.1 are
// published only to Transistor Software's specs repo, transistorsoft/Specs. This is its CocoaPods CDN; the
// repo's git URL serves the same podspecs. (WO-217)
const SPECS_REPO = 'https://specs.transistorsoft.com/';
const POD_NAME = 'TSLocationManager';
const EXTRA_PODS_KEY = 'apple.extraPods';

export const withBackgroundGeolocationPluginIos: ConfigPlugin<Props> = (config, props={}) => {
  // Absent before @expo/config-plugins 7.8.4. Expo SDK 50 and earlier don't read extraPods from
  // Podfile.properties.json at all: there the app adds the entry in expo-build-properties. (WO-217)
  const withFinalizedMod = (ConfigPlugins as any).withFinalizedMod;
  if (typeof withFinalizedMod !== 'function') {
    return config;
  }
  // A finalized mod runs after every plugin's mods. expo-build-properties replaces the whole key, so at
  // the podfileProperties mod an app's own extraPods, with that plugin listed before this one, would
  // drop the entry. (WO-217)
  return withFinalizedMod(config, ['ios', async (config: any) => {
    const file = path.join(config.modRequest.platformProjectRoot, 'Podfile.properties.json');
    const properties = fs.existsSync(file) ? JSON.parse(fs.readFileSync(file, 'utf8')) : {};
    let pods: any[];
    try {
      pods = JSON.parse(properties[EXTRA_PODS_KEY] || '[]');
    } catch (e) {
      return config;
    }
    if (!Array.isArray(pods)) {
      return config;
    }
    // An app's own entry wins: a mirror, or a pinned podspec. (WO-217)
    if (pods.some((pod) => pod && pod.name === POD_NAME)) {
      return config;
    }
    pods.push({ name: POD_NAME, source: SPECS_REPO });
    properties[EXTRA_PODS_KEY] = JSON.stringify(pods);
    fs.writeFileSync(file, JSON.stringify(properties, null, 2) + '\n');
    return config;
  }]);
};

export default withBackgroundGeolocationPluginIos;
