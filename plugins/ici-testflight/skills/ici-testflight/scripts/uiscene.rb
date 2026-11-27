# Flutter iOS projesini UIScene yaşam döngüsüne geçirir. Tekrar çalıştırmak güvenlidir.
#   run.sh uiscene.rb <flutter_kökü>
# iOS 27 ve sonrası, iOS 27 SDK (Xcode 27) ile derlenen ve UIScene'e geçmemiş
# uygulamaları AÇMAZ (TestFlight'ta açılır açılmaz kapanır). Flutter'ın resmi
# geçişi (https://flutter.dev/to/uiscene-migration) üç parçadır:
#   1. Info.plist: UIApplicationSceneManifest (delegate: SceneDelegate)
#   2. ios/Runner/SceneDelegate.swift: class SceneDelegate: FlutterSceneDelegate {}
#      ve Runner hedefinde derlenmesi
#   3. AppDelegate.swift: FlutterImplicitEngineDelegate; eklentiler
#      didInitializeImplicitFlutterEngine içinde kaydedilir
require 'json'

root = File.expand_path(ARGV[0] || abort('kullanım: uiscene.rb <flutter_kökü>'))
runner = File.join(root, 'ios/Runner')
plist = File.join(runner, 'Info.plist')
app_delegate = File.join(runner, 'AppDelegate.swift')
scene_delegate = File.join(runner, 'SceneDelegate.swift')
pbx_dir = File.join(root, 'ios/Runner.xcodeproj')
changes = []

def pb(plist, cmd)
  system('/usr/libexec/PlistBuddy', '-c', cmd, plist, out: File::NULL, err: File::NULL)
end

# 1. Info.plist
unless pb(plist, 'Print :UIApplicationSceneManifest')
  base = ':UIApplicationSceneManifest'
  cfg = "#{base}:UISceneConfigurations:UIWindowSceneSessionRoleApplication:0"
  ["Add #{base} dict",
   "Add #{base}:UIApplicationSupportsMultipleScenes bool false",
   "Add #{base}:UISceneConfigurations dict",
   "Add #{base}:UISceneConfigurations:UIWindowSceneSessionRoleApplication array",
   "Add #{cfg} dict",
   "Add #{cfg}:UISceneClassName string UIWindowScene",
   "Add #{cfg}:UISceneConfigurationName string flutter",
   "Add #{cfg}:UISceneDelegateClassName string $(PRODUCT_MODULE_NAME).SceneDelegate",
   "Add #{cfg}:UISceneStoryboardFile string Main"].each { |c| pb(plist, c) or abort "PlistBuddy hata: #{c}" }
  system('plutil', '-lint', '-s', plist) or abort 'Info.plist bozuldu!'
  changes << 'Info.plist: UIApplicationSceneManifest eklendi'
end

# 2. SceneDelegate.swift + Xcode hedefi
unless File.exist?(scene_delegate)
  File.write(scene_delegate, "import Flutter\nimport UIKit\n\nclass SceneDelegate: FlutterSceneDelegate {\n\n}\n")
  changes << 'SceneDelegate.swift oluşturuldu'
end
require 'xcodeproj'
project = Xcodeproj::Project.open(pbx_dir)
target = project.targets.find { |t| t.name == 'Runner' } or abort 'Runner hedefi yok'
unless target.source_build_phase.files_references.any? { |f| f&.path.to_s.end_with?('SceneDelegate.swift') }
  group = project.main_group['Runner'] || project.main_group
  ref = group.files.find { |f| f.path.to_s.end_with?('SceneDelegate.swift') } || group.new_reference('SceneDelegate.swift')
  target.add_file_references([ref])
  project.save
  changes << 'SceneDelegate.swift Runner hedefine eklendi'
end

# 3. AppDelegate.swift
src = File.read(app_delegate)
unless src.include?('FlutterImplicitEngineDelegate')
  decl = /(class\s+AppDelegate\s*:\s*FlutterAppDelegate)(\s*[,{])/
  abort 'AppDelegate.swift tanınmadı; elle geçir: https://flutter.dev/to/uiscene-migration' unless src =~ decl
  src = src.sub(decl) { "#{$1}, FlutterImplicitEngineDelegate#{$2}" }
  src = src.gsub(/^\s*GeneratedPluginRegistrant\.register\(with:\s*self\)\s*\n/, '')
  method = <<~SWIFT.gsub(/^/, '  ')

    // UIScene lifecycle (iOS 27+): plugins register on the implicit engine.
    func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
      GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    }
  SWIFT
  idx = src.rindex('}') or abort 'AppDelegate.swift tanınmadı'
  src = src[0...idx].rstrip + "\n" + method + "}\n"
  File.write(app_delegate, src)
  changes << 'AppDelegate.swift: FlutterImplicitEngineDelegate'
end

if src.include?('self.registrar(') || src.include?('window?.rootViewController') || src.include?('FlutterMethodChannel')
  changes << 'UYARI: AppDelegate pencere/kanal/registrar kullanıyor; SceneDelegate tarafına taşınması gerekebilir, elle kontrol et'
end

puts JSON.pretty_generate(changes: changes.empty? ? ['zaten UIScene'] : changes)
