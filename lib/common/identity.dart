const _useDevIdentity = bool.fromEnvironment('APP_DEV');
const _useStandardBuild = bool.fromEnvironment('APP_STANDARD');

class AppIdentity {
  static const isDev = _useDevIdentity;
  static const isStandard = _useStandardBuild;

  static const productName = 'DuiduiCloud';
  static const brandName = '怼怼云';
  static const devSuffix = 'Dev';
  static const packageId = 'uk.xiaduidui.duiduicloud';

  static const compactName = isDev ? '$productName$devSuffix' : productName;
  static const displayName = isDev ? '$brandName Dev' : brandName;
  static const mainExecutableName = productName;
  static const coreExecutableName = '${compactName}Core';
  static const dataDirName = compactName;
  static const tunDeviceName = compactName;
}

class WindowsHelperIdentity {
  static const serviceName = '${AppIdentity.compactName}HelperService';
  static const pipeName = '\\\\.\\pipe\\${AppIdentity.compactName}.Helper';
}
